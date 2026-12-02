import Foundation

/// Chromium's network errors (`net_error_list.h`) as the URL errors the app shows (`PageLoadError`), with the failing
/// address and, for a certificate, its trust.
nonisolated enum CEFNetError {
    static func error(code: Int, url: URL?, serverTrust: SecTrust? = nil) -> NSError {
        var info: [String: Any] = [:]
        if let url {
            info[NSURLErrorFailingURLErrorKey] = url
        }
        if let serverTrust {
            info[NSURLErrorFailingURLPeerTrustErrorKey] = serverTrust
        }
        return NSError(domain: NSURLErrorDomain, code: urlErrorCode(for: code), userInfo: info)
    }

    /// Chromium's code, its URL error: what is not listed is a certificate error (-200 to -299) or unknown.
    private static let urlErrors: [Int: Int] = [
        -3: NSURLErrorCancelled, // ABORTED
        -7: NSURLErrorTimedOut, // TIMED_OUT
        -118: NSURLErrorTimedOut, // CONNECTION_TIMED_OUT
        -21: NSURLErrorNetworkConnectionLost, // NETWORK_CHANGED
        -100: NSURLErrorNetworkConnectionLost, // CONNECTION_CLOSED
        -101: NSURLErrorNetworkConnectionLost, // CONNECTION_RESET
        -102: NSURLErrorCannotConnectToHost, // CONNECTION_REFUSED
        -104: NSURLErrorCannotConnectToHost, // CONNECTION_FAILED
        -109: NSURLErrorCannotConnectToHost, // ADDRESS_UNREACHABLE
        -105: NSURLErrorCannotFindHost, // NAME_NOT_RESOLVED
        -137: NSURLErrorCannotFindHost, // NAME_RESOLUTION_FAILED
        -106: NSURLErrorNotConnectedToInternet, // INTERNET_DISCONNECTED
        -107: NSURLErrorSecureConnectionFailed, // SSL_PROTOCOL_ERROR
        -113: NSURLErrorSecureConnectionFailed, // SSL_VERSION_OR_CIPHER_MISMATCH
        -201: NSURLErrorServerCertificateHasBadDate, // CERT_DATE_INVALID
        -202: NSURLErrorServerCertificateHasUnknownRoot, // CERT_AUTHORITY_INVALID
        -300: NSURLErrorBadURL, // INVALID_URL
        -301: NSURLErrorUnsupportedURL, // DISALLOWED_URL_SCHEME
        -310: NSURLErrorHTTPTooManyRedirects, // TOO_MANY_REDIRECTS
        -324: NSURLErrorZeroByteResource, // EMPTY_RESPONSE
    ]

    static func urlErrorCode(for code: Int) -> Int {
        if let known = urlErrors[code] {
            return known
        }
        return (-299 ... -200).contains(code) ? NSURLErrorServerCertificateUntrusted : NSURLErrorUnknown
    }
}
