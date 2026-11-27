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
            return "macOS refused to set the icon for \(path). Try granting Full Disk Access to IconPilot in System Settings › Privacy & Security."
        case .bookmarkResolveFailed:
            return "Could not resolve the saved imported icon."
        }
    }
}

enum IconApplier {
    @MainActor
    static func apply(image: NSImage, to appURL: URL) throws {
        let ok = NSWorkspace.shared.setIcon(image, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }
        // Nudge Finder / Dock to refresh
        NSWorkspace.shared.noteFileSystemChanged(appURL.path)
    }

    @MainActor
    static func restoreDefault(for appURL: URL) throws {
        let ok = NSWorkspace.shared.setIcon(nil, forFile: appURL.path, options: [])
        guard ok else {
            throw IconApplyError.setIconFailed(appURL.lastPathComponent)
        }
        NSWorkspace.shared.noteFileSystemChanged(appURL.path)
    }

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
}
