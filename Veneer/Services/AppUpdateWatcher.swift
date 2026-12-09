import AppKit
import Foundation

/// Watches Applications folders and notifies when something changes so Veneer
/// can detect cleared custom icons (typical after an app update).
@MainActor
final class AppUpdateWatcher {
    typealias ChangeHandler = () -> Void

    private var sources: [DispatchSourceFileSystemObject] = []
    private var debounceTask: Task<Void, Never>?
    private let onDirectoriesChanged: ChangeHandler

    init(onDirectoriesChanged: @escaping ChangeHandler) {
        self.onDirectoriesChanged = onDirectoriesChanged
    }

    func start(roots: [URL]) {
        stop()
        for root in roots.map(\.standardizedFileURL) {
            guard FileManager.default.fileExists(atPath: root.path) else { continue }
            let fd = open(root.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .rename, .delete, .extend, .attrib],
                queue: DispatchQueue.global(qos: .utility)
            )
            source.setEventHandler { [weak self] in
                Task { @MainActor in
                    self?.scheduleNotify()
                }
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            sources.append(source)
        }
        scheduleNotify()
    }

    func stop() {
        debounceTask?.cancel()
        debounceTask = nil
        for source in sources {
            source.cancel()
        }
        sources.removeAll()
    }

    func refreshSoon() {
        scheduleNotify()
    }

    /// App paths that have a saved customization but no Finder custom-icon marker.
    static func pendingAppPaths(customizations: [String: IconCustomization]) -> [String] {
        customizations.keys.filter { path in
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path) else { return false }
            return !IconApplier.hasCustomIconMarker(at: url)
        }
        .sorted()
    }

    private func scheduleNotify() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            onDirectoriesChanged()
        }
    }
}
