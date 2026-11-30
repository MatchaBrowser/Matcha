import Foundation
import MatchaCore
import MatchaShared

/// Answer of the fake server.
public nonisolated struct MockResponse {
    public var status: Int
    public var headers: [String: String] = [:]
    public var body = Data()

    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.headers = headers
        self.body = body
    }
}

/// Fake HTTP server for the tests: each test registers a handler for its own host, called for every request.
public final nonisolated class MockURLProtocol: URLProtocol {
    public typealias Handler = @Sendable (URLRequest, Data) throws -> MockResponse

    private static let lock = NSLock()
    private nonisolated(unsafe) static var handlers: [String: Handler] = [:]

    /// A host of its own, served by `handler`, and a session that goes through it.
    public static func serve(_ handler: @escaping Handler) -> (host: String, session: URLSession) {
        let host = "test-\(UUID().uuidString.lowercased()).example"
        lock.withLock { handlers[host] = handler }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return (host, URLSession(configuration: configuration))
    }

    override public static func canInit(with _: URLRequest) -> Bool {
        true
    }

    override public static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override public func startLoading() {
        let handler = Self.lock.withLock { Self.handlers[request.url?.host ?? ""] }
        guard let handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }
        do {
            let answer = try handler(request, Self.body(of: request))
            let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: "HTTP/1.1", headerFields: answer.headers)
            if let response {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: answer.body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override public func stopLoading() {}

    /// Body of the request: moved to a stream by `URLSession`.
    private static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return Data()
        }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else {
                break
            }
            data.append(buffer, count: count)
        }
        return data
    }

    /// JSON answer.
    public static func json(_ status: Int, _ object: Any, headers: [String: String] = [:]) throws -> MockResponse {
        try MockResponse(
            status: status,
            headers: headers.merging(["Content-Type": "application/json"]) { mine, _ in mine },
            body: JSONSerialization.data(withJSONObject: object),
        )
    }

    /// Problem answer (`application/problem+json`).
    public static func problem(_ status: Int, _ code: String, headers: [String: String] = [:]) -> MockResponse {
        MockResponse(
            status: status,
            headers: headers.merging(["Content-Type": "application/problem+json"]) { mine, _ in mine },
            body: Data(#"{"status":\#(status),"code":"\#(code)","title":"\#(code)"}"#.utf8),
        )
    }
}
