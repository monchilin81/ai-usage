import Darwin
import Foundation

/// Una conversación de Claude Code abierta en este Mac y qué está haciendo.
public struct Conversacion: Identifiable, Equatable, Sendable {
    public enum Estado: Sendable { case libre, trabajando, permiso, respuesta
        public var esperaAlgo: Bool { self == .permiso || self == .respuesta }
    }
    public var id: String, pid: Int32, nombre: String, carpeta: String, origen: String, estado: Estado
    /// Desde cuándo está así, y cuándo se abrió.
    public var desde: Date, abierta: Date

    public init(id: String, pid: Int32, nombre: String, carpeta: String, origen: String, estado: Estado, desde: Date, abierta: Date) {
        self.id = id; self.pid = pid; self.nombre = nombre; self.carpeta = carpeta; self.origen = origen; self.estado = estado; self.desde = desde; self.abierta = abierta
    }

    /// Lo que apunta Claude Code de cada conversación en «sessions/<pid>.json». Sin estado (no ha empezado, o es una consulta suelta como las nuestras), no cuenta.
    public static func leer(_ d: Data) -> Conversacion? {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let id = j["sessionId"] as? String, let pid = (j["pid"] as? NSNumber)?.int32Value, pid > 0, let s = j["status"] as? String else { return nil }
        func fecha(_ k: String) -> Date? { (j[k] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) } }
        let espera = (j["waitingFor"] as? String ?? "").lowercased()
        let estado: Estado = switch s { case "busy": .trabajando; case "waiting": espera.contains("permission") || espera.contains("approv") ? .permiso : .respuesta; default: .libre }
        let carpeta = j["cwd"] as? String ?? "", abierta = fecha("startedAt") ?? .distantPast
        let nombre = (j["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return Conversacion(id: id, pid: pid, nombre: nombre.isEmpty ? Proyecto.visible(Proyecto.nombre(carpeta)) : nombre, carpeta: carpeta, origen: j["entrypoint"] as? String ?? "", estado: estado, desde: fecha("statusUpdatedAt") ?? abierta, abierta: abierta)
    }

    /// La que manda en el icono: antes la que te espera que la que trabaja y, a igualdad, la más reciente.
    public static func principal(_ c: [Conversacion]) -> Conversacion? {
        c.filter { $0.estado != .libre }.max { a, b in a.estado.esperaAlgo == b.estado.esperaAlgo ? a.desde < b.desde : b.estado.esperaAlgo }
    }
    /// Las que se enseñan: primero las que te esperan, luego las que trabajan. Las paradas se van a los 15 minutos.
    public static func visibles(_ c: [Conversacion], ahora: Date) -> [Conversacion] {
        func orden(_ x: Conversacion) -> Int { x.estado.esperaAlgo ? 0 : x.estado == .trabajando ? 1 : 2 }
        return c.filter { $0.estado != .libre || ahora.timeIntervalSince($0.desde) < 900 }.sorted { (orden($0), $1.desde) < (orden($1), $0.desde) }
    }
}

/// Lee la carpeta de conversaciones abiertas. Solo vuelve a abrir los archivos que han cambiado.
public final class LectorConversaciones {
    private let carpeta: URL
    private let viva: (Conversacion) -> Bool
    private var vistos: [String: (Date, Conversacion?)] = [:]
    public init(_ carpeta: URL, viva: @escaping (Conversacion) -> Bool = LectorConversaciones.sigueAbierta) { self.carpeta = carpeta; self.viva = viva }

    public func leer() -> [Conversacion] {
        // Solo «1234.json»: en esa carpeta hay también archivos de claves, que ni se abren.
        let nombres = ((try? FileManager.default.contentsOfDirectory(atPath: carpeta.path)) ?? []).filter { $0.hasSuffix(".json") && $0.count > 5 && $0.dropLast(5).allSatisfy { $0.isASCII && $0.isNumber } }
        vistos = vistos.filter { nombres.contains($0.key) }
        for n in nombres {
            let u = carpeta.appending(path: n)
            guard let m = (try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date, vistos[n]?.0 != m else { continue }
            // Si se lee a medio escribir, se queda lo de antes y se vuelve a mirar.
            guard let d = try? Data(contentsOf: u), (try? JSONSerialization.jsonObject(with: d)) != nil else { continue }
            vistos[n] = (m, Conversacion.leer(d))
        }
        // La misma conversación reabierta en otro proceso cuenta una vez: la última.
        let abiertas = vistos.values.compactMap(\.1).filter(viva)
        return Dictionary(abiertas.map { ($0.id, $0) }) { $0.desde > $1.desde ? $0 : $1 }.values.sorted { $0.id < $1.id }
    }

    /// Si Claude Code se cerró de golpe, el archivo se queda. Y el número de proceso puede ser ya de otro programa, que habrá empezado después.
    public static func sigueAbierta(_ c: Conversacion) -> Bool { Proceso(c.pid).map { $0.inicio <= c.abierta.addingTimeInterval(5) } ?? false }
}

/// Un proceso del Mac: cuándo empezó y quién lo abrió.
public struct Proceso {
    public var padre: Int32, inicio: Date
    public init?(_ pid: Int32) {
        var info = kinfo_proc(), tam = MemoryLayout<kinfo_proc>.stride, mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &tam, nil, 0) == 0, tam > 0, info.kp_proc.p_stat != UInt8(SZOMB) else { return nil }
        padre = info.kp_eproc.e_ppid
        let t = info.kp_proc.p_starttime
        inicio = Date(timeIntervalSince1970: Double(t.tv_sec) + Double(t.tv_usec) / 1e6)
    }
}

/// Cuánto lleva cada turno, contando las esperas, y cuáles acaban de terminar.
public struct Turnos: Equatable, Sendable {
    public private(set) var inicio: [String: Date] = [:]
    public init() {}
    /// Devuelve lo que han durado los turnos que han terminado desde la última vez.
    public mutating func mirar(_ c: [Conversacion]) -> [TimeInterval] {
        var fin: [TimeInterval] = []
        for x in c {
            if x.estado != .libre { inicio[x.id] = inicio[x.id] ?? x.desde } else if let i = inicio.removeValue(forKey: x.id) { fin.append(x.desde.timeIntervalSince(i)) }
        }
        let quedan = Set(c.map(\.id))
        inicio = inicio.filter { quedan.contains($0.key) }
        return fin
    }
}

/// Qué está haciendo Claude, por el nombre de la última herramienta. No se mira ni se guarda nada más.
public enum Faena: Equatable, Sendable {
    case pensando, herramienta(String)

    /// Las últimas líneas del registro de la conversación. Nil si no se entienden.
    public static func leer(_ cola: Data) -> Faena? {
        for l in cola.split(separator: 10).reversed() {
            guard let j = try? JSONSerialization.jsonObject(with: l) as? [String: Any], let tipo = j["type"] as? String, tipo == "user" || tipo == "assistant" else { continue }
            let bloques = (j["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            guard tipo == "assistant", let u = bloques.last, u["type"] as? String == "tool_use", let n = u["name"] as? String else { return .pensando }
            return .herramienta(n)
        }
        return nil
    }
    public static func leer(_ url: URL) -> Faena? {
        guard let f = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? f.close() }
        let fin = (try? f.seekToEnd()) ?? 0
        try? f.seek(toOffset: fin > 65536 ? fin - 65536 : 0)
        return (try? f.readToEnd()).flatMap { leer($0) }
    }

    public var texto: String {
        guard case .herramienta(let n) = self else { return tr("Pensando…", "Thinking…") }
        return switch n {
        case "Bash": tr("Ejecutando", "Running command")
        case "Edit", "MultiEdit", "NotebookEdit": tr("Editando", "Editing")
        case "Write": tr("Escribiendo", "Writing")
        case "Read": tr("Leyendo", "Reading")
        case "Grep", "Glob": tr("Buscando", "Searching")
        case "WebFetch", "WebSearch": tr("En la web", "On the web")
        case "Task", "Agent": tr("Con agentes", "Delegating")
        case "TodoWrite", "TaskCreate", "TaskUpdate": tr("Planificando", "Planning")
        default: tr("Trabajando", "Working")
        }
    }
}
