import Foundation
import Security

/// The certificates CEF gives, as the system's trust objects the app reads (certificate panel, exceptions).
nonisolated enum CEFServerTrust {
    /// The chain (server first) evaluated as SSL for `host`; nil without a certificate.
    static func make(chain: [Data], host: String?) -> SecTrust? {
        let certificates = chain.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
        guard !certificates.isEmpty else {
            return nil
        }
        var trust: SecTrust?
        let policy = SecPolicyCreateSSL(true, host as CFString?)
        guard SecTrustCreateWithCertificates(certificates as CFArray, policy, &trust) == errSecSuccess else {
            return nil
        }
        return trust
    }
}

/// The protection space of a server whose certificate CEF found untrusted: Foundation's own can't be given a trust.
final nonisolated class CEFServerTrustSpace: URLProtectionSpace, @unchecked Sendable {
    private let trust: SecTrust

    init(host: String, trust: SecTrust) {
        self.trust = trust
        super.init(host: host, port: 443, protocol: "https", realm: nil, authenticationMethod: NSURLAuthenticationMethodServerTrust)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var serverTrust: SecTrust? {
        trust
    }
}

/// The sender of the challenges CEF's questions become: the answer goes back through the page's events, not here.
final nonisolated class CEFChallengeSender: NSObject, URLAuthenticationChallengeSender {
    func use(_: URLCredential, for _: URLAuthenticationChallenge) {}
    func continueWithoutCredential(for _: URLAuthenticationChallenge) {}
    func cancel(_: URLAuthenticationChallenge) {}
}
