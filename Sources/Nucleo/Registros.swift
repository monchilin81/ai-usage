import Foundation

/// Lo que interesa de los registros locales de Claude Code: cifras y nombres, nunca el texto de los mensajes.
enum Registro {
    struct Respuesta {
        var id, modelo, proyecto, sesion: String
        var agente: String?
        var fecha: Date
        var entrada, cache5m, cache1h, leida, salida: Int
        var rapido: Bool
        /// Falso si Claude Code solo apuntó el principio: los tokens de salida son menos de los reales.
        var cerrada: Bool
        var herramientas: [(id: String, nombre: String)]
    }
    struct Turno { var id, proyecto, sesion: String; var fecha: Date }
    case respuesta(Respuesta)
    case turno(Turno)

    static func leer(_ linea: UnsafeRawBufferPointer) -> Registro? {
        let esUso = contiene(linea, "\"usage\"") && contiene(linea, "\"assistant\"")
        guard esUso || (contiene(linea, "\"type\":\"user\"") && !contiene(linea, "\"tool_result\"")) else { return nil }
        guard let j = try? JSONSerialization.jsonObject(with: Data(linea)) as? [String: Any],
              let tipo = j["type"] as? String, let ts = (j["timestamp"] as? String).flatMap(Fechas.leer),
              let sesion = j["sessionId"] as? String, let m = j["message"] as? [String: Any] else { return nil }
        let proyecto = Proyecto.nombre(j["cwd"] as? String ?? "")
        let lateral = j["isSidechain"] as? Bool == true
        if tipo == "assistant", let u = m["usage"] as? [String: Any], let modelo = m["model"] as? String, modelo.hasPrefix("claude"), let id = m["id"] as? String {
            func n(_ d: [String: Any], _ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
            let total = n(u, "cache_creation_input_tokens")
            let hora = (u["cache_creation"] as? [String: Any]).map { n($0, "ephemeral_1h_input_tokens") } ?? 0
            let usos = (m["content"] as? [[String: Any]] ?? []).compactMap { b -> (id: String, nombre: String)? in
                guard b["type"] as? String == "tool_use", let i = b["id"] as? String, let nombre = b["name"] as? String else { return nil }
                return (i, nombre)
            }
            return .respuesta(Respuesta(
                id: id + "|" + (j["requestId"] as? String ?? ""), modelo: modelo, proyecto: proyecto, sesion: sesion,
                agente: lateral ? (j["agentId"] as? String ?? "?") : nil, fecha: ts,
                entrada: n(u, "input_tokens"), cache5m: max(0, total - hora), cache1h: hora, leida: n(u, "cache_read_input_tokens"),
                salida: n(u, "output_tokens"), rapido: u["speed"] as? String == "fast", cerrada: m["stop_reason"] is String, herramientas: usos))
        }
        // Mensajes que has escrito tú: fuera los de subagentes, los internos y los comandos.
        if tipo == "user", !lateral, j["isMeta"] as? Bool != true, j["isCompactSummary"] as? Bool != true, let id = j["uuid"] as? String {
            if let o = (j["origin"] as? [String: Any])?["kind"] as? String, o != "human" { return nil }
            let textos = (m["content"] as? String).map { [$0] } ?? (m["content"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }
            if !textos.isEmpty, textos.allSatisfy(ajeno) { return nil }
            return .turno(Turno(id: id, proyecto: proyecto, sesion: sesion, fecha: ts))
        }
        return nil
    }

    /// Texto que no has escrito tú: comandos y su salida, o solo el contexto que añaden el editor y el navegador.
    static func ajeno(_ texto: String) -> Bool {
        var t = Substring(texto).drop(while: \.isWhitespace)
        while let e = ["ide_opened_file", "ide_selection", "browser_instruction", "system-reminder"].first(where: { t.hasPrefix("<\($0)") }), let fin = t.range(of: "</\(e)>") {
            t = t[fin.upperBound...].drop(while: \.isWhitespace)
        }
        return t.isEmpty || ["<command-", "<local-command-", "<bash-", "<task-notification", "[Request interrupted"].contains { t.hasPrefix($0) }
    }

    private static func contiene(_ b: UnsafeRawBufferPointer, _ s: StaticString) -> Bool {
        guard let base = b.baseAddress else { return false }
        return memmem(base, b.count, s.utf8Start, s.utf8CodeUnitCount) != nil
    }
}

public enum Proyecto {
    /// Carpetas de proyectos que se salen de lo común. «*» al principio: que acabe así. Se ponen con
    /// «defaults write com.damianvidal.miuso carpetasDeProyectos -array "Clientes" "* 2027"».
    nonisolated(unsafe) public static var propias: [String] = []
    private static func esta(_ carpeta: String, en propias: [String]) -> Bool {
        propias.contains { $0.hasPrefix("*") ? $0.count > 1 && carpeta.hasSuffix($0.dropFirst()) : carpeta == $0 }
    }
    private static let comunes: Set = ["projects_local", "projects", "proyectos", "developer", "development", "dev", "github", "gitlab", "git", "repos", "repositories", "code", "src", "work", "workspace", "workspaces", "sites"]

    /// Carpeta de trabajo → nombre corto. Las copias de trabajo cuentan en su proyecto.
    public static func nombre(_ ruta: String, propias: [String] = Proyecto.propias) -> String {
        var p = ruta.split(separator: "/").map(String.init)
        if let i = p.firstIndex(of: ".claude"), i > 0, i + 1 < p.count, p[i + 1] == "worktrees" { p = Array(p[..<i]) }
        if let i = p.firstIndex(of: ".t3"), i + 1 < p.count {
            if p[i + 1] == "scratch" || p[i + 1] == "userdata" { return "Chats sueltos" }
            if i + 2 < p.count { return p[i + 2] }
        }
        if let i = p.firstIndex(where: { esta($0, en: propias) }) { return i + 1 < p.count ? p[i + 1] : p[i] }
        // Dentro de las carpetas donde se suelen guardar los proyectos, cuenta el proyecto y no la subcarpeta.
        if p.count > 2, p[0] == "Users", var i = p.prefix(4).indices.dropFirst(2).first(where: { comunes.contains(p[$0].lowercased()) }), i + 1 < p.count {
            // «Developer/GitHub/web» es «web», no «GitHub».
            while i + 2 < p.count, comunes.contains(p[i + 1].lowercased()) { i += 1 }
            return p[i + 1]
        }
        if p.contains(where: { $0.hasPrefix("scratch-20") }) { return "Chats sueltos" }
        if p.contains("tmp") { return "Temporales" }
        if p.count == 2, p[0] == "Users" { return "Carpeta personal" }
        return p.last ?? "Sin carpeta"
    }
}

/// Lee un archivo línea a línea desde una posición, sin cargarlo entero. Devuelve la posición tras la última línea completa.
func recorrerLineas(_ url: URL, desde: UInt64, _ cuerpo: (UnsafeRawBufferPointer) throws -> Void) throws -> UInt64 {
    let f = try FileHandle(forReadingFrom: url)
    defer { try? f.close() }
    try f.seek(toOffset: desde)
    var posicion = desde
    var resto = Data()
    while let trozo = try f.read(upToCount: 8 << 20), !trozo.isEmpty {
        let buscarDesde = resto.count
        resto.append(trozo)
        let usado = try resto.withUnsafeBytes { b -> Int in
            var inicio = 0, buscar = buscarDesde
            while buscar < b.count, let p = memchr(b.baseAddress! + buscar, 10, b.count - buscar) {
                let fin = b.baseAddress!.distance(to: UnsafeRawPointer(p))
                if fin > inicio { try autoreleasepool { try cuerpo(UnsafeRawBufferPointer(rebasing: b[inicio..<fin])) } }
                inicio = fin + 1
                buscar = inicio
            }
            return inicio
        }
        posicion += UInt64(usado)
        resto = Data(resto.dropFirst(usado))
    }
    return posicion
}
