import SwiftUI

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}

/// Latar aplikasi mengadopsi "lg-stage" 9router: gradien dasar, glow radial,
/// ornamen wallpaper (tile ikon tipis), dan vignette.
/// Mode gelap sengaja dibuat sedikit lebih gelap dari 9router (#1a1a1a → #111113).
struct AppBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                if colorScheme == .dark {
                    LinearGradient(
                        colors: [Color(hex: 0x111113), Color(hex: 0x0D0D0F), Color(hex: 0x0B0B0D)],
                        startPoint: .topLeading,
                        endPoint: .bottom
                    )
                    RadialGradient(
                        colors: [Color(red: 1.0, green: 0.69, blue: 0.36).opacity(0.12), .clear],
                        center: UnitPoint(x: 0.12, y: -0.08),
                        startRadius: 0,
                        endRadius: w * 0.95
                    )
                    RadialGradient(
                        colors: [Color.white.opacity(0.045), .clear],
                        center: UnitPoint(x: 1.0, y: 0.0),
                        startRadius: 0,
                        endRadius: w * 0.8
                    )
                    RadialGradient(
                        colors: [Color(red: 0.18, green: 0.83, blue: 0.75).opacity(0.07), .clear],
                        center: UnitPoint(x: 0.45, y: 1.12),
                        startRadius: 0,
                        endRadius: w * 0.8
                    )
                    ornament("bg-ornament-dark", tint: Color(hex: 0xB8B8B4), opacity: 0.06)
                    RadialGradient(
                        colors: [.clear, Color.black.opacity(0.42)],
                        center: .center,
                        startRadius: w * 0.45,
                        endRadius: w * 1.05
                    )
                } else {
                    LinearGradient(
                        colors: [Color(hex: 0xFBFBFA), Color(hex: 0xF4F4F2), Color(hex: 0xF7F7F5)],
                        startPoint: .topLeading,
                        endPoint: .bottom
                    )
                    RadialGradient(
                        colors: [Color.white.opacity(0.55), .clear],
                        center: UnitPoint(x: 1.02, y: 0.02),
                        startRadius: 0,
                        endRadius: w * 0.9
                    )
                    RadialGradient(
                        colors: [Color(red: 0.77, green: 0.71, blue: 0.99).opacity(0.14), .clear],
                        center: UnitPoint(x: 0.52, y: 1.10),
                        startRadius: 0,
                        endRadius: w * 0.85
                    )
                    ornament("bg-ornament-light", tint: Color(hex: 0x8C8C88), opacity: 0.08)
                    RadialGradient(
                        colors: [.clear, Color.black.opacity(0.08)],
                        center: .center,
                        startRadius: w * 0.5,
                        endRadius: w * 1.05
                    )
                }
            }
        }
        .ignoresSafeArea()
    }

    private func ornament(_ name: String, tint: Color, opacity: Double) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable(resizingMode: .tile)
            .foregroundStyle(tint)
            .opacity(opacity)
            .ignoresSafeArea()
    }
}
