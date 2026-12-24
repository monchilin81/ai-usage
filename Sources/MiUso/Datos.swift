import Dibujo
import Nucleo
import Observation
import SwiftUI

enum Hoja: String, CaseIterable { case ahora = "Ahora", historial = "Historial", proyectos = "Proyectos", novedades = "Novedades" }
enum Tramo: String, CaseIterable { case semana = "Semana", mes = "Mes", todo = "Todo" }

/// Lo que enseña el panel, ya leído del almacén.
@MainActor @Observable
final class Datos {
    var hoja = Hoja.ahora
    var tramo = Tramo.semana
    /// 0 es la semana o el mes actual, -1 el anterior…
    var salto = 0
    /// Días que mira la hoja de proyectos. 0 es todo.
    var dias = 30
    var ventana = Limite.semana
    var muestras: [String: [Muestra]] = [:]
    var jornadas: [Jornada] = []
    /// El color propio de los proyectos que más usas: no cambia de una semana a otra.
    @ObservationIgnored private var fijos: [String: Int] = [:]
    var analisis = Analisis()
    var s: Estadisticas?
    @ObservationIgnored let cal: Calendar = { var c = Calendar.current; c.firstWeekday = 2; c.locale = Formato.locale; return c }()

    /// Las lecturas de los límites: también las usa el desplegable.
    func cargarLimites(_ e: Estado) async {
        guard let a = e.almacen, let l = e.lectura else { return }
        var m: [String: [Muestra]] = [:]
        for x in l.limites { m[x.id] = (try? await a.muestras(x.id, desde: .distantPast)) ?? [] }
        muestras = m
        let mes = Date().addingTimeInterval(-30 * 86400)
        analisis = .calcular(sesion: (m[Limite.sesion] ?? []).filter { $0.fecha >= mes }, semana: (m[Limite.semana] ?? []).filter { $0.fecha >= mes })
    }
    func cargar(_ e: Estado) async {
        await cargarLimites(e)
        jornadas = (try? await e.almacen?.jornadas()) ?? jornadas
        let trimestre = Date().addingTimeInterval(-90 * 86400)
        fijos = Dictionary(uniqueKeysWithValues: zip(Actividad.porProyecto(jornadas.filter { $0.dia >= trimestre }).map(\.nombre), Color.serie.indices))
        await cargarDetalle(e)
    }
    func cargarDetalle(_ e: Estado) async { s = try? await e.almacen?.estadisticas(desde: desdeProyectos) }

    var desdeProyectos: Date { dias == 0 ? .distantPast : cal.date(byAdding: .day, value: 1 - dias, to: cal.startOfDay(for: Date()))! }
    var hoy: [Jornada] { let d = cal.startOfDay(for: Date()); return jornadas.filter { $0.dia == d } }
    func jornadas(en i: DateInterval) -> [Jornada] { jornadas.filter { $0.dia >= i.start && $0.dia < i.end } }

    /// Desde cuándo hay algo que enseñar.
    var primero: Date { min(jornadas.first?.dia ?? Date(), lecturasDesde ?? Date()) }
    var lecturasDesde: Date? { muestras.values.compactMap(Ventanas.empiezan).min() }
    func intervalo(_ t: Tramo, _ salto: Int) -> DateInterval {
        switch t {
        case .semana: cal.dateInterval(of: .weekOfYear, for: cal.date(byAdding: .weekOfYear, value: salto, to: Date())!)!
        case .mes: cal.dateInterval(of: .month, for: cal.date(byAdding: .month, value: salto, to: Date())!)!
        case .todo: DateInterval(start: cal.dateInterval(of: .weekOfYear, for: primero)!.start, end: cal.dateInterval(of: .weekOfYear, for: Date())!.end)
        }
    }
    /// Los cinco proyectos con más horas de un tramo, en el orden de los colores. Cada uno con el suyo o, si no tiene, con uno libre.
    func paleta(_ j: [Jornada]) -> [(nombre: String, color: Color)] {
        let cinco = Actividad.porProyecto(j).filter { $0.segundos >= 60 }.sorted { $0.segundos > $1.segundos }.prefix(Color.serie.count).map(\.nombre)
        var libres = Color.serie.indices.filter { i in !cinco.contains { fijos[$0] == i } }
        return cinco.map { n in (n, fijos[n] ?? libres.removeFirst()) }.sorted { $0.1 < $1.1 }.map { ($0.0, Color.serie[$0.1]) }
    }
}

extension Formato {
    /// Tiempo dedicado: «45 min», «3 h 20 min», «31 h».
    static func horas(_ s: Double) -> String {
        let m = Int((s / 60).rounded())
        return m < 60 ? "\(m) min" : m < 600 ? "\(m / 60) h" + (m % 60 == 0 ? "" : " \(m % 60) min") : "\(Int((s / 3600).rounded())) h"
    }
    static func dias(_ i: DateInterval) -> String {
        let fin = i.end.addingTimeInterval(-1)
        let mismo = Calendar.current.isDate(i.start, equalTo: fin, toGranularity: .month)
        guard mismo else { return diaCorto(i.start) + " – " + diaCorto(fin) }
        let a = Calendar.current.component(.day, from: i.start), b = Calendar.current.component(.day, from: fin)
        return Idioma.actual == .en ? "\(diaCorto(i.start)) – \(b)" : "\(a)\(Idioma.actual == .de ? "." : "") – \(diaCorto(fin))"
    }
}
