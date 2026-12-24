import AppKit
import Dibujo
import Nucleo
import Observation
import SwiftUI

/// Mira qué conversaciones de Claude Code están abiertas y qué hacen. Solo lee: no cambia nada en la configuración de Claude Code.
@MainActor @Observable
final class Vigilante {
    static let unico = Vigilante()
    var lista: [Conversacion] = []
    var turnos = Turnos()
    var faena: Faena?
    @ObservationIgnored private var reloj: Timer?
    @ObservationIgnored private var lector = LectorConversaciones(Vigilante.carpeta)
    @ObservationIgnored private var registros: [String: URL] = [:]
    @ObservationIgnored private var leido: (URL, Date)?
    @ObservationIgnored private var apps: [Int32: NSRunningApplication?] = [:]
    @ObservationIgnored private var conTexto = false
    @ObservationIgnored private var sonido = SonidoFin.no
    /// Para probarla con conversaciones inventadas: --sesiones <carpeta>.
    private static let carpeta: URL = {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--sesiones"), a.count > i + 1 { return URL(filePath: a[i + 1]) }
        return URL.homeDirectory.appending(path: ".claude/sessions")
    }()

    var principal: Conversacion? { .principal(lista) }
    func inicio(_ c: Conversacion) -> Date { turnos.inicio[c.id] ?? c.desde }

    func aplicar(_ a: Ajustes) {
        conTexto = a.trabajoTexto; sonido = a.sonidoFin
        if a.trabajo, reloj == nil {
            let t = Timer(timeInterval: 1, repeats: true) { _ in MainActor.assumeIsolated { Vigilante.unico.mirar() } }
            t.tolerance = 0.2
            RunLoop.main.add(t, forMode: .common)
            reloj = t
        } else if !a.trabajo, reloj != nil {
            reloj?.invalidate(); reloj = nil
            lista = []; turnos = Turnos(); faena = nil
        }
        if a.trabajo { mirar() }
    }

    private func mirar() {
        let c = lector.leer()
        var t = turnos
        let fin = t.mirar(c)
        // Solo se escribe lo que cambia: cada cambio redibuja.
        if t != turnos { turnos = t }
        if c != lista { lista = c; let pids = Set(c.map(\.pid)); apps = apps.filter { pids.contains($0.key) } }
        if let s = sonido.minimo, fin.contains(where: { $0 >= s }) { (Fotogramas.sonido ?? NSSound(named: "Glass"))?.play() }
        let f = conTexto ? principal.flatMap { $0.estado == .trabajando ? mirarFaena($0) : nil } : nil
        if f != faena { faena = f }
    }

    private func mirarFaena(_ c: Conversacion) -> Faena? {
        let fm = FileManager.default
        if registros[c.id] == nil {
            let nombre = "\(c.id).jsonl", carpeta = String(c.carpeta.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
            let directo = Fuentes.registros.appending(path: "\(carpeta)/\(nombre)")
            registros[c.id] = fm.fileExists(atPath: directo.path) ? directo
                : (try? fm.contentsOfDirectory(at: Fuentes.registros, includingPropertiesForKeys: nil))?.lazy.map { $0.appending(path: nombre) }.first { fm.fileExists(atPath: $0.path) }
        }
        guard let u = registros[c.id], let m = (try? fm.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date else { return .pensando }
        if let l = leido, l == (u, m) { return faena }
        leido = (u, m)
        return Faena.leer(u) ?? faena ?? .pensando
    }

    /// La app donde está la conversación: el terminal, el editor o Claude. Se busca quién abrió el proceso, sin pedir permisos.
    func app(_ c: Conversacion) -> NSRunningApplication? {
        if let a = apps[c.pid] { return a }
        var pid = c.pid, r: NSRunningApplication?
        for _ in 0..<15 {
            guard let p = Proceso(pid)?.padre, p > 1 else { break }
            pid = p
            if let a = NSRunningApplication(processIdentifier: p), a.activationPolicy == .regular { r = a; break }
        }
        apps[c.pid] = .some(r)
        return r
    }
    func abrir(_ c: Conversacion) {
        guard let u = app(c)?.bundleURL else { return }
        NSWorkspace.shared.openApplication(at: u, configuration: .init())
    }
}

enum SonidoFin: Int, Codable, CaseIterable {
    case no = -1, siempre = 0, uno = 60, cinco = 300, quince = 900
    var minimo: TimeInterval? { self == .no ? nil : TimeInterval(rawValue) }
    var nombre: String {
        switch self {
        case .no: tr("No", "No")
        case .siempre: tr("Siempre", "Always")
        case .uno: tr("Si tarda más de 1 min", "If it takes over 1 min")
        case .cinco, .quince: tr("Si tarda más de \(rawValue / 60) min", "If it takes over \(rawValue / 60) min")
        }
    }
}

/// Los fotogramas que vienen con la app («Recursos/animaciones», con sus créditos). Si se quitan, se usan los dibujos de aquí.
@MainActor enum Fotogramas {
    private static let carpeta = Bundle.main.resourceURL?.appending(path: "animaciones")
    private static var leidos: [String: [NSImage]] = [:]
    static func de(_ n: String) -> [NSImage] {
        if let f = leidos[n] { return f }
        let u = carpeta.flatMap { try? FileManager.default.contentsOfDirectory(at: $0.appending(path: n), includingPropertiesForKeys: nil) } ?? []
        let f = u.filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { NSImage(contentsOf: $0) }.filter { $0.size.height > 0 }
        leidos[n] = f
        return f
    }
    /// Un sonido propio para el final, si se pone en la carpeta de datos.
    static let sonido: NSSound? = { let s = NSSound(contentsOf: Fuentes.carpeta.appending(path: "terminar.mp3"), byReference: true); s?.volume = 0.7; return s }()
}

/// Cómo se mueve el icono mientras Claude trabaja, en un cuadro de 18 puntos de alto.
enum Animacion: String, Codable, CaseIterable {
    case chispa = "Chispa", signos = "Signos", cangrejo = "Cangrejo", orbita = "Órbita"
    static let naranja = NSColor(srgbRed: 0.85, green: 0.47, blue: 0.34, alpha: 1), ambar = NSColor(srgbRed: 0.98, green: 0.73, blue: 0.16, alpha: 1)

    private var archivo: String { switch self { case .chispa: "chispa"; case .signos: "signos"; case .cangrejo: "cangrejo"; case .orbita: "orbita" } }
    /// Fotogramas por segundo.
    var ritmo: Double { switch self { case .chispa: 9; case .signos: 12; case .cangrejo: 12.5; case .orbita: 15 } }
    /// El momento que se enseña parada: los signos empiezan siendo un punto casi invisible.
    var reposo: TimeInterval { self == .signos ? 0.38 : 0 }
    @MainActor var ancho: CGFloat { Fotogramas.de(archivo).first.map { 18 * $0.size.width / $0.size.height } ?? 18 }

    @MainActor func dibujar(_ t: TimeInterval, en r: NSRect, _ tinta: NSColor) {
        let propio = self == .cangrejo && tinta == Self.naranja // El cangrejo naranja trae sus colores
        let f = Fotogramas.de(self == .cangrejo && !propio ? "cangrejo-barra" : archivo)
        if !f.isEmpty, let g = NSGraphicsContext.current?.cgContext {
            g.beginTransparencyLayer(in: r, auxiliaryInfo: nil)
            f[Int(t * ritmo + 0.5) % f.count].draw(in: r)
            if !propio { tinta.setFill(); r.fill(using: .sourceAtop) }
            g.endTransparencyLayer()
            return
        }
        let c = NSPoint(x: r.midX, y: r.midY)
        tinta.setFill(); tinta.setStroke()
        func punto(_ p: NSPoint, _ radio: CGFloat) { NSBezierPath(ovalIn: NSRect(x: p.x - radio, y: p.y - radio, width: radio * 2, height: radio * 2)).fill() }
        switch self {
        case .chispa: // Rayos que se estiran y encogen por turnos
            let p = NSBezierPath()
            p.lineWidth = 1.7; p.lineCapStyle = .round
            for i in 0..<11 {
                let a = Double(i) / 11 * 2 * .pi + t * 0.35, largo = 6.6 + 1.2 * sin(t * 5 + Double(i * 4 % 11) / 11 * 2 * .pi)
                p.move(to: c); p.line(to: NSPoint(x: c.x + cos(a) * largo, y: c.y + sin(a) * largo))
            }
            p.stroke()
        case .signos: // Los asteriscos del terminal, uno detrás de otro
            let signos = ["✻", "✽", "✶", "✳", "✢"], paso = t / 0.76, i = Int(paso) % signos.count, dentro = paso - paso.rounded(.down)
            let s = max(0.15, min(1, min(dentro, 1 - dentro) / 0.3))
            let texto = NSAttributedString(string: signos[i], attributes: [.font: NSFont.systemFont(ofSize: 18 * s), .foregroundColor: tinta])
            let caja = texto.boundingRect(with: .zero, options: .usesDeviceMetrics)
            texto.draw(with: NSRect(x: c.x - caja.midX, y: c.y - caja.midY, width: 0, height: 0), options: .usesDeviceMetrics)
        case .cangrejo: // Un bicho de cuadraditos que va y viene
            let n = Int(t * 7), abre = n % 2 == 0, x0 = r.minX + 1.5 + CGFloat([0, 1, 2, 1][n / 2 % 4]) - 1, y0 = r.minY + 2.5
            let filas = [abre ? "#.........#" : "...........", abre ? "#.#######.#" : "#.#######.#", "###.###.###", "..#######..", "..#######..", abre ? ".#..#.#..#." : "..#.#.#.#.."]
            for (f, fila) in filas.enumerated() { for (k, q) in fila.enumerated() where q == "#" { NSRect(x: x0 + CGFloat(k) * 1.5, y: y0 + CGFloat(filas.count - 1 - f) * 2, width: 1.5, height: 2).fill() } }
        case .orbita: // Tres puntos que giran, se juntan y se separan
            let radio = 4.2 + 1.9 * sin(t * 2.2)
            for i in 0..<3 { let a = t * 3.6 + Double(i) * 2 * .pi / 3; punto(NSPoint(x: c.x + cos(a) * radio, y: c.y + sin(a) * radio), 2.1) }
        }
    }
    /// Claude te espera: disco ámbar con una exclamación. Quieto, y distinto del punto pequeño de los límites.
    static func espera(en r: NSRect) {
        let c = NSPoint(x: r.midX, y: r.midY)
        ambar.setFill(); NSBezierPath(ovalIn: NSRect(x: c.x - 7.5, y: c.y - 7.5, width: 15, height: 15)).fill()
        NSColor.black.withAlphaComponent(0.85).setFill()
        NSBezierPath(roundedRect: NSRect(x: c.x - 1, y: c.y - 0.9, width: 2, height: 5.6), xRadius: 1, yRadius: 1).fill()
        NSBezierPath(ovalIn: NSRect(x: c.x - 1.1, y: c.y - 4.6, width: 2.2, height: 2.2)).fill()
    }
}

/// Lo que se pone en la barra junto a los límites cuando Claude trabaja o te espera.
struct Sena {
    var color: Bool, texto: String, ancho: CGFloat = 18
    var dibujo: (NSRect, NSColor) -> Void

    @MainActor static func actual(_ e: Estado, _ v: Vigilante, _ t: TimeInterval) -> Sena? {
        let a = e.ajustes
        guard a.trabajo, let c = v.principal else { return nil }
        if c.estado.esperaAlgo { return Sena(color: true, texto: a.trabajoTexto ? c.estado.texto : "") { r, _ in Animacion.espera(en: r) } }
        let texto = [a.trabajoTexto ? (v.faena ?? .pensando).texto : nil, a.trabajoTiempo ? transcurrido(v.inicio(c)) : nil].compactMap { $0 }.joined(separator: " ")
        return Sena(color: a.animacionNaranja, texto: texto, ancho: a.animacion.ancho) { r, tinta in a.animacion.dibujar(t, en: r, a.animacionNaranja ? Animacion.naranja : tinta) }
    }
    /// La animación parada, para cuando no hay nada más en la barra.
    @MainActor static func quieta(_ a: Ajustes) -> Sena {
        Sena(color: a.animacionNaranja, texto: "", ancho: a.animacion.ancho) { r, tinta in a.animacion.dibujar(a.animacion.reposo, en: r, a.animacionNaranja ? Animacion.naranja : tinta) }
    }
    /// «6m 17s», como en Claude Code. Desde una hora, sin segundos.
    static func transcurrido(_ d: Date, _ ahora: Date = Date()) -> String {
        let s = max(0, Int(ahora.timeIntervalSince(d)))
        return s >= 3600 ? "\(s / 3600)h \(s / 60 % 60)m" : s >= 60 ? "\(s / 60)m \(s % 60)s" : "\(s)s"
    }
}
extension Conversacion.Estado {
    var texto: String {
        switch self {
        case .libre: tr("Ha terminado", "Done")
        case .trabajando: tr("Trabajando", "Working")
        case .permiso: tr("Espera tu permiso", "Needs your permission")
        case .respuesta: tr("Espera tu respuesta", "Needs your answer")
        }
    }
}

// MARK: En el popover

struct ConversacionesView: View {
    var v = Vigilante.unico
    var body: some View {
        let c = Conversacion.visibles(v.lista, ahora: Date())
        if !c.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Conversaciones", "Conversations")).letra(11).foregroundStyle(.secondary).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
                ForEach(c.prefix(6)) { FilaConversacion(v: v, c: $0) }
                if c.count > 6 { Text(tr("y \(c.count - 6) más", "and \(c.count - 6) more")).letra(11).foregroundStyle(.secondary).padding(.horizontal, 4) }
            }
        }
    }
}
private struct FilaConversacion: View {
    var v: Vigilante, c: Conversacion
    @State private var encima = false
    var body: some View {
        let app = v.app(c)
        Button { v.abrir(c) } label: {
            HStack(spacing: 7) {
                Group {
                    switch c.estado {
                    case .trabajando: ProgressView().controlSize(.small).scaleEffect(0.75)
                    case .permiso, .respuesta: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.black.opacity(0.85), Color(nsColor: Animacion.ambar)).letra(13)
                    case .libre: Image(systemName: "checkmark").foregroundStyle(.secondary).letra(10, .semibold)
                    }
                }.frame(width: 16, height: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.nombre).letra(12, c.estado == .libre ? .regular : .medium).foregroundStyle(c.estado == .libre ? .secondary : .primary).lineLimit(1).truncationMode(.tail)
                    // Debajo, qué espera y en qué app está: al lado le quitarían sitio al nombre.
                    let nota = [c.estado.esperaAlgo ? c.estado.texto : nil, app?.localizedName].compactMap { $0 }.joined(separator: " · ")
                    if !nota.isEmpty { Text(nota).letra(11).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 4)
                if c.estado == .trabajando { TimelineView(.periodic(from: .now, by: 1)) { _ in Text(Sena.transcurrido(v.inicio(c))).letra(11).monospacedDigit().foregroundStyle(.secondary) } }
            }.padding(.horizontal, 4).padding(.vertical, 4).background(encima && app != nil ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6)).contentShape(.rect)
        }.buttonStyle(.plain).onHover { encima = $0 }
            .help(app?.localizedName.map { tr("Abrir \($0)", "Open \($0)") + "\n" + c.carpeta } ?? c.carpeta)
            .accessibilityElement(children: .ignore).accessibilityLabel("\(c.nombre). \(c.estado.texto)").accessibilityAddTraits(app == nil ? [] : .isButton)
    }
}

// MARK: En ajustes

struct TrabajoAjustes: View {
    @Bindable var e: Estado
    var body: some View {
        Bloque(tr("Claude trabajando", "Claude at work")) {
            Interruptor(tr("Mostrar si Claude Code está trabajando", "Show when Claude Code is working"), tr("Una animación junto al icono mientras trabaja y un aviso ámbar si espera tu permiso o tu respuesta. Tus conversaciones abiertas salen en el popover.", "An animation next to the icon while it works, and an amber sign if it needs your permission or your answer. Your open conversations appear in the popover."), $e.ajustes.trabajo)
            if e.ajustes.trabajo {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("Animación", "Animation")).letra(13)
                    HStack(spacing: 6) {
                        ForEach(Animacion.allCases, id: \.self) { x in
                            let elegida = x == e.ajustes.animacion
                            Button { e.ajustes.animacion = x } label: {
                                VStack(spacing: 5) {
                                    MuestraAnimacion(x: x, naranja: e.ajustes.animacionNaranja).frame(width: x.ancho, height: 18)
                                    Text(x.visible).letra(11).foregroundStyle(elegida ? .primary : .secondary)
                                }.frame(maxWidth: .infinity).padding(.vertical, 8).background(elegida ? Color.acento.opacity(0.16) : .clear, in: .rect(cornerRadius: 7))
                                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(elegida ? Color.acento : .clear, lineWidth: 1.5)).contentShape(.rect)
                            }.buttonStyle(.plain).accessibilityAddTraits(elegida ? .isSelected : [])
                        }
                    }.padding(4).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.1)))
                }
                Divider()
                Linea(tr("Color", "Color")) { Selector(opciones: [true, false], elegida: $e.ajustes.animacionNaranja) { $0 ? tr("Naranja", "Orange") : tr("Como la barra", "Match the bar") } }
                Divider()
                Interruptor(tr("Mostrar el tiempo", "Show the time"), tr("Lo que lleva con lo que le has pedido.", "How long it's been on your request."), $e.ajustes.trabajoTiempo)
                Divider()
                Interruptor(tr("Mostrar qué hace", "Show what it's doing"), tr("Editando, leyendo, buscando…", "Editing, reading, searching…"), $e.ajustes.trabajoTexto)
                Divider()
                Linea(tr("Sonido al terminar", "Sound when it finishes")) { Picker("", selection: $e.ajustes.sonidoFin) { ForEach(SonidoFin.allCases, id: \.self) { Text($0.nombre) } }.labelsHidden().fixedSize() }
            }
        }
    }
}
private struct MuestraAnimacion: View {
    var x: Animacion, naranja: Bool
    @Environment(\.accessibilityReduceMotion) private var quieto
    @Environment(\.controlActiveState) private var ventana
    var body: some View {
        // Solo se mueven con la ventana delante: dejarla abierta detrás gastaba un 15 % de un núcleo.
        TimelineView(.animation(minimumInterval: 0.1, paused: quieto || ventana == .inactive)) { t in
            let s = t.date.timeIntervalSinceReferenceDate
            Image(nsImage: NSImage(size: NSSize(width: x.ancho, height: 18), flipped: false) { r in x.dibujar(quieto ? x.reposo : s, en: r, naranja ? Animacion.naranja : NSColor.labelColor.withAlphaComponent(1)); return true })
        }
    }
}
