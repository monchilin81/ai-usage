import Dibujo
import Foundation
import Nucleo
import SwiftUI
import WidgetKit

struct Entrada: TimelineEntry { var date: Date; var datos: DatosWidget? }

/// Lee el resumen que deja la app. El widget no tiene permiso para nada más: ni red, ni otras carpetas.
struct Proveedor: TimelineProvider {
    static func leer() -> DatosWidget? {
        guard let casa = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        let u = URL(filePath: String(cString: casa)).appending(path: "Library/Application Support/MiUso/widget.json")
        return (try? Data(contentsOf: u)).flatMap { try? JSONDecoder().decode(DatosWidget.self, from: $0) }.map { if let i = $0.idioma { Idioma.actual = i.real }; return $0 }
    }
    func placeholder(in c: Context) -> Entrada {
        Entrada(date: .now, datos: DatosWidget(nombre: "Claude", plan: nil, fecha: .now, limites: [
            Limite(id: Limite.sesion, nombre: tr("Sesión (5 h)", "Session (5 h)"), uso: 46, reinicio: .now.addingTimeInterval(8000)), Limite(id: Limite.semana, nombre: tr("Semana", "Week"), uso: 31, reinicio: .now.addingTimeInterval(300_000))], restante: false, reinicios: true, aviso: nil))
    }
    func getSnapshot(in c: Context, completion: @escaping (Entrada) -> Void) { completion(c.isPreview ? placeholder(in: c) : Entrada(date: .now, datos: Self.leer())) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        let d = Self.leer(), ahora = Date()
        // Una entrada cada 5 minutos para la cuenta atrás, y otra en cada reinicio.
        let momentos = Set((0..<12).map { ahora.addingTimeInterval(Double($0) * 300) } + (d?.limites.compactMap(\.reinicio).filter { $0 > ahora && $0 < ahora.addingTimeInterval(3600) } ?? []))
        completion(Timeline(entries: momentos.sorted().map { Entrada(date: $0, datos: d) }, policy: .atEnd))
    }
}

@MainActor private func widget(_ forma: FormaWidget, _ nombre: String, _ texto: String, _ tamano: WidgetFamily) -> some WidgetConfiguration {
    StaticConfiguration(kind: "miuso.\(forma.rawValue)", provider: Proveedor()) { e in
        VistaWidget(e.datos, forma, ahora: e.date).containerBackground(Color.fondo, for: .widget)
    }.configurationDisplayName(nombre).description(texto).supportedFamilies([tamano])
}
struct Anillos: Widget { var body: some WidgetConfiguration { widget(.anillos, tr("Anillos", "Rings"), tr("Sesión y semana, en dos anillos.", "Session and week, in two rings."), .systemSmall) } }
struct Barras: Widget { var body: some WidgetConfiguration { widget(.barras, tr("Barras", "Bars"), tr("Sesión y semana, con su reinicio.", "Session and week, with their resets."), .systemSmall) } }
struct Ancho: Widget { var body: some WidgetConfiguration { widget(.ancho, tr("Límites", "Limits"), tr("Todos tus límites y el aviso de ritmo.", "All your limits and the pace warning."), .systemMedium) } }

@main struct Widgets: WidgetBundle { var body: some Widget { Anillos(); Barras(); Ancho() } }
