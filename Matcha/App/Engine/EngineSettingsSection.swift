import MatchaCore
import SwiftUI

/// Settings > Advanced: the engine of the pages (`EngineChoice`), and the relaunch that applies it.
struct EngineSettingsSection: View {
    /// The engine the app is running with.
    let running: EngineChoice
    let relaunch: AppRelaunch
    @AppStorage(EngineChoice.key) private var choice = EngineChoice.current()

    var body: some View {
        Section {
            Picker(selection: $choice) {
                ForEach(EngineChoice.allCases) { engine in
                    Text(verbatim: engine.name).tag(engine)
                }
            } label: {
                Text("Browser engine", comment: "Settings > Advanced: which engine shows the pages, WebKit or Chromium")
            }
            .accessibilityIdentifier("browserEnginePicker")
            if choice != running {
                LabeledContent {
                    Button { relaunch.relaunch() } label: {
                        Text("Relaunch Now", comment: "Settings > Advanced: quits Matcha and opens it again with the chosen engine")
                    }
                    .accessibilityIdentifier("relaunchButton")
                } label: {
                    Text(
                        "Matcha will use \(choice.name) the next time it opens.",
                        comment: "Settings > Advanced: the engine was changed; %@ is WebKit or Chromium",
                    )
                }
            }
        } footer: {
            Text(
                """
                Your tabs, Spaces, history, notes and vault stay the same. Each engine keeps its own cookies: \
                you may need to sign in to websites again. Extensions and printing work with WebKit only.
                """,
                comment: "Settings > Advanced: note under the choice of the browser engine",
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
