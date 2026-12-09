import Foundation

struct RemoteIcon: Identifiable, Hashable, Codable {
    let id: String
    let appName: String
    let lowResPngUrl: String?
    let icnsUrl: String?
    let iOSUrl: String?
    let category: String?
    let credit: String?
    let creditUrl: String?
    let downloads: Int?

    var previewURL: URL? {
        if let lowResPngUrl, let url = URL(string: lowResPngUrl) {
            return url
        }
        if let iOSUrl, let url = URL(string: iOSUrl) {
            return url
        }
        return nil
    }

    var downloadURL: URL? {
        if let icnsUrl, let url = URL(string: icnsUrl) {
            return url
        }
        return previewURL
    }

    var attribution: String {
        if let credit, !credit.isEmpty {
            return "by \(credit) · macOSicons"
        }
        return "macOSicons"
    }
}

struct IconSearchResponse: Codable {
    let hits: [RemoteIconHit]
    let query: String?
    let totalHits: Int?
    let limit: Int?
    let offset: Int?
    let page: Int?
    let totalPages: Int?
}

/// Flexible decoding for macosicons.com search hits.
struct RemoteIconHit: Codable {
    let appName: String?
    let name: String?
    let lowResPngUrl: String?
    let icnsUrl: String?
    let iOSUrl: String?
    let iosUrl: String?
    let category: String?
    let credit: String?
    let uploadedBy: String?
    let creditUrl: String?
    let downloads: Int?
    let id: String?
    let objectID: String?

    func asRemoteIcon() -> RemoteIcon {
        let resolvedName = appName ?? name ?? "Icon"
        // Stable fallback — avoid UUID so ForEach identity stays consistent across reloads.
        let resolvedID = id ?? objectID ?? "\(resolvedName)|\(icnsUrl ?? lowResPngUrl ?? iOSUrl ?? iosUrl ?? resolvedName)"
        return RemoteIcon(
            id: resolvedID,
            appName: resolvedName,
            lowResPngUrl: lowResPngUrl,
            icnsUrl: icnsUrl,
            iOSUrl: iOSUrl ?? iosUrl,
            category: category,
            credit: credit ?? uploadedBy,
            creditUrl: creditUrl,
            downloads: downloads
        )
    }
}
