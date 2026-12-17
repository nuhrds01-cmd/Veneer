import SwiftUI

struct AppDetailView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    @State private var query = ""
    @State private var filter = ""
    @State private var popular = false
    @State private var tone = "All colors"
    @State private var tones: [String: Set<String>] = [:]
    @State private var analyzing = false

    private var results: [RemoteIcon] {
        let matches = library.remoteIcons.filter { icon in
            guard tone == "All colors" || tones[icon.id]?.contains(tone) == true else { return false }
            return filter.isEmpty || [icon.appName, icon.credit ?? "", icon.category ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(filter) }
        }
        return popular ? matches.sorted { ($0.downloads ?? 0) > ($1.downloads ?? 0) } : matches
    }

    private let columns = [
        GridItem(.adaptive(minimum: 118, maximum: 148), spacing: 14),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if app.requiresLauncher {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Protected system app", systemImage: "lock.fill").font(.headline)
                        Text("Choosing an icon creates or updates a launcher in ~/Applications/Veneer Launchers. Drag it from Finder to your Dock. The original app may appear separately while running.")
                            .fixedSize(horizontal: false, vertical: true)
                        if SystemLauncher.exists(for: app.path) {
                            Button("Show in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([SystemLauncher.url(for: app.path)])
                            }
                        }
                    }.padding(14).frame(maxWidth: .infinity, alignment: .leading).macPanel(cornerRadius: 14)
                }
                DockPreview(app: app)
                gallery
            }
            .padding(Theme.contentInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.contentBackground)
        .navigationTitle(app.name)
        .task(id: library.remoteIcons) {
            tones = [:]
            analyzing = true
            for icon in library.remoteIcons {
                let image = await ImageCache.shared.image(for: icon.previewURL ?? icon.downloadURL)
                guard !Task.isCancelled else { return }
                if let image { tones[icon.id] = Self.classify(image) }
            }
            analyzing = false
        }
    }

    // Ignore transparent padding when estimating brightness and dominant hue.
    private static func classify(_ image: NSImage) -> Set<String> {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 12, pixelsHigh: 12,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return [] }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        image.draw(in: NSRect(x: 0, y: 0, width: 12, height: 12), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        var counts: [String: Int] = [:]
        var brightness: CGFloat = 0
        var total = 0
        for y in 0..<12 {
            for x in 0..<12 {
                guard let c = bitmap.colorAt(x: x, y: y), c.alphaComponent > 0.5 else { continue }
                total += 1
                brightness += c.brightnessComponent
                guard c.saturationComponent > 0.22, c.brightnessComponent > 0.15 else { continue }
                let hue = c.hueComponent
                let name = hue < 0.17 || hue > 0.94 ? "Warm" : hue < 0.47 ? "Green" : hue < 0.71 ? "Blue" : "Purple"
                counts[name, default: 0] += 1
            }
        }
        guard total > 0 else { return [] }
        var tags: Set<String> = [brightness / CGFloat(total) < 0.55 ? "Dark" : "Light"]
        if let dominant = counts.max(by: { $0.value < $1.value }), dominant.value * 6 >= total {
            tags.insert(dominant.key)
        } else {
            tags.insert("Neutral")
        }
        return tags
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
                    Label(app.requiresLauncher ? "Launcher missing or reset" : "Icon cleared by an update — re-apply to restore", systemImage: "exclamationmark.triangle.fill")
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
                        Button(app.requiresLauncher ? "Remove Launcher" : "Restore Original") {
                            library.restoreOriginal(for: app)
                        }
                        .buttonStyle(.bordered)
                    }

                    Button("Import…") {
                        library.showImporter = true
                    }
                    .buttonStyle(.bordered)

                    Button {
                        search()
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
                    Text(library.previewMode ? "Click to preview" : "Click to apply")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            if library.hasAPIKey {
                HStack {
                    TextField("Search icons for " + app.name, text: $query)
                        .onSubmit(search)
                    Button("Search", action: search)
                    Button("Reset") {
                        query = ""
                        popular = false
                        search()
                    }
                }
                HStack {
                    TextField("Filter by creator, name or category", text: $filter)
                    Picker("Color", selection: $tone) {
                        ForEach(["All colors", "Dark", "Light", "Neutral", "Warm", "Green", "Blue", "Purple"], id: \.self) {
                            Text($0)
                        }
                    }.labelsHidden().frame(width: 110)
                    Picker("Order", selection: $popular) {
                        Text("Best match").tag(false)
                        Text("Most downloaded").tag(true)
                    }.labelsHidden().frame(width: 165)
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
                    ForEach(results) { icon in
                        RemoteIconCell(
                            icon: icon,
                            confidence: library.matchConfidence(for: icon, app: app)
                        ) {
                            library.choose(icon, for: [app])
                        }
                        .disabled(library.isApplying)
                        .contextMenu {
                            if let creator = icon.credit {
                                Button("More by " + creator) { filter = creator }
                            }
                            if let color = tones[icon.id]?.first(where: { $0 != "Dark" && $0 != "Light" }) {
                                Button("Similar colors · " + color) { tone = color }
                            }
                            Button("Search for " + icon.appName) {
                                query = icon.appName
                                search()
                            }
                        }
                    }
                }
                if analyzing && tone != "All colors" {
                    ProgressView("Checking colors…").controlSize(.small)
                } else if results.isEmpty {
                    Button("No matches · Clear filters") {
                        filter = ""
                        tone = "All colors"
                    }
                }
            }
        }
    }

    private func search() {
        filter = ""
        tone = "All colors"
        library.loadIcons(for: app, force: true, searchTerm: query)
    }

}

struct DockPreview: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle("Dock preview", isOn: $library.previewMode)
                    .toggleStyle(.switch)
                    .disabled(!library.staged.isEmpty)
                    .help("Apply or discard staged icons before leaving preview mode")
                Spacer()
                if !library.staged.isEmpty {
                    Toggle("Before", isOn: $library.comparingOriginals).toggleStyle(.button)
                    Button("Discard") { library.staged.removeAll() }
                    Button("Apply (\(library.staged.count))") { library.applyPreview() }
                        .buttonStyle(.borderedProminent)
                }
            }
            if library.previewMode || !library.staged.isEmpty {
                ScrollViewReader { reader in
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(library.previewApps(including: app)) { item in
                                DockTile(app: item, choice: library.staged[item.id], before: library.comparingOriginals)
                                    .id(item.id)
                            }
                        }.padding(10)
                    }
                    .macPanel(cornerRadius: 18)
                    .onChange(of: app.id, initial: true) { _, id in reader.scrollTo(id, anchor: .center) }
                }
                Text("Pinned apps in Dock order. Unpinned picks appear at the end. Click a staged tile to remove it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.disabled(library.isApplying)
    }
}

private struct DockTile: View {
    @EnvironmentObject var library: AppLibraryViewModel
    let app: InstalledApp
    let choice: RemoteIcon?
    let before: Bool
    @State private var image: NSImage?
    @State private var unavailable = false

    var body: some View {
        Button { library.staged[app.id] = nil } label: {
            Group {
                if before || choice == nil {
                    Image(nsImage: library.displayIcon(for: app)).resizable()
                } else if let image {
                    Image(nsImage: image).resizable()
                } else if unavailable {
                    Image(systemName: "photo.badge.exclamationmark")
                } else { ProgressView().controlSize(.small) }
            }
            .frame(width: 52, height: 52)
            .overlay {
                if choice != nil {
                    RoundedRectangle(cornerRadius: 12).stroke(Theme.accentBlue, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .help(app.name)
        .task(id: choice) {
            image = nil
            unavailable = false
            guard let choice else { return }
            let loaded = await ImageCache.shared.image(for: choice.previewURL ?? choice.downloadURL)
            guard !Task.isCancelled else { return }
            image = loaded
            unavailable = loaded == nil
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
            preview = await ImageCache.shared.image(for: icon.previewURL ?? icon.downloadURL)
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
