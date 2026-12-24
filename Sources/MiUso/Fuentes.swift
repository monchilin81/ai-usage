import Foundation
import Nucleo

/// De dónde salen los datos. Los límites los da el propio Claude Code, con tu sesión ya iniciada:
/// esta app nunca ve ni guarda claves.
enum Fuentes {
    enum Fallo: LocalizedError {
        case sinClaude, tarda
        var errorDescription: String? {
            switch self {
            case .sinClaude: tr("No encuentro Claude Code en este Mac.", "Can't find Claude Code on this Mac.")
            case .tarda: tr("Claude Code no ha contestado a tiempo.", "Claude Code didn't answer in time.")
            }
        }
    }

    static let carpeta: URL = {
        let u = URL.applicationSupportDirectory.appending(path: "MiUso")
        try? FileManager.default.createDirectory(at: u.appending(path: "vacia"), withIntermediateDirectories: true)
        // Solo tu usuario del Mac puede entrar.
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: u.path)
        return u
    }()
    static let registros = URL.homeDirectory.appending(path: ".claude/projects")

    /// Si «Usage for Claude» ha estado instalada. Solo mira si existe su carpeta, no la abre.
    static let hayOtraApp = FileManager.default.fileExists(atPath: URL.homeDirectory.appending(path: "Library/Group Containers/group.com.amirhayek.ClaudeUsage").path)

    /// Lee solo los archivos de historial que haya en esas carpetas.
    static func historial(en carpetas: [URL]) -> Importar.Resultado { Importar.leer(carpetas.flatMap(Importar.buscar).compactMap { try? Data(contentsOf: $0) }) }

    static func claude() -> URL? {
        let casa = URL.homeDirectory.path
        // Con gestores de versiones de Node hay una carpeta por versión: primero la más nueva.
        func versiones(_ carpeta: String, _ resto: String) -> [String] {
            ((try? FileManager.default.contentsOfDirectory(atPath: carpeta)) ?? []).sorted { $0.compare($1, options: .numeric) == .orderedDescending }.map { "\(carpeta)/\($0)/\(resto)" }
        }
        let carpetas = ["\(casa)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(casa)/.claude/local", "\(casa)/.npm-global/bin", "\(casa)/.bun/bin", "\(casa)/.volta/bin",
                        "\(casa)/Library/pnpm", "\(casa)/.local/share/mise/shims", "\(casa)/.asdf/shims", "/opt/local/bin"]
            + versiones("\(casa)/.nvm/versions/node", "bin") + versiones("\(casa)/.local/share/fnm/node-versions", "installation/bin") + versiones("\(casa)/Library/Application Support/fnm/node-versions", "installation/bin")
        return carpetas.map { $0 + "/claude" }.first(where: FileManager.default.isExecutableFile(atPath:)).map { URL(filePath: $0) }
    }

    /// Pregunta los límites a Claude Code. No envía ningún mensaje a Claude, así que no gasta.
    static func limites() async throws -> Lectura {
        guard let claude = claude() else { throw Fallo.sinClaude }
        return try await Task.detached(priority: .utility) {
            let p = Process(), entra = Pipe(), sale = Pipe()
            p.executableURL = claude
            // Carpeta vacía, sin ajustes ni conectores y sin guardar la sesión: solo la consulta.
            p.currentDirectoryURL = carpeta.appending(path: "vacia")
            p.arguments = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                           "--no-session-persistence", "--setting-sources", "", "--strict-mcp-config"]
            p.environment = ProcessInfo.processInfo.environment.filter { ["HOME", "USER", "LOGNAME", "PATH", "TMPDIR", "SHELL", "LANG"].contains($0.key) }
                .merging(["DISABLE_AUTOUPDATER": "1"]) { $1 }
            // Abierta desde el Finder, la app no sabe dónde está Node, y algunas instalaciones de Claude Code lo necesitan.
            p.environment?["PATH"] = [claude.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin", ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"].joined(separator: ":")
            p.standardInput = entra
            p.standardOutput = sale
            p.standardError = FileHandle.nullDevice
            try p.run()
            // Si no contesta, se cierra; y si tampoco hace caso, se corta.
            func cortar() { if p.isRunning { p.terminate(); DispatchQueue.global().asyncAfter(deadline: .now() + 5) { if p.isRunning { kill(p.processIdentifier, SIGKILL) } } } }
            let limite = DispatchWorkItem { cortar() }
            DispatchQueue.global().asyncAfter(deadline: .now() + 40, execute: limite)
            defer { limite.cancel(); cortar() }
            try entra.fileHandleForWriting.write(contentsOf: Data(#"{"type":"control_request","request_id":"uso","request":{"subtype":"get_usage"}}"#.utf8 + [10]))
            var datos = Data()
            while true {
                let trozo = sale.fileHandleForReading.availableData
                if trozo.isEmpty { break }
                datos.append(trozo)
                if datos.last == 10, datos.range(of: Data("\"control_response\"".utf8)) != nil { break }
            }
            try? entra.fileHandleForWriting.close()
            do { return try Lectura.leer(datos) } catch Lectura.Fallo.sinRespuesta where limite.isCancelled == false && !p.isRunning && p.terminationReason == .uncaughtSignal { throw Fallo.tarda }
        }.value
    }

    /// Sin galletas, sin caché y sin dejarse llevar a otra web.
    private static let red: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false; c.httpCookieAcceptPolicy = .never; c.urlCache = nil; c.timeoutIntervalForRequest = 20; c.timeoutIntervalForResource = 60
        // Si no se dice nada, macOS añade su versión y tus idiomas.
        c.httpAdditionalHeaders = ["User-Agent": "AI-Usage", "Accept-Language": "en"]
        return URLSession(configuration: c, delegate: SinDesvios(), delegateQueue: nil)
    }()
    private final class SinDesvios: NSObject, URLSessionTaskDelegate {
        func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest n: URLRequest) async -> URLRequest? {
            n.url?.scheme == "https" && n.url?.host == task.originalRequest?.url?.host ? n : nil
        }
    }
    private static func descargar(_ url: URL) async throws -> Data {
        let (d, resp) = try await red.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200, d.count < 5_000_000 else { throw URLError(.badServerResponse) }
        return d
    }
    static func servicio() async -> Servicio? {
        (try? await descargar(URL(string: "https://status.claude.com/api/v2/summary.json")!)).flatMap(Servicio.leer)
    }
    static func noticias() async -> [Noticia]? {
        (try? await descargar(Noticia.origen)).map { Noticia.leer(String(decoding: $0, as: UTF8.self)) }
    }
    /// Tal cual llega: se lee al enseñarlo, en el idioma de ese momento.
    static func propios() async -> Data? {
        guard let u = AvisoRemoto.propio, let d = try? await descargar(u), AvisoRemoto.leerPropios(d) != nil else { return nil }
        return d
    }
    static func canal() async -> [AvisoRemoto]? {
        (try? await descargar(AvisoRemoto.origen)).flatMap { AvisoRemoto.leer($0) }
    }
}
