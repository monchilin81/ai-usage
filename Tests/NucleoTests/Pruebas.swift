import Foundation
import SQLite3
import Testing
@testable import Nucleo

/// Las pruebas miran los textos en español, esté como esté el Mac.
private let enEspanol: Void = { Idioma.actual = .es }()

let t0 = Date(timeIntervalSince1970: 1_800_000_000)
func lectura(_ sesion: Double, fin: Date?, fecha: Date = t0) -> Lectura {
    Lectura(fecha: fecha, plan: "max", limites: [Limite(id: Limite.sesion, nombre: "Sesión", uso: sesion, reinicio: fin)])
}

@Test func fechas() {
    #expect(Fechas.leer("1970-01-02T00:00:00Z")?.timeIntervalSince1970 == 86400)
    #expect(Fechas.leer("2026-12-23T16:30:00+00:00") == ISO8601DateFormatter().date(from: "2026-12-23T16:30:00Z"))
    #expect(Fechas.leer("2024-02-29T10:00:00.500+02:00")?.timeIntervalSince1970 == ISO8601DateFormatter().date(from: "2024-02-29T08:00:00Z")!.timeIntervalSince1970 + 0.5)
    #expect(Fechas.leer("nada") == nil)
}

@Test func leeLaRespuestaDeClaudeCode() throws {
    let j = #"""
    {"type":"system","subtype":"init"}
    {"type":"control_response","response":{"subtype":"success","response":{"subscription_type":"max","rate_limits":{"limits":[{"kind":"session","percent":4,"percent_precise":3.1,"resets_at":"2026-12-23T16:30:00+00:00","scope":null},{"kind":"weekly_all","percent":5,"resets_at":null},{"kind":"weekly_scoped","percent":0,"scope":{"model":{"display_name":"Fable"}},"scope_key":"fable"}],"spend":{"enabled":true,"used":{"amount_minor":250,"currency":"USD","exponent":2},"limit":null},"seven_day_breakdown":{"rows":[{"display_name":"Claude Code","percent":21},{"display_name":"Other","percent":0}]}},"behaviors":{"week":{"behaviors":[{"key":"cron","pct":63},{"key":"nuevo_desconocido","pct":1}],"skills":[{"name":"docx","pct":7}]}}}}}
    """#
    let l = try Lectura.leer(Data(j.utf8))
    #expect(l.limites.map(\.id) == ["session", "weekly_all", "weekly_scoped:fable"])
    #expect(l.limites[0].uso == 3.1 && l.limites[1].uso == 5 && l.limites[2].nombre == "Semana (Fable)")
    #expect(l.limites.map(\.visto) == [4, 5, 0])
    #expect(l.reparto == [Parte(nombre: "Claude Code", porcentaje: 21)])
    #expect(l.extra?.gastado == 2.5 && l.extra?.tope == nil)
    #expect(l.contribucion?.consejos.count == 1)
    #expect(!String(decoding: try JSONEncoder().encode(l), as: UTF8.self).contains("docx")) // Los nombres de skills no se guardan.
    #expect(throws: Lectura.Fallo.sinRespuesta) { try Lectura.leer(Data("{}\n".utf8)) }
    #expect(throws: Lectura.Fallo.rechazada("x")) { try Lectura.leer(Data(#"{"type":"control_response","response":{"subtype":"error","error":"x"}}"#.utf8)) }
}

@Test func precios() {
    #expect(Precios.coste(modelo: "claude-opus-5-5", entrada: 1_000_000, cache5m: 0, cache1h: 1_000_000, leida: 1_000_000, salida: 1_000_000) == 32.2)
    #expect(Precios.coste(modelo: "claude-opus-5-7", entrada: 1, cache5m: 0, cache1h: 0, leida: 0, salida: 0) == nil)
    #expect(Precios.coste(modelo: "claude-haiku-4-5-20251001", entrada: 1_000_000, cache5m: 0, cache1h: 0, leida: 0, salida: 0) == 1)
    #expect(Precios.coste(modelo: "claude-haiku-5-5", entrada: 200_000, cache5m: 0, cache1h: 0, leida: 0, salida: 0) == 0.1)
    #expect(Precios.nombre("claude-opus-5-5") == "Opus 5.5" && Precios.nombre("claude-haiku-4-5-20251001") == "Haiku 4.5")
}

@Test func prediccion() {
    let fin = t0.addingTimeInterval(2.5 * 3600) // Media sesión.
    func p(_ uso: Double, _ m: [Muestra] = []) -> Prediccion { .calcular(Limite(id: Limite.sesion, nombre: "", uso: uso, reinicio: fin), muestras: m, ahora: t0) }
    #expect(p(30) == .holgado(alFinal: 60))
    #expect(p(80) == .seAgota(t0.addingTimeInterval(20 / 80 * 2.5 * 3600)))
    #expect(p(100) == .agotado)
    // Media hora sin gastar nada: aunque la media sea alta, el ritmo reciente manda.
    #expect(p(80, [Muestra(fecha: t0.addingTimeInterval(-1800), uso: 80, reinicio: fin)]) == .holgado(alFinal: 80))
    #expect(Prediccion.calcular(Limite(id: Limite.sesion, nombre: "", uso: 1, reinicio: t0.addingTimeInterval(4.95 * 3600)), muestras: [], ahora: t0) == .sinDatos)
}

@Test func alertaDeUmbralSoloUnaVezPorVentana() {
    let fin = t0.addingTimeInterval(3600), regla = Regla(tipo: .sube, valor: 90)
    var hechos: [String: Date] = [:]
    func n(_ a: Lectura?, _ b: Lectura) -> Int { Motor.evaluar(antes: a, ahora: b, reglas: [regla], predicciones: [:], hechos: &hechos, hora: { _ in "" }).count }
    #expect(n(nil, lectura(89, fin: fin)) == 0)
    #expect(n(lectura(89, fin: fin), lectura(91, fin: fin)) == 1)
    #expect(n(lectura(91, fin: fin), lectura(95, fin: fin.addingTimeInterval(3))) == 0)
    #expect(n(lectura(95, fin: fin), lectura(92, fin: fin.addingTimeInterval(5 * 3600))) == 1)
}

@Test func reinicios() {
    let fin = t0.addingTimeInterval(-60)
    func r(_ a: Lectura, _ b: Lectura) -> Reinicio? { Motor.reinicio(antes: a.limites[0], ahora: b.limites[0], fecha: t0) }
    #expect(r(lectura(50, fin: fin), lectura(0, fin: nil)) == .programado)
    #expect(r(lectura(50, fin: fin), lectura(2, fin: fin.addingTimeInterval(5 * 3600))) == .programado)
    let futuro = t0.addingTimeInterval(7200)
    #expect(r(lectura(50, fin: futuro), lectura(0, fin: futuro)) == .anticipado)
    #expect(r(lectura(50, fin: futuro), lectura(51, fin: futuro)) == nil)
    #expect(r(lectura(0, fin: nil), lectura(1, fin: futuro)) == nil)
}

@Test func avisoAntesDeReiniciar() {
    let regla = Regla(tipo: .antes, valor: 30, quedaMinimo: 25), fin = t0.addingTimeInterval(1200)
    var h: [String: Date] = [:]
    func n(_ uso: Double) -> Int { Motor.evaluar(antes: nil, ahora: lectura(uso, fin: fin), reglas: [regla], predicciones: [:], hechos: &h, hora: { _ in "" }).count }
    #expect(n(90) == 0); #expect(n(50) == 1); #expect(n(50) == 0)
}

@Test func noticiasDelBlog() {
    let html = """
    <a class="post-card" href="a.html"><div><span class="tag">#news</span></div><h3>Uno &amp; dos</h3><p>Texto</p><time datetime="2026-12-21">x</time></a>
    <a class="post-card" href="../whats-new.html"><span class="tag">#changelog</span><h3>No</h3><time datetime="2026-12-17">x</time></a>
    <a class="post-card" href="https://malo.example/x"><span class="tag">#news</span><h3>No</h3><time datetime="2026-12-17">x</time></a>
    """
    let n = Noticia.leer(html)
    #expect(n.count == 1 && n[0].titulo == "Uno & dos" && n[0].enlace.absoluteString == "https://amirhayek.dev/ClaudeUsage/blog/a.html")
}

@Test func estadoDelServicio() {
    _ = enEspanol
    let j = #"{"components":[{"name":"Claude Code","status":"partial_outage"},{"name":"Claude for Government","status":"major_outage"}],"incidents":[]}"#
    #expect(Servicio.leer(Data(j.utf8))?.afectados == ["Claude Code: caída parcial"])
}

@Test func nombresDeProyecto() {
    #expect(Proyecto.nombre("/Users/x/Projects_local/recetas/.claude/worktrees/agent-1") == "recetas")
    #expect(Proyecto.nombre("/Users/x/.t3/worktrees/recetas/t3-6d") == "recetas")
    #expect(Proyecto.nombre("/Users/x/.t3/scratch/2026-12-23-hola") == "Chats sueltos")
    #expect(Proyecto.nombre("/Users/x/dev/tienda/src") == "tienda" && Proyecto.nombre("/Users/x/Code/web/api") == "web")
    #expect(Proyecto.nombre("/Users/x/Developer/GitHub/web") == "web" && Proyecto.nombre("/Users/x/Developer") == "Developer")
    #expect(Proyecto.nombre("/Users/dev/Desktop/notas") == "notas") // «dev» aquí es quien usa el Mac.
    #expect(Proyecto.nombre("/Users/x/Nube/Clientes 2027/Panadería/fotos") == "fotos")
    let propias = ["* 2027", "*"]
    #expect(Proyecto.nombre("/Users/x/Nube/Clientes 2027/Panadería/fotos", propias: propias) == "Panadería" && Proyecto.nombre("/Users/x/Desktop/notas", propias: propias) == "notas")
    #expect(Proyecto.nombre("/Users/x/Documents/GitHub/web/src/api") == "web" && Proyecto.nombre("/Users/x/Desktop/notas") == "notas")
}

@Test func indexaSinRepetirYSoloLoNuevo() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir.appending(path: "p"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    func r(_ id: String, _ salida: Int, _ tool: String = "") -> String {
        let c = tool.isEmpty ? "" : #"{"type":"tool_use","id":"\#(tool)","name":"Bash"}"#
        return #"{"type":"assistant","timestamp":"2026-12-20T10:00:00Z","sessionId":"s","requestId":"r","cwd":"/Users/x/Projects_local/a","message":{"id":"\#(id)","model":"claude-opus-5-5","content":[\#(c)],"usage":{"input_tokens":10,"output_tokens":\#(salida),"cache_creation_input_tokens":5,"cache_creation":{"ephemeral_1h_input_tokens":5}}}}"# + "\n"
    }
    let yo = #"{"type":"user","uuid":"u1","timestamp":"2026-12-20T10:00:00Z","sessionId":"s","cwd":"/a","message":{"content":"hola"}}"# + "\n"
    let f = dir.appending(path: "p/s.jsonl")
    try (yo + r("m1", 1) + r("m1", 50, "t1") + r("m2", 7).dropLast()).write(to: f, atomically: true, encoding: .utf8)
    let a = try Almacen(ruta: dir.appending(path: "b.sqlite").path)
    _ = try await a.indexar(dir)
    var e = try await a.estadisticas(desde: .distantPast)
    #expect(e.respuestas == 1 && e.salida == 50 && e.herramientas == 1 && e.mensajes == 1 && e.escritos == 5) // m2 aún está a medias.
    let h = try FileHandle(forWritingTo: f); try h.seekToEnd(); try h.write(contentsOf: Data("\n".utf8)); try h.close()
    try r("m1", 50, "t1").write(to: dir.appending(path: "p/copia.jsonl"), atomically: true, encoding: .utf8)
    _ = try await a.indexar(dir)
    e = try await a.estadisticas(desde: .distantPast)
    #expect(e.respuestas == 2 && e.salida == 57 && e.herramientas == 1 && e.proyectos.first?.nombre == "a")
    #expect(try await a.indexar(dir) == 0)
    // La base no guarda ninguna ruta.
    let ruta = Data(dir.lastPathComponent.utf8)
    for x in ["b.sqlite", "b.sqlite-wal"] { if let d = try? Data(contentsOf: dir.appending(path: x)) { #expect(d.range(of: ruta) == nil) } }
}

@Test func cambiaLasRutasPorHuellas() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let b = dir.appending(path: "b.sqlite").path
    _ = try Almacen(ruta: b)
    var db: OpaquePointer?
    #expect(sqlite3_open(b, &db) == SQLITE_OK)
    sqlite3_exec(db, "INSERT INTO archivos VALUES('/Users/alguien/secreto/s.jsonl',42)", nil, nil, nil)
    sqlite3_close(db)
    _ = try Almacen(ruta: b)
    sqlite3_open(b, &db)
    var s: OpaquePointer?
    sqlite3_prepare_v2(db, "SELECT ruta,posicion FROM archivos", -1, &s, nil)
    #expect(sqlite3_step(s) == SQLITE_ROW && String(cString: sqlite3_column_text(s, 0)) == Almacen.huella("/Users/alguien/secreto/s.jsonl") && sqlite3_column_int(s, 1) == 42)
    sqlite3_finalize(s); sqlite3_close(db)
    for x in ["b.sqlite", "b.sqlite-wal"] { if let d = try? Data(contentsOf: dir.appending(path: x)) { #expect(d.range(of: Data("secreto".utf8)) == nil) } }
}

@Test func picos() {
    let f = t0
    #expect(Ventanas.picos([Muestra(fecha: t0, uso: 5, reinicio: f), Muestra(fecha: t0, uso: 9, reinicio: f.addingTimeInterval(2)), Muestra(fecha: t0, uso: 1, reinicio: f.addingTimeInterval(18000))]).map(\.pico) == [9, 1])
}

/// Con la página de verdad: MIUSO_BLOG=/ruta/blog.html swift test
@Test(.enabled(if: ProcessInfo.processInfo.environment["MIUSO_BLOG"] != nil)) func noticiasDeVerdad() throws {
    let n = Noticia.leer(try String(contentsOfFile: ProcessInfo.processInfo.environment["MIUSO_BLOG"]!, encoding: .utf8))
    #expect(n.count >= 5 && n.allSatisfy { !$0.titulo.isEmpty && !$0.resumen.isEmpty && !$0.titulo.contains("&") })
    try JSONEncoder().encode(n).write(to: URL(filePath: ProcessInfo.processInfo.environment["MIUSO_BLOG"]! + ".json"))
}

// MARK: Avisos, API local, frases y análisis

@Test func avisosDelCanal() throws {
    let j = #"""
    {"alerts":[
    {"enabled":true,"text":"Vigente","dashboardText":"Detalle. Tap to read more.","startDate":"2026-12-21","endDate":"2026-12-23","url":"https://amirhayek.dev/ClaudeUsage/blog/a.html","audience":null},
    {"enabled":true,"text":"Futuro","startDate":"2027-01-01"},
    {"enabled":true,"text":"Pasado","endDate":"2026-12-22"},
    {"enabled":false,"text":"Apagado"},
    {"enabled":true,"text":"Solo su app","audience":"pre-v4"},
    {"enabled":true,"text":"Enlace raro","url":"https://otra.example/x"},
    {"enabled":true,"text":"Enlace peligroso","url":"file:///etc/passwd"}]}
    """#
    let hoy = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 22))!
    let a = try #require(AvisoRemoto.leer(Data(j.utf8), ahora: hoy))
    #expect(a.map(\.titulo) == ["Vigente", "Enlace raro", "Enlace peligroso"])
    #expect(a[0].texto == "Detalle." && a[0].enlace != nil && a[1].enlace == nil && a[2].enlace == nil)
    #expect(AvisoRemoto.leer(Data("no".utf8)) == nil)
}
@Test(.enabled(if: ProcessInfo.processInfo.environment["MIUSO_CANAL"] != nil)) func canalReal() throws {
    let d = try Data(contentsOf: URL(filePath: ProcessInfo.processInfo.environment["MIUSO_CANAL"]!))
    let a = try #require(AvisoRemoto.leer(d))
    #expect(!a.isEmpty)
    print("CANAL", a.map(\.titulo))
}

private func pedir(_ ruta: String, metodo: String = "GET", host: String = "127.0.0.1:47600", extra: String = "", _ l: Lectura?) -> (Int, [String: Any]) {
    let p = Data("\(metodo) \(ruta) HTTP/1.1\r\nHost: \(host)\r\n\(extra)\r\n".utf8)
    let r = String(decoding: ApiLocal.responder(p, puerto: 47600, lectura: l, nombre: "Prueba", arranque: t0, ahora: t0)!, as: UTF8.self)
    let cuerpo = r.components(separatedBy: "\r\n\r\n")[1]
    #expect(r.contains("Content-Length: \(cuerpo.utf8.count)\r\n") && !r.contains("Access-Control"))
    return (Int(r.split(separator: " ")[1])!, (try? JSONSerialization.jsonObject(with: Data(cuerpo.utf8)) as? [String: Any]) ?? [:])
}
@Test func apiLocal() {
    let l = lectura(42, fin: t0.addingTimeInterval(600))
    let s = pedir("/session?x=1", l)
    #expect(s.0 == 200 && s.1["percentUsed"] as? Double == 42 && s.1["percentRemaining"] as? Double == 58 && s.1["resetsInSeconds"] as? Int == 600)
    #expect((s.1["account"] as? [String: Any])?["displayName"] as? String == "Prueba")
    #expect(pedir("/weekly", l).0 == 404 && pedir("/weekly", l).1["error"] as? String == "window_unavailable")
    #expect(pedir("/session", nil).0 == 503 && pedir("/health", nil).0 == 200 && pedir("/otra", l).0 == 404)
    #expect((pedir("/usage", l).1["limits"] as? [Any])?.count == 1)
    #expect(pedir("/session", metodo: "POST", l).0 == 405)
}
@Test func apiLocalCerradaALasWebs() {
    let l = lectura(42, fin: nil)
    #expect(pedir("/session", host: "malo.example:47600", l).0 == 403)
    #expect(pedir("/session", host: "127.0.0.1:1", l).0 == 403)
    #expect(pedir("/session", extra: "Origin: https://malo.example\r\n", l).0 == 403)
    #expect(pedir("/session", extra: "Sec-Fetch-Site: cross-site\r\n", l).0 == 403)
    #expect(pedir("/session", extra: "Sec-Fetch-Site: none\r\n", l).0 == 200)
    #expect(ApiLocal.responder(Data("GET / HTTP/1.1\r\n".utf8), puerto: 1, lectura: l, nombre: "", arranque: t0) == nil)
    #expect(ApiLocal.responder(Data(repeating: 65, count: 9000), puerto: 1, lectura: l, nombre: "", arranque: t0) != nil)
}

@Test func frasesAReglas() {
    _ = enEspanol
    let ls = [Limite(id: "session", nombre: "Sesión (5 h)", uso: 0, reinicio: nil), Limite(id: "weekly_all", nombre: "Semana", uso: 0, reinicio: nil), Limite(id: "weekly_scoped:fable", nombre: "Semana (Fable)", uso: 0, reinicio: nil)]
    func leer(_ t: String) -> [String] { TextoRegla.leer(t, limites: ls).map { "\($0.tipo.rawValue) \($0.limite) \(Int($0.valor)) \(Int($0.quedaMinimo))" } }
    #expect(leer("Avísame al 75 % y al 90 % de mi límite semanal") == ["sube weekly_all 75 0", "sube weekly_all 90 0"])
    #expect(leer("30 minutos antes del reinicio de la sesión, si aún me queda más del 25 %") == ["antes session 30 25"])
    #expect(leer("dos avisos: 2 horas antes de que se reinicie la semana") == ["antes weekly_all 120 0"])
    #expect(leer("cuando Fable baje del 50%") == ["baja weekly_scoped:fable 50 0"])
    #expect(leer("cuando me quede el 10% de la sesión") == ["sube session 90 0"])
    #expect(leer("cuando se reinicie la sesión y la semana").map { $0.prefix(15) } == ["reinicio sessio", "reinicio weekly"])
    #expect(leer("si voy camino de agotar la semana").first?.hasPrefix("ritmo weekly_all") == true)
    #expect(leer("si Claude se cae").first?.hasPrefix("servicio") == true)
    #expect(leer("hola qué tal").isEmpty)
    #expect(Regla(tipo: .antes, valor: 30, quedaMinimo: 25).frase(ls).map(\.texto).joined() == "30 min antes de que se reinicie la sesión (5 h), si queda al menos el 25 %")
}

@Test func reiniciosRitmoYAnalisis() {
    let fin = t0.addingTimeInterval(3600), fin2 = fin.addingTimeInterval(5 * 3600)
    let m = [Muestra(fecha: t0, uso: 80, reinicio: fin), Muestra(fecha: t0.addingTimeInterval(600), uso: 90, reinicio: fin), Muestra(fecha: t0.addingTimeInterval(1200), uso: 100, reinicio: fin),
             Muestra(fecha: fin.addingTimeInterval(1800), uso: 2, reinicio: fin2)]
    #expect(Ventanas.reinicios(m, limite: Limite.sesion) == [Marca(fecha: fin, tipo: .programado)])
    let antes = [Muestra(fecha: t0, uso: 80, reinicio: fin), Muestra(fecha: t0.addingTimeInterval(300), uso: 0, reinicio: fin2)]
    #expect(Ventanas.reinicios(antes, limite: Limite.sesion).map(\.tipo) == [.anticipado])
    #expect(Ritmo.porHora(m, en: t0.addingTimeInterval(600)) == 60)
    #expect(Ritmo.porHora(m, en: t0) == nil && Ritmo.porHora(m, en: t0.addingTimeInterval(3000)) == nil)
    let a = Analisis.calcular(sesion: m, semana: [])
    #expect(a.sesiones == 2 && a.sesionMedia == 51 && a.alLimite == 1 && a.encaje == .pocosDatos)
    #expect(abs((a.hastaElLimite ?? 0) - 15_600) < 1)
    let plano = (0..<10).map { Muestra(fecha: t0.addingTimeInterval(Double($0) * 60), uso: $0 < 5 ? 1 : 2, reinicio: fin) }
    #expect(Ventanas.simplificar(plano).count == 4)
    let w = DatosWidget(nombre: "", plan: nil, fecha: t0, limites: lectura(50, fin: fin).limites, restante: false, reinicios: true, aviso: "x")
    #expect(w.enMomento(t0).limites[0].uso == 50 && w.enMomento(fin).limites[0].uso == 0 && w.enMomento(fin).aviso == nil)
}

@Test func tiempoSinContarDosVeces() {
    let cal = Calendar.current, dia = cal.startOfDay(for: t0), diez = dia.addingTimeInterval(36000)
    func s(_ min: Double, _ p: String, _ c: Double = 1, m: Bool = false) -> Suceso { Suceso(fecha: diez.addingTimeInterval(min * 60), proyecto: p, coste: c, mensaje: m) }
    // Dos proyectos a la vez durante 10 minutos, una pausa de una hora y 5 minutos más.
    let j = Actividad.jornadas([s(0, "a", m: true), s(4, "b"), s(5, "a"), s(10, "b"), s(70, "a"), s(75, "a")])
    let p = Actividad.porProyecto(j)
    #expect(p.map(\.nombre) == ["a", "b"] && p.map(\.segundos) == [360, 540] && p[0].mensajes == 1 && abs(p[0].parte - 66.67) < 0.01)
    // El tramo que cruza la medianoche solo cuenta desde las 0:00.
    let n = Actividad.jornadas([Suceso(fecha: dia.addingTimeInterval(-120), proyecto: "a", coste: 0, mensaje: false), Suceso(fecha: dia.addingTimeInterval(60), proyecto: "a", coste: 0, mensaje: false)])
    #expect(n.map(\.segundos) == [0, 60])
}

@Test func frases() {
    _ = enEspanol
    func c(_ s: Double, _ w: Double, _ ps: Prediccion = .sinDatos, _ pw: Prediccion = .sinDatos, dias: Double = 4) -> Consejo {
        let l = Lectura(fecha: t0, plan: nil, limites: [Limite(id: Limite.sesion, nombre: "", uso: s, reinicio: t0.addingTimeInterval(3600)), Limite(id: Limite.semana, nombre: "", uso: w, reinicio: t0.addingTimeInterval(dias * 86400))])
        return .dar(l, [Limite.sesion: ps, Limite.semana: pw], ahora: t0, momento: { _ in "luego" }, duracion: { "\(Int($0 / 60)) min" })
    }
    #expect(c(10, 40).titulo == "Vas bien" && c(10, 40).detalle.contains("15 % al día"))
    #expect(c(10, 5).titulo == "Vas muy sobrado")
    #expect(c(100, 40).tono == .parado && c(100, 40).detalle.contains("60 min") && c(100, 100).titulo == "Has agotado la semana")
    #expect(c(80, 40, .seAgota(t0.addingTimeInterval(1800))).detalle.contains("30 min"))
    #expect(c(10, 80, .sinDatos, .seAgota(t0.addingTimeInterval(86400))).detalle.contains("5 % al día"))
    #expect(c(10, 80, dias: 0.5).detalle.contains("20 %"))
}

@Test func importaElHistorialDeLaOtraApp() async throws {
    let ref = t0.timeIntervalSinceReferenceDate
    func l(_ min: Double, _ s: Double, _ cuenta: String = "yo", fecha: String? = nil) -> String {
        #"{"timestamp":\#(fecha ?? "\(ref + min * 60)"),"sessionPercentage":\#(s),"sessionResetsAt":\#(ref + 9000),"weeklyAllModelsPercentage":3,"weeklyResetsAt":\#(ref + 90000),"accountUUID":"\#(cuenta)","extraWindowSamples":[{"label":"Fable","percentage":2,"resetsAt":\#(ref + 90000),"kind":"x"}]}"#
    }
    let texto = [l(0, 1), l(20, 2), l(20, 2), l(30, 50, "otra"), "roto", "", l(40, 3, fecha: "\"\(ISO8601DateFormatter().string(from: t0.addingTimeInterval(2400)))\"")].joined(separator: "\n")
    let r = Importar.leer([Data(texto.utf8)])
    #expect(r.lecturas == 3 && r.saltadas == 1 && r.otrasCuentas == 1)
    #expect(r.muestras[Limite.sesion]?.map(\.uso) == [1, 2, 3] && r.muestras["weekly_scoped:fable"]?.count == 3)
    #expect(abs(r.muestras[Limite.sesion]![0].fecha.timeIntervalSince(t0)) < 1 && abs(r.muestras[Limite.sesion]![0].reinicio!.timeIntervalSince(t0) - 9000) < 1)
    // También como una sola lista, con las lecturas dentro de otro objeto, y en milisegundos.
    let lista = #"{"entries":[{"entry":\#(l(0, 7, fecha: "\(Int(t0.timeIntervalSince1970 * 1000))"))}]}"#
    #expect(Importar.leer([Data(lista.utf8)]).muestras[Limite.sesion]?.first?.fecha == t0)
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir.appending(path: "x"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    for n in ["x/history.jsonl", "Cookies.json", "x/session.json"] { try Data(texto.utf8).write(to: dir.appending(path: n)) }
    #expect(Importar.buscar(en: dir).map(\.lastPathComponent) == ["history.jsonl"])
    let a = try Almacen(ruta: dir.appending(path: "b.sqlite").path)
    // Una lectura propia a los 22 minutos: la importada de los 20 sobra.
    try await a.guardar(Lectura(fecha: t0.addingTimeInterval(1320), plan: nil, limites: [Limite(id: Limite.sesion, nombre: "", uso: 2.4, reinicio: t0.addingTimeInterval(9000))]))
    #expect(try await a.importar(r) == 2 + 3 + 3)
    #expect(try await a.muestras(Limite.sesion, desde: .distantPast).map(\.uso) == [1, 2.4, 3])
    #expect(try await a.importar(r) == 0)
}

@Test func laCifraEsLaQueEnsenaClaude() {
    func v(_ uso: Double, _ oficial: Double? = nil) -> Double { Limite(id: "x", nombre: "", uso: uso, reinicio: nil, oficial: oficial).visto }
    // Lecturas reales del 23 de diciembre: 9,3 → 10 % y 5,3 → 6 %.
    #expect(v(9.3, 10) == 10 && v(9.3) == 10 && v(5.3) == 6 && v(9) == 9 && v(0) == 0 && v(0.1) == 1 && v(100) == 100)
    let fin = t0.addingTimeInterval(60), l = lectura(50, fin: fin)
    #expect(l.enMomento(t0).limites[0].visto == 50 && l.enMomento(fin).limites[0].visto == 0 && l.enMomento(fin).limites[0].reinicio == nil)
}

@Test func mensajesTuyos() {
    #expect(!Registro.ajeno("hola") && !Registro.ajeno("<ide_opened_file>a.swift</ide_opened_file>\narregla esto") && !Registro.ajeno("<pasted_content>x</pasted_content>"))
    #expect(Registro.ajeno("<ide_opened_file>a.swift</ide_opened_file>") && Registro.ajeno("<command-name>/clear</command-name>") && Registro.ajeno("[Request interrupted by user]"))
}

@Test func respuestasAMedias() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    func r(_ id: String, _ fin: String) -> String {
        #"{"type":"assistant","timestamp":"2026-12-20T10:00:00Z","sessionId":"s","requestId":"r","message":{"id":"\#(id)","model":"claude-opus-5-5","stop_reason":\#(fin),"content":[],"usage":{"input_tokens":1,"output_tokens":5}}}"# + "\n"
    }
    try (r("a", "null") + r("a", "\"end_turn\"") + r("b", "null") + r("c", "\"tool_use\"") + r("c", "null")).write(to: dir.appending(path: "s.jsonl"), atomically: true, encoding: .utf8)
    let a = try Almacen(ruta: dir.appending(path: "b.sqlite").path)
    _ = try await a.indexar(dir)
    let e = try await a.estadisticas(desde: .distantPast)
    #expect(e.respuestas == 3 && e.aMedias == 1)
}

@Test func soloOpinaConSemanasEnteras() {
    let semana: TimeInterval = 7 * 86400, ahora = t0
    // Lecturas de una semana que acabó hace «n» semanas, vista hasta «antes» horas del final.
    func w(_ n: Double, _ uso: Double, antes: Double = 1) -> Muestra { let fin = ahora.addingTimeInterval(-n * semana + 3600); return Muestra(fecha: fin.addingTimeInterval(-antes * 3600), uso: uso, reinicio: fin) }
    func a(_ m: [Muestra]) -> Analisis { .calcular(sesion: [], semana: m, ahora: ahora) }
    let enMarcha = Muestra(fecha: ahora, uso: 3, reinicio: ahora.addingTimeInterval(5 * 86400))
    #expect(a([enMarcha]).encaje == .pocosDatos && a([w(1, 80), enMarcha]).encaje == .pocosDatos)
    #expect(a([w(2, 70), w(1, 90), enMarcha]).semanaMedia == 80 && a([w(2, 70), w(1, 90), enMarcha]).encaje == .justo)
    // Una semana que se dejó de mirar a medias no cuenta.
    #expect(a([w(2, 10, antes: 72), w(1, 90)]).semanas == 1)
}

@Test func recuentoComprobadoConClaude() {
    var l = lectura(1, fin: nil)
    #expect(l.cuadra(5) == nil)
    l.peticiones = 2955
    #expect(l.cuadra(2953) == true && l.cuadra(2955) == true && l.cuadra(2500) == false && l.cuadra(0) == false)
}

@Test func reglasEnIngles() {
    let ls = [Limite(id: Limite.sesion, nombre: "Session (5 h)", uso: 0, reinicio: nil), Limite(id: Limite.semana, nombre: "Week", uso: 0, reinicio: nil), Limite(id: "weekly_scoped:fable", nombre: "Week (Fable)", uso: 0, reinicio: nil)]
    func leer(_ t: String) -> [String] { TextoRegla.leer(t, limites: ls).map { "\($0.tipo.rawValue) \($0.limite) \(Int($0.valor)) \(Int($0.quedaMinimo))" } }
    #expect(leer("Tell me at 75% and 90% of the week") == ["sube weekly_all 75 0", "sube weekly_all 90 0"])
    #expect(leer("30 minutes before the session resets, if more than 25% is left") == ["antes session 30 25"])
    #expect(leer("Tell me 30 minutes before the session resets if I still have more than 25% left") == ["antes session 30 25"])
    #expect(leer("If I'm on track to use up the week").first?.hasPrefix("ritmo weekly_all") == true)
    #expect(leer("when fable passes 50%") == ["sube weekly_scoped:fable 50 0"])
    #expect(leer("when the week resets").first?.hasPrefix("reinicio weekly_all") == true)
    #expect(leer("when I run out of session").first == "sube session 100 0")
    #expect(leer("if Claude is down").first?.hasPrefix("servicio") == true && leer("hello there").isEmpty)
}

@Test func leeLosLimitesAunqueFalteLaLista() throws {
    let fin = #""resets_at":"2026-12-23T16:30:00+00:00""#
    let j = #"{"type":"control_response","response":{"subtype":"success","response":{"rate_limits":{"five_hour":{"utilization":11,"utilization_precise":10.9,\#(fin)},"seven_day":{"utilization":6,"utilization_precise":5.5,\#(fin)},"model_scoped":[{"display_name":"Fable","utilization":0,"utilization_precise":0,\#(fin)}]}}}}"#
    let l = try Lectura.leer(Data(j.utf8))
    #expect(l.limites.map(\.id) == ["session", "weekly_all", "weekly_scoped:fable"] && l.limites.map(\.visto) == [11, 6, 0] && l.limites[0].uso == 10.9 && l.limites[2].reinicio != nil)
}

@Test func idiomas() {
    // Sin tocar el idioma global mientras corren otras pruebas: se mira la tabla y cómo se rellenan los huecos.
    #expect(Traducciones.tabla["Open {0} to see your limits"]?.count == 3 && Traducciones.tabla.count > 300)
    #expect(Traducciones.tabla["\nClaude is having problems right now"]?[2] == "\nClaude hat gerade Probleme" && Traducciones.tabla["When "]?[2] == "Meldung: ")
    let n = 3, f: Frase = "\(n) of \("{0}")"
    #expect(f.clave == "{0} of {1}" && f.rellenar("{1} de {0}") == "{0} de 3" && f.rellenar("sin huecos {9}") == "sin huecos {9}")
    #expect((Frase(stringInterpolation: { var t = Frase.Trozos(literalCapacity: 0, interpolationCount: 1); t.appendInterpolation("23 dic."); return t }())).rellenar("Desde el {0}. Más.") == "Desde el 23 dic. Más.")
    #expect(Idioma.de.real == .de && Idioma.sistema.real != .sistema)
}
@Test func reglasEnLosDemasIdiomas() {
    let ls = [Limite(id: Limite.sesion, nombre: "Sesión (5 h)", uso: 1, reinicio: nil), Limite(id: Limite.semana, nombre: "Semana", uso: 1, reinicio: nil)]
    func son(_ t: String, _ r: [(Regla.Tipo, String, Double, Double)]) { let x = TextoRegla.leer(t, limites: ls); #expect(x.map { "\($0.tipo) \($0.limite) \($0.valor) \($0.quedaMinimo)" } == r.map { "\($0.0) \($0.1) \($0.2) \($0.3)" }, "\(t)") }
    // Los ejemplos que enseña la app tienen que entenderse en todos los idiomas.
    for i in 0..<3 {
        func t(_ en: String) -> String { Traducciones.tabla[en]![i] }
        son(t("Tell me at 75% and 90% of the week"), [(.sube, Limite.semana, 75, 0), (.sube, Limite.semana, 90, 0)])
        son(t("30 minutes before the session resets, if more than 25% is left"), [(.antes, Limite.sesion, 30, 25)])
        son(t("Tell me 30 minutes before the session resets if I still have more than 25% left"), [(.antes, Limite.sesion, 30, 25)])
        son(t("If I'm on track to use up the week"), [(.ritmo, Limite.semana, TextoRegla.leer("si voy camino de agotar la semana", limites: ls)[0].valor, 0)])
    }
    son("quan em quedi el 10 % de la sessió", [(.sube, Limite.sesion, 90, 0)])
    son("quand il reste 10 % de la semaine", [(.sube, Limite.semana, 90, 0)])
    son("wenn noch 10 Prozent der Woche übrig sind", [(.sube, Limite.semana, 90, 0)])
    son("eine Stunde vor dem Reset der Sitzung", [(.antes, Limite.sesion, 60, 0)])
    son("une heure avant la réinitialisation de la semaine", [(.antes, Limite.semana, 60, 0)])
}
@Test func avisosPropios() throws {
    let j = #"{"avisos":[{"id":"a","desde":"2026-12-21","hasta":"2027-01-03","enlace":"https://support.claude.com/x","textos":{"es":{"titulo":"Hola","texto":"Detalle"},"en":{"titulo":"Hi","texto":"Detail"}}},{"id":"b","hasta":"2026-12-01","textos":{"es":{"titulo":"Caducado"}}},{"id":"c","enlace":"file:///etc","textos":{"en":{"titulo":"Only English"}}},{"id":"d","textos":{}}]}"#
    let hoy = ISO8601DateFormatter().date(from: "2026-12-23T12:00:00Z")!, a = try #require(AvisoRemoto.leerPropios(Data(j.utf8), ahora: hoy))
    #expect(a.map(\.id) == ["aviso:a", "aviso:c"] && a.map(\.titulo) == ["Hola", "Only English"] && a[0].enlace != nil && a[1].enlace == nil)
    #expect(AvisoRemoto.leerPropios(Data("404".utf8)) == nil)
}
/// El archivo que recibirán todos: cada aviso, con enlace seguro y en los cinco idiomas.
@Test func archivoDeAvisos() throws {
    let u = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "avisos/avisos.json")
    let lista = try #require((JSONSerialization.jsonObject(with: Data(contentsOf: u)) as? [String: Any])?["avisos"] as? [[String: Any]])
    #expect(Set(lista.compactMap { $0["id"] as? String }).count == lista.count)
    for a in lista {
        let t = try #require(a["textos"] as? [String: [String: String]])
        #expect(Set(t.keys) == Set(Idioma.allCases.filter { $0 != .sistema }.map(\.rawValue)))
        #expect(t.values.allSatisfy { (1...200).contains($0["titulo"]?.count ?? 0) && (1...600).contains($0["texto"]?.count ?? 0) })
        if let e = a["enlace"] as? String { #expect(e.hasPrefix("https://")) }
    }
}

/// Una lectura suelta de hace meses no estira el historial.
@Test func empiezanLasLecturas() {
    let t = Date(timeIntervalSince1970: 1_790_000_000), m = { (d: Double) in Muestra(fecha: t.addingTimeInterval(d * 86400), uso: 1, reinicio: nil) }
    #expect(Ventanas.empiezan([]) == nil)
    #expect(Ventanas.empiezan([m(0), m(1), m(2)]) == t)
    #expect(Ventanas.empiezan([m(-141), m(0), m(1)]) == t)
    // Un mes sin usar la app, con historial de verdad antes, no lo borra.
    #expect(Ventanas.empiezan((0..<9).map { m(Double($0)) } + [m(40)]) == t)
}

@Test func versionNueva() {
    func v(_ x: String, _ actual: String = "0.9.1") -> String? { AvisoRemoto.versionNueva(Data(#"{"version":"\#(x)","avisos":[]}"#.utf8), actual: actual) }
    #expect(v("0.10") == "0.10" && v("0.9.2") == "0.9.2" && v("1.0") == "1.0")
    #expect(v("0.9.1") == nil && v("0.9") == nil && v("0.5") == nil)
    #expect(v("<b>9</b>") == nil && v("") == nil && v("9.9999999999999") == nil)
    #expect(AvisoRemoto.versionNueva(Data(#"{"avisos":[]}"#.utf8), actual: "0.1") == nil && AvisoRemoto.versionNueva(Data("404".utf8), actual: "0.1") == nil)
}

// MARK: Conversaciones abiertas

private func charla(_ id: String, _ e: Conversacion.Estado, _ s: Double, pid: Int32 = 1) -> Conversacion {
    Conversacion(id: id, pid: pid, nombre: id, carpeta: "", origen: "cli", estado: e, desde: t0.addingTimeInterval(s), abierta: t0)
}

@Test func leeElEstadoDeUnaConversacion() {
    _ = enEspanol
    func leer(_ extra: String) -> Conversacion? { .leer(Data(#"{"pid":12,"sessionId":"a","cwd":"/Users/x/Projects/web","startedAt":1800000000000,"entrypoint":"cli"\#(extra)}"#.utf8)) }
    #expect(leer("") == nil) // Sin estado: una consulta suelta, como la de los límites.
    let c = leer(#","status":"busy","name":"Portada","statusUpdatedAt":1800000005000"#)
    #expect(c?.estado == .trabajando && c?.nombre == "Portada" && c?.desde == t0.addingTimeInterval(5))
    #expect(leer(#","status":"waiting","waitingFor":"permission prompt""#)?.estado == .permiso)
    #expect(leer(#","status":"waiting","waitingFor":"input needed""#)?.estado == .respuesta)
    #expect(leer(#","status":"waiting""#)?.estado == .respuesta)
    #expect(leer(#","status":"idle""#)?.estado == .libre && leer(#","status":"algo nuevo""#)?.estado == .libre)
    #expect(leer(#","status":"idle""#)?.nombre == "web")
    #expect(Conversacion.leer(Data("{".utf8)) == nil)
}

@Test func laQueTeEsperaManda() {
    #expect(Conversacion.principal([charla("a", .libre, 9)]) == nil)
    #expect(Conversacion.principal([charla("a", .trabajando, 9), charla("b", .trabajando, 3), charla("c", .libre, 20)])?.id == "a")
    #expect(Conversacion.principal([charla("a", .trabajando, 9), charla("b", .respuesta, 1), charla("c", .permiso, 2)])?.id == "c")
    let v = Conversacion.visibles([charla("vieja", .libre, 0), charla("nueva", .libre, 800), charla("t", .trabajando, 0), charla("p", .permiso, 0)], ahora: t0.addingTimeInterval(1000))
    #expect(v.map(\.id) == ["p", "t", "nueva"])
}

@Test func elTurnoCuentaLasEsperas() {
    var t = Turnos()
    #expect(t.mirar([charla("a", .trabajando, 0)]).isEmpty)
    #expect(t.mirar([charla("a", .permiso, 60)]).isEmpty)
    #expect(t.mirar([charla("a", .trabajando, 90)]).isEmpty && t.inicio["a"] == t0)
    #expect(t.mirar([charla("a", .libre, 300)]) == [300])
    #expect(t.mirar([charla("a", .libre, 300)]).isEmpty)
    // Cerrada a medias: ni suena ni se queda.
    _ = t.mirar([charla("b", .trabajando, 0)])
    #expect(t.mirar([]).isEmpty && t.inicio.isEmpty)
}

@Test func leeLaCarpetaSinTocarLasClaves() throws {
    let d = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: d) }
    let yo = ProcessInfo.processInfo.processIdentifier
    func poner(_ n: String, _ pid: Int32, _ id: String, _ estado: String, _ abierta: Date, _ desde: Double = 0) throws {
        try Data(#"{"pid":\#(pid),"sessionId":"\#(id)","startedAt":\#(Int(abierta.timeIntervalSince1970 * 1000)),"statusUpdatedAt":\#(Int((abierta.timeIntervalSince1970 + desde) * 1000)),"status":"\#(estado)"}"#.utf8).write(to: d.appending(path: n))
    }
    try poner("\(yo).json", yo, "viva", "busy", Date())
    try poner("1.json", yo, "viva", "idle", Date(), -50) // La misma, reabierta: gana la última.
    try poner("2.json", yo, "reciclada", "busy", Date(timeIntervalSince1970: 1_000_000)) // Ese número es ya de otro programa.
    try poner("3.json", 999_999_9, "muerta", "busy", Date())
    try poner("4.secreto.json", yo, "clave", "busy", Date())
    try poner("5.key", yo, "clave", "busy", Date())
    let l = LectorConversaciones(d)
    #expect(l.leer().map(\.id) == ["viva"] && l.leer().first?.estado == .trabajando)
    // A medio escribir se queda lo de antes; al borrarse, desaparece.
    try Data("{\"pid\"".utf8).write(to: d.appending(path: "\(yo).json"))
    #expect(l.leer().first?.estado == .trabajando)
    try FileManager.default.removeItem(at: d.appending(path: "\(yo).json"))
    #expect(l.leer().first?.estado == .libre)
    #expect(LectorConversaciones(d.appending(path: "no")).leer().isEmpty)
}

@Test func sabeQueHaceClaude() {
    let usa = #"{"type":"assistant","message":{"content":[{"type":"text","text":"x"},{"type":"tool_use","name":"Edit"}]}}"#
    let fin = #"{"type":"user","message":{"content":[{"type":"tool_result"}]}}"#
    #expect(Faena.leer(Data("a medias}\n\(usa)\n{\"type\":\"system\"}\n".utf8)) == .herramienta("Edit"))
    #expect(Faena.leer(Data("\(usa)\n\(fin)\n".utf8)) == .pensando)
    #expect(Faena.leer(Data("nada".utf8)) == nil)
}
