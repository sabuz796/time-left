import SwiftUI

/// Panel spacing.
enum Pad {
    static let outer: CGFloat = 20
    static let gap: CGFloat = 16
    static let row: CGFloat = 8
}

extension Scope {
    /// The palette. Light-mode colours are at least 3:1 on white.
    var color: Color {
        switch self {
        case .day: adaptive(light: 0x5296D3, dark: 0x7BB8E8)
        case .week: adaptive(light: 0x9B7EBD, dark: 0xB39DDB)
        case .month: adaptive(light: 0x46A268, dark: 0x8FD4A8)
        case .year: adaptive(light: 0xE0675A, dark: 0xFFB3A1)
        case .timer: adaptive(light: 0xCD7F10, dark: 0xF7C56B)
        }
    }

    /// Follows the system theme, even when it changes while the app runs.
    private func adaptive(light: Int, dark: Int) -> Color {
        func rgb(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                    green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255,
                    alpha: 1)
        }
        return Color(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? rgb(dark)
                : rgb(light)
        })
    }
}

extension View {
    /// The grey capsule shared by the footer buttons and "Check for updates now".
    func greyCapsule(_ strength: Double = 0.07) -> some View {
        font(.callout)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.primary.opacity(strength)))
            .contentShape(Capsule())
    }
}

extension ShapeStyle where Self == Color {
    /// Grey text at 5:1 or better. The system's .secondary is only 3.95:1 on
    /// white, too faint at the panel's small sizes.
    static var quiet: Color { .primary.opacity(0.7) }
}

/// Press, hover and disabled states: `.plain` has none, and the system styles
/// draw their own bezel over our capsules.
struct CapsulePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.55 : hovering ? 0.8 : 1)
                .onHover { hovering = $0 }
        }
    }
}
