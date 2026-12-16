import AppKit
import Foundation

struct InstalledApp: Identifiable, Hashable {
    let id: String
    let name: String
    let bundleIdentifier: String?
    let path: URL
    let version: String?
    var isInDock: Bool
    var isCustomized: Bool
    var isHidden: Bool

    var requiresLauncher: Bool { SystemLauncher.required(for: path) }

    var displayVersion: String {
        version.map { "v\($0)" } ?? ""
    }

    func currentIcon(size: CGFloat = 64) -> NSImage {
        let source = requiresLauncher && SystemLauncher.exists(for: path) ? SystemLauncher.url(for: path) : path
        let icon = NSWorkspace.shared.icon(forFile: source.path)
        icon.size = NSSize(width: size, height: size)
        return icon
    }
}
