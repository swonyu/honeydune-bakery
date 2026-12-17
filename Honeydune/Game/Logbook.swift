import Foundation

extension Voyage {
    // Indexes match the pickup and destination pairs on the printed chart.
    // A customer never shares an order symbol with someone on the same trip.
    var manifest: [(Regular, Treat)] {
        switch self {
        case .crumb: [(.fox, .croissant)]
        case .clocks: [(.tabby, .karak)]
        case .detour: [(.rabbit, .milk)]
        case .window: [(.kitten, .tart), (.bear, .roll)]
        case .ladder: [(.camel, .bun), (.hedgehog, .macaron)]
        case .fish: [(.kitten, .tart), (.fox, .croissant)]
        case .forks: [(.pup, .fudge), (.rabbit, .milk)]
        case .mint: [(.tabby, .karak), (.camel, .lemonade)]
        case .lighthouse: [(.bear, .roll), (.hedgehog, .macaron)]
        case .lantern: [(.pup, .fudge), (.fox, .croissant)]
        case .string: [(.hedgehog, .macaron), (.bear, .roll)]
        case .candle: [(.tabby, .cake), (.camel, .bun)]
        case .postmark: [(.kitten, .tart), (.rabbit, .milk), (.pup, .fudge)]
        case .bell: [(.fox, .croissant), (.hedgehog, .macaron), (.camel, .bun)]
        case .fountain: [(.tabby, .karak), (.kitten, .tart), (.fox, .croissant)]
        }
    }

    var title: Words {
        switch self {
        case .crumb: Words("The first crumb", "أول فتاتة")
        case .clocks: Words("Six minutes early", "قبل الموعد بست دقايق")
        case .detour: Words("The long way", "الدرب الطويل")
        case .window: Words("A sea view", "شبّاك على البحر")
        case .ladder: Words("The borrowed ladder", "السلّم المستعار")
        case .fish: Words("Open for fish", "نخدم الأسماك")
        case .forks: Words("Two forks", "شوكتين")
        case .mint: Words("A sprig of mint", "غصن نعناع")
        case .lighthouse: Words("Two flashes", "ومضتين")
        case .lantern: Words("The night shift", "وردية الليل")
        case .string: Words("The tightrope", "الحبل المشدود")
        case .candle: Words("A little wish", "أمنية صغيرة")
        case .postmark: Words("Follow the crumbs", "اتبع الفتات")
        case .bell: Words("The price tag", "بطاقة السعر")
        case .fountain: Words("A much smaller sea", "بحر أصغر بكثير")
        }
    }

    var log: Words {
        switch self {
        case .crumb:
            Words("Safi broke off one tip of the croissant for me. A crumb fell overboard. A fish followed us all the way home.",
                  "كسر صافي طرف الكرواسون وعطاني إيّاه. طاحت فتاتة في البحر ولحقتنا سمكة لين رجعنا البيت.")
        case .clocks:
            Words("Fig had set all twelve clocks five minutes fast. We still got there a minute before the shop opened.",
                  "قدّم تين الساعات الثنتي عشرة خمس دقايق. ومع كذا وصلنا قبل ما يفتح المحل بدقيقة.")
        case .detour:
            Words("Petal asked for the long way round. Three stops for wildflowers. One for a ladybird who needed a lift.",
                  "طلبت وردة نأخذ الدرب الطويل. وقفنا ثلاث مرات عشان زهور البر، ومرّة عشان دعسوقة تبي توصل معنا.")
        case .window:
            Words("Inky painted a little window on the lemon. Basil tapped twice on the glass and asked if we were open.",
                  "رسم حبر شبّاك صغير على الليمونة. دقّ ريحان على القزاز مرتين وسأل إذا المخبز فاتح.")
        case .ladder:
            Words("Grandma sent a whole basket of dates. Hiba laid her ladder across the gap so we could roll the basket aboard.",
                  "أرسلت جدّة سمسم سلّة تمر كاملة. مدّت هبة سلّمها بين الرصيف والقارب ودحرجنا السلّة عليه.")
        case .fish:
            Words("Inky painted OPEN on the new boat. Safi moved the sign up a little. Only the fish could read it.",
                  "كتب حبر «مفتوح» على المركب الجديد. رفع صافي اللوحة شوي. ما كان يشوفها غير السمك.")
        case .forks:
            Words("Taffy set out two forks. Petal was already on the pier, halfway through her milk. He’d never seen her get there first.",
                  "رتّب توفي شوكتين. كانت وردة على الرصيف وشربت نص حليبها. أول مرّة توصل قبله!")
        case .mint:
            Words("One sprig of mint wouldn’t fit in Simsim’s cup. Fig planted it in a cracked teapot by the till.",
                  "بقي غصن نعناع ما وسعه كوب سمسم. زرعه تين في برّاد شاي مشقوق جنب صندوق المحاسبة.")
        case .lighthouse:
            Words("Basil took his roll up to the lighthouse. One flash meant thank you. Two meant we’d better turn around and bake another.",
                  "طلع ريحان المنارة ومعه رول الفستق. ومضة وحدة يعني شكرًا. ومضتين يعني ارجعوا نبي رول ثاني.")
        case .lantern:
            Words("Safi tied a lantern to the bow. We saw another light bobbing on the dark pier. Taffy had saved us the last cherry.",
                  "علّق صافي فانوس في مقدّمة المركب. لمحنا نور ثاني يتحرّك على الرصيف. توفي خبّى لنا آخر حبّة كرز.")
        case .string:
            Words("Hiba strung the lanterns across the deck. A ladybird walked the whole length of the rope. We knew her at once.",
                  "مدّت هبة حبل الفوانيس على سطح المركب. مشت عليه دعسوقة من أوله لآخره. عرفناها على طول.")
        case .candle:
            Words("Fig’s brother blew out the candle and made a wish. We heard him whisper, “Please let the clocks be right tomorrow.”",
                  "طفّى أخو تين الشمعة وتمنّى أمنية. سمعناه يهمس «يا رب الساعات بكرة تكون مضبوطة».")
        case .postmark:
            Words("Inky drew a map on the back of a pastry bag. Petal marked the flowers. Taffy left a trail of crumbs straight to the fountain.",
                  "رسم حبر خريطة على ظهر كيس خبز. حدّدت وردة أماكن الورد، ورسم توفي بالفتات درب يوصل للنافورة.")
        case .bell:
            Words("Safi squeezed five more words beneath the nine names on our old price tag. “One free boat ride home.”",
                  "تحت التواقيع التسعة على بطاقة السعر القديمة، لقى صافي مكان يكتب فيه «نوصّلك للبيت بالقارب مجانًا».")
        case .fountain:
            Words("Inky stood back to paint. Fig poured the tea. Safi set a croissant in a lemon peel and I gave it a little push.",
                  "رجع حبر خطوتين عشان يرسم المشهد. صبّ تين الكرك وحطّ صافي كرواسون في قشرة ليمون. دفعت القشرة بلمسة خفيفة وأبحر القارب.")
        }
    }
}
