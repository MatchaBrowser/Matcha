import Foundation
import OSLog

/// Follows each download: file location, end, failure. The finished file carries the quarantine attribute.
extension DownloadManager: PageDownloadObserver {
    public func download(_ download: any PageDownload, destinationFor response: URLResponse, suggestedFilename: String) -> URL? {
        guard let item = item(for: download) else {
            return nil
        }
        guard let destination = reserveDestination(for: item, suggestedFilename: suggestedFilename, response: response) else {
            Logger.downloads.error("Downloads folder not found: download dropped")
            stopTracking(item)
            item.markFailed(reason: String(localized: "The Downloads folder is not available.", bundle: .module))
            saveList()
            return nil
        }
        return destination
    }

    public func downloadDidFinish(_ download: any PageDownload) {
        guard let item = item(for: download) else {
            return
        }
        stopTracking(item)
        releaseReservation(of: item)
        guard let destination = item.destinationURL else {
            item.markFailed(reason: nil)
            saveList()
            return
        }
        // Before the list offers to open the file.
        finishFile(item, destination)
        let size = try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
        item.markFinished(size: size.map(Int64.init))
        recordFinish(in: item.scope)
        saveList()
        Logger.downloads.info("Download finished (\(Self.origin(of: item), privacy: .private))")
    }

    public func download(_ download: any PageDownload, didFailWith error: any Error) {
        guard let item = item(for: download) else {
            return
        }
        stopTracking(item)
        if (error as? URLError)?.code == .cancelled {
            item.markCancelled()
            Logger.downloads.info("Download interrupted (\(Self.origin(of: item), privacy: .private))")
        } else {
            item.markFailed(reason: error.localizedDescription)
            Logger.downloads.error(
                "Download failed (\(Self.origin(of: item), privacy: .private)): \(error.logSummary, privacy: .public)",
            )
        }
        discardPartialFile(of: item)
        saveList()
    }
}
