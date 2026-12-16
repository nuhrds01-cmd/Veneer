import Foundation

/// Persistence only — not an ObservableObject, so loading/saving never
/// publishes during SwiftUI view updates. The view model owns UI publishes.
@MainActor
final class CustomizationStore {
    private(set) var items: [String: IconCustomization] = [:]
    private(set) var hiddenAppIDs: Set<String> = []
    private(set) var favoriteAppIDs: Set<String> = []
    private(set) var profiles: [IconProfile] = []
    private(set) var activeProfileID: String?
    private(set) var apiKey: String = ""
    private(set) var extraSearchFolders: [URL] = []
    private(set) var autoReapplyEnabled: Bool = true
    private(set) var selectedAppIcon: VeneerAppIcon = .defaultIcon
    private(set) var lastSelectedAppID: String?
    /// Newest entries first. Capped so UserDefaults stays small.
    private(set) var history: [IconHistoryEntry] = []

    private let defaults = UserDefaults.standard
    private let customizationsKey = "veneer.customizations"
    private let hiddenKey = "veneer.hiddenApps"
    private let favoritesKey = "veneer.favoriteApps"
    private let profilesKey = "veneer.profiles"
    private let activeProfileKey = "veneer.activeProfileID"
    private let apiKeyKey = "veneer.macosiconsAPIKey"
    private let foldersKey = "veneer.extraFolders"
    private let autoReapplyKey = "veneer.autoReapplyEnabled"
    private let lastSelectedKey = "veneer.lastSelectedAppID"
    private let historyKey = "veneer.iconHistory"
    private let maxHistoryCount = 40

    init() {
        // Prefer Veneer keys; fall back to legacy IconPilot keys once.
        if let data = defaults.data(forKey: customizationsKey)
            ?? defaults.data(forKey: "iconpilot.customizations"),
           let decoded = try? JSONDecoder().decode([IconCustomization].self, from: data) {
            items = Dictionary(uniqueKeysWithValues: decoded.map { ($0.appPath, $0) })
        }
        if let hidden = defaults.array(forKey: hiddenKey) as? [String]
            ?? defaults.array(forKey: "iconpilot.hiddenApps") as? [String] {
            hiddenAppIDs = Set(hidden)
        }
        if let favorites = defaults.array(forKey: favoritesKey) as? [String] {
            favoriteAppIDs = Set(favorites)
        }
        if let data = defaults.data(forKey: profilesKey),
           let decoded = try? JSONDecoder().decode([IconProfile].self, from: data) {
            profiles = decoded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        activeProfileID = defaults.string(forKey: activeProfileKey)
        apiKey = defaults.string(forKey: apiKeyKey)
            ?? defaults.string(forKey: "iconpilot.macosiconsAPIKey")
            ?? ""
        if let paths = defaults.array(forKey: foldersKey) as? [String]
            ?? defaults.array(forKey: "iconpilot.extraFolders") as? [String] {
            extraSearchFolders = paths.map { URL(fileURLWithPath: $0, isDirectory: true) }
        }
        if defaults.object(forKey: autoReapplyKey) != nil {
            autoReapplyEnabled = defaults.bool(forKey: autoReapplyKey)
        }
        selectedAppIcon = VeneerAppIcon.savedSelection(in: defaults)
        lastSelectedAppID = defaults.string(forKey: lastSelectedKey)
        if let data = defaults.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([IconHistoryEntry].self, from: data) {
            history = decoded
        }
    }

    func saveAPIKey(_ key: String) {
        apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(apiKey, forKey: apiKeyKey)
    }

    func setAutoReapplyEnabled(_ enabled: Bool) {
        autoReapplyEnabled = enabled
        defaults.set(enabled, forKey: autoReapplyKey)
    }

    func setAppIcon(_ icon: VeneerAppIcon) {
        selectedAppIcon = icon
        defaults.set(icon.rawValue, forKey: VeneerAppIcon.defaultsKey)
    }

    func setLastSelectedAppID(_ id: String?) {
        lastSelectedAppID = id
        defaults.set(id, forKey: lastSelectedKey)
    }

    func upsert(_ customization: IconCustomization) {
        items[customization.appPath] = customization
        persistCustomizations()
    }

    func remove(appPath: String) {
        items.removeValue(forKey: appPath)
        persistCustomizations()
    }

    func replaceAllItems(_ customizations: [IconCustomization]) {
        items = Dictionary(uniqueKeysWithValues: customizations.map { ($0.appPath, $0) })
        persistCustomizations()
    }

    func setHidden(_ id: String, hidden: Bool) {
        if hidden {
            hiddenAppIDs.insert(id)
        } else {
            hiddenAppIDs.remove(id)
        }
        defaults.set(Array(hiddenAppIDs), forKey: hiddenKey)
    }

    func setFavorite(_ id: String, favorite: Bool) {
        if favorite {
            favoriteAppIDs.insert(id)
        } else {
            favoriteAppIDs.remove(id)
        }
        defaults.set(Array(favoriteAppIDs), forKey: favoritesKey)
    }

    func addSearchFolder(_ url: URL) {
        let standardized = url.standardizedFileURL
        guard !extraSearchFolders.contains(standardized) else { return }
        extraSearchFolders.append(standardized)
        persistFolders()
    }

    func removeSearchFolder(_ url: URL) {
        extraSearchFolders.removeAll { $0 == url.standardizedFileURL }
        persistFolders()
    }

    @discardableResult
    func saveProfile(named name: String) -> IconProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let profile = IconProfile(name: trimmed.isEmpty ? "Untitled" : trimmed, items: Array(items.values))
        profiles.append(profile)
        profiles.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        persistProfiles()
        activeProfileID = profile.id
        defaults.set(profile.id, forKey: activeProfileKey)
        return profile
    }

    func updateProfile(_ profile: IconProfile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        var next = profile
        next.updatedAt = Date()
        profiles[index] = next
        profiles.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        persistProfiles()
    }

    func overwriteActiveProfileFromCurrent() {
        guard let id = activeProfileID,
              let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].items = Array(items.values)
        profiles[index].updatedAt = Date()
        persistProfiles()
    }

    func deleteProfile(id: String) {
        profiles.removeAll { $0.id == id }
        if activeProfileID == id {
            activeProfileID = nil
            defaults.removeObject(forKey: activeProfileKey)
        }
        persistProfiles()
    }

    func setActiveProfileID(_ id: String?) {
        activeProfileID = id
        defaults.set(id, forKey: activeProfileKey)
    }

    func pushHistory(_ entry: IconHistoryEntry) {
        history.insert(entry, at: 0)
        if history.count > maxHistoryCount {
            history = Array(history.prefix(maxHistoryCount))
        }
        persistHistory()
    }

    @discardableResult
    func popHistory() -> IconHistoryEntry? {
        guard !history.isEmpty else { return nil }
        let entry = history.removeFirst()
        persistHistory()
        return entry
    }

    func clearHistory() {
        history = []
        persistHistory()
    }

    func replaceFavorites(_ ids: Set<String>) {
        favoriteAppIDs = ids
        defaults.set(Array(favoriteAppIDs), forKey: favoritesKey)
    }

    func replaceHidden(_ ids: Set<String>) {
        hiddenAppIDs = ids
        defaults.set(Array(hiddenAppIDs), forKey: hiddenKey)
    }

    func replaceProfiles(_ next: [IconProfile]) {
        profiles = next.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        persistProfiles()
    }

    private func persistCustomizations() {
        let list = Array(items.values)
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: customizationsKey)
        }
    }

    private func persistFolders() {
        defaults.set(extraSearchFolders.map(\.path), forKey: foldersKey)
    }

    private func persistProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            defaults.set(data, forKey: profilesKey)
        }
    }

    private func persistHistory() {
        if let data = try? JSONEncoder().encode(history) {
            defaults.set(data, forKey: historyKey)
        }
    }
}
