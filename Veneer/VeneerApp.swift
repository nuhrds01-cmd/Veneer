import SwiftUI

@main
struct VeneerApp: App {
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
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("Refresh Apps") {
                    library.refreshApps()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(library)
                .frame(width: 480, height: 360)
        }
    }
}
