import Foundation

/// A download started by a page, handed to the downloads list (`DownloadManager`).
public protocol PageDownload: AnyObject {
    /// The request of the file; its `Referer` names the page that asked for it.
    var originalRequest: URLRequest? { get }
    /// Bytes received and expected.
    var progress: Progress { get }
    /// Hands what happens to the download (destination, end, failure) to `observer`, kept weakly.
    func report(to observer: any PageDownloadObserver)
    /// Stops it; `completion` once the engine has stopped writing.
    func cancelDownload(then completion: @escaping @MainActor @Sendable () -> Void)
}

public extension PageDownload {
    /// Stops it: no one takes it.
    func cancelDownload() {
        cancelDownload {}
    }
}

/// Who follows a download (`DownloadManager`).
public protocol PageDownloadObserver: AnyObject {
    /// Where to write the file; nil fails the download.
    func download(_ download: any PageDownload, destinationFor response: URLResponse, suggestedFilename: String) -> URL?
    func downloadDidFinish(_ download: any PageDownload)
    func download(_ download: any PageDownload, didFailWith error: any Error)
}
