import SwiftUI

struct AppDetailView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    private let columns = [
        GridItem(.adaptive(minimum: 118, maximum: 148), spacing: 14),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                Divider().opacity(0.35)
                gallery
            }
            .padding(Theme.contentInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.contentBackground)
        .navigationTitle(app.name)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 20) {
            Image(nsImage: library.displayIcon(for: app, size: 112))
                .resizable()
                .interpolation(.high)
                .frame(width: 112, height: 112)
                .clipShape(RoundedRectangle(cornerRadius: Theme.appIconCorner, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                .id(library.iconOverrides[app.path.path] != nil)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(app.name)
                        .font(.system(.largeTitle, design: .default, weight: .semibold))
                        .lineLimit(2)
                    Button {
                        library.toggleFavorite(for: app)
                    } label: {
                        Image(systemName: library.isFavorite(app) ? "star.fill" : "star")
                            .foregroundStyle(library.isFavorite(app) ? Color.yellow : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(library.isFavorite(app) ? "Remove favorite" : "Add favorite")
                }

                if let bundleID = app.bundleIdentifier {
                    Text(bundleID)
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                }

                if library.isPending(app) {
                    Label("Icon cleared by an update — re-apply to restore", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.accentBlue)
                }

                if library.needsDockRefinish(app) {
                    Label("On your Dock — still using the factory icon", systemImage: "dock.rectangle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.accentBlue)
                }

                HStack(spacing: 8) {
                    if library.isPending(app) {
                        Button("Re-apply Saved") {
                            library.reapplyCustomization(for: app)
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if app.isCustomized {
                        Button("Restore Original") {
                            library.restoreOriginal(for: app)
                        }
                        .buttonStyle(.bordered)
                    }

                    Button("Import…") {
                        library.showImporter = true
                    }
                    .buttonStyle(.bordered)

                    Button {
                        library.loadIcons(for: app, force: true)
                    } label: {
                        Label("Search Again", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!library.hasAPIKey || library.isSearchingIcons)

                    if library.canUndo {
                        Button {
                            library.undoLastChange()
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(.bordered)
                        .disabled(library.isApplying)
                    }
                }
                .controlSize(.regular)

                if let status = library.statusMessage {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var gallery: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Replacement icons")
                    .font(.title2.weight(.semibold))
                Spacer()
                if !library.remoteIcons.isEmpty {
                    Text("Click an icon to apply · ranked by name match")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            if !library.hasAPIKey {
                APIKeyCallout()
            } else if library.isSearchingIcons {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Searching macosicons.com…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else if library.remoteIcons.isEmpty {
                ContentUnavailableView(
                    "No icons found",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("Import your own .icns/.png, or try searching again.")
                )
                .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(library.remoteIcons) { icon in
                        RemoteIconCell(
                            icon: icon,
                            confidence: library.matchConfidence(for: icon, app: app)
                        ) {
                            library.applyRemoteIcon(icon, to: app)
                        }
                        .disabled(library.isApplying)
                    }
                }
            }
        }
    }
}

struct RemoteIconCell: View {
    let icon: RemoteIcon
    var confidence: Double = 0
    let onApply: () -> Void

    @State private var preview: NSImage?
    @State private var hovering = false

    private var confidenceLabel: String? {
        guard confidence >= 0.35 else { return nil }
        return "\(Int((confidence * 100).rounded()))% match"
    }

    var body: some View {
        Button(action: onApply) {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.iconCorner, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                        .frame(width: Theme.galleryIconSize, height: Theme.galleryIconSize)
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.iconCorner, style: .continuous)
                                .strokeBorder(
                                    hovering ? Theme.accentBlue.opacity(0.95) : Theme.hairline,
                                    lineWidth: hovering ? 2 : 0.5
                                )
                        }
                        .shadow(color: .black.opacity(hovering ? 0.35 : 0.18), radius: hovering ? 10 : 4, y: hovering ? 4 : 2)

                    if let preview {
                        Image(nsImage: preview)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: Theme.galleryIconSize - 16, height: Theme.galleryIconSize - 16)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.iconCorner - 4, style: .continuous))
                    } else {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .scaleEffect(hovering ? 1.04 : 1.0)
                .animation(.snappy(duration: 0.18), value: hovering)

                Text(icon.credit ?? icon.appName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: Theme.galleryIconSize + 8)

                if let confidenceLabel {
                    Text(confidenceLabel)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.accentBlue.opacity(0.9))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Apply \(icon.attribution)")
        .onHover { hovering = $0 }
        .task(id: icon.id) {
            preview = await ImageCache.shared.image(for: icon.previewURL)
        }
    }
}

struct APIKeyCallout: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Connect macosicons.com", systemImage: "key.fill")
                .font(.headline)
                .foregroundStyle(Theme.accentBlue)
            Text("Veneer searches thousands of community icons via the macOSicons API. Create a free API key, then paste it in Settings.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Link("Get API key", destination: URL(string: "https://macosicons.com/developers")!)
                Text("·")
                    .foregroundStyle(.tertiary)
                Text("Veneer › Settings…")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .macPanel(cornerRadius: 14)
    }
}
