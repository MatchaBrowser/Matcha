import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// Settings > Privacy: credits of the blocklists (task 6.2), folded: name, license and
/// site of each list.
struct BlocklistCreditsSection: View {
    let service: ContentBlockerService

    var body: some View {
        Section {
            DisclosureGroup {
                PrivacySiteList(
                    items: service.installedLists,
                    empty: Text(
                        "The authors and licenses of the blocklists appear here.",
                        comment: "Settings > Privacy: placeholder of the blocklist credits when no list is installed",
                    ),
                    rowHeight: PrivacySiteListLayout.tallRowHeight,
                ) { row($0.entry) }
            } label: {
                Text("Blocklist Credits", comment: "Settings > Privacy: section crediting the authors and licenses of the blocklists")
            }
            .accessibilityIdentifier("blocklistCreditsDisclosure")
        }
    }

    private func row(_ entry: BlocklistEntry) -> some View {
        LabeledContent {
            if let url = entry.homepageURL {
                Link(destination: url) {
                    Text(verbatim: url.host() ?? url.absoluteString)
                }
            }
        } label: {
            Text(verbatim: entry.name)
            if let license = entry.license {
                Text(verbatim: license)
            }
        }
        .accessibilityIdentifier("blocklistCreditRow")
    }
}
