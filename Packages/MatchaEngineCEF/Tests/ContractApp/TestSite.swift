import Foundation
import Network

/// A website on this Mac, reached as `127.0.0.1` and as `localhost`: two sites for Chromium. A path without a page never
/// answers.
@MainActor
final class TestSite {
    private let listener: NWListener
    private(set) var port = 0
    /// Path → what it answers.
    var pages: [String: String] = [:]
    /// Path → address it redirects to.
    var redirections: [String: String] = [:]
    /// Paths asked, in order.
    private(set) var requests: [String] = []
    private var pending: [NWConnection] = []

    init() async throws {
        listener = try NWListener(using: .tcp)
        listener.newConnectionHandler = { connection in
            MainActor.assumeIsolated { [weak self] in self?.receive(connection) }
        }
        await withCheckedContinuation { continuation in
            listener.stateUpdateHandler = { state in
                if case .ready = state {
                    continuation.resume()
                }
            }
            listener.start(queue: .main)
        }
        listener.stateUpdateHandler = nil
        port = Int(listener.port?.rawValue ?? 0)
    }

    isolated deinit {
        listener.cancel()
        pending.forEach { $0.cancel() }
    }

    func url(_ path: String, host: String = "127.0.0.1") -> URL {
        URL(string: "http://\(host):\(port)\(path)") ?? URL(filePath: "/")
    }

    private func receive(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) { data, _, _, _ in
            MainActor.assumeIsolated { [weak self] in
                let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                let path = request.split(separator: " ").dropFirst().first.map(String.init) ?? ""
                self?.answer(path, on: connection)
            }
        }
    }

    private func answer(_ path: String, on connection: NWConnection) {
        requests.append(path)
        let response: String
        if let target = redirections[path] {
            response = "HTTP/1.1 302 Found\r\nLocation: \(target)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        } else if let page = pages[path] {
            let type = path.hasSuffix(".js") ? "text/javascript" : "text/html"
            let head = "HTTP/1.1 200 OK\r\nContent-Type: \(type); charset=utf-8\r\nCache-Control: no-store\r\n"
            response = "\(head)Content-Length: \(page.utf8.count)\r\nConnection: close\r\n\r\n\(page)"
        } else {
            pending.append(connection)
            return
        }
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
}
