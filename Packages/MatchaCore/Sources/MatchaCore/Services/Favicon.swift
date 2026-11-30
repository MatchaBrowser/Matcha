import CoreGraphics

/// A website's icon, with its look (to display it legibly on the sidebar).
@MainActor
public final class Favicon {
    public let image: CGImage
    public let tone: FaviconTone

    public init(image: CGImage, tone: FaviconTone) {
        self.image = image
        self.tone = tone
    }

    /// Icon decoded off the main thread (`FaviconDecoder`).
    public convenience init(decoded: DecodedFavicon) {
        self.init(image: decoded.image, tone: decoded.tone)
    }
}
