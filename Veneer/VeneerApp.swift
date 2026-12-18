import AppKit
import SwiftUI

final class VeneerAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let saved = VeneerAppIcon.savedSelection()
        VeneerAppIcon.apply(saved, syncBundleIcon: false)
    }
}

@main
struct VeneerApp: App {
    @NSApplicationDelegateAdaptor(VeneerAppDelegate.self) private var appDelegate
    @StateObject private var library = AppLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .frame(minWidth: 980, minHeight: 600)
                .tint(Theme.accentBlue)
        }
        .defaultSize(width: 1120, height: 700)
        .windowToolbarStyle(.unified)
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Veneer") { AboutVeneer.show() }
                UpdateButton()
            }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("Refresh Apps") {
                    library.refreshApps()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Undo Last Icon Change") {
                    library.undoLastChange()
                }
                .keyboardShortcut("z", modifiers: [.command])
                .disabled(!library.canUndo || library.isApplying)

                Button("Refinish Dock") {
                    library.refinishDock()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])

                Button("Re-apply All Icons") {
                    library.reapplyAllCustomizations()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(library.store.items.isEmpty || library.isApplying)

                if library.pendingCount > 0 {
                    Button("Apply Pending (\(library.pendingCount))") {
                        library.reapplyPendingCustomizations()
                    }
                    .disabled(library.isApplying)
                }

                Divider()

                Button("Export Backup…") {
                    library.exportBackup()
                }
                .disabled(library.store.items.isEmpty && library.store.profiles.isEmpty)

                Button("Import Backup…") {
                    library.showBackupImporter = true
                }
            }
        }

        MenuBarExtra {
            MenuBarQuickMenu()
                .environmentObject(library)
        } label: {
            if library.pendingCount > 0 {
                Label("Veneer (\(library.pendingCount))", systemImage: "paintbrush.pointed.fill")
            } else {
                Label("Veneer", systemImage: "paintbrush.pointed")
            }
        }

        Settings {
            SettingsView()
                .environmentObject(library)
                .frame(width: 520, height: 640)
        }
    }
}

struct MenuBarQuickMenu: View {
    @EnvironmentObject private var library: AppLibraryViewModel

    var body: some View {
        Group {
            Button("Open Veneer") {
                library.openMainWindow()
            }

            Divider()

            if library.pendingCount > 0 {
                Button("Apply Pending (\(library.pendingCount))") {
                    library.reapplyPendingCustomizations()
                }
                .disabled(library.isApplying)
            }

            Button("Re-apply All") {
                library.reapplyAllCustomizations()
            }
            .disabled(library.store.items.isEmpty || library.isApplying)

            Button("Undo Last Change") {
                library.undoLastChange()
            }
            .disabled(!library.canUndo || library.isApplying)

            Button(
                library.dockAppsNeedingRefinish.isEmpty
                    ? "Show Dock"
                    : "Refinish Dock (\(library.dockAppsNeedingRefinish.count))"
            ) {
                library.refinishDock()
                library.openMainWindow()
            }

            if let last = library.lastSelectedApp ?? library.selectedApp {
                Divider()
                Button("Open \(last.name)") {
                    library.selectedAppIDs = [last.id]
                    library.openMainWindow()
                    library.selectAppIDs([last.id])
                }
                if last.isCustomized {
                    Button("Re-apply \(last.name)") {
                        library.reapplyCustomization(for: last)
                    }
                    .disabled(library.isApplying)
                }
            }

            if !library.store.profiles.isEmpty {
                Divider()
                Menu("Profiles") {
                    ForEach(library.store.profiles) { profile in
                        Button(profile.name) {
                            library.applyProfile(profile)
                        }
                    }
                }
            }

            Divider()

            Button("About Veneer") { AboutVeneer.show() }
            UpdateButton()
            Button("Quit Veneer") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            library.startIfNeeded()
        }
    }
}

private struct AboutVeneer: View {
    @MainActor private static let panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.title = "About Veneer"
        panel.isReleasedWhenClosed = false
        return panel
    }()

    @MainActor static func show() {
        let content = NSHostingView(rootView: AboutVeneer())
        panel.contentView = content
        panel.setContentSize(content.fittingSize)
        if !panel.isVisible { panel.center() }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    private let repo = URL(string: "https://github.com/nuhrds01-cmd/Veneer")!
    private let privacy = URL(string: "https://nulltty.dev/privacy")!
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    private let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 104, height: 104)
            VStack(spacing: 4) {
                Text("Veneer").font(.largeTitle.bold())
                Text("Version \(version) (\(build))").foregroundStyle(.secondary).textSelection(.enabled)
            }
            Text("Give your Dock a new finish. Try icons together, apply them in one batch, and save a profile for each look.")
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            GroupBox("What’s new in 1.2") {
                VStack(alignment: .leading, spacing: 9) {
                    Label("Compare your Dock before and after a change.", systemImage: "dock.rectangle")
                    Label("Filter by creator or color and sort by downloads.", systemImage: "magnifyingglass")
                    Label("Make custom launchers for protected apps like Terminal.", systemImage: "lock")
                    Label("Use Icon Health to find and repair missing icons.", systemImage: "heart.text.square")
                    Label("Refresh Dock icons automatically after a swap.", systemImage: "arrow.triangle.2.circlepath")
                }
                .font(.callout).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(6)
            }
            UpdateButton()
            Text("Created by Stephen Castel").font(.headline)
            Divider()
            Link("nuhrds01-cmd/Veneer on GitHub", destination: repo)
            HStack(spacing: 18) {
                Link("Releases", destination: repo.appendingPathComponent("releases"))
                Link("Report an issue", destination: repo.appendingPathComponent("issues/new"))
                Link("MIT License", destination: repo.appendingPathComponent("blob/main/LICENSE"))
                Link("Privacy", destination: privacy)
            }.font(.callout)
            Text("Community icons by creators on [macOSicons](https://macosicons.com).")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(22).frame(width: 440).fixedSize()
    }
}

private struct UpdateButton: View {
    @ObservedObject private var checker = UpdateChecker.shared

    var body: some View {
        Button(checker.checking ? "Checking for Updates…" : "Check for Updates…") {
            Task { await checker.check() }
        }.disabled(checker.checking)
    }
}

@MainActor
private final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published private(set) var checking = false

    struct Release: Decodable {
        let tag_name: String
    }

    static func isNewer(_ tag: String, than installed: String) throws -> Bool {
        func components(_ value: String) throws -> [Int] {
            let version = value.lowercased().hasPrefix("v") ? String(value.dropFirst()) : value
            let parts = version.split(separator: ".", omittingEmptySubsequences: false)
            guard (1...3).contains(parts.count) else { throw URLError(.cannotParseResponse) }
            var numbers = try parts.map { part -> Int in
                guard part.allSatisfy({ $0.isNumber }), let n = Int(part) else {
                    throw URLError(.cannotParseResponse)
                }
                return n
            }
            while numbers.count < 3 { numbers.append(0) }
            return numbers
        }
        return try components(installed).lexicographicallyPrecedes(components(tag))
    }

    func check() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        let alert = NSAlert()
        let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        var offerRelease = false
        do {
            let endpoint = URL(string: "https://api.github.com/repos/nuhrds01-cmd/Veneer/releases/latest")!
            var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            request.setValue("Veneer/" + installed, forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let tag = try JSONDecoder().decode(Release.self, from: data).tag_name
            if try Self.isNewer(tag, than: installed) {
                alert.messageText = "Veneer \(tag) is available"
                alert.informativeText = "You have version \(installed). View the release notes and download the update on GitHub."
                offerRelease = true
            } else {
                alert.messageText = "Veneer is up to date"
                alert.informativeText = "Installed version \(installed) · Latest release \(tag)"
            }
        } catch {
            alert.messageText = "Couldn’t check for updates"
            alert.informativeText = "Try again later or check GitHub Releases directly.\n\n" + error.localizedDescription
            offerRelease = true
        }
        if offerRelease { alert.addButton(withTitle: "View on GitHub") }
        alert.addButton(withTitle: offerRelease ? "Cancel" : "OK")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn && offerRelease {
            NSWorkspace.shared.open(URL(string: "https://github.com/nuhrds01-cmd/Veneer/releases/latest")!)
        }
    }
}
