import AppKit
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
                .frame(width: 520, height: 520)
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

            Button("Quit Veneer") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            library.startIfNeeded()
        }
    }
}
