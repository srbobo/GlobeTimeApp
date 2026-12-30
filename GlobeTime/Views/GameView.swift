import SwiftUI

/// The main screen: title bar, the globe, and a panel that walks through
/// spin → land → pick a level → hear a fact.
struct GameView: View {
    let model: AppModel
    let session: GameSession
    let globe: GlobeController
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.reducesMotion) private var reducesMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showSettings = false
    @State private var showLog = false
    @State private var quiz: QuizSession?

    var body: some View {
        GeometryReader { geo in
            let sideBySide = geo.size.width > geo.size.height && geo.size.width >= 700
            Group {
                if sideBySide {
                    HStack(spacing: 0) {
                        globeColumn
                        fittedPanel(maxHeight: geo.size.height - 32)
                            .frame(width: min(460, geo.size.width * 0.42))
                            .padding(.trailing, 16)
                            .padding(.vertical, 16)
                    }
                } else {
                    VStack(spacing: 0) {
                        globeColumn
                        // The panel is sized first so a fact's text is never squeezed; the globe takes what is left.
                        // At the largest text sizes that would leave no globe, so there the panel stops at 60%
                        // of the screen and scrolls.
                        fittedPanel(maxHeight: geo.size.height * 0.6)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                            .layoutPriority(1)
                    }
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            GrownUpsSheet(model: model, session: session)
                .presentationSizing(.page)
        }
        .sheet(isPresented: $showLog) {
            ExplorerLogSheet(session: session)
                .presentationSizing(.page)
        }
        .fullScreenCover(item: $quiz) { quiz in
            QuizView(quiz: quiz, session: session)
        }
        .task(id: session.streakCheer) {
            guard session.streakCheer != nil else { return }
            try? await Task.sleep(for: .seconds(5))
            withAnimation { session.clearStreakCheer() }
        }
        .onChange(of: reducesMotion, initial: true) { _, reduced in
            globe.reducesMotion = reduced
        }
        .onChange(of: model.settings.accessibleMode, initial: true) { _, accessible in
            globe.acceptsTouches = !accessible
        }
    }

    private var globeColumn: some View {
        VStack(spacing: 0) {
            header
            ZStack(alignment: .top) {
                GlobeGlow()
                GlobeView(controller: globe, conditions: model.conditions.conditions,
                          acceptsTouches: !model.settings.accessibleMode)
                if let cheer = session.streakCheer {
                    StreakBanner(message: cheer)
                        .padding(.top, 6)
                        .transition(Motion.transition(.move(edge: .top).combined(with: .opacity), reduced: reducesMotion))
                }
            }
            .animation(Motion.animation(.spring(response: 0.45, dampingFraction: 0.8), reduced: reducesMotion),
                       value: session.streakCheer)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 8)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            if let profile = session.profiles.activeProfile {
                ExplorerChip(profile: profile, streak: session.streak) { showLog = true }
            }
            Spacer(minLength: 4)
            if sizeClass == .regular {
                Text(verbatim: "Globe Time")
                    .appFont(.display, 30)
                    .lineLimit(1)   // the half-width header on iPhone Duo's open screen wrapped it onto two lines
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Palette.ink.color)
                    .accessibilityIdentifier("header.title")
                Spacer(minLength: 4)
            }
            Button {
                quiz = session.makeQuiz()
            } label: {
                Label("Quiz", systemImage: "star.circle.fill")
                    .labelStyle(AdaptiveLabelStyle(showsTitle: !dynamicTypeSize.isAccessibilitySize))
            }
            .buttonStyle(BubbleButtonStyle(fill: Palette.sunshine.color, foreground: Palette.ink.color, compact: true))
            .accessibilityLabel("Quiz")
            .accessibilityIdentifier("quiz.button")
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .scaledFont(size: 20, weight: .bold)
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

    /// The panel as is, or (at accessibility text sizes) capped at `maxHeight` and scrolling when it doesn't fit.
    @ViewBuilder
    private func fittedPanel(maxHeight: CGFloat) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            ViewThatFits(in: .vertical) {
                panel
                ScrollView(.vertical) { panel }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxHeight: max(0, maxHeight))
        } else {
            panel
        }
    }

    @ViewBuilder
    private var panel: some View {
        VStack {
            switch session.phase {
            case .ready where model.settings.accessibleMode:
                HintCard(title: String(localized: "Spin the globe, \(session.explorerName)!"),
                         message: String(localized: "Press Spin! The globe stops by itself on a surprise place."),
                         symbol: "globe.americas.fill") {
                    Button {
                        globe.spinAndStopByItself()
                    } label: {
                        Label("Spin!", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(BubbleButtonStyle())
                    .accessibilityIdentifier("spin.auto")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("panel.ready")
            case .ready:
                HintCard(title: String(localized: "Spin the globe, \(session.explorerName)!"),
                         message: String(localized: "Flick it with your finger as fast as you like, then touch it to stop."),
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
                HintCard(title: String(localized: "Wheee!"),
                         message: model.settings.accessibleMode
                             ? String(localized: "Watch where it stops. It will stop by itself.")
                             : String(localized: "Touch the globe to stop it and drop your pin."),
                         symbol: model.settings.accessibleMode ? "eyes" : "hand.tap.fill") {
                    EmptyView()
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("panel.spinning")
            case .landed(let landing):
                LandingCard(landing: landing, session: session)
            case .fact(_, let entry, let fact, let index):
                FactCard(entry: entry, fact: fact, index: index, session: session)
            }
        }
        .animation(Motion.animation(.spring(response: 0.45, dampingFraction: 0.8), reduced: reducesMotion),
                   value: session.phase)
    }
}

/// Simple instruction card with an optional action.
struct HintCard<Action: View>: View {
    let title: String
    let message: String
    let symbol: String
    @ViewBuilder let action: Action
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                // At the largest text sizes the words need the width more than the picture does.
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: symbol)
                        .scaledFont(size: 30, weight: .bold)
                        .foregroundStyle(Palette.coralDeep.color)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .appFont(.display, 24)
                        .foregroundStyle(Palette.ink.color)
                        .accessibilityIdentifier("hint.title")
                    Text(message)
                        .appFont(.body, 16)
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
