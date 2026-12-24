import Foundation

/// El nombre de la app, en un solo sitio.
public let marca = "AI Usage"

public enum Idioma: String, Codable, CaseIterable, Sendable {
    case sistema, es, ca, en, fr, de
    /// El idioma en uso, nunca «sistema». Lo cambia Ajustes, siempre desde el hilo principal.
    nonisolated(unsafe) public static var actual = Idioma.sistema.real
    /// El primero de los del Mac que tenga la app. Si no hay ninguno, inglés.
    public var real: Idioma {
        guard self == .sistema else { return self }
        return Locale.preferredLanguages.lazy.compactMap { Idioma(rawValue: String($0.prefix(2))) }.first ?? .en
    }
    public var nombre: String {
        switch self {
        case .sistema: tr("Sistema", "System")
        case .es: "Español"
        case .ca: "Català"
        case .en: "English"
        case .fr: "Français"
        case .de: "Deutsch"
        }
    }
}

/// Un texto con huecos: guarda aparte lo que va dentro para poder colocarlo en otro idioma.
public struct Frase: ExpressibleByStringInterpolation {
    var clave: String, huecos: [String]
    public init(stringLiteral v: String) { clave = v; huecos = [] }
    public init(stringInterpolation t: Trozos) { clave = t.clave; huecos = t.huecos }
    public struct Trozos: StringInterpolationProtocol {
        var clave = "", huecos: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ t: String) { clave += t }
        public mutating func appendInterpolation<T>(_ v: T) { clave += "{\(huecos.count)}"; huecos.append("\(v)") }
    }
    func rellenar(_ plantilla: String) -> String {
        guard !huecos.isEmpty else { return plantilla }
        // De un solo paso: lo que se mete en un hueco no se vuelve a mirar.
        var r = "", resto = plantilla[...]
        while let a = resto.firstIndex(of: "{"), let b = resto[a...].firstIndex(of: "}") {
            r += resto[..<a]
            if let n = Int(resto[resto.index(after: a)..<b]), huecos.indices.contains(n) { r += huecos[n] } else { r += resto[a...b] }
            resto = resto[resto.index(after: b)...]
            // «el 23 dic.» o «5:30 p. m.» al final de una frase: un punto, no dos.
            if r.hasSuffix("."), resto.hasPrefix(".") { resto = resto.dropFirst() }
        }
        return r + resto
    }
}

/// Español e inglés van juntos, donde se usan. Los demás idiomas salen de Traducciones.swift, buscando por el texto inglés.
public func tr(_ es: @autoclosure () -> Frase, _ en: @autoclosure () -> Frase) -> String {
    let f = Idioma.actual == .es ? es() : en()
    return f.rellenar(traducido(f.clave))
}
/// Un texto inglés, en el idioma en uso. Si faltara la traducción, se queda en inglés.
private func traducido(_ en: String) -> String {
    switch Idioma.actual {
    case .ca: Traducciones.tabla[en]?[0] ?? en
    case .fr: Traducciones.tabla[en]?[1] ?? en
    case .de: Traducciones.tabla[en]?[2] ?? en
    default: en
    }
}

extension RawRepresentable where RawValue == String {
    /// Las opciones se guardan con su nombre en español y se enseñan en el idioma elegido.
    public var visible: String { Idioma.actual == .es ? rawValue : traducido(opciones[rawValue] ?? rawValue) }
}
private let opciones = [
    "Ahora": "Now", "Historial": "History", "Proyectos": "Projects", "Novedades": "News", "Semana": "Week", "Mes": "Month", "Todo": "All",
    "Barras": "Bars", "Apiladas": "Stacked", "Circular": "Circle", "Ninguno": "None", "Cuenta atrás": "Countdown", "Reloj": "Clock", "Hora": "Time", "Las dos": "Both",
    "Detallada": "Detailed", "Mínima": "Minimal", "Gráfica": "Chart", "Vista": "View", "Cuenta": "Account", "Alertas": "Alerts", "Datos": "Data", "Acerca de": "About",
    "Barra de menús": "Menu bar", "Progreso": "Progress", "Hora y texto": "Time and text", "Popover": "Popover", "Widgets": "Widgets", "No": "No",
    "Chispa": "Spark", "Signos": "Glyphs", "Cangrejo": "Crab", "Órbita": "Orbit",
]

extension Proyecto {
    /// Los nombres que pone la app se traducen al enseñarlos. Los tuyos, nunca.
    public static func visible(_ nombre: String) -> String {
        // «Chats sueltos» se confundía con los chats de claude.ai: se guarda así, pero se enseña como «Sin proyecto».
        if Idioma.actual == .es { return nombre == "Chats sueltos" ? "Sin proyecto" : nombre }
        return propios[nombre].map(traducido) ?? nombre
    }
}
private let propios = ["Chats sueltos": "No project", "Temporales": "Temporary", "Carpeta personal": "Home folder", "Sin carpeta": "No folder", "Otros": "Other"]
