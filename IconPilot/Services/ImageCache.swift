import AppKit
import Foundation

@MainActor
final class ImageCache: ObservableObject {
    static let shared = ImageCache()

    private var memory: [URL: NSImage] = [:]
    private var inflight: [URL: Task<NSImage?, Never>] = [:]

    func image(for url: URL?) async -> NSImage? {
        guard let url else { return nil }
        if let cached = memory[url] { return cached }

        if let existing = inflight[url] {
            return await existing.value
        }

        let task = Task<NSImage?, Never> {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                return NSImage(data: data)
            } catch {
                return nil
            }
        }
        inflight[url] = task
        let image = await task.value
        inflight[url] = nil
        if let image {
            memory[url] = image
        }
        return image
    }

    func clear() {
        memory.removeAll()
    }
}
