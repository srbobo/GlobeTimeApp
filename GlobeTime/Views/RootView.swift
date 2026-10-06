import SwiftUI

struct RootView: View {
    @State private var model = AppModel()

    var body: some View {
        ZStack {
            SkyBackground()
            switch model.state {
            case .loading:
                LoadingView()
                    .transition(.opacity)
            case .failed(let message):
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Palette.coral.color)
                    Text(message)
                        .font(Typography.body(17))
                        .foregroundStyle(Palette.ink.color)
                        .multilineTextAlignment(.center)
                        .padding()
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("root.error")
            case .ready(let session, let globe):
                GameView(model: model, session: session, globe: globe)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: isReady)
        .task { await model.load() }
    }

    private var isReady: Bool {
        if case .ready = model.state { return true }
        return false
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "globe.americas.fill")
                .font(.system(size: 72))
                .foregroundStyle(Palette.sky.color)
                .symbolEffect(.pulse)
            Text("Globe Time")
                .font(Typography.display(40))
                .foregroundStyle(Palette.ink.color)
            Text("Painting the globe…")
                .font(Typography.body(17))
                .foregroundStyle(Palette.inkSoft.color)
            ProgressView()
                .tint(Palette.coral.color)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("root.loading")
    }
}

#Preview {
    RootView()
}
