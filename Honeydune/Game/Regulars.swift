import Foundation

enum Regular: Int, CaseIterable, Codable, Identifiable {
    case fox, tabby, rabbit, bear, kitten, camel, hedgehog, duck, pup

    var id: Int { rawValue }
    var art: String { "friend\(id)" }
    var eager: String { "eager\(id)" }
    var pastime: String { "pastime\(id)" }
    var happy: String { "happy\(id)" }
    var name: Words {
        switch self {
        case .fox: Words("Safi", "صافي")
        case .tabby: Words("Fig", "تين")
        case .rabbit: Words("Petal", "وردة")
        case .bear: Words("Basil", "ريحان")
        case .kitten: Words("Inky", "حبر")
        case .camel: Words("Simsim", "سمسم")
        case .hedgehog: Words("Hiba", "هبة")
        case .duck: Words("Nunu", "نونو")
        case .pup: Words("Taffy", "توفي")
        }
    }
    var favorite: Treat {
        [.croissant, .karak, .milk, .roll, .tart, .bun, .macaron, .lemonade, .fudge][id]
    }
    var clue: Words {
        switch self {
        case .fox: Words("I want the flaky little crescent. I like to eat the tips first.", "أبغى الهلال الهش، أحب آكل أطرافه أول شي.")
        case .tabby: Words("My usual, please. Hot tea with milk and a pinch of spice.", "كوب شاي بالحليب والبهارات، مثل كل مرة.")
        case .rabbit: Words("Something pink to sip through a straw, please!", "ودي بشي وردي أشربه بالشفّاط!")
        case .bear: Words("The green one with a swirl. Are there still pistachios on top?", "أبي القطعة الخضراء الملفوفة، باقي عليها فستق؟")
        case .kitten: Words("Can I have the little pastry garden with two kinds of berries?", "أبي حديقة الفواكه الصغيرة اللي فيها نوعين من التوت.")
        case .camel: Words("I brought you those dates. Did you bake them into buns yet?", "جبت لكم تمر من المزرعة، سويتوا منه خبز؟")
        case .hedgehog: Words("Two rosy shells and a little cream in the middle, please.", "أبي حلى الورد الوردي اللي بين طبقتيه كريمة.")
        case .duck: Words("Something cold, yellow and fizzy, with fresh mint.", "أبي مشروب بارد أصفر وغازي مع نعناع طازج.")
        case .pup: Words("The dark carob slice. Don’t forget the cherry!", "قطعة من كيكة الخروب، ولا تنسى حبة الكرز!")
        }
    }
    var note: Words {
        switch self {
        case .fox: Words("I was outside before you opened. The bell on the door was so new it still had the price tag on it. I saved the tag.", "كنت عند الباب قبل ما تفتح. حتى جرس الباب كان توّه جديد وعليه بطاقة السعر. احتفظت فيها.")
        case .tabby: Words("I work at the little clock shop. Every Friday I set the clocks five minutes fast so my brother comes early for tea.", "أشتغل في محل الساعات الصغير. كل جمعة أقدّم الساعات خمس دقايق عشان يجي أخوي بدري ونشرب الكرك سوا.")
        case .rabbit: Words("I used to take the long way home to see the flowers. Now I take the even longer way, past your bakery.", "كنت أطوّل طريق الرجعة عشان أشوف الورد. الحين أطوّله زيادة عشان أمرّ مخبزك.")
        case .bear: Words("The little spiral reminds me of the curled-up fern by my bed. This morning it finally opened.", "اللفّة تذكّرني بورقة النبتة الصغيرة جنب سريري. اليوم الصبح تفتّحت أخيرًا.")
        case .kitten: Words("I drew your bakery on a postcard. I ran out of blue for the sky, so I filled it with blueberries.", "رسمت مخبزك على بطاقة. خلص اللون الأزرق قبل ما أرسم السماء، فملأتها بالتوت الأزرق.")
        case .camel: Words("Grandma took one bite and went quiet. Then she asked if you’d like the whole next harvest.", "جدّتي ذاقت لقمة وسكتت شوي، بعدها سألتني إذا تبغى محصول التمر الجاي كله.")
        case .hedgehog: Words("You’ll find a pressed rose in this letter. It grew at the very top of the hedge. I had to borrow a ladder.", "حطّيت لك وردة مجففة مع الرسالة. كانت بأعلى السور واضطريت أستعير سلّم عشان أقطفها.")
        case .duck: Words("My first boat was a lemon peel. It made it from one end of the fountain to the other.", "أول قارب لي كان قشرة ليمونة. عبر النافورة من طرفها إلى طرفها الثاني.")
        case .pup: Words("I asked for two forks. One was for my friend, who was late. I’m very proud that there were still two forks when she arrived.", "طلبت شوكتين، وحدة لي ووحدة لصديقتي اللي تأخرت. وفخور إن الشوكتين ظلّوا مكانهم لين وصلت.")
        }
    }
}
