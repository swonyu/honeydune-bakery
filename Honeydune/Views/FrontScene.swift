import SwiftUI

enum FrontMode: Hashable {
    case shop, opening, decorate, name
}

enum FrontSelection: Int, Identifiable, CaseIterable {
    case left, friend, right
    var id: Int { rawValue }
    var side: FrontSide? { switch self { case .left: .left; case .friend: nil; case .right: .right } }
    var label: Words {
        switch self {
        case .left: Words("Left", "اليسار")
        case .friend: Words("Friend", "صديق")
        case .right: Words("Right", "اليمين")
        }
    }
}

struct FrontPhoto: Equatable {
    let site: District
    var layout: Storefront
    let name: String
    let sign: Cookie?
    let stars: Int
    let language: Language

    init(game: Bakery, site: District, l: Language) {
        self.site = site
        name = game.bakeryName(l)
        layout = game.shopfront(site)
        sign = game.album.signature
        stars = game.stars(at: site).count
        language = l
    }

    var alt: String {
        let l = language
        var parts = [name, l(site.name)]
        if let left = layout.left {
            parts.append(l("\(l(left.title)) on the left", "\(l(left.title)) على اليسار"))
        }
        if let friend = layout.friend {
            parts.append(l("\(l(friend.name)) at the door", "\(l(friend.name)) عند الباب"))
        }
        if let right = layout.right {
            parts.append(l("\(l(right.title)) on the right", "\(l(right.title)) على اليمين"))
        }
        return parts.joined(separator: l(". ", "، "))
    }
}

// Object positions are measured against the pavement in the painted building.
// Left and right are physical places, even when the rest of the interface is RTL.
struct FrontScene: View {
    let photo: FrontPhoto
    var selection: FrontSelection?
    var select: ((FrontSelection) -> Void)?
    var swap: (() -> Void)?
    @Environment(\.quietGame) private var quiet
    @GestureState private var moving: (FrontSelection, CGSize)?
    private var l: Language { photo.language }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Image(decorative: photo.site.exterior).resizable().aspectRatio(contentMode: .fit)
                fascia(side)
                    .position(x: side / 2, y: side * (photo.site == .mountain ? 0.185 : 0.167))
                ForEach(FrontSelection.allCases) { slot in
                    let mid = slot == .friend
                    let x = [0.164, 0.5, 0.836][slot.id]
                    let item = slot.side.flatMap { photo.layout[$0] }
                    let h = mid ? 0.353 : (item == .palm ? 0.316 : 0.265)
                    let bottom = mid ? 0.938 : 0.883
                    let active = moving?.0 == slot
                    let change = active ? moving?.1 ?? .zero : .zero
                    ZStack(alignment: .bottom) {
                        if slot == selection {
                            Ellipse().stroke(Color.cocoa.opacity(0.84), lineWidth: 5)
                                .overlay(Ellipse().stroke(.white, lineWidth: 2.5))
                                .frame(width: side * 0.245, height: side * 0.074)
                                .offset(y: side * 0.035)
                        }
                        if let item {
                            shadow(side: side, width: 0.187)
                            Painting(item.art)
                                .frame(maxWidth: side * 0.286, maxHeight: side * h, alignment: .bottom)
                                .shadow(color: .cocoa.opacity(0.19), radius: side * 0.005, y: side * 0.005)
                        } else if mid, let friend = photo.layout.friend {
                            shadow(side: side, width: 0.222)
                            Painting(friend.happy)
                                .frame(maxWidth: side * 0.32, maxHeight: side * h, alignment: .bottom)
                                .shadow(color: .cocoa.opacity(0.26), radius: side * 0.006, y: side * 0.008)
                        } else if select != nil {
                            Image(systemName: "plus")
                                .font(.system(size: 19, weight: .heavy)).foregroundStyle(Color.cocoa)
                                .frame(width: 42, height: 42).enamel(.vanilla, radius: 21, depth: 2)
                                .padding(.bottom, side * 0.042)
                        }
                    }
                    .frame(width: side * 0.317, height: side * 0.36, alignment: .bottom)
                    .scaleEffect(active && !quiet ? 1.07 : 1, anchor: .bottom)
                    .position(x: side * x, y: side * (bottom - 0.18))
                    .offset(x: change.width, y: change.height)
                    .zIndex(active ? 3 : mid ? 2 : 1)
                }
                if let select {
                    ForEach(FrontSelection.allCases) { slot in
                        let x = [0.164, 0.5, 0.836][slot.id]
                        Button { select(slot) } label: {
                            Color.clear.contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .frame(width: side * 0.316, height: side * 0.388)
                        .position(x: side * x, y: side * 0.739)
                        .accessibilityLabel(l(slot.label))
                        .accessibilityHint(l("Change this spot", "غيّر هذا المكان"))
                        .accessibilityAddTraits(selection == slot ? .isSelected : [])
                        .accessibilityIdentifier("place.\(slot.id)")
                        .simultaneousGesture(drag(slot, width: side), including: slot.side != nil && swap != nil ? .all : .subviews)
                        .zIndex(4)
                    }
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .clipShape(.rect(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.crust, lineWidth: 2))
        .accessibilityElement(children: select == nil ? .ignore : .contain)
        .accessibilityLabel(photo.alt)
    }

    private func shadow(side: CGFloat, width: CGFloat) -> some View {
        Ellipse().fill(Color.cocoa.opacity(0.4))
            .frame(width: side * width, height: side * 0.037)
            .blur(radius: side * 0.009)
            .offset(y: side * 0.011)
    }

    private func fascia(_ side: CGFloat) -> some View {
        HStack(spacing: side * 0.01) {
            if let sign = photo.sign {
                CookieArt(cookie: sign).frame(width: side * 0.093, height: side * 0.093)
            } else {
                Painting(photo.site.specialty.art, side * 0.088)
            }
            Text(verbatim: photo.name)
                .font(.bun(side * 0.052, .black))
                .lineLimit(1).minimumScaleFactor(0.55)
                .foregroundStyle(Color.cocoa)
                .padding(.trailing, side * 0.012)
        }
        .frame(maxWidth: side * 0.512)
        .padding(.vertical, side * 0.006).padding(.horizontal, side * 0.022)
        .background {
            Capsule().fill(Color.crust).offset(y: side * 0.01)
            Capsule().fill(Color.vanilla)
                .overlay(Capsule().strokeBorder(Color.crust, lineWidth: side * 0.006))
                .overlay(Capsule().inset(by: side * 0.011).stroke(Color.honey, lineWidth: side * 0.004))
        }
        .environment(\.layoutDirection, l == .ar ? .rightToLeft : .leftToRight)
    }

    private func drag(_ slot: FrontSelection, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($moving) { drag, state, _ in
                let point = drag.translation
                let maximum = width * 0.69
                state = (slot, CGSize(width: max(-maximum, min(maximum, point.width)),
                                      height: max(-0.29 * width, min(width * 0.09, point.height))))
            }
            .onEnded { drag in
                let direction: CGFloat = slot == .left ? 1 : -1
                if direction * drag.translation.width > width * 0.46 && abs(drag.translation.height) < width * 0.29 {
                    swap?()
                }
            }
    }
}

struct ShopStarsView: View {
    let count: Int
    let l: Language
    var size: CGFloat = 25
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                if i < count { Painting("star", size) }
                else {
                    Image(systemName: "star").font(.system(size: size * 0.78, weight: .bold))
                        .foregroundStyle(Color.caramel)
                        .frame(width: size, height: size)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("\(count) of 3 stars", "\(l.number(count)) من ٣ نجوم"))
    }
}

