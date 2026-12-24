import AppKit
import Dibujo
import Nucleo
import Observation
import SwiftUI
import UserNotifications

@main
enum Principal {
    @MainActor static func main() {
        signal(SIGPIPE, SIG_IGN) // Si Claude Code se cierra a medias, falla esa lectura, no la app.
        let app = NSApplication.shared, d = Delegado()
        app.delegate = d
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(d) { app.run() }
    }
}

@MainActor
final class Delegado: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate, UNUserNotificationCenterDelegate {
    private let e = Estado.unico
    private var barra: NSStatusItem!
    private let popover = NSPopover()
    private var panel: NSWindow?
    private var ventanaAjustes: NSWindow?
    private let navegacion = Navegacion()
    private let datos = Datos()
    private let vigilante = Vigilante.unico
    private var animacion: Timer?
    private var ritmoActual = Animacion.chispa
    private var apagada = false, bloqueada = false
    private var idioma = Idioma.actual
    private var tituloPanel: String { "\(marca) – Panel" }

    func applicationDidFinishLaunching(_ n: Notification) {
        UNUserNotificationCenter.current().delegate = self
        NSApp.mainMenu = menu()
        barra = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        barra.button?.target = self
        barra.button?.action = #selector(alternar)
        popover.behavior = .transient
        popover.contentViewController = {
            let c = NSHostingController(rootView: PopoverView(e: e, datos: datos) { [weak self] d in self?.abrir(d) })
            c.sizingOptions = .preferredContentSize
            return c
        }()
        pintar()
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in MainActor.assumeIsolated { self.dibujar() } }
        for v in [true, false] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: v ? NSWorkspace.screensDidSleepNotification : NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { self.apagada = v; self.dibujar() } }
            DistributedNotificationCenter.default().addObserver(forName: Notification.Name(v ? "com.apple.screenIsLocked" : "com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in MainActor.assumeIsolated { self.bloqueada = v; self.dibujar() } }
        }
        // La primera vez se abre el panel: un icono nuevo en la barra es fácil de no ver.
        if e.lectura == nil, !UserDefaults.standard.bool(forKey: "presentada") { abrir(.panel) }
        UserDefaults.standard.set(true, forKey: "presentada")
        Task { await e.mirarPermiso(); e.arrancar() }
        // Para probarla: --panel, --ajustes [pestaña], --popover y --oscuro.
        let a = CommandLine.arguments
        if a.contains("--oscuro") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if a.contains("--panel") { abrir(.panel) }
        if let i = a.firstIndex(of: "--ajustes") { abrir(.ajustes); if a.count > i + 1, let p = Pestana.allCases.first(where: { "\($0)" == a[i + 1] }) { navegacion.pestana = p } }
        if a.contains("--popover") { DispatchQueue.main.asyncAfter(deadline: .now() + 6) { self.alternar() } }
    }

    /// Abrir la app otra vez desde Aplicaciones, o pulsar un widget, enseña el panel.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { abrir(.panel); return false }

    @objc private func alternar() {
        if popover.isShown { return popover.performClose(nil) }
        guard let b = barra.button else { return }
        Task { await datos.cargarLimites(e) }
        popover.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        alDia()
    }
    /// Al abrir algo, si la lectura tiene más de un minuto se vuelve a preguntar.
    private func alDia() {
        if let f = e.lectura?.fecha, Date().timeIntervalSince(f) > 60 { Task { await e.refrescar(); await datos.cargarLimites(e) } }
    }

    func abrir(_ d: Destino) {
        popover.performClose(nil)
        let v: NSWindow
        if d == .panel {
            v = panel ?? ventana(tituloPanel, "panel2", NSSize(width: 960, height: 780), NSSize(width: 760, height: 480), PanelView(e: e, datos: datos) { [weak self] in self?.abrir($0) })
            panel = v
            alDia()
        } else {
            if d == .alertas { navegacion.pestana = .alertas }
            v = ventanaAjustes ?? ventana(tr("Ajustes", "Settings"), "ajustes", NSSize(width: 640, height: 620), NSSize(width: 600, height: 420), AjustesView(e: e, nav: navegacion))
            ventanaAjustes = v
        }
        NSApp.setActivationPolicy(.regular)
        v.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
    private func ventana(_ titulo: String, _ clave: String, _ tam: NSSize, _ minimo: NSSize, _ vista: some View) -> NSWindow {
        let v = NSWindow(contentRect: NSRect(origin: .zero, size: tam), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        v.title = titulo
        v.titlebarAppearsTransparent = true
        v.backgroundColor = NSColor(Color.fondo)
        v.isReleasedWhenClosed = false
        v.contentViewController = NSHostingController(rootView: vista)
        v.setContentSize(tam)
        v.contentMinSize = minimo
        v.delegate = self
        v.center()
        v.setFrameAutosaveName(clave)
        return v
    }
    func windowWillClose(_ n: Notification) {
        let cerrada = n.object as? NSWindow
        if ![panel, ventanaAjustes].contains(where: { $0 != nil && $0 !== cerrada && $0!.isVisible }) { NSApp.setActivationPolicy(.accessory) }
    }
    @objc private func verAjustes() { abrir(.ajustes) }

    // MARK: Icono

    /// Dibuja y vuelve a dibujar cuando cambie algo de lo que ha leído.
    private func pintar() {
        withObservationTracking { dibujar() } onChange: { Task { @MainActor in self.pintar() } }
    }
    private func dibujar() {
        guard let b = barra?.button else { return }
        animar()
        if Idioma.actual != idioma { // Al cambiar de idioma, también el menú y las ventanas.
            idioma = Idioma.actual
            NSApp.mainMenu = menu()
            panel?.title = tituloPanel; ventanaAjustes?.title = tr("Ajustes", "Settings")
        }
        b.image = Icono.imagen(e)
        b.imagePosition = .imageOnly
        b.appearsDisabled = e.vieja
        let problema = e.ajustes.estadoServicio && e.servicio?.bien == false
        let trabajo = e.ajustes.trabajo ? vigilante.principal.map { "\($0.nombre): \($0.estado.texto)\n" } ?? "" : ""
        b.toolTip = trabajo + (e.actual?.limites ?? []).map { "\($0.titulo): \(Formato.uso($0.visto)). \(Formato.reinicio($0.reinicio, .ambos))" }.joined(separator: "\n") + (e.lectura.map { tr("\nActualizado a las \(Formato.hora($0.fecha))", "\nUpdated at \(Formato.hora($0.fecha))") } ?? "") + (problema ? tr("\nClaude tiene problemas ahora mismo", "\nClaude is having problems right now") : "")
        b.setAccessibilityLabel("\(marca). " + (b.toolTip ?? ""))
    }

    /// El icono se mueve solo mientras Claude trabaja, con la pantalla a la vista y si el Mac no pide menos movimiento.
    private func animar() {
        let mover = e.ajustes.trabajo && vigilante.principal?.estado == .trabajando && !apagada && !bloqueada
        guard mover != (animacion != nil) || (mover && ritmoActual != e.ajustes.animacion) else { return }
        animacion?.invalidate(); animacion = nil
        guard mover else { return }
        let ritmo = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : e.ajustes.animacion.ritmo
        ritmoActual = e.ajustes.animacion
        // Un paso por fotograma, sin mirar la hora: así no se repite ni se salta ninguno.
        let t = Timer(timeInterval: 1 / ritmo, repeats: true) { _ in
            MainActor.assumeIsolated { Icono.reloj += 1 / ritmo; if let b = self.barra?.button { b.image = Icono.fija(Icono.imagen(self.e), b.effectiveAppearance) } }
        }
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        animacion = t
    }

    // MARK: Avisos

    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound, .list] }
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async { await MainActor.run { self.abrir(.panel) } }

    private func menu() -> NSMenu {
        let raiz = NSMenu()
        func sub(_ t: String, _ i: [NSMenuItem]) { let m = NSMenu(title: t); i.forEach(m.addItem); let x = NSMenuItem(); x.submenu = m; raiz.addItem(x) }
        let aj = NSMenuItem(title: tr("Ajustes…", "Settings…"), action: #selector(verAjustes), keyEquivalent: ","); aj.target = self
        sub("\(marca)", [aj, .separator(), NSMenuItem(title: tr("Salir de \(marca)", "Quit \(marca)"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        sub(tr("Edición", "Edit"), [NSMenuItem(title: tr("Copiar", "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"), NSMenuItem(title: tr("Pegar", "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")])
        sub(tr("Ventana", "Window"), [NSMenuItem(title: tr("Cerrar", "Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"), NSMenuItem(title: tr("Minimizar", "Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")])
        return raiz
    }
}

enum Icono {
    /// Tiempo de la animación.
    @MainActor static var reloj: TimeInterval = 0
    @MainActor static func imagen(_ e: Estado) -> NSImage {
        let a = e.ajustes, limites = e.actual?.limites ?? [], previstas = e.vigentes
        let elegidos = limites.filter { a.filas.contains($0.id) }
        func valor(_ l: Limite) -> Double { a.restante ? 100 - l.visto : l.visto }
        let textos = elegidos.map { l -> String in
            var t = Formato.uso(valor(l)).replacingOccurrences(of: " ", with: "")
            if let r = l.reinicio, a.reinicioBarra != .no { t += a.reinicioBarra == .cuenta ? tr(" en \(Formato.falta(r))", " in \(Formato.falta(r))") : " \(Formato.hora(r))" }
            return t
        }
        let agota = a.predicciones && limites.contains { l in if case .seAgota = previstas[l.id] { true } else { l.uso >= 100 } }
        let punto: NSColor? = a.estadoServicio && e.servicio?.bien == false ? .systemRed : agota ? .systemOrange : nil
        let t = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? a.animacion.reposo : reloj
        // Sin icono ni números no habría dónde hacer clic: se queda la animación, quieta.
        let sena = Sena.actual(e, .unico, t) ?? (a.icono == .ninguno && textos.isEmpty ? .quieta(a) : nil)
        return dibujar(a.icono, valores: limites.prefix(3).map { valor($0) / 100 }, textos: textos, punto: punto, sena: sena)
    }

    /// Ya pintada, para que macOS no la dibuje varias veces por fotograma.
    static func fija(_ i: NSImage, _ aspecto: NSAppearance) -> NSImage {
        let t = i.size
        guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(t.width * 2), pixelsHigh: Int(t.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return i }
        r.size = t
        aspecto.performAsCurrentDrawingAppearance {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
            i.draw(in: NSRect(origin: .zero, size: t))
            NSGraphicsContext.restoreGraphicsState()
        }
        let f = NSImage(size: t)
        f.addRepresentation(r)
        f.isTemplate = i.isTemplate
        return f
    }

    /// Icono y porcentajes en una sola imagen, con los textos de dos en dos, uno encima de otro.
    static func dibujar(_ estilo: EstiloIcono, valores: [Double], textos: [String], punto: NSColor?, sena: Sena? = nil) -> NSImage {
        let v = (valores.isEmpty ? [0] : valores).map { min(1, max(0, $0)) }
        let alto: CGFloat = 18, dos = textos.count > 1
        let fuente = NSFont.monospacedDigitSystemFont(ofSize: dos ? 9 : 12, weight: dos ? .semibold : .medium)
        let columnas = stride(from: 0, to: textos.count, by: 2).map { Array(textos[$0..<min($0 + 2, textos.count)]) }
        func ancho(_ t: String) -> CGFloat { ceil((t as NSString).size(withAttributes: [.font: fuente]).width) }
        let anchoIcono: CGFloat = estilo == .ninguno ? 0 : 18
        let anchos = columnas.map { $0.map(ancho).max() ?? 0 }
        let fuenteSena = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), color = punto != nil || sena?.color == true
        let antes = anchoIcono + anchos.reduce(0) { $0 + $1 + 5 }
        let hueco: CGFloat = antes > 0 ? 5 : 0 // Sola, la animación no necesita separarse de nada
        let anchoSena: CGFloat = sena.map { hueco + $0.ancho + ($0.texto.isEmpty ? 0 : 4 + ceil(($0.texto as NSString).size(withAttributes: [.font: fuenteSena]).width)) } ?? 0
        let total = antes + anchoSena + (punto == nil ? 0 : 8)
        let img = NSImage(size: NSSize(width: max(total, 8), height: alto), flipped: false) { _ in
            let tinta = color ? NSColor.labelColor.withAlphaComponent(1) : .black, tenue = tinta.withAlphaComponent(0.3)
            func pildora(_ r: NSRect, _ c: NSColor, _ radio: CGFloat) { c.setFill(); NSBezierPath(roundedRect: r, xRadius: radio, yRadius: radio).fill() }
            switch estilo {
            case .barras: // Tres columnas que se llenan de abajo arriba
                for i in 0..<3 {
                    let h: CGFloat = [8, 10.5, 13][i], r = NSRect(x: 1 + CGFloat(i) * 5.7, y: 2.5, width: 4.6, height: h)
                    pildora(r, tenue, 1.4)
                    guard i < v.count, v[i] > 0 else { continue }
                    NSGraphicsContext.saveGraphicsState()
                    NSBezierPath(roundedRect: r, xRadius: 1.4, yRadius: 1.4).addClip()
                    tinta.setFill(); NSRect(x: r.minX, y: r.minY, width: r.width, height: max(1.5, h * v[i])).fill()
                    NSGraphicsContext.restoreGraphicsState()
                }
            case .apiladas: // Una barra tumbada por límite
                let n = min(3, v.count), h: CGFloat = n == 1 ? 5 : n == 2 ? 4.5 : 3.4, hueco: CGFloat = n == 3 ? 1.8 : 2.5
                var y = (alto + CGFloat(n) * h + CGFloat(n - 1) * hueco) / 2 - h
                for x in v.prefix(3) { pildora(NSRect(x: 1, y: y, width: 16, height: h), tenue, h / 2); if x > 0 { pildora(NSRect(x: 1, y: y, width: max(h, 16 * x), height: h), tinta, h / 2) }; y -= h + hueco }
            case .circular: // Reloj que se llena: casi todo el alto de la barra y el relleno pegado al aro, para que se vea sin leer nada
                let c = NSPoint(x: 9, y: 9), aro = NSBezierPath(ovalIn: NSRect(x: 1.35, y: 1.35, width: 15.3, height: 15.3))
                aro.lineWidth = 1.7; tinta.setStroke(); aro.stroke()
                if v[0] > 0 { let p = NSBezierPath(); p.move(to: c); p.appendArc(withCenter: c, radius: 7.4, startAngle: 90, endAngle: 90 - 360 * min(0.9999, v[0]), clockwise: true); p.close(); tinta.setFill(); p.fill() }
            case .ninguno: break
            }
            var x = anchoIcono + (estilo == .ninguno ? 0 : 5)
            for (i, col) in columnas.enumerated() {
                for (f, t) in col.enumerated() {
                    let h = (t as NSString).size(withAttributes: [.font: fuente]).height
                    let y = col.count == 2 ? (f == 0 ? 9 : 0) + (9 - h) / 2 : (alto - h) / 2
                    (t as NSString).draw(at: NSPoint(x: x + anchos[i] - ancho(t), y: y), withAttributes: [.font: fuente, .foregroundColor: tinta])
                }
                x += anchos[i] + 5
            }
            if let sena {
                sena.dibujo(NSRect(x: antes + hueco, y: 0, width: sena.ancho, height: 18), tinta)
                let t = sena.texto as NSString, atr: [NSAttributedString.Key: Any] = [.font: fuenteSena, .foregroundColor: tinta]
                if !sena.texto.isEmpty { t.draw(at: NSPoint(x: antes + hueco + 4 + sena.ancho, y: (alto - t.size(withAttributes: atr).height) / 2), withAttributes: atr) }
            }
            if let punto { punto.setFill(); NSBezierPath(ovalIn: NSRect(x: total - 6, y: 6, width: 6, height: 6)).fill() }
            return true
        }
        img.isTemplate = !color // Con algo de color no puede ser plantilla.
        return img
    }
}
