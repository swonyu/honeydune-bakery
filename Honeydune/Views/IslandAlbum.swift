import SwiftUI

/// A snapshot of the player's collection. Only details visible on the print
/// are retained, never the player's save, balance, device information or paths.
struct IslandAlbum: Equatable, Identifiable {
    var id: Int { orders }
    let name: String
    let shops: [FrontPhoto]
    let orders: Int
    let day: Int
    let l: Language

    init(_ bakery: Bakery, language: Language) {
        name = bakery.bakeryName(language)
        shops = District.allCases.prefix(bakery.branches).map {
            FrontPhoto(game: bakery, site: $0, l: language)
        }
        orders = bakery.served
        day = bakery.day
        l = language
    }

    var alt: String {
        let summary = l("Day \(day), \(shops.count) shops, \(orders) orders.",
                        "اليوم \(l.number(day))، \(l.number(shops.count)) مخابز، \(l.number(orders)) طلب.")
        let captions = shops.map { shop in
            let stars = l("\(shop.stars) of 3 stars", "\(l.number(shop.stars)) من ٣ نجوم")
            return l(shop.site.name) + " · " + stars
        }
        return ([name, summary] + captions).joined(separator: " · ")
    }
}

struct IslandPrint: View {
    let album: IslandAlbum
    private var l: Language { album.l }

    var body: some View {
        VStack(spacing: 15) {
            ForEach(0..<((album.shops.count+1)/2),id:\.self) { row in
                HStack(alignment:.center,spacing: 12) {
                    branch(album.shops[row*2])
                    if row*2+1 < album.shops.count {
                        branch(album.shops[row*2+1])
                    } else {
                        stamp
                    }
                }.frame(width:354,height:196)
            }
            Perforation()
            Text(l("Day \(l.number(album.day))   ·   \(l.number(album.orders)) orders",
                   "اليوم \(l.number(album.day))   ·   \(l.number(album.orders)) طلب"))
                .font(.bun(19,.heavy)).minimumScaleFactor(0.65).lineLimit(1)
                .frame(width:354,height:25)
        }
        .fixedSize(horizontal:false,vertical:true)
    }

    private func branch(_ photo: FrontPhoto) -> some View {
        VStack(spacing: 5) {
            FrontScene(photo:photo)
                .frame(width:169,height:169)
            HStack(spacing: 3) {
                Text(l(photo.site.name))
                    .font(.bun(15,.heavy)).lineLimit(1).minimumScaleFactor(0.73)
                Spacer(minLength: 1)
                ShopStarsView(count:photo.stars,l:l,size:13)
            }
            .frame(width:169,height:22)
        }
        .frame(width:171,height:196)
    }

    private var stamp: some View {
        ZStack {
            Circle().strokeBorder(Color.mintLeaf.opacity(0.55),style:.init(lineWidth:3,dash:[3,3]))
            Circle().strokeBorder(Color.mintLeaf.opacity(0.75),lineWidth:1.8).padding(7)
            VStack(spacing:5) {
                HStack(spacing:3) {
                    Painting("star",14)
                    Painting("shop",64)
                    Painting("star",14)
                }
                Text(l("\(album.shops.count) shops","\(l.number(album.shops.count)) مخابز"))
                    .font(.bun(20,.black)).foregroundStyle(Color.mintLeaf)
            }
        }
        .frame(width:151,height:151)
        .rotationEffect(.degrees(-8))
        .frame(width:171,height:186)
    }
}

/// On the map the count becomes a photo button once a second shop opens.
struct IslandPhotoButton: View {
    let desk: Counter
    @State private var preview: IslandAlbum?
    private var l: Language { desk.l }

    var body: some View {
        let count = desk.game.branches
        let title = l("\(count) of 5 shops", "مخابزك \(l.number(count)) من ٥")
        if count < 2 {
            Label(title, systemImage:"storefront.fill")
        } else {
            Button {
                desk.feedback(.flip)
                preview = IslandAlbum(desk.game,language:l)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName:"photo.on.rectangle.angled")
                    Text(title)
                    Image(systemName:"chevron.forward").font(.footnote.bold())
                }
                .foregroundStyle(Color.mintLeaf)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(Press())
            .accessibilityLabel(l("View all \(count) shops", "صورة مخابزك، عددها \(l.number(count))"))
            .accessibilityHint(l("Opens a postcard of your storefronts", "يفتح بطاقة تجمع واجهات مخابزك"))
            .accessibilityIdentifier("island.photo")
            .sheet(item: $preview) { album in
                PostcardPreview(scene: .island(album), l:l)
                    .environment(\.layoutDirection,l == .ar ? .rightToLeft : .leftToRight)
                    .environment(\.locale,l.locale)
                    .presentationCornerRadius(28)
                    .presentationDragIndicator(.hidden)
            }
        }
    }
}

