import Foundation

/// A blocklist downloaded from its authors (task 6.1): none is shipped, so that each keeps its license and stays up to date.
public nonisolated struct FilterList: Hashable, Sendable {
    public let identifier: String
    public let name: String
    let address: String
    let license: String
    let homepage: String
    /// May rewrite the pages' scripts and data: uBlock Origin trusts its own lists only, too.
    var isTrusted: Bool {
        identifier.hasPrefix("ublock-")
    }

    /// The widest choice for every country: ads, trackers and malicious sites, and the sites they break.
    public static let all: [FilterList] = [
        easyList("easylist", "EasyList"),
        easyList("easyprivacy", "EasyPrivacy"),
        uBlock("filters", "uBlock filters"),
        uBlock("privacy", "uBlock filters – Privacy"),
        uBlock("badware", "uBlock filters – Badware risks"),
        uBlock("quick-fixes", "uBlock filters – Quick fixes"),
        uBlock("unbreak", "uBlock filters – Unbreak"),
        adGuard("2_without_easylist", "AdGuard Base"),
        adGuard("3", "AdGuard Tracking Protection"),
        adGuard("1", "AdGuard Russian"),
        adGuard("6", "AdGuard German"),
        adGuard("7", "AdGuard Japanese"),
        adGuard("8", "AdGuard Dutch"),
        adGuard("9", "AdGuard Spanish/Portuguese"),
        adGuard("13", "AdGuard Turkish"),
        adGuard("16", "AdGuard French"),
        adGuard("224", "AdGuard Chinese"),
    ]

    private static func easyList(_ name: String, _ title: String) -> FilterList {
        FilterList(
            identifier: name,
            name: title,
            address: "https://easylist.to/easylist/\(name).txt",
            license: "GPL 3.0, CC BY-SA 3.0",
            homepage: "https://easylist.to",
        )
    }

    private static func uBlock(_ name: String, _ title: String) -> FilterList {
        FilterList(
            identifier: "ublock-\(name)",
            name: title,
            address: "https://ublockorigin.github.io/uAssets/filters/\(name).min.txt",
            license: "GPL 3.0",
            homepage: "https://github.com/uBlockOrigin/uAssets",
        )
    }

    private static func adGuard(_ name: String, _ title: String) -> FilterList {
        FilterList(
            identifier: "adguard-\(name)",
            name: title,
            address: "https://filters.adtidy.org/extension/ublock/filters/\(name).txt",
            license: "GPL 3.0",
            homepage: "https://github.com/AdguardTeam/AdguardFilters",
        )
    }
}
