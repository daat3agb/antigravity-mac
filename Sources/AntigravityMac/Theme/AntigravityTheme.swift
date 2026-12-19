import SwiftUI
import AppKit

/// Official Google Antigravity 2.0 Design Tokens (Light & Matte Dark `#121317`).
struct AgyPalette {
    let isDark: Bool

    // Surfaces
    var canvasBg: Color { isDark ? Color(hex: 0x121317) : Color(hex: 0xFFFFFF) }
    var sidebarBg: Color { isDark ? Color(hex: 0x16181D) : Color(hex: 0xF7F8FA) }
    var panelBg: Color { isDark ? Color(hex: 0x15171C) : Color(hex: 0xFAFAFC) }
    var surface: Color { isDark ? Color(hex: 0x1C1F26) : Color(hex: 0xF4F5F8) }
    var surfaceElevated: Color { isDark ? Color(hex: 0x1E2129) : Color(hex: 0xFFFFFF) }
    var surfaceHover: Color { isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045) }
    var surfaceSelected: Color { isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.065) }
    var userBubbleBg: Color { isDark ? Color(hex: 0x222630) : Color(hex: 0xF1F3F6) }
    var codeBg: Color { isDark ? Color(hex: 0x0E1014) : Color(hex: 0xF6F8FA) }
    var codeHeaderBg: Color { isDark ? Color(hex: 0x181B22) : Color(hex: 0xECEFF4) }

    // Hairlines & Borders
    var hairline: Color { isDark ? Color.white.opacity(0.085) : Color.black.opacity(0.075) }
    var borderStrong: Color { isDark ? Color.white.opacity(0.15) : Color.black.opacity(0.13) }

    // Text
    var textPrimary: Color { isDark ? Color(hex: 0xF5F7FA) : Color(hex: 0x141518) }
    var textSecondary: Color { isDark ? Color(hex: 0x9BA1AE) : Color(hex: 0x5F6368) }
    var textMuted: Color { isDark ? Color(hex: 0x6C727F) : Color(hex: 0x8E939E) }

    // Brand Accents (Google Blue + Minimalist Monochrome CTA)
    var accent: Color { isDark ? Color(hex: 0x4C8DFF) : Color(hex: 0x1A73E8) }
    var ctaBg: Color { isDark ? Color(hex: 0xFFFFFF) : Color(hex: 0x18191C) }
    var ctaFg: Color { isDark ? Color(hex: 0x121317) : Color(hex: 0xFFFFFF) }
    var green: Color { isDark ? Color(hex: 0x34D399) : Color(hex: 0x1E8E3E) }
    var amber: Color { isDark ? Color(hex: 0xFBBF24) : Color(hex: 0xD97706) }
    var red: Color { isDark ? Color(hex: 0xF87171) : Color(hex: 0xD93025) }
    var purple: Color { isDark ? Color(hex: 0xA78BFA) : Color(hex: 0x7C3AED) }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

private struct AgyPaletteKey: EnvironmentKey {
    static let defaultValue = AgyPalette(isDark: false)
}

extension EnvironmentValues {
    var agyPalette: AgyPalette {
        get { self[AgyPaletteKey.self] }
        set { self[AgyPaletteKey.self] = newValue }
    }
}

/// Clean Antigravity pill button / menu label styling (zero clunky system bevels).
struct AgyPillLabel: View {
    @Environment(\.agyPalette) var palette
    var icon: String? = nil
    var text: String
    var showChevron: Bool = false
    var tint: Color? = nil
    var active: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(tint ?? (active ? palette.accent : palette.textSecondary))
            }
            Text(text)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundColor(tint ?? (active ? palette.accent : palette.textPrimary))
                .lineLimit(1)
            if showChevron {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(palette.textMuted)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(active ? (tint ?? palette.accent).opacity(0.12) : palette.surfaceHover)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(active ? (tint ?? palette.accent).opacity(0.28) : Color.clear, lineWidth: 1)
        )
    }
}

/// Subtle hoverable row modifier for macOS lists.
struct AgyHoverRow: ViewModifier {
    @Environment(\.agyPalette) var palette
    let isSelected: Bool
    var cornerRadius: CGFloat = 8
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(isSelected ? palette.surfaceSelected : (isHovered ? palette.surfaceHover : Color.clear))
            )
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

extension View {
    func agyHoverRow(isSelected: Bool = false, cornerRadius: CGFloat = 8) -> some View {
        modifier(AgyHoverRow(isSelected: isSelected, cornerRadius: cornerRadius))
    }
}
