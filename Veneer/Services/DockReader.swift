import Foundation

enum DockReader {
    /// Bundle IDs and file paths for apps pinned in the Dock.
    static func pinnedApps() -> (bundleIDs: Set<String>, paths: Set<String>, order: [String: Int]) {
        var bundleIDs = Set<String>()
        var paths = Set<String>()

        let defaults = UserDefaults(suiteName: "com.apple.dock")
        let persistent = defaults?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []

        var order = [String: Int]()
        for (index, tile) in persistent.enumerated() {
            guard let tileData = tile["tile-data"] as? [String: Any] else { continue }

            if let bundleID = tileData["bundle-identifier"] as? String {
                bundleIDs.insert(bundleID)
                order[bundleID] = index
            }

            if let fileData = tileData["file-data"] as? [String: Any] {
                if let urlString = fileData["_CFURLString"] as? String {
                    let url = URL(string: urlString) ?? URL(fileURLWithPath: urlString)
                    paths.insert(url.standardizedFileURL.path)
                    order[url.standardizedFileURL.path] = index
                }
            }

            if let fileLabel = tileData["file-label"] as? String {
                // Best-effort: common Applications path by label
                let guess = "/Applications/\(fileLabel).app"
                if FileManager.default.fileExists(atPath: guess) {
                    paths.insert(guess)
                    order[guess] = index
                }
            }
        }

        return (bundleIDs, paths, order)
    }
}
