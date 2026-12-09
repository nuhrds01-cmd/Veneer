import AppKit
import Combine
import Foundation
import SwiftUI

enum AppListFilter: String, CaseIterable, Identifiable {
    case all
    case dock
    case customized
    case hidden

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All Apps"
        case .dock: return "In Dock"
        case .customized: return "Customized"
        case .hidden: return "Hidden"
        }
    }
}

@MainActor
final class AppLibraryViewModel: ObservableObject {
    @Published var apps: [InstalledApp] = []
    @Published var selectedAppID: String?
    @Published var searchText = ""
    @Published var filter: AppListFilter = .all
    @Published var remoteIcons: [RemoteIcon] = []
    @Published var isScanning = false
    @Published var isSearchingIcons = false
    @Published var isApplying = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var showImporter = false
    @Published var showErrorAlert = false
    /// In-memory overrides so the UI updates immediately even when NSWorkspace caches.
    @Published var iconOverrides: [String: NSImage] = [:]
    /// Bumped whenever Settings-facing store data changes so the UI refreshes.
    @Published private(set) var storeRevision = 0

    let store = CustomizationStore()

    private var searchTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var iconSearchGeneration = 0
    private var lastIconQueryAppID: String?
    private var didInitialScan = false

    var selectedApp: InstalledApp? {
        guard let selectedAppID else { return nil }
        return apps.first { $0.id == selectedAppID }
    }

    func displayIcon(for app: InstalledApp, size: CGFloat = 64) -> NSImage {
        if let override = iconOverrides[app.path.path] {
            let copy = override.copy() as? NSImage ?? override
            copy.size = NSSize(width: size, height: size)
            return copy
        }
        return app.currentIcon(size: size)
    }

    var filteredApps: [InstalledApp] {
        apps.filter { app in
            switch filter {
            case .all:
                return !app.isHidden
            case .dock:
                return app.isInDock && !app.isHidden
            case .customized:
                return app.isCustomized && !app.isHidden
            case .hidden:
                return app.isHidden
            }
        }
        .filter { app in
            guard !searchText.isEmpty else { return true }
            return app.name.localizedCaseInsensitiveContains(searchText)
                || (app.bundleIdentifier?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }

    var hasAPIKey: Bool {
        !store.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Call from a view `.task` / `.onAppear` — never from `init`, so we don't
    /// publish during SwiftUI's StateObject setup.
    func startIfNeeded() {
        guard !didInitialScan else { return }
        didInitialScan = true
        refreshApps()
    }

    func refreshApps() {
        scanTask?.cancel()
        // Defer publishes off the current view-update turn.
        scanTask = Task { @MainActor in
            await Task.yield()
            isScanning = true

            let dock = DockReader.pinnedApps()
            let roots = AppScanner.defaultSearchRoots + store.extraSearchFolders
            let customizations = store.items
            let hidden = store.hiddenAppIDs

            let scanned = await Task.detached(priority: .userInitiated) {
                AppScanner.scan(
                    roots: roots,
                    dockBundleIDs: dock.bundleIDs,
                    dockPaths: dock.paths,
                    customizations: customizations,
                    hiddenIDs: hidden
                )
            }.value

            guard !Task.isCancelled else { return }

            await Task.yield()
            apps = scanned
            isScanning = false

            let previousID = selectedAppID
            if selectedAppID == nil {
                selectedAppID = scanned.first(where: { !$0.isHidden })?.id
            } else if let id = selectedAppID, !scanned.contains(where: { $0.id == id }) {
                selectedAppID = scanned.first(where: { !$0.isHidden })?.id
            }

            // Only load here when selection did not change (onChange would miss it).
            // When selection changes, AppListSidebar.onChange loads icons.
            if selectedAppID == previousID, let selected = selectedApp {
                loadIcons(for: selected, force: true)
            }
        }
    }

    /// Called from `onChange` after List updates selection — only loads icons,
    /// does not write `selectedAppID` again (that would re-enter the update).
    func selectAppID(_ id: String?) {
        Task { @MainActor in
            await Task.yield()
            if let id, let app = apps.first(where: { $0.id == id }) {
                loadIcons(for: app)
            } else {
                lastIconQueryAppID = nil
                remoteIcons = []
                isSearchingIcons = false
            }
        }
    }

    func loadIcons(for app: InstalledApp, force: Bool = false) {
        if !force, lastIconQueryAppID == app.id, isSearchingIcons || !remoteIcons.isEmpty {
            return
        }

        searchTask?.cancel()
        iconSearchGeneration += 1
        let generation = iconSearchGeneration
        lastIconQueryAppID = app.id
        let query = app.name
        let key = store.apiKey
        let keyed = !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        searchTask = Task { @MainActor in
            await Task.yield()
            remoteIcons = []
            guard keyed else {
                isSearchingIcons = false
                statusMessage = "Add a macosicons.com API key in Settings to browse replacements."
                return
            }

            isSearchingIcons = true
            statusMessage = nil

            do {
                let results = try await IconSearchService.shared.search(query: query, apiKey: key)
                guard !Task.isCancelled, generation == iconSearchGeneration else { return }
                await Task.yield()
                remoteIcons = results
                isSearchingIcons = false
                if results.isEmpty {
                    statusMessage = "No icons found for “\(query)” on macosicons.com."
                } else {
                    statusMessage = "\(results.count) icon\(results.count == 1 ? "" : "s") from macosicons.com"
                }
            } catch {
                guard !Task.isCancelled, generation == iconSearchGeneration else { return }
                await Task.yield()
                isSearchingIcons = false
                presentError(error.localizedDescription)
            }
        }
    }

    func applyRemoteIcon(_ icon: RemoteIcon, to app: InstalledApp) {
        guard let url = icon.downloadURL else {
            presentError("This icon has no downloadable file.")
            return
        }
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            statusMessage = "Downloading and applying icon…"
            do {
                let wasRunning = await quitIfRunning(app)
                let image = try await IconApplier.downloadImage(from: url)
                try IconApplier.apply(image: image, to: app.path)
                let customization = IconCustomization(
                    appPath: app.path.path,
                    bundleIdentifier: app.bundleIdentifier,
                    appName: app.name,
                    source: .remote,
                    appliedAt: Date(),
                    remoteIconID: icon.id,
                    credit: icon.credit,
                    localIconBookmark: nil
                )
                store.upsert(customization)
                markCustomized(appID: app.id, path: app.path.path, customized: true)
                iconOverrides[app.path.path] = image
                statusMessage = wasRunning
                    ? "Applied \(icon.attribution) to \(app.name). Leave \(app.name) quit and check the Dock."
                    : "Applied \(icon.attribution) to \(app.name). Check the Dock (it may flicker once)."
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
        }
    }

    func applyImportedIcon(fileURL: URL, to app: InstalledApp) {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            statusMessage = "Applying imported icon…"
            do {
                let wasRunning = await quitIfRunning(app)
                let accessed = fileURL.startAccessingSecurityScopedResource()
                defer {
                    if accessed { fileURL.stopAccessingSecurityScopedResource() }
                }
                let image = try IconApplier.loadImage(from: fileURL)
                try IconApplier.apply(image: image, to: app.path)
                let bookmark = try? IconApplier.makeSecurityBookmark(for: fileURL)
                let customization = IconCustomization(
                    appPath: app.path.path,
                    bundleIdentifier: app.bundleIdentifier,
                    appName: app.name,
                    source: .imported,
                    appliedAt: Date(),
                    remoteIconID: nil,
                    credit: nil,
                    localIconBookmark: bookmark
                )
                store.upsert(customization)
                markCustomized(appID: app.id, path: app.path.path, customized: true)
                iconOverrides[app.path.path] = image
                statusMessage = wasRunning
                    ? "Imported icon applied. Leave \(app.name) quit and check the Dock."
                    : "Imported icon applied to \(app.name). Check the Dock."
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
        }
    }

    func restoreOriginal(for app: InstalledApp) {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            statusMessage = "Restoring original icon…"
            do {
                _ = await quitIfRunning(app)
                try IconApplier.restoreDefault(for: app.path)
                store.remove(appPath: app.path.path)
                markCustomized(appID: app.id, path: app.path.path, customized: false)
                iconOverrides.removeValue(forKey: app.path.path)
                statusMessage = "Restored original icon for \(app.name)."
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
        }
    }

    @discardableResult
    private func quitIfRunning(_ app: InstalledApp) async -> Bool {
        guard let running = IconApplier.runningApp(matching: app) else { return false }
        statusMessage = "Quitting \(app.name) so the Dock can update…"
        // Ask politely — never force-quit (that can discard unsaved work).
        running.terminate()
        for _ in 0..<30 {
            if running.isTerminated { return true }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        if running.isTerminated { return true }
        statusMessage = "\(app.name) is still open. Quit it manually if the Dock icon does not update."
        return false
    }

    func reapplyAllCustomizations() {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            var restored = 0
            var failed = 0
            for item in store.items.values {
                do {
                    let image: NSImage
                    switch item.source {
                    case .imported:
                        guard let bookmark = item.localIconBookmark else {
                            failed += 1
                            continue
                        }
                        let url = try IconApplier.resolveBookmark(bookmark)
                        let accessed = url.startAccessingSecurityScopedResource()
                        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                        image = try IconApplier.loadImage(from: url)
                    case .remote:
                        guard hasAPIKey else {
                            failed += 1
                            continue
                        }
                        let hits = try await IconSearchService.shared.search(
                            query: item.appName,
                            limit: 40,
                            apiKey: store.apiKey
                        )
                        let match = hits.first { $0.id == item.remoteIconID } ?? hits.first
                        guard let match, let url = match.downloadURL else {
                            failed += 1
                            continue
                        }
                        image = try await IconApplier.downloadImage(from: url)
                    }
                    try IconApplier.apply(image: image, to: URL(fileURLWithPath: item.appPath))
                    restored += 1
                } catch {
                    failed += 1
                }
            }
            statusMessage = "Re-applied \(restored) icon\(restored == 1 ? "" : "s")\(failed > 0 ? " · \(failed) failed" : "")."
            isApplying = false
            refreshApps()
        }
    }

    func toggleHidden(for app: InstalledApp) {
        Task { @MainActor in
            await Task.yield()
            let next = !app.isHidden
            store.setHidden(app.id, hidden: next)
            if let index = apps.firstIndex(where: { $0.id == app.id }) {
                apps[index].isHidden = next
            }
            if next, selectedAppID == app.id {
                selectedAppID = filteredApps.first?.id
                if let selected = selectedApp {
                    loadIcons(for: selected)
                } else {
                    remoteIcons = []
                }
            }
        }
    }

    func saveAPIKey(_ key: String) {
        store.saveAPIKey(key)
        storeRevision += 1
        if let selected = selectedApp {
            loadIcons(for: selected)
        }
    }

    func addSearchFolder(_ url: URL) {
        store.addSearchFolder(url)
        storeRevision += 1
        refreshApps()
    }

    func removeSearchFolder(_ url: URL) {
        store.removeSearchFolder(url)
        storeRevision += 1
        refreshApps()
    }

    func presentError(_ message: String) {
        errorMessage = message
        showErrorAlert = true
    }

    func dismissError() {
        showErrorAlert = false
        errorMessage = nil
    }

    private func markCustomized(appID: String, path: String, customized: Bool) {
        if let index = apps.firstIndex(where: { $0.id == appID || $0.path.path == path }) {
            apps[index].isCustomized = customized
        }
    }
}
