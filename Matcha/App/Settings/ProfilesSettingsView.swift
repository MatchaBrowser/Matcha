import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// Profile settings: each one has its own cookies, logins and favorites, shared by its Spaces.
struct ProfilesSettingsView: View {
    @Environment(BrowserSession.self) private var session
    @Environment(MiniWindowManager.self) private var miniWindows: MiniWindowManager?
    @Environment(SyncService.self) private var sync
    @State private var profileToDelete: ProfileRecord?

    var body: some View {
        Form {
            Section {
                ForEach(session.profiles, id: \.id) { profile in
                    ProfileRow(profile: profile, session: session) { profileToDelete = profile }
                }
            } footer: {
                Text("Each profile has its own cookies, sign-ins, and Favorites, shared by its Spaces.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("New Profile") { session.addProfile(named: "") }
                .accessibilityIdentifier("newProfileButton")
        }
        .formStyle(.grouped)
        // The window takes the height of its content: no scroll bar.
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .confirmationDialog(
            "Delete the profile “\(profileToDelete?.name ?? "")”?",
            isPresented: Binding { profileToDelete != nil } set: {
                if !$0 {
                    profileToDelete = nil
                }
            },
        ) {
            Button("Delete", role: .destructive) {
                if let profile = profileToDelete {
                    // Its mini windows close first: their pages no longer use its data.
                    miniWindows?.closeWindows(ofProfile: profile.id)
                    Task { await session.deleteProfile(profile) }
                }
            }
        } message: {
            // With sync, the deletion reaches the other Macs, which erase the profile's website data too (SYNC.md § 2.3).
            if sync.isActive {
                Text("This profile, its cookies and sign-ins will be deleted on all your Macs.")
            } else {
                Text("Its Spaces, tabs, Favorites, cookies, and sign-ins will be deleted.")
            }
        }
    }
}

/// Row of a profile: editable name, number of Spaces, deletion.
private struct ProfileRow: View {
    let profile: ProfileRecord
    let session: BrowserSession
    let delete: () -> Void

    @State private var name = ""
    @FocusState private var isEditing: Bool

    var body: some View {
        let spaceCount = session.spaces(of: profile).count
        HStack {
            TextField("Profile name", text: $name)
                .labelsHidden()
                .focused($isEditing)
                .onSubmit(rename)
                .onChange(of: isEditing) { _, editing in
                    if !editing {
                        rename()
                    }
                }
                // A renaming received from another Mac shows, outside an edit (review SY31).
                .onChange(of: profile.name) { _, received in
                    if !isEditing {
                        name = received
                    }
                }
                .accessibilityIdentifier("profileNameField")
            Text("\(spaceCount) Spaces")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Delete Profile", systemImage: "trash", action: delete)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .disabled(session.profiles.count <= 1)
        }
        .onAppear { name = profile.name }
    }

    /// Only a name changed here: leaving the field without typing sends nothing to the other Macs.
    private func rename() {
        if name != profile.name {
            session.renameProfile(profile, to: name)
        }
    }
}
