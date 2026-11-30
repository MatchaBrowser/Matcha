import Foundation
import OSLog

/// HTTP client of a sync server's API v1 (`SYNC.md` § 4): JSON bodies, header `Matcha-Client` on every request,
/// bearer token on the authenticated routes, renewed once (`SyncTokenStore`) when the server answers
/// `token_expired`. An error answer becomes a `SyncServerError` with its stable code. Certificates: only those macOS
/// trusts (default checks of `URLSession`), without exception. Redirections are never followed (review SY21): a 307
/// or a 308 would send the body (`authKey`, key envelopes) to another host.
public final nonisolated class SyncAPIClient: Sendable {
    public let address: SyncServerAddress
    public let base: URL
    public let session: URLSession
    /// “1.2.0 (128)”.
    public let clientVersion: String
    /// Tokens of the session; nil before signing in.
    public let tokens: SyncTokenStore?
    public let clock = SyncServerClock()
    public let redirects = SyncRedirectRefusal()

    public init(address: SyncServerAddress, session: URLSession, clientVersion: String, tokens: SyncTokenStore? = nil) throws {
        guard let base = address.apiBase else {
            throw SyncClientError.notASyncServer
        }
        self.address = address
        self.base = base
        self.session = session
        self.clientVersion = clientVersion
        self.tokens = tokens
    }

    /// Ephemeral session: no cookie, no cache.
    public static func makeSession(timeout: TimeInterval = 30) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    // MARK: Requests

    /// Request to `path` (relative to `…/v1`), with a JSON or binary body.
    public func urlRequest(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        body: Data? = nil,
        contentType: String? = nil,
    ) -> URLRequest {
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        if !query.isEmpty {
            components?.queryItems = query
        }
        var request = URLRequest(url: components?.url ?? base.appendingPathComponent(path))
        request.httpMethod = method
        request.httpBody = body
        request.setValue(clientVersion, forHTTPHeaderField: "Matcha-Client")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil {
            request.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    /// Sends `request`; on an authenticated route, with the access token, renewed once if it expired. `limit`: largest
    /// body accepted (a package, an avatar), read as it comes (review TR2); nil for the JSON answers.
    public func send(_ request: URLRequest, authenticated: Bool, limit: Int? = nil) async throws -> (Data, HTTPURLResponse) {
        guard authenticated else {
            return try await perform(request, limit: limit)
        }
        guard let tokens else {
            throw SyncClientError.signedOut
        }
        let token = await tokens.accessToken
        do {
            return try await perform(request, token: token, limit: limit)
        } catch let error as SyncServerError where error.code == SyncServerError.tokenExpired {
            let renewed = try await tokens.renewed(after: token) { [self] refreshToken in
                try await renew(refreshToken)
            }
            return try await perform(request, token: renewed, limit: limit)
        }
    }

    private func perform(_ request: URLRequest, token: String? = nil, limit: Int? = nil) async throws -> (Data, HTTPURLResponse) {
        var request = request
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await body(of: request, limit: limit)
        guard let http = response as? HTTPURLResponse else {
            throw SyncClientError.unreadableAnswer
        }
        await clock.record(http.value(forHTTPHeaderField: "Date"))
        // A redirection not followed: this address isn't the API's.
        if (300 ..< 400).contains(http.statusCode) {
            throw SyncClientError.notASyncServer
        }
        guard (200 ..< 300).contains(http.statusCode) else {
            throw Self.error(from: data, response: http)
        }
        return (data, http)
    }

    /// The answer to `request`; with a `limit`, an error answer is read from its first bytes only, and a larger
    /// body is refused without being read to its end.
    private func body(of request: URLRequest, limit: Int?) async throws -> (Data, URLResponse) {
        guard let limit else {
            return try await session.data(for: request, delegate: redirects)
        }
        let (bytes, response) = try await session.bytes(for: request, delegate: redirects)
        if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
            return try await (BoundedRead.prefix(of: bytes, limit: SyncEventStream.maximumLineLength), response)
        }
        do {
            return try await (BoundedRead.data(of: bytes, expectedLength: response.expectedContentLength, limit: limit), response)
        } catch is BoundedRead.TooLarge {
            throw SyncClientError.unreadableAnswer
        }
    }

    /// `SyncServerError` read from an error answer.
    public static func error(from data: Data, response: HTTPURLResponse) -> SyncServerError {
        let problem = try? JSONDecoder().decode(SyncProblem.self, from: data)
        let retryAfter = SyncRetryAfter.seconds(from: response.value(forHTTPHeaderField: "Retry-After"))
        let fallback = response.statusCode >= 500 ? SyncServerError.serverError : SyncServerError.invalidRequest
        return SyncServerError(status: response.statusCode, code: problem?.code ?? fallback, retryAfter: retryAfter)
    }

    /// JSON route: `body` encoded, the answer decoded as `Response`.
    public func json<Response: Decodable>(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable)? = nil,
        headers: [String: String] = [:],
        authenticated: Bool,
    ) async throws -> Response {
        let data = try await call(method, path, query: query, body: body, headers: headers, authenticated: authenticated)
        do {
            return try SyncCoding.decoder().decode(Response.self, from: data)
        } catch {
            throw SyncClientError.unreadableAnswer
        }
    }

    /// Route without an expected answer body (`204`).
    @discardableResult
    public func call(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable)? = nil,
        headers: [String: String] = [:],
        authenticated: Bool,
    ) async throws -> Data {
        let encoded = try body.map { try SyncCoding.encoder().encode($0) }
        var request = urlRequest(method, path, query: query, body: encoded)
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return try await send(request, authenticated: authenticated).0
    }

    /// `POST /v1/auth/refresh`, without the access token.
    public func renew(_ refreshToken: String) async throws -> SyncRefreshResponse {
        try await json("POST", "auth/refresh", body: SyncRefreshRequest(refreshToken: refreshToken), authenticated: false)
    }
}

/// Refuses every redirection of the sync API (review SY21): the redirection's own answer is returned instead.
public final nonisolated class SyncRedirectRefusal: NSObject, URLSessionTaskDelegate, Sendable {
    /// The completion handler form: the `async` one crashes the compiler (Swift 6.4, nonisolated class).
    public func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest _: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void,
    ) {
        completionHandler(nil)
    }
}
