import Foundation

/// A request, read once for all the filters.
nonisolated struct FilterRequest {
    let url: String
    /// Lowercased.
    let address: [UInt8]
    /// Where the host is in `address`.
    let host: Range<Int>
    let hostName: FilterHosts.Host
    let documentHost: FilterHosts.Host
    let isThirdParty: Bool
    let kind: ContentRequest.Kind

    init(_ request: ContentRequest) {
        let document = URL(string: request.documentURL)
        let site = document.flatMap(SiteDomain.site(of:))
        url = request.url
        address = request.url.utf8.map(FilterPattern.lowercased)
        host = Self.host(in: address)
        hostName = FilterHosts.Host(String(bytes: address[host], encoding: .utf8) ?? "")
        documentHost = FilterHosts.Host(document?.host()?.lowercased() ?? "")
        isThirdParty = site == nil || URL(string: request.url).flatMap(SiteDomain.site(of:)) != site
        kind = request.kind
    }

    private static func host(in address: [UInt8]) -> Range<Int> {
        guard let colon = address.firstIndex(of: UInt8(ascii: ":")), address[colon...].starts(with: "://".utf8) else {
            return 0 ..< 0
        }
        let end = address[(colon + 3)...].firstIndex { "/?#".utf8.contains($0) } ?? address.count
        let start = address[colon + 3 ..< end].lastIndex(of: UInt8(ascii: "@")).map { $0 + 1 } ?? colon + 3
        return start ..< (address[start ..< end].firstIndex(of: UInt8(ascii: ":")) ?? end)
    }
}
