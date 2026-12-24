import Dibujo
import Nucleo
import SwiftUI

/// Todo lo que has hecho, por semanas, por meses o entero.
struct HistorialView: View {
    @Bindable var e: Estado
    @Bindable var datos: Datos

    var body: some View {
        let i = datos.intervalo(datos.tramo, datos.salto), j = datos.jornadas(en: i)
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                Selector(opciones: Tramo.allCases, elegida: Binding(get: { datos.tramo }, set: { datos.tramo = $0; datos.salto = 0 })) { $0.visible }
                Spacer()
                if datos.tramo != .todo {
                    BotonIcono("chevron.left", tr("Anterior", "Previous")) { datos.salto -= 1 }.disabled(i.start <= datos.primero)
                    Text(titulo(i)).letra(14, .semibold).frame(minWidth: 150)
                    BotonIcono("chevron.right", tr("Siguiente", "Next")) { datos.salto += 1 }.disabled(datos.salto == 0)
                }
            }
            if !e.ajustes.importado, Fuentes.hayOtraApp { TraerHistorial(e: e) }
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(j.isEmpty ? tr("Sin actividad", "No activity") : tr("Cerca de \(Formato.horas(segundos(j))) con Claude Code", "About \(Formato.horas(segundos(j))) with Claude Code")).letra(20, .bold)
                        .help(tr("Tiempo de reloj con Claude Code trabajando o contigo escribiendo. Las pausas de más de 10 minutos no cuentan, y varias conversaciones a la vez cuentan una sola vez.", "Clock time with Claude Code working or you writing. Breaks over 10 minutes don't count, and conversations running at the same time count once."))
                    if !j.isEmpty { Text(nota(i, j)).letra(12).foregroundStyle(.secondary) }
                }
                GraficaActividad(jornadas: j, intervalo: i, porSemanas: datos.tramo == .todo, datos: datos).frame(height: 190)
                leyenda(j)
            }.caja(16)
            if datos.tramo == .todo { semanas; encaje } else { limites(i) }
        }
    }

    private func segundos(_ j: [Jornada]) -> Double { j.reduce(0) { $0 + $1.segundos } }
    private func titulo(_ i: DateInterval) -> String {
        if datos.tramo == .mes { let t = i.start.formatted(.dateTime.month(.wide).year().locale(Formato.locale)); return t.prefix(1).uppercased() + t.dropFirst() }
        return datos.salto == 0 ? tr("Esta semana", "This week") : datos.salto == -1 ? tr("La semana pasada", "Last week") : Formato.dias(i)
    }
    /// Dos datos: cuánto por día y si es más o menos que antes (solo con tramos ya cerrados).
    private func nota(_ i: DateInterval, _ j: [Jornada]) -> String {
        let dias = Set(j.map(\.dia)).count
        let media = Formato.horas(segundos(j) / Double(dias)), mensajes = Formato.compacto(j.reduce(0) { $0 + $1.mensajes })
        var t = dias == 1 ? tr("1 día con uso · \(mensajes) mensajes tuyos", "1 active day · \(mensajes) messages from you") : tr("\(dias) días con uso, \(media) de media · \(mensajes) mensajes tuyos", "\(dias) active days, \(media) on average · \(mensajes) messages from you")
        if datos.tramo != .todo, datos.salto < 0 {
            // Solo si del tramo anterior hay datos desde el principio y son bastantes para comparar.
            let antes = datos.intervalo(datos.tramo, datos.salto - 1), a = segundos(datos.jornadas(en: antes))
            if a > 3600, (datos.jornadas.first?.dia ?? .distantFuture) <= antes.start { let p = Int(((segundos(j) / a - 1) * 100).rounded()); t += " · " + (abs(p) < 5 ? tr("igual que", "same as") : p > 0 ? tr("\(p) % más que", "\(p)% more than") : tr("\(-p) % menos que", "\(-p)% less than")) + (datos.tramo == .mes ? tr(" el mes anterior", " the month before") : tr(" la semana anterior", " the week before")) }
        }
        return t
    }
    private func leyenda(_ j: [Jornada]) -> some View {
        let p = datos.paleta(j), resto = j.filter { x in !p.contains { $0.nombre == x.proyecto } }
        return HStack(spacing: 14) {
            ForEach(p, id: \.nombre) { Leyenda(Proyecto.visible($0.nombre), $0.color, bloque: true) }
            if segundos(resto) >= 60 { Leyenda(tr("Otros", "Other"), .otros, bloque: true) }
        }
    }

    // MARK: Límites

    @ViewBuilder private func limites(_ i: DateInterval) -> some View {
        let hasta = min(i.end, Date()), dentro = datos.muestras.mapValues { $0.filter { $0.fecha >= i.start && $0.fecha < hasta } }
        let hay = dentro.values.contains { !$0.isEmpty }
        VStack(alignment: .leading, spacing: 12) {
            Titulo(tr("Límites", "Limits"), hay ? resumen(dentro, i) : nil)
            if hay {
                let ls = (e.lectura?.limites ?? []).filter { l in l.id == Limite.sesion || l.id == Limite.semana || (dentro[l.id] ?? []).contains { $0.uso > 0 } }
                GraficaLimites(limites: ls, muestras: dentro, desde: i.start, hasta: i.end).frame(height: 170)
                HStack(spacing: 14) { ForEach(ls) { Leyenda($0.id == Limite.sesion ? tr("Cada sesión", "Each session") : $0.corto, $0.id == Limite.sesion ? .azul.opacity(0.5) : .deLimite($0.id), bloque: $0.id == Limite.sesion) }; if !GraficaLimites.adelantados(dentro).isEmpty { Leyenda(tr("Reinicio antes de tiempo", "Early reset"), .acento, rayas: true) } }
            } else {
                let d = datos.lecturasDesde
                Text(tr("No hay lecturas de tus límites en estas fechas.", "There are no readings of your limits for these dates.") + (d.map { tr(" Se guardan desde el \(Formato.diaCorto($0)).", " They're saved since \(Formato.diaCorto($0)).") } ?? "")).letra(12).foregroundStyle(.secondary)
            }
        }.caja(16)
    }
    private func resumen(_ m: [String: [Muestra]], _ i: DateInterval) -> String {
        let s = Ventanas.picos(m[Limite.sesion] ?? []).filter { $0.pico > 0 }, llenas = s.filter { $0.pico >= 99.5 }.count
        // Si las lecturas empiezan a mitad de estas fechas, se dice.
        let primera = datos.muestras[Limite.sesion]?.first?.fecha, desde = primera.flatMap { $0 > i.start.addingTimeInterval(86400) ? tr(", desde el \(Formato.diaCorto($0))", " since \(Formato.diaCorto($0))") : nil } ?? ""
        return (s.count == 1 ? tr("1 sesión registrada\(desde), ", "1 session recorded\(desde), ") : tr("\(s.count) sesiones registradas\(desde), ", "\(s.count) sessions recorded\(desde), ")) + (llenas == 0 ? tr("ninguna agotada", "none used up") : llenas == 1 ? tr("1 agotada", "1 used up") : tr("\(llenas) agotadas", "\(llenas) used up"))
    }

    // MARK: Semanas

    private var semanas: some View {
        let total = datos.cal.dateComponents([.weekOfYear], from: datos.intervalo(.todo, 0).start, to: Date()).weekOfYear ?? 0
        let filas = (0...total).map { -$0 }.filter { !datos.jornadas(en: datos.intervalo(.semana, $0)).isEmpty }
        return VStack(alignment: .leading, spacing: 0) {
            Titulo(tr("Semana a semana", "Week by week")).padding(.bottom, 10)
            ForEach(filas, id: \.self) { n in
                let i = datos.intervalo(.semana, n), j = datos.jornadas(en: i)
                Divider()
                Button { datos.tramo = .semana; datos.salto = n } label: {
                    HStack(spacing: 14) {
                        Text(n == 0 ? tr("Esta semana", "This week") : Formato.dias(i)).frame(width: 130, alignment: .leading)
                        Text(Formato.horas(segundos(j))).fontWeight(.semibold).frame(width: 90, alignment: .trailing)
                        Text(Proyecto.visible(Actividad.porProyecto(j).max { $0.segundos < $1.segundos }?.nombre ?? "")).foregroundStyle(.secondary).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Text(pico(i) ?? "–").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                    }.letra(12.5).monospacedDigit().padding(.vertical, 8).contentShape(.rect)
                }.buttonStyle(.plain).help(tr("Ver esta semana", "See this week"))
            }
        }.caja(16)
    }
    /// Lo máximo que llegó el límite semanal, contando la semana de Claude que acaba dentro de esta.
    private func pico(_ i: DateInterval) -> String? {
        Ventanas.picos(datos.muestras[Limite.semana] ?? []).filter { i.contains($0.fin.addingTimeInterval(-60)) }.max { $0.pico < $1.pico }.map {
            $0.fin > Date() ? tr("\(Formato.uso($0.pico)) del límite, de momento", "\(Formato.uso($0.pico)) of the limit so far") : ($0.completa ? "" : tr("al menos ", "at least ")) + tr("\(Formato.uso($0.pico)) del límite", "\(Formato.uso($0.pico)) of the limit")
        }
    }
    @ViewBuilder private var encaje: some View {
        let t: (String, String)? = switch datos.analisis.encaje {
        case .pocosDatos: nil
        case .sobra: (tr("Te sobra plan", "Your plan is more than you need"), tr("De media, un \(Formato.porcentaje(datos.analisis.semanaMedia)) en tus \(datos.analisis.semanas) últimas semanas completas. Quizá te baste con uno más barato.", "On average, \(Formato.porcentaje(datos.analisis.semanaMedia)) over your last \(datos.analisis.semanas) full weeks. A cheaper one may be enough."))
        case .holgado: (tr("Tu plan te encaja", "Your plan fits you"), tr("De media, un \(Formato.porcentaje(datos.analisis.semanaMedia)) en tus \(datos.analisis.semanas) últimas semanas completas.", "On average, \(Formato.porcentaje(datos.analisis.semanaMedia)) over your last \(datos.analisis.semanas) full weeks."))
        case .justo: (tr("Aprovechas casi todo tu plan", "You use most of your plan"), tr("De media, un \(Formato.porcentaje(datos.analisis.semanaMedia)) en tus \(datos.analisis.semanas) últimas semanas completas.", "On average, \(Formato.porcentaje(datos.analisis.semanaMedia)) over your last \(datos.analisis.semanas) full weeks."))
        case .corto: (tr("Tu plan se te queda corto", "Your plan is too small for you"), tr("En el último mes has agotado al menos \(datos.analisis.alLimite) sesiones.", "In the last month you've used up at least \(datos.analisis.alLimite) sessions."))
        }
        if let t { VStack(alignment: .leading, spacing: 2) { Text(t.0).letra(13, .semibold); Text(t.1).letra(12).foregroundStyle(.secondary) }.caja(16) }
    }
}

/// Para traer lo que ya había guardado la otra app. macOS pregunta antes de dejar leerlo.
struct TraerHistorial: View {
    @Bindable var e: Estado
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "tray.and.arrow.down").letra(16).foregroundStyle(Color.acento)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Trae tu historial de Usage for Claude", "Import your Usage for Claude history")).letra(13, .semibold)
                Text(e.importacion ?? tr("Se copian tus lecturas de sesión y semana. macOS te pedirá permiso. La otra app no se toca.", "It copies your session and weekly readings. macOS will ask for permission. The other app isn't touched.")).letra(11.5).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if e.importando { ProgressView().controlSize(.small) } else {
                Button(tr("Ahora no", "Not now")) { e.ajustes.importado = true }.buttonStyle(.plain).letra(12).foregroundStyle(.secondary).help(tr("Seguirá en Ajustes > Datos", "You'll still find it in Settings > Data"))
                Button(tr("Traer", "Import")) { Task { await e.importar() } }.buttonStyle(.borderedProminent).tint(.acento)
            }
        }.padding(14).background(Color.acento.opacity(0.1), in: .rect(cornerRadius: 12))
    }
}
