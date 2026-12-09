import SwiftUI

/// Visual tokens tuned for macOS dark mode (Tahoe / Golden Gate era),
/// while still adapting cleanly to Light Mode via semantic colors.
enum Theme {
    static let iconCorner: CGFloat = 18
    static let appIconCorner: CGFloat = 20
    static let galleryIconSize: CGFloat = 104
    static let sidebarIconSize: CGFloat = 40
    static let contentInset: CGFloat = 28

    static var contentBackground: some View {
        Color(nsColor: .windowBackgroundColor)
    }

    static var panelFill: Color {
        Color(nsColor: .controlBackgroundColor).opacity(0.55)
    }

    static var hairline: Color {
        Color(nsColor: .separatorColor).opacity(0.55)
    }
}

extension View {
    /// Soft elevated surface for icon wells — reads well on dark glass-y windows.
    func iconWell(cornerRadius: CGFloat = Theme.iconCorner) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.panelFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
            }
    }

    func macPanel(cornerRadius: CGFloat = 14) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
            }
    }
}
