import AppKit
import Foundation

enum IconApplyError: LocalizedError {
    case downloadFailed
    case invalidImage
    case setIconFailed(String)
    case bookmarkResolveFailed
    case writeNotVisible(String)

    var errorDescription: String? {
        switch self {
        case .downloadFailed:
            return "Could not download the icon file."
        case .invalidImage:
            return "The icon file could not be read as an image."
        case .setIconFailed(let path):
            return "macOS refused to set the icon for \(path). Grant Full Disk Access to Veneer (the one running from Xcode) in System Settings › Privacy & Security, then quit and reopen Veneer."
        case .bookmarkResolveFailed:
            return "Could not resolve the saved imported icon."
        case .writeNotVisible(let path):
            return "Veneer could not verify a custom icon on \(path). Grant Full Disk Access, then try again."
        }
    }
}

enum IconApplier {
    /// Applies a custom icon and restarts the Dock so the tile can update.
    @MainActor
    static func apply(image: NSImage, to appURL: URL) throws {
        let icon = normalizedIcon(image)
        let ok = NSWorkspace.shared.setIcon(icon, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }

        // setIcon can return true even when the write was blocked — verify.
        if !hasCustomIconMarker(at: appURL) {
            throw IconApplyError.writeNotVisible(appURL.lastPathComponent)
        }

        refreshDock(for: appURL)
    }

    @MainActor
    static func restoreDefault(for appURL: URL) throws {
        let ok = NSWorkspace.shared.setIcon(nil, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }
        refreshDock(for: appURL)
    }

    static func downloadImage(from url: URL) async throws -> NSImage {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw IconApplyError.downloadFailed
        }
        return try image(fromDownloadData: data)
    }

    static func loadImage(from fileURL: URL) throws -> NSImage {
        let data = try Data(contentsOf: fileURL)
        return try image(fromDownloadData: data, preferredExtension: fileURL.pathExtension)
    }

    static func makeSecurityBookmark(for fileURL: URL) throws -> Data {
        do {
            return try fileURL.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch {
            // App Support / own-folder files often don't need a security-scoped bookmark.
            return try fileURL.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        }
    }

    static func resolveBookmark(_ data: Data) throws -> URL {
        var isStale = false
        do {
            let url = try URL(
                resolvingBookmarkData: data,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            _ = isStale
            return url
        } catch {
            let url = try URL(
                resolvingBookmarkData: data,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            _ = isStale
            return url
        }
    }

    static func openFullDiskAccessSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles",
        ]
        for string in urls {
            if let url = URL(string: string), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// Modification date of Contents/Info.plist (or the .app) for update detection.
    static func contentModificationDate(for appURL: URL) -> Date? {
        let info = appURL.appendingPathComponent("Contents/Info.plist")
        let target = FileManager.default.fileExists(atPath: info.path) ? info : appURL
        return try? FileManager.default
            .attributesOfItem(atPath: target.path)[.modificationDate] as? Date
    }

    static func runningApp(matching app: InstalledApp) -> NSRunningApplication? {
        if let bundleID = app.bundleIdentifier {
            if let match = NSWorkspace.shared.runningApplications.first(where: {
                $0.bundleIdentifier == bundleID && $0.activationPolicy == .regular
            }) {
                return match
            }
        }
        return NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleURL?.standardizedFileURL == app.path.standardizedFileURL
        })
    }

    // MARK: - Internals

    /// Write bytes to a temp file so NSImage loads ICNS representations correctly.
    private static func image(fromDownloadData data: Data, preferredExtension: String? = nil) throws -> NSImage {
        let isICNS = data.count >= 4 && data[0..<4] == Data("icns".utf8)
        let ext: String = {
            if let preferredExtension, !preferredExtension.isEmpty { return preferredExtension }
            return isICNS ? "icns" : "png"
        }()
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("veneer-\(UUID().uuidString).\(ext)")
        try data.write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        guard let image = NSImage(contentsOf: tmp), image.isValid else {
            throw IconApplyError.invalidImage
        }
        return normalizedIcon(image)
    }

    /// ICNS images often report `size == .zero` until you pin a representation.
    private static func normalizedIcon(_ image: NSImage) -> NSImage {
        if image.size.width >= 1, image.size.height >= 1 {
            return image
        }
        let best = image.representations.max {
            ($0.pixelsWide * $0.pixelsHigh) < ($1.pixelsWide * $1.pixelsHigh)
        }
        if let best, best.pixelsWide > 0 {
            image.size = NSSize(width: best.pixelsWide, height: best.pixelsHigh)
        } else {
            image.size = NSSize(width: 1024, height: 1024)
        }
        return image
    }

    /// Finder stores a custom icon as a hidden `Icon\r` file inside the .app.
    static func hasCustomIconMarker(at appURL: URL) -> Bool {
        let marker = appURL.appendingPathComponent("Icon\r")
        if FileManager.default.fileExists(atPath: marker.path) {
            return true
        }
        // Filename ends with a carriage return — also match any Icon* sibling.
        if let items = try? FileManager.default.contentsOfDirectory(atPath: appURL.path) {
            return items.contains { $0.hasPrefix("Icon") }
        }
        return false
    }

    @MainActor
    private static func refreshDock(for appURL: URL) {
        touch(appURL)
        let infoPlist = appURL.appendingPathComponent("Contents/Info.plist")
        if FileManager.default.fileExists(atPath: infoPlist.path) {
            touch(infoPlist)
        }
        NSWorkspace.shared.noteFileSystemChanged(appURL.path)

        // Gentle Dock restart only — aggressive cache wipes break LaunchServices
        // and spam _CSStore errors without helping Chromium apps.
        run("/usr/bin/killall", arguments: ["Dock"])
    }

    private static func touch(_ url: URL) {
        try? FileManager.default.setAttributes(
            [.modificationDate: Date()],
            ofItemAtPath: url.path
        )
    }

    @discardableResult
    private static func run(_ launchPath: String, arguments: [String]) -> Int32 {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: launchPath)
        task.arguments = arguments
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus
        } catch {
            return -1
        }
    }
}
