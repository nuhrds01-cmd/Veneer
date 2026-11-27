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
    /// In-memory overrides so the UI updates immediately even when NSWorkspace caches.
    @Published var iconOverrides: [String: NSImage] = [:]

    let store = CustomizationStore()

    private var searchTask: Task<Void, Never>?
    private var iconSearchGeneration = 0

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

    init() {
        refreshApps()
    }

    func refreshApps() {
        isScanning = true
        errorMessage = nil
        let dock = DockReader.pinnedApps()
        let roots = AppScanner.defaultSearchRoots + store.extraSearchFolders
        let customizations = store.items
        let hidden = store.hiddenAppIDs

        Task.detached(priority: .userInitiated) {
            let scanned = AppScanner.scan(
                roots: roots,
                dockBundleIDs: dock.bundleIDs,
                dockPaths: dock.paths,
                customizations: customizations,
                hiddenIDs: hidden
            )
            await MainActor.run {
                self.apps = scanned
                self.isScanning = false
                if self.selectedAppID == nil {
                    self.selectedAppID = scanned.first(where: { !$0.isHidden })?.id
                } else if let id = self.selectedAppID, !scanned.contains(where: { $0.id == id }) {
                    self.selectedAppID = scanned.first(where: { !$0.isHidden })?.id
                }
                // Let the next run-loop turn handle icon loading so SwiftUI
                // can finish applying the apps/selection publish first.
                let selectedID = self.selectedAppID
                Task { @MainActor in
                    guard let selectedID,
                          let selected = self.apps.first(where: { $0.id == selectedID }) else { return }
                    self.loadIcons(for: selected)
                }
            }
        }
    }

    func select(_ app: InstalledApp) {
        selectedAppID = app.id
        loadIcons(for: app)
    }

    func loadIcons(for app: InstalledApp) {
        searchTask?.cancel()
        iconSearchGeneration += 1
        let generation = iconSearchGeneration
        let query = app.name
        let key = store.apiKey
        let keyed = !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        // Hop off the current view-update turn before mutating @Published state.
        searchTask = Task { @MainActor in
            remoteIcons = []
            guard keyed else {
                isSearchingIcons = false
                statusMessage = "Add a macosicons.com API key in Settings to browse replacements."
                return
            }

            isSearchingIcons = true
            statusMessage = nil
            errorMessage = nil

            do {
                let results = try await IconSearchService.shared.search(query: query, apiKey: key)
                guard !Task.isCancelled, generation == iconSearchGeneration else { return }
                remoteIcons = results
                isSearchingIcons = false
                if results.isEmpty {
                    statusMessage = "No icons found for “\(query)” on macosicons.com."
                } else {
                    statusMessage = "\(results.count) icon\(results.count == 1 ? "" : "s") from macosicons.com"
                }
            } catch {
                guard !Task.isCancelled, generation == iconSearchGeneration else { return }
                isSearchingIcons = false
                errorMessage = error.localizedDescription
            }
        }
    }

    func applyRemoteIcon(_ icon: RemoteIcon, to app: InstalledApp) {
        guard let url = icon.downloadURL else {
            errorMessage = "This icon has no downloadable file."
            return
        }
        isApplying = true
        errorMessage = nil
        statusMessage = "Downloading and applying icon…"
        Task {
            do {
                // Chromium/Electron apps paint their own Dock tile while running.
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
                    ? "Applied \(icon.attribution) to \(app.name). Quit \(app.name) so the Dock can show the new icon — reopen it after you confirm."
                    : "Applied \(icon.attribution) to \(app.name). Check the Dock (it may flicker once)."
            } catch {
                errorMessage = error.localizedDescription
            }
            isApplying = false
        }
    }

    func applyImportedIcon(fileURL: URL, to app: InstalledApp) {
        isApplying = true
        errorMessage = nil
        statusMessage = "Applying imported icon…"
        Task {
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
                errorMessage = error.localizedDescription
            }
            isApplying = false
        }
    }

    func restoreOriginal(for app: InstalledApp) {
        isApplying = true
        errorMessage = nil
        statusMessage = "Restoring original icon…"
        Task {
            do {
                _ = await quitIfRunning(app)
                try IconApplier.restoreDefault(for: app.path)
                store.remove(appPath: app.path.path)
                markCustomized(appID: app.id, path: app.path.path, customized: false)
                iconOverrides.removeValue(forKey: app.path.path)
                statusMessage = "Restored original icon for \(app.name)."
            } catch {
                errorMessage = error.localizedDescription
            }
            isApplying = false
        }
    }

    /// Returns true if the app was running and we asked it to quit.
    @discardableResult
    private func quitIfRunning(_ app: InstalledApp) async -> Bool {
        guard let running = IconApplier.runningApp(matching: app) else { return false }
        statusMessage = "Quitting \(app.name) so the Dock can update…"
        running.terminate()
        // Give it a moment to exit; force if needed.
        for _ in 0..<20 {
            if running.isTerminated { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        if !running.isTerminated {
            running.forceTerminate()
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return true
    }

    /// Re-apply all saved customizations (useful after app updates).
    func reapplyAllCustomizations() {
        isApplying = true
        errorMessage = nil
        Task {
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
                        // Re-search by name and prefer matching remote ID if still available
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
            refreshApps()
            statusMessage = "Re-applied \(restored) icon\(restored == 1 ? "" : "s")\(failed > 0 ? " · \(failed) failed" : "")."
            isApplying = false
        }
    }

    func toggleHidden(for app: InstalledApp) {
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

    func saveAPIKey(_ key: String) {
        store.saveAPIKey(key)
        objectWillChange.send()
        if let selected = selectedApp {
            loadIcons(for: selected)
        }
    }

    func addSearchFolder(_ url: URL) {
        store.addSearchFolder(url)
        objectWillChange.send()
        refreshApps()
    }

    func removeSearchFolder(_ url: URL) {
        store.removeSearchFolder(url)
        objectWillChange.send()
        refreshApps()
    }

    private func markCustomized(appID: String, path: String, customized: Bool) {
        if let index = apps.firstIndex(where: { $0.id == appID || $0.path.path == path }) {
            apps[index].isCustomized = customized
        }
    }
}
