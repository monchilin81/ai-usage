import Dibujo
import Nucleo
import SwiftUI

/// En qué se te va Claude.
struct ProyectosView: View {
    @Bindable var e: Estado
    @Bindable var datos: Datos
    @State private var abierto: String?
    @State private var todos = false
    @State private var detalle = false

    var body: some View {
        let j = datos.jornadas.filter { $0.dia >= datos.desdeProyectos }, p = Actividad.porProyecto(j)
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(frase(p)).letra(20, .bold).fixedSize(horizontal: false, vertical: true)
                    Text(tr("El porcentaje es la parte de tu gasto en Claude Code, en este Mac.", "The percentage is the share of your Claude Code spend on this Mac.")).letra(12).foregroundStyle(.secondary)
                }
                Spacer()
                Selector(opciones: [7, 30, 0], elegida: $datos.dias) { $0 == 0 ? tr("Todo", "All") : tr("\($0) días", "\($0) days") }
            }
            if let l = e.lectura, let n = e.propias, l.cuadra(n) == false {
                Aviso(icono: "exclamationmark.triangle.fill", color: .aviso, titulo: tr("Estas cifras pueden no estar completas", "These figures may be incomplete"), texto: tr("En 7 días Claude cuenta \(Formato.compacto(l.peticiones ?? 0)) peticiones y aquí salen \(Formato.compacto(n)).", "Over 7 days Claude counts \(Formato.compacto(l.peticiones ?? 0)) requests and this app counts \(Formato.compacto(n))."))
            }
            VStack(alignment: .leading, spacing: 0) {
                let visibles = todos ? p : Array(p.prefix(6))
                ForEach(visibles) { x in
                    if x.id != visibles.first?.id { Divider() }
                    fila(x, tope: p.first?.parte ?? 1)
                    if abierto == x.id { DetalleProyecto(e: e, datos: datos, suma: x, jornadas: j.filter { $0.proyecto == x.nombre }).padding(.leading, 18).padding(.bottom, 14) }
                }
                if p.count > 6 {
                    Divider()
                    Button(todos ? tr("Ver solo los principales", "Show only the main ones") : tr("Ver \(p.count - 6) más", "Show \(p.count - 6) more")) { todos.toggle() }.buttonStyle(.plain).letra(12).foregroundStyle(Color.acento).padding(.top, 10)
                }
            }.caja(16)
            sitios
            consejos
            VStack(alignment: .leading, spacing: 14) {
                Button { detalle.toggle() } label: {
                    HStack(spacing: 6) { Image(systemName: detalle ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .semibold)); Text(tr("Más detalle", "More detail")).letra(13, .medium) }.foregroundStyle(.secondary).contentShape(.rect)
                }.buttonStyle(.plain)
                if detalle, let s = datos.s { masDetalle(s) }
            }
        }
    }

    private func frase(_ p: [Actividad.Suma]) -> String {
        guard let a = p.first else { return tr("Sin actividad en estas fechas", "No activity on these dates") }
        if p.count == 1 { return tr("Todo se va en \(Proyecto.visible(a.nombre))", "It all goes to \(Proyecto.visible(a.nombre))") }
        if a.parte >= 85 { return tr("Casi todo se va en \(Proyecto.visible(a.nombre))", "Almost all of it goes to \(Proyecto.visible(a.nombre))") }
        if a.parte >= 50 { return tr("\(Proyecto.visible(a.nombre)) se lleva el \(Formato.porcentaje(a.parte))", "\(Proyecto.visible(a.nombre)) takes \(Formato.porcentaje(a.parte))") }
        return tr("\(Proyecto.visible(a.nombre)) y \(Proyecto.visible(p[1].nombre)) se llevan el \(Formato.porcentaje(a.parte + p[1].parte))", "\(Proyecto.visible(a.nombre)) and \(Proyecto.visible(p[1].nombre)) take \(Formato.porcentaje(a.parte + p[1].parte))")
    }
    private func fila(_ x: Actividad.Suma, tope: Double) -> some View {
        Button { abierto = abierto == x.id ? nil : x.id } label: {
            HStack(spacing: 12) {
                Image(systemName: abierto == x.id ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary).frame(width: 8)
                Text(Proyecto.visible(x.nombre)).letra(13, .medium).lineLimit(1).frame(width: 200, alignment: .leading)
                Barra(valor: x.parte / max(tope, 0.01), alto: 6)
                Text(Formato.porcentaje(x.parte)).letra(13, .semibold).monospacedDigit().frame(width: 46, alignment: .trailing)
                Text(Formato.horas(x.segundos)).letra(12).foregroundStyle(.secondary).monospacedDigit().frame(width: 82, alignment: .trailing)
            }.padding(.vertical, 11).contentShape(.rect)
        }.buttonStyle(.plain)
    }

    /// Todo Claude, no solo Claude Code: lo que no se puede repartir por proyecto también se enseña.
    @ViewBuilder private var sitios: some View {
        if let l = e.lectura, let fin = l.limite(Limite.semana)?.reinicio, fin > Date(), !l.reparto.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Titulo(tr("Todo tu Claude, esta semana", "All your Claude, this week"), tr("desde el \(Formato.diaCorto(fin.addingTimeInterval(-7 * 86400))), según Claude", "since \(Formato.diaCorto(fin.addingTimeInterval(-7 * 86400))), according to Claude"))
                Ranking(filas: l.reparto.map { .init(id: $0.nombre, valor: $0.porcentaje, texto: Formato.porcentaje($0.porcentaje)) }, tope: 100)
                if l.reparto.contains(where: { $0.nombre != "Claude Code" }) {
                    Text(tr("Los proyectos de arriba son de Claude Code. Del resto, Claude solo da el total.", "The projects above are from Claude Code. For the rest, Claude only gives the total.")).letra(12).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }.caja(16)
        }
    }

    @ViewBuilder private var consejos: some View {
        if let c = e.lectura?.contribucion?.consejos.sorted(by: { $0.porcentaje > $1.porcentaje }).prefix(2), !c.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Titulo(tr("Lo que más gasta esta semana", "What uses the most this week"), tr("aproximado, según Claude. Se solapan entre sí", "approximate, according to Claude. They overlap"))
                ForEach(Array(c)) { x in HStack(alignment: .firstTextBaseline, spacing: 10) { Text(Formato.porcentaje(x.porcentaje)).letra(13, .semibold).monospacedDigit().frame(width: 46, alignment: .leading); Text(x.nombre).letra(12.5) } }
            }.caja(16)
        }
    }

    @ViewBuilder private func masDetalle(_ s: Estadisticas) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) { Titulo(tr("Modelos", "Models")); Ranking(filas: s.modelos.filter { $0.coste >= 0.01 }.prefix(5).map { .init(id: $0.nombre, valor: $0.coste, texto: Formato.porcentaje(100 * $0.coste / max(s.coste, 0.01))) }, tope: s.coste) }.caja(16)
            VStack(alignment: .leading, spacing: 10) { Titulo(tr("Herramientas", "Tools")); Ranking(filas: s.usos.prefix(5).map { .init(id: $0.nombre, valor: Double($0.veces), texto: Formato.compacto($0.veces)) }) }.caja(16)
        }
        Text(tr("Conversaciones: \(Formato.compacto(s.sesiones)) · Subagentes: \(Formato.compacto(s.subagentes)) · Tokens: \(Formato.compacto(s.entrada + s.escritos + s.leidos + s.salida)). En la API habrían costado unos \(Formato.dinero(s.coste)). No es lo que pagas.", "Conversations: \(Formato.compacto(s.sesiones)) · Subagents: \(Formato.compacto(s.subagentes)) · Tokens: \(Formato.compacto(s.entrada + s.escritos + s.leidos + s.salida)). On the API they would have cost about \(Formato.dinero(s.coste)). It isn't what you pay.") + (s.sinPrecio > 0 ? tr(" \(s.sinPrecio) respuestas son de modelos sin precio conocido y no suman.", " \(s.sinPrecio) responses are from models with no known price and aren't included.") : "") + (s.aMedias * 100 > s.respuestas ? tr(" Claude Code apuntó a medias \(Formato.compacto(s.aMedias)) respuestas, así que el gasto real es algo mayor.", " Claude Code logged \(Formato.compacto(s.aMedias)) responses only in part, so the real spend is a bit higher.") : ""))
            .letra(12).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        if let l = e.lectura, let o = l.peticiones, let n = e.propias, l.cuadra(n) == true {
            Label(tr("Comprobado con Claude: en 7 días cuenta \(o.formatted(.number.locale(Formato.locale))) peticiones y aquí salen \(n.formatted(.number.locale(Formato.locale))).", "Checked against Claude: over 7 days it counts \(o.formatted(.number.locale(Formato.locale))) requests and this app counts \(n.formatted(.number.locale(Formato.locale)))."), systemImage: "checkmark.seal").letra(12).foregroundStyle(.secondary)
        }
    }
}

private struct DetalleProyecto: View {
    var e: Estado, datos: Datos, suma: Actividad.Suma, jornadas: [Jornada]
    @State private var d: (conversaciones: Int, modelos: [Grupo])?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text([d.map { $0.conversaciones == 1 ? tr("1 conversación", "1 conversation") : tr("\($0.conversaciones) conversaciones", "\($0.conversaciones) conversations") }, tr("\(Formato.compacto(suma.mensajes)) mensajes tuyos", "\(Formato.compacto(suma.mensajes)) messages from you"), suma.dias == 1 ? tr("1 día", "1 day") : tr("\(suma.dias) días", "\(suma.dias) days"), jornadas.last.map { tr("último uso, \(ultimo($0.dia))", "last used \(ultimo($0.dia))") }].compactMap { $0 }.joined(separator: " · ")).letra(12)
            if let m = d?.modelos.filter({ $0.coste >= 0.01 * suma.coste }).prefix(3), !m.isEmpty {
                Text(tr("Con ", "With ") + m.map { "\($0.nombre) (\(Formato.porcentaje(100 * $0.coste / max(suma.coste, 0.01))))" }.joined(separator: ", ")).letra(12).foregroundStyle(.secondary)
            }
            if jornadas.count > 1 {
                let desde = datos.dias == 0 ? jornadas[0].dia : datos.desdeProyectos
                GraficaActividad(jornadas: jornadas, intervalo: DateInterval(start: desde, end: datos.cal.date(byAdding: .day, value: 1, to: datos.cal.startOfDay(for: Date()))!), porSemanas: false, datos: datos, liso: true).frame(height: 90)
            }
        }.task(id: datos.dias) { d = try? await e.almacen?.detalle(suma.nombre, desde: datos.desdeProyectos) }
    }
    private func ultimo(_ x: Date) -> String { datos.cal.isDateInToday(x) ? tr("hoy", "today") : datos.cal.isDateInYesterday(x) ? tr("ayer", "yesterday") : tr("el \(Formato.diaCorto(x))", "\(Formato.diaCorto(x))") }
}
