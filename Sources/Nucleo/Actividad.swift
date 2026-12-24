import Foundation

/// Lo que has hecho en un proyecto un día concreto. De aquí sale todo el historial de actividad.
public struct Jornada: Hashable, Sendable {
    public var dia: Date
    public var proyecto: String
    public var segundos: Double
    public var coste: Double
    public var mensajes: Int
    public init(dia: Date, proyecto: String, segundos: Double = 0, coste: Double = 0, mensajes: Int = 0) {
        self.dia = dia; self.proyecto = proyecto; self.segundos = segundos; self.coste = coste; self.mensajes = mensajes
    }
}

public struct Suceso: Sendable {
    public var fecha: Date, proyecto: String, coste: Double, mensaje: Bool
    public init(fecha: Date, proyecto: String, coste: Double, mensaje: Bool) { self.fecha = fecha; self.proyecto = proyecto; self.coste = coste; self.mensaje = mensaje }
}

public enum Actividad {
    /// Una pausa más larga que esto no cuenta como tiempo con Claude.
    public static let pausa: TimeInterval = 600

    /// Reparte el tiempo entre proyectos sin contarlo dos veces: si llevas tres conversaciones a la vez,
    /// cada tramo va al proyecto que da la siguiente señal. La suma es siempre tiempo real de reloj.
    public static func jornadas(_ sucesos: [Suceso], calendario cal: Calendar = .current) -> [Jornada] {
        struct Clave: Hashable { var dia: Date, proyecto: String }
        var r: [Clave: Jornada] = [:]
        var previo: Date?, dia = Date.distantPast, fin = Date.distantPast
        for s in sucesos.sorted(by: { $0.fecha < $1.fecha }) {
            if s.fecha >= fin { dia = cal.startOfDay(for: s.fecha); fin = cal.date(byAdding: .day, value: 1, to: dia)! }
            let k = Clave(dia: dia, proyecto: s.proyecto)
            var j = r[k] ?? Jornada(dia: dia, proyecto: s.proyecto)
            if let p = previo, s.fecha.timeIntervalSince(p) <= pausa { j.segundos += s.fecha.timeIntervalSince(max(p, dia)) }
            j.coste += s.coste
            if s.mensaje { j.mensajes += 1 }
            r[k] = j
            previo = s.fecha
        }
        return r.values.sorted { ($0.dia, $1.coste, $0.proyecto) < ($1.dia, $0.coste, $1.proyecto) }
    }

    public struct Suma: Hashable, Sendable, Identifiable {
        public var nombre: String
        public var segundos = 0.0, coste = 0.0, mensajes = 0, dias = 0
        /// Parte del gasto total, de 0 a 100.
        public var parte = 0.0
        public var id: String { nombre }
    }
    /// Totales por proyecto, del que más gasta al que menos.
    public static func porProyecto(_ j: [Jornada]) -> [Suma] {
        let total = max(j.reduce(0) { $0 + $1.coste }, .leastNonzeroMagnitude)
        return Dictionary(grouping: j, by: \.proyecto).map { n, x in
            let c = x.reduce(0) { $0 + $1.coste }
            return Suma(nombre: n, segundos: x.reduce(0) { $0 + $1.segundos }, coste: c, mensajes: x.reduce(0) { $0 + $1.mensajes }, dias: x.count, parte: 100 * c / total)
        }.sorted { ($0.coste, $1.nombre) > ($1.coste, $0.nombre) }
    }
}

/// La frase de arriba: si puedes seguir o no, y qué hacer.
public struct Consejo: Equatable, Sendable {
    public enum Tono: Sendable { case bien, ojo, parado }
    public var tono: Tono, titulo: String, detalle: String

    public static func dar(_ l: Lectura, _ p: [String: Prediccion], ahora: Date, momento: (Date) -> String, duracion: (TimeInterval) -> String) -> Consejo {
        let sesion = l.limite(Limite.sesion), semana = l.limite(Limite.semana)
        func vuelve(_ x: Limite) -> String { x.reinicio.map { tr("Vuelve \(momento($0)), en \(duracion($0.timeIntervalSince(ahora))).", "Resets \(momento($0)), in \(duracion($0.timeIntervalSince(ahora))).") } ?? "" }
        func n(_ v: Double) -> Int { Int(v.rounded()) }
        if let w = semana, w.uso >= 100 { return Consejo(tono: .parado, titulo: tr("Has agotado la semana", "You've used up the week"), detalle: vuelve(w)) }
        if let s = sesion, s.uso >= 100 { return Consejo(tono: .parado, titulo: tr("Has agotado la sesión", "You've used up the session"), detalle: vuelve(s)) }
        // Lo que puedes gastar cada día para llegar justo al reinicio.
        let dias = semana?.reinicio.map { $0.timeIntervalSince(ahora) / 86400 } ?? 0
        let alDia = semana.flatMap { w in dias >= 1 ? n((100 - w.uso) / dias) : nil }
        if let s = sesion, case .seAgota(let d) = p[s.id], let r = s.reinicio, d < r {
            return Consejo(tono: .ojo, titulo: tr("La sesión se agota \(momento(d))", "The session runs out \(momento(d))"), detalle: tr("A este ritmo esperarías \(duracion(r.timeIntervalSince(d))) hasta el reinicio.", "At this pace you'd wait \(duracion(r.timeIntervalSince(d))) for the reset."))
        }
        if let w = semana, case .seAgota(let d) = p[w.id] {
            return Consejo(tono: .ojo, titulo: tr("La semana no te llega", "The week won't last"), detalle: tr("Se acabaría \(momento(d)).", "It would run out \(momento(d)).") + (alDia.map { tr(" Para llegar, no pases del \($0) % al día.", " To make it, stay under \($0)% a day.") } ?? ""))
        }
        if let x = l.limites.first(where: { $0.id != Limite.sesion && $0.id != Limite.semana && $0.uso >= 100 }) {
            return Consejo(tono: .ojo, titulo: tr("Has agotado \(x.titulo)", "You've used up \(x.titulo)"), detalle: tr("Puedes seguir con otros modelos. ", "You can carry on with other models. ") + vuelve(x))
        }
        guard let w = semana, let r = w.reinicio else { return Consejo(tono: .bien, titulo: tr("Puedes seguir", "You can carry on"), detalle: tr("Aún no ha empezado la semana.", "The week hasn't started yet.")) }
        guard let alDia else { return Consejo(tono: .bien, titulo: tr("Vas bien", "You're fine"), detalle: tr("Te queda un \(n(100 - w.visto)) % y la semana se reinicia \(momento(r)).", "You have \(n(100 - w.visto))% left and the week resets \(momento(r)).")) }
        // Muy por debajo del ritmo justo: aprovecha.
        let sobra = (w.transcurrido(ahora) ?? 0) * 100 - w.uso > 25
        return Consejo(tono: .bien, titulo: sobra ? tr("Vas muy sobrado", "You have plenty left") : tr("Vas bien", "You're fine"), detalle: tr("Te da para un \(alDia) % al día hasta \(momento(r)).", "You can use \(alDia)% a day. It resets \(momento(r))."))
    }
}
