import Foundation

/// Precios oficiales de la API, en dólares por millón de tokens.
/// Fuente: https://platform.claude.com/docs/en/about-claude/pricing (consultada el 2026-12-23).
/// Si cambian, se actualiza la tabla y se sube «version»: la app recalcula todo lo guardado.
public enum Precios {
    public static let version = "2026-12-23"
    struct Tarifa { var entrada, cache5m, cache1h, leida, salida: Double }

    static let tabla: [(prefijo: String, Tarifa)] = [
        ("claude-fable-5-2", Tarifa(entrada: 8, cache5m: 10, cache1h: 16, leida: 0.20, salida: 40)),
        ("claude-fable-5-1", Tarifa(entrada: 10, cache5m: 12.5, cache1h: 20, leida: 0.25, salida: 50)),
        ("claude-fable-5", Tarifa(entrada: 10, cache5m: 12.5, cache1h: 20, leida: 1, salida: 50)),
        ("claude-opus-5-6", Tarifa(entrada: 4, cache5m: 5, cache1h: 8, leida: 0.20, salida: 20)),
        ("claude-opus-5-5", Tarifa(entrada: 4, cache5m: 5, cache1h: 8, leida: 0.20, salida: 20)),
        ("claude-opus-5", Tarifa(entrada: 5, cache5m: 6.25, cache1h: 10, leida: 0.50, salida: 25)),
        ("claude-opus-4-8", Tarifa(entrada: 5, cache5m: 6.25, cache1h: 10, leida: 0.50, salida: 25)),
        ("claude-opus-4-7", Tarifa(entrada: 5, cache5m: 6.25, cache1h: 10, leida: 0.50, salida: 25)),
        ("claude-opus-4-6", Tarifa(entrada: 5, cache5m: 6.25, cache1h: 10, leida: 0.50, salida: 25)),
        ("claude-sonnet-5-6", Tarifa(entrada: 2, cache5m: 2.5, cache1h: 4, leida: 0.10, salida: 10)),
        ("claude-sonnet-5-5", Tarifa(entrada: 2, cache5m: 2.5, cache1h: 4, leida: 0.10, salida: 10)),
        ("claude-sonnet-5", Tarifa(entrada: 2, cache5m: 2.5, cache1h: 4, leida: 0.20, salida: 10)),
        ("claude-sonnet-4-6", Tarifa(entrada: 3, cache5m: 3.75, cache1h: 6, leida: 0.30, salida: 15)),
        ("claude-haiku-5-5", Tarifa(entrada: 0.10, cache5m: 0.125, cache1h: 0.20, leida: 0.01, salida: 0.50)),
        ("claude-haiku-4-5", Tarifa(entrada: 1, cache5m: 1.25, cache1h: 2, leida: 0.10, salida: 5)),
    ]

    /// Coste equivalente en la API. Nil si no se conoce el precio del modelo (no se inventa).
    public static func coste(modelo: String, entrada: Int, cache5m: Int, cache1h: Int, leida: Int, salida: Int, rapido: Bool = false) -> Double? {
        // Solo vale el nombre exacto o con fecha detrás: «claude-opus-5-7» no debe cobrar como «claude-opus-5».
        guard let t = tabla.first(where: { modelo == $0.prefijo || (modelo.hasPrefix($0.prefijo + "-") && modelo.dropFirst($0.prefijo.count + 1).count == 8) })?.1 else { return nil }
        var c = Double(entrada) * t.entrada + Double(cache5m) * t.cache5m + Double(cache1h) * t.cache1h + Double(leida) * t.leida + Double(salida) * t.salida
        if modelo.hasPrefix("claude-haiku-5-5"), entrada + cache5m + cache1h + leida > 100_000 { c *= 5 }
        if rapido { c *= 2 }
        return c / 1_000_000
    }

    /// «claude-opus-5-5» → «Opus 5.5».
    public static func nombre(_ modelo: String) -> String {
        var p = modelo.split(separator: "-").map(String.init)
        if p.first == "claude" { p.removeFirst() }
        if let u = p.last, u.count == 8, Int(u) != nil { p.removeLast() }
        guard let familia = p.first else { return modelo }
        return ([familia.capitalized] + [p.dropFirst().joined(separator: ".")]).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
