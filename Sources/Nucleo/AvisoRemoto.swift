import Foundation

/// Un aviso del canal de «Usage for Claude»: el archivo público que su app consulta para enseñar anuncios.
/// Se trata como texto de fuera: solo se guardan título, texto y un enlace https a su web.
public struct AvisoRemoto: Codable, Hashable, Sendable, Identifiable {
    public var titulo: String
    public var texto: String
    public var enlace: URL?
    public var hasta: Date?
    /// Los avisos propios llevan la suya, para que cambiar de idioma no los haga parecer nuevos.
    public var clave: String?
    public var id: String { "aviso:" + (clave ?? titulo) }

    public static let origen = URL(string: "https://amirhayek.dev/ClaudeUsage/remote-config.json")!

    /// Las fechas de los archivos son gregorianas, aunque el Mac use otro calendario.
    public static var gregoriano: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }

    /// Avisos vigentes hoy. Fuera quedan los dirigidos a usuarios de su app (llevan «audience» o versión).
    public static func leer(_ datos: Data, ahora: Date = Date(), calendario cal: Calendar = gregoriano) -> [AvisoRemoto]? {
        guard let j = try? JSONSerialization.jsonObject(with: datos) as? [String: Any], let lista = j["alerts"] as? [[String: Any]] else { return nil }
        func dia(_ v: Any?) -> Date? {
            let p = (v as? String)?.prefix(10).split(separator: "-").compactMap { Int($0) } ?? []
            return p.count == 3 ? cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) : nil
        }
        return lista.compactMap { a in
            guard a["enabled"] as? Bool == true, !["audience", "minAppVersion", "maxAppVersion"].contains(where: { a[$0] is String }),
                  let titulo = a["text"] as? String, !titulo.isEmpty else { return nil }
            if let d = dia(a["startDate"]), ahora < d { return nil }
            let fin = dia(a["endDate"]).flatMap { cal.date(byAdding: .day, value: 1, to: $0) }
            if let fin, ahora >= fin { return nil }
            let url = (a["url"] as? String).flatMap(URL.init(string:)).flatMap { $0.scheme == "https" && $0.host == origen.host ? $0 : nil }
            let texto = (a["dashboardText"] as? String ?? "").replacingOccurrences(of: " Tap to read more.", with: "")
            return AvisoRemoto(titulo: String(titulo.prefix(200)), texto: String(texto.prefix(600)), enlace: url, hasta: fin)
        }
    }

    /// El repositorio público de la app, «usuario/nombre». Sin él no hay avisos propios ni versiones nuevas, y no se consulta nada.
    public static let repositorio: String? = "monchilin81/ai-usage"
    /// Los avisos de esta app: «avisos.json» de su repositorio, solo con lo que aprueba el autor.
    public static let propio = repositorio.flatMap { URL(string: "https://raw.githubusercontent.com/\($0)/main/avisos/avisos.json") }
    public static let descargas = repositorio.flatMap { URL(string: "https://github.com/\($0)/releases/latest") }

    /// La versión publicada («version» en el mismo archivo), solo si es más nueva que esta.
    public static func versionNueva(_ datos: Data, actual: String) -> String? {
        guard let v = (try? JSONSerialization.jsonObject(with: datos) as? [String: Any])?["version"] as? String,
              v.count <= 12, v.wholeMatch(of: /\d+(\.\d+)*/) != nil, v.compare(actual, options: .numeric) == .orderedDescending else { return nil }
        return v
    }

    /// {"avisos":[{"id":"…","desde":"2026-12-21","hasta":"2027-01-03","enlace":"https://…","textos":{"es":{"titulo":"…","texto":"…"},"en":{…}}}]}
    public static func leerPropios(_ datos: Data, ahora: Date = Date(), calendario cal: Calendar = gregoriano) -> [AvisoRemoto]? {
        guard let j = try? JSONSerialization.jsonObject(with: datos) as? [String: Any], let lista = j["avisos"] as? [[String: Any]] else { return nil }
        func dia(_ v: Any?) -> Date? {
            let p = (v as? String)?.split(separator: "-").compactMap { Int($0) } ?? []
            return p.count == 3 ? cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) : nil
        }
        return lista.compactMap { a in
            guard let id = a["id"] as? String, let textos = a["textos"] as? [String: [String: String]],
                  let t = textos[Idioma.actual.rawValue] ?? textos["en"] ?? textos["es"], let titulo = t["titulo"], !titulo.isEmpty else { return nil }
            if let d = dia(a["desde"]), ahora < d { return nil }
            let fin = dia(a["hasta"]).flatMap { cal.date(byAdding: .day, value: 1, to: $0) }
            if let fin, ahora >= fin { return nil }
            let url = (a["enlace"] as? String).flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
            return AvisoRemoto(titulo: String(titulo.prefix(200)), texto: String((t["texto"] ?? "").prefix(600)), enlace: url, hasta: fin, clave: id)
        }
    }
}
