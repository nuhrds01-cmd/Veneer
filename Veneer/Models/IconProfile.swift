import Foundation

/// A named snapshot of icon customizations (a Dock “finish”).
struct IconProfile: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var createdAt: Date
    var updatedAt: Date
    /// Full customization records captured when the profile was saved.
    var items: [IconCustomization]

    init(
        id: String = UUID().uuidString,
        name: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        items: [IconCustomization]
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.items = items
    }
}
