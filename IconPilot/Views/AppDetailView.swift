import SwiftUI

struct AppDetailView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    private let columns = [
        GridItem(.adaptive(minimum: 112, maximum: 140), spacing: 16),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                gallery
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(PageBackground())
        .navigationTitle(app.name)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 18) {
            Image(nsImage: library.displayIcon(for: app, size: 96))
                .resizable()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                .id(library.iconOverrides[app.path.path] != nil)

            VStack(alignment: .leading, spacing: 8) {
                Text(app.name)
                    .font(.largeTitle.weight(.semibold))
                if let bundleID = app.bundleIdentifier {
                    Text(bundleID)
                        .font(.callout.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                HStack(spacing: 8) {
                    if app.isCustomized {
                        Button("Restore Original") {
                            library.restoreOriginal(for: app)
                        }
                    }
                    Button("Import…") {
                        library.showImporter = true
                    }
                    Button {
                        library.loadIcons(for: app)
                    } label: {
                        Label("Search Again", systemImage: "magnifyingglass")
                    }
                    .disabled(!library.hasAPIKey || library.isSearchingIcons)
                }
                .controlSize(.large)

                if let status = library.statusMessage {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var gallery: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Replacement icons")
                .font(.title2.weight(.semibold))

            if !library.hasAPIKey {
                APIKeyCallout()
            } else if library.isSearchingIcons {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Searching macosicons.com…")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 40)
                .frame(maxWidth: .infinity)
            } else if library.remoteIcons.isEmpty {
                ContentUnavailableView(
                    "No icons found",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("Try importing your own .icns/.png, or search again after tweaking the app name.")
                )
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(library.remoteIcons) { icon in
                        RemoteIconCell(icon: icon) {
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
    let onApply: () -> Void

    @State private var preview: NSImage?
    @State private var hovering = false

    var body: some View {
        Button(action: onApply) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.quaternary.opacity(0.35))
                        .frame(width: 96, height: 96)

                    if let preview {
                        Image(nsImage: preview)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .overlay {
                    if hovering {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.accentColor, lineWidth: 2)
                    }
                }

                Text(icon.credit ?? icon.appName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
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
        VStack(alignment: .leading, spacing: 10) {
            Text("Connect macosicons.com")
                .font(.headline)
            Text("IconPilot searches thousands of community icons via the macOSicons API. Create a free API key, then paste it in Settings.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Link("Get API key", destination: URL(string: "https://macosicons.com/developers")!)
                Text("·")
                    .foregroundStyle(.secondary)
                Text("IconPilot › Settings")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct PageBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(nsColor: .windowBackgroundColor),
                Color(nsColor: .controlBackgroundColor).opacity(0.55),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}
