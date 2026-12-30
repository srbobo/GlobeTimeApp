import SwiftUI

/// "Meet the country": a big flag, the capital, and how to say hello, shown above the level chips.
struct CountryOverviewCard: View {
    let country: CatalogEntry
    let overview: CountryOverview
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Side by side normally; the flag goes on top at the largest text sizes so the words keep the width.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            flag
            VStack(alignment: .leading, spacing: 10) {
                if let capital = overview.capitalText {
                    OverviewRow(symbol: "building.columns.fill", title: overview.capitalTitle, value: capital)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("overview.capital")
                }
                if let hello = overview.hello {
                    OverviewRow(symbol: "hand.wave.fill", title: String(localized: "Hello in \(hello.language)",
                                              comment: "Label above a greeting; the language name is inserted"),
                                value: hello.word,
                                script: hello.script, sayIt: hello.sayIt)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("overview.hello")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Palette.cream.color)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("landing.overview")
    }

    @ViewBuilder
    private var flag: some View {
        Group {
            if let emoji = overview.flagEmoji {
                Text(emoji)
                    .scaledFont(size: 56)
            } else {
                Image(systemName: "flag.fill")
                    .scaledFont(size: 34, weight: .bold)
                    .foregroundStyle(Palette.coralDeep.color)
            }
        }
        .padding(dynamicTypeSize.isAccessibilitySize ? 10 : 0)
        .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 76, height: dynamicTypeSize.isAccessibilitySize ? nil : 70)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.8))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Flag of \(country.nameWithArticle)")
        .accessibilityIdentifier("overview.flag")
    }
}

private struct OverviewRow: View {
    let symbol: String
    let title: String
    let value: String
    var script: String?
    var sayIt: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .scaledFont(size: 15, weight: .bold)
                .foregroundStyle(Palette.coralDeep.color)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .appFont(.caption, 12)
                    .foregroundStyle(Palette.inkSoft.color)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value)
                        .appFont(.title, 18)
                        .foregroundStyle(Palette.ink.color)
                    if let script {
                        Text(script)
                            .appFont(.body, 15)
                            .foregroundStyle(Palette.inkSoft.color)
                    }
                }
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                if let sayIt {
                    Text("Say it: \(sayIt)")
                        .appFont(.body, 13)
                        .foregroundStyle(Palette.inkSoft.color)
                        .accessibilityLabel("Say it like \(sayIt)")
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
