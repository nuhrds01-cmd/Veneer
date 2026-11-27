import SwiftUI

struct AppRowView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let app: InstalledApp

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: library.displayIcon(for: app, size: 36))
                .resizable()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if app.isInDock {
                        Label("Dock", systemImage: "dock.rectangle")
                            .labelStyle(.titleAndIcon)
                    }
                    if app.isCustomized {
                        Label("Custom", systemImage: "sparkles")
                            .labelStyle(.titleAndIcon)
                    }
                    if !app.displayVersion.isEmpty {
                        Text(app.displayVersion)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .opacity(app.isHidden ? 0.55 : 1)
    }
}
