import Foundation

public enum Fechas {
    /// Lee «2026-12-23T16:30:00.123Z» o con desfase «+02:00». Mucho más rápido que ISO8601DateFormatter.
    public static func leer(_ texto: String) -> Date? {
        let b = Array(texto.utf8)
        guard b.count >= 19 else { return nil }
        func n(_ i: Int, _ largo: Int) -> Int? {
            var v = 0
            for k in i..<(i + largo) {
                guard b[k] >= 48, b[k] <= 57 else { return nil }
                v = v * 10 + Int(b[k] - 48)
            }
            return v
        }
        guard let a = n(0, 4), let m = n(5, 2), let d = n(8, 2), let h = n(11, 2), let mi = n(14, 2), let s = n(17, 2),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        // Días desde 1970 (algoritmo civil de Howard Hinnant).
        let y = m <= 2 ? a - 1 : a
        let era = y / 400, yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let dias = era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
        var t = Double(dias * 86400 + h * 3600 + mi * 60 + s)
        var i = 19
        if i < b.count, b[i] == 46 {
            i += 1
            var peso = 0.1
            while i < b.count, b[i] >= 48, b[i] <= 57 { t += Double(b[i] - 48) * peso; peso /= 10; i += 1 }
        }
        if i + 5 < b.count, b[i] == 43 || b[i] == 45, let hh = n(i + 1, 2), let mm = n(i + 4, 2) {
            t -= Double((b[i] == 43 ? 1 : -1) * (hh * 3600 + mm * 60))
        }
        return Date(timeIntervalSince1970: t)
    }
}
