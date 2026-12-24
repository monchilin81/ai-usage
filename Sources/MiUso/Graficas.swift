import Charts
import Dibujo
import Nucleo
import SwiftUI

private func porcentajes(_ valores: [Double]) -> some AxisContent {
    AxisMarks(position: .leading, values: valores) { v in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Color.rejilla)
        AxisValueLabel { if let d = v.as(Double.self) { Text(Formato.pct(Int(d))).font(.system(size: 10)).monospacedDigit() } }
    }
}
private func pie(_ t: String) -> Text { Text(t).font(.system(size: 10)) }

/// La sesión o la semana en marcha: lo gastado, la previsión y el ritmo justo para llegar al reinicio.
struct GraficaVentana: View {
    var limite: Limite, muestras: [Muestra], prediccion: Prediccion?, ahora: Date
    var compacta = false
    @State private var cursor: Date?

    var body: some View {
        let fin = limite.reinicio ?? ahora, inicio = fin.addingTimeInterval(-limite.duracion), color = Color.deLimite(limite.id)
        let puntos = Ventanas.simplificar(muestras.filter { $0.fecha >= inicio && $0.fecha < ahora && Ventanas.misma($0.reinicio, limite.reinicio) }) + [Muestra(fecha: ahora, uso: limite.uso, reinicio: limite.reinicio)]
        let elegido = cursor.map { min(max($0, inicio), fin) }
        Chart {
            ForEach([(inicio, 0.0), (fin, 100.0)], id: \.0) { q in
                LineMark(x: .value(tr("Hora", "Time"), q.0), y: .value(tr("Uso", "Usage"), q.1), series: .value(tr("Serie", "Series"), "justo")).foregroundStyle(Color.secondary.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            ForEach(puntos, id: \.fecha) { p in
                AreaMark(x: .value(tr("Hora", "Time"), p.fecha), y: .value(tr("Uso", "Usage"), p.uso), series: .value(tr("Serie", "Series"), "uso"), stacking: .unstacked).foregroundStyle(color.opacity(0.14))
                LineMark(x: .value(tr("Hora", "Time"), p.fecha), y: .value(tr("Uso", "Usage"), p.uso), series: .value(tr("Serie", "Series"), "uso")).foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            }
            if let u = prediccion?.uso(en: fin, de: limite, ahora: ahora) {
                // Si se agota antes de reiniciarse, la línea acaba donde toca el 100 %.
                let t: Date = { if case .seAgota(let d) = prediccion { min(d, fin) } else { fin } }()
                ForEach([(ahora, limite.uso), (t, u)], id: \.0) { q in
                    LineMark(x: .value(tr("Hora", "Time"), q.0), y: .value(tr("Uso", "Usage"), q.1), series: .value(tr("Serie", "Series"), "previsto")).foregroundStyle(color.opacity(0.8)).lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                }
            }
            PointMark(x: .value(tr("Hora", "Time"), ahora), y: .value(tr("Uso", "Usage"), limite.uso)).foregroundStyle(color).symbolSize(60)
            if let c = elegido {
                RuleMark(x: .value(tr("Hora", "Time"), c)).foregroundStyle(Color.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        let v = c > ahora ? prediccion?.uso(en: c, de: limite, ahora: ahora) : puntos.last { $0.fecha <= c }?.uso
                        Globo(titulo: (limite.id == Limite.sesion ? "" : Formato.diaSemana(c) + ", ") + Formato.hora(c) + (c > ahora ? tr(" · previsto", " · forecast") : ""), lineas: [(color, v.map(c > ahora ? Formato.porcentaje : Formato.uso) ?? tr("Sin datos", "No data"))])
                    }
            }
        }
        .chartXScale(domain: inicio...fin).chartYScale(domain: 0...100).chartXSelection(value: $cursor).chartLegend(.hidden)
        .chartYAxis { porcentajes([0, 50, 100]) }
        .chartXAxis {
            let marcas = compacta ? [inicio, fin] : limite.id == Limite.sesion ? (0...5).map { inicio.addingTimeInterval(Double($0) * 3600) } : medianoches(inicio, fin)
            AxisMarks(values: marcas) { v in
                let ultima = v.index == marcas.count - 1
                AxisValueLabel(anchor: ultima && (compacta || limite.id == Limite.sesion) ? .topTrailing : v.index == 0 ? .topLeading : .top) {
                    if let d = v.as(Date.self) { pie(limite.id == Limite.sesion ? Formato.hora(d) : compacta ? Formato.diaCorto(d) : Formato.diaSemana(d)) }
                }
            }
        }
        .accessibilityLabel("\(limite.titulo): \(Formato.uso(limite.visto))")
    }
    /// Mediodía de cada día: el nombre queda centrado en su hueco.
    private func medianoches(_ a: Date, _ b: Date) -> [Date] {
        var d = Calendar.current.startOfDay(for: a).addingTimeInterval(43200), r: [Date] = []
        while d < b { if d > a { r.append(d) }; d = d.addingTimeInterval(86400) }
        return r
    }
}

/// Horas por día (o por semana), repartidas por proyecto.
struct GraficaActividad: View {
    var jornadas: [Jornada], intervalo: DateInterval, porSemanas: Bool, datos: Datos
    /// Un solo proyecto, en un solo color.
    var liso = false
    @State private var cursor: Date?

    private struct Trozo: Identifiable { var dia: Date, nombre: String, horas: Double, color: Color; var id: String { "\(dia.timeIntervalSince1970)\(nombre)" } }
    var body: some View {
        let cal = datos.cal, unidad: Calendar.Component = porSemanas ? .weekOfYear : .day
        let paleta = liso ? [] : datos.paleta(jornadas), propias = Set(paleta.map(\.nombre))
        let grupos = Dictionary(grouping: jornadas) { porSemanas ? cal.dateInterval(of: .weekOfYear, for: $0.dia)!.start : $0.dia }
        let trozos = grupos.keys.sorted().flatMap { d -> [Trozo] in
            let x = grupos[d]!
            if liso { return [Trozo(dia: d, nombre: "", horas: x.reduce(0) { $0 + $1.segundos } / 3600, color: .acento)] }
            let propios = paleta.map { n, c in Trozo(dia: d, nombre: n, horas: x.filter { $0.proyecto == n }.reduce(0) { $0 + $1.segundos } / 3600, color: c) }
            let otros = x.filter { !propias.contains($0.proyecto) }.reduce(0) { $0 + $1.segundos } / 3600
            return (propios + [Trozo(dia: d, nombre: tr("Otros", "Other"), horas: otros, color: .otros)]).filter { $0.horas > 0 }
        }
        let elegido = cursor.flatMap { c in trozos.map(\.dia).last { $0 <= c }.flatMap { d in cal.isDate(d, equalTo: c, toGranularity: unidad) ? d : nil } }
        Chart {
            ForEach(trozos) { t in
                BarMark(x: .value(tr("Día", "Day"), t.dia, unit: unidad, calendar: cal), y: .value(tr("Horas", "Hours"), t.horas), width: .ratio(0.62)).foregroundStyle(t.color)
                    .opacity(elegido == nil || elegido == t.dia ? 1 : 0.45).cornerRadius(2)
            }
            if let d = elegido {
                let suyos = trozos.filter { $0.dia == d }
                RuleMark(x: .value(tr("Día", "Day"), d, unit: unidad, calendar: cal)).foregroundStyle(.clear)
                    .annotation(position: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        Globo(titulo: (porSemanas ? tr("Semana del \(Formato.diaCorto(d))", "Week of \(Formato.diaCorto(d))") : "\(Formato.diaSemana(d)), \(Formato.diaCorto(d))") + ": \(Formato.horas(suyos.reduce(0) { $0 + $1.horas } * 3600))",
                              lineas: liso ? [] : suyos.sorted { $0.horas > $1.horas }.map { ($0.color, "\(Proyecto.visible($0.nombre)): \(Formato.horas($0.horas * 3600))") })
                    }
            }
        }
        .chartXScale(domain: intervalo.start...intervalo.end).chartXSelection(value: $cursor).chartLegend(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: liso ? 2 : 4)) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Color.rejilla)
                AxisValueLabel { if let h = v.as(Double.self) { pie("\(h.formatted(.number.locale(Formato.locale))) h") } }
            }
        }
        .chartXAxis {
            let n = Int((intervalo.duration / 86400).rounded())
            if n <= 8 {
                AxisMarks(values: .stride(by: .day, calendar: cal)) { v in AxisValueLabel(centered: true) { if let d = v.as(Date.self) { pie(Formato.diaSemana(d) + " \(cal.component(.day, from: d))") } } }
            } else {
                // Contadas desde el principio, para que no se amontonen.
                let paso = max(1, Int((Double(n) / 10).rounded(.up))), cada = porSemanas ? Int((Double(paso) / 7).rounded(.up)) * 7 : paso
                AxisMarks(values: stride(from: 0, to: n, by: cada).map { cal.date(byAdding: .day, value: $0, to: intervalo.start)! }) { v in AxisValueLabel(anchor: .topLeading) { if let d = v.as(Date.self) { pie(Formato.diaCorto(d)) } } }
            }
        }
        .accessibilityLabel(tr("Horas con Claude Code", "Hours with Claude Code"))
    }
}

/// Cómo han ido los límites: cada sesión es un bloque y los semanales, líneas por encima.
struct GraficaLimites: View {
    var limites: [Limite], muestras: [String: [Muestra]], desde: Date, hasta: Date
    @State private var cursor: Date?

    private struct Punto: Identifiable { var id: Int; var m: Muestra; var tramo: Int }
    var body: some View {
        let dias = Int((hasta.timeIntervalSince(desde) / 86400).rounded()), ahora = Date()
        let bloques = Ventanas.picos(muestras[Limite.sesion] ?? []).filter { $0.pico > 0 }
        Chart {
            ForEach(bloques) { b in
                let x0 = max(desde, b.fin.addingTimeInterval(-5 * 3600)), x1 = min(hasta, ahora, b.fin)
                if x1 > x0 { RectangleMark(xStart: .value(tr("Desde", "From"), x0), xEnd: .value(tr("Hasta", "To"), x1), yStart: .value(tr("Uso", "Usage"), 0), yEnd: .value(tr("Uso", "Usage"), b.pico)).foregroundStyle(Color.azul.opacity(0.5)) }
            }
            ForEach(limites.filter { $0.id != Limite.sesion }) { l in
                ForEach(tramos(muestras[l.id] ?? [])) { p in
                    LineMark(x: .value(tr("Hora", "Time"), p.m.fecha), y: .value(tr("Uso", "Usage"), p.m.uso), series: .value(tr("Serie", "Series"), "\(l.id)\(p.tramo)")).foregroundStyle(Color.deLimite(l.id)).lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
                }
            }
            ForEach(Self.adelantados(muestras)) { x in
                RuleMark(x: .value(tr("Hora", "Time"), x.fecha)).foregroundStyle(Color.acento).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }
            if let c = cursor {
                let b = bloques.last { $0.fin >= c && $0.fin.addingTimeInterval(-5 * 3600) <= c }
                RuleMark(x: .value(tr("Hora", "Time"), c)).foregroundStyle(Color.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        Globo(titulo: "\(Formato.diaSemana(c)), \(Formato.diaCorto(c)), \(Formato.hora(c))", lineas: (b.map { [(Color.azul, tr("Sesión: \(Formato.uso($0.pico))", "Session: \(Formato.uso($0.pico))"))] } ?? []) + limites.filter { $0.id != Limite.sesion }.compactMap { l in
                            (muestras[l.id] ?? []).last { $0.fecha <= c && c.timeIntervalSince($0.fecha) < 6 * 3600 }.map { (Color.deLimite(l.id), "\(l.corto): \(Formato.uso($0.uso))") }
                        })
                    }
            }
        }
        .chartXScale(domain: desde...hasta).chartYScale(domain: 0...100).chartXSelection(value: $cursor).chartLegend(.hidden)
        .chartYAxis { porcentajes([0, 50, 100]) }
        .chartXAxis {
            let cal = Calendar.current
            if dias <= 8 {
                AxisMarks(values: .stride(by: .day)) { v in AxisValueLabel(centered: true) { if let d = v.as(Date.self) { pie(Formato.diaSemana(d) + " \(cal.component(.day, from: d))") } } }
            } else {
                AxisMarks(values: stride(from: 0, to: dias, by: max(1, Int((Double(dias) / 10).rounded(.up)))).map { cal.date(byAdding: .day, value: $0, to: desde)! }) { v in AxisValueLabel(anchor: .topLeading) { if let d = v.as(Date.self) { pie(Formato.diaCorto(d)) } } }
            }
        }
        .accessibilityLabel(tr("Historial de tus límites", "History of your limits"))
    }
    /// Las veces que la semana volvió a cero antes de su hora: sin decirlo, la caída parecería un error.
    static func adelantados(_ m: [String: [Muestra]]) -> [Marca] { Ventanas.reinicios(m[Limite.semana] ?? [], limite: Limite.semana).filter { $0.tipo == .anticipado } }
    /// Una serie por ventana, para que la línea no una el final de una semana con el principio de la siguiente.
    private func tramos(_ m: [Muestra]) -> [Punto] {
        var t = 0, r: [Punto] = []
        for (i, x) in Ventanas.simplificar(m).enumerated() where x.reinicio != nil {
            if let u = r.last, !Ventanas.misma(u.m.reinicio, x.reinicio) || x.uso < u.m.uso - 5 { t += 1 }
            r.append(Punto(id: i, m: x, tramo: t))
        }
        return r
    }
}
