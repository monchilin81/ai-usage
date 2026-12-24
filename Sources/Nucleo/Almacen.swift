import CryptoKit
import Foundation
import SQLite3

public struct FalloBase: Error { public var mensaje: String }

/// Envoltorio mínimo de SQLite.
private final class Base {
    private var db: OpaquePointer?
    private var preparadas: [String: OpaquePointer] = [:]
    init(_ ruta: String) throws {
        guard sqlite3_open(ruta, &db) == SQLITE_OK else { throw FalloBase(mensaje: "No se puede abrir la base de datos.") }
        sqlite3_busy_timeout(db, 5000)
    }
    deinit {
        preparadas.values.forEach { sqlite3_finalize($0) }
        sqlite3_close(db)
    }
    func guion(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw FalloBase(mensaje: String(cString: sqlite3_errmsg(db))) }
    }
    @discardableResult
    func consulta<T>(_ sql: String, _ valores: [Any?] = [], _ fila: (Fila) -> T) throws -> [T] {
        let s: OpaquePointer
        if let p = preparadas[sql] { s = p } else {
            var p: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &p, nil) == SQLITE_OK, let p else { throw FalloBase(mensaje: String(cString: sqlite3_errmsg(db))) }
            preparadas[sql] = p
            s = p
        }
        defer { sqlite3_reset(s); sqlite3_clear_bindings(s) }
        for (i, v) in valores.enumerated() {
            let n = Int32(i + 1)
            switch v {
            case let x as Int: sqlite3_bind_int64(s, n, Int64(x))
            case let x as Double: sqlite3_bind_double(s, n, x)
            case let x as Date: sqlite3_bind_double(s, n, x.timeIntervalSince1970)
            case let x as String: sqlite3_bind_text(s, n, x, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            default: sqlite3_bind_null(s, n)
            }
        }
        var r: [T] = []
        while true {
            switch sqlite3_step(s) {
            case SQLITE_ROW: r.append(fila(Fila(s: s)))
            case SQLITE_DONE: return r
            default: throw FalloBase(mensaje: String(cString: sqlite3_errmsg(db)))
            }
        }
    }
    func ejecutar(_ sql: String, _ valores: [Any?] = []) throws { try consulta(sql, valores) { _ in } }
    struct Fila {
        let s: OpaquePointer
        func nulo(_ i: Int32) -> Bool { sqlite3_column_type(s, i) == SQLITE_NULL }
        func entero(_ i: Int32) -> Int { Int(sqlite3_column_int64(s, i)) }
        func real(_ i: Int32) -> Double { sqlite3_column_double(s, i) }
        func texto(_ i: Int32) -> String { sqlite3_column_text(s, i).map { String(cString: $0) } ?? "" }
        func fecha(_ i: Int32) -> Date? { nulo(i) ? nil : Date(timeIntervalSince1970: real(i)) }
    }
}

public struct Grupo: Hashable, Sendable, Identifiable {
    public var nombre: String
    public var coste: Double
    public var respuestas: Int
    public var tokens: Int
    public var sesiones: Int
    public var id: String { nombre }
}
public struct Conteo: Hashable, Sendable, Identifiable {
    public var nombre: String
    public var veces: Int
    public var id: String { nombre }
}
public struct Estadisticas: Sendable {
    public var respuestas = 0, mensajes = 0, sesiones = 0, herramientas = 0, subagentes = 0
    /// Tokens nuevos: lo que envías, lo que se guarda en caché y lo que responde Claude.
    public var entrada = 0, escritos = 0, leidos = 0, salida = 0
    public var coste = 0.0
    public var sinPrecio = 0
    /// Respuestas que Claude Code apuntó a medias: su gasto real es mayor.
    public var aMedias = 0
    public var modelos: [Grupo] = [], proyectos: [Grupo] = []
    public var usos: [Conteo] = []
    /// [día de la semana, 0 = lunes][hora] → respuestas.
    public var horas = Array(repeating: Array(repeating: 0, count: 24), count: 7)
    public init() {}
}

/// Guarda el historial en este Mac (Application Support). Nada sale de aquí.
public actor Almacen {
    private let base: Base

    public init(ruta: String) throws {
        base = try Base(ruta)
        try base.guion("""
        PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;
        CREATE TABLE IF NOT EXISTS ajustes(clave TEXT PRIMARY KEY, valor TEXT);
        CREATE TABLE IF NOT EXISTS muestras(limite TEXT, ts REAL, uso REAL, reinicio REAL, PRIMARY KEY(limite, ts)) WITHOUT ROWID;
        CREATE TABLE IF NOT EXISTS archivos(ruta TEXT PRIMARY KEY, posicion INTEGER);
        CREATE TABLE IF NOT EXISTS respuestas(id TEXT PRIMARY KEY, ts REAL, modelo TEXT, proyecto TEXT, sesion TEXT, agente TEXT,
          entrada INTEGER, cache5m INTEGER, cache1h INTEGER, leida INTEGER, salida INTEGER, rapido INTEGER, coste REAL, abierta INTEGER);
        CREATE INDEX IF NOT EXISTS respuestas_ts ON respuestas(ts);
        CREATE TABLE IF NOT EXISTS usos(id TEXT PRIMARY KEY, ts REAL, nombre TEXT);
        CREATE INDEX IF NOT EXISTS usos_ts ON usos(ts);
        CREATE TABLE IF NOT EXISTS turnos(id TEXT PRIMARY KEY, ts REAL, proyecto TEXT, sesion TEXT);
        CREATE INDEX IF NOT EXISTS turnos_ts ON turnos(ts);
        """)
        // Si cambia lo que se saca de los registros, se vuelven a leer enteros (sin borrar nada de lo guardado).
        if try base.consulta("SELECT 1 FROM pragma_table_info('respuestas') WHERE name='abierta'", [], { _ in 1 }).isEmpty { try base.guion("ALTER TABLE respuestas ADD COLUMN abierta INTEGER") }
        if try base.consulta("SELECT valor FROM ajustes WHERE clave='registros'", [], { $0.texto(0) }).first != "2" {
            try base.guion("BEGIN; UPDATE archivos SET posicion=0; INSERT OR REPLACE INTO ajustes VALUES('registros','2'); COMMIT")
        }
        try Almacen.recalcularSiHaceFalta(base)
        // Antes se guardaba la ruta de cada registro: se cambia por su huella y se limpia el hueco que deja.
        let rutas = try base.consulta("SELECT ruta FROM archivos WHERE ruta LIKE '/%'") { $0.texto(0) }
        if !rutas.isEmpty {
            try base.guion("BEGIN")
            for r in rutas { try base.ejecutar("UPDATE OR REPLACE archivos SET ruta=? WHERE ruta=?", [Almacen.huella(r), r]) }
            try base.guion("COMMIT; VACUUM; PRAGMA wal_checkpoint(TRUNCATE)")
        }
    }
    /// Para saber qué archivo es sin guardar su ruta, que lleva nombres de carpetas.
    static func huella(_ ruta: String) -> String { SHA256.hash(data: Data(ruta.utf8)).map { String(format: "%02x", $0) }.joined() }

    private static func recalcularSiHaceFalta(_ base: Base) throws {
        guard try base.consulta("SELECT valor FROM ajustes WHERE clave='precios'", [], { $0.texto(0) }).first != Precios.version else { return }
        let filas = try base.consulta("SELECT id,modelo,entrada,cache5m,cache1h,leida,salida,rapido FROM respuestas") { f in
            (f.texto(0), Precios.coste(modelo: f.texto(1), entrada: f.entero(2), cache5m: f.entero(3), cache1h: f.entero(4), leida: f.entero(5), salida: f.entero(6), rapido: f.entero(7) == 1))
        }
        try base.guion("BEGIN")
        for (id, c) in filas { try base.ejecutar("UPDATE respuestas SET coste=? WHERE id=?", [c, id]) }
        try base.ejecutar("INSERT OR REPLACE INTO ajustes VALUES('precios',?)", [Precios.version])
        try base.guion("COMMIT")
    }

    // MARK: Límites

    /// Guarda una lectura. Si nada ha cambiado, solo una muestra cada 10 minutos.
    public func guardar(_ l: Lectura) throws {
        for x in l.limites {
            let u = try base.consulta("SELECT ts,uso,reinicio FROM muestras WHERE limite=? ORDER BY ts DESC LIMIT 1", [x.id]) { Muestra(fecha: $0.fecha(0)!, uso: $0.real(1), reinicio: $0.fecha(2)) }.first
            if let u, u.uso == x.uso, Ventanas.misma(u.reinicio, x.reinicio), l.fecha.timeIntervalSince(u.fecha) < 600 { continue }
            try base.ejecutar("INSERT OR REPLACE INTO muestras VALUES(?,?,?,?)", [x.id, l.fecha, x.uso, x.reinicio])
        }
    }
    public func muestras(_ limite: String, desde: Date) throws -> [Muestra] {
        try base.consulta("SELECT ts,uso,reinicio FROM muestras WHERE limite=? AND ts>=? ORDER BY ts", [limite, desde]) { Muestra(fecha: $0.fecha(0)!, uso: $0.real(1), reinicio: $0.fecha(2)) }
    }
    public func csv() throws -> String {
        let f = ISO8601DateFormatter()
        let filas = try base.consulta("SELECT ts,limite,uso,reinicio FROM muestras ORDER BY ts") { r in
            "\(f.string(from: r.fecha(0)!)),\(r.texto(1)),\(r.real(2)),\(r.fecha(3).map(f.string) ?? "")"
        }
        return (["fecha,limite,uso_porcentaje,reinicio"] + filas).joined(separator: "\n") + "\n"
    }

    func anadir(_ limite: String, _ m: [Muestra]) throws {
        try base.guion("BEGIN")
        do {
            for x in m { try base.ejecutar("INSERT OR IGNORE INTO muestras VALUES(?,?,?,?)", [limite, x.fecha, x.uso, x.reinicio]) }
            try base.guion("COMMIT")
        } catch { try? base.guion("ROLLBACK"); throw error }
    }

    /// Borra las lecturas de los límites. Las estadísticas de Claude Code no se tocan.
    public func borrarMuestras() throws { try base.ejecutar("DELETE FROM muestras") }

    // MARK: Claude Code

    /// Lee lo nuevo de los registros. Devuelve cuántas respuestas ha visto. Los registros solo se leen, nunca se tocan;
    /// lo ya guardado se conserva aunque Claude Code borre después el archivo.
    public func indexar(_ raiz: URL, progreso: @Sendable (Double) -> Void = { _ in }) throws -> Int {
        guard let e = FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        let vistos = Dictionary(try base.consulta("SELECT ruta,posicion FROM archivos") { ($0.texto(0), $0.entero(1)) }, uniquingKeysWith: { a, _ in a })
        var pendientes: [(url: URL, desde: Int, tam: Int)] = []
        for case let u as URL in e where u.pathExtension == "jsonl" {
            let tam = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            var desde = vistos[Almacen.huella(u.path)] ?? 0
            if desde > tam { desde = 0 }
            if tam > desde { pendientes.append((u, desde, tam)) }
        }
        let total = Double(max(1, pendientes.reduce(0) { $0 + $1.tam - $1.desde }))
        var hecho = 0, respuestas = 0
        for p in pendientes {
            try base.guion("BEGIN")
            do {
                let fin = try recorrerLineas(p.url, desde: UInt64(p.desde)) { linea in
                    switch Registro.leer(linea) {
                    case .respuesta(let r): respuestas += 1; try guardar(r)
                    case .turno(let t): try base.ejecutar("INSERT OR IGNORE INTO turnos VALUES(?,?,?,?)", [t.id, t.fecha, t.proyecto, t.sesion])
                    case nil: break
                    }
                }
                try base.ejecutar("INSERT OR REPLACE INTO archivos VALUES(?,?)", [Almacen.huella(p.url.path), Int(fin)])
                try base.guion("COMMIT")
            } catch let f as FalloBase {
                try? base.guion("ROLLBACK")
                throw f
            } catch {
                try? base.guion("ROLLBACK") // Un archivo ilegible no para el resto.
            }
            hecho += p.tam - p.desde
            progreso(Double(hecho) / total)
        }
        return respuestas
    }

    /// Cada respuesta sale varias veces en los registros (una por bloque, y en copias de la conversación): se queda el máximo.
    private func guardar(_ r: Registro.Respuesta) throws {
        let c = Precios.coste(modelo: r.modelo, entrada: r.entrada, cache5m: r.cache5m, cache1h: r.cache1h, leida: r.leida, salida: r.salida, rapido: r.rapido)
        try base.ejecutar("""
        INSERT INTO respuestas VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET
        entrada=excluded.entrada, cache5m=excluded.cache5m, cache1h=excluded.cache1h, leida=excluded.leida, salida=excluded.salida, coste=excluded.coste
        WHERE excluded.salida > salida
        """, [r.id, r.fecha, r.modelo, r.proyecto, r.sesion, r.agente, r.entrada, r.cache5m, r.cache1h, r.leida, r.salida, r.rapido ? 1 : 0, c, r.cerrada ? 0 : 1])
        // Basta una copia cerrada para darla por completa.
        try base.ejecutar("UPDATE respuestas SET abierta=?1 WHERE id=?2 AND abierta IS NOT 0 AND abierta IS NOT ?1", [r.cerrada ? 0 : 1, r.id])
        for h in r.herramientas { try base.ejecutar("INSERT OR IGNORE INTO usos VALUES(?,?,?)", [h.id, r.fecha, h.nombre]) }
    }

    public func estadisticas(desde: Date, hasta: Date = .distantFuture) throws -> Estadisticas {
        var e = Estadisticas()
        let v: [Any?] = [desde, hasta]
        try base.consulta("""
        SELECT count(*), count(DISTINCT sesion), count(DISTINCT agente), total(entrada), total(cache5m)+total(cache1h), total(leida), total(salida), total(coste), count(*)-count(coste), total(abierta)
        FROM respuestas WHERE ts>=? AND ts<?
        """, v) { f in
            e.respuestas = f.entero(0); e.sesiones = f.entero(1); e.subagentes = f.entero(2)
            e.entrada = f.entero(3); e.escritos = f.entero(4); e.leidos = f.entero(5); e.salida = f.entero(6)
            e.coste = f.real(7); e.sinPrecio = f.entero(8); e.aMedias = f.entero(9)
        }
        e.mensajes = try base.consulta("SELECT count(*) FROM turnos WHERE ts>=? AND ts<?", v) { $0.entero(0) }.first ?? 0
        func grupos(_ campo: String) throws -> [Grupo] {
            try base.consulta("SELECT \(campo), total(coste), count(*), total(entrada+cache5m+cache1h+leida+salida), count(DISTINCT sesion) FROM respuestas WHERE ts>=? AND ts<? GROUP BY 1 ORDER BY 2 DESC, 3 DESC", v) {
                Grupo(nombre: $0.texto(0), coste: $0.real(1), respuestas: $0.entero(2), tokens: $0.entero(3), sesiones: $0.entero(4))
            }
        }
        e.modelos = try grupos("modelo").map { var g = $0; g.nombre = Precios.nombre(g.nombre); return g }
        e.proyectos = try grupos("proyecto")
        var usos: [String: Int] = [:]
        try base.consulta("SELECT nombre, count(*) FROM usos WHERE ts>=? AND ts<? GROUP BY 1", v) { f in
            let n = f.texto(0), veces = f.entero(1)
            e.herramientas += veces
            // Las herramientas de un mismo servidor MCP van juntas.
            let p = n.components(separatedBy: "__")
            usos[p.count >= 3 && p[0] == "mcp" ? p[1].replacingOccurrences(of: "_", with: " ") + " (MCP)" : n, default: 0] += veces
        }
        e.usos = usos.map { Conteo(nombre: $0.key, veces: $0.value) }.sorted { ($0.veces, $1.nombre) > ($1.veces, $0.nombre) }
        try base.consulta("SELECT CAST(strftime('%w',ts,'unixepoch','localtime') AS INTEGER), CAST(strftime('%H',ts,'unixepoch','localtime') AS INTEGER), count(*) FROM respuestas WHERE ts>=? AND ts<? GROUP BY 1,2", v) { f in
            e.horas[(f.entero(0) + 6) % 7][f.entero(1)] = f.entero(2)
        }
        return e
    }

    public func peticiones(desde: Date, hasta: Date) throws -> Int {
        try base.consulta("SELECT count(*) FROM respuestas WHERE ts>=? AND ts<=?", [desde, hasta]) { $0.entero(0) }.first ?? 0
    }

    /// Toda la actividad, por día y proyecto.
    public func jornadas(desde: Date = .distantPast) throws -> [Jornada] {
        Actividad.jornadas(try base.consulta("""
        SELECT ts,proyecto,coste,0 FROM respuestas WHERE ts>=?1 UNION ALL SELECT ts,proyecto,0,1 FROM turnos WHERE ts>=?1
        """, [desde]) { Suceso(fecha: $0.fecha(0)!, proyecto: $0.texto(1), coste: $0.real(2), mensaje: $0.entero(3) == 1) })
    }

    /// Con qué modelos y cuántas conversaciones has llevado un proyecto.
    public func detalle(_ proyecto: String, desde: Date) throws -> (conversaciones: Int, modelos: [Grupo]) {
        let v: [Any?] = [proyecto, desde]
        let n = try base.consulta("SELECT count(DISTINCT sesion) FROM respuestas WHERE proyecto=? AND ts>=?", v) { $0.entero(0) }.first ?? 0
        return (n, try base.consulta("SELECT modelo,total(coste),count(*),total(entrada+cache5m+cache1h+leida+salida),count(DISTINCT sesion) FROM respuestas WHERE proyecto=? AND ts>=? GROUP BY 1 ORDER BY 2 DESC", v) {
            Grupo(nombre: Precios.nombre($0.texto(0)), coste: $0.real(1), respuestas: $0.entero(2), tokens: $0.entero(3), sesiones: $0.entero(4))
        })
    }
}
