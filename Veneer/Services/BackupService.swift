import AppKit
import Foundation

enum BackupError: LocalizedError {
    case createFailed(String)
    case invalidArchive
    case importFailed(String)

    var errorDescription: String? {
        switch self {
        case .createFailed(let detail):
            return "Could not create backup: \(detail)"
        case .invalidArchive:
            return "That file doesn’t look like a Veneer backup zip."
        case .importFailed(let detail):
            return "Could not import backup: \(detail)"
        }
    }
}

/// Packs / unpacks customizations, profiles, favorites, and local icon files.
enum BackupService {
    static let formatVersion = 1

    struct Manifest: Codable {
        var formatVersion: Int
        var exportedAt: Date
        var appCount: Int
        var profileCount: Int
    }

    struct Snapshot: Codable {
        var customizations: [IconCustomization]
        var profiles: [IconProfile]
        var favorites: [String]
        var hidden: [String]
    }

    /// Builds a zip at a temporary URL. Caller should move/copy it (e.g. via save panel).
    @MainActor
    static func exportZip(
        items: [IconCustomization],
        profiles: [IconProfile],
        favorites: Set<String>,
        hidden: Set<String>,
        iconOverrides: [String: NSImage]
    ) throws -> URL {
        let fm = FileManager.default
        let root = fm.temporaryDirectory
            .appendingPathComponent("veneer-backup-\(UUID().uuidString)", isDirectory: true)
        let iconsDir = root.appendingPathComponent("icons", isDirectory: true)
        try fm.createDirectory(at: iconsDir, withIntermediateDirectories: true)

        let packaged = items
        for item in packaged {
            let baseName = safeFileName(for: item)
            if item.source == .imported, let bookmark = item.localIconBookmark {
                if let url = try? IconApplier.resolveBookmark(bookmark) {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    let ext = url.pathExtension.isEmpty ? "icns" : url.pathExtension
                    let dest = iconsDir.appendingPathComponent("\(baseName).\(ext)")
                    try? fm.copyItem(at: url, to: dest)
                    continue
                }
            }
            if let image = iconOverrides[item.appPath] ?? optionalRenderedIcon(for: item) {
                let dest = iconsDir.appendingPathComponent("\(baseName).png")
                if let tiff = image.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: dest)
                }
            }
        }

        let snapshot = Snapshot(
            customizations: packaged,
            profiles: profiles,
            favorites: Array(favorites),
            hidden: Array(hidden)
        )
        let manifest = Manifest(
            formatVersion: formatVersion,
            exportedAt: Date(),
            appCount: packaged.count,
            profileCount: profiles.count
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(manifest).write(to: root.appendingPathComponent("manifest.json"))
        try encoder.encode(snapshot).write(to: root.appendingPathComponent("snapshot.json"))

        let zipURL = fm.temporaryDirectory
            .appendingPathComponent("Veneer-Backup-\(dateStamp()).zip")
        if fm.fileExists(atPath: zipURL.path) {
            try fm.removeItem(at: zipURL)
        }
        try runDittoCompress(from: root, to: zipURL)
        try? fm.removeItem(at: root)
        return zipURL
    }

    /// Expands a Veneer backup zip and returns the snapshot plus a folder of icon files.
    static func importZip(from zipURL: URL) throws -> (Snapshot, URL) {
        let fm = FileManager.default
        let extractRoot = fm.temporaryDirectory
            .appendingPathComponent("veneer-restore-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: extractRoot, withIntermediateDirectories: true)
        try runDittoExpand(from: zipURL, to: extractRoot)

        let snapshotURL = findFile(named: "snapshot.json", under: extractRoot)
            ?? extractRoot.appendingPathComponent("snapshot.json")
        guard fm.fileExists(atPath: snapshotURL.path) else {
            throw BackupError.invalidArchive
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try Data(contentsOf: snapshotURL)
        let snapshot = try decoder.decode(Snapshot.self, from: data)
        let icons = findDirectory(named: "icons", under: extractRoot)
            ?? extractRoot.appendingPathComponent("icons", isDirectory: true)
        return (snapshot, icons)
    }

    static func iconFile(for item: IconCustomization, in iconsDir: URL) -> URL? {
        let names = [safeFileName(for: item), legacyFileName(for: item)]
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: iconsDir, includingPropertiesForKeys: nil) else {
            return nil
        }
        return files.first { names.contains($0.deletingPathExtension().lastPathComponent) }
    }

    // MARK: - Helpers

    private static func safeFileName(for item: IconCustomization) -> String {
        let cleaned = sanitizedName(item.bundleIdentifier ?? item.appName)
        // Path token keeps two installs that share a bundle id or display name
        // from overwriting the same file in icons/.
        return "\(cleaned.prefix(60))-\(stableToken(item.appPath))"
    }

    /// Names written by backups from before the path token. Import still finds them.
    private static func legacyFileName(for item: IconCustomization) -> String {
        String(sanitizedName(item.bundleIdentifier ?? item.appName).prefix(80))
    }

    private static func sanitizedName(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: " ", with: "_")
    }

    /// FNV-1a. Stable across processes, unlike Swift's Hasher.
    private static func stableToken(_ path: String) -> String {
        var hash: UInt32 = 2166136261
        for byte in path.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16777619
        }
        return String(format: "%08x", hash)
    }

    private static func dateStamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmm"
        return f.string(from: Date())
    }

    private static func optionalRenderedIcon(for item: IconCustomization) -> NSImage? {
        // Best-effort: current Finder icon for the app path (may already be custom).
        let url = URL(fileURLWithPath: item.appPath)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    private static func runDittoCompress(from folder: URL, to zipURL: URL) throws {
        let status = run("/usr/bin/ditto", arguments: ["-c", "-k", "--sequesterRsrc", folder.path, zipURL.path])
        guard status == 0, FileManager.default.fileExists(atPath: zipURL.path) else {
            throw BackupError.createFailed("ditto exited \(status)")
        }
    }

    private static func runDittoExpand(from zipURL: URL, to folder: URL) throws {
        let status = run("/usr/bin/ditto", arguments: ["-x", "-k", zipURL.path, folder.path])
        guard status == 0 else {
            throw BackupError.importFailed("ditto exited \(status)")
        }
    }

    private static func findFile(named name: String, under root: URL) -> URL? {
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent == name { return url }
        }
        return nil
    }

    private static func findDirectory(named name: String, under root: URL) -> URL? {
        let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey]
        )
        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent == name {
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
                if values?.isDirectory == true { return url }
            }
        }
        return nil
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
