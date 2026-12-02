import AppKit
import CEFBridge
import Foundation
import MatchaCore
import Security

/// A page of CEF: a browser in its own view (`view`), owned by its tab (tasks 15.2 and 15.3). Its events (15.4) and
/// the app's scripts (15.5) come next.
@MainActor
final class CEFPage: NSObject, BrowserPage {
    let configuration: CEFPageConfiguration
    let scriptRecipients = PageScriptRecipients()
    /// The page as the window shows it.
    let view: MCEFBrowserView
    var url: URL?
    var title: String?
    var isLoading = false
    var estimatedProgress = 0.0
    var canGoBack = false
    var canGoForward = false
    var hasOnlySecureContent = false
    var serverTrust: SecTrust?
    /// Address of the displayed document: set when one commits, never by a load in progress.
    var currentHistoryURL: URL?
    var isCapturingMedia = false
    private(set) weak var events: (any BrowserPageEvents)?
    weak var translationHost: (any PageTranslationHosting)?
    private var observers: [UUID: @MainActor @Sendable (BrowserPageProperty) -> Void] = [:]
    /// Downloads started by this page, by CEF's identifier.
    var downloads: [UInt32: CEFDownload] = [:]
    /// The certificate of the last address refused for it, for the error shown next (`browserLoadFailed`).
    var refusedCertificate: (url: String, trust: SecTrust)?
    /// Logins asked per server and realm, since the last document: the count of failures before.
    var loginAttempts: [String: Int] = [:]

    init(configuration: CEFPageConfiguration) {
        self.configuration = configuration
        // A window the page asked for: CEF makes its browser in this view (`browserViewForWindow`).
        view = configuration.makesWindow ? MCEFBrowserView.popup() : MCEFBrowserView(frame: .zero)
        super.init()
        view.delegate = self
        view.events = self
    }

    isolated deinit {
        view.close()
    }

    // MARK: State

    func observeState(_ handler: @escaping @MainActor @Sendable (BrowserPageProperty) -> Void) -> AnyObject {
        let id = UUID()
        observers[id] = handler
        BrowserPageProperty.allCases.forEach(handler)
        return CEFObservation { [weak self] in self?.observers[id] = nil }
    }

    func notify(_ properties: BrowserPageProperty...) {
        for property in properties {
            observers.values.forEach { $0(property) }
        }
    }

    var pageConfiguration: any BrowserPageConfiguration {
        configuration
    }

    func attach(_ events: (any BrowserPageEvents)?) {
        self.events = events
    }

    var pageScripts: any PageScriptInstalling {
        configuration.scripts
    }

    func handlesScheme(_ scheme: String) -> Bool {
        ["http", "https", "file", "about", "data", "blob"].contains(scheme)
    }

    // MARK: Navigation

    func loadAddress(_ url: URL) {
        view.loadURL(url.absoluteString)
    }

    func loadFile(_ url: URL, readAccess _: URL) {
        view.loadURL(url.absoluteString)
    }

    func navigateBack() {
        view.goBack()
    }

    func navigateForward() {
        view.goForward()
    }

    func reloadPage() -> Bool {
        guard url != nil else {
            return false
        }
        view.reload()
        return true
    }

    func reloadPageFromOrigin() {
        view.reloadIgnoringCache()
    }

    func stopLoading() {
        view.stopLoading()
    }

    // MARK: Zoom

    var zoom: Double {
        get { view.zoomFactor }
        set { view.zoomFactor = newValue }
    }
}

/// Keeps a page's observer while it is held.
@MainActor
private final class CEFObservation {
    let stop: @MainActor () -> Void

    init(stop: @escaping @MainActor () -> Void) {
        self.stop = stop
    }

    isolated deinit {
        stop()
    }
}
