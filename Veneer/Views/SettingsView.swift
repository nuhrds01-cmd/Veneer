import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    @State private var apiKeyDraft = ""
    @State private var showFolderPicker = false

    var body: some View {
        Form {
            Section {
                SecureField("API key", text: $apiKeyDraft)
                    .textFieldStyle(.roundedBorder)
                Text("Get a free key at macosicons.com/developers. Keys stay on this Mac and are sent only to the macOSicons API.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Save API Key") {
                    library.saveAPIKey(apiKeyDraft)
                }
                .disabled(apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } header: {
                Text("macOSicons API")
            }

            Section {
                Toggle(
                    "Auto re-apply after app updates",
                    isOn: Binding(
                        get: { library.store.autoReapplyEnabled },
                        set: { library.setAutoReapplyEnabled($0) }
                    )
                )
                Text("When Veneer notices a saved icon was cleared (common after updates), it restores it automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if library.pendingCount > 0 {
                    Text("\(library.pendingCount) app\(library.pendingCount == 1 ? "" : "s") waiting to restore.")
                        .font(.caption)
                        .foregroundStyle(Theme.accentBlue)
                    Button("Apply Pending Now") {
                        library.reapplyPendingCustomizations()
                    }
                    .disabled(library.isApplying)
                }
            } header: {
                Text("Watch & restore")
            }
            .id(library.storeRevision)

            Section {
                ForEach(library.store.profiles) { profile in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                            Text("\(profile.items.count) icon\(profile.items.count == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Apply") {
                            library.applyProfile(profile)
                        }
                        .disabled(library.isApplying)
                        Button("Delete", role: .destructive) {
                            library.deleteProfile(profile)
                        }
                    }
                }
                if library.store.profiles.isEmpty {
                    Text("Save a profile from the toolbar to switch Dock finishes later.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Save Current as Profile…") {
                    library.beginSaveProfile()
                }
                .disabled(library.store.items.isEmpty)
            } header: {
                Text("Profiles")
            }
            .id("profiles-\(library.storeRevision)")

            Section {
                ForEach(library.store.extraSearchFolders, id: \.path) { folder in
                    HStack {
                        Text(folder.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Remove", role: .destructive) {
                            library.removeSearchFolder(folder)
                        }
                    }
                }
                .id(library.storeRevision)
                Button("Add Folder…") {
                    showFolderPicker = true
                }
                Text("Default folders: /Applications, ~/Applications, and /System/Applications.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Search folders")
            }

            Section {
                Text("Veneer writes Finder icon data onto app bundles. Add this build to Full Disk Access, then quit and reopen Veneer.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Open Full Disk Access Settings") {
                    IconApplier.openFullDiskAccessSettings()
                }
            } header: {
                Text("Permissions")
            }

            Section {
                Text("Icons come from macosicons.com and remain credited to their creators. Don’t embed a shared API key or resell the icon library.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Attribution")
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("Settings")
        .onAppear {
            apiKeyDraft = library.store.apiKey
        }
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                library.addSearchFolder(url)
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
        }
    }
}
