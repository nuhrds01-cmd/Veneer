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

            VStack(alignment: .leading, spacing: 3) {
                Text(app.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if app.isInDock {
                        Image(systemName: "dock.rectangle")
                        Text("Dock")
                    }
                    if app.isCustomized {
                        if app.isInDock {
                            Text("·")
                        }
                        Image(systemName: "sparkles")
                        Text("Custom")
                    }
                    if !app.isInDock && !app.isCustomized, !app.displayVersion.isEmpty {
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
