import Foundation
import Observation
import Security

/// The failed load shown in place of a page (audit K5), until the next load, a new document or “Back”.
@MainActor
@Observable
public final class PageLoadFailure {
    public private(set) var error: PageLoadError?
    /// Certificate of a website whose certificate isn't valid (“Show Certificate”).
    @ObservationIgnored public private(set) var serverTrust: SecTrust?
    /// Where “Visit This Website Anyway” records the certificate.
    @ObservationIgnored public private(set) weak var certificateExceptions: CertificateExceptions?

    /// True if the user can choose to visit the website despite its invalid certificate.
    public var canVisitAnyway: Bool {
        error?.kind == .certificate && serverTrust != nil && certificateExceptions != nil
    }

    public func show(_ error: PageLoadError, serverTrust: SecTrust?, certificateExceptions: CertificateExceptions?) {
        self.error = error
        self.serverTrust = serverTrust
        self.certificateExceptions = certificateExceptions
    }

    public func clear() {
        error = nil
        serverTrust = nil
        certificateExceptions = nil
    }
}
