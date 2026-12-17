import SwiftUI

/// A small tear-off cinema ticket. The promise is adjacent to the opt-in and
/// the normal free action stays available on the same page.
struct BonusTicket: View {
    let desk: Counter
    let source: BonusSource
    @State private var paid: BakeryBonus?
    @State private var result: VideoResult?
    @State private var pending = false
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }

    var body: some View {
        if let paid {
            Label(confirmation(for: paid), systemImage: "checkmark.seal.fill")
                .font(.headline.weight(.bold)).foregroundStyle(Color.mintLeaf)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 52)
                .accessibilityIdentifier("rewarded.\(source.kind.rawValue)")
        } else if let offer = desk.game.bonus(for: source) {
            if desk.adFree || desk.ads.hasReward || result != nil || pending {
                VStack(spacing: 7) {
                    if desk.adFree || desk.ads.hasReward || pending {
                        Button {
                            show(offer)
                        } label: {
                            label(offer)
                        }
                        .disabled(pending)
                        .buttonStyle(Press())
                        .accessibilityIdentifier("watch.\(source.kind.rawValue)")
                        .accessibilityLabel(disclosure(offer))
                    }
                    if let result, !pending, result != .earned {
                        Text(message(result))
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("reward.message")
                    }
                }
            }
        }
    }

    private func message(_ result: VideoResult) -> String {
        result == .skipped ? l("Ad closed early. No extra reward.", "أغلقت الإعلان مبكرًا. لم تحصل على المكافأة الإضافية.")
            : l("Ad unavailable. Keep playing or try later.", "الإعلان غير متاح. واصل اللعب أو جرّب لاحقًا.")
    }

    private func quantity(_ offer: BakeryBonus) -> String {
        if offer.kind == .trays { return l("Fill every open plate", "املأ كل الأطباق المفتوحة") }
        return l("\(l.number(offer.coins)) coins", "\(l.number(offer.coins)) عملة")
    }

    private func confirmation(for offer: BakeryBonus) -> String {
        if offer.kind == .trays { return l("All open plates filled", "امتلأت كل الأطباق المفتوحة") }
        return l("Added \(quantity(offer))", "أضفنا \(quantity(offer))")
    }

    private func disclosure(_ offer: BakeryBonus) -> String {
        if desk.adFree {
            return offer.kind == .trays ? quantity(offer) : l("Claim \(quantity(offer))", "احصل على \(quantity(offer))")
        }
        if offer.kind == .trays {
            return l("Watch an ad to fill every open plate", "شاهد إعلانًا لملء كل الأطباق المفتوحة")
        }
        return l("Watch an ad for \(quantity(offer))", "شاهد إعلانًا لتحصل على \(quantity(offer))")
    }

    private func label(_ offer: BakeryBonus) -> some View {
        let vertical = type >= .xxLarge
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Label(desk.adFree ? l("Claim", "استلم") : l("Watch ad", "شاهد إعلانًا"),
                  systemImage: desk.adFree ? "gift.fill" : "play.rectangle.fill")
                .font(.headline.weight(.heavy)).foregroundStyle(Color.cocoa)
                .multilineTextAlignment(.center)
            if !vertical {
                Spacer(minLength: 0)
                Path { path in
                    path.move(to: CGPoint(x: 1, y: 0))
                    path.addLine(to: CGPoint(x: 1, y: 35))
                }
                .stroke(Color.caramel, style: StrokeStyle(lineWidth: 1.7, dash: [3, 4]))
                .frame(width: 2, height: 35)
            }
            HStack(spacing: 5) {
                if offer.kind == .trays {
                    Painting("plate", 28)
                    Text(quantity(offer)).font(.subheadline.weight(.heavy))
                        .multilineTextAlignment(.center)
                } else {
                    Painting("coin", 25)
                    Text("+\(l.number(offer.coins))").font(.title3.weight(.black)).monospacedDigit()
                }
            }.foregroundStyle(Color.cocoa)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 54)
        .enamel(.honey, radius: 14)
    }

    private func show(_ ticket: BakeryBonus) {
        guard !pending, desk.diskStatus == .clean, desk.game.bonus(for: source) == ticket else { return }
        if desk.adFree {
            if desk.deposit(ticket) {
                paid = ticket
                desk.feedback(.reward)
                AccessibilityNotification.Announcement(confirmation(for: ticket)).post()
            }
            return
        }
        pending = true
        result = nil
        desk.ads.watch(game: desk.game) {
            // Only the provider's earned-reward callback reaches this block.
            // Save immediately, even if the end card is still on screen.
            if desk.deposit(ticket) { paid = ticket }
        } completion: { value in
            pending = false
            result = value
            guard desk.diskStatus == .clean else { return }
            if value == .earned, paid != nil {
                desk.feedback(.reward)
                AccessibilityNotification.Announcement(confirmation(for: ticket)).post()
            } else if value != .earned {
                AccessibilityNotification.Announcement(message(value)).post()
            }
        }
    }
}
