import SwiftUI

@main
struct IconPilotApp: App {
    @StateObject private var library = AppLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .frame(minWidth: 920, minHeight: 560)
        }
        .defaultSize(width: 1100, height: 680)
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
                .frame(width: 460, height: 320)
        }
    }
}
