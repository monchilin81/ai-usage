import Foundation

/// Entiende el historial que guarda «Usage for Claude» (history.jsonl o history.json): una lectura por línea.
/// Su formato no está documentado, así que cada campo es opcional y lo que no se entiende se cuenta y se salta.
public enum Importar {
    public struct Resultado: Sendable {
        public var muestras: [String: [Muestra]] = [:]
        public var lecturas = 0, saltadas = 0
        /// Había más de una cuenta: solo se trae la de la lectura más reciente.
        public var otrasCuentas = 0
        /// Si algo no se entiende: los nombres de sus campos, nunca los valores.
        public var campos: [String] = []
        public var desde: Date?, hasta: Date?
        public init() {}
    }
    private struct Entrada { var fecha: Date, cuenta: String, campos: [String: Any] }

    public static func leer(_ archivos: [Data]) -> Resultado {
        var r = Resultado(), entradas: [Entrada] = []
        func recoger(_ v: Any) -> Bool {
            if let a = v as? [Any] { return a.map(recoger).contains(true) }
            guard let d = v as? [String: Any] else { return false }
            if d["sessionPercentage"] != nil || d["weeklyAllModelsPercentage"] != nil, let f = fecha(d["timestamp"]) {
                entradas.append(Entrada(fecha: f, cuenta: d["accountUUID"] as? String ?? d["organizationId"] as? String ?? "", campos: d))
                return true
            }
            return d.values.map { $0 is [Any] || $0 is [String: Any] ? recoger($0) : false }.contains(true)
        }
        for datos in archivos {
            if let todo = try? JSONSerialization.jsonObject(with: datos) { if !recoger(todo) { r.saltadas += 1 }; continue }
            for linea in datos.split(separator: 10) where !linea.allSatisfy({ $0 == 32 || $0 == 13 }) {
                let v = try? JSONSerialization.jsonObject(with: Data(linea))
                if let v, recoger(v) { continue }
                r.saltadas += 1
                if r.campos.isEmpty, let d = v as? [String: Any] { r.campos = d.keys.sorted() }
            }
        }
        entradas.sort { $0.fecha < $1.fecha }
        // Las lecturas antiguas pueden no llevar cuenta: valen como de la actual.
        let cuenta = entradas.last { !$0.cuenta.isEmpty }?.cuenta ?? ""
        r.otrasCuentas = Set(entradas.map(\.cuenta)).subtracting([cuenta, ""]).count
        var vistas = Set<Date>()
        for e in entradas where e.cuenta.isEmpty || e.cuenta == cuenta {
            guard vistas.insert(e.fecha).inserted else { continue }
            func poner(_ id: String, _ uso: Any?, _ fin: Any?) {
                guard let u = (uso as? NSNumber)?.doubleValue, (0...100.5).contains(u) else { return }
                r.muestras[id, default: []].append(Muestra(fecha: e.fecha, uso: min(100, u), reinicio: fecha(fin)))
            }
            poner(Limite.sesion, e.campos["sessionPercentage"], e.campos["sessionResetsAt"])
            poner(Limite.semana, e.campos["weeklyAllModelsPercentage"], e.campos["weeklyResetsAt"])
            for x in e.campos["extraWindowSamples"] as? [[String: Any]] ?? [] {
                guard let n = (x["label"] as? String)?.lowercased(), n.contains("fable") else { continue }
                poner("weekly_scoped:fable", x["percentage"], x["resetsAt"])
            }
            r.lecturas += 1
        }
        r.desde = r.muestras.values.compactMap(\.first?.fecha).min()
        r.hasta = r.muestras.values.compactMap(\.last?.fecha).max()
        return r
    }

    /// Las fechas pueden venir como texto, en segundos desde 1970 o 2001 (la de Swift), o en milisegundos.
    static func fecha(_ v: Any?) -> Date? {
        if let s = v as? String { return Fechas.leer(s) ?? Double(s).flatMap { fecha(NSNumber(value: $0)) } }
        guard let n = (v as? NSNumber)?.doubleValue, n > 0 else { return nil }
        let d = n > 1e11 ? Date(timeIntervalSince1970: n / 1000) : n > 1.4e9 ? Date(timeIntervalSince1970: n) : Date(timeIntervalSinceReferenceDate: n)
        return (2023...2100).contains(Calendar(identifier: .gregorian).component(.year, from: d)) ? d : nil
    }

    /// Solo los archivos de historial de una carpeta. Nada más se abre: ni cookies, ni ajustes, ni claves.
    public static func buscar(en u: URL) -> [URL] {
        func vale(_ u: URL) -> Bool { u.lastPathComponent.lowercased().contains("history") && ["json", "jsonl"].contains(u.pathExtension.lowercased()) }
        if vale(u) { return [u] }
        guard let e = FileManager.default.enumerator(at: u, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsPackageDescendants]) else { return [] }
        return e.compactMap { $0 as? URL }.filter(vale)
    }
}

extension Almacen {
    /// Añade lecturas de otra app. Donde AI Usage ya tiene una propia a menos de 10 minutos, manda la suya. Devuelve cuántas ha añadido.
    public func importar(_ r: Importar.Resultado) throws -> Int {
        var n = 0
        for (id, nuevas) in r.muestras {
            let mias = try muestras(id, desde: .distantPast).map(\.fecha)
            var i = 0
            let faltan = nuevas.filter { m in
                while i < mias.count, mias[i] < m.fecha.addingTimeInterval(-600) { i += 1 }
                return i == mias.count || mias[i] > m.fecha.addingTimeInterval(600)
            }
            try anadir(id, faltan)
            n += faltan.count
        }
        return n
    }
}
