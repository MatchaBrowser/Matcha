import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// Footer of the sidebar: one icon per Space, and the account's circle, whose menu creates a Space. A click displays
/// the Space; on the displayed Space, it opens its editor (icon and theme). Context menu: rename, theme, icon, delete.
struct SpaceSwitcher: View {
    let model: WindowModel

    @State private var newName = ""

    var body: some View {
        if model.session.isPrivate {
            privateBadge
        } else {
            switcher
        }
    }

    /// Private window: no Spaces, a reminder that browsing is private.
    private var privateBadge: some View {
        Label("Private Browsing", systemImage: "eyeglasses")
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .accessibilityIdentifier("privateBadge")
    }

    private var switcher: some View {
        HStack(spacing: 2) {
            Spacer(minLength: 0)
            ForEach(model.session.spaces) { space in
                spaceButton(space)
            }
            Spacer(minLength: 0)
        }
        // The account's circle (task 7.9): its menu creates a Space and shows the state of sync.
        .overlay(alignment: .trailing) {
            AccountButton {
                withMotion(.easeInOut(duration: 0.3)) { model.newSpace() }
            }
        }
        .frame(height: 28)
        .alert("Rename Space", isPresented: Binding { model.renamedSpace != nil } set: {
            if !$0 {
                model.renamedSpace = nil
            }
        }) {
            TextField("Name", text: $newName)
            Button("Rename") {
                if let renamedSpace = model.renamedSpace {
                    model.session.renameSpace(renamedSpace, to: newName)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .modifier(SpaceDeletionAlert(model: model, space: Binding { model.deletedSpace } set: { model.deletedSpace = $0 }))
    }

    private func spaceButton(_ space: SpaceSession) -> some View {
        let isCurrent = space === model.space
        return Button {
            if isCurrent {
                model.editedSpaceID = space.id
            } else {
                withMotion(.easeInOut(duration: 0.3)) { model.select(space) }
            }
        } label: {
            SpaceIcon(space: space, isCurrent: isCurrent)
        }
        .buttonStyle(.plain)
        .help(model.session.profiles.count > 1 ? "\(space.record.name) — \(space.record.profile?.name ?? "")" : space.record.name)
        .accessibilityLabel("Space \(space.record.name)")
        .accessibilityValue(iconSummary(of: space))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("spaceButton")
        .contextMenu { menu(for: space) }
        .popover(isPresented: Binding { model.editedSpaceID == space.id } set: {
            if !$0, model.editedSpaceID == space.id {
                model.editedSpaceID = nil
            }
        }, arrowEdge: .top) {
            SpaceEditor(space: space) { model.editedSpaceID = nil }
        }
    }

    /// In Debug, the icon in its saved form (“symbol:star.fill”, “emoji:🌿”), for the UI tests.
    private func iconSummary(of space: SpaceSession) -> Text {
        #if DEBUG
            Text(verbatim: space.icon.storedValue ?? "")
        #else
            Text(verbatim: "")
        #endif
    }

    @ViewBuilder private func menu(for space: SpaceSession) -> some View {
        Button("Rename…") {
            newName = space.record.name
            model.renamedSpace = space
        }
        Button("Edit Theme…") { model.editSpace(space) }
        Button("Change Icon…") { model.editSpace(space) }
        Divider()
        Button("Delete Space") {
            if SpaceDeletionAlert.closingTabCount(of: space) > 0 {
                model.deletedSpace = space
            } else {
                withMotion(.easeInOut(duration: 0.3)) { model.deleteSpace(space) }
            }
        }
        .disabled(model.session.spaces.count <= 1)
    }
}
