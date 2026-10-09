import SwiftUI

struct RootView: View {
    @State private var model = AppModel()

    var body: some View {
        ZStack {
            SkyBackground()
            if model.profiles.activeProfile == nil, !isFailed {
                // Kids pick (or create) their explorer while the globe is painted in the background.
                ProfileGateView(profiles: model.profiles)
                    .transition(.opacity)
            } else {
                content
            }
        }
        .animation(.easeInOut(duration: 0.4), value: isReady)
        .animation(.easeInOut(duration: 0.35), value: model.profiles.activeProfileId)
        .task { await model.load() }
    }

    @ViewBuilder
    private var content: some View {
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

    private var isFailed: Bool {
        if case .failed = model.state { return true }
        return false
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
