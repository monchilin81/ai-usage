import AppKit
import Dibujo
import Nucleo
import SwiftUI
import UniformTypeIdentifiers

struct PanelView: View {
    @Bindable var e: Estado
    @Bindable var datos: Datos
    var abrir: (Destino) -> Void
    @State private var copiado = false

    var body: some View {
        VStack(spacing: 0) {
            barra.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12)
            Divider()
            ScrollView {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    Group {
                        switch datos.hoja {
                        case .ahora: AhoraView(e: e, datos: datos)
                        case .historial: HistorialView(e: e, datos: datos)
                        case .proyectos: ProyectosView(e: e, datos: datos)
                        case .novedades: NovedadesView(e: e)
                        }
                    }
                }.padding(24).frame(maxWidth: 940).frame(maxWidth: .infinity)
            }
        }
        .id(e.ajustes.idioma).background(Color.fondo).environment(\.escala, e.ajustes.escala)
        .task(id: e.revision) { await datos.cargar(e) }
        .task(id: datos.dias) { await datos.cargarDetalle(e) }
    }

    private var barra: some View {
        HStack(spacing: 14) {
            Selector(opciones: Hoja.allCases, elegida: $datos.hoja) { h in h == .novedades && !e.sinLeer.isEmpty ? "\(h.visible) (\(e.sinLeer.count))" : h.visible }
            Spacer()
            // Cada 30 s, para que «hace 1 min» no se quede parado.
            if let l = e.lectura { TimelineView(.periodic(from: .now, by: 30)) { _ in Actualizado(e: e, fecha: l.fecha) } }
            BotonIcono("arrow.clockwise", tr("Actualizar", "Refresh"), gira: e.actualizando) { Task { await e.refrescar() } }.disabled(e.actualizando).keyboardShortcut("r")
            BotonIcono(copiado ? "checkmark" : "doc.on.doc", tr("Copiar el resumen como imagen", "Copy the summary as an image")) {
                copiado = Imagen.copiarResumen(e, datos)
                Task { try? await Task.sleep(for: .seconds(1.5)); copiado = false }
            }.disabled(e.lectura == nil)
            BotonIcono("gearshape", tr("Ajustes", "Settings")) { abrir(.ajustes) }
        }
    }
}

// MARK: Ahora

/// ¿Puedo seguir? ¿Me llega la semana? ¿En qué se me ha ido el día?
struct AhoraView: View {
    @Bindable var e: Estado
    @Bindable var datos: Datos
    /// Para compartirlo como imagen: sin botones ni avisos.
    var imagen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !imagen { Avisos(e: e, breve: true) }
            if let l = e.actual {
                Respuesta(consejo: e.consejo(l), grande: true)
                HStack(alignment: .top, spacing: 12) {
                    ForEach(l.visibles) { FilaLimite(e: e, limite: $0).caja(16) }
                }.fixedSize(horizontal: false, vertical: true)
                if let x = l.extra { FilaExtra(x: x).caja(12) }
                ventana(l)
            } else if e.fallo == nil {
                HStack { ProgressView().controlSize(.small); Text(tr("Leyendo tus límites…", "Reading your limits…")).letra(13).foregroundStyle(.secondary) }
            }
            hoy
        }
    }

    @ViewBuilder private func ventana(_ l: Lectura) -> some View {
        if let x = l.limite(datos.ventana) ?? l.limites.first {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Titulo(x.id == Limite.sesion ? tr("Esta sesión", "This session") : tr("Esta semana", "This week"), resumen(x))
                    Spacer()
                    if !imagen { Selector(opciones: [Limite.semana, Limite.sesion], elegida: $datos.ventana) { $0 == Limite.sesion ? tr("Sesión", "Session") : tr("Semana", "Week") } }
                }
                if x.reinicio == nil {
                    Text(tr("Empieza con tu próximo mensaje.", "Starts with your next message.")).letra(12).foregroundStyle(.secondary)
                } else {
                    let p = e.ajustes.predicciones ? e.vigentes[x.id] : nil
                    GraficaVentana(limite: x, muestras: datos.muestras[x.id] ?? [], prediccion: p, ahora: l.fecha).frame(height: 170)
                    HStack(spacing: 16) {
                        Leyenda(tr("Tu uso", "Your usage"), .deLimite(x.id))
                        if p?.uso(en: x.reinicio!, de: x, ahora: l.fecha) != nil { Leyenda(tr("Si sigues así", "If you keep this up"), .deLimite(x.id), rayas: true) }
                        Leyenda(tr("Ritmo justo para llegar al final", "Even pace to the end"), .secondary, rayas: true)
                    }
                }
            }.caja(16)
        }
    }
    private func resumen(_ x: Limite) -> String? {
        guard e.ajustes.predicciones, case .holgado(let f) = e.vigentes[x.id] else { return nil }
        return tr("a este ritmo acabas con un \(Formato.porcentaje(f))", "at this pace you'll end at \(Formato.porcentaje(f))")
    }

    private var hoy: some View {
        let j = datos.hoy, p = Actividad.porProyecto(j).sorted { $0.segundos > $1.segundos }, total = j.reduce(0) { $0 + $1.segundos }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Titulo(tr("Hoy", "Today"), j.isEmpty ? nil : tr("cerca de \(Formato.horas(total)) con Claude Code · \(Formato.compacto(j.reduce(0) { $0 + $1.mensajes })) mensajes", "about \(Formato.horas(total)) with Claude Code · \(Formato.compacto(j.reduce(0) { $0 + $1.mensajes })) messages"))
                Spacer()
                if let i = e.indexando { ProgressView(value: i).frame(width: 100); Text(tr("Leyendo historial", "Reading history")).letra(11).foregroundStyle(.secondary) }
            }
            if j.isEmpty, e.indexando == nil, e.almacen != nil { Text(tr("Todavía no has usado Claude Code en este Mac.", "You haven't used Claude Code on this Mac yet.")).letra(12).foregroundStyle(.secondary) }
            Ranking(filas: p.prefix(4).map { .init(id: Proyecto.visible($0.nombre), valor: $0.segundos, texto: Formato.horas($0.segundos)) }, tope: total)
            if p.count > 4 { Text(tr("Y \(p.count - 4) más.", "And \(p.count - 4) more.")).letra(11).foregroundStyle(.secondary) }
        }.caja(16)
    }
}

/// La respuesta corta: puedes seguir, o no, y qué hacer.
struct Respuesta: View {
    var consejo: Consejo
    var grande = false
    var body: some View {
        let (icono, color): (String, Color) = switch consejo.tono {
        case .bien: ("checkmark.circle.fill", .bien)
        case .ojo: ("exclamationmark.triangle.fill", .aviso)
        case .parado: ("hand.raised.fill", .critico)
        }
        HStack(alignment: .top, spacing: grande ? 12 : 9) {
            Image(systemName: icono).letra(grande ? 24 : 15).foregroundStyle(color).frame(height: grande ? 28 : 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(consejo.titulo).letra(grande ? 22 : 14, .bold)
                Text(consejo.detalle).letra(grande ? 14 : 11.5).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine)
    }
}

struct Leyenda: View {
    var texto: String, color: Color, rayas: Bool, bloque: Bool
    init(_ t: String, _ c: Color, rayas: Bool = false, bloque: Bool = false) { texto = t; color = c; self.rayas = rayas; self.bloque = bloque }
    var body: some View {
        HStack(spacing: 5) {
            if bloque { RoundedRectangle(cornerRadius: 2.5).fill(color).frame(width: 10, height: 10) }
            else { Path { $0.move(to: CGPoint(x: 0, y: 1)); $0.addLine(to: CGPoint(x: 14, y: 1)) }.stroke(color, style: StrokeStyle(lineWidth: 2, dash: rayas ? [4, 3] : [])).frame(width: 14, height: 2) }
            Text(texto).lineLimit(1)
        }.letra(11).foregroundStyle(.secondary)
    }
}

// MARK: Novedades

struct NovedadesView: View {
    @Bindable var e: Estado
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Titulo(tr("Novedades sobre límites", "News about limits"), tr("del blog de Usage for Claude, en inglés", "from the Usage for Claude blog"))
                Spacer()
                if !e.sinLeer.isEmpty { Button(tr("Marcar todo como leído", "Mark all as read")) { e.leidas.formUnion(e.noticias.map(\.id.absoluteString)) }.buttonStyle(.link).letra(12) }
            }
            if !e.ajustes.avisosWeb {
                HStack { Text(tr("Están apagadas. Al encenderlas, \(marca) consulta cada hora amirhayek.dev, sin enviar datos tuyos.", "They're off. When you turn them on, \(marca) checks amirhayek.dev every hour, without sending any of your data.")).letra(12).foregroundStyle(.secondary); Spacer(); Button(tr("Encender", "Turn on")) { e.ajustes.avisosWeb = true; Task { await e.refrescar() } } }.caja(16)
            }
            if e.webCaida { Aviso(icono: "wifi.exclamationmark", color: .aviso, titulo: tr("Sin conexión con las webs de avisos", "Can't reach the news sites"), texto: tr("Si usas un cortafuegos como LuLu, permite a \(marca) conectar con status.claude.com y amirhayek.dev. Los límites y las estadísticas funcionan igual.", "If you use a firewall such as LuLu, let \(marca) connect to status.claude.com and amirhayek.dev. Limits and statistics work either way.")) }
            AvisoVersion(e: e)
            ForEach(e.anuncios) { a in Aviso(icono: "sparkles", color: .acento, titulo: a.titulo, texto: a.texto, enlace: a.enlace) { e.leidas.insert(a.id) } }
            if e.ajustes.avisosWeb { VStack(alignment: .leading, spacing: 12) {
                if e.noticias.isEmpty { Text(tr("Sin novedades por ahora.", "No news for now.")).letra(12).foregroundStyle(.secondary) }
                ForEach(e.noticias.prefix(10)) { n in
                    let nueva = !e.leidas.contains(n.id.absoluteString)
                    Button { e.leidas.insert(n.id.absoluteString); NSWorkspace.shared.open(n.enlace) } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(nueva ? Color.acento : .clear).frame(width: 7, height: 7).padding(.top, 5)
                            VStack(alignment: .leading, spacing: 2) { Text(n.titulo).letra(13, nueva ? .semibold : .regular); Text(n.resumen).letra(11.5).foregroundStyle(.secondary).lineLimit(2) }.multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Text(Formato.diaCorto(n.fecha)).letra(11).foregroundStyle(.secondary)
                        }.contentShape(.rect)
                    }.buttonStyle(.plain).help(tr("Leer en su web", "Read on their site")).accessibilityHint(nueva ? tr("Sin leer", "Unread") : tr("Leída", "Read"))
                    if n != e.noticias.prefix(10).last { Divider() }
                }
            }.caja(16) }
        }
    }
}

@MainActor enum CSV {
    static func guardar(_ e: Estado) async {
        guard let t = try? await e.almacen?.csv() else { return }
        let p = NSSavePanel()
        p.nameFieldStringValue = "ai-usage.csv"; p.allowedContentTypes = [.commaSeparatedText]
        if p.runModal() == .OK, let u = p.url { try? t.write(to: u, atomically: true, encoding: .utf8) }
    }
}

/// Selector por tramos con el color de la app.
struct Selector<T: Hashable>: View {
    var opciones: [T]
    @Binding var elegida: T
    var nombre: (T) -> String
    init(opciones: [T], elegida: Binding<T>, nombre: @escaping (T) -> String) { self.opciones = opciones; _elegida = elegida; self.nombre = nombre }
    var body: some View {
        HStack(spacing: 0) {
            ForEach(opciones, id: \.self) { o in
                Button { elegida = o } label: {
                    Text(nombre(o)).letra(12, o == elegida ? .semibold : .regular).foregroundStyle(o == elegida ? AnyShapeStyle(.white) : AnyShapeStyle(.primary)).lineLimit(1)
                        .padding(.horizontal, 11).padding(.vertical, 5).background(o == elegida ? Color.acento : .clear, in: .rect(cornerRadius: 6)).contentShape(.rect)
                }.buttonStyle(.plain).accessibilityAddTraits(o == elegida ? .isSelected : [])
            }
        }.background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 6)).fixedSize()
    }
}
