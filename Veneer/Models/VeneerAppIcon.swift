import AppKit
import Foundation

/// Built-in app icon options that users can choose for Veneer in Settings.
enum VeneerAppIcon: String, CaseIterable, Identifiable, Codable {
    case craftingMat = "crafting_mat"
    case workbench = "workbench"
    case handPlane = "hand_plane"

    static let defaultIcon: VeneerAppIcon = .craftingMat
    static let defaultsKey = "veneer.appIcon"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .craftingMat: return "Crafting Mat"
        case .workbench: return "Workbench"
        case .handPlane: return "Hand Plane"
        }
    }

    var subtitle: String {
        switch self {
        case .craftingMat: return "Default"
        case .workbench: return "Veneer Table"
        case .handPlane: return "Bench & Plane"
        }
    }

    var resourceName: String {
        switch self {
        case .craftingMat: return "VeneerCraftingMat"
        case .workbench: return "VeneerWorkbench"
        case .handPlane: return "VeneerHandPlane"
        }
    }

    @MainActor
    private static var cachedImages: [VeneerAppIcon: NSImage] = [:]

    @MainActor
    func loadNSImage() -> NSImage? {
        if let cached = Self.cachedImages[self] {
            return cached
        }
        let url = Bundle.main.url(forResource: resourceName, withExtension: "icns")
            ?? Bundle.main.url(forResource: resourceName, withExtension: "icns", subdirectory: "AppIcons")
        if let url, let image = NSImage(contentsOf: url), image.isValid {
            if image.size.width < 1 || image.size.height < 1 {
                image.size = NSSize(width: 512, height: 512)
            }
            Self.cachedImages[self] = image
            return image
        }
        if self == .defaultIcon {
            return NSImage(named: NSImage.applicationIconName)
        }
        return nil
    }

    static func savedSelection(in defaults: UserDefaults = .standard) -> VeneerAppIcon {
        guard let raw = defaults.string(forKey: defaultsKey),
              let icon = VeneerAppIcon(rawValue: raw) else {
            return .defaultIcon
        }
        return icon
    }

    /// Updates Veneer's running Dock icon immediately and best-effort syncs
    /// the `.app` bundle Finder icon when running from a writable bundle.
    @MainActor
    static func apply(_ icon: VeneerAppIcon, syncBundleIcon: Bool = true) {
        if let image = icon.loadNSImage() {
            NSApplication.shared.applicationIconImage = image
        }

        guard syncBundleIcon else { return }
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app" else { return }

        if icon == .defaultIcon {
            if IconApplier.hasCustomIconMarker(at: bundleURL) {
                _ = NSWorkspace.shared.setIcon(nil, forFile: bundleURL.path, options: [])
                NSWorkspace.shared.noteFileSystemChanged(bundleURL.path)
            }
        } else if let image = icon.loadNSImage() {
            if NSWorkspace.shared.setIcon(image, forFile: bundleURL.path, options: []) {
                NSWorkspace.shared.noteFileSystemChanged(bundleURL.path)
            }
        }
    }
}
