import SwiftUI

/// Soft pastel sky with a few dreamy clouds. Calm enough for bedtime.
struct SkyBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Palette.skyTop.color, Palette.skyBottom.color], startPoint: .top, endPoint: .bottom)
                cloud(color: Palette.lavender.color, size: geo.size.width * 0.7, x: 0.15, y: 0.12, in: geo.size)
                cloud(color: Palette.mint.color, size: geo.size.width * 0.6, x: 0.9, y: 0.3, in: geo.size)
                cloud(color: Palette.peach.color, size: geo.size.width * 0.55, x: 0.2, y: 0.85, in: geo.size)
                cloud(color: Palette.sky.color, size: geo.size.width * 0.5, x: 0.85, y: 0.95, in: geo.size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func cloud(color: Color, size: CGFloat, x: CGFloat, y: CGFloat, in bounds: CGSize) -> some View {
        Circle()
            .fill(color.opacity(0.35))
            .frame(width: size, height: size)
            .blur(radius: size * 0.25)
            .position(x: bounds.width * x, y: bounds.height * y)
    }
}

/// Glow drawn behind the globe so it floats above the sky.
struct GlobeGlow: View {
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            RadialGradient(colors: [Color.white.opacity(0.9), Palette.sky.color.opacity(0.35), .clear],
                           center: .center, startRadius: side * 0.3, endRadius: side * 0.62)
                .frame(width: side * 1.3, height: side * 1.3)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        // Purely decorative and larger than its container: it must never swallow taps meant for the header.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
