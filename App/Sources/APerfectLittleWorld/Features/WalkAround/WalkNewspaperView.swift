import SwiftUI
import GameCore

struct WalkNewspaperButton: View {
    let action: () -> Void
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        Button(action: action) {
            Label(preferences.text("news.button"), systemImage: "envelope")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .modifier(WalkSidebarControl())
    }
}

struct WalkNewspaperView: View {
    let issue: NewspaperIssueView
    let snapshot: WorldSnapshot
    let onClose: () -> Void
    @EnvironmentObject private var preferences: Preferences

    private func storyComment(for kind: EventKind) -> String {
        switch kind {
        case .catCatchesMouse: "news.story.cat"
        case .gatheringChest: "news.story.chest"
        case .marketOpened: "news.story.market"
        case .buildingCompleted, .buildingUpgradeCompleted: "news.story.building"
        case .skillLevelUp: "news.story.skill"
        case .feastStarted: "news.story.feast"
        case .birth: "news.story.birth"
        default: "news.intro"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text(AppLocalization.format("news.title", language: preferences.language,
                                            snapshot.villageName ?? ""))
                    .font(.title2.bold())
                Spacer()
                PopupCloseButton(action: onClose)
            }
            ScrollView {
                article
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var article: some View {
        VStack(alignment: .leading, spacing: 14) {
            let events = issue.storyEvents ?? issue.storyEvent.map { [$0] } ?? []
            if let event = events.last {
                HStack(alignment: .top, spacing: 12) {
                    NewspaperIllustration(kind: event.kind)
                        .frame(width: 120, height: 132)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(events, id: \.id) { story in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preferences.text(EventPresentation.key(story.kind)))
                                    .fontWeight(.semibold)
                                Text(EventPresentation.summary(story, preferences: preferences, snapshot: snapshot))
                                    .font(.caption)
                                Text(preferences.text(storyComment(for: story.kind)))
                                    .font(.callout)
                            }
                        }
                    }
                }
            } else {
                Text(preferences.text("news.empty"))
            }
            Divider()
            Text(preferences.text("news.adverts")).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)],
                      alignment: .leading, spacing: 10) {
                if issue.hasFairAdvertisement == true {
                    advertisementCard(preferences.text("news.fairAd"))
                }
                if let day = issue.upcomingFeastDay {
                    let formattedDay = day.formatted(
                        .number.locale(Locale(identifier: preferences.language.rawValue)))
                    advertisementCard(AppLocalization.format("news.feastAd", language: preferences.language, formattedDay))
                }
                if let restaurants = issue.restaurantAdvertisements {
                    ForEach(restaurants, id: \.restaurantID) { restaurant in
                        advertisementCard(AppLocalization.format("news.restaurantAd", language: preferences.language,
                                                                 restaurant.restaurantName))
                    }
                }
                if let advertisements = issue.advertisements {
                    if advertisements.isEmpty {
                        Text(preferences.text("news.adsEmpty"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(advertisements.enumerated()), id: \.offset) { _, advertisement in
                            let amount = advertisement.amount.formatted(
                                .number.locale(Locale(identifier: preferences.language.rawValue)))
                            let subtype = NewspaperOfferIllustration.subtype(for: advertisement)
                            let product = subtype.map { preferences.text("news.item.\($0.rawValue)") }
                                ?? preferences.text("walk.item.\(advertisement.product.rawValue)")
                            let key = advertisement.kind == .offer ? "news.productOffer" : "news.productRequest"
                            let text = advertisement.isQueen == true
                                ? AppLocalization.format("news.queenOffer", language: preferences.language,
                                                         snapshot.queen.name, amount, product)
                                : AppLocalization.format(key, language: preferences.language,
                                                         advertisement.houseName, amount, product)
                            advertisementCard(text, illustration: advertisement.kind == .offer
                                              ? NewspaperOfferIllustration.icon(for: advertisement) : nil)
                        }
                    }
                } else if let advertisements = issue.foodAdvertisements {
                    if advertisements.isEmpty {
                        Text(preferences.text("news.adsEmpty"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(advertisements.enumerated()), id: \.offset) { _, advertisement in
                            let amount = advertisement.amount.formatted(
                                .number.locale(Locale(identifier: preferences.language.rawValue)))
                            let key = advertisement.kind == .offer ? "news.foodOffer" : "news.foodRequest"
                            advertisementCard(AppLocalization.format(key, language: preferences.language,
                                                                     advertisement.houseName, amount),
                                              illustration: advertisement.kind == .offer
                                                ? .symbol(WalkScavengerItemIcon.symbol(.food)) : nil)
                        }
                    }
                } else {
                    Text(preferences.text("news.adsUnknown"))
                        .foregroundStyle(.secondary)
                }
            }
            Text(preferences.text("news.adsPending"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func advertisementCard(_ text: String, illustration: NewspaperOfferIllustration.Icon? = nil) -> some View {
        VStack(spacing: 5) {
            if let illustration {
                switch illustration {
                case .symbol(let name):
                    Image(systemName: name)
                        .font(.system(size: 24))
                        .foregroundStyle(.brown)
                        .accessibilityHidden(true)
                case .emoji(let value):
                    Text(value)
                        .font(.system(size: 24))
                        .accessibilityHidden(true)
                }
            }
            Text(text)
                .font(.system(.body, design: .serif))
                .multilineTextAlignment(.center)
        }
            .frame(maxWidth: .infinity, minHeight: 76)
            .padding(10)
            .background(Color(red: 0.98, green: 0.96, blue: 0.90))
            .overlay(Rectangle().stroke(Color.brown.opacity(0.75), lineWidth: 1.5))
    }
}

private enum NewspaperOfferIllustration {
    enum Icon {
        case symbol(String)
        case emoji(String)
    }

    static func subtype(for advertisement: NewspaperAdvertisementView) -> CraftedProductSubtype? {
        guard let rawValue = advertisement.subtype,
              let subtype = CraftedProductSubtype(rawValue: rawValue),
              subtype.itemKind.rawValue == advertisement.product.rawValue else { return nil }
        return subtype
    }

    static func icon(for advertisement: NewspaperAdvertisementView) -> Icon {
        if let subtype = subtype(for: advertisement) {
            switch subtype {
            case .chair: return .symbol(WalkScavengerItemIcon.symbol(.furniture))
            case .bed: return .symbol("bed.double.fill")
            case .fountain: return .emoji("⛲")
            case .bucket: return .emoji("🪣")
            case .bathtub: return .emoji("🛁")
            case .table, .cupboard, .planks, .fireplace, .countertop:
                return .symbol("shippingbox.fill")
            }
        }
        // A category icon depicting a chair would misrepresent unknown furniture.
        guard let kind = VisitorItemKind(rawValue: advertisement.product.rawValue),
              kind != .furniture else { return .symbol("shippingbox.fill") }
        return .symbol(WalkScavengerItemIcon.symbol(kind))
    }
}

private struct NewspaperIllustration: View {
    let kind: EventKind

    private var subject: String {
        switch kind {
        case .catCatchesMouse: "cat.fill"
        case .gatheringChest: "shippingbox.fill"
        case .marketOpened: "storefront.fill"
        case .buildingCompleted, .buildingUpgradeCompleted: "house.fill"
        case .skillLevelUp: "books.vertical.fill"
        case .feastStarted: "party.popper.fill"
        case .birth: "figure.child"
        default: "newspaper.fill"
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.96, green: 0.91, blue: 0.75))
            Circle()
                .fill(Color.white.opacity(0.65))
                .frame(width: 54, height: 54)
                .overlay {
                    Image(systemName: subject)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.brown)
                }
                .offset(x: 24, y: -27)
            Ellipse()
                .fill(Color.brown.opacity(0.18))
                .frame(width: 90, height: 13)
                .offset(y: 53)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.29, green: 0.42, blue: 0.50))
                .frame(width: 45, height: 43)
                .offset(x: -23, y: 29)
            Circle()
                .fill(Color(red: 0.92, green: 0.70, blue: 0.51))
                .frame(width: 39, height: 39)
                .overlay {
                    HStack(spacing: 9) {
                        Circle().frame(width: 3, height: 3)
                        Circle().frame(width: 3, height: 3)
                    }
                    .foregroundStyle(.black)
                    .offset(y: -2)
                }
                .offset(x: -23, y: -2)
            Capsule()
                .fill(.brown)
                .frame(width: 43, height: 8)
                .offset(x: -23, y: -20)
            RoundedRectangle(cornerRadius: 4)
                .fill(.brown)
                .frame(width: 28, height: 13)
                .offset(x: -23, y: -27)
            RoundedRectangle(cornerRadius: 3)
                .fill(.white)
                .frame(width: 27, height: 34)
                .overlay {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 15))
                        .foregroundStyle(.gray)
                }
                .rotationEffect(.degrees(12))
                .offset(x: 8, y: 32)
        }
    }
}
