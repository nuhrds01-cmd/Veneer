import Foundation

struct IconCustomization: Codable, Identifiable, Hashable {
    var id: String { appPath }
    let appPath: String
    let bundleIdentifier: String?
    let appName: String
    let source: Source
    let appliedAt: Date
    let remoteIconID: String?
    let credit: String?
    let localIconBookmark: Data?

    enum Source: String, Codable {
        case remote
        case imported
    }
}
