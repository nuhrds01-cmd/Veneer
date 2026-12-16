import AppKit
import Foundation

enum AppScanner {
    static let defaultSearchRoots: [URL] = [
        URL(fileURLWithPath: "/Applications", isDirectory: true),
        URL(fileURLWithPath: "/System/Applications", isDirectory: true),
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true),
    ]

    static func scan(
        roots: [URL] = defaultSearchRoots,
        dockBundleIDs: Set<String>,
        dockPaths: Set<String>,
        customizations: [String: IconCustomization],
        hiddenIDs: Set<String>
    ) -> [InstalledApp] {
        var seen = Set<String>()
        var apps: [InstalledApp] = []

        for root in roots {
            guard FileManager.default.fileExists(atPath: root.path) else { continue }
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isApplicationKey, .isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )

            while let item = enumerator?.nextObject() as? URL {
                guard item.pathExtension == "app" else { continue }
                // Don't descend into .app bundles
                enumerator?.skipDescendants()

                if item.deletingLastPathComponent().standardizedFileURL.path == SystemLauncher.folder.path { continue }
                let pathKey = item.standardizedFileURL.path
                guard !seen.contains(pathKey) else { continue }
                seen.insert(pathKey)

                guard let app = makeApp(
                    at: item,
                    dockBundleIDs: dockBundleIDs,
                    dockPaths: dockPaths,
                    customizations: customizations,
                    hiddenIDs: hiddenIDs
                ) else { continue }

                apps.append(app)
            }
        }

        return apps.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private static func makeApp(
        at url: URL,
        dockBundleIDs: Set<String>,
        dockPaths: Set<String>,
        customizations: [String: IconCustomization],
        hiddenIDs: Set<String>
    ) -> InstalledApp? {
        let bundle = Bundle(url: url)
        let name = bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent

        // Skip helper / background-only apps
        if let uiElement = bundle?.object(forInfoDictionaryKey: "LSUIElement") {
            if "\(uiElement)" == "1" { return nil }
        }
        if let bgOnly = bundle?.object(forInfoDictionaryKey: "LSBackgroundOnly") {
            if "\(bgOnly)" == "1" { return nil }
        }

        let bundleID = bundle?.bundleIdentifier
        let version = bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let path = url.standardizedFileURL.path
        // Path is always unique — bundle IDs can collide across /Applications copies.
        let id = path

        let inDock: Bool = {
            if SystemLauncher.required(for: url), dockPaths.contains(SystemLauncher.url(for: url).path) { return true }
            if let bundleID, dockBundleIDs.contains(bundleID) { return true }
            return dockPaths.contains(path)
        }()

        let hidden = hiddenIDs.contains(path)
            || (bundleID.map { hiddenIDs.contains($0) } ?? false)

        return InstalledApp(
            id: id,
            name: name,
            bundleIdentifier: bundleID,
            path: url.standardizedFileURL,
            version: version,
            isInDock: inDock,
            isCustomized: customizations[path] != nil,
            isHidden: hidden
        )
    }
}
