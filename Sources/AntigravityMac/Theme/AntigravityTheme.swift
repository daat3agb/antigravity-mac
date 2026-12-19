import SwiftUI
import AppKit

/// Official Google Antigravity 2.42 Design Tokens
/// Exact hexes from Official Appearance Settings:
/// Light: Bg #FFFFFF, Fg #0A0A0C, Accent #2F75C3
/// Dark:  Bg #070708, Fg #FFFFFF, Accent #2F71E3
struct AgyPalette {
    let isDark: Bool
    var strongContrast: Bool = false

    // Surfaces
    var canvasBg: Color { isDark ? Color(hex: 0x070708) : Color(hex: 0xFFFFFF) }
    var sidebarBg: Color { isDark ? Color(hex: 0x101114) : Color(hex: 0xF7F7F8) }
    var modalSidebarBg: Color { isDark ? Color(hex: 0x131418) : Color(hex: 0xF6F7F9) }
    var panelBg: Color { isDark ? Color(hex: 0x111216) : Color(hex: 0xFAFAFB) }
    var surface: Color { isDark ? Color(hex: 0x191B20) : Color(hex: 0xF3F4F6) }
    var surfaceElevated: Color { isDark ? Color(hex: 0x1B1D23) : Color(hex: 0xFFFFFF) }
    var surfaceHover: Color { isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.042) }
    var surfaceSelected: Color { isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.065) }
    var userBubbleBg: Color { isDark ? Color(hex: 0x20232B) : Color(hex: 0xF2F3F5) }
    var codeBg: Color { isDark ? Color(hex: 0x0D0F13) : Color(hex: 0xF6F8FA) }
    var codeHeaderBg: Color { isDark ? Color(hex: 0x16181F) : Color(hex: 0xECEFF4) }
    var modalBackdrop: Color { Color.black.opacity(isDark ? 0.52 : 0.28) }

    // Hairlines & Borders
    var hairline: Color {
        if strongContrast {
            return isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)
        }
        return isDark ? Color.white.opacity(0.085) : Color.black.opacity(0.075)
    }
    var borderStrong: Color {
        if strongContrast {
            return isDark ? Color.white.opacity(0.26) : Color.black.opacity(0.22)
        }
        return isDark ? Color.white.opacity(0.15) : Color.black.opacity(0.125)
    }

    // Text
    var textPrimary: Color { isDark ? Color(hex: 0xFFFFFF) : Color(hex: 0x0A0A0C) }
    var textSecondary: Color { isDark ? Color(hex: 0xA1A6B2) : Color(hex: 0x5E626A) }
    var textMuted: Color { isDark ? Color(hex: 0x6E7380) : Color(hex: 0x8A8F99) }

    // Brand Accents (Exact Official Antigravity Hexes)
    var accent: Color { isDark ? Color(hex: 0x2F71E3) : Color(hex: 0x2F75C3) }
    var softBlueBg: Color { isDark ? Color(hex: 0x162236) : Color(hex: 0xF3F7FD) }
    var softBlueBorder: Color { isDark ? Color(hex: 0x2F71E3).opacity(0.45) : Color(hex: 0xC8DCF5) }
    var ctaBg: Color { isDark ? Color(hex: 0xFFFFFF) : Color(hex: 0x0A0A0C) }
    var ctaFg: Color { isDark ? Color(hex: 0x070708) : Color(hex: 0xFFFFFF) }
    var green: Color { isDark ? Color(hex: 0x34D399) : Color(hex: 0x4E8E3E) }
    var amber: Color { isDark ? Color(hex: 0xFBBF24) : Color(hex: 0xD97706) }
    var red: Color { isDark ? Color(hex: 0xF87171) : Color(hex: 0xE25041) }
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

/// Pure SwiftUI vector spinner (avoids macOS 12 AppKit NSProgressIndicator intrinsicLayoutTraits crash inside LazyVStack/ScrollView).
struct AgySpinner: View {
    @Environment(\.agyPalette) var palette
    var size: CGFloat = 13
    var lineWidth: CGFloat = 1.8
    @State private var spinning = false

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.72)
            .stroke(palette.textMuted, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .onAppear {
                withAnimation(.linear(duration: 0.85).repeatForever(autoreverses: false)) {
                    spinning = true
                }
            }
    }
}
