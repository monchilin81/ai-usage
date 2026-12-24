import AppKit
import Dibujo
import Nucleo
import SwiftUI

enum Destino { case panel, ajustes, alertas }

struct PopoverView: View {
    @Bindable var e: Estado
    var datos: Datos
    var abrir: (Destino) -> Void
    @State private var copiado = false

    var body: some View {
        // Se redibuja cada 30 s para que las cuentas atrás no se queden viejas.
        TimelineView(.periodic(from: .now, by: 30)) { _ in contenido }
            .id(e.ajustes.idioma).frame(width: 320 * max(1, e.ajustes.escala)).environment(\.escala, e.ajustes.escala)
    }

    private var contenido: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let l = e.actual {
                Respuesta(consejo: e.consejo(l)).padding(.horizontal, 4)
                VStack(alignment: .leading, spacing: e.ajustes.vista == .detallada ? 16 : 13) {
                    if e.ajustes.vista == .grafica, let w = l.limite(Limite.semana), w.reinicio != nil {
                        GraficaVentana(limite: w, muestras: datos.muestras[w.id] ?? [], prediccion: e.ajustes.predicciones ? e.vigentes[w.id] : nil, ahora: l.fecha, compacta: true).frame(height: 120)
                    }
                    ForEach(l.visibles) { FilaLimite(e: e, limite: $0, minima: e.ajustes.vista != .detallada) }
                    if let x = l.extra { FilaExtra(x: x) }
                }.caja()
                HStack(spacing: 8) {
                    Actualizado(e: e, fecha: l.fecha)
                    Spacer(minLength: 0)
                    BotonIcono(copiado ? "checkmark" : "doc.on.doc", tr("Copiar los límites como imagen", "Copy the limits as an image")) { copiar() }
                    BotonIcono("arrow.clockwise", tr("Actualizar", "Refresh"), gira: e.actualizando) { Task { await e.refrescar() } }.disabled(e.actualizando).keyboardShortcut("r")
                }.foregroundStyle(.secondary).padding(.horizontal, 4)
            } else if e.fallo == nil {
                HStack { ProgressView().controlSize(.small); Text(tr("Leyendo tus límites…", "Reading your limits…")).letra(12).foregroundStyle(.secondary) }.caja()
            }
            Avisos(e: e, breve: true)
            if e.ajustes.trabajo { ConversacionesView() }
            if let p = e.indexando { ProgressView(value: p) { Text(tr("Leyendo tu historial…", "Reading your history…")).letra(11) }.padding(.horizontal, 4) } else { hoy }
            Divider()
            HStack(spacing: 12) {
                Button { abrir(.panel) } label: { Text(tr("Abrir el panel", "Open the panel")).letra(13, .medium).foregroundStyle(Color.acento).contentShape(.rect) }.buttonStyle(.plain)
                Spacer()
                BotonIcono("gearshape", tr("Ajustes", "Settings")) { abrir(.ajustes) }
                BotonIcono("power", tr("Salir de \(marca)", "Quit \(marca)")) { NSApp.terminate(nil) }
            }.foregroundStyle(.secondary).padding(.horizontal, 4)
        }
        .padding(14)
    }

    /// En qué se ha ido hoy, en una línea.
    @ViewBuilder private var hoy: some View {
        let j = e.hoy.filter { Calendar.current.isDateInToday($0.dia) }, s = j.reduce(0) { $0 + $1.segundos }, p = Actividad.porProyecto(j).sorted { $0.segundos > $1.segundos }.prefix(2)
        if s >= 60 {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Hoy, cerca de \(Formato.horas(s)) con Claude Code", "Today, about \(Formato.horas(s)) with Claude Code")).letra(12, .medium)
                Text(p.map { "\(Proyecto.visible($0.nombre)), \(Formato.horas($0.segundos))" }.joined(separator: " · ")).letra(11).foregroundStyle(.secondary).lineLimit(1)
            }.padding(.horizontal, 4)
        }
    }

    private func copiar() {
        guard Imagen.copiarLimites(e) else { return }
        copiado = true
        Task { try? await Task.sleep(for: .seconds(1.5)); copiado = false }
    }
}

/// De cuándo son las cifras. Siempre a la vista.
struct Actualizado: View {
    var e: Estado, fecha: Date
    var body: some View {
        Text(e.actualizando ? tr("Actualizando…", "Refreshing…") : tr("Actualizado \(Formato.hace(fecha))", "Updated \(Formato.hace(fecha))")).letra(11).monospacedDigit().foregroundStyle(.secondary)
            .help(tr("Última lectura de tus límites", "Last reading of your limits") + ": " + Formato.hora(fecha))
    }
}

struct FilaExtra: View {
    var x: Extra
    var body: some View {
        HStack {
            Text(tr("Uso adicional", "Extra usage")).foregroundStyle(.secondary)
            Spacer()
            let g = x.gastado.formatted(.currency(code: x.moneda).locale(Formato.locale))
            Text(x.tope.map { tr("\(g) de \($0.formatted(.currency(code: x.moneda).locale(Formato.locale)))", "\(g) of \($0.formatted(.currency(code: x.moneda).locale(Formato.locale)))") } ?? g).fontWeight(.semibold)
        }.letra(12)
    }
}

enum Imagen {
    @MainActor static func dibujar(_ v: some View, oscuro: Bool? = nil) -> NSImage? {
        let o = oscuro ?? (NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        let r = ImageRenderer(content: v.background(Color.fondo).environment(\.colorScheme, o ? .dark : .light))
        r.scale = 2
        var i: NSImage?
        NSAppearance(named: o ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance { i = r.nsImage }
        return i
    }
    @MainActor private static func pegar(_ i: NSImage?) -> Bool {
        guard let i else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.writeObjects([i])
    }
    @MainActor static func copiarLimites(_ e: Estado) -> Bool {
        guard let l = e.actual else { return false }
        return pegar(dibujar(VStack(alignment: .leading, spacing: 14) {
            HStack { Text(e.ajustes.nombre).letra(14, .bold); Spacer(); Text(l.fecha.formatted(.dateTime.day().month().hour().minute().locale(Formato.locale))).letra(11).foregroundStyle(.secondary) }
            ForEach(l.visibles) { FilaLimite(e: e, limite: $0) }
        }.padding(20).frame(width: 360)))
    }
    @MainActor static func resumen(_ e: Estado, _ d: Datos) -> some View { AhoraView(e: e, datos: d, imagen: true).padding(24).frame(width: 820) }
    @MainActor static func copiarResumen(_ e: Estado, _ d: Datos) -> Bool { pegar(dibujar(resumen(e, d))) }
}
