import Foundation

extension Regular {
    var keepsake: Words {
        switch self {
        case .fox: Words("The brass bell and its price tag", "الجرس النحاسي وبطاقة سعره")
        case .tabby: Words("A pocket watch showing five past four", "ساعة جيب تشير إلى الرابعة وخمس دقائق")
        case .rabbit: Words("A map to the bakery through the flowers", "خريطة الطريق للمخبز بين الزهور")
        case .bear: Words("A curling fern frond", "ورقة سرخس ملتفّة")
        case .kitten: Words("A postcard of the bakery under a blueberry sky", "رسم للمخبز تحت سماء من التوت الأزرق")
        case .camel: Words("Four dates on a sprig", "أربع تمرات على غصن")
        case .hedgehog: Words("A pressed rose and one loose petal", "وردة مجففة وبجانبها بتلة")
        case .duck: Words("A little boat made of lemon peel", "مركب صغير من قشرة ليمون")
        case .pup: Words("Two cake forks tied with a ribbon", "شوكتان للحلوى مربوطتان بشريطة")
        }
    }

    var postscript: Words {
        switch self {
        case .fox:
            Words("I checked. There’s just enough room on the back of the tag for nine names.",
                  "جرّبت أكتب على ظهر البطاقة. فيها مكان لتسعة أسماء بالضبط.")
        case .tabby:
            Words("Caught him winding the clock back today. He wanted tea to last a little longer.",
                  "اليوم شفته يرجّع عقارب الساعة. يبي جلستنا على الكرك تطول شوي.")
        case .rabbit:
            Words("Follow the dots. If you don’t smell jasmine, you’ve taken the shortcut.",
                  "امشِ مع النقاط. إذا ما شمّيت ريحة الياسمين فأنت أخذت الطريق القصير.")
        case .bear:
            Words("The leaf pointed at the window. I turned the pot around. It pointed at the window again.",
                  "الورقة كانت متجهة للشبّاك. لفّيت الأصيص، ورجعت الورقة تطالع الشبّاك.")
        case .kitten:
            Words("Please don’t lick the sky. The blue dots are berries. The purple ones are ink.",
                  "تكفى لا تذوق السماء. النقاط الزرقاء توت، بس البنفسجية حبر.")
        case .camel:
            Words("There were five dates on this sprig when I left the farm. I owe you one.",
                  "يوم طلعت من المزرعة كان في الغصن خمس تمرات. لك عندي تمرة.")
        case .hedgehog:
            Words("That petal fell off just as I sealed the envelope. I opened it again to put the petal in.",
                  "طاحت البتلة وأنا أقفّل الظرف. رجعت فتحته عشان أحطّها مع الوردة.")
        case .duck:
            Words("If I find a bigger lemon, will you let me deliver breakfast by boat?",
                  "لو لقيت ليمونة أكبر، تخلّيني أوصّل الفطور بالمركب؟")
        case .pup:
            Words("She brought two forks too. So we ordered a second slice.",
                  "حتى هي جابت شوكتين. عاد ما كان لنا إلّا نطلب قطعة ثانية.")
        }
    }
}

