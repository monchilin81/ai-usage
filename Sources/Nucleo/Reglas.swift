import Foundation

/// Una alerta que configura el usuario.
public struct Regla: Codable, Hashable, Sendable, Identifiable {
    public enum Tipo: String, Codable, CaseIterable, Sendable { case sube, baja, reinicio, ritmo, antes, servicio, noticia }
    public var id = UUID()
    public var tipo: Tipo
    public var limite: String = Limite.sesion
    /// Porcentaje (sube, baja) o minutos (antes).
    public var valor: Double = 90
    /// Solo en «antes»: avisar únicamente si queda al menos este porcentaje.
    public var quedaMinimo: Double = 0
    public var activa = true
    public init(tipo: Tipo, limite: String = Limite.sesion, valor: Double = 90, quedaMinimo: Double = 0, activa: Bool = true) {
        self.tipo = tipo; self.limite = limite; self.valor = valor; self.quedaMinimo = quedaMinimo; self.activa = activa
    }
    public static let iniciales = [
        Regla(tipo: .sube, limite: Limite.sesion, valor: 90),
        Regla(tipo: .sube, limite: Limite.semana, valor: 90),
        Regla(tipo: .reinicio, limite: Limite.semana),
        Regla(tipo: .servicio),
        Regla(tipo: .noticia),
        Regla(tipo: .ritmo, limite: Limite.semana, activa: false),
        Regla(tipo: .antes, limite: Limite.sesion, valor: 30, quedaMinimo: 25, activa: false),
    ]
}

public struct Notificacion: Equatable, Sendable {
    public var titulo: String
    public var texto: String
    public init(titulo: String, texto: String) { self.titulo = titulo; self.texto = texto }
}

public enum Reinicio: Equatable, Sendable { case programado, anticipado }

public enum Motor {
    /// ¿Se ha reiniciado el límite entre estas dos lecturas?
    public static func reinicio(antes a: Limite, ahora b: Limite, fecha: Date) -> Reinicio? {
        guard let fin = a.reinicio, !(Ventanas.misma(a.reinicio, b.reinicio) && b.uso >= a.uso - 5) else { return nil }
        if fin <= fecha.addingTimeInterval(120) { return Ventanas.misma(a.reinicio, b.reinicio) ? nil : .programado }
        // El uso solo puede bajar dentro de una ventana si Anthropic la reinicia antes de tiempo.
        return b.uso < a.uso - 5 ? .anticipado : nil
    }

    /// Avisos que tocan entre dos lecturas. «hechos» recuerda en qué ventana saltó cada regla, para no repetir.
    public static func evaluar(antes: Lectura?, ahora: Lectura, reglas: [Regla], predicciones: [String: Prediccion], hechos: inout [String: Date], hora: (Date) -> String) -> [Notificacion] {
        var r: [Notificacion] = []
        for regla in reglas where regla.activa {
            guard let l = ahora.limite(regla.limite) else { continue }
            let previo = antes?.limite(regla.limite)
            let clave = regla.id.uuidString
            func una(_ n: @autoclosure () -> Notificacion) {
                let fin = l.reinicio ?? .distantPast
                if let h = hechos[clave], Ventanas.misma(h, fin) { return }
                hechos[clave] = fin
                r.append(n())
            }
            let uso = tr("\(Int(l.visto)) %", "\(Int(l.visto))%")
            let cuando = l.reinicio.map { tr("Se reinicia \(hora($0)).", "Resets \(hora($0)).") } ?? ""
            switch regla.tipo {
            case .sube:
                if l.visto >= regla.valor { una(Notificacion(titulo: "\(l.nombre): \(uso)", texto: tr("Has pasado del \(Int(regla.valor)) %. \(cuando)", "You've passed \(Int(regla.valor))%. \(cuando)"))) }
            case .baja:
                if let previo, previo.visto >= regla.valor, l.visto < regla.valor {
                    r.append(Notificacion(titulo: "\(l.nombre): \(uso)", texto: tr("Ha bajado del \(Int(regla.valor)) %. Ya puedes seguir.", "It's below \(Int(regla.valor))%. You can carry on.")))
                }
            case .reinicio:
                if let previo, let tipo = reinicio(antes: previo, ahora: l, fecha: ahora.fecha) {
                    r.append(Notificacion(titulo: tr("\(l.nombre): reiniciada", "\(l.nombre): reset"), texto: (tipo == .anticipado ? tr("Se ha reiniciado antes de lo previsto. ", "It reset earlier than expected. ") : "") + tr("Ibas por el \(Int(previo.visto)) %. Ahora, \(uso).", "You were at \(Int(previo.visto))%. Now, \(uso).")))
                }
            case .ritmo:
                if case .seAgota(let d) = predicciones[l.id] { una(Notificacion(titulo: tr("\(l.nombre): vas muy rápido", "\(l.nombre): you're going very fast"), texto: tr("A este ritmo la agotas \(hora(d)). \(cuando)", "At this pace you'll use it up \(hora(d)). \(cuando)"))) }
            case .antes:
                if let fin = l.reinicio {
                    let falta = fin.timeIntervalSince(ahora.fecha)
                    if falta > 0, falta <= regla.valor * 60, 100 - l.visto >= regla.quedaMinimo {
                        una(Notificacion(titulo: tr("\(l.nombre): se reinicia en \(Int((falta / 60).rounded(.up))) min", "\(l.nombre): resets in \(Int((falta / 60).rounded(.up))) min"), texto: tr("Te queda el \(Int(100 - l.visto)) % por usar.", "You have \(Int(100 - l.visto))% left to use.")))
                    }
                }
            case .servicio, .noticia: break
            }
        }
        return r
    }
}
