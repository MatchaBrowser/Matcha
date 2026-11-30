import Foundation

/// Refuses every `http` and `https` request of the session it is given to: in the unit tests' host app, the icons of
/// the simulated pages are never downloaded from the real websites (review TS4). `data:` and the other schemes go on.
public final nonisolated class OfflineURLProtocol: URLProtocol {
    override public static func canInit(with request: URLRequest) -> Bool {
        ["http", "https"].contains(request.url?.scheme?.lowercased() ?? "")
    }

    override public static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override public func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }

    override public func stopLoading() {}
}
