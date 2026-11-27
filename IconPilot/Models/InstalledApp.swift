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

    var displayVersion: String {
        version.map { "v\($0)" } ?? ""
    }

    func currentIcon(size: CGFloat = 64) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: path.path)
        icon.size = NSSize(width: size, height: size)
        return icon
    }
}
