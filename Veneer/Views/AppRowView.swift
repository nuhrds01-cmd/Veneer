import SwiftUI

struct AppRowView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    private var needsRefinish: Bool { library.needsDockRefinish(app) }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: library.displayIcon(for: app, size: Theme.sidebarIconSize))
                .resizable()
                .interpolation(.high)
                .frame(width: Theme.sidebarIconSize, height: Theme.sidebarIconSize)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            needsRefinish ? Theme.accentBlue.opacity(0.85) : Color.clear,
                            lineWidth: needsRefinish ? 1.5 : 0
                        )
                }
                .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                .overlay(alignment: .topTrailing) {
                    if library.isFavorite(app) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.yellow)
                            .offset(x: 4, y: -4)
                    }
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(app.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if app.requiresLauncher {
                        Image(systemName: "lock.fill").help("Protected app · uses a launcher")
                    }
                    if library.isPending(app) {
                        Image(systemName: "exclamationmark.circle.fill")
                        Text("Pending")
                    } else if needsRefinish {
                        Image(systemName: "paintbrush.pointed")
                        Text("Needs finish")
                            .foregroundStyle(Theme.accentBlue)
                    } else if app.isInDock {
                        Image(systemName: "dock.rectangle")
                        Text("Dock")
                    }
                    if app.isCustomized {
                        if app.isInDock || library.isPending(app) || needsRefinish {
                            Text("·")
                        }
                        Image(systemName: "sparkles")
                        Text(app.requiresLauncher ? "Launcher" : "Custom")
                    }
                    if let count = library.replacementCount(for: app), count > 0 {
                        if app.isCustomized || app.isInDock || library.isPending(app) || needsRefinish {
                            Text("·")
                        }
                        Text("\(count)")
                            .foregroundStyle(Theme.accentBlue)
                    }
                    if !app.isInDock && !app.isCustomized && !library.isPending(app),
                       library.replacementCount(for: app) == nil,
                       !app.displayVersion.isEmpty {
                        Text(app.displayVersion)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .opacity(app.isHidden ? 0.5 : 1)
    }
}
