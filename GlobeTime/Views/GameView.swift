import SwiftUI

/// The main screen: title bar, the globe, and a panel that walks through
/// spin → land → pick a level → hear a fact.
struct GameView: View {
    let model: AppModel
    let session: GameSession
    let globe: GlobeController
    @State private var showSettings = false

    var body: some View {
        GeometryReader { geo in
            let sideBySide = geo.size.width > geo.size.height && geo.size.width >= 700
            Group {
                if sideBySide {
                    HStack(spacing: 0) {
                        globeColumn
                        panel
                            .frame(width: min(460, geo.size.width * 0.42))
                            .padding(.trailing, 16)
                            .padding(.vertical, 16)
                    }
                } else {
                    VStack(spacing: 0) {
                        globeColumn
                        panel
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                    }
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(model: model, session: session)
        }
    }

    private var globeColumn: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                GlobeGlow()
                GlobeView(controller: globe)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 8)
        }
    }

    private var header: some View {
        HStack {
            Image(systemName: "globe.americas.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Palette.sky.color)
            Text("Globe Time")
                .font(Typography.display(30))
                .foregroundStyle(Palette.ink.color)
                .accessibilityIdentifier("header.title")
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Palette.inkSoft.color)
                    .padding(10)
                    .background(Circle().fill(Color.white.opacity(0.7)))
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settings.button")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var panel: some View {
        VStack {
            switch session.phase {
            case .ready:
                HintCard(title: "Give the globe a spin!",
                         message: "Flick it with your finger as fast as you like, then touch it to stop.",
                         symbol: "hand.draw.fill") {
                    Button {
                        globe.spinRandomly()
                    } label: {
                        Label("Spin it for me", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(BubbleButtonStyle())
                    .accessibilityIdentifier("spin.button")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("panel.ready")
            case .spinning:
                HintCard(title: "Wheee!",
                         message: "Touch the globe to stop it and drop your pin.",
                         symbol: "hand.tap.fill") {
                    EmptyView()
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("panel.spinning")
            case .landed(let landing):
                LandingCard(landing: landing, session: session)
            case .fact(let landing, let entry, let fact):
                FactCard(landing: landing, entry: entry, fact: fact, session: session)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: session.phase)
    }
}

/// Simple instruction card with an optional action.
struct HintCard<Action: View>: View {
    let title: String
    let message: String
    let symbol: String
    @ViewBuilder let action: Action

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Palette.coral.color)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Typography.display(24))
                        .foregroundStyle(Palette.ink.color)
                        .accessibilityIdentifier("hint.title")
                    Text(message)
                        .font(Typography.body(16))
                        .foregroundStyle(Palette.inkSoft.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            action
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
    }
}
