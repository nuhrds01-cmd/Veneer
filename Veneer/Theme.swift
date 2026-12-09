import SwiftUI
import AppKit

/// Veneer visual language — brushed silver + royal glass blue on midnight charcoal,
/// tuned for macOS dark mode while staying readable in Light Mode.
enum Theme {
    static let iconCorner: CGFloat = 18
    static let appIconCorner: CGFloat = 20
    static let galleryIconSize: CGFloat = 104
    static let sidebarIconSize: CGFloat = 40
    static let contentInset: CGFloat = 28

    /// Royal blue from the Veneer mark (~#2B59FF).
    static let accentBlue = Color(red: 0.169, green: 0.349, blue: 1.0)
    /// Deep violet-blue glass (~#4D20B2).
    static let glassViolet = Color(red: 0.302, green: 0.125, blue: 0.698)
    /// Cool brushed silver.
    static let silver = Color(red: 0.72, green: 0.74, blue: 0.78)
    /// Midnight charcoal base (~#121217).
    static let midnight = Color(red: 0.071, green: 0.071, blue: 0.090)

    static var contentBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            LinearGradient(
                colors: [
                    midnight.opacity(0.55),
                    accentBlue.opacity(0.06),
                    glassViolet.opacity(0.05),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(0.85)
            // Subtle blueprint grid — left-leaning like the icon
            GeometryReader { geo in
                Path { path in
                    let step: CGFloat = 24
                    for x in stride(from: 0, through: geo.size.width, by: step) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                    for y in stride(from: 0, through: geo.size.height, by: step) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(silver.opacity(0.04), lineWidth: 0.5)
            }
            .allowsHitTesting(false)
        }
    }

    static var panelFill: Color {
        Color(nsColor: .controlBackgroundColor).opacity(0.45)
    }

    static var hairline: Color {
        silver.opacity(0.22)
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentBlue, glassViolet],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension View {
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
                    .strokeBorder(
                        LinearGradient(
                            colors: [Theme.silver.opacity(0.35), Theme.accentBlue.opacity(0.25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.6
                    )
            }
    }
}
