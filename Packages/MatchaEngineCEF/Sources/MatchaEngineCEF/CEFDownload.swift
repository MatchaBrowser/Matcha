import CEFBridge
import Foundation
import MatchaCore

/// A download of a CEF page, followed by the downloads list (`DownloadManager`).
@MainActor
final class CEFDownload: PageDownload {
    let identifier: UInt32
    let originalRequest: URLRequest?
    let progress = Progress(totalUnitCount: -1)
    private weak var view: MCEFBrowserView?
    private weak var observer: (any PageDownloadObserver)?
    private var hasEnded = false

    init(_ item: MCEFDownloadItem, view: MCEFBrowserView) {
        identifier = item.identifier
        originalRequest = URL(string: item.url).map { URLRequest(url: $0) }
        self.view = view
    }

    func report(to observer: any PageDownloadObserver) {
        self.observer = observer
    }

    func cancelDownload(then completion: @escaping @MainActor @Sendable () -> Void) {
        view?.cancelDownload(identifier)
        completion()
    }

    /// Where to write it, as the downloads list chooses; nil cancels it.
    func destination(for item: MCEFDownloadItem) -> URL? {
        guard let observer, let url = URL(string: item.url) else {
            return nil
        }
        let response = URLResponse(url: url, mimeType: item.mimeType, expectedContentLength: Int(item.totalBytes), textEncodingName: nil)
        return observer.download(self, destinationFor: response, suggestedFilename: item.suggestedName)
    }

    func update(_ item: MCEFDownloadItem) {
        guard !hasEnded else {
            return
        }
        progress.totalUnitCount = item.totalBytes
        progress.completedUnitCount = item.receivedBytes
        if item.isComplete {
            hasEnded = true
            observer?.downloadDidFinish(self)
        } else if item.isCanceled || item.isInterrupted {
            hasEnded = true
            let error = item.isCanceled ? URLError(.cancelled) : URLError(.networkConnectionLost)
            observer?.download(self, didFailWith: error)
        }
    }
}

/// Downloads of a CEF page (task 15.4): the response turned into a download is decided by the page's events (consent
/// of a download without a click), then handed to the downloads list, which says where to write it.
extension CEFPage {
    nonisolated func browserDownloadWillStart(
        _ item: MCEFDownloadItem,
        approved: Bool,
        completion: @escaping (String?) -> Void,
    ) {
        nonisolated(unsafe) let completion = completion
        MainActor.assumeIsolated {
            guard let events, let url = URL(string: item.url) else {
                completion(nil)
                return
            }
            let start = { [weak self] in
                guard let self else {
                    completion(nil)
                    return
                }
                let download = CEFDownload(item, view: view)
                downloads[item.identifier] = download
                events.page(self, didStart: download)
                completion(download.destination(for: item)?.path)
            }
            guard !approved else {
                start()
                return
            }
            let response = URLResponse(
                url: url,
                mimeType: item.mimeType,
                expectedContentLength: Int(item.totalBytes),
                textEncodingName: nil,
            )
            let decision = PageNavigationResponse(response: response, canShowMIMEType: false, isForMainFrame: true)
            events.page(self, decidePolicyFor: decision) { $0 == .download ? start() : completion(nil) }
        }
    }

    nonisolated func browserDownloadDidUpdate(_ item: MCEFDownloadItem) {
        MainActor.assumeIsolated {
            downloads[item.identifier]?.update(item)
            if item.isComplete || item.isCanceled || item.isInterrupted {
                downloads[item.identifier] = nil
            }
        }
    }
}
