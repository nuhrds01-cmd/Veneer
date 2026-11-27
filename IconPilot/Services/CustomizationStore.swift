import Foundation

@MainActor
final class CustomizationStore: ObservableObject {
    @Published private(set) var items: [String: IconCustomization] = [:]
    @Published var hiddenAppIDs: Set<String> = []
    @Published var apiKey: String = ""
    @Published var extraSearchFolders: [URL] = []

    private let defaults = UserDefaults.standard
    private let customizationsKey = "iconpilot.customizations"
    private let hiddenKey = "iconpilot.hiddenApps"
    private let apiKeyKey = "iconpilot.macosiconsAPIKey"
    private let foldersKey = "iconpilot.extraFolders"

    init() {
        load()
    }

    func load() {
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
