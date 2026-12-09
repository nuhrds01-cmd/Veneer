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
    /// Saved download URL so re-apply does not depend on search ranking.
    var remoteDownloadURL: String?
    /// App Contents/Info.plist mtime when the icon was applied (update detection).
    var appContentModDate: Date?

    enum Source: String, Codable {
        case remote
        case imported
    }

    enum CodingKeys: String, CodingKey {
        case appPath, bundleIdentifier, appName, source, appliedAt
        case remoteIconID, credit, localIconBookmark
        case remoteDownloadURL, appContentModDate
    }

    init(
        appPath: String,
        bundleIdentifier: String?,
        appName: String,
        source: Source,
        appliedAt: Date,
        remoteIconID: String?,
        credit: String?,
        localIconBookmark: Data?,
        remoteDownloadURL: String? = nil,
        appContentModDate: Date? = nil
    ) {
        self.appPath = appPath
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.source = source
        self.appliedAt = appliedAt
        self.remoteIconID = remoteIconID
        self.credit = credit
        self.localIconBookmark = localIconBookmark
        self.remoteDownloadURL = remoteDownloadURL
        self.appContentModDate = appContentModDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appPath = try c.decode(String.self, forKey: .appPath)
        bundleIdentifier = try c.decodeIfPresent(String.self, forKey: .bundleIdentifier)
        appName = try c.decode(String.self, forKey: .appName)
        source = try c.decode(Source.self, forKey: .source)
        appliedAt = try c.decode(Date.self, forKey: .appliedAt)
        remoteIconID = try c.decodeIfPresent(String.self, forKey: .remoteIconID)
        credit = try c.decodeIfPresent(String.self, forKey: .credit)
        localIconBookmark = try c.decodeIfPresent(Data.self, forKey: .localIconBookmark)
        remoteDownloadURL = try c.decodeIfPresent(String.self, forKey: .remoteDownloadURL)
        appContentModDate = try c.decodeIfPresent(Date.self, forKey: .appContentModDate)
    }
}
