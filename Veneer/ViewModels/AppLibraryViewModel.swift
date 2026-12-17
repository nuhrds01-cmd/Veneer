import AppKit
import Combine
import Foundation
import SwiftUI

enum AppListFilter: String, CaseIterable, Identifiable {
    case all
    case dock
    case dockBare
    case customized
    case pending
    case favorites
    case hidden

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .dock: return "Dock"
        case .dockBare: return "Dock bare"
        case .customized: return "Custom"
        case .pending: return "Pending"
        case .favorites: return "Favorites"
        case .hidden: return "Hidden"
        }
    }
}

enum AppSortMode: String, CaseIterable, Identifiable {
    case name
    case favoritesFirst
    case hasReplacements
    case pendingFirst

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "Name"
        case .favoritesFirst: return "Favorites"
        case .hasReplacements: return "Has replacements"
        case .pendingFirst: return "Pending first"
        }
    }
}

@MainActor
final class AppLibraryViewModel: ObservableObject {
    @Published var previewMode = false
    @Published var comparingOriginals = false

    func choose(_ icon: RemoteIcon, for targets: [InstalledApp]) {
        guard !isApplying else { return }
        // A one-app caller (the detail pane) should cover the whole multi-selection,
        // matching `applyRemoteIcon(_:to: InstalledApp)`. An explicit batch already
        // lists every target.
        let resolved: [InstalledApp]
        if targets.count == 1, let only = targets.first, selectedApps.count > 1 {
            resolved = selectedApps
        } else {
            resolved = targets
        }
        if previewMode {
            comparingOriginals = false
            for app in resolved { staged[app.id] = icon }
        } else {
            applyRemoteIcon(icon, to: resolved)
        }
    }
    @Published var staged: [String: RemoteIcon] = [:]
    @Published private(set) var repairErrors: [String: String] = [:]
    private var dockOrder: [String: Int] = [:]

    func previewApps(including app: InstalledApp) -> [InstalledApp] {
        func rank(_ item: InstalledApp) -> Int {
            if item.requiresLauncher, let rank = dockOrder[SystemLauncher.url(for: item.path).path] { return rank }
            return dockOrder[item.path.path] ?? dockOrder[item.bundleIdentifier ?? ""] ?? Int.max
        }
        return apps.filter { $0.isInDock || staged[$0.id] != nil || $0.id == app.id }
            .sorted { rank($0) < rank($1) }
    }

    func applyPreview() {
        applyChoices(apps.compactMap { app in staged[app.id].map { (app, $0) } })
    }

    func checkHealth() {
        refreshPending(triggerAutoReapply: false)
    }

    func retry(_ item: IconCustomization) {
        guard !isApplying else { return }
        Task { await reapply(items: [item], label: "Re-applied") }
    }

    @Published var apps: [InstalledApp] = []
    /// Multi-select for batch apply; primary selection drives the detail pane.
    @Published var selectedAppIDs: Set<String> = []
    @Published var searchText = ""
    @Published var filter: AppListFilter = .all
    @Published var sortMode: AppSortMode = .name
    @Published var remoteIcons: [RemoteIcon] = []
    @Published var isScanning = false
    @Published var isSearchingIcons = false
    @Published var isApplying = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var showImporter = false
    @Published var showErrorAlert = false
    @Published var showSaveProfileSheet = false
    @Published var profileNameDraft = ""
    @Published var showBackupImporter = false
    /// In-memory overrides so the UI updates immediately even when NSWorkspace caches.
    @Published var iconOverrides: [String: NSImage] = [:]
    /// Bumped whenever Settings-facing store data changes so the UI refreshes.
    @Published private(set) var storeRevision = 0
    /// Paths whose saved Veneer icons were cleared (usually by an app update).
    @Published private(set) var pendingAppPaths: [String] = []
    /// Cached macosicons hit counts keyed by app id (path).
    @Published private(set) var replacementCounts: [String: Int] = [:]

    let store = CustomizationStore()

    var canUndo: Bool { !store.history.isEmpty }
    var lastHistorySummary: String? { store.history.first?.summary }

    /// Dock apps that still use their factory icon.
    var dockAppsNeedingRefinish: [InstalledApp] {
        apps.filter { $0.isInDock && !$0.isHidden && !$0.isCustomized }
    }

    private var searchTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var autoReapplyTask: Task<Void, Never>?
    private var iconSearchGeneration = 0
    private var lastIconQueryAppID: String?
    private var didInitialScan = false
    private var watcher: AppUpdateWatcher?
    private var isAutoReapplying = false

    var selectedAppID: String? {
        get { selectedAppIDs.first }
        set {
            if let newValue {
                selectedAppIDs = [newValue]
            } else {
                selectedAppIDs = []
            }
        }
    }

    var selectedApp: InstalledApp? {
        guard let id = selectedAppID else { return nil }
        return apps.first { $0.id == id }
    }

    var selectedApps: [InstalledApp] {
        apps.filter { selectedAppIDs.contains($0.id) }
    }

    var pendingCount: Int { pendingAppPaths.count }

    var lastSelectedApp: InstalledApp? {
        guard let id = store.lastSelectedAppID else { return nil }
        return apps.first { $0.id == id }
    }

    func displayIcon(for app: InstalledApp, size: CGFloat = 64) -> NSImage {
        if let override = iconOverrides[app.path.path] {
            let copy = override.copy() as? NSImage ?? override
            copy.size = NSSize(width: size, height: size)
            return copy
        }
        return app.currentIcon(size: size)
    }

    func isFavorite(_ app: InstalledApp) -> Bool {
        store.favoriteAppIDs.contains(app.id)
            || (app.bundleIdentifier.map { store.favoriteAppIDs.contains($0) } ?? false)
    }

    func isPending(_ app: InstalledApp) -> Bool {
        pendingAppPaths.contains(app.path.path)
    }

    /// Dock tile that still needs a Veneer finish.
    func needsDockRefinish(_ app: InstalledApp) -> Bool {
        app.isInDock && !app.isHidden && !app.isCustomized
    }

    func replacementCount(for app: InstalledApp) -> Int? {
        replacementCounts[app.id]
    }

    /// 0…1 name similarity between a remote hit and the selected app.
    func matchConfidence(for icon: RemoteIcon, app: InstalledApp) -> Double {
        Self.nameSimilarity(icon.appName, app.name)
    }

    var filteredApps: [InstalledApp] {
        let filtered = apps.filter { app in
            switch filter {
            case .all:
                return !app.isHidden
            case .dock:
                return app.isInDock && !app.isHidden
            case .dockBare:
                return needsDockRefinish(app)
            case .customized:
                return app.isCustomized && !app.isHidden
            case .pending:
                return isPending(app) && !app.isHidden
            case .favorites:
                return isFavorite(app) && !app.isHidden
            case .hidden:
                return app.isHidden
            }
        }
        .filter { app in
            guard !searchText.isEmpty else { return true }
            return app.name.localizedCaseInsensitiveContains(searchText)
                || (app.bundleIdentifier?.localizedCaseInsensitiveContains(searchText) ?? false)
        }

        return filtered.sorted { lhs, rhs in
            switch sortMode {
            case .name:
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .favoritesFirst:
                let lf = isFavorite(lhs)
                let rf = isFavorite(rhs)
                if lf != rf { return lf && !rf }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .hasReplacements:
                let lc = replacementCounts[lhs.id] ?? -1
                let rc = replacementCounts[rhs.id] ?? -1
                if lc != rc { return lc > rc }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .pendingFirst:
                let lp = isPending(lhs)
                let rp = isPending(rhs)
                if lp != rp { return lp && !rp }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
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
        VeneerAppIcon.apply(store.selectedAppIcon, syncBundleIcon: false)
        startWatcher()
        refreshApps()
    }

    func refreshApps() {
        scanTask?.cancel()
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
            dockOrder = dock.order
            apps = scanned
            staged = staged.filter { id, _ in scanned.contains { $0.id == id } }
            isScanning = false

            let previousIDs = selectedAppIDs
            if selectedAppIDs.isEmpty {
                if let last = store.lastSelectedAppID, scanned.contains(where: { $0.id == last }) {
                    selectedAppIDs = [last]
                } else if let first = scanned.first(where: { !$0.isHidden }) {
                    selectedAppIDs = [first.id]
                }
            } else {
                let stillPresent = selectedAppIDs.filter { id in scanned.contains(where: { $0.id == id }) }
                if stillPresent.isEmpty {
                    selectedAppIDs = scanned.first(where: { !$0.isHidden }).map { [$0.id] } ?? []
                } else {
                    selectedAppIDs = Set(stillPresent)
                }
            }

            refreshPending(triggerAutoReapply: true)

            if selectedAppIDs == previousIDs, let selected = selectedApps.first {
                loadIcons(for: selected)
            }
        }
    }

    /// Called from `onChange` after List updates selection — only loads icons,
    /// does not write selection again (that would re-enter the update).
    func selectAppIDs(_ ids: Set<String>) {
        guard ids == selectedAppIDs else { return }
        searchTask?.cancel()
        iconSearchGeneration += 1
        remoteIcons = []
        isSearchingIcons = false
        lastIconQueryAppID = nil
        guard let seed = selectedApps.first else { return }
        store.setLastSelectedAppID(seed.id)
        storeRevision += 1
        loadIcons(for: seed)
    }

    func loadIcons(for app: InstalledApp, force: Bool = false, searchTerm: String = "") {
        if !force, lastIconQueryAppID == app.id, isSearchingIcons || !remoteIcons.isEmpty {
            return
        }

        searchTask?.cancel()
        iconSearchGeneration += 1
        let generation = iconSearchGeneration
        lastIconQueryAppID = app.id
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = term.isEmpty ? app.name : term
        let key = store.apiKey
        let keyed = !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        searchTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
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
                let ranked = results.sorted {
                    Self.nameSimilarity($0.appName, app.name) > Self.nameSimilarity($1.appName, app.name)
                }
                var seen = Set<String>()
                remoteIcons = ranked.filter { seen.insert($0.id).inserted }
                if query == app.name { replacementCounts[app.id] = remoteIcons.count }
                isSearchingIcons = false
                if ranked.isEmpty {
                    statusMessage = "No icons found for “\(query)” on macosicons.com."
                } else {
                    statusMessage = "\(remoteIcons.count) icon\(remoteIcons.count == 1 ? "" : "s") from macosicons.com"
                }
            } catch {
                guard !Task.isCancelled, generation == iconSearchGeneration else { return }
                isSearchingIcons = false
                presentError(error.localizedDescription)
            }
        }
    }

    func applyRemoteIcon(_ icon: RemoteIcon, to app: InstalledApp) {
        let targets = selectedApps.count > 1 ? selectedApps : [app]
        applyRemoteIcon(icon, to: targets)
    }

    func applyRemoteIcon(_ icon: RemoteIcon, to targets: [InstalledApp]) {
        applyChoices(targets.map { ($0, icon) })
    }

    private func applyChoices(_ choices: [(InstalledApp, RemoteIcon)]) {
        guard !isApplying, !choices.isEmpty else { return }
        isApplying = true
        Task { @MainActor in
            var firstFailure: String?
            var applied = 0
            var failed = 0
            for (target, icon) in choices {
                statusMessage = "Applying to \(target.name)…"
                do {
                    let previous = store.items[target.path.path]
                    guard let url = icon.downloadURL else { throw URLError(.badURL) }
                    let image = try await IconApplier.downloadImage(from: url)
                    _ = await quitIfRunning(target)
                    try IconApplier.apply(image: image, to: target.path)
                    let customization = IconCustomization(
                        appPath: target.path.path,
                        bundleIdentifier: target.bundleIdentifier,
                        appName: target.name,
                        source: .remote,
                        appliedAt: Date(),
                        remoteIconID: icon.id,
                        credit: icon.credit,
                        localIconBookmark: nil,
                        remoteDownloadURL: url.absoluteString,
                        appContentModDate: IconApplier.contentModificationDate(for: target.path)
                    )
                    store.upsert(customization)
                    recordHistory(
                        appPath: target.path.path,
                        appName: target.name,
                        previous: previous,
                        next: customization,
                        kind: .applyRemote
                    )
                    markCustomized(appID: target.id, path: target.path.path, customized: true)
                    iconOverrides[target.path.path] = image
                    staged[target.id] = nil
                    applied += 1
                } catch {
                    firstFailure = firstFailure ?? error.localizedDescription
                    failed += 1
                }
            }
            if choices.count == 1, let (only, icon) = choices.first {
                statusMessage = failed == 0 && only.requiresLauncher ? "Launcher ready. Choose Show in Finder to add it to the Dock." : failed == 0
                    ? "Applied \(icon.attribution) to \(only.name)."
                    : "Could not apply icon to \(only.name)."
            } else {
                statusMessage = "Applied to \(applied) app\(applied == 1 ? "" : "s")\(failed > 0 ? " · \(failed) failed" : "")."
            }
            if failed > 0, applied == 0 {
                presentError(firstFailure ?? "Could not apply the icon.")
            }
            isApplying = false
            refreshPending(triggerAutoReapply: false)
            store.overwriteActiveProfileFromCurrent()
            storeRevision += 1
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
                let previous = store.items[app.path.path]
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
                    localIconBookmark: bookmark,
                    remoteDownloadURL: nil,
                    appContentModDate: IconApplier.contentModificationDate(for: app.path)
                )
                store.upsert(customization)
                recordHistory(
                    appPath: app.path.path,
                    appName: app.name,
                    previous: previous,
                    next: customization,
                    kind: .applyImport
                )
                markCustomized(appID: app.id, path: app.path.path, customized: true)
                iconOverrides[app.path.path] = image
                statusMessage = app.requiresLauncher ? "Launcher ready. Choose Show in Finder to add it to the Dock." : wasRunning
                    ? "Imported icon applied. Leave \(app.name) quit and check the Dock."
                    : "Imported icon applied to \(app.name). Check the Dock."
                store.overwriteActiveProfileFromCurrent()
                storeRevision += 1
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
            refreshPending(triggerAutoReapply: false)
        }
    }

    func restoreOriginal(for app: InstalledApp) {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            statusMessage = "Restoring original icon…"
            do {
                let previous = store.items[app.path.path]
                _ = await quitIfRunning(app)
                try IconApplier.restoreDefault(for: app.path)
                store.remove(appPath: app.path.path)
                recordHistory(
                    appPath: app.path.path,
                    appName: app.name,
                    previous: previous,
                    next: nil,
                    kind: .restore
                )
                markCustomized(appID: app.id, path: app.path.path, customized: false)
                iconOverrides.removeValue(forKey: app.path.path)
                statusMessage = "Restored original icon for \(app.name)."
                store.overwriteActiveProfileFromCurrent()
                storeRevision += 1
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
            refreshPending(triggerAutoReapply: false)
        }
    }

    @discardableResult
    private func quitIfRunning(_ app: InstalledApp) async -> Bool {
        guard !app.requiresLauncher else { return false }
        guard let running = IconApplier.runningApp(matching: app) else { return false }
        statusMessage = "Quitting \(app.name) so the Dock can update…"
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
            await reapply(items: Array(store.items.values), label: "Re-applied")
        }
    }

    func reapplyPendingCustomizations() {
        Task { @MainActor in
            await Task.yield()
            let pending = pendingAppPaths.compactMap { store.items[$0] }
            guard !pending.isEmpty else {
                statusMessage = "Nothing pending — all saved icons are still applied."
                return
            }
            await reapply(items: pending, label: "Restored")
        }
    }

    func reapplyCustomization(for app: InstalledApp) {
        guard let item = store.items[app.path.path] else {
            presentError("No saved icon for \(app.name).")
            return
        }
        Task { @MainActor in
            await Task.yield()
            await reapply(items: [item], label: "Re-applied")
        }
    }

    private func reapply(items: [IconCustomization], label: String) async {
        guard !isApplying else { return }
        isApplying = true
        var restored = 0
        var failed = 0
        for item in items {
            statusMessage = "\(label) \(item.appName)…"
            do {
                let image = try await loadImage(for: item)
                let url = URL(fileURLWithPath: item.appPath)
                try IconApplier.apply(image: image, to: url)
                var updated = item
                updated.appContentModDate = IconApplier.contentModificationDate(for: url)
                updated.remoteDownloadURL = updated.remoteDownloadURL ?? item.remoteDownloadURL
                store.upsert(updated)
                iconOverrides[item.appPath] = image
                markCustomized(appID: item.appPath, path: item.appPath, customized: true)
                restored += 1
            } catch {
                repairErrors[item.appPath] = error.localizedDescription
                failed += 1
            }
        }
        statusMessage = "\(label) \(restored) icon\(restored == 1 ? "" : "s")\(failed > 0 ? " · \(failed) failed" : "")."
        isApplying = false
        refreshPending(triggerAutoReapply: false)
        storeRevision += 1
        if restored > 0 {
            refreshApps()
        }
    }

    private func loadImage(for item: IconCustomization) async throws -> NSImage {
        switch item.source {
        case .imported:
            guard let bookmark = item.localIconBookmark else {
                throw IconApplyError.bookmarkResolveFailed
            }
            let url = try IconApplier.resolveBookmark(bookmark)
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            return try IconApplier.loadImage(from: url)
        case .remote:
            if let raw = item.remoteDownloadURL, let url = URL(string: raw) {
                return try await IconApplier.downloadImage(from: url)
            }
            guard hasAPIKey else {
                throw IconApplyError.downloadFailed
            }
            let hits = try await IconSearchService.shared.search(
                query: item.appName,
                limit: 40,
                apiKey: store.apiKey
            )
            guard let wanted = item.remoteIconID else {
                throw IconApplyError.downloadFailed
            }
            let match = hits.first { $0.id == wanted }
            guard let match, let url = match.downloadURL else {
                throw IconApplyError.downloadFailed
            }
            return try await IconApplier.downloadImage(from: url)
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
            if next {
                selectedAppIDs.remove(app.id)
                if selectedAppIDs.isEmpty {
                    selectedAppIDs = filteredApps.first.map { [$0.id] } ?? []
                }
                if let selected = selectedApp {
                    loadIcons(for: selected)
                } else {
                    remoteIcons = []
                }
            }
            storeRevision += 1
        }
    }

    func toggleFavorite(for app: InstalledApp) {
        let next = !isFavorite(app)
        store.setFavorite(app.id, favorite: next)
        storeRevision += 1
        // Trigger filteredApps refresh for favorites sort/filter.
        objectWillChange.send()
    }

    // MARK: - Profiles

    func beginSaveProfile() {
        profileNameDraft = ""
        showSaveProfileSheet = true
    }

    func saveProfileFromDraft() {
        let name = profileNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        _ = store.saveProfile(named: name)
        showSaveProfileSheet = false
        profileNameDraft = ""
        storeRevision += 1
        statusMessage = "Saved profile “\(name)”."
    }

    func applyProfile(_ profile: IconProfile) {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            let nextPaths = Set(profile.items.map(\.appPath))
            let stalePaths = store.items.keys.filter { !nextPaths.contains($0) }
            for path in stalePaths {
                let url = URL(fileURLWithPath: path)
                try? IconApplier.restoreDefault(for: url)
                iconOverrides.removeValue(forKey: path)
                markCustomized(appID: path, path: path, customized: false)
            }
            store.setActiveProfileID(profile.id)
            store.replaceAllItems(profile.items)
            storeRevision += 1
            isApplying = false
            await reapply(items: profile.items, label: "Applied profile")
            statusMessage = "Switched to “\(profile.name)”."
            refreshApps()
        }
    }

    func deleteProfile(_ profile: IconProfile) {
        store.deleteProfile(id: profile.id)
        storeRevision += 1
        statusMessage = "Deleted profile “\(profile.name)”."
    }

    func saveAPIKey(_ key: String) {
        store.saveAPIKey(key)
        storeRevision += 1
        if let selected = selectedApp {
            loadIcons(for: selected, force: true)
        }
    }

    func setAutoReapplyEnabled(_ enabled: Bool) {
        store.setAutoReapplyEnabled(enabled)
        storeRevision += 1
        if enabled {
            refreshPending(triggerAutoReapply: true)
        }
    }

    func setAppIcon(_ icon: VeneerAppIcon) {
        store.setAppIcon(icon)
        VeneerAppIcon.apply(icon, syncBundleIcon: true)
        storeRevision += 1
        statusMessage = "Veneer icon set to \(icon.title)."
    }

    func addSearchFolder(_ url: URL) {
        store.addSearchFolder(url)
        storeRevision += 1
        startWatcher()
        refreshApps()
    }

    func removeSearchFolder(_ url: URL) {
        store.removeSearchFolder(url)
        storeRevision += 1
        startWatcher()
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

    func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.canBecomeMain {
            window.makeKeyAndOrderFront(nil)
            return
        }
    }

    // MARK: - Undo

    func clearUndoHistory() {
        store.clearHistory()
        storeRevision += 1
        statusMessage = "Cleared undo history."
    }

    func undoLastChange() {
        // Claim the apply lock before popping history. The button stays enabled
        // until `isApplying` publishes, and a second undo in that gap used to
        // pop another entry and run overlapping restores.
        guard !isApplying else { return }
        guard let entry = store.popHistory() else {
            statusMessage = "Nothing to undo."
            storeRevision += 1
            return
        }
        isApplying = true
        statusMessage = "Undoing \(entry.appName)…"
        Task { @MainActor in
            let url = URL(fileURLWithPath: entry.appPath)
            do {
                if let previous = entry.previous {
                    let image = try await loadImage(for: previous)
                    try IconApplier.apply(image: image, to: url)
                    store.upsert(previous)
                    iconOverrides[entry.appPath] = image
                    markCustomized(appID: entry.appPath, path: entry.appPath, customized: true)
                } else {
                    try IconApplier.restoreDefault(for: url)
                    store.remove(appPath: entry.appPath)
                    iconOverrides.removeValue(forKey: entry.appPath)
                    markCustomized(appID: entry.appPath, path: entry.appPath, customized: false)
                }
                // Push reverse so Undo is itself undoable (acts as redo).
                store.pushHistory(
                    IconHistoryEntry(
                        appPath: entry.appPath,
                        appName: entry.appName,
                        previous: entry.next,
                        next: entry.previous,
                        kind: .undo
                    )
                )
                statusMessage = "Undid: \(entry.summary)."
                store.overwriteActiveProfileFromCurrent()
                storeRevision += 1
            } catch {
                // Put the entry back if undo failed.
                store.pushHistory(entry)
                presentError(error.localizedDescription)
            }
            isApplying = false
            refreshPending(triggerAutoReapply: false)
        }
    }

    // MARK: - Backup

    func exportBackup() {
        Task { @MainActor in
            await Task.yield()
            do {
                let zip = try BackupService.exportZip(
                    items: Array(store.items.values),
                    profiles: store.profiles,
                    favorites: store.favoriteAppIDs,
                    hidden: store.hiddenAppIDs,
                    iconOverrides: iconOverrides
                )
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.zip]
                panel.canCreateDirectories = true
                panel.nameFieldStringValue = zip.lastPathComponent
                panel.title = "Export Veneer Backup"
                let response = panel.runModal()
                guard response == .OK, let dest = panel.url else {
                    try? FileManager.default.removeItem(at: zip)
                    return
                }
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                try FileManager.default.copyItem(at: zip, to: dest)
                try? FileManager.default.removeItem(at: zip)
                statusMessage = "Exported backup to \(dest.lastPathComponent)."
            } catch {
                presentError(error.localizedDescription)
            }
        }
    }

    func importBackup(from zipURL: URL) {
        Task { @MainActor in
            await Task.yield()
            isApplying = true
            statusMessage = "Importing backup…"
            do {
                let accessed = zipURL.startAccessingSecurityScopedResource()
                defer { if accessed { zipURL.stopAccessingSecurityScopedResource() } }
                let (snapshot, iconsDir) = try BackupService.importZip(from: zipURL)
                let durableIcons = try Self.durableIconsDirectory()

                store.replaceFavorites(Set(snapshot.favorites))
                store.replaceHidden(Set(snapshot.hidden))
                store.replaceProfiles(snapshot.profiles)

                var prepared: [IconCustomization] = []
                for item in snapshot.customizations {
                    var next = item
                    if let file = BackupService.iconFile(for: item, in: iconsDir) {
                        let dest = durableIcons.appendingPathComponent(file.lastPathComponent)
                        if FileManager.default.fileExists(atPath: dest.path) {
                            try? FileManager.default.removeItem(at: dest)
                        }
                        try? FileManager.default.copyItem(at: file, to: dest)
                        let bookmark = try? IconApplier.makeSecurityBookmark(for: dest)
                        if bookmark != nil || item.source == .imported {
                            next = IconCustomization(
                                appPath: item.appPath,
                                bundleIdentifier: item.bundleIdentifier,
                                appName: item.appName,
                                source: bookmark != nil ? .imported : item.source,
                                appliedAt: item.appliedAt,
                                remoteIconID: item.remoteIconID,
                                credit: item.credit,
                                localIconBookmark: bookmark ?? item.localIconBookmark,
                                remoteDownloadURL: item.remoteDownloadURL,
                                appContentModDate: item.appContentModDate
                            )
                        }
                    }
                    prepared.append(next)
                }

                store.replaceAllItems(prepared)
                storeRevision += 1
                isApplying = false
                await reapply(items: prepared, label: "Imported")
                statusMessage = "Imported \(prepared.count) icon\(prepared.count == 1 ? "" : "s") from backup."
                refreshApps()
            } catch {
                presentError(error.localizedDescription)
            }
            isApplying = false
        }
    }

    // MARK: - Dock sync

    /// Focus the Dock apps that still need a custom finish and multi-select them for batch apply.
    func refinishDock() {
        let bare = dockAppsNeedingRefinish
        filter = bare.isEmpty ? .dock : .dockBare
        sortMode = .name
        if bare.isEmpty {
            let dock = apps.filter { $0.isInDock && !$0.isHidden }
            selectedAppIDs = Set(dock.map(\.id))
            statusMessage = dock.isEmpty
                ? "No Dock apps found."
                : "Dock already refinished (\(dock.count) customized). Re-apply from Profiles if you want a new look."
            storeRevision += 1
            return
        }
        selectedAppIDs = Set(bare.map(\.id))
        statusMessage = "\(bare.count) Dock app\(bare.count == 1 ? "" : "s") need a finish — pick an icon to apply to the selection."

        storeRevision += 1
    }

    private func recordHistory(
        appPath: String,
        appName: String,
        previous: IconCustomization?,
        next: IconCustomization?,
        kind: IconHistoryEntry.Kind
    ) {
        store.pushHistory(
            IconHistoryEntry(
                appPath: appPath,
                appName: appName,
                previous: previous,
                next: next,
                kind: kind
            )
        )
        storeRevision += 1
    }

    // MARK: - Pending / watcher

    private func startWatcher() {
        watcher?.stop()
        let roots = AppScanner.defaultSearchRoots + store.extraSearchFolders
        let next = AppUpdateWatcher { [weak self] in
            self?.refreshPending(triggerAutoReapply: true)
        }
        next.start(roots: roots)
        watcher = next
    }

    private func refreshPending(triggerAutoReapply: Bool) {
        let pending = AppUpdateWatcher.pendingAppPaths(customizations: store.items)
        let changed = pending != pendingAppPaths
        pendingAppPaths = pending
        if changed {
            objectWillChange.send()
        }
        guard triggerAutoReapply, store.autoReapplyEnabled, !pending.isEmpty else { return }
        guard !isAutoReapplying, !isApplying else { return }
        autoReapplyTask?.cancel()
        autoReapplyTask = Task { @MainActor in
            // Give installers a moment to finish writing the bundle.
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled, !isApplying, store.autoReapplyEnabled else { return }
            let stillPending = AppUpdateWatcher.pendingAppPaths(customizations: store.items)
            guard !stillPending.isEmpty else {
                pendingAppPaths = []
                return
            }
            isAutoReapplying = true
            let items = stillPending.compactMap { store.items[$0] }
            await reapply(items: items, label: "Auto-restored")
            isAutoReapplying = false
        }
    }

    private func markCustomized(appID: String, path: String, customized: Bool) {
        repairErrors[path] = nil
        if let index = apps.firstIndex(where: { $0.id == appID || $0.path.path == path }) {
            apps[index].isCustomized = customized
        }
    }

    private static func durableIconsDirectory() throws -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("Veneer/ImportedIcons", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Dice-coefficient-ish token/character similarity for ranking and confidence badges.
    static func nameSimilarity(_ a: String, _ b: String) -> Double {
        let left = normalizeName(a)
        let right = normalizeName(b)
        if left.isEmpty || right.isEmpty { return 0 }
        if left == right { return 1 }
        if left.contains(right) || right.contains(left) {
            let shorter = Double(min(left.count, right.count))
            let longer = Double(max(left.count, right.count))
            return max(0.72, shorter / longer)
        }
        let leftGrams = bigrams(left)
        let rightGrams = bigrams(right)
        if leftGrams.isEmpty || rightGrams.isEmpty { return 0 }
        let overlap = leftGrams.intersection(rightGrams).count
        return (2.0 * Double(overlap)) / Double(leftGrams.count + rightGrams.count)
    }

    private static func normalizeName(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: ".app", with: "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined()
    }

    private static func bigrams(_ value: String) -> Set<String> {
        let chars = Array(value)
        guard chars.count >= 2 else { return chars.isEmpty ? [] : [String(chars)] }
        var grams = Set<String>()
        for i in 0..<(chars.count - 1) {
            grams.insert(String(chars[i...i+1]))
        }
        return grams
    }
}
