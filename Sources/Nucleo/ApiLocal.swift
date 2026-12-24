import Foundation

/// API local de solo lectura, con las mismas rutas y campos que la de «Usage for Claude».
/// Aquí está la lógica, sin red: recibe la petición en bruto y devuelve la respuesta.
public enum ApiLocal {
    public static let maximo = 8192

    /// Nil si la petición aún no ha llegado entera.
    public static func responder(_ peticion: Data, puerto: Int, lectura: Lectura?, nombre: String, arranque: Date, ahora: Date = Date()) -> Data? {
        guard peticion.range(of: Data("\r\n\r\n".utf8)) != nil else {
            return peticion.count >= maximo ? http(431, error("too_large", tr("Petición demasiado larga", "Request too long"))) : nil
        }
        let lineas = String(decoding: peticion, as: UTF8.self).components(separatedBy: "\r\n")
        let partes = lineas[0].split(separator: " ")
        var cabeceras: [String: String] = [:]
        for l in lineas.dropFirst() {
            if l.isEmpty { break }
            guard let i = l.firstIndex(of: ":") else { continue }
            cabeceras[l[..<i].lowercased()] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces)
        }
        guard partes.count == 3 else { return http(400, error("bad_request", tr("Petición no válida", "Invalid request"))) }
        // Una web abierta en el navegador podría intentar leer esto: se exige que pregunten por este Mac y se rechaza lo que venga de una página.
        guard ["127.0.0.1:\(puerto)", "localhost:\(puerto)"].contains(cabeceras["host"] ?? ""), cabeceras["origin"] == nil,
              ["none", "same-origin", nil].contains(cabeceras["sec-fetch-site"]) else {
            return http(403, error("forbidden", tr("Solo se puede consultar desde este Mac, no desde una página web", "Only available from this Mac, not from a web page")))
        }
        guard partes[0] == "GET" else { return http(405, error("method_not_allowed", tr("Solo se admite GET", "Only GET is supported"))) }

        let plan = lectura?.plan?.capitalized
        let cuenta: [String: Any] = ["uuid": NSNull(), "organizationId": NSNull(), "email": NSNull(), "name": NSNull(), "customName": nombre, "displayName": nombre,
                                     "plan": plan ?? NSNull(), "provider": "claude", "active": true, "needsSignIn": lectura == nil]
        let iso = ISO8601DateFormatter()
        func fecha(_ d: Date?) -> Any { d.map { iso.string(from: $0) } ?? NSNull() }
        func ventana(_ l: Limite) -> [String: Any] {
            ["available": true, "percentUsed": l.visto, "percentRemaining": max(0, 100 - l.visto), "resetsAt": fecha(l.reinicio),
             "resetsInSeconds": l.reinicio.map { max(0, Int($0.timeIntervalSince(ahora))) } ?? NSNull()]
        }
        let ruta = String(partes[1].split(separator: "?", omittingEmptySubsequences: false)[0])
        switch ruta {
        case "/health": return http(200, ["ok": true, "lastUpdated": fecha(lectura?.fecha), "uptimeSeconds": Int(ahora.timeIntervalSince(arranque))])
        case "/account": return http(200, cuenta)
        case "/accounts": return http(200, ["accounts": [cuenta]])
        case "/session", "/weekly", "/opus", "/usage":
            guard let l = lectura else { return http(503, error("no_data", tr("Aún no hay ninguna lectura", "No reading yet"))) }
            var r: [String: Any] = ["lastUpdated": fecha(l.fecha), "source": "claude-code", "account": cuenta]
            if ruta == "/usage" {
                r["limits"] = l.limites.map { x in ventana(x).merging(["id": x.id, "name": x.nombre]) { $1 } }
                return http(200, r)
            }
            let elegido = ruta == "/session" ? l.limite(Limite.sesion) : ruta == "/weekly" ? l.limite(Limite.semana) : l.limites.first { $0.nombre.contains("Opus") }
            guard let elegido else {
                return http(404, error("window_unavailable", tr("Claude no da ese límite en esta cuenta", "Claude doesn't report that limit for this account")).merging(["available": false]) { $1 })
            }
            r.merge(ventana(elegido)) { $1 }
            return http(200, r)
        default: return http(404, error("not_found", tr("Ruta desconocida", "Unknown path")))
        }
    }

    private static func error(_ codigo: String, _ mensaje: String) -> [String: Any] { ["error": codigo, "message": mensaje] }
    private static func http(_ codigo: Int, _ cuerpo: [String: Any]) -> Data {
        let j = (try? JSONSerialization.data(withJSONObject: cuerpo, options: [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes])) ?? Data()
        let texto = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found", 405: "Method Not Allowed", 431: "Request Header Fields Too Large", 503: "Service Unavailable"][codigo] ?? ""
        return Data("HTTP/1.1 \(codigo) \(texto)\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: \(j.count)\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n".utf8) + j
    }
}
