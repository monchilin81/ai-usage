import Foundation

/// Convierte una frase («avísame al 75 % y al 90 % de la semana») en alertas. Lo hace el Mac con reglas fijas, sin enviar nada.
public enum TextoRegla {
    public static func leer(_ frase: String, limites: [Limite]) -> [Regla] {
        let t = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es")).lowercased().replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{A0}", with: " ")
        func hay(_ patron: String) -> Bool { t.range(of: patron, options: .regularExpression) != nil }
        func numeros(_ patron: String) -> [Double] {
            guard let r = try? NSRegularExpression(pattern: patron) else { return [] }
            return r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range(at: 1), in: t).flatMap { Double(t[$0]) } }
        }
        if hay("noticia|novedad|novetat|nouveaute|actualite|neuigkeit|nachricht|\\bnews") { return [Regla(tipo: .noticia)] }
        if hay("servicio|caid|se cae|incidencia|no funcion|goes down|is down|outage|incident|claude.?s? status|servei|caigu|service|en panne|storung|ausfall|\\bdienst\\b|et?at de claude") { return [Regla(tipo: .servicio)] }

        // De qué límites habla. Un modelo («Fable») manda sobre la semana, porque su límite también es semanal.
        var ids = limites.filter { l in
            guard let i = l.nombre.firstIndex(of: "("), l.id != Limite.sesion else { return false }
            return hay("\\b" + NSRegularExpression.escapedPattern(for: l.nombre[l.nombre.index(after: i)...].dropLast().lowercased()) + "\\b")
        }.map(\.id)
        if ids.isEmpty, hay("seman|week|setmana|semaine|woche") { ids = [Limite.semana] }
        if hay("sesion|sess?io|sitzung|5 ?h(oras|ours|ores|eures)?\\b|5.stunden") { ids.insert(Limite.sesion, at: 0) }
        if ids.isEmpty { ids = [Limite.sesion] }

        let porcentajes = numeros("(\\d{1,3}) ?(?:%|por ciento|per ?cent|pour cent|prozent)").filter { (1...100).contains($0) }
        let queda = hay("qued|sobr|libre|restante|\\bleft|remain|\\brest(e|en|a|ant|ants)?\\b|ubrig|verbleib")
        let minutos = numeros("(\\d{1,3}) ?min").first ?? numeros("(\\d{1,2}) ?(?:h(?:ora|ore|eure|our|r)?s?|stunden?)\\b(?! *\\))").first.map { $0 * 60 } ?? (hay("media hora|half an hour|mitja hora|demi.?heure|halbe.? stunde") ? 30 : hay("una hora|an hour|one hour|une heure|einer? stunde") ? 60 : nil)
        return ids.flatMap { id -> [Regla] in
            if hay("antes|before|abans|avant|\\b(be)?vor\\b"), hay("reinici|renuev|reset|renew|reinitialis|zuruckgesetzt"), let m = minutos, m > 0 {
                return [Regla(tipo: .antes, limite: id, valor: min(m, 720), quedaMinimo: queda ? min(95, porcentajes.first ?? 1) : 0)]
            }
            if hay("ritmo|camino|rapido|antes de tiempo|pace|on track|too fast|ritme|vaig cami|massa rapid|rythme|en passe|trop vite|tempo\\b|zu schnell") { return [Regla(tipo: .ritmo, limite: id)] }
            if !porcentajes.isEmpty {
                // «Cuando me quede el 10 %» es lo mismo que pasar del 90 %.
                if queda { return porcentajes.filter { $0 < 100 }.map { Regla(tipo: .sube, limite: id, valor: 100 - $0) } }
                return porcentajes.map { Regla(tipo: hay("\\bbaj|drops|falls|below|under|\\bbaix|descend|\\bsous\\b|\\bunter\\b|\\bfallt") ? .baja : .sube, limite: id, valor: $0) }
            }
            if hay("reinici|renuev|reset|renew|reinitialis|zuruckgesetzt") { return [Regla(tipo: .reinicio, limite: id)] }
            if hay("agot|al limite|llegue al|run out|used? up|(reach|hit) (the|my) limit|esgot|epuis|atteint|aufgebraucht|aufbrauch|erschopf") { return [Regla(tipo: .sube, limite: id, valor: 100)] }
            return []
        }
    }
}

extension Regla {
    /// La alerta escrita como frase. «fuerte» marca los trozos que elige el usuario.
    public func frase(_ limites: [Limite]) -> [(texto: String, fuerte: Bool)] {
        let nombre = limites.first { $0.id == limite }?.nombre ?? (limite == Limite.sesion ? tr("Sesión (5 h)", "Session (5 h)") : limite == Limite.semana ? tr("Semana", "Week") : limite)
        let l = [Limite.sesion, Limite.semana].contains(limite) || limite.hasPrefix("weekly") ? tr("la ", "the ") + (Idioma.actual == .de ? nombre : nombre.prefix(1).lowercased() + nombre.dropFirst()) : nombre
        switch tipo {
        case .sube: return [(tr("Cuando ", "When "), false), (l, true), (tr(" supere el ", " passes "), false), (tr("\(Int(valor)) %", "\(Int(valor))%"), true)]
        case .baja: return [(tr("Cuando ", "When "), false), (l, true), (tr(" baje del ", " drops below "), false), (tr("\(Int(valor)) %", "\(Int(valor))%"), true)]
        case .reinicio: return [(tr("Cuando se reinicie ", "When it resets: "), false), (l, true)]
        case .ritmo: return [(tr("Cuando ", "When "), false), (l, true), (tr(" vaya camino de agotarse", " is on track to run out"), false)]
        case .antes:
            return [("\(Int(valor)) min", true), (tr(" antes de que se reinicie ", " before the reset of "), false), (l, true)] + (quedaMinimo > 0 ? [(tr(", si queda al menos el ", ", if there's at least "), false), (tr("\(Int(quedaMinimo)) %", "\(Int(quedaMinimo))% left"), true)] : [])
        case .servicio: return [(tr("Cuando cambie el ", "When there's a change in "), false), (tr("estado de Claude", "Claude's status"), true)]
        case .noticia: return [(tr("Cuando haya una ", "When there's "), false), (tr("novedad sobre límites", "news about limits"), true)]
        }
    }
    /// ¿Avisaría de lo mismo que otra?
    public func igual(a o: Regla) -> Bool { var x = o; x.id = id; x.activa = activa; return x == self }
}
