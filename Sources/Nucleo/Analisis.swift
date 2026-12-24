import Foundation

public struct Marca: Hashable, Sendable, Identifiable {
    public var fecha: Date
    public var tipo: Reinicio
    public var id: Date { fecha }
}

extension Ventanas {
    /// Momentos en que se reinició un límite. El programado, a su hora aunque el Mac durmiera.
    public static func reinicios(_ m: [Muestra], limite: String) -> [Marca] {
        zip(m, m.dropFirst()).compactMap { a, b in
            func l(_ x: Muestra) -> Limite { Limite(id: limite, nombre: "", uso: x.uso, reinicio: x.reinicio) }
            guard let t = Motor.reinicio(antes: l(a), ahora: l(b), fecha: b.fecha) else { return nil }
            return Marca(fecha: t == .programado ? min(a.reinicio!, b.fecha) : b.fecha, tipo: t)
        }
    }
    /// Desde cuándo hay lecturas seguidas. Una suelta, a más de dos semanas de la siguiente, no cuenta como historial.
    public static func empiezan(_ m: [Muestra]) -> Date? {
        guard let i = m.indices.last(where: { $0 > 0 && m[$0].fecha.timeIntervalSince(m[$0 - 1].fecha) > 14 * 86400 && $0 < 5 }) else { return m.first?.fecha }
        return m[i].fecha
    }
    /// Quita los puntos intermedios de los tramos planos: la línea se dibuja igual con muchos menos.
    public static func simplificar(_ m: [Muestra]) -> [Muestra] {
        m.indices.filter { i in
            i == 0 || i == m.count - 1 || m[i].uso != m[i - 1].uso || m[i].uso != m[i + 1].uso || !misma(m[i].reinicio, m[i - 1].reinicio) || !misma(m[i].reinicio, m[i + 1].reinicio)
        }.map { m[$0] }
    }
}

public enum Ritmo {
    /// Puntos por hora, con la media de los últimos minutos. Nil si no hay bastantes lecturas.
    public static func porHora(_ m: [Muestra], en t: Date, minutos: Double = 15) -> Double? {
        guard let u = m.last(where: { $0.fecha <= t }), t.timeIntervalSince(u.fecha) < 900 else { return nil }
        let tramo = m.filter { $0.fecha <= u.fecha && $0.fecha >= u.fecha.addingTimeInterval(-minutos * 60 - 120) && Ventanas.misma($0.reinicio, u.reinicio) }
        guard let a = tramo.first, u.fecha.timeIntervalSince(a.fecha) >= 240 else { return nil }
        return max(0, u.uso - a.uso) / (u.fecha.timeIntervalSince(a.fecha) / 3600)
    }
}

/// Resumen del último mes: cómo de lleno va el plan.
public struct Analisis: Equatable, Sendable {
    public enum Encaje: Sendable { case pocosDatos, sobra, holgado, justo, corto }
    public var sesiones = 0, sesionMedia = 0.0
    /// Media de las semanas ya cerradas y vistas hasta el final, y cuántas son.
    public var semanaMedia = 0.0, semanas = 0
    public var alLimite = 0
    /// Media de lo que tarda una sesión en agotarse, entre las que se agotaron.
    public var hastaElLimite: TimeInterval?
    public var diasIntensos = 0, diasLigeros = 0
    public var encaje = Encaje.pocosDatos
    public init() {}

    public static func calcular(sesion: [Muestra], semana: [Muestra], ahora: Date = Date(), calendario cal: Calendar = .current) -> Analisis {
        var a = Analisis()
        let s = Ventanas.picos(sesion).filter { $0.pico > 0 }, w = Ventanas.picos(semana).filter { $0.fin <= ahora && $0.completa }
        a.sesiones = s.count
        if !s.isEmpty { a.sesionMedia = s.map(\.pico).reduce(0, +) / Double(s.count) }
        a.semanas = w.count
        if !w.isEmpty { a.semanaMedia = w.map(\.pico).reduce(0, +) / Double(w.count) }
        let llenas = s.filter { $0.pico >= 99.5 }
        a.alLimite = llenas.count
        let tiempos = llenas.compactMap { v in sesion.first { Ventanas.misma($0.reinicio, v.fin) && $0.uso >= 99.5 }.map { $0.fecha.timeIntervalSince(v.fin.addingTimeInterval(-5 * 3600)) } }
        if !tiempos.isEmpty { a.hastaElLimite = tiempos.reduce(0, +) / Double(tiempos.count) }
        let dias = Dictionary(grouping: sesion.filter { $0.reinicio != nil }) { cal.startOfDay(for: $0.fecha) }.values.map { $0.map(\.uso).max() ?? 0 }
        a.diasIntensos = dias.filter { $0 >= 90 }.count
        a.diasLigeros = dias.filter { $0 < 25 }.count
        // Con menos de dos semanas enteras no se opina, salvo que ya se hayan agotado varias sesiones.
        if a.alLimite >= 4 { a.encaje = .corto }
        else if a.semanas >= 2 { a.encaje = a.semanaMedia >= 70 ? .justo : a.semanaMedia >= 30 ? .holgado : .sobra }
        return a
    }
}

/// Lo que la app deja escrito para los widgets.
public struct DatosWidget: Codable, Sendable {
    public var nombre: String
    public var plan: String?
    public var fecha: Date
    public var limites: [Limite]
    public var restante: Bool
    public var reinicios: Bool
    public var aviso: String?
    /// El widget es otro programa: hay que decirle en qué idioma va.
    public var idioma: Idioma? = Idioma.actual
    public init(nombre: String, plan: String?, fecha: Date, limites: [Limite], restante: Bool, reinicios: Bool, aviso: String?) {
        self.nombre = nombre; self.plan = plan; self.fecha = fecha; self.limites = limites; self.restante = restante; self.reinicios = reinicios; self.aviso = aviso
    }
    public func enMomento(_ t: Date) -> DatosWidget {
        var d = self
        d.limites = limites.map { $0.enMomento(t) }
        if d.limites != limites { d.aviso = nil }
        return d
    }
}
