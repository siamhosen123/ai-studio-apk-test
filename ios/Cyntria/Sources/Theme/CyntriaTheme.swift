import SwiftUI

struct CyntriaPalette: Identifiable, Equatable {
    let id: Int
    let name: String
    let description: String
    let isDark: Bool
    let background: Color
    let surface: Color
    let surfaceVariant: Color
    let card: Color
    let border: Color
    let accent: Color
    let accentDark: Color
    let accentSoft: Color
    let blush: Color
    let textPrimary: Color
    let textSecondary: Color
    let textMuted: Color
    let chipBg: Color
    let chipBorder: Color
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum CyntriaPalettes {
    static let all: [CyntriaPalette] = [
        CyntriaPalette(
            id: 0,
            name: "Cyntria Aurora",
            description: "Midnight slate with electric cyan & royal blue",
            isDark: true,
            background: Color(hex: 0x080B12),
            surface: Color(hex: 0x0C101D),
            surfaceVariant: Color(hex: 0x131A2D),
            card: Color(hex: 0x0F1524),
            border: Color(hex: 0x1E293B),
            accent: Color(hex: 0x06B6D4),
            accentDark: Color(hex: 0x2563EB),
            accentSoft: Color(hex: 0x0E2A3A),
            blush: Color(hex: 0x091526),
            textPrimary: Color(hex: 0xF8FAFC),
            textSecondary: Color(hex: 0x94A3B8),
            textMuted: Color(hex: 0x64748B),
            chipBg: Color(hex: 0x131A2D),
            chipBorder: Color(hex: 0x22304A)
        ),
        CyntriaPalette(
            id: 1,
            name: "Cinema",
            description: "Deep black with classic cinema red",
            isDark: true,
            background: Color(hex: 0x0E0C0D),
            surface: Color(hex: 0x171415),
            surfaceVariant: Color(hex: 0x221D1E),
            card: Color(hex: 0x1C1819),
            border: Color(hex: 0x2F2829),
            accent: Color(hex: 0xE50914),
            accentDark: Color(hex: 0xB00610),
            accentSoft: Color(hex: 0x3A1416),
            blush: Color(hex: 0x1A1012),
            textPrimary: Color(hex: 0xF5F2F2),
            textSecondary: Color(hex: 0xB3AAAB),
            textMuted: Color(hex: 0x7D7476),
            chipBg: Color(hex: 0x221D1E),
            chipBorder: Color(hex: 0x3A3233)
        ),
        CyntriaPalette(
            id: 2,
            name: "Midnight",
            description: "Navy night with electric blue",
            isDark: true,
            background: Color(hex: 0x0B0F1A),
            surface: Color(hex: 0x121828),
            surfaceVariant: Color(hex: 0x1A2238),
            card: Color(hex: 0x161D2F),
            border: Color(hex: 0x26304A),
            accent: Color(hex: 0x3B82F6),
            accentDark: Color(hex: 0x1D4ED8),
            accentSoft: Color(hex: 0x14234A),
            blush: Color(hex: 0x0E1527),
            textPrimary: Color(hex: 0xEEF2FF),
            textSecondary: Color(hex: 0xA6B0C8),
            textMuted: Color(hex: 0x6F7A94),
            chipBg: Color(hex: 0x1A2238),
            chipBorder: Color(hex: 0x2A3552)
        ),
        CyntriaPalette(
            id: 3,
            name: "Emerald",
            description: "Dark forest with fresh green",
            isDark: true,
            background: Color(hex: 0x0A110E),
            surface: Color(hex: 0x101A15),
            surfaceVariant: Color(hex: 0x16241D),
            card: Color(hex: 0x14201A),
            border: Color(hex: 0x22342B),
            accent: Color(hex: 0x10B981),
            accentDark: Color(hex: 0x047857),
            accentSoft: Color(hex: 0x0F2A20),
            blush: Color(hex: 0x0C1712),
            textPrimary: Color(hex: 0xECFDF5),
            textSecondary: Color(hex: 0xA3B8AE),
            textMuted: Color(hex: 0x6B8076),
            chipBg: Color(hex: 0x16241D),
            chipBorder: Color(hex: 0x26392F)
        ),
        CyntriaPalette(
            id: 4,
            name: "Sunset",
            description: "Warm dusk with glowing orange",
            isDark: true,
            background: Color(hex: 0x120D0A),
            surface: Color(hex: 0x1B1410),
            surfaceVariant: Color(hex: 0x261C16),
            card: Color(hex: 0x211813),
            border: Color(hex: 0x3A2A20),
            accent: Color(hex: 0xF97316),
            accentDark: Color(hex: 0xC2410C),
            accentSoft: Color(hex: 0x3A1E0E),
            blush: Color(hex: 0x1A110B),
            textPrimary: Color(hex: 0xFFF4EC),
            textSecondary: Color(hex: 0xC2AFA3),
            textMuted: Color(hex: 0x8A766A),
            chipBg: Color(hex: 0x261C16),
            chipBorder: Color(hex: 0x3E2E24)
        ),
        CyntriaPalette(
            id: 5,
            name: "Royal",
            description: "Velvet dark with royal purple",
            isDark: true,
            background: Color(hex: 0x0F0B16),
            surface: Color(hex: 0x171122),
            surfaceVariant: Color(hex: 0x211932),
            card: Color(hex: 0x1C1529),
            border: Color(hex: 0x2F2542),
            accent: Color(hex: 0xA855F7),
            accentDark: Color(hex: 0x7E22CE),
            accentSoft: Color(hex: 0x2A1645),
            blush: Color(hex: 0x150F20),
            textPrimary: Color(hex: 0xF5EEFF),
            textSecondary: Color(hex: 0xB6A9C8),
            textMuted: Color(hex: 0x7D7092),
            chipBg: Color(hex: 0x211932),
            chipBorder: Color(hex: 0x352A4A)
        ),
        CyntriaPalette(
            id: 6,
            name: "Daylight",
            description: "Bright warm paper, ink text and red accents",
            isDark: false,
            background: Color(hex: 0xFBF7F6),
            surface: Color(hex: 0xFFFFFF),
            surfaceVariant: Color(hex: 0xF1EBEA),
            card: Color(hex: 0xFFFFFF),
            border: Color(hex: 0xE4DCDB),
            accent: Color(hex: 0xD70F1B),
            accentDark: Color(hex: 0xA80B14),
            accentSoft: Color(hex: 0xF9D9DB),
            blush: Color(hex: 0xF6E6E6),
            textPrimary: Color(hex: 0x16171B),
            textSecondary: Color(hex: 0x5E636E),
            textMuted: Color(hex: 0x8D919B),
            chipBg: Color(hex: 0xEFE8E7),
            chipBorder: Color(hex: 0xD9D0CF)
        )
    ]
}

final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()
    @Published var selectedIndex: Int {
        didSet {
            UserDefaults.standard.set(selectedIndex, forKey: "cyntria_theme_index")
        }
    }

    var palette: CyntriaPalette {
        let idx = max(0, min(selectedIndex, CyntriaPalettes.all.count - 1))
        return CyntriaPalettes.all[idx]
    }

    private init() {
        self.selectedIndex = UserDefaults.standard.integer(forKey: "cyntria_theme_index")
    }
}

struct AuroraBackgroundModifier: ViewModifier {
    let palette: CyntriaPalette

    func body(content: Content) -> some View {
        ZStack {
            palette.background.ignoresSafeArea()
            RadialGradient(
                colors: [palette.accent.opacity(palette.isDark ? 0.16 : 0.08), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [palette.accentDark.opacity(palette.isDark ? 0.18 : 0.06), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 480
            )
            .ignoresSafeArea()
            content
        }
    }
}

struct LiquidGlassModifier: ViewModifier {
    let palette: CyntriaPalette
    var cornerRadius: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.isDark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(palette.card.opacity(0.92)))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(palette.card.opacity(palette.isDark ? 0.55 : 0.3))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(palette.border.opacity(0.85), lineWidth: 1)
                    )
            )
    }
}

extension View {
    func cyntriaBackground(_ palette: CyntriaPalette) -> some View {
        modifier(AuroraBackgroundModifier(palette: palette))
    }

    func liquidGlass(_ palette: CyntriaPalette, cornerRadius: CGFloat = 18) -> some View {
        modifier(LiquidGlassModifier(palette: palette, cornerRadius: cornerRadius))
    }
}
