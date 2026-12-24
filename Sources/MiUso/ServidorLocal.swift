import Foundation
import Network
import Nucleo

/// API local opcional. Escucha solo en 127.0.0.1: desde la red no se llega. Lo que se responde está en Nucleo/ApiLocal.
@MainActor
final class ServidorLocal {
    private var escucha: NWListener?
    private var abiertas = 0
    private(set) var puerto = 0
    private let arranque = Date()
    var alCambiar: (String?) -> Void = { _ in }

    func aplicar(activa: Bool, puerto nuevo: Int) {
        guard !activa || escucha == nil || puerto != nuevo else { return }
        escucha?.cancel(); escucha = nil; puerto = nuevo
        guard activa, let p = UInt16(exactly: nuevo).flatMap(NWEndpoint.Port.init(rawValue:)) else { return alCambiar(nil) }
        let ajustes = NWParameters.tcp
        ajustes.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: p)
        guard let l = try? NWListener(using: ajustes) else { return alCambiar(tr("No se ha podido abrir el puerto \(nuevo).", "Couldn't open port \(nuevo).")) }
        l.stateUpdateHandler = { [weak self] e in MainActor.assumeIsolated {
            if case .failed = e { self?.escucha?.cancel(); self?.escucha = nil; self?.alCambiar(tr("El puerto \(nuevo) está ocupado. Prueba con otro.", "Port \(nuevo) is in use. Try another one.")) }
            if case .ready = e { self?.alCambiar(nil) }
        } }
        l.newConnectionHandler = { [weak self] c in MainActor.assumeIsolated { self?.atender(c) } }
        l.start(queue: .main)
        escucha = l
    }

    private func atender(_ c: NWConnection) {
        guard abiertas < 16 else { return c.cancel() }
        abiertas += 1
        c.stateUpdateHandler = { [weak self] e in MainActor.assumeIsolated {
            switch e {
            case .cancelled: self?.abiertas -= 1
            case .failed: c.cancel()
            default: break
            }
        } }
        c.start(queue: .main)
        // Quien no pregunta en 5 segundos, fuera.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { c.cancel() }
        leer(c, Data())
    }
    private func leer(_ c: NWConnection, _ previo: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: ApiLocal.maximo) { [weak self] d, _, fin, fallo in MainActor.assumeIsolated {
            guard let self, let d, fallo == nil else { return c.cancel() }
            let todo = previo + d, e = Estado.unico
            if let r = ApiLocal.responder(todo, puerto: self.puerto, lectura: e.actual, nombre: e.ajustes.nombre, arranque: self.arranque) {
                c.send(content: r, completion: .contentProcessed { _ in c.cancel() })
            } else if fin { c.cancel() } else { self.leer(c, todo) }
        } }
    }
}
