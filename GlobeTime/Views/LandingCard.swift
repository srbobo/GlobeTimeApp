import SwiftUI

/// "You landed in…", the country overview (flag, capital, hello), then the level chips
/// (continent, country, state, city, or ocean).
struct LandingCard: View {
    let landing: Landing
    let session: GameSession
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(landing.isWater ? String(localized: "Splash!") : String(localized: "You landed in…"))
                    .appFont(.body, 16)
                    .foregroundStyle(Palette.inkSoft.color)
                Text(headline)
                    .appFont(.display, 30)
                    .foregroundStyle(Palette.ink.color)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                    .accessibilityIdentifier("landing.title")
                if let subtitle {
                    Text(subtitle)
                        .appFont(.body, 15)
                        .foregroundStyle(Palette.inkSoft.color)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("landing.subtitle")
                }
            }

            if let country = landing.entry(for: .country), let overview = session.overview(for: landing) {
                CountryOverviewCard(country: country, overview: overview)
            }

            Text(landing.levels.count > 1 ? String(localized: "Pick a place to hear a fact:")
                                          : String(localized: "Tap to hear a fact:"))
                .appFont(.caption, 14)
                .foregroundStyle(Palette.inkSoft.color)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 260 : 150), spacing: 10)], spacing: 10) {
                ForEach(landing.levels) { entry in
                    LevelChip(entry: entry) {
                        session.choose(entry)
                    }
                }
            }

            if let problem = session.contentProblem {
                Text(problem)
                    .appFont(.body, 14)
                    .foregroundStyle(Palette.coralDeep.color)
                    .accessibilityIdentifier("landing.problem")
            }

            HStack {
                Spacer()
                Button {
                    session.spinAgain()
                } label: {
                    Label("Spin again", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.sky.color, foreground: Palette.ink.color, compact: true))
                .accessibilityIdentifier("landing.spinAgain")
            }
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel.landed")
    }

    private var headline: String {
        if landing.isWater {
            return landing.headlineEntry?.capitalizedNameWithArticle ?? String(localized: "The ocean")
        }
        return landing.primaryEntry?.capitalizedNameWithArticle ?? String(localized: "Somewhere new")
    }

    private var subtitle: String? {
        if landing.isWater {
            if let body = landing.waterBodyName {
                return String(localized: "Right in \(CatalogEntry.withArticle(body))!",
                              comment: "Subtitle when the pin lands in a named sea or bay")
            }
            return nil
        }
        if landing.wasNudgedToLand {
            return String(localized: "We were just in the water, so we hopped to the nearest land.")
        }
        if let state = landing.entry(for: .state) {
            return String(localized: "In \(state.name)", comment: "Subtitle naming the US state; the name is inserted bare")
        }
        return nil
    }
}

struct LevelChip: View {
    let entry: CatalogEntry
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: entry.level.symbolName)
                    .scaledFont(size: 20, weight: .bold)
                    .foregroundStyle(Palette.ink.color.opacity(0.8))
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.level.title)
                        .appFont(.caption, 12)
                        .foregroundStyle(Palette.ink.color)
                    Text(entry.name)
                        .appFont(.title, 17)
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Palette.chipColor(for: entry.level).color)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(entry.level.title): \(entry.name)"))
        .accessibilityIdentifier("level.chip.\(entry.level.rawValue)")
    }
}
