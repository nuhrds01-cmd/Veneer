import AppKit
import CoreServices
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
        if SystemLauncher.required(for: appURL) {
            return try SystemLauncher.install(icon, for: appURL)
        }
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
        if SystemLauncher.required(for: appURL) {
            return try SystemLauncher.remove(for: appURL)
        }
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
        if SystemLauncher.required(for: appURL) {
            return SystemLauncher.exists(for: appURL) && FileManager.default.fileExists(atPath: SystemLauncher.url(for: appURL).appendingPathComponent("Contents/Resources/applet.icns").path)
        }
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

    @MainActor private static var registrationsInFlight = 0
    @MainActor private static var pendingDockRefresh: Task<Void, Never>?

    @MainActor
    fileprivate static func refreshDock(for appURL: URL) {
        // Changing the bundle date invalidates cached artwork without changing
        // Info.plist's timestamp, which Veneer uses to detect app updates.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: appURL.path)
        let workspace = NSWorkspace.shared
        workspace.noteFileSystemChanged(appURL.path)
        workspace.noteFileSystemChanged(appURL.deletingLastPathComponent().path)

        // Register every edit, even if a newer edit supersedes the Dock restart.
        pendingDockRefresh?.cancel()
        registrationsInFlight += 1
        Task {
            await Task.detached(priority: .userInitiated) {
                _ = LSRegisterURL(appURL as CFURL, true)
            }.value
            registrationsInFlight -= 1
            workspace.noteFileSystemChanged(appURL.path)
            guard registrationsInFlight == 0 else { return }
            scheduleDockRestart()
        }
    }

    @MainActor
    private static func scheduleDockRestart() {
        pendingDockRefresh = Task {
            // Let Icon Services process the change before the Dock reads it.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
            process.arguments = ["-u", NSUserName(), "Dock"]
            try? process.run()
        }
    }
}

/// Keep the original app path as the library and profile identity.
enum SystemLauncher {
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Applications/Veneer Launchers", isDirectory: true)

    static func required(for target: URL) -> Bool {
        let path = target.standardizedFileURL.path
        return path.hasPrefix("/System/Applications/") ||
            path.hasPrefix("/System/Library/CoreServices/") ||
            (path.hasPrefix("/Applications/") && target.resolvingSymlinksInPath().path.hasPrefix("/System/"))
    }

    static func url(for target: URL) -> URL {
        folder.appendingPathComponent(target.lastPathComponent, isDirectory: true)
    }

    private static func marker(_ launcher: URL) -> URL {
        launcher.appendingPathComponent("Contents/Resources/veneer-target")
    }

    static func exists(for target: URL) -> Bool {
        let launcher = url(for: target)
        guard (try? launcher.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false,
              let saved = try? String(contentsOf: marker(launcher), encoding: .utf8) else { return false }
        return saved == target.standardizedFileURL.path
    }

    static func remove(for target: URL) throws {
        let launcher = url(for: target)
        guard FileManager.default.fileExists(atPath: launcher.path) else { return }
        guard exists(for: target) else { throw CocoaError(.fileWriteFileExists) }
        try FileManager.default.trashItem(at: launcher, resultingItemURL: nil)
    }

    @MainActor
    static func install(_ image: NSImage, for target: URL) throws {
        let fm = FileManager.default
        let launcher = url(for: target)
        let creating = !fm.fileExists(atPath: launcher.path)
        guard creating || exists(for: target) else { throw CocoaError(.fileWriteFileExists) }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = folder.appendingPathComponent("." + UUID().uuidString)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: staging) }
        let output = staging.appendingPathComponent(target.lastPathComponent)
        let path = target.standardizedFileURL.path
        let escaped = path.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        try runTool("/usr/bin/osacompile", ["-o", output.path, "-e",
            "do shell script \"/usr/bin/open -a \" & quoted form of \"\(escaped)\""])
        try path.write(to: marker(output), atomically: true, encoding: .utf8)
        let set = staging.appendingPathComponent("Launcher.iconset")
        try fm.createDirectory(at: set, withIntermediateDirectories: false)
        for size in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                let pixels = size * scale
                guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
                    let context = NSGraphicsContext(bitmapImageRep: rep) else { throw IconApplyError.invalidImage }
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = context
                context.imageInterpolation = .high
                image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels), from: .zero, operation: .copy, fraction: 1)
                NSGraphicsContext.restoreGraphicsState()
                guard let png = rep.representation(using: .png, properties: [:]) else { throw IconApplyError.invalidImage }
                let suffix = scale == 2 ? "@2x" : ""
                try png.write(to: set.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
            }
        }
        let resource = output.appendingPathComponent("Contents/Resources/applet.icns")
        try runTool("/usr/bin/iconutil", ["-c", "icns", "-o", resource.path, set.path])
        try runTool("/usr/bin/codesign", ["--force", "--sign", "-", output.path])
        if creating {
            try fm.moveItem(at: output, to: launcher)
        } else {
            _ = try fm.replaceItemAt(launcher, withItemAt: output, options: .usingNewMetadataOnly)
        }
        NSWorkspace.shared.noteFileSystemChanged(launcher.path)
        if !creating { IconApplier.refreshDock(for: launcher) }
    }

    private static func runTool(_ path: String, _ arguments: [String]) throws {
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: path)
        tool.arguments = arguments
        try tool.run()
        tool.waitUntilExit()
        guard tool.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
    }
}
