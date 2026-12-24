import AppKit
import Dibujo
import Nucleo
import Observation
import UserNotifications
import WidgetKit

enum EstiloIcono: String, Codable, CaseIterable { case barras = "Barras", apiladas = "Apiladas", circular = "Circular", ninguno = "Ninguno" }
enum ReinicioBarra: String, Codable, CaseIterable { case no = "No", cuenta = "Cuenta atrás", hora = "Reloj" }
enum Vista: String, Codable, CaseIterable { case detallada = "Detallada", minima = "Mínima", grafica = "Gráfica" }

struct Ajustes: Codable, Equatable {
    var nombre = "Claude"
    var icono = EstiloIcono.circular
    var filas: Set<String> = []
    var reinicioBarra = ReinicioBarra.no
    var vista = Vista.minima
    var reinicio = EstiloReinicio.ambos
    var restante = false
    var marcaTiempo = true
    var marcaPunto = false
    var ritmo = false
    var predicciones = true
    var escala = 1.0
    var reloj = Reloj.sistema
    var idioma = Idioma.sistema
    var widgetReinicios = true
    /// Ya se ha traído (o descartado) el historial de la otra app.
    var importado = false
    /// Apagado de fábrica: consulta la web de otra persona.
    var avisosWeb = false
    /// Los avisos de la propia app, revisados por su autor.
    var avisosApp = true
    var estadoServicio = true
    /// Qué hace Claude Code ahora: animación en el icono y conversaciones en el popover.
    var trabajo = false
    var animacion = Animacion.chispa
    var animacionNaranja = true
    var trabajoTiempo = false
    var trabajoTexto = false
    var sonidoFin = SonidoFin.no
    var api = false
    var puerto = 47600

    /// Los ajustes guardados se ponen encima de los de fábrica: añadir uno nuevo no borra los demás.
    static func leer(_ d: Data?) -> Ajustes {
        let base = Ajustes()
        guard let d, let guardado = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              var todo = (try? JSONEncoder().encode(base)).flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) else { return base }
        for (k, v) in guardado where todo[k] != nil {
            var prueba = todo
            prueba[k] = v
            if let x = try? JSONSerialization.data(withJSONObject: prueba), (try? JSONDecoder().decode(Ajustes.self, from: x)) != nil { todo = prueba }
        }
        return (try? JSONSerialization.data(withJSONObject: todo)).flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) } ?? base
    }
}

@MainActor @Observable
final class Estado {
    static let unico = Estado()

    var lectura: Lectura?
    /// La lectura tal como vale ahora: lo que ya se ha reiniciado está a cero, aunque aún no se haya vuelto a preguntar.
    var actual: Lectura? { lectura?.enMomento(Date()) }
    /// Las previsiones de los límites que no se han reiniciado desde la última lectura.
    var vigentes: [String: Prediccion] { let t = Date(); return predicciones.filter { (lectura?.limite($0.key)?.reinicio ?? .distantPast) > t } }
    var fallo: String?
    var actualizando = false
    var predicciones: [String: Prediccion] = [:]
    var servicio: Servicio?
    @ObservationIgnored private var servicioVisto = Date.distantPast
    /// Nuestro recuento de 7 días, para compararlo con el de Claude.
    var propias: Int?
    /// La última consulta a las webs ha fallado (sin conexión o frenada por un cortafuegos).
    var webCaida = false
    var noticias: [Noticia] = []
    var leidas: Set<String> { didSet { guardar(leidas, "leidas") } }
    var reglas: [Regla] { didSet { guardar(reglas, "reglas") } }
    var ajustes: Ajustes { didSet { if ajustes != oldValue { guardar(ajustes, "ajustes"); aplicarAjustes(); if ajustes.idioma != oldValue.idioma { Task { await refrescar() } } } } }
    /// Anuncios vigentes del canal de «Usage for Claude».
    var canal: [AvisoRemoto] = []
    /// El archivo de avisos de la app, sin traducir.
    var propios: Data?
    /// Puntos por hora de la sesión, con la media de los últimos 15 minutos.
    var ritmo: Double?
    var falloApi: String?
    /// Avance de la primera lectura de los registros (0 a 1), o nil si no hay ninguna en marcha.
    var indexando: Double?
    /// Sube cada vez que hay datos nuevos en el almacén: las vistas vuelven a preguntar.
    var revision = 0
    var hoy: [Jornada] = []
    /// Hace más de 10 minutos que no se consigue una lectura: lo que se enseña puede no ser lo de ahora.
    var vieja: Bool { lectura.map { Date().timeIntervalSince($0.fecha) > 600 } ?? false }
    var importando = false
    /// Cómo ha ido la última importación.
    var importacion: String?
    var permisoAvisos: UNAuthorizationStatus = .notDetermined

    @ObservationIgnored let almacen: Almacen?
    @ObservationIgnored private let servidor = ServidorLocal()
    @ObservationIgnored private var hechos: [String: Date] { didSet { guardar(hechos, "hechos") } }
    @ObservationIgnored private var bucle: Task<Void, Never>?
    @ObservationIgnored private var ultimasNoticias = Date.distantPast
    @ObservationIgnored private var ultimosPropios = Date.distantPast
    @ObservationIgnored private var fallosSeguidos = 0
    @ObservationIgnored private var consultandoWeb = false

    private init() {
        func leer<T: Decodable>(_ clave: String, _ porDefecto: T) -> T {
            UserDefaults.standard.data(forKey: clave).flatMap { try? JSONDecoder().decode(T.self, from: $0) } ?? porDefecto
        }
        leidas = leer("leidas", [])
        reglas = leer("reglas", Regla.iniciales)
        ajustes = Ajustes.leer(UserDefaults.standard.data(forKey: "ajustes"))
        hechos = leer("hechos", [:])
        lectura = leer("lectura", nil)
        noticias = leer("noticias", [])
        canal = (leer("canal", [])).filter { $0.hasta.map { $0 > Date() } ?? true }
        propios = leer("propios", nil)
        Proyecto.propias = UserDefaults.standard.stringArray(forKey: "carpetasDeProyectos") ?? []
        almacen = try? Almacen(ruta: Fuentes.carpeta.appending(path: "historial.sqlite").path)
        Idioma.actual = ajustes.idioma.real
    }
    private func guardar<T: Encodable>(_ v: T, _ clave: String) { UserDefaults.standard.set(try? JSONEncoder().encode(v), forKey: clave) }

    private func aplicarAjustes() {
        Formato.reloj = ajustes.reloj
        Idioma.actual = ajustes.idioma.real
        Vigilante.unico.aplicar(ajustes)
        servidor.aplicar(activa: ajustes.api, puerto: ajustes.puerto)
        escribirWidget()
    }
    /// Lo que enseñan los widgets, también en la muestra de Ajustes.
    func datosWidget(_ l: Lectura) -> DatosWidget {
        let agota = ajustes.predicciones ? l.limites.compactMap { x -> String? in if case .seAgota(let d) = predicciones[x.id] { tr("\(x.titulo): se agota en ~\(Formato.falta(d))", "\(x.titulo): runs out in ~\(Formato.falta(d))") } else { nil } }.first : nil
        return DatosWidget(nombre: ajustes.nombre, plan: l.plan?.capitalized, fecha: l.fecha, limites: l.limites, restante: ajustes.restante, reinicios: ajustes.widgetReinicios, aviso: agota)
    }
    private func escribirWidget() {
        guard let l = lectura, let j = try? JSONEncoder().encode(datosWidget(l)), (try? j.write(to: Fuentes.carpeta.appending(path: "widget.json"), options: .atomic)) != nil else { return }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func arrancar() {
        guard bucle == nil else { return }
        servidor.alCambiar = { [weak self] in self?.falloApi = $0 }
        aplicarAjustes()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in try? await Task.sleep(for: .seconds(5)); await Estado.unico.refrescar() }
        }
        bucle = Task {
            while !Task.isCancelled {
                let activo = await refrescar()
                // Cada 2 minutos si estás usando Claude, cada 5 si no. Si falla, cada vez más espaciado (máximo, 30 minutos).
                var espera = fallosSeguidos > 0 ? min(1800, 120 * pow(2, Double(fallosSeguidos - 1))) : activo ? 120 : 300
                // Y justo después de cada reinicio, para no enseñar la cifra de antes.
                if let r = lectura?.limites.compactMap({ $0.reinicio?.timeIntervalSinceNow }).filter({ $0 > 0 }).min() { espera = min(espera, r + 3) }
                try? await Task.sleep(for: .seconds(espera))
            }
        }
    }

    /// Devuelve si parece que estás usando Claude ahora.
    @discardableResult
    func refrescar() async -> Bool {
        guard !actualizando else { return true }
        actualizando = true
        defer { actualizando = false }
        // Aparte: si la web no contesta, los límites no esperan.
        Task { await refrescarWeb() }
        // La primera vez puede haber muchos registros que leer: los límites, antes.
        let primera = lectura == nil
        var nuevas = primera ? 0 : await indexar()
        var cambia = false
        do {
            let l = try await Fuentes.limites()
            cambia = lectura.map { a in l.limites.contains { x in a.limite(x.id).map { $0.uso != x.uso } ?? true } } ?? true
            try? await almacen?.guardar(l)
            propias = primera ? nil : try? await almacen?.peticiones(desde: l.fecha.addingTimeInterval(-7 * 86400), hasta: l.fecha)
            var p: [String: Prediccion] = [:]
            for x in l.limites {
                let m = (try? await almacen?.muestras(x.id, desde: l.fecha.addingTimeInterval(-x.duracion))) ?? []
                p[x.id] = .calcular(x, muestras: m, ahora: l.fecha)
                if x.id == Limite.sesion { ritmo = Ritmo.porHora(m, en: l.fecha) }
            }
            predicciones = p
            var h = hechos
            let avisos = Motor.evaluar(antes: lectura, ahora: l, reglas: reglas, predicciones: p, hechos: &h, hora: Formato.momento)
            if h != hechos { hechos = h }
            avisos.forEach(notificar)
            lectura = l
            guardar(l, "lectura")
            escribirWidget()
            fallo = nil
            fallosSeguidos = 0
            // Sin permiso, las alertas no saldrían y nadie lo sabría. macOS solo lo pregunta una vez.
            if permisoAvisos == .notDetermined, reglas.contains(where: \.activa) { Task { await pedirPermiso() } }
        } catch {
            fallosSeguidos += 1
            fallo = switch error {
            case Lectura.Fallo.sinSuscripcion: tr("Claude Code no da límites. Comprueba que has iniciado sesión con tu plan (/login).", "Claude Code isn't reporting limits. Check that you're signed in with your plan (/login).")
            case Lectura.Fallo.rechazada, Lectura.Fallo.sinRespuesta: tr("Claude Code no ha dado los límites. Actualízalo (claude update) y comprueba que has iniciado sesión (/login).", "Claude Code didn't return your limits. Update it (claude update) and check that you're signed in (/login).")
            case let e as LocalizedError: e.errorDescription ?? tr("No se han podido leer los límites.", "Couldn't read your limits.")
            default: tr("No se han podido leer los límites.", "Couldn't read your limits.")
            }
        }
        if primera {
            nuevas = await indexar()
            if let f = lectura?.fecha { propias = try? await almacen?.peticiones(desde: f.addingTimeInterval(-7 * 86400), hasta: f) }
        }
        hoy = (try? await almacen?.jornadas(desde: Calendar.current.startOfDay(for: Date()))) ?? hoy
        revision += 1
        return cambia || nuevas > 0
    }

    private func indexar() async -> Int {
        guard let almacen else { return 0 }
        let n = (try? await almacen.indexar(Fuentes.registros) { p in Task { @MainActor in if Estado.unico.indexando != nil || p < 0.5 { Estado.unico.indexando = p } } }) ?? 0
        Task { @MainActor in self.indexando = nil }
        return n
    }

    private func refrescarWeb() async {
        guard !consultandoWeb else { return }
        consultandoWeb = true
        defer { consultandoWeb = false }
        async let estado = ajustes.estadoServicio ? Fuentes.servicio() : nil
        let tocaNoticias = ajustes.avisosWeb && Date().timeIntervalSince(ultimasNoticias) > 3600
        async let blog = tocaNoticias ? Fuentes.noticias() : nil
        async let anuncios = tocaNoticias ? Fuentes.canal() : nil
        let tocaPropios = ajustes.avisosApp && Date().timeIntervalSince(ultimosPropios) > 3600
        async let nuestros = tocaPropios ? Fuentes.propios() : nil
        // La hora se apunta al preguntar, no al acertar: si una web falla o cambia, no se le insiste.
        if tocaNoticias { ultimasNoticias = Date() }
        if tocaPropios { ultimosPropios = Date() }
        let (s, n, c, p) = await (estado, blog, anuncios, nuestros)
        webCaida = (ajustes.estadoServicio && s == nil) || (tocaNoticias && (n == nil || c == nil))
        if let s {
            if reglas.contains(where: { $0.tipo == .servicio && $0.activa }), let antes = servicio, antes.bien != s.bien {
                notificar(s.bien ? Notificacion(titulo: tr("Claude vuelve a funcionar", "Claude is working again"), texto: tr("Se ha resuelto la incidencia.", "The incident has been resolved."))
                    : Notificacion(titulo: tr("Claude tiene problemas", "Claude is having problems"), texto: s.incidencias.first?.nombre ?? s.afectados.joined(separator: ", ")))
            }
            servicio = s
            servicioVisto = Date()
        } else if !ajustes.estadoServicio || Date().timeIntervalSince(servicioVisto) > 900 { servicio = nil } // Una incidencia de hace rato puede estar resuelta.
        let avisa = reglas.contains { $0.tipo == .noticia && $0.activa }
        if let c {
            // Si el anuncio enlaza a un artículo del blog, solo se notifica una vez.
            let vistos = Set(canal.map(\.id))
            if avisa, !noticias.isEmpty { c.filter { a in !vistos.contains(a.id) && !leidas.contains(a.id) && !noticias.contains { $0.id == a.enlace } }.prefix(3).forEach { notificar(Notificacion(titulo: $0.titulo, texto: $0.texto)) } }
            canal = c
            guardar(c, "canal")
        }
        if let p {
            // La primera vez se enseñan, pero no saltan como notificación.
            if avisa, let antes = propios.flatMap({ AvisoRemoto.leerPropios($0) }) {
                let vistos = Set(antes.map(\.id)), enlaces = Set(canal.compactMap(\.enlace) + noticias.map(\.enlace))
                (AvisoRemoto.leerPropios(p) ?? []).filter { a in !vistos.contains(a.id) && !leidas.contains(a.id) && !(ajustes.avisosWeb && a.enlace.map(enlaces.contains) == true) }.prefix(3).forEach { notificar(Notificacion(titulo: $0.titulo, texto: $0.texto)) }
            }
            propios = p
            guardar(p, "propios")
        }
        guard let n, !n.isEmpty else { return }
        if noticias.isEmpty {
            // La primera vez, solo queda sin leer lo de la última semana.
            leidas.formUnion(n.filter { $0.fecha < Date().addingTimeInterval(-7 * 86400) }.map(\.id.absoluteString))
        } else if avisa {
            let conocidas = Set(noticias.map(\.id) + canal.compactMap(\.enlace))
            n.filter { !conocidas.contains($0.id) }.prefix(3).forEach { notificar(Notificacion(titulo: $0.titulo, texto: $0.resumen)) }
        }
        noticias = n
        guardar(n, "noticias")
    }

    var sinLeer: [Noticia] { ajustes.avisosWeb ? noticias.filter { !leidas.contains($0.id.absoluteString) } : [] }

    /// Hay una versión más nueva para descargar, y no se ha quitado el aviso.
    var versionNueva: String? {
        guard ajustes.avisosApp, let actual = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else { return nil }
        return propios.flatMap { AvisoRemoto.versionNueva($0, actual: actual) }.flatMap { leidas.contains("version:\($0)") ? nil : $0 }
    }

    /// Los de la app y, si están encendidos, los de fuera que no hablen de lo mismo.
    var anuncios: [AvisoRemoto] {
        let nuestros = ajustes.avisosApp ? propios.flatMap { AvisoRemoto.leerPropios($0) } ?? [] : [], enlaces = Set(nuestros.compactMap(\.enlace))
        return (nuestros + (ajustes.avisosWeb ? canal.filter { $0.enlace.map(enlaces.contains) != true } : [])).filter { !leidas.contains($0.id) }
    }

    func consejo(_ l: Lectura) -> Consejo { .dar(l, ajustes.predicciones ? vigentes : [:], ahora: Date(), momento: Formato.momento, duracion: Formato.duracion) }

    /// Trae las lecturas de «Usage for Claude». Primero prueba en su carpeta (macOS pregunta); si no puede, la eliges tú.
    func importar() async {
        guard let almacen, !importando else { return }
        importando = true
        defer { importando = false }
        let biblioteca = URL.homeDirectory.appending(path: "Library")
        let grupo = biblioteca.appending(path: "Group Containers/group.com.amirhayek.ClaudeUsage")
        var r = await Task.detached { Fuentes.historial(en: [grupo, biblioteca.appending(path: "Containers/com.ClaudeUsage/Data")]) }.value
        if r.lecturas == 0 {
            let p = NSOpenPanel()
            p.canChooseDirectories = true; p.canChooseFiles = true; p.directoryURL = grupo; p.prompt = tr("Traer", "Import")
            p.message = tr("Elige la carpeta «group.com.amirhayek.ClaudeUsage». Solo se abren los archivos de historial.", "Choose the “group.com.amirhayek.ClaudeUsage” folder. Only the history files are opened.")
            NSApp.activate()
            guard p.runModal() == .OK, let u = p.url else { importacion = tr("No se ha traído nada.", "Nothing was imported."); return }
            r = await Task.detached { Fuentes.historial(en: [u]) }.value
        }
        guard r.lecturas > 0, let a = r.desde, let b = r.hasta else {
            importacion = r.saltadas > 0 ? tr("He encontrado el historial, pero no entiendo su formato. Campos: \(r.campos.prefix(12).joined(separator: ", ")).", "Found the history, but its format isn't recognized. Fields: \(r.campos.prefix(12).joined(separator: ", ")).") : tr("Ahí no hay ningún historial de Usage for Claude.", "There's no Usage for Claude history there.")
            return
        }
        guard let n = try? await almacen.importar(r) else { importacion = tr("No se ha podido guardar el historial.", "Couldn't save the history."); return }
        importacion = tr("\(Formato.compacto(r.lecturas)) lecturas, del \(Formato.diaCorto(a)) al \(Formato.diaCorto(b))", "\(Formato.compacto(r.lecturas)) readings, from \(Formato.diaCorto(a)) to \(Formato.diaCorto(b))") + (n == 0 ? tr(". Ya las tenías.", ". You already had them.") : ".")
        ajustes.importado = true
        revision += 1
    }

    func borrarHistorial() async {
        try? await almacen?.borrarMuestras()
        revision += 1
    }

    // MARK: Notificaciones

    func pedirPermiso() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await mirarPermiso()
    }
    func mirarPermiso() async { permisoAvisos = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    func notificar(_ n: Notificacion) {
        let c = UNMutableNotificationContent()
        c.title = n.titulo; c.body = n.texto; c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}
