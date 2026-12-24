import AppKit
import Dibujo
import Nucleo
import Observation
import ServiceManagement
import SwiftUI

enum Pestana: String, CaseIterable, Identifiable {
    case vista = "Vista", cuenta = "Cuenta", alertas = "Alertas", datos = "Datos", acerca = "Acerca de"
    var id: Self { self }
    var icono: String { switch self { case .vista: "display"; case .cuenta: "person.crop.circle"; case .alertas: "bell"; case .datos: "externaldrive"; case .acerca: "info.circle" } }
}
enum Apartado: String, CaseIterable { case barra = "Barra de menús", popover = "Popover", progreso = "Progreso", widgets = "Widgets", texto = "Hora y texto" }
@MainActor @Observable final class Navegacion { var pestana = Pestana.vista; var apartado = Apartado.barra }

struct AjustesView: View {
    @Bindable var e: Estado
    @Bindable var nav: Navegacion
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Pestana.allCases) { p in
                    let elegida = p == nav.pestana
                    Button { nav.pestana = p } label: {
                        VStack(spacing: 4) { Image(systemName: p.icono).font(.system(size: 19)).frame(height: 22); Text(p.visible).font(.system(size: 11)) }
                            .foregroundStyle(elegida ? AnyShapeStyle(Color.acento) : AnyShapeStyle(.secondary)).padding(.horizontal, 10).padding(.vertical, 6).frame(minWidth: 58)
                            .background(elegida ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8)).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityAddTraits(elegida ? .isSelected : [])
                }
            }.padding(.bottom, 8).frame(maxWidth: .infinity)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch nav.pestana {
                    case .vista:
                        Selector(opciones: Apartado.allCases, elegida: $nav.apartado) { $0.visible }.frame(maxWidth: .infinity)
                        switch nav.apartado { case .barra: barra; TrabajoAjustes(e: e); case .popover: popover; case .progreso: progreso; case .widgets: widgets; case .texto: texto }
                    case .cuenta: cuenta
                    case .alertas: AlertasView(e: e)
                    case .datos: DatosView(e: e)
                    case .acerca: acerca
                    }
                }.padding(20)
            }
        }.id(e.ajustes.idioma).background(Color.fondo)
    }

    // MARK: Vista

    private var barra: some View {
        // Solo cuentan los límites que hay ahora: uno elegido puede haber desaparecido del plan.
        let sin = !(e.lectura?.limites ?? []).contains { e.ajustes.filas.contains($0.id) }, vacia = sin && e.ajustes.icono == .ninguno, muestra = Icono.imagen(e)
        return Bloque(tr("Barra de menús", "Menu bar")) {
            HStack(spacing: 14) {
                Image(systemName: "apple.logo"); Text(tr("Archivo", "File")); Text(tr("Edición", "Edit"))
                Spacer()
                Image(nsImage: muestra).renderingMode(muestra.isTemplate ? .template : .original)
                Image(systemName: "wifi"); Image(systemName: "battery.75percent"); Text(Formato.hora(Date()))
            }.letra(12).foregroundStyle(.secondary).padding(.horizontal, 10).frame(height: 28).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 7)).accessibilityHidden(true)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Icono", "Icon")).letra(13)
                HStack(spacing: 6) {
                    ForEach(EstiloIcono.allCases, id: \.self) { x in
                        let elegido = x == e.ajustes.icono
                        Button { e.ajustes.icono = x } label: {
                            VStack(spacing: 5) {
                                Image(nsImage: Icono.dibujar(x, valores: [0.25, 0.6, 0.4], textos: x == .ninguno && !sin ? [tr("25 %", "25%")] : [], punto: nil, sena: x == .ninguno && sin ? .quieta(e.ajustes) : nil)).frame(height: 18)
                                Text(x.visible).letra(11).foregroundStyle(elegido ? .primary : .secondary)
                            }.frame(maxWidth: .infinity).padding(.vertical, 8).background(elegido ? Color.acento.opacity(0.16) : .clear, in: .rect(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(elegido ? Color.acento : .clear, lineWidth: 1.5)).contentShape(.rect)
                        }.buttonStyle(.plain).accessibilityAddTraits(elegido ? .isSelected : [])
                    }
                }.padding(4).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.1)))
                if vacia { Text(tr("Sin icono ni números queda solo la animación de Claude, quieta si no trabaja: hace falta algo donde pulsar.", "With no icon or numbers, only the Claude animation stays, still when it isn't working: you need something to click.")).letra(11).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Divider()
            Linea(tr("Porcentajes a la vista", "Percentages shown")) {
                Button { e.ajustes.filas = [] } label: { Label(tr("Sin números", "No numbers"), systemImage: sin ? "checkmark.circle.fill" : "circle").letra(12).foregroundStyle(sin ? AnyShapeStyle(Color.acento) : AnyShapeStyle(.secondary)) }
                    .accessibilityAddTraits(sin ? .isSelected : [])
                ForEach(e.lectura?.limites ?? []) { l in
                    let puesto = e.ajustes.filas.contains(l.id)
                    Button { if puesto { e.ajustes.filas.remove(l.id) } else { e.ajustes.filas.insert(l.id) } } label: { Label(l.corto, systemImage: puesto ? "checkmark.circle.fill" : "circle").letra(12).foregroundStyle(puesto ? AnyShapeStyle(Color.acento) : AnyShapeStyle(.secondary)) }
                        .accessibilityAddTraits(puesto ? .isSelected : [])
                }
            }
            Divider()
            Linea(tr("Mostrar el reinicio", "Show the reset"), sin ? tr("Va junto a cada porcentaje: elige antes alguno.", "It goes next to each percentage: pick one first.") : tr("Junto a cada porcentaje.", "Next to each percentage.")) { Selector(opciones: ReinicioBarra.allCases, elegida: $e.ajustes.reinicioBarra) { $0.visible } }.disabled(sin).opacity(sin ? 0.5 : 1)
        }
    }
    private var popover: some View {
        Bloque(Apartado.popover.visible) {
            Linea(tr("Estilo", "Style"), tr("Detallada: números grandes. Mínima: una línea por límite. Gráfica: la semana dibujada.", "Detailed: big numbers. Minimal: one line per limit. Chart: the week drawn.")) { Selector(opciones: Vista.allCases, elegida: $e.ajustes.vista) { $0.visible } }
            Divider()
            Interruptor(tr("Mostrar el ritmo", "Show the pace"), e.ajustes.vista == .detallada ? tr("Uso de la sesión por hora.", "Session usage per hour.") : tr("Uso de la sesión por hora. Con este estilo, solo en el panel.", "Session usage per hour. With this style, only in the panel."), $e.ajustes.ritmo)
            Divider()
            Interruptor(tr("Avisar si vas camino de agotar un límite", "Warn me if I'm on track to use up a limit"), tr("En el popover, el panel, los widgets y con un punto ámbar en el icono.", "In the popover, the panel, the widgets and with an amber dot on the icon."), $e.ajustes.predicciones)
            Divider()
            Interruptor(tr("Estado de Claude", "Claude status"), tr("Punto rojo en el icono si status.claude.com informa de un problema.", "Red dot on the icon if status.claude.com reports a problem."), $e.ajustes.estadoServicio)
            Divider()
            if AvisoRemoto.propio != nil {
                Interruptor(tr("Avisos de la app", "App notices"), tr("Versiones nuevas y cambios importantes en los límites de Claude, escritos por el autor de esta app.", "New versions and important changes to Claude's limits, written by the author of this app."), $e.ajustes.avisosApp)
                Divider()
            }
            Interruptor(tr("Noticias sobre límites", "News about limits"), tr("Los avisos y artículos públicos de amirhayek.dev.", "The public notices and articles from amirhayek.dev."), $e.ajustes.avisosWeb)
        }
    }
    private var progreso: some View {
        Bloque(tr("Barras de progreso", "Progress bars")) {
            if let l = e.actual?.limites.first { FilaLimite(e: e, limite: l); Divider() }
            Interruptor(tr("Mostrar lo que queda en vez de lo usado", "Show what's left instead of what's used"), tr("90 % restante en lugar de 10 % usado.", "90% left instead of 10% used."), $e.ajustes.restante)
            Divider()
            Interruptor(tr("Marcar el tiempo que ha pasado", "Mark the time elapsed"), tr("Si la barra va por detrás de la marca, vas bien.", "If the bar is behind the mark, you're fine."), $e.ajustes.marcaTiempo)
            if e.ajustes.marcaTiempo { Divider(); Linea(tr("Forma de la marca", "Shape of the mark")) { Selector(opciones: [false, true], elegida: $e.ajustes.marcaPunto) { $0 ? tr("Punto", "Dot") : tr("Línea", "Line") } } }
            Divider()
            Linea(tr("Horas de reinicio", "Reset times"), e.ajustes.vista == .detallada ? tr("También cambian al pulsarlas.", "They also change when you click them.") : tr("En el panel. El popover, con su estilo actual, enseña solo la cuenta atrás.", "In the panel. The popover, with its current style, only shows the countdown.")) { Selector(opciones: EstiloReinicio.allCases, elegida: $e.ajustes.reinicio) { $0.visible } }
        }
    }
    private var widgets: some View {
        Bloque(Apartado.widgets.visible) {
            if let l = e.lectura {
                let d = e.datosWidget(l)
                // A su tamaño real en el escritorio, reducido para que quepan los tres.
                HStack(spacing: 10) {
                    ForEach(FormaWidget.allCases, id: \.self) { f in
                        let w: CGFloat = f == .ancho ? 364 : 170
                        VistaWidget(d, f, ahora: Date()).padding(16).frame(width: w, height: 170).background(Color.fondo, in: .rect(cornerRadius: 24)).scaleEffect(0.72).frame(width: w * 0.72, height: 170 * 0.72)
                    }
                }.frame(maxWidth: .infinity)
                Divider()
            }
            Interruptor(tr("Mostrar los reinicios", "Show the resets"), tr("Cuando haya sitio.", "When there's room."), $e.ajustes.widgetReinicios)
            Text(tr("Para ponerlos: clic derecho en el escritorio, «Editar widgets» y busca «\(marca)».", "To add them: right-click the desktop, “Edit Widgets” and search for “\(marca)”.")).letra(11).foregroundStyle(.secondary)
        }
    }
    private var texto: some View {
        Bloque(tr("Hora y texto", "Time and text")) {
            Linea("Idioma / Language") { Picker("", selection: $e.ajustes.idioma) { ForEach(Idioma.allCases, id: \.self) { Text($0.nombre) } }.labelsHidden().fixedSize() }
            Divider()
            Linea(tr("Formato de hora", "Time format"), tr("Ahora se ve así: \(Formato.hora(Date()))", "Right now it looks like this: \(Formato.hora(Date()))")) { Selector(opciones: Reloj.allCases, elegida: $e.ajustes.reloj) { $0 == .sistema ? tr("Sistema", "System") : $0 == .h24 ? tr("24 horas", "24-hour") : tr("12 horas", "12-hour") } }
            Divider()
            Linea(tr("Tamaño del texto", "Text size"), tr("En el popover y en el panel.", "In the popover and the panel.")) {
                Stepper(Formato.pct(Int((e.ajustes.escala * 100).rounded())), value: $e.ajustes.escala, in: 0.9...1.4, step: 0.1).monospacedDigit()
                if e.ajustes.escala != 1 { Button(tr("Restablecer", "Reset")) { e.ajustes.escala = 1 } }
            }
        }
    }

    // MARK: Cuenta y acerca de

    @State private var alInicio = SMAppService.mainApp.status == .enabled
    @State private var errorInicio: String?
    private var cuenta: some View {
        Group {
            Bloque(tr("Cuenta", "Account")) {
                Linea(tr("Nombre", "Name"), tr("Solo para verlo en la app y en los widgets.", "Only shown in the app and the widgets.")) { TextField(tr("Nombre", "Name"), text: $e.ajustes.nombre).textFieldStyle(.roundedBorder).frame(width: 180) }
                Divider()
                Linea(tr("Plan", "Plan")) { Text(e.lectura?.plan?.capitalized ?? tr("Sin datos", "No data")).letra(13).foregroundStyle(.secondary) }
                Divider()
                Text(tr("La sesión es la de Claude Code. \(marca) no te pide que entres, y no ve ni guarda contraseñas, claves ni cookies. Para cambiar de cuenta, usa /login en Claude Code.", "It uses your Claude Code sign-in. \(marca) doesn't ask you to sign in, and never sees or stores passwords, keys or cookies. To switch accounts, use /login in Claude Code.")).letra(11).foregroundStyle(.secondary)
            }
            Bloque(tr("Inicio", "Startup")) {
                Interruptor(tr("Abrir al iniciar sesión", "Open at login"), nil, Binding(get: { alInicio }, set: { v in
                    // Abierta desde Descargas, macOS la ejecuta en una carpeta temporal que luego desaparece.
                    if v, Bundle.main.bundlePath.contains("/AppTranslocation/") { errorInicio = tr("Antes, mueve \(marca) a Aplicaciones y vuelve a abrirla.", "First, move \(marca) to Applications and open it again."); return }
                    do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; errorInicio = nil } catch { errorInicio = tr("macOS no lo ha permitido: \(error.localizedDescription)", "macOS didn't allow it: \(error.localizedDescription)") }
                    alInicio = SMAppService.mainApp.status == .enabled
                }))
                if let errorInicio { Text(errorInicio).letra(11).foregroundStyle(.secondary) }
            }
        }
    }
    private var acerca: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
            Text("\(marca)").font(.title2.bold())
            Text(tr("Versión \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "de prueba")", "Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "test")")).letra(12).foregroundStyle(.secondary)
            Text(tr("Hecha para uso propio, inspirada en «Usage for Claude», de Amir Hayek. No es de Anthropic ni está relacionada con ninguno de los dos. Claude, su chispa y Clawd son marcas de Anthropic.", "Made for personal use, inspired by “Usage for Claude” by Amir Hayek. Not made by or affiliated with Anthropic or with him. Claude, its spark and Clawd are trademarks of Anthropic.")).letra(12).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
            HStack { Link("Usage for Claude", destination: URL(string: "https://amirhayek.dev/ClaudeUsage/")!); Link(tr("Estado de Claude", "Claude status"), destination: URL(string: "https://status.claude.com")!); Link(tr("Uso en claude.ai", "Usage on claude.ai"), destination: URL(string: "https://claude.ai/settings/usage")!) }.letra(12)
        }.frame(maxWidth: .infinity).padding(.top, 20)
    }
}

// MARK: Datos

struct DatosView: View {
    @Bindable var e: Estado
    @State private var borrar = false
    @State private var puerto = ""
    @State private var copiado = false
    var body: some View {
        Bloque(tr("Tus datos", "Your data")) {
            Linea(tr("Guardados en este Mac", "Stored on this Mac"), tr("Cifras, fechas y nombres de proyecto. Nunca lo que escribes.", "Figures, dates and project names. Never what you write.")) { Button(tr("Ver en el Finder", "Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([Fuentes.carpeta]) } }
            Divider()
            Linea(tr("Historial de Usage for Claude", "Usage for Claude history"), e.importacion ?? tr("Copia sus lecturas de sesión y semana. macOS te pedirá permiso.", "Copies its session and weekly readings. macOS will ask for permission.")) { Button(tr("Traer…", "Import…")) { Task { await e.importar() } }.disabled(e.importando) }
            Divider()
            Linea(tr("Historial de los límites", "Limits history")) { Button(tr("Guardar CSV…", "Save CSV…")) { Task { await CSV.guardar(e) } }; Button(tr("Borrar…", "Delete…"), role: .destructive) { borrar = true } }
        }
        .confirmationDialog(tr("¿Borrar el historial de los límites?", "Delete the limits history?"), isPresented: $borrar) { Button(tr("Borrar", "Delete"), role: .destructive) { Task { await e.borrarHistorial() } }; Button(tr("Cancelar", "Cancel"), role: .cancel) {} } message: { Text(tr("Se pierden los gráficos de sesión y semana, y no se pueden recuperar. Las estadísticas de Claude Code se quedan.", "You'll lose the session and weekly charts, and they can't be recovered. Claude Code statistics are kept.")) }
        Bloque(tr("API local", "Local API")) {
            Interruptor(tr("Activar la API local", "Turn on the local API"), tr("Para que otros programas de este Mac lean tus límites. Es de solo lectura, no se llega desde la red y rechaza las páginas web.", "So other programs on this Mac can read your limits. It's read-only, can't be reached from the network and rejects web pages."), $e.ajustes.api)
            if e.ajustes.api {
                Divider()
                Linea(tr("Puerto", "Port")) {
                    TextField(tr("Puerto", "Port"), text: $puerto).textFieldStyle(.roundedBorder).frame(width: 80).onSubmit(cambiarPuerto)
                    Button(tr("Cambiar", "Change"), action: cambiarPuerto).disabled(Int(puerto) == e.ajustes.puerto || !valido)
                }
                Divider()
                Linea(tr("Dirección", "Address"), tr("Rutas: /session, /weekly, /opus, /usage, /account, /accounts y /health", "Paths: /session, /weekly, /opus, /usage, /account, /accounts and /health")) {
                    Text(verbatim: "http://127.0.0.1:\(e.ajustes.puerto)").letra(12).monospaced().textSelection(.enabled)
                    Button(copiado ? tr("Copiado", "Copied") : tr("Copiar", "Copy")) {
                        NSPasteboard.general.clearContents(); NSPasteboard.general.setString("curl -s http://127.0.0.1:\(e.ajustes.puerto)/usage", forType: .string); copiado = true
                        Task { try? await Task.sleep(for: .seconds(1.5)); copiado = false }
                    }.help(tr("Copia un comando de ejemplo", "Copies a sample command"))
                }
                if let f = e.falloApi { Text(f).letra(12).foregroundStyle(Color.critico) }
            }
        }
        .onAppear { puerto = String(e.ajustes.puerto) }
        Bloque(tr("Conexiones", "Connections")) {
            Text(AvisoRemoto.propio == nil ? tr("\(marca) solo consulta dos webs, sin enviar datos tuyos: status.claude.com (estado) y amirhayek.dev (avisos). Se apagan en Vista > Popover. Los límites los pide Claude Code con tu sesión. No hay analítica ni servidores propios.", "\(marca) only contacts two sites, without sending any of your data: status.claude.com (status) and amirhayek.dev (news). You can turn them off in View > Popover. Claude Code requests your limits with your sign-in. There are no analytics and no servers of ours.") : tr("\(marca) solo consulta tres webs, sin enviar datos tuyos: status.claude.com (estado), raw.githubusercontent.com (avisos de la app) y amirhayek.dev (noticias). Se apagan en Vista > Popover. Los límites los pide Claude Code con tu sesión. No hay analítica ni servidores propios.", "\(marca) only contacts three sites, without sending any of your data: status.claude.com (status), raw.githubusercontent.com (app notices) and amirhayek.dev (news). You can turn them off in View > Popover. Claude Code requests your limits with your sign-in. There are no analytics and no servers of ours.")).letra(12).foregroundStyle(.secondary)
        }
    }
    private var valido: Bool { Int(puerto).map { (1024...65535).contains($0) } == true }
    private func cambiarPuerto() { if valido, let p = Int(puerto) { e.ajustes.puerto = p } }
}

// MARK: Alertas

struct AlertasView: View {
    @Bindable var e: Estado
    @State private var editando: Regla?
    var body: some View {
        if e.permisoAvisos != .authorized {
            Bloque(tr("Las notificaciones están apagadas", "Notifications are off")) {
                Linea(tr("Sin permiso de macOS, las alertas no salen.", "Without permission from macOS, alerts can't appear.")) {
                    if e.permisoAvisos == .denied { Button(tr("Abrir Ajustes del Sistema", "Open System Settings")) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!) } }
                    else { Button(tr("Activar", "Turn on")) { Task { await e.pedirPermiso() } }.buttonStyle(.borderedProminent).tint(.acento) }
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("Reglas", "Rules")).letra(13, .semibold)
                Spacer()
                if e.permisoAvisos == .authorized { Button(tr("Probar", "Test")) { e.notificar(Notificacion(titulo: "\(marca)", texto: tr("Las notificaciones funcionan.", "Notifications are working."))) }.buttonStyle(.plain).foregroundStyle(.secondary).letra(12) }
                Button { editando = Regla(tipo: .sube, valor: 80) } label: { Label(tr("Añadir regla", "Add rule"), systemImage: "plus").letra(12) }.buttonStyle(.plain).foregroundStyle(.secondary)
            }
            VStack(spacing: 10) {
                if e.reglas.isEmpty {
                    Text(tr("Aún no hay reglas.", "No rules yet.")).letra(12).foregroundStyle(.secondary)
                    Button(tr("Añadir las sugeridas", "Add the suggested ones")) { e.reglas = Regla.iniciales }
                }
                ForEach($e.reglas) { $r in
                    HStack(spacing: 10) {
                        Toggle(tr("Activa", "Active"), isOn: $r.activa).toggleStyle(.switch).tint(.acento).controlSize(.small).labelsHidden()
                        Frase(r: r, limites: e.lectura?.limites ?? []).opacity(r.activa ? 1 : 0.55)
                        Spacer()
                        Menu {
                            Button(tr("Editar", "Edit")) { editando = r }
                            Button(tr("Duplicar", "Duplicate")) { var n = r; n.id = UUID(); editando = n }
                            Divider()
                            Button(tr("Eliminar", "Delete"), role: .destructive) { e.reglas.removeAll { $0.id == r.id } }
                        } label: { Image(systemName: "ellipsis.circle") }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel(tr("Opciones de la regla", "Rule options"))
                    }
                    if r.id != e.reglas.last?.id { Divider() }
                }
            }.caja()
            Text(tr("Cada regla avisa una sola vez hasta que el límite se reinicia. Se comprueban con la app abierta.", "Each rule alerts you only once until the limit resets. They're checked while the app is open.")).letra(11).foregroundStyle(.secondary)
        }
        .sheet(item: $editando) { EditorRegla(e: e, r: $0) }
        .task { await e.mirarPermiso() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await e.mirarPermiso() } }
    }
}

struct Frase: View {
    var r: Regla, limites: [Limite]
    var body: some View {
        r.frase(limites).reduce(Text("")) { $0 + ($1.fuerte ? Text($1.texto).fontWeight(.semibold) : Text($1.texto).foregroundColor(.secondary)) }.letra(12.5).fixedSize(horizontal: false, vertical: true)
    }
}

/// Una regla se crea con el constructor o escribiéndola.
struct EditorRegla: View {
    @Bindable var e: Estado
    @State var r: Regla
    @State private var libre = false
    @State private var texto = ""
    @State private var leidas: [Regla]?
    @Environment(\.dismiss) private var cerrar
    private var limites: [Limite] { e.lectura?.limites ?? [Limite(id: Limite.sesion, nombre: tr("Sesión (5 h)", "Session (5 h)"), uso: 0, reinicio: nil), Limite(id: Limite.semana, nombre: tr("Semana", "Week"), uso: 0, reinicio: nil)] }
    private var existente: Bool { e.reglas.contains { $0.id == r.id } }
    private var repetida: Bool { e.reglas.contains { $0.id != r.id && $0.igual(a: r) } }
    private static var tipos: [(Regla.Tipo, String)] { [(.sube, tr("supere", "passes")), (.baja, tr("baje del", "drops below")), (.reinicio, tr("se reinicie", "resets")), (.antes, tr("esté a punto de reiniciarse", "is about to reset")), (.ritmo, tr("vaya camino de agotarse", "is on track to run out")), (.servicio, tr("Estado de Claude", "Claude status")), (.noticia, tr("Novedades sobre límites", "News about limits"))] }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(existente ? tr("Editar regla", "Edit rule") : tr("Añadir regla", "Add rule")).font(.headline)
            if !existente { Selector(opciones: [false, true], elegida: $libre) { $0 ? tr("Escribirla", "Write it") : tr("Constructor", "Builder") } }
            if libre { escrita } else { constructor }
            HStack {
                if !libre, repetida { Text(tr("Ya tienes esta regla.", "You already have this rule.")).letra(11).foregroundStyle(Color.aviso) }
                Spacer()
                Button(tr("Cancelar", "Cancel")) { cerrar() }.keyboardShortcut(.cancelAction)
                Button(existente ? tr("Guardar", "Save") : tr("Añadir", "Add")) { guardar() }.keyboardShortcut(.defaultAction).tint(.acento).disabled(libre ? leidas?.isEmpty != false : repetida)
            }
        }.padding(20).frame(width: 440)
    }
    private var constructor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Linea(tr("Avisar cuando", "Alert me when")) { Picker(tr("Cuándo", "When"), selection: $r.tipo) { ForEach(Self.tipos, id: \.0) { Text($0.1).tag($0.0) } }.labelsHidden().fixedSize() }
                .onChange(of: r.tipo) { r.valor = r.tipo == .antes ? 30 : r.tipo == .baja ? 50 : 80; r.quedaMinimo = 0 }
            if r.tipo != .servicio, r.tipo != .noticia { Linea(tr("Límite", "Limit")) { Picker(tr("Límite", "Limit"), selection: $r.limite) { ForEach(limites) { Text($0.nombre).tag($0.id) } }.labelsHidden().fixedSize() } }
            if r.tipo == .sube || r.tipo == .baja { Linea(tr("Porcentaje", "Percentage")) { Stepper(Formato.pct(Int(r.valor)), value: $r.valor, in: 5...100, step: 5).monospacedDigit() } }
            if r.tipo == .antes {
                Linea(tr("Con antelación", "How long before")) { Stepper("\(Int(r.valor)) min", value: $r.valor, in: 5...720, step: 5).monospacedDigit() }
                Linea(tr("Solo si queda al menos", "Only if there's at least")) { Stepper(r.quedaMinimo == 0 ? tr("Siempre", "Always") : Formato.pct(Int(r.quedaMinimo)), value: $r.quedaMinimo, in: 0...95, step: 5).monospacedDigit() }
            }
            Divider()
            Frase(r: r, limites: limites)
        }.caja()
    }
    private var escrita: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(tr("Avísame 30 minutos antes de que se reinicie la sesión si aún me queda más del 25 %", "Tell me 30 minutes before the session resets if I still have more than 25% left"), text: $texto, axis: .vertical).lineLimit(2...4).textFieldStyle(.roundedBorder)
                .onChange(of: texto) { leidas = texto.count < 5 ? nil : TextoRegla.leer(texto, limites: limites) }
            if let leidas {
                if leidas.isEmpty { Text(tr("No lo entiendo. Di un porcentaje, un reinicio o «si voy camino de agotar la semana».", "I don't understand. Mention a percentage, a reset or “if I'm on track to use up the week”.")).letra(12).foregroundStyle(.secondary) }
                ForEach(leidas) { x in Label { Frase(r: x, limites: limites) } icon: { Image(systemName: e.reglas.contains { $0.igual(a: x) } ? "equal.circle" : "checkmark.circle.fill").foregroundStyle(Color.acento) } }
            } else {
                ForEach([tr("Avísame al 75 % y al 90 % de la semana", "Tell me at 75% and 90% of the week"), tr("30 minutos antes de que se reinicie la sesión, si queda más del 25 %", "30 minutes before the session resets, if more than 25% is left"), tr("Si voy camino de agotar la semana", "If I'm on track to use up the week")], id: \.self) { x in Button(x) { texto = x }.buttonStyle(.link).letra(12) }
            }
            Text(tr("Lo interpreta tu Mac con reglas fijas. El texto no sale de aquí.", "Your Mac works it out with fixed rules. The text never leaves it.")).letra(11).foregroundStyle(.secondary)
        }.caja()
    }
    private func guardar() {
        if libre { e.reglas += (leidas ?? []).filter { n in !e.reglas.contains { $0.igual(a: n) } } }
        else if let i = e.reglas.firstIndex(where: { $0.id == r.id }) { e.reglas[i] = r } else { e.reglas.append(r) }
        cerrar()
    }
}

// MARK: Piezas

struct Bloque<C: View>: View {
    var titulo: String
    @ViewBuilder var contenido: C
    init(_ t: String, @ViewBuilder contenido: () -> C) { titulo = t; self.contenido = contenido() }
    var body: some View { VStack(alignment: .leading, spacing: 8) { Text(titulo).letra(13, .semibold); VStack(alignment: .leading, spacing: 11) { contenido }.caja() } }
}
struct Linea<C: View>: View {
    var titulo: String, nota: String?
    @ViewBuilder var control: C
    init(_ t: String, _ nota: String? = nil, @ViewBuilder control: () -> C) { titulo = t; self.nota = nota; self.control = control() }
    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) { Text(titulo).letra(13); if let nota { Text(nota).letra(11).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
            Spacer(minLength: 12)
            control
        }
    }
}
struct Interruptor: View {
    var titulo: String, nota: String?
    @Binding var valor: Bool
    init(_ t: String, _ nota: String?, _ v: Binding<Bool>) { titulo = t; self.nota = nota; _valor = v }
    var body: some View { Linea(titulo, nota) { Toggle(titulo, isOn: $valor).toggleStyle(.switch).tint(.acento).controlSize(.small).labelsHidden() } }
}
