import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    @State private var apiKeyDraft = ""
    @State private var showFolderPicker = false

    var body: some View {
        Form {
            Section("macOSicons API") {
                SecureField("API key", text: $apiKeyDraft)
                    .textFieldStyle(.roundedBorder)
                Text("Get a free key at macosicons.com/developers. Keys stay on this Mac and are sent only to the macOSicons API.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Save API Key") {
                    library.saveAPIKey(apiKeyDraft)
                }
                .disabled(apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Section("Search folders") {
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
                Text("By default IconPilot scans /Applications, ~/Applications, and /System/Applications.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Permissions") {
                Text("IconPilot must write Finder icon data onto apps in /Applications. Add the IconPilot build you’re running from Xcode to Full Disk Access, then quit and reopen IconPilot.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Open Full Disk Access Settings") {
                    IconApplier.openFullDiskAccessSettings()
                }
            }

            Section("Attribution") {
                Text("Icons come from macosicons.com and remain credited to their creators. Commercial redistribution of the icon library is not allowed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
