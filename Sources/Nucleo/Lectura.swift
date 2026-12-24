import Foundation

/// Un límite del plan: la sesión de 5 horas, la semana o uno propio de un modelo (Fable…).
public struct Limite: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var nombre: String
    /// Con decimales: para las gráficas y las previsiones.
    public var uso: Double
    public var reinicio: Date?
    /// El porcentaje entero que enseña Claude. Redondea siempre hacia arriba: 9,3 es un 10 %.
    public var oficial: Double?
    public init(id: String, nombre: String, uso: Double, reinicio: Date?, oficial: Double? = nil) {
        self.id = id; self.nombre = nombre; self.uso = uso; self.reinicio = reinicio; self.oficial = oficial
    }
    /// La cifra que se enseña: la misma que verías en Claude.
    public var visto: Double { oficial ?? Limite.entero(uso) }
    public static func entero(_ v: Double) -> Double { max(0, (v - 0.0001).rounded(.up)) }
    /// Pasada su hora de reinicio, un límite está a cero aunque la app no haya vuelto a mirar.
    public func enMomento(_ t: Date) -> Limite {
        guard let reinicio, reinicio <= t else { return self }
        return Limite(id: id, nombre: nombre, uso: 0, reinicio: nil, oficial: 0)
    }
    public var duracion: TimeInterval { id == Limite.sesion ? 5 * 3600 : 7 * 86400 }
    /// Parte de la ventana que ya ha pasado, de 0 a 1.
    public func transcurrido(_ ahora: Date) -> Double? {
        guard let reinicio else { return nil }
        return min(1, max(0, 1 - reinicio.timeIntervalSince(ahora) / duracion))
    }
    public static let sesion = "session"
    public static let semana = "weekly_all"
}

/// Un nombre con su porcentaje: reparto de la semana, modelos, skills…
public struct Parte: Codable, Hashable, Sendable, Identifiable {
    public var nombre: String
    public var porcentaje: Double
    public var id: String { nombre }
    public init(nombre: String, porcentaje: Double) { self.nombre = nombre; self.porcentaje = porcentaje }
}

public struct Contribucion: Codable, Hashable, Sendable {
    public var consejos: [Parte] = []
    public var vacia: Bool { consejos.isEmpty }
}

public struct Extra: Codable, Hashable, Sendable {
    public var gastado: Double
    public var tope: Double?
    public var moneda: String
}

public struct Lectura: Codable, Sendable {
    public var fecha: Date
    public var plan: String?
    public var limites: [Limite]
    public var reparto: [Parte] = []
    public var extra: Extra?
    public var contribucion: Contribucion?
    /// Peticiones de Claude Code en los últimos 7 días en este Mac, contadas por Claude: sirve para comprobar las nuestras.
    public var peticiones: Int?
    public func limite(_ id: String) -> Limite? { limites.first { $0.id == id } }
    /// Los límites de un modelo solo se enseñan cuando los has empezado a usar.
    public var visibles: [Limite] { limites.filter { $0.id == Limite.sesion || $0.id == Limite.semana || $0.uso > 0 } }

    public func enMomento(_ t: Date) -> Lectura { var l = self; l.limites = limites.map { $0.enMomento(t) }; return l }

    public enum Fallo: Error, Equatable { case sinRespuesta, sinSuscripcion, rechazada(String) }

    /// Entiende la respuesta «get_usage» de Claude Code. No es una interfaz garantizada por Anthropic:
    /// todo lo que no venga se queda vacío y solo falla si no hay ningún límite.
    public static func leer(_ datos: Data, fecha: Date = Date()) throws -> Lectura {
        for linea in datos.split(separator: 10) {
            guard let raiz = try? JSONSerialization.jsonObject(with: Data(linea)) as? [String: Any],
                  raiz["type"] as? String == "control_response", let sobre = raiz["response"] as? [String: Any] else { continue }
            guard sobre["subtype"] as? String == "success", let r = sobre["response"] as? [String: Any] else {
                throw Fallo.rechazada(sobre["error"] as? String ?? tr("Claude Code no ha dado los límites.", "Claude Code didn't return your limits."))
            }
            guard let rl = r["rate_limits"] as? [String: Any] else { throw Fallo.sinSuscripcion }
            var l = Lectura(fecha: fecha, plan: r["subscription_type"] as? String, limites: limites(rl))
            guard !l.limites.isEmpty else { throw Fallo.sinSuscripcion }
            let filas = (rl["seven_day_breakdown"] as? [String: Any])?["rows"] as? [[String: Any]] ?? []
            l.reparto = filas.compactMap { f in
                guard let n = f["display_name"] as? String, let p = numero(f["percent"]), p > 0 else { return nil }
                return Parte(nombre: n == "Other" ? tr("Otros", "Other") : n, porcentaje: p)
            }
            if let s = rl["spend"] as? [String: Any], s["enabled"] as? Bool == true, let g = dinero(s["used"]) {
                l.extra = Extra(gastado: g.0, tope: dinero(s["limit"])?.0, moneda: g.1)
            }
            if let sem = (r["behaviors"] as? [String: Any])?["week"] as? [String: Any] {
                l.peticiones = numero(sem["request_count"]).map { Int($0) }
                var c = Contribucion()
                c.consejos = (sem["behaviors"] as? [[String: Any]] ?? []).compactMap { b in
                    guard let k = b["key"] as? String, let t = consejo[k], let p = numero(b["pct"]) else { return nil }
                    return Parte(nombre: t, porcentaje: p)
                }
                l.contribucion = c.vacia ? nil : c
            }
            return l
        }
        throw Fallo.sinRespuesta
    }

    /// Si nuestro recuento cuadra con el de Claude. Se tolera un 3 % porque los dos no se hacen en el mismo instante.
    public func cuadra(_ propias: Int) -> Bool? { peticiones.map { abs($0 - propias) <= max(20, $0 * 3 / 100) } }

    private static var consejo: [String: String] { [
        "long_context": tr("Conversaciones muy largas: empieza una nueva al cambiar de tema (/clear)", "Very long conversations: start a new one when you change topic (/clear)"),
        "subagent_heavy": tr("Sesiones con muchos subagentes: mira qué modelo usan", "Sessions with many subagents: check which model they use"),
        "always_on_context": tr("Skills y herramientas siempre cargadas: apaga las que no uses", "Skills and tools always loaded: turn off the ones you don't use"),
        "cache_miss": tr("Volver tras una pausa larga: compacta antes de irte (/compact)", "Coming back after a long break: compact before you leave (/compact)"),
        "cron": tr("Sesiones activas durante muchas horas", "Sessions active for many hours"),
    ] }

    private static func limites(_ rl: [String: Any]) -> [Limite] {
        let lista = (rl["limits"] as? [[String: Any]] ?? []).compactMap { d -> Limite? in
            guard let tipo = d["kind"] as? String, let p = numero(d["percent_precise"]) ?? numero(d["percent"]) else { return nil }
            let fin = (d["resets_at"] as? String).flatMap(Fechas.leer), entero = numero(d["percent"])
            switch tipo {
            case Limite.sesion: return Limite(id: tipo, nombre: tr("Sesión (5 h)", "Session (5 h)"), uso: p, reinicio: fin, oficial: entero)
            case Limite.semana: return Limite(id: tipo, nombre: tr("Semana", "Week"), uso: p, reinicio: fin, oficial: entero)
            default:
                let modelo = ((d["scope"] as? [String: Any])?["model"] as? [String: Any])?["display_name"] as? String
                return Limite(id: "\(tipo):\(d["scope_key"] as? String ?? modelo ?? "")", nombre: modelo.map { tr("Semana (\($0))", "Week (\($0))") } ?? tipo, uso: p, reinicio: fin, oficial: entero)
            }
        }
        if !lista.isEmpty { return lista }
        // A veces «limits» no viene (visto el 23-12-2026), pero las mismas cifras están también sueltas.
        func suelto(_ d: [String: Any], _ id: String, _ nombre: String) -> Limite? {
            guard let p = numero(d["utilization_precise"]) ?? numero(d["utilization"]) else { return nil }
            return Limite(id: id, nombre: nombre, uso: p, reinicio: (d["resets_at"] as? String).flatMap(Fechas.leer), oficial: numero(d["utilization"]).map(Limite.entero))
        }
        let base = [("five_hour", Limite.sesion, tr("Sesión (5 h)", "Session (5 h)")), ("seven_day", Limite.semana, tr("Semana", "Week"))].compactMap { clave, id, nombre in (rl[clave] as? [String: Any]).flatMap { suelto($0, id, nombre) } }
        let modelos = (rl["model_scoped"] as? [[String: Any]] ?? []).compactMap { d in (d["display_name"] as? String).flatMap { suelto(d, "weekly_scoped:\($0.lowercased())", tr("Semana (\($0))", "Week (\($0))")) } }
        return base + modelos
    }
    private static func numero(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
    private static func dinero(_ v: Any?) -> (Double, String)? {
        guard let d = v as? [String: Any], let m = numero(d["amount_minor"]) else { return nil }
        return (m / pow(10, numero(d["exponent"]) ?? 2), d["currency"] as? String ?? "USD")
    }
}
