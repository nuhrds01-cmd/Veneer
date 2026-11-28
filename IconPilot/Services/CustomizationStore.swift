import Foundation

/// Persistence only — not an ObservableObject, so loading/saving never
/// publishes during SwiftUI view updates. The view model owns UI publishes.
@MainActor
final class CustomizationStore {
    private(set) var items: [String: IconCustomization] = [:]
    private(set) var hiddenAppIDs: Set<String> = []
    private(set) var apiKey: String = ""
    private(set) var extraSearchFolders: [URL] = []

    private let defaults = UserDefaults.standard
    private let customizationsKey = "iconpilot.customizations"
    private let hiddenKey = "iconpilot.hiddenApps"
    private let apiKeyKey = "iconpilot.macosiconsAPIKey"
    private let foldersKey = "iconpilot.extraFolders"

    init() {
        // Read without any ObservableObject publishes.
        if let data = defaults.data(forKey: customizationsKey),
           let decoded = try? JSONDecoder().decode([IconCustomization].self, from: data) {
            items = Dictionary(uniqueKeysWithValues: decoded.map { ($0.appPath, $0) })
        }
        if let hidden = defaults.array(forKey: hiddenKey) as? [String] {
            hiddenAppIDs = Set(hidden)
        }
        apiKey = defaults.string(forKey: apiKeyKey) ?? ""
        if let paths = defaults.array(forKey: foldersKey) as? [String] {
            extraSearchFolders = paths.map { URL(fileURLWithPath: $0, isDirectory: true) }
        }
    }

    func saveAPIKey(_ key: String) {
        apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(apiKey, forKey: apiKeyKey)
    }

    func upsert(_ customization: IconCustomization) {
        items[customization.appPath] = customization
        persistCustomizations()
    }

    func remove(appPath: String) {
        items.removeValue(forKey: appPath)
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

    private func persistCustomizations() {
        let list = Array(items.values)
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: customizationsKey)
        }
    }

    private func persistFolders() {
        defaults.set(extraSearchFolders.map(\.path), forKey: foldersKey)
    }
}
