import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// Settings > Advanced: the engine of the pages, then web developer tools (`WebInspection`), like Safari's “Show features
/// for web developers”.
struct AdvancedSettingsView: View {
    /// The engine has a Web Inspector.
    let hasInspector: Bool
    let runningEngine: EngineChoice
    let relaunch: AppRelaunch
    @AppStorage(BrowserSettings.Key.showsDeveloperTools) private var showsDeveloperTools = BrowserSettings.showsDeveloperTools

    var body: some View {
        Form {
            if EngineChoice.isChromiumIncluded {
                EngineSettingsSection(running: runningEngine, relaunch: relaunch)
            }
            if hasInspector {
                inspectorSection
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var inspectorSection: some View {
        Section {
            Toggle("Show features for web developers", isOn: $showsDeveloperTools)
                .accessibilityIdentifier("developerToolsToggle")
                .onChange(of: showsDeveloperTools) {
                    NotificationCenter.default.post(name: WebInspection.didChange, object: nil)
                }
        } footer: {
            Text(footer)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var footer: LocalizedStringKey {
        WebInspection.offersInAppInspector
            ? """
            Adds Inspect Element to the menu of pages: the Web Inspector opens in Matcha. \
            Pages and extensions can also be inspected from the Develop menu of Safari.
            """
            : "Pages and extensions can be inspected from the Develop menu of Safari."
    }
}
