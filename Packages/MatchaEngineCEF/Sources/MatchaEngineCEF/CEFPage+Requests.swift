import CEFBridge
import Foundation
import MatchaCore
import Security

/// A completion block from CEF, called once on the main thread.
private nonisolated struct Completion<Value>: @unchecked Sendable {
    let call: (Value) -> Void
}

/// Dialogs, files, logins, certificates and the camera (task 15.4): what CEF asks, answered by the page's events. The
/// frame asking is the one CEF names (WB1); for dialogs and files, CEF gives only its origin.
extension CEFPage {
    nonisolated func browserShowsDialog(
        _ kind: Int,
        message: String,
        defaultText: String,
        origin: String?,
        completion: @escaping (Bool, String?) -> Void,
    ) {
        let done = Completion<(Bool, String?)> { completion($0.0, $0.1) }
        MainActor.assumeIsolated {
            guard let events else {
                done.call((false, nil))
                return
            }
            let dialog: PageDialog.Kind = switch kind {
            case 0: .alert
            case 1: .confirm
            default: .prompt(defaultText: defaultText)
            }
            let frame = frame(ofOrigin: origin)
            Task {
                let answer = await events.page(self, showDialog: dialog, message: message, from: frame)
                done.call((answer?.isConfirmed ?? false, answer?.text))
            }
        }
    }

    nonisolated func browserChoosesFilesMultiple(
        _ multiple: Bool,
        directories: Bool,
        completion: @escaping ([String]?) -> Void,
    ) {
        let done = Completion<[String]?>(call: completion)
        MainActor.assumeIsolated {
            guard let events else {
                done.call(nil)
                return
            }
            let frame = frame(ofOrigin: currentHistoryURL?.absoluteString)
            Task {
                let files = await events.page(self, chooseFilesAllowingMultiple: multiple, directories: directories, from: frame)
                done.call(files?.map(\.path))
            }
        }
    }

    // The parameters are those of the Objective-C protocol (`MCEFBrowserEvents`).
    // swiftlint:disable:next function_parameter_count
    nonisolated func browserNeedsCredential(
        forHost host: String,
        port: Int32,
        realm: String?,
        scheme: String,
        isProxy: Bool,
        completion: @escaping (String?, String?) -> Void,
    ) {
        let done = Completion<URLCredential?> { completion($0?.user, $0?.password) }
        MainActor.assumeIsolated {
            guard let events else {
                done.call(nil)
                return
            }
            let method = scheme.lowercased() == "digest" ? NSURLAuthenticationMethodHTTPDigest : NSURLAuthenticationMethodHTTPBasic
            let space = isProxy
                ? URLProtectionSpace(
                    proxyHost: host,
                    port: Int(port),
                    type: NSURLProtectionSpaceHTTPProxy,
                    realm: realm,
                    authenticationMethod: method,
                )
                : URLProtectionSpace(
                    host: host,
                    port: Int(port),
                    protocol: port == 443 ? "https" : "http",
                    realm: realm,
                    authenticationMethod: method,
                )
            let key = "\(host):\(port)/\(realm ?? "")"
            let failures = loginAttempts[key, default: 0]
            loginAttempts[key] = failures + 1
            let challenge = URLAuthenticationChallenge(
                protectionSpace: space,
                proposedCredential: nil,
                previousFailureCount: failures,
                failureResponse: nil,
                error: nil,
                sender: CEFChallengeSender(),
            )
            Task {
                let (disposition, credential) = await events.page(self, respondTo: challenge)
                done.call(disposition == .useCredential ? credential : nil)
            }
        }
    }

    /// An untrusted certificate: the app goes on only for one the user accepted (`CertificateExceptions`); otherwise
    /// the load fails with it, and the error shown can offer to accept it.
    nonisolated func browserCertificateError(
        _: Int32,
        url: String,
        chain: [Data],
        completion: @escaping (Bool) -> Void,
    ) {
        let done = Completion<Bool>(call: completion)
        MainActor.assumeIsolated {
            let host = URL(string: url)?.host() ?? ""
            guard let events, let trust = CEFServerTrust.make(chain: chain, host: host) else {
                done.call(false)
                return
            }
            refusedCertificate = (url, trust)
            let challenge = URLAuthenticationChallenge(
                protectionSpace: CEFServerTrustSpace(host: host, trust: trust),
                proposedCredential: nil,
                previousFailureCount: 0,
                failureResponse: nil,
                error: nil,
                sender: CEFChallengeSender(),
            )
            Task {
                let (disposition, _) = await events.page(self, respondTo: challenge)
                done.call(disposition == .useCredential)
            }
        }
    }

    nonisolated func browserRequestsCamera(
        _ camera: Bool,
        microphone: Bool,
        frame: MCEFFrameInfo,
        completion: @escaping (Bool) -> Void,
    ) {
        let done = Completion<Bool>(call: completion)
        MainActor.assumeIsolated {
            guard let events else {
                done.call(false)
                return
            }
            var kinds = Set<SitePermissionKind>()
            if camera {
                kinds.insert(.camera)
            }
            if microphone {
                kinds.insert(.microphone)
            }
            // The main page's origin, and the frame whose script asks.
            events.page(
                self,
                requestsMedia: kinds,
                origin: FrameOrigin(url: currentHistoryURL),
                from: PageFrame(frame),
            ) { done.call($0) }
        }
    }

    /// The frame of a dialog or a file chooser: CEF gives only its origin. The main frame when it is the displayed
    /// document's, otherwise a frame inside the page (never taken for the page itself).
    private func frame(ofOrigin origin: String?) -> PageFrame {
        let url = origin.flatMap(URL.init(string:))
        let frameOrigin = FrameOrigin(url: url)
        let isMain = frameOrigin == FrameOrigin(url: currentHistoryURL)
        return PageFrame(
            isMainFrame: isMain,
            origin: frameOrigin,
            url: isMain ? currentHistoryURL : nil,
            handle: CEFFrameHandle(identifier: ""),
        )
    }
}
