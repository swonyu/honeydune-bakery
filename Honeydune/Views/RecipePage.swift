import SwiftUI

struct RecipePage: View {
    let desk: Counter
    let food: Treat
    private var l: Language { desk.l }
    private var b: Bakery { desk.game }
    private var shop: District? { District.allCases.first { $0.specialty == food } }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Tablecloth()
                Painting(food.art, 129)
                    .shadow(color: .cocoa.opacity(0.25),radius: 2,y: 4)
            }
            .frame(height: 152)
            VStack(spacing: 4) {
                Text(l(food.name)).font(.title.weight(.black))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(shop.map { l($0.name) } ?? l("Every bakery", "كل المخابز"))
                    .font(.headline).foregroundStyle(Color.mintLeaf)
            }
            Perforation()
            quantities
        }
        .padding(16)
        .background(.white, in: .rect(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius:21).strokeBorder(Color.caramel.opacity(0.5),lineWidth:1.5))
        .shadow(color: .cocoa.opacity(0.10),radius:3,y:3)
        if b.canLearn(food) {
            Text(l("Your first two servings are included.", "تحصل على حصّتين مع الوصفة."))
                .multilineTextAlignment(.center)
            HStack(spacing:10) {
                Text(l("In the till", "في الصندوق")).font(.headline)
                CoinLabel(value: b.coins, language: l, size: 23)
            }
            .accessibilityElement(children:.combine)
            WarmButton(title: l("Learn for \(food.cost) coins", "تعلّم مقابل \(l.number(food.cost)) عملة"), art: "coin") {
                desk.learn(food)
            }
            .disabled(b.coins < food.cost)
            .accessibilityIdentifier("learn")
            if food.cost > b.coins {
                let left = food.cost - b.coins
                Text(l("Earn \(left) more \(left == 1 ? "coin" : "coins") to unlock.",
                       "تحتاج إلى \(l.number(left)) عملة إضافية لفتح الوصفة."))
                    .font(.subheadline)
                BonusTicket(desk: desk, source: .tips)
            }
        } else if !b.known(food) {
            if food == .bun {
                Text(l("Learn the fruit tart first.", "تعلّم وصفة تارت الفواكه أولًا."))
                WarmButton(title: l("See fruit tart", "عرض تارت الفواكه"), art: "treat4") {
                    desk.open(.recipe(.tart))
                }.accessibilityIdentifier("recipe.tart")
            } else if let shop {
                Text(l("Open \(l(shop.name)) to add this recipe to the menu there.",
                       "افتح \(l(shop.name)) عشان تضيف الوصفة لقائمة الفرع."))
                    .multilineTextAlignment(.center)
                WarmButton(title: l("Find on the map","الموقع على الخريطة"), art:"map") {
                    desk.open(.island(shop))
                }.accessibilityIdentifier("recipe.map")
            }
        } else {
            if let fan = Regular.allCases.first(where: { $0.favorite == food && b.letters.contains($0) }) {
                ItemRow(art:fan.art, title:l("\(l(fan.name))’s favorite", "الطلب المفضّل لـ\(l(fan.name))"), subtitle:l(fan.clue))
                    .accessibilityElement(children:.combine)
            } else if let shop {
                ItemRow(art: "star", title: l(shop.name), subtitle:l(shop.custom))
                    .accessibilityElement(children:.combine)
            }
            if let shop, shop != b.district {
                WarmButton(title:l("Visit \(l(shop.name))", "زر \(l(shop.name))"), art:"shop") {
                    desk.travel(shop)
                }.accessibilityIdentifier("recipe.visit")
            } else {
                WarmButton(title:l("Back to the counter", "العودة للمخبز")) { desk.dismissPage() }
                    .accessibilityIdentifier("recipe.counter")
            }
        }
        Button { desk.open(.recipeBook) } label: {
            Label(l("All recipes", "كل الوصفات"),systemImage:"book")
                .font(.headline.weight(.bold)).foregroundStyle(Color.mintLeaf)
                .frame(maxWidth:.infinity,minHeight:48)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityIdentifier("recipe.all")
    }

    private var quantities: some View {
        let seconds = b.duration(food).formatted(.number.locale(l.locale).precision(.fractionLength(1)))
        let batch = l.number(b.quantity(food, at: shop))
        let price = figure(l("Base price","السعر"), l.number(food.price), coin:true)
        let servings = figure(l("Full batch","عدد الحصص"), l(food.drink ? "\(batch) cups" : "\(batch) items", batch))
        let time = figure(l("Prep time","التحضير"),l("\(seconds) sec","\(seconds) ث"))
        return ViewThatFits(in:.horizontal) {
            HStack(spacing: 7) {
                price.fixedSize().frame(maxWidth:.infinity)
                fold
                servings.fixedSize().frame(maxWidth:.infinity)
                fold
                time.fixedSize().frame(maxWidth:.infinity)
            }
            VStack(spacing:13) { price; servings; time }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children:.ignore)
        .accessibilityIdentifier("recipe.facts")
        .accessibilityLabel(l("Base price \(food.price) coins. A full batch makes \(batch) in \(seconds) seconds.",
                               "السعر الأساسي \(l.number(food.price)) عملة. الدفعة الكاملة \(batch) في \(seconds) ثانية."))
    }

    private var fold: some View {
        Rectangle().fill(Color.caramel.opacity(0.28)).frame(width:1.5,height:40)
    }

    private func figure(_ title:String, _ amount:String, coin:Bool = false) -> some View {
        VStack(spacing:4) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.caramel)
            HStack(spacing:3) {
                if coin { Painting("coin",22) }
                Text(amount).font(.headline.weight(.black)).monospacedDigit()
            }
        }
    }
}
