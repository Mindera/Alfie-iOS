import Foundation
import Network

/// Relays the app's BFF traffic to the real BFF, and drops it on demand, so a journey can make a
/// request fail without the BFF or the app knowing how to fake one.
final class BFFFaultProxy {
    enum ProxyError: Error {
        case invalidUpstream(URL)
        case notReady
    }

    private let listener: NWListener
    private let upstreamHost: NWEndpoint.Host
    private let upstreamPort: NWEndpoint.Port
    private let queue = DispatchQueue(label: "com.alfie.uitests.bff-fault-proxy")
    private var relays: [ObjectIdentifier: [NWConnection]] = [:]
    private var isCut = false

    init(upstream: URL) throws {
        guard
            let host = upstream.host,
            let port = NWEndpoint.Port(rawValue: UInt16(upstream.port ?? 80))
        else {
            throw ProxyError.invalidUpstream(upstream)
        }
        upstreamHost = NWEndpoint.Host(host)
        upstreamPort = port
        listener = try NWListener(using: .tcp, on: .any)
    }

    /// Returns the origin the app should use as its BFF.
    func start(timeout: TimeInterval = 5) throws -> URL {
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            if case .ready = state {
                ready.signal()
            }
        }
        listener.newConnectionHandler = { [weak self] in self?.accept($0) }
        listener.start(queue: queue)
        guard
            ready.wait(timeout: .now() + timeout) == .success,
            let port = listener.port,
            let url = URL(string: "http://localhost:\(port.rawValue)/")
        else {
            throw ProxyError.notReady
        }
        return url
    }

    func cut() {
        queue.sync {
            isCut = true
            relays.values.joined().forEach { $0.cancel() }
            relays.removeAll()
        }
    }

    func restore() {
        queue.sync { isCut = false }
    }

    func stop() {
        cut()
        listener.cancel()
    }

    private func accept(_ inbound: NWConnection) {
        guard !isCut else {
            inbound.cancel()
            return
        }
        let outbound = NWConnection(host: upstreamHost, port: upstreamPort, using: .tcp)
        let id = ObjectIdentifier(inbound)
        relays[id] = [inbound, outbound]
        inbound.start(queue: queue)
        outbound.start(queue: queue)
        pump(from: inbound, to: outbound, relay: id)
        pump(from: outbound, to: inbound, relay: id)
    }

    private func pump(from source: NWConnection, to destination: NWConnection, relay id: ObjectIdentifier) {
        source.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else {
                return
            }
            guard error == nil, !isComplete else {
                self.close(id)
                return
            }
            destination.send(content: data, completion: .contentProcessed { [weak self] sendError in
                guard sendError == nil else {
                    self?.close(id)
                    return
                }
                self?.pump(from: source, to: destination, relay: id)
            })
        }
    }

    private func close(_ id: ObjectIdentifier) {
        relays.removeValue(forKey: id)?.forEach { $0.cancel() }
    }
}
