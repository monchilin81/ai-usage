import AppKit
import Nucleo
import SwiftUI

extension Color {
    package init(_ claro: Int, _ oscuro: Int) {
        self.init(nsColor: NSColor(name: nil) { a in
            let h = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? oscuro : claro
            return NSColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: 1)
        })
    }
    package static let acento = Color(0xcf7354, 0xd97757)
    package static let azul = Color(0x2a7de1, 0x3d8bfd)
    package static let semanal = Color(0xc8623f, 0xd97757)
    package static let modelo = Color(0xb13fd0, 0xc04ddf)
    package static let aviso = Color(0xb97a00, 0xf2c037)
    package static let critico = Color(0xc93434, 0xf0605a)
    package static let bien = Color(0x178a2c, 0x3ec95a)
    package static let rejilla = Color(0xe4e4e4, 0x3a3a3a)
    package static let fondo = Color(0xffffff, 0x1e1e1e)
    package static let tarjeta = Color(0xf6f6f6, 0x282828)
    /// Para distinguir proyectos, siempre en este orden (comprobado para daltonismo). El resto, en gris.
    package static let serie = [Color(0x257de0, 0x338ced), Color(0xf47230, 0xe76624), Color(0x00b894, 0x00a888), Color(0xf2a600, 0xd28e05), Color(0xee7fac, 0xe24d8b)]
    package static let otros = Color(0xb4b4b4, 0x6e6e6e)
    package static func deLimite(_ id: String) -> Color { id == Limite.sesion ? .azul : id == Limite.semana ? .semanal : .modelo }
}

package enum Reloj: String, Codable, CaseIterable, Sendable { case sistema, h24, h12 }

package enum Formato {
    package static var locale: Locale { Locale(identifier: [.en: "en_US", .ca: "ca_ES", .fr: "fr_FR", .de: "de_DE"][Idioma.actual] ?? "es_ES") }
    /// «10 %» en español, «10%» en inglés.
    package static func pct(_ n: Int) -> String { tr("\(n) %", "\(n)%") }
    /// Lo cambia Ajustes, siempre desde el hilo principal.
    nonisolated(unsafe) package static var reloj = Reloj.sistema
    package static var doce: Bool { reloj == .h12 || reloj == .sistema && DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == true }

    package static func porcentaje(_ v: Double) -> String { v > 0 && v < 1 ? "<" + pct(1) : pct(Int(v.rounded())) }
    /// Un límite, como lo enseña Claude: siempre hacia arriba.
    package static func uso(_ v: Double) -> String { pct(Int(Limite.entero(v))) }
    package static func ritmo(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(1)).locale(locale)) + tr(" %/h", "%/h") }
    package static func dinero(_ v: Double) -> String {
        let n = v.formatted(.number.precision(.fractionLength(v < 100 ? 2 : 0)).locale(locale))
        return tr("\(n) $", "$\(n)")
    }
    package static func compacto(_ n: Int) -> String {
        n < 10_000 ? n.formatted(.number.locale(locale)) : Double(n).formatted(.number.notation(.compactName).precision(.significantDigits(1...3)).locale(locale))
    }
    package static func hora(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d), h = c.hour ?? 0, m = String(format: "%02d", c.minute ?? 0)
        return doce ? "\((h + 11) % 12 + 1):\(m) \(h < 12 ? tr("a. m.", "AM") : tr("p. m.", "PM"))" : "\(h):\(m)"
    }
    package static func diaCorto(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).locale(locale)) }
    package static func diaSemana(_ d: Date) -> String { d.formatted(.dateTime.weekday(.abbreviated).locale(locale)) }
    /// «a las 17:30», «mañana a las 9:00», «el dom 27 a las 20:00».
    package static func momento(_ d: Date) -> String {
        let c = Calendar.current
        if c.isDateInToday(d) { return tr("a las \(hora(d))", "at \(hora(d))") }
        if c.isDateInTomorrow(d) { return tr("mañana a las \(hora(d))", "tomorrow at \(hora(d))") }
        return tr("el \(d.formatted(.dateTime.weekday(.abbreviated).day().locale(locale))) a las \(hora(d))", "on \(diaSemana(d)), \(diaCorto(d)) at \(hora(d))")
    }
    package static func falta(_ d: Date, _ ahora: Date = Date()) -> String { duracion(d.timeIntervalSince(ahora)) }
    package static func duracion(_ t: TimeInterval) -> String {
        let m = max(0, Int((t / 60).rounded(.up)))
        if m >= 1440 { return "\(m / 1440) \(m < 2880 ? tr("día", "day") : tr("días", "days")) \(m % 1440 / 60) h" }
        return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min"
    }
    package static func hace(_ d: Date, _ ahora: Date = Date()) -> String {
        let m = Int(ahora.timeIntervalSince(d) / 60)
        return m < 1 ? tr("ahora", "just now") : m < 60 ? tr("hace \(m) min", "\(m) min ago") : m < 1440 ? tr("hace \(m / 60) h", "\(m / 60) h ago") : tr("hace \(m / 1440) d", "\(m / 1440) d ago")
    }
    package static func reinicio(_ d: Date?, _ e: EstiloReinicio, _ ahora: Date = Date()) -> String {
        guard let d else { return tr("Empieza cuando uses Claude", "Starts when you use Claude") }
        switch e {
        case .cuenta: return tr("Se reinicia en \(falta(d, ahora))", "Resets in \(falta(d, ahora))")
        case .hora: return tr("Se reinicia \(momento(d))", "Resets \(momento(d))")
        case .ambos: return tr("Se reinicia en \(falta(d, ahora)) (\(diaSemana(d)), \(hora(d)))", "Resets in \(falta(d, ahora)) (\(diaSemana(d)), \(hora(d)))")
        }
    }
}

package enum EstiloReinicio: String, Codable, CaseIterable, Sendable { case cuenta = "Cuenta atrás", hora = "Hora", ambos = "Las dos" }

/// Barra de uso. La marca señala el tiempo de la ventana que ya ha pasado.
package struct Barra: View {
    var valor: Double, color: Color, alto: CGFloat, marca: Double?, punto: Bool
    package init(valor: Double, color: Color = .acento, alto: CGFloat = 6, marca: Double? = nil, punto: Bool = false) {
        self.valor = min(1, max(0, valor)); self.color = color; self.alto = alto; self.marca = marca; self.punto = punto
    }
    package var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.22)).frame(height: alto)
                if valor > 0 { Capsule().fill(color).frame(width: max(alto, g.size.width * valor), height: alto) }
                if let marca {
                    if punto { Circle().fill(.primary).frame(width: alto - 1, height: alto - 1).offset(x: (g.size.width - alto) * marca) }
                    else { Capsule().fill(.primary).frame(width: 2, height: alto + 6).offset(x: (g.size.width - 2) * marca) }
                }
            }.frame(height: g.size.height)
        }.frame(height: alto)
    }
}

// MARK: Widgets

package enum FormaWidget: String, CaseIterable, Sendable { case anillos, barras, ancho }

package struct VistaWidget: View {
    var d: DatosWidget?, forma: FormaWidget, ahora: Date
    package init(_ d: DatosWidget?, _ forma: FormaWidget, ahora: Date) { self.d = d?.enMomento(ahora); self.forma = forma; self.ahora = ahora }

    package var body: some View {
        if let d, !d.limites.isEmpty {
            switch forma {
            case .anillos: anillos(d)
            case .barras: lista(d, Array(d.limites.prefix(2)), ancho: false)
            case .ancho: lista(d, Array(d.limites.prefix(3)), ancho: true)
            }
        } else {
            VStack(spacing: 6) { Image(systemName: "chart.bar.fill").foregroundStyle(Color.acento); Text(tr("Abre \(marca) para ver tus límites", "Open \(marca) to see your limits")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func valor(_ l: Limite, _ d: DatosWidget) -> Double { d.restante ? 100 - l.visto : l.visto }
    private func cabecera(_ d: DatosWidget) -> some View {
        Text([d.nombre, d.plan].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 11, weight: .semibold)).lineLimit(1)
    }
    private func anillos(_ d: DatosWidget) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            cabecera(d)
            ZStack {
                ForEach(Array(d.limites.prefix(2).enumerated()), id: \.1.id) { i, l in
                    Circle().stroke(Color.acento.opacity(0.22), lineWidth: 9).padding(4.5 + CGFloat(i) * 13)
                    Circle().trim(from: 0, to: max(0.001, valor(l, d) / 100)).stroke(Color.acento, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90)).padding(4.5 + CGFloat(i) * 13)
                }
                VStack(spacing: 0) {
                    Text(Formato.uso(valor(d.limites[0], d))).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.acento).minimumScaleFactor(0.7).lineLimit(1)
                    Text(Idioma.actual == .de ? d.limites[0].corto : d.limites[0].corto.lowercased()).font(.system(size: 9)).foregroundStyle(.secondary)
                }.frame(width: 58)
            }.aspectRatio(1, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: .infinity)
        }.accessibilityElement(children: .ignore).accessibilityLabel(d.limites.map { "\($0.titulo), \(Formato.uso(valor($0, d)))" }.joined(separator: ". "))
    }
    private func lista(_ d: DatosWidget, _ ls: [Limite], ancho: Bool) -> some View {
        VStack(alignment: .leading, spacing: ls.count > 2 ? 5 : 8) {
            HStack { cabecera(d); if ancho { Spacer(); pie(d) } }
            ForEach(ls) { l in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(ancho ? l.titulo : l.corto).font(.system(size: 11, weight: .medium))
                        if ancho { Spacer() }
                        Text(Formato.uso(valor(l, d))).font(.system(size: 12, weight: .bold)).foregroundStyle(Color.acento)
                    }
                    Barra(valor: valor(l, d) / 100, alto: 5)
                    if d.reinicios, ls.count < 3 { Text(Formato.reinicio(l.reinicio, ancho ? .ambos : .cuenta, ahora)).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(1) }
                }
            }
            if ancho, let a = d.aviso { Label(a, systemImage: "exclamationmark.triangle.fill").font(.system(size: 10, weight: .medium)).foregroundStyle(Color.acento).lineLimit(1) }
            Spacer(minLength: 0)
            if !ancho { pie(d) }
        }
    }
    private func pie(_ d: DatosWidget) -> some View { Label(Formato.hace(d.fecha, ahora), systemImage: "clock").font(.system(size: 9.5)).foregroundStyle(.secondary).labelStyle(.titleAndIcon) }
}
