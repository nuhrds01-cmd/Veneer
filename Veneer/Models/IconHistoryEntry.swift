import Foundation

/// One step in the apply/restore undo stack.
struct IconHistoryEntry: Codable, Identifiable, Hashable {
    let id: String
    let timestamp: Date
    let appPath: String
    let appName: String
    /// Customization before the action (`nil` if the app had the factory icon).
    let previous: IconCustomization?
    /// Customization after the action (`nil` if the action restored the original).
    let next: IconCustomization?
    let kind: Kind

    enum Kind: String, Codable {
        case applyRemote
        case applyImport
        case restore
        case undo
        case profileSwitch
        case importBackup
    }

    init(
        id: String = UUID().uuidString,
        timestamp: Date = Date(),
        appPath: String,
        appName: String,
        previous: IconCustomization?,
        next: IconCustomization?,
        kind: Kind
    ) {
        self.id = id
        self.timestamp = timestamp
        self.appPath = appPath
        self.appName = appName
        self.previous = previous
        self.next = next
        self.kind = kind
    }

    var summary: String {
        switch kind {
        case .applyRemote, .applyImport:
            return "Applied icon to \(appName)"
        case .restore:
            return "Restored \(appName)"
        case .undo:
            return "Undid change on \(appName)"
        case .profileSwitch:
            return "Profile change on \(appName)"
        case .importBackup:
            return "Imported backup for \(appName)"
        }
    }
}
