import AppKit
import Dibujo
import Nucleo
import SwiftUI

// Tamaño del texto: lo fija Ajustes y llega a todas las vistas.
extension EnvironmentValues { @Entry var escala = 1.0 }
private struct Letra: ViewModifier {
    @Environment(\.escala) private var escala
    var tam: CGFloat, peso: Font.Weight
    func body(content: Content) -> some View { content.font(.system(size: tam * escala, weight: peso)) }
}
extension View {
    func letra(_ tam: CGFloat, _ peso: Font.Weight = .regular) -> some View { modifier(Letra(tam: tam, peso: peso)) }
    func caja(_ relleno: CGFloat = 14) -> some View {
        padding(relleno).frame(maxWidth: .infinity, alignment: .leading).background(Color.tarjeta, in: .rect(cornerRadius: 12))
    }
}

struct BotonIcono: View {
    var icono: String, ayuda: String
    var gira = false
    var accion: () -> Void
    init(_ icono: String, _ ayuda: String, gira: Bool = false, accion: @escaping () -> Void) { self.icono = icono; self.ayuda = ayuda; self.gira = gira; self.accion = accion }
    var body: some View {
        Button(action: accion) {
            Group { if gira { ProgressView().controlSize(.small).scaleEffect(0.8) } else { Image(systemName: icono).font(.system(size: 14)) } }.frame(width: 20, height: 20).contentShape(.rect)
        }.buttonStyle(.plain).help(ayuda).accessibilityLabel(ayuda)
    }
}

/// Un límite: nombre, porcentaje, barra y reinicio.
struct FilaLimite: View {
    @Bindable var e: Estado
    var limite: Limite
    var minima = false
    var body: some View {
        let v = e.ajustes.restante ? 100 - limite.visto : limite.visto
        let t = e.ajustes.marcaTiempo ? limite.transcurrido(Date()) : nil
        let barra = Barra(valor: v / 100, alto: minima ? 5 : 6, marca: t.map { e.ajustes.restante ? 1 - $0 : $0 }, punto: e.ajustes.marcaPunto)
            .help(t == nil ? "" : tr("La marca es el tiempo que ha pasado. Si la barra va por detrás, vas bien.", "The mark is the time elapsed. If the bar is behind it, you're fine."))
        VStack(alignment: .leading, spacing: minima ? 5 : 6) {
            if minima {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(limite.titulo).letra(12, .medium)
                    reinicio(.cuenta)
                    Spacer(minLength: 4)
                    Text(Formato.uso(v)).letra(13, .semibold)
                }
                barra
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(limite.titulo).letra(12).foregroundStyle(.secondary)
                    Spacer()
                    if limite.id == Limite.sesion, e.ajustes.ritmo, let r = e.ritmo { Text(Formato.ritmo(r)).letra(12).foregroundStyle(.secondary).help(tr("Uso de la sesión por hora, con la media de los últimos 15 minutos", "Session usage per hour, averaged over the last 15 minutes")) }
                }
                Text(Formato.uso(v) + (e.ajustes.restante ? tr(" restante", " left") : "")).letra(18, .bold)
                barra.padding(.bottom, 2)
                reinicio(e.ajustes.reinicio)
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func reinicio(_ estilo: EstiloReinicio) -> some View {
        if minima { Text(limite.reinicio.map { Formato.falta($0) } ?? "").letra(11).foregroundStyle(.secondary).lineLimit(1) } else { Button {
            let t = EstiloReinicio.allCases
            e.ajustes.reinicio = t[(t.firstIndex(of: e.ajustes.reinicio)! + 1) % t.count]
        } label: { Text(Formato.reinicio(limite.reinicio, estilo)).letra(11).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
            .buttonStyle(.plain).help(tr("Clic para cambiar cómo se ve", "Click to change how it looks")) }
    }
}

/// Un aviso en una línea o dos, como los de la app original: icono, texto y cruz para quitarlo.
struct Aviso: View {
    var icono: String, color: Color, titulo: String
    var texto: String?
    var enlace: URL?
    var cerrar: (() -> Void)?
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icono).letra(12).foregroundStyle(color).frame(width: 18, height: 16)
            VStack(alignment: .leading, spacing: 2) {
                if let enlace { Link(destination: enlace) { Text("\(titulo)\u{00A0}\(Image(systemName: "arrow.up.right"))").multilineTextAlignment(.leading) }.buttonStyle(.plain).letra(12, .medium).help(enlace.absoluteString) } else { Text(titulo).letra(12, .medium).textSelection(.enabled) }
                if let texto, !texto.isEmpty { Text(texto).letra(11).foregroundStyle(.secondary).lineLimit(4) }
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let cerrar { Button(action: cerrar) { Image(systemName: "xmark").letra(9, .semibold) }.buttonStyle(.plain).foregroundStyle(.secondary).help(tr("Quitar este aviso", "Dismiss")).accessibilityLabel(tr("Quitar este aviso", "Dismiss")) }
        }
        .padding(.horizontal, 10).padding(.vertical, 8).background(color.opacity(0.12), in: .rect(cornerRadius: 9))
    }
}

/// Fallos, estado de Claude y anuncios.
struct Avisos: View {
    @Bindable var e: Estado
    /// En el desplegable, los anuncios van sin el texto largo.
    var breve = false
    var body: some View {
        // Un fallo suelto no molesta: solo se dice cuando la cifra ya puede no ser la de ahora.
        if let l = e.lectura, e.vieja { Aviso(icono: "clock.badge.exclamationmark", color: .aviso, titulo: tr("Estas cifras son de \(Formato.hace(l.fecha))", "These figures are from \(Formato.hace(l.fecha))"), texto: e.fallo ?? tr("Actualizando…", "Refreshing…")) }
        else if e.lectura == nil, let f = e.fallo { Aviso(icono: "exclamationmark.triangle.fill", color: .aviso, titulo: tr("Todavía no hay datos", "No data yet"), texto: f) }
        if e.almacen == nil { Aviso(icono: "externaldrive.badge.exclamationmark", color: .aviso, titulo: tr("No se puede abrir tu historial", "Can't open your history"), texto: tr("Los límites funcionan, pero no las horas ni los proyectos.", "Limits work, but hours and projects don't.")) }
        if let s = e.servicio, !s.bien {
            Aviso(icono: "bolt.trianglebadge.exclamationmark.fill", color: .critico, titulo: s.incidencias.first?.nombre ?? s.afectados.joined(separator: ", "),
                  texto: breve ? nil : s.incidencias.first?.detalle, enlace: s.incidencias.first?.enlace ?? URL(string: "https://status.claude.com"))
        }
        AvisoVersion(e: e, breve: breve)
        ForEach(e.anuncios.prefix(breve ? 1 : 5)) { a in
            Aviso(icono: "sparkles", color: .acento, titulo: a.titulo, texto: breve ? nil : a.texto, enlace: a.enlace) { e.leidas.insert(a.id) }
        }
    }
}

/// Hay una versión nueva: con enlace a la descarga y, donde cabe, cómo ponerla.
struct AvisoVersion: View {
    @Bindable var e: Estado
    var breve = false
    var body: some View {
        if let v = e.versionNueva {
            Aviso(icono: "arrow.down.circle.fill", color: .acento, titulo: tr("Hay una versión nueva: \(v)", "New version available: \(v)"), texto: breve ? nil : tr("Descárgala de GitHub y sustituye la que tienes. Tus datos se quedan.", "Download it from GitHub and replace the one you have. Your data stays."), enlace: AvisoRemoto.descargas) { e.leidas.insert("version:\(v)") }
        }
    }
}

struct Titulo: View {
    var texto: String, nota: String?
    init(_ t: String, _ nota: String? = nil) { texto = t; self.nota = nota }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Text(texto).letra(14, .semibold).accessibilityAddTraits(.isHeader); if let nota { Text(nota).letra(11).foregroundStyle(.secondary) } }
    }
}

struct Ranking: View {
    struct Fila: Identifiable { var id: String; var valor: Double; var texto: String; var ayuda = "" }
    var filas: [Fila]
    /// Con qué se compara cada barra. Sin él, con la mayor.
    var tope: Double?
    var body: some View {
        let tope = max(tope ?? filas.map(\.valor).max() ?? 1, .leastNonzeroMagnitude)
        VStack(spacing: 9) {
            ForEach(filas) { f in
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(f.id).lineLimit(1); Spacer(); Text(f.texto).monospacedDigit().foregroundStyle(.secondary) }.letra(12)
                    Barra(valor: f.valor / tope, alto: 4)
                }.contentShape(.rect).help(f.ayuda)
            }
        }
    }
}

struct Globo: View {
    var titulo: String, lineas: [(Color, String)]
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo).letra(10).foregroundStyle(Color.secondary)
            ForEach(lineas.indices, id: \.self) { i in HStack(spacing: 5) { Circle().fill(lineas[i].0).frame(width: 6, height: 6); Text(lineas[i].1).letra(11, .medium).foregroundStyle(Color.primary) } }
        }.padding(7).background(.regularMaterial, in: .rect(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.primary.opacity(0.1)))
    }
}
