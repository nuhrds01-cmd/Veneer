import SwiftUI

struct AppRowView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: library.displayIcon(for: app, size: Theme.sidebarIconSize))
                .resizable()
                .interpolation(.high)
                .frame(width: Theme.sidebarIconSize, height: Theme.sidebarIconSize)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                    if library.isPending(app) {
                        Image(systemName: "exclamationmark.circle.fill")
                        Text("Pending")
                    } else if app.isInDock {
                        Image(systemName: "dock.rectangle")
                        Text("Dock")
                    }
                    if app.isCustomized {
                        if app.isInDock || library.isPending(app) {
                            Text("·")
                        }
                        Image(systemName: "sparkles")
                        Text("Custom")
                    }
                    if let count = library.replacementCount(for: app), count > 0 {
                        if app.isCustomized || app.isInDock || library.isPending(app) {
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
