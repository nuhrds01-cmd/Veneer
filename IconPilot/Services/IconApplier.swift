import AppKit
import Foundation

enum IconApplyError: LocalizedError {
    case downloadFailed
    case invalidImage
    case setIconFailed(String)
    case bookmarkResolveFailed

    var errorDescription: String? {
        switch self {
        case .downloadFailed:
            return "Could not download the icon file."
        case .invalidImage:
            return "The icon file could not be read as an image."
        case .setIconFailed(let path):
            return "macOS refused to set the icon for \(path). Grant Full Disk Access to IconPilot in System Settings › Privacy & Security, then quit and reopen IconPilot."
        case .bookmarkResolveFailed:
            return "Could not resolve the saved imported icon."
        }
    }
}

enum IconApplier {
    /// Applies a custom icon, then forces Finder/Dock to notice.
    @MainActor
    static func apply(image: NSImage, to appURL: URL) throws {
        let prepared = preparedIconImage(from: image)
        let ok = NSWorkspace.shared.setIcon(prepared, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }
        refreshSystemChrome(for: appURL)
    }

    @MainActor
    static func restoreDefault(for appURL: URL) throws {
        let ok = NSWorkspace.shared.setIcon(nil, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }
        refreshSystemChrome(for: appURL)
    }

    /// Prefer .icns when available; fall back to PNG/JPEG bytes.
    static func downloadImage(from url: URL) async throws -> NSImage {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw IconApplyError.downloadFailed
        }
        guard let image = NSImage(data: data), image.isValid else {
            throw IconApplyError.invalidImage
        }
        return image
    }

    static func loadImage(from fileURL: URL) throws -> NSImage {
        guard let image = NSImage(contentsOf: fileURL), image.isValid else {
            throw IconApplyError.invalidImage
        }
        return image
    }

    static func makeSecurityBookmark(for fileURL: URL) throws -> Data {
        try fileURL.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    static func resolveBookmark(_ data: Data) throws -> URL {
        var isStale = false
        let url = try URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        return url
    }

    // MARK: - Refresh helpers

    @MainActor
    private static func refreshSystemChrome(for appURL: URL) {
        // Bump mtimes so Launch Services / Finder re-stat the bundle.
        touch(appURL)
        let infoPlist = appURL.appendingPathComponent("Contents/Info.plist")
        if FileManager.default.fileExists(atPath: infoPlist.path) {
            touch(infoPlist)
        }

        NSWorkspace.shared.noteFileSystemChanged(appURL.path)

        // Re-register the bundle so Dock picks up the new Finder icon.
        let lsregister = URL(fileURLWithPath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister")
        if FileManager.default.isExecutableFile(atPath: lsregister.path) {
            run("/usr/bin/env", arguments: [lsregister.path, "-f", appURL.path])
        }

        // User-writable Dock / IconServices caches (no sudo).
        clearUserIconCaches()

        // Dock keeps its own render cache; restarting is the reliable fix.
        run("/usr/bin/killall", arguments: ["Dock"])
        run("/usr/bin/killall", arguments: ["Finder"])
    }

    private static func preparedIconImage(from image: NSImage) -> NSImage {
        // Ensure a concrete bitmap representation exists at a Dock-friendly size.
        let target = NSSize(width: 1024, height: 1024)
        let canvas = NSImage(size: target)
        canvas.lockFocus()
        NSColor.clear.set()
        NSRect(origin: .zero, size: target).fill()
        let ratio = min(target.width / image.size.width, target.height / image.size.height)
        let drawSize = NSSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let origin = NSPoint(
            x: (target.width - drawSize.width) / 2,
            y: (target.height - drawSize.height) / 2
        )
        image.draw(
            in: NSRect(origin: origin, size: drawSize),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0
        )
        canvas.unlockFocus()
        return canvas.isValid ? canvas : image
    }

    private static func touch(_ url: URL) {
        let now = Date()
        try? FileManager.default.setAttributes(
            [.modificationDate: now],
            ofItemAtPath: url.path
        )
    }

    private static func clearUserIconCaches() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/Library/Caches/com.apple.iconservices.store",
            "\(home)/Library/Caches/com.apple.dock.iconcache",
        ]
        for path in candidates {
            try? FileManager.default.removeItem(atPath: path)
        }

        // Dock icon caches also live under /var/folders/.../com.apple.dock.iconcache
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/find")
        task.arguments = [
            "/private/var/folders",
            "-maxdepth", "4",
            "(",
            "-name", "com.apple.dock.iconcache",
            "-or",
            "-name", "com.apple.iconservices",
            ")",
            "-exec", "rm", "-rf", "{}", "+",
        ]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
        task.waitUntilExit()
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
