import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    @State private var apiKeyDraft = ""
    @State private var showFolderPicker = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ForEach(VeneerAppIcon.allCases) { icon in
                        AppIconOptionCard(
                            icon: icon,
                            isSelected: library.store.selectedAppIcon == icon
                        ) {
                            library.setAppIcon(icon)
                        }
                    }
                }
                .padding(.vertical, 4)
                Text("Updates Veneer’s Dock icon immediately. When running from a writable app bundle, its Finder icon updates too.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("App icon")
            }
            .id("appicon-\(library.storeRevision)")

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
                Button("Export Backup…") {
                    library.exportBackup()
                }
                .disabled(library.store.items.isEmpty && library.store.profiles.isEmpty)
                Button("Import Backup…") {
                    library.showBackupImporter = true
                }
                Text("Zip includes customizations, profiles, favorites, and local icon files for migrating to another Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Backup")
            }

            Section {
                if let summary = library.lastHistorySummary {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Apply or restore an icon to build undo history.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Undo Last Change") {
                    library.undoLastChange()
                }
                .disabled(!library.canUndo || library.isApplying)
                Button("Clear History", role: .destructive) {
                    library.clearUndoHistory()
                }
                .disabled(!library.canUndo)
            } header: {
                Text("Undo")
            }
            .id("history-\(library.storeRevision)")

            Section {
                let bare = library.dockAppsNeedingRefinish.count
                Text(bare == 0
                      ? "Every Dock app already has a Veneer finish (or the Dock is empty)."
                      : "\(bare) Dock app\(bare == 1 ? "" : "s") still use factory icons.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(bare == 0 ? "Show Dock Apps" : "Refinish Dock…") {
                    library.refinishDock()
                    library.openMainWindow()
                }
            } header: {
                Text("Dock sync")
            }
            .id("dock-\(library.storeRevision)")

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

private struct AppIconOptionCard: View {
    let icon: VeneerAppIcon
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let image = icon.loadNSImage() {
                            Image(nsImage: image)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                        } else {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Theme.panelFill)
                        }
                    }
                    .frame(width: 72, height: 72)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white, Theme.accentBlue)
                            .offset(x: 4, y: -4)
                    }
                }

                VStack(spacing: 2) {
                    Text(icon.title)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(icon.subtitle)
                        .font(.caption2)
                        .foregroundStyle(isSelected ? Theme.accentBlue : .secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Theme.accentBlue.opacity(0.12) : Theme.panelFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? Theme.accentBlue : Theme.hairline,
                        lineWidth: isSelected ? 1.5 : 0.75
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(icon.title) app icon\(isSelected ? ", selected" : "")")
    }
}
