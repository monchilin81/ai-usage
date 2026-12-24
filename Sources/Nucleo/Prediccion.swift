import Foundation

public struct Muestra: Hashable, Sendable {
    public var fecha: Date
    public var uso: Double
    public var reinicio: Date?
    public init(fecha: Date, uso: Double, reinicio: Date?) { self.fecha = fecha; self.uso = uso; self.reinicio = reinicio }
}

public enum Prediccion: Equatable, Sendable {
    case sinDatos
    /// A este ritmo no se agota: uso previsto al reiniciarse.
    case holgado(alFinal: Double)
    /// A este ritmo se agota antes de reiniciarse.
    case seAgota(Date)
    case agotado

    /// Ritmo reciente (última hora en la sesión, último día en la semana). Sin bastantes muestras, la media de la ventana.
    public static func calcular(_ l: Limite, muestras: [Muestra], ahora: Date) -> Prediccion {
        if l.uso >= 100 { return .agotado }
        guard let fin = l.reinicio, fin > ahora else { return .sinDatos }
        let inicio = fin.addingTimeInterval(-l.duracion)
        let pasado = ahora.timeIntervalSince(inicio)
        let tramo: TimeInterval = l.id == Limite.sesion ? 3600 : 86400
        guard pasado >= tramo / 6 else { return .sinDatos }
        var ritmo = l.uso / pasado
        let recientes = muestras.filter { $0.fecha >= max(inicio, ahora.addingTimeInterval(-tramo)) && $0.fecha <= ahora && Ventanas.misma($0.reinicio, fin) }
        if let a = recientes.first, ahora.timeIntervalSince(a.fecha) >= tramo / 3 {
            ritmo = max(0, l.uso - a.uso) / ahora.timeIntervalSince(a.fecha)
        }
        let previsto = l.uso + ritmo * fin.timeIntervalSince(ahora)
        if previsto < 100 { return .holgado(alFinal: previsto) }
        return .seAgota(ahora.addingTimeInterval((100 - l.uso) / ritmo))
    }
}

public struct Ventana: Hashable, Sendable, Identifiable {
    public var fin: Date
    public var pico: Double
    /// La última lectura que hay de ella.
    public var vista: Date
    public var id: Date { fin }
    /// Si se ha visto casi hasta el final: el uso solo sube, así que el pico es el de verdad. Si no, pudo ser mayor.
    public var completa: Bool { fin.timeIntervalSince(vista) < 6 * 3600 }
}

public enum Ventanas {
    /// Las horas de reinicio bailan unos segundos entre lecturas: se toleran 10 minutos.
    public static func misma(_ a: Date?, _ b: Date?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return abs(a.timeIntervalSince(b)) < 600
    }
    /// Uso máximo de cada ventana (cada sesión o cada semana).
    public static func picos(_ muestras: [Muestra]) -> [Ventana] {
        var r: [Ventana] = []
        for m in muestras {
            guard let fin = m.reinicio else { continue }
            if let u = r.last, misma(u.fin, fin) { r[r.count - 1].pico = max(u.pico, m.uso); r[r.count - 1].vista = m.fecha } else { r.append(Ventana(fin: fin, pico: m.uso, vista: m.fecha)) }
        }
        return r
    }
}

extension Prediccion {
    /// Uso previsto en un momento futuro, si se mantiene el ritmo.
    public func uso(en t: Date, de l: Limite, ahora: Date) -> Double? {
        let falta = t.timeIntervalSince(ahora)
        switch self {
        case .holgado(let f): return l.reinicio.map { l.uso + (f - l.uso) * falta / max(1, $0.timeIntervalSince(ahora)) }
        case .seAgota(let d): return min(100, l.uso + (100 - l.uso) * falta / max(1, d.timeIntervalSince(ahora)))
        case .sinDatos, .agotado: return nil
        }
    }
}
extension Limite {
    /// Nombre para los títulos: «Sesión actual», «Límite semanal», «Fable».
    public var titulo: String {
        if id == Limite.sesion { return tr("Sesión actual", "Current session") }
        if id == Limite.semana { return tr("Límite semanal", "Weekly limit") }
        guard let i = nombre.firstIndex(of: "("), nombre.last == ")" else { return nombre }
        return String(nombre[nombre.index(after: i)...].dropLast())
    }
    public var corto: String { id == Limite.sesion ? tr("Sesión", "Session") : id == Limite.semana ? tr("Semana", "Week") : titulo }
}
