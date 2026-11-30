import MatchaCore
import MatchaMac
import ObjectiveC
import WebKit

/// A download of WebKit, as the downloads list follows it.
extension WKDownload: PageDownload {
    public func report(to observer: any PageDownloadObserver) {
        let bridge = WebKitDownloadBridge(observer: observer)
        // WebKit keeps its delegate weakly: the download keeps its bridge.
        objc_setAssociatedObject(self, &WebKitDownloadBridge.key, bridge, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        delegate = bridge
    }

    public func cancelDownload(then completion: @escaping @MainActor @Sendable () -> Void) {
        cancel { _ in completion() }
    }
}

/// Delegate of a `WKDownload`: file location, end, failure, handed to its observer.
public final class WebKitDownloadBridge: NSObject, WKDownloadDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0
    private weak var observer: (any PageDownloadObserver)?

    public init(observer: any PageDownloadObserver) {
        self.observer = observer
    }

    public func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping @MainActor @Sendable (URL?) -> Void,
    ) {
        completionHandler(observer?.download(download, destinationFor: response, suggestedFilename: suggestedFilename))
    }

    public func downloadDidFinish(_ download: WKDownload) {
        observer?.downloadDidFinish(download)
    }

    public func download(_ download: WKDownload, didFailWithError error: any Error, resumeData _: Data?) {
        observer?.download(download, didFailWith: error)
    }
}
