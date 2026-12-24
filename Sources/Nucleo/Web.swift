import Foundation

/// Un aviso publicado en el blog de «Usage for Claude» (Amir Hayek). Solo título, resumen y enlace al original.
public struct Noticia: Codable, Hashable, Sendable, Identifiable {
    public var titulo: String
    public var resumen: String
    public var fecha: Date
    public var enlace: URL
    public var etiquetas: [String]
    public var id: URL { enlace }

    public static let origen = URL(string: "https://amirhayek.dev/ClaudeUsage/blog/")!

    /// Lee las tarjetas del blog. Deja fuera las novedades de su app y lo que solo trata de Codex.
    public static func leer(_ html: String) -> [Noticia] {
        html.components(separatedBy: "class=\"post-card\"").dropFirst().compactMap { trozo in
            let t = trozo.components(separatedBy: "</a>")[0]
            guard let ruta = entre(t, "href=\"", "\""), let url = URL(string: ruta, relativeTo: origen)?.absoluteURL,
                  url.scheme == "https", url.host == origen.host,
                  let titulo = entre(t, "<h3>", "</h3>"), let dia = entre(t, "datetime=\"", "\""),
                  let fecha = Fechas.leer(dia + "T12:00:00Z") else { return nil }
            let etiquetas = t.components(separatedBy: "<span class=\"tag\">").dropFirst().map { limpiar($0.components(separatedBy: "</span>")[0]) }
            if etiquetas.contains("#changelog") || etiquetas.contains("#codex") { return nil }
            return Noticia(titulo: limpiar(titulo), resumen: limpiar(entre(t, "<p>", "</p>") ?? ""), fecha: fecha, enlace: url, etiquetas: etiquetas)
        }
    }
    private static func entre(_ s: String, _ a: String, _ b: String) -> String? {
        guard let i = s.range(of: a), let f = s.range(of: b, range: i.upperBound..<s.endIndex) else { return nil }
        return String(s[i.upperBound..<f.lowerBound])
    }
    private static func limpiar(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (a, b) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&rsquo;", "’"), ("&nbsp;", " "), ("&amp;", "&")] { t = t.replacingOccurrences(of: a, with: b) }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Estado oficial de Claude (status.claude.com).
public struct Servicio: Equatable, Sendable {
    public struct Incidencia: Equatable, Sendable, Identifiable {
        public var id: String
        public var nombre: String
        public var detalle: String
        public var enlace: URL?
    }
    public var afectados: [String]
    public var incidencias: [Incidencia]
    public var bien: Bool { afectados.isEmpty && incidencias.isEmpty }

    static let vigilados = ["claude.ai", "Claude API (api.anthropic.com)", "Claude Code", "Claude Cowork"]

    public static func leer(_ datos: Data) -> Servicio? {
        guard let j = try? JSONSerialization.jsonObject(with: datos) as? [String: Any], let comps = j["components"] as? [[String: Any]] else { return nil }
        let malos = comps.compactMap { c -> String? in
            guard let n = c["name"] as? String, vigilados.contains(n), let e = c["status"] as? String, e != "operational" else { return nil }
            let estado = ["degraded_performance": tr("va lento", "slow"), "partial_outage": tr("caída parcial", "partial outage"), "major_outage": tr("caído", "down"), "under_maintenance": tr("en mantenimiento", "under maintenance")][e] ?? e
            return "\(n.components(separatedBy: " (")[0]): \(estado)"
        }
        let inc = (j["incidents"] as? [[String: Any]] ?? []).compactMap { i -> Incidencia? in
            guard let id = i["id"] as? String, let n = i["name"] as? String else { return nil }
            // Una incidencia que solo toca servicios que no se vigilan (AWS, Foundry…) no interesa.
            let toca = (i["components"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
            if !toca.isEmpty, !toca.contains(where: vigilados.contains) { return nil }
            let ultimo = (i["incident_updates"] as? [[String: Any]])?.first?["body"] as? String ?? ""
            return Incidencia(id: id, nombre: n, detalle: ultimo, enlace: URL(string: "https://status.claude.com/incidents/\(id)"))
        }
        return Servicio(afectados: malos, incidencias: inc)
    }
}
