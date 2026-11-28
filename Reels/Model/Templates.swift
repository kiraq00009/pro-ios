import Foundation

// ═══════════════════════════════════════════════════════════════════
//  قوالب ريلز دورلي v2: كلّ قالب = مشاهد حركيّة + موسيقى + مؤثرات بالتوقيت
//  + ألوان وخطّ يختارهم المستخدم. قوالب «ترند» فيها فيديو المستخدم تحت المشاهد.
// ═══════════════════════════════════════════════════════════════════

struct TemplateField: Hashable, Identifiable {
    enum Kind: Hashable { case text, lines, poster, posters(Int), number, choice([String]), video }
    var id: String
    var label: String
    var kind: Kind
    var value: String = ""
}

/// ألوان القالب (الخلفيّة، الخلفيّة الثانية، اللون الأساسيّ، الثانويّ، النصّ)
struct Palette: Hashable, Identifiable {
    let id: String, name: String
    let bg: UInt32, bg2: UInt32, a: UInt32, b: UInt32, tx: UInt32
    var light: Bool = false
    static let all: [Palette] = [
        Palette(id: "pom", name: "رمّاني", bg: 0x140B0E, bg2: 0x45111F, a: 0xE2445C, b: 0xFFC83D, tx: 0xFFF8F0),
        Palette(id: "night", name: "ليل", bg: 0x060A1C, bg2: 0x1C2260, a: 0x5B8CFF, b: 0x3DF5C8, tx: 0xF2F5FF),
        Palette(id: "gold", name: "ذهبي", bg: 0x0B0906, bg2: 0x2E2210, a: 0xF5C04A, b: 0xFFF1C9, tx: 0xFFF8E7),
        Palette(id: "neon", name: "نيون", bg: 0x0E0024, bg2: 0x3B0068, a: 0xFF2BD6, b: 0x2BF0FF, tx: 0xFFFFFF),
        Palette(id: "sun", name: "شمس", bg: 0xFF5A1F, bg2: 0xFFB21F, a: 0x1A0F0A, b: 0xFFFFFF, tx: 0x1A0F0A, light: true),
        Palette(id: "mint", name: "نعناع", bg: 0xDFFBEF, bg2: 0x9DEFCB, a: 0x00935F, b: 0xFF5E7E, tx: 0x07301F, light: true),
        Palette(id: "ice", name: "ثلج", bg: 0xEDF2FF, bg2: 0xBFD1FF, a: 0x2F5BFF, b: 0xFF3D6E, tx: 0x0A1240, light: true),
        Palette(id: "blood", name: "رعب", bg: 0x000000, bg2: 0x2A0204, a: 0xFF1E2D, b: 0xF2F2F2, tx: 0xFFFFFF),
        Palette(id: "pond", name: "بحيرة", bg: 0x8FD8FF, bg2: 0x2E9BE0, a: 0xFFC21A, b: 0xFF7A1A, tx: 0x07263D, light: true),
        Palette(id: "pitch", name: "ملعب", bg: 0x04210F, bg2: 0x0D5A2A, a: 0x8CFF3D, b: 0xFFFFFF, tx: 0xFFFFFF),
    ]
    static func get(_ id: String) -> Palette { all.first { $0.id == id } ?? all[0] }
}

/// الخطوط المدمجة (ملفّات بالتطبيق، اسمها الداخليّ DW+الاسم)
enum Fonts {
    static let all: [(id: String, name: String)] = [
        ("Lalezar", "لاليزار"), ("ReemKufi", "كوفي ريم"), ("ArefRuqaa", "رقعة"), ("Cairo", "القاهرة"), ("Tajawal", "تجوال"),
        ("Changa", "تشانغا"), ("Marhey", "مرحي"), ("Rakkas", "رقّاص"), ("ElMessiri", "المسيري"), ("Lemonada", "ليمونادة"),
        ("Blaka", "بلاكا"), ("Amiri", "أميري"), ("ReadexPro", "ريدكس"), ("Kufam", "كوفام"), ("Mada", "مدى"),
    ]
    /// خطوط لاتينيّة فقط (للأرقام والكلمات الإنكليزيّة)
    static let latin = ["Anton", "BebasNeue"]
    static func name(_ id: String) -> String { all.first { $0.id == id }?.name ?? id }
}

struct Template: Identifiable, Hashable {
    enum Cat: String, CaseIterable, Identifiable {
        case trend, releases, picks, promo, sport, social, brand
        var id: String { rawValue }
        var name: String {
            switch self {
            case .trend: return "ترند"; case .releases: return "إصدارات"; case .picks: return "ترشيحات"; case .promo: return "إعلانات"
            case .sport: return "رياضة"; case .social: return "ستوري وتفاعل"; case .brand: return "هويّة دورلي"
            }
        }
    }
    var id: String
    var name: String
    var note: String
    var cat: Cat
    var ratio: Ratio = .r9x16
    var music: String = "m_house"     // معرّف من SoundLib.music أو "" بلا موسيقى
    var pal: String = "pom"
    var font: String = "Lalezar"
    var video: Bool = false           // فيديو المستخدم بالأساس والمشاهد شفّافة فوقه
    var hot: Bool = false             // شارة «رائج»
    var fields: [TemplateField]
    /// المشاهد: (معرّف المشهد، الطول بالثواني، الانتقال بعده)
    var scenes: [(String, Double, Transition)]

    static func == (a: Template, b: Template) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
    var duration: Double { scenes.reduce(0) { $0 + $1.1 } }
}

/// صوت مؤثّر بتوقيت محلّيّ داخل المشهد
struct Cue: Hashable { var t: Double; var id: String; var vol: Double = 0.9 }

enum Mood: String, Codable, CaseIterable, Identifiable {
    case energetic, cinematic, calm, suspense, none
    var id: String { rawValue }
    var name: String {
        switch self { case .energetic: return "حماسي"; case .cinematic: return "سينمائي"; case .calm: return "هادئ"; case .suspense: return "تشويق"; case .none: return "بلا موسيقى" }
    }
    var bpm: Double {
        switch self { case .energetic: return 124; case .cinematic: return 90; case .calm: return 80; case .suspense: return 100; case .none: return 120 }
    }
}

enum Templates {
    static let site = "premium.dawwirli.watch"

    private static func f(_ id: String, _ label: String, _ kind: TemplateField.Kind = .text, _ v: String = "") -> TemplateField {
        TemplateField(id: id, label: label, kind: kind, value: v)
    }
    private static let clip = f("clip", "الفيديو", .video)

    static let all: [Template] = [
        // ══ ترند ══
        Template(id: "duck-count", name: "عدّ البطّات", note: "البطّات تطلع ويّا الإيقاع وكلّ وحدة تسوّي كواك… والجواب بالأخير", cat: .trend,
                 music: "m_happy", pal: "pond", font: "Lalezar", hot: true,
                 fields: [f("q", "السؤال", .text, "كم بطّة عدّيت؟ 🦆"), f("count", "عدد البطّات", .number, "9"), f("answer", "نصّ الجواب", .text, "الجواب الصحيح"), f("mode", "طريقة العدّ", .choice(["سؤال", "عدّاد ظاهر"]), "سؤال")],
                 scenes: [("t-duck", 7.6, .flash), ("t-duck-answer", 2.8, .cut)]),
        Template(id: "duck-walk", name: "البطّة تمشي", note: "طابور بطّات يعبر الشاشة ويّا جملتك — مقطع ترند خفيف", cat: .trend,
                 music: "m_happy", pal: "pond", font: "Marhey", hot: true,
                 fields: [f("title", "الجملة", .text, "أنا رايح أشوف فلم الليلة"), f("sub", "سطر", .text, "على دورلي")],
                 scenes: [("t-duckwalk", 5.6, .cut)]),
        Template(id: "loading", name: "تحميل ٠ ← ١٠٠٪", note: "شريط تحميل وكلّ مرحلة صورة… لحدّ ما يكتمل التحوّل", cat: .trend,
                 music: "m_phonk", pal: "neon", font: "Changa", hot: true,
                 fields: [f("title", "العنوان", .text, "تحميل سهرة الليلة…"), f("posters", "صور المراحل", .posters(5)), f("labels", "اسم كلّ مرحلة (سطر لكلّ مرحلة)", .lines, "فشار\nبطّانيّة\nإطفاء الضوء\nاختيار الفيلم\nجاهزين!")],
                 scenes: [("t-loading", 7.0, .flash), ("k-outro", 2.4, .cut)]),
        Template(id: "born-forced", name: "خُلقت لـ… ومجبور على…", note: "الحلم فوق والواقع جوّا ويّا شطب أحمر", cat: .trend,
                 music: "m_trap", pal: "pom", font: "Lalezar", hot: true,
                 fields: [f("born", "خُلقت حتى…", .text, "أتفرّج أفلام طول اليوم"), f("forced", "ومجبور…", .text, "أروح للدوام"), f("posters", "صورتين (حلم وواقع)", .posters(2))],
                 scenes: [("t-born", 5.4, .cut)]),
        Template(id: "blind-rank", name: "ترتيب أعمى", note: "خمس أعمال تطلع وحدة وحدة وتنحطّ بمكانها من ١ إلى ٥", cat: .trend,
                 music: "m_house", pal: "night", font: "Lalezar", hot: true,
                 fields: [f("title", "العنوان", .text, "رتّب أفلام الرعب بدون ما تشوف الجاية"), f("posters", "خمس بوسترات", .posters(5)), f("names", "الأسماء (سطر لكلّ واحد)", .lines), f("ranks", "مراتبهم بالترتيب", .text, "3,1,5,2,4")],
                 scenes: [("t-blind", 9.0, .cut)]),
        Template(id: "pick-one", name: "عجلة الاختيار", note: "المؤشّر يلفّ بين ٤ أعمال ويوقف على وحدة", cat: .trend,
                 music: "m_trap", pal: "gold", font: "Changa", hot: true,
                 fields: [f("title", "السؤال", .text, "شنو نشوف الليلة؟"), f("posters", "أربع بوسترات", .posters(4)), f("win", "اللي يفوز (1-4)", .number, "3"), f("cta", "سطر الفوز", .text, "هذا هو! 🍿")],
                 scenes: [("t-pick", 6.4, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "guess-zoom", name: "تعرف الفيلم؟", note: "يبدي بتقريب على تفصيلة صغيرة وعدّاد… وبعدين يكشف البوستر", cat: .trend,
                 music: "m_suspense", pal: "blood", font: "ReemKufi", hot: true,
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم الفيلم"), f("q", "السؤال", .text, "تعرف هذا الفيلم من هالتفصيلة؟")],
                 scenes: [("t-guess", 6.6, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "guess-emoji", name: "خمّن من الإيموجي", note: "إيموجيات تطلع وحدة وحدة وعدّاد… والجواب بالبوستر", cat: .trend,
                 music: "m_happy", pal: "sun", font: "Lalezar",
                 fields: [f("emojis", "الإيموجيات", .text, "🦁👑🌍"), f("poster", "بوستر الجواب", .poster), f("title", "اسم الفيلم", .text, "الأسد الملك")],
                 scenes: [("t-emoji", 6.8, .cut)]),
        Template(id: "coexist", name: "يگدرون يعيشون سوا", note: "صورتين متعاكسات وقلب بالنصّ — ترند «These can coexist»", cat: .trend,
                 music: "m_lofi", pal: "mint", font: "Marhey",
                 fields: [f("posters", "الصورتين", .posters(2)), f("l1", "الأولى", .text, "أفلام رعب"), f("l2", "الثانية", .text, "ضحك هستيري"), f("title", "الجملة", .text, "تذكير: هذولي يگدرون يعيشون سوا")],
                 scenes: [("t-coexist", 5.2, .cut)]),
        Template(id: "before-after", name: "قبل / بعد", note: "خطّ يمسح بين صورتين — قبل التحديث وبعده", cat: .trend,
                 music: "m_house", pal: "ice", font: "Tajawal",
                 fields: [f("posters", "قبل وبعد", .posters(2)), f("l1", "قبل", .text, "قبل دورلي"), f("l2", "بعد", .text, "بعد دورلي")],
                 scenes: [("t-wipe", 5.0, .cut)]),
        Template(id: "life-gives", name: "لمّا الحياة تنطيك…", note: "جملتين على مرحلتين ويّا ضربة الإيقاع", cat: .trend,
                 music: "m_phonk", pal: "neon", font: "Lalezar",
                 fields: [f("l1", "لمّا الحياة تنطيك…", .text, "لمّا الحياة تنطيك ويكند فاضي"), f("l2", "سوّي…", .text, "سوّي ماراثون مسلسلات"), f("posters", "صورتين", .posters(2))],
                 scenes: [("t-when", 5.6, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "pov", name: "وجهة نظر POV", note: "نصّ «POV» فوق فيديوك بصندوق أبيض مثل التيك توك", cat: .trend, music: "m_lofi", pal: "pom", font: "Cairo", video: true, hot: true,
                 fields: [clip, f("title", "الجملة", .text, "POV: لگيت الفيلم اللي تدوّره من سنين")],
                 scenes: [("t-pov", 6.0, .cut)]),
        Template(id: "nobody-me", name: "محّد: / أنا:", note: "الميم المشهور فوق فيديوك", cat: .trend, music: "m_happy", pal: "pom", font: "Cairo", video: true,
                 fields: [clip, f("l1", "محّد:", .text, "(ولا أحد سأل)"), f("l2", "أنا:", .text, "أشرح قصّة المسلسل كاملة")],
                 scenes: [("t-nobody", 6.0, .cut)]),
        Template(id: "no-laugh", name: "أوّل واحد يضحك يخسر", note: "تحدّي فوق فيديوك ويّا عدّاد بالأسفل", cat: .trend, music: "", pal: "sun", font: "Lalezar", video: true, hot: true,
                 fields: [clip, f("title", "التحدّي", .text, "أوّل واحد يضحك يخسر 😂")],
                 scenes: [("t-react", 8.0, .cut)]),
        Template(id: "hook-video", name: "مقدّمة تشدّ + فيديو", note: "جملة تضرب أوّل ثانيتين وبعدين ترجمة لفيديوك", cat: .trend, music: "m_trap", pal: "pom", font: "Lalezar", video: true,
                 fields: [clip, f("title", "الجملة", .text, "استنّى للنهاية…"), f("sub", "سطر", .text, "")],
                 scenes: [("k-hookover", 6.0, .cut)]),

        // ══ إصدارات ══
        Template(id: "new-movie", name: "فيلم جديد", note: "البوستر يطير من العمق ثلاثي الأبعاد ولمعة تمرّ والعنوان يطلع كلمة كلمة", cat: .releases,
                 music: "m_cinematic", pal: "pom", font: "Lalezar",
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم الفيلم"), f("meta", "التفاصيل", .text, "فيلم · مترجم"), f("badge", "الشارة", .text, "جديد على دورلي"), f("cta", "الزرّ", .text, "شاهده هسّه")],
                 scenes: [("logo", 1.3, .zoom), ("k-reveal", 5.4, .flash), ("k-outro", 2.4, .cut)]),
        Template(id: "new-series", name: "مسلسل جديد", note: "البوستر ينقسم شرائح وتتركّب ويّا عنوان ضخم", cat: .releases,
                 music: "m_epic", pal: "night", font: "ReemKufi",
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم المسلسل"), f("meta", "التفاصيل", .text, "مسلسل · كلّ الحلقات"), f("badge", "الشارة", .text, "مسلسل جديد")],
                 scenes: [("k-split", 5.6, .whip), ("k-outro", 2.4, .cut)]),
        Template(id: "new-episode", name: "حلقة جديدة", note: "رقم الحلقة ينعدّ وحلقة ضوء ترسم حوله", cat: .releases,
                 music: "m_house", pal: "pom", font: "Lalezar",
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم المسلسل"), f("episode", "رقم الحلقة", .number, "12"), f("meta", "سطر", .text, "نزلت الحلقة هسّه")],
                 scenes: [("k-count", 5.2, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "kinetic-title", name: "عنوان يضرب", note: "كل كلمة تضرب ويّا الإيقاع والألوان تتقلّب", cat: .releases,
                 music: "m_trap", pal: "sun", font: "Lalezar", hot: true,
                 fields: [f("title", "الجملة", .text, "أقوى فيلم أكشن نزل هالأسبوع"), f("sub", "سطر أخير", .text, "على دورلي هسّه")],
                 scenes: [("k-slam", 4.8, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "carousel", name: "دوّامة بوسترات", note: "بوسترات تلفّ بحلقة ثلاثيّة الأبعاد ويّا العنوان", cat: .releases,
                 music: "m_epic", pal: "gold", font: "ElMessiri",
                 fields: [f("posters", "البوسترات", .posters(8)), f("title", "العنوان", .text, "بالسينما هسّه… وعلى دورلي"), f("sub", "سطر", .text, "كلّ جديد أوّل بأوّل")],
                 scenes: [("k-carousel", 6.0, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "coming", name: "قريبًا", note: "عدّ تنازلي ٣-٢-١ ودقّات قلب وبعدين الكشف", cat: .releases,
                 music: "m_suspense", pal: "blood", font: "ReemKufi",
                 fields: [f("poster", "البوستر", .poster), f("title", "العنوان"), f("date", "الموعد", .text, "الجمعة ٩ مساءً"), f("badge", "الشارة", .text, "قريبًا على دورلي")],
                 scenes: [("k-321", 2.6, .flash), ("k-reveal", 4.6, .fade), ("k-outro", 2.2, .cut)]),

        // ══ ترشيحات ══
        Template(id: "top5", name: "أفضل ٥", note: "العدّ من ٥ لـ١ وكلّ بطاقة تنقلب ورقم ضخم وراها", cat: .picks,
                 music: "m_house", pal: "night", font: "Lalezar",
                 fields: [f("title", "العنوان", .text, "أفضل ٥ أفلام هالأسبوع"), f("posters", "البوسترات", .posters(5)), f("names", "الأسماء (سطر لكلّ واحد)", .lines)],
                 scenes: [("k-slam", 2.2, .flash), ("k-rank", 9.0, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "daily", name: "ترشيح اليوم", note: "الشبكة تبتعد من بوستر واحد لجدار كامل", cat: .picks,
                 music: "m_chill", pal: "gold", font: "ArefRuqaa",
                 fields: [f("posters", "البوسترات", .posters(9)), f("title", "العنوان", .text, "ترشيح دورلي لليوم"), f("sub", "سطر", .text, "شغّله وارتاح")],
                 scenes: [("k-grid", 5.6, .fade), ("k-outro", 2.2, .cut)]),
        Template(id: "versus", name: "شنو تختار؟", note: "بوسترين يضربون من الجانبين وبرق VS وتصويت", cat: .picks,
                 music: "m_trap", pal: "neon", font: "Lalezar",
                 fields: [f("posters", "البوسترين", .posters(2)), f("title", "السؤال", .text, "شنو تختار الليلة؟"), f("a", "الأوّل", .text), f("b", "الثاني", .text), f("cta", "سطر", .text, "اكتب اختيارك بالتعليقات 👇")],
                 scenes: [("k-versus", 6.2, .cut)]),
        Template(id: "quote", name: "اقتباس", note: "الجملة تنكتب حرف حرف فوق البوستر المموّه", cat: .picks,
                 music: "m_lofi", pal: "gold", font: "Amiri",
                 fields: [f("poster", "البوستر", .poster), f("quote", "الاقتباس", .text, "مو كلّ اللي يضيعون… تايهين"), f("title", "من فيلم")],
                 scenes: [("k-quote", 6.4, .fade), ("k-outro", 2.2, .cut)]),
        Template(id: "rating", name: "تقييم", note: "نجوم تتعبّى ورقم ينعدّ وثلاث أشرطة تقييم", cat: .picks,
                 music: "m_house", pal: "pom", font: "Changa",
                 fields: [f("poster", "البوستر", .poster), f("title", "الاسم"), f("rating", "التقييم من 10", .number, "8.7"), f("r1", "القصّة من 10", .number, "9"), f("r2", "التمثيل من 10", .number, "8"), f("r3", "الإخراج من 10", .number, "9")],
                 scenes: [("k-rate", 5.6, .flash), ("k-outro", 2.2, .cut)]),

        // ══ إعلانات ══
        Template(id: "insta-ad", name: "إعلان إنستغرام", note: "جدار بوسترات يبتعد + جملة تضرب + الرابط", cat: .promo,
                 music: "m_house", pal: "pom", font: "Lalezar",
                 fields: [f("posters", "البوسترات", .posters(9)), f("title", "العنوان", .text, "آلاف الأفلام والمسلسلات"), f("sub", "سطر", .text, "مترجمة وعلى كلّ أجهزتك")],
                 scenes: [("k-grid", 4.4, .flash), ("k-slam", 2.6, .flash), ("k-outro", 2.6, .cut)]),
        Template(id: "plus", name: "دورلي بلس", note: "ثلاث بطاقات تنفرش مثل ورق اللعب ويّا الأسعار", cat: .promo,
                 music: "m_epic", pal: "gold", font: "Changa",
                 fields: [f("title", "العنوان", .text, "دورلي بلس"), f("sub", "سطر", .text, "بلا ولا إعلان"), f("p1", "شهر", .text, "2$"), f("p2", "3 أشهر", .text, "5$"), f("p3", "سنة", .text, "15$")],
                 scenes: [("logo", 1.2, .zoom), ("k-plus", 5.8, .flash), ("k-outro", 2.4, .cut)]),
        Template(id: "hook", name: "مقدّمة غليتش", note: "جملة تتكسّر بألوان وتثبت — أوّل ثانيتين بالريل", cat: .promo,
                 music: "m_phonk", pal: "neon", font: "Blaka",
                 fields: [f("title", "الجملة", .text, "لا تفوّت هذا المشهد"), f("sub", "سطر", .text, "من دورلي")],
                 scenes: [("k-hook", 2.6, .glitch), ("k-outro", 2.2, .cut)]),

        // ══ رياضة ══
        Template(id: "match", name: "مباراة اليوم", note: "الشاشة تنقسم مائل بين الفريقين وساعة المباراة", cat: .sport,
                 music: "m_epic", pal: "pitch", font: "Lalezar",
                 fields: [f("t1", "الفريق الأوّل", .text, "ريال مدريد"), f("t2", "الفريق الثاني", .text, "برشلونة"), f("time", "الوقت", .text, "10:00"), f("league", "البطولة", .text, "الدوري الإسباني"), f("cta", "سطر", .text, "مباشر على 90 دقيقة")],
                 scenes: [("k-match", 6.0, .flash), ("k-outro", 2.2, .cut)]),
        Template(id: "goal", name: "هدف!", note: "انفجار خطوط وقصاصات وجمهور يصيح", cat: .sport,
                 music: "", pal: "pitch", font: "Lalezar",
                 fields: [f("title", "النصّ", .text, "هدددف!"), f("score", "النتيجة", .text, "2 - 1"), f("player", "اللاعب", .text, "")],
                 scenes: [("k-goal", 4.6, .cut)]),

        // ══ ستوري وتفاعل ══
        Template(id: "story-tonight", name: "ستوري: الليلة", note: "عدّ تنازلي وبوستر — لستوري إنستغرام", cat: .social,
                 music: "m_suspense", pal: "night", font: "ReemKufi",
                 fields: [f("poster", "البوستر", .poster), f("title", "الاسم"), f("date", "الوقت", .text, "الليلة 9:00"), f("badge", "الشارة", .text, "يُعرض الليلة")],
                 scenes: [("k-321", 2.6, .zoom), ("k-reveal", 4.4, .cut)]),
        Template(id: "story-poll", name: "ستوري: سؤال", note: "سؤال وخيارين — ضيف ملصق تصويت بإنستغرام", cat: .social,
                 music: "m_chill", pal: "ice", font: "Tajawal",
                 fields: [f("title", "السؤال", .text, "تحبّ الأفلام الكوريّة؟"), f("posters", "صورتين", .posters(2)), f("a", "الأوّل", .text, "إي أكيد"), f("b", "الثاني", .text, "لا")],
                 scenes: [("k-versus", 6.0, .cut)]),

        // ══ هويّة دورلي ══
        Template(id: "logo-build", name: "بناء الشعار", note: "قطع الشعار تدخل وتتركّب", cat: .brand, music: "m_cinematic",
                 fields: [f("sub", "سطر تحت الشعار", .text, "أفلام ومسلسلات بلا حدود")],
                 scenes: [("logo", 3.4, .cut)]),
        Template(id: "outro", name: "ختام وتابعنا", note: "الشعار وحساباتنا والرابط", cat: .brand, music: "m_chill",
                 fields: [f("sub", "سطر", .text, "تابعنا حتى ما يفوتك شي"), f("cta", "الرابط", .text, site)],
                 scenes: [("k-outro", 3.4, .cut)]),
    ]

    static func byId(_ id: String) -> Template? { all.first { $0.id == id } }
    static var trends: [Template] { all.filter { $0.cat == .trend } }

    /// يبني مشروع من قالب بعد تعبئة الحقول. الصور = أسماء ملفّات داخل مجلّد المشروع (حسب ترتيب حقول الصور)
    /// video = (اسم الملفّ، طوله) لقوالب الفيديو
    static func project(_ t: Template, values: [String: String], images: [String: [String]], ratio: Ratio? = nil, video: (String, Double)? = nil) -> Project {
        var p = Project()
        p.name = ["title", "q", "born", "l1", "t1"].compactMap { values[$0] }.first { !$0.isEmpty } ?? t.name
        if p.name.count > 40 { p.name = String(p.name.prefix(40)) }
        p.template = t.id
        p.ratio = ratio ?? t.ratio
        var params = values
        params["site"] = params["site"] ?? site
        params["pal"] = (values["pal"] ?? "").isEmpty ? t.pal : values["pal"]
        params["font"] = (values["font"] ?? "").isEmpty ? t.font : values["font"]
        let allImages = t.fields.filter { $0.kind != .video }.flatMap { images[$0.id] ?? [] }
        let nameCount = (values["names"] ?? "").split(separator: "\n").count
        params["_n"] = String(max(1, min(5, max(allImages.count, nameCount) == 0 ? 5 : max(allImages.count, nameCount))))
        var scenes = t.scenes
        // فيديو أطول من المشهد ⇒ المشهد يمتدّ عليه
        if t.video, let v = video, v.1 > 0.5, scenes.count == 1 { scenes[0].1 = v.1 }
        var clips: [Clip] = []
        for (i, sc) in scenes.enumerated() {
            var c = Clip(kind: .scene)
            c.scene = sc.0
            c.duration = sc.1
            c.transition = i == scenes.count - 1 ? .cut : sc.2
            c.params = params
            if t.video { c.params["clear"] = "1" }
            c.images = allImages
            c.label = sceneName(sc.0)
            clips.append(c)
        }
        if t.video {
            var main = Track(kind: .main)
            if let v = video {
                var vc = Clip(kind: .video); vc.file = v.0; vc.srcLength = v.1; vc.duration = v.1; vc.label = "فيديوك"
                main.clips = [vc]
            } else {
                var bg = Clip(kind: .scene); bg.scene = "k-bg"; bg.duration = clips.map(\.duration).reduce(0, +); bg.params = params; bg.label = "خلفيّة"
                main.clips = [bg]
            }
            Edit.pack(&main)
            var over = Track(kind: .overlay, clips: clips)
            var at = 0.0
            for i in over.clips.indices { over.clips[i].start = at; at += over.clips[i].duration }
            over.clips.sort { $0.start < $1.start }
            p.tracks = [main, over]
        } else {
            var main = Track(kind: .main, clips: clips)
            Edit.pack(&main)
            p.tracks = [main]
        }
        // المؤثرات الصوتيّة بتوقيت كلّ مشهد (على مسارين بالتناوب حتى ما تتداخل)
        let host = t.video ? 1 : 0
        var cues: [Cue] = []
        for c in p.tracks[host].clips where c.kind == .scene {
            for q in Self.cues(c.scene, dur: c.duration, params: c.params) where q.t < c.duration - 0.05 { cues.append(Cue(t: c.start + q.t, id: q.id, vol: q.vol)) }
        }
        if !cues.isEmpty {
            var lanes: [Track] = [], ends: [Double] = []
            let total = p.duration
            for q in cues.sorted(by: { $0.t < $1.t }) where total - q.t > 0.12 {
                let len = min(SoundLib.find(q.id)?.len ?? 1, total - q.t)
                var a = Clip(kind: .audio); a.file = "lib:" + q.id; a.label = SoundLib.find(q.id)?.name ?? "مؤثّر"
                a.start = q.t; a.duration = len; a.srcLength = len; a.volume = q.vol
                if let li = ends.firstIndex(where: { $0 <= q.t + 0.001 }) { lanes[li].clips.append(a); ends[li] = q.t + len }
                else { lanes.append(Track(kind: .audio, clips: [a])); ends.append(q.t + len) }
            }
            p.tracks += lanes
        }
        if let s = SoundLib.find(t.music), !t.music.isEmpty {
            var m = Clip(kind: .audio)
            m.file = s.file; m.label = "موسيقى · " + s.name
            m.duration = p.duration; m.srcLength = 600
            m.volume = cues.isEmpty ? 0.8 : 0.55; m.fadeOut = 1.2; m.fadeIn = 0.2
            p.tracks.append(Track(kind: .audio, clips: [m]))
        }
        return p
    }

    // ═══ توقيت المؤثرات لكلّ مشهد (نفس توقيت حركته بـ Kinetic) ═══
    static func words(_ s: String) -> [String] { s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init) }
    static func slamTimes(_ n: Int, dur: Double) -> [Double] {
        guard n > 0 else { return [] }
        let per = min(0.42, max(0.2, (dur - 1.1) / Double(n)))
        return (0..<n).map { 0.1 + Double($0) * per }
    }
    static func duckCount(_ params: [String: String]) -> Int { max(1, min(24, Int(params["count"] ?? "") ?? 9)) }
    static func duckTimes(_ n: Int, dur: Double) -> [Double] {
        let span = max(1, dur - 1.6)
        let step = min(0.6, span / Double(n))
        return (0..<n).map { 0.9 + Double($0) * step }
    }
    static func rankSlots(_ dur: Double, n: Int) -> [Double] { (0..<n).map { 0.2 + Double($0) * (dur - 0.6) / Double(n) } }

    static func cues(_ scene: String, dur: Double, params: [String: String]) -> [Cue] {
        let P = { (k: String) in params[k] ?? "" }
        switch scene {
        case "logo": return [Cue(t: 0, id: "sfx_whoosh_long", vol: 0.7), Cue(t: 0.6, id: "sfx_boom", vol: 0.8), Cue(t: 0.9, id: "sfx_sparkle", vol: 0.5)]
        case "k-slam":
            let ts = slamTimes(words(P("title").isEmpty ? "دورلي" : P("title")).count, dur: dur)
            var c = ts.enumerated().map { Cue(t: $0.element, id: $0.offset % 2 == 0 ? "sfx_hit" : "sfx_thud", vol: 0.85) }
            if let l = ts.last { c.append(Cue(t: l + 0.45, id: "sfx_boom", vol: 0.8)) }
            return c
        case "k-reveal": return [Cue(t: 0, id: "sfx_whoosh_long", vol: 0.8), Cue(t: 0.85, id: "sfx_boom", vol: 0.9), Cue(t: 1.15, id: "sfx_sparkle", vol: 0.6), Cue(t: 1.7, id: "sfx_hit", vol: 0.7), Cue(t: 2.3, id: "sfx_pop", vol: 0.8)]
        case "k-split": return [Cue(t: 0.05, id: "sfx_swipe"), Cue(t: 0.3, id: "sfx_swipe"), Cue(t: 0.55, id: "sfx_swipe"), Cue(t: 0.95, id: "sfx_boom"), Cue(t: 1.6, id: "sfx_hit", vol: 0.7)]
        case "k-count": return [Cue(t: 0.2, id: "sfx_tick_fast", vol: 0.6), Cue(t: 1.75, id: "sfx_ding"), Cue(t: 2.1, id: "sfx_whoosh"), Cue(t: 2.5, id: "sfx_pop")]
        case "k-321": return [Cue(t: 0, id: "sfx_thud"), Cue(t: dur / 3, id: "sfx_thud"), Cue(t: 2 * dur / 3, id: "sfx_thud"), Cue(t: dur - 0.25, id: "sfx_riser_short", vol: 0.6)]
        case "k-quote": return [Cue(t: 0.3, id: "sfx_typing", vol: 0.7), Cue(t: 2.3, id: "sfx_typing", vol: 0.6), Cue(t: dur - 1.4, id: "sfx_ding", vol: 0.6)]
        case "k-rate": return [Cue(t: 0.1, id: "sfx_whoosh"), Cue(t: 0.8, id: "sfx_tick_fast", vol: 0.5), Cue(t: 2.0, id: "sfx_success", vol: 0.8), Cue(t: 2.6, id: "sfx_swipe", vol: 0.6)]
        case "k-rank":
            let n = max(1, min(5, Int(P("_n")) ?? 5))
            var c: [Cue] = []
            let ts = rankSlots(dur, n: n)
            for (i, t) in ts.enumerated() {
                if i == n - 1 { c.append(Cue(t: max(0, t - 0.9), id: "sfx_drumroll", vol: 0.7)); c.append(Cue(t: t + 0.05, id: "sfx_boom")) }
                else { c.append(Cue(t: t, id: "sfx_whoosh", vol: 0.8)) }
            }
            return c
        case "k-versus": return [Cue(t: 0.05, id: "sfx_whoosh"), Cue(t: 0.35, id: "sfx_whoosh_down"), Cue(t: 0.75, id: "sfx_glitch"), Cue(t: 0.8, id: "sfx_hit"), Cue(t: 2.0, id: "sfx_pop"), Cue(t: 2.2, id: "sfx_pop_hi")]
        case "k-grid": return [Cue(t: 0, id: "sfx_whoosh_long", vol: 0.7), Cue(t: 1.6, id: "sfx_boom", vol: 0.8), Cue(t: 2.2, id: "sfx_pop")]
        case "k-carousel": return [Cue(t: 0, id: "sfx_whoosh_long", vol: 0.7), Cue(t: 1.4, id: "sfx_hit", vol: 0.7), Cue(t: 2.0, id: "sfx_sparkle", vol: 0.5)]
        case "k-plus": return [Cue(t: 0.3, id: "sfx_pop"), Cue(t: 0.55, id: "sfx_pop_hi"), Cue(t: 0.8, id: "sfx_pop"), Cue(t: 1.8, id: "sfx_cash"), Cue(t: 3.4, id: "sfx_sparkle", vol: 0.6)]
        case "k-hook", "k-hookover": return [Cue(t: 0, id: "sfx_glitch"), Cue(t: 0.05, id: "sfx_hit"), Cue(t: 1.2, id: "sfx_glitch", vol: 0.6)]
        case "k-match": return [Cue(t: 0, id: "sfx_whistle"), Cue(t: 0.4, id: "sfx_whoosh"), Cue(t: 0.6, id: "sfx_whoosh_down"), Cue(t: 1.0, id: "sfx_hit"), Cue(t: 1.1, id: "sfx_crowd", vol: 0.5)]
        case "k-goal": return [Cue(t: 0, id: "sfx_whistle_long", vol: 0.7), Cue(t: 0.15, id: "sfx_boom"), Cue(t: 0.3, id: "sfx_crowd"), Cue(t: 1.6, id: "sfx_clap", vol: 0.6)]
        case "k-outro": return [Cue(t: 0, id: "sfx_whoosh", vol: 0.7), Cue(t: 0.5, id: "sfx_sparkle", vol: 0.5), Cue(t: 1.2, id: "sfx_pop", vol: 0.7)]
        case "t-duck":
            let n = duckCount(params)
            return duckTimes(n, dur: dur).enumerated().map { Cue(t: $0.element, id: ["sfx_quack", "sfx_quack_hi", "sfx_quack", "sfx_quack_angry"][$0.offset % 4], vol: 0.95) } + [Cue(t: 0.1, id: "sfx_pop", vol: 0.7)]
        case "t-duck-answer": return [Cue(t: 0, id: "sfx_drumroll", vol: 0.8), Cue(t: 1.45, id: "sfx_success"), Cue(t: 1.6, id: "sfx_quacks")]
        case "t-duckwalk": return [Cue(t: 0.3, id: "sfx_quack"), Cue(t: 1.3, id: "sfx_quack_hi"), Cue(t: 2.3, id: "sfx_quacks"), Cue(t: 3.6, id: "sfx_quack")]
        case "t-loading":
            let n = 5
            return (0..<n).map { Cue(t: 0.4 + Double($0) * (dur - 1.4) / Double(n), id: "sfx_pop_low", vol: 0.8) } + [Cue(t: 0.3, id: "sfx_tick_fast", vol: 0.4), Cue(t: dur - 2.1, id: "sfx_riser_short", vol: 0.7), Cue(t: dur - 0.7, id: "sfx_boom")]
        case "t-born": return [Cue(t: 0.2, id: "sfx_pop"), Cue(t: 1.8, id: "sfx_scratch"), Cue(t: 2.1, id: "sfx_buzzer", vol: 0.5), Cue(t: 2.7, id: "sfx_hit")]
        case "t-blind":
            let n = 5
            return (0..<n).flatMap { i -> [Cue] in let t = 0.9 + Double(i) * (dur - 1.6) / Double(n); return [Cue(t: t, id: "sfx_pop"), Cue(t: t + 0.75, id: "sfx_swipe", vol: 0.6)] } + [Cue(t: dur - 0.8, id: "sfx_success", vol: 0.8)]
        case "t-pick": return [Cue(t: 0.6, id: "sfx_tick_fast", vol: 0.8), Cue(t: 4.1, id: "sfx_ding"), Cue(t: 4.2, id: "sfx_success", vol: 0.7)]
        case "t-guess": return [Cue(t: 0, id: "sfx_heart", vol: 0.8), Cue(t: 1.0, id: "sfx_tick", vol: 0.5), Cue(t: dur - 2.4, id: "sfx_riser_short", vol: 0.7), Cue(t: dur - 1.6, id: "sfx_boom")]
        case "t-emoji":
            let n = max(1, min(6, Array(P("emojis")).filter { !$0.isWhitespace }.count))
            return (0..<n).map { Cue(t: 0.5 + Double($0) * 0.55, id: "sfx_pop_hi") } + [Cue(t: dur - 3.4, id: "sfx_drumroll", vol: 0.7), Cue(t: dur - 1.9, id: "sfx_success")]
        case "t-coexist": return [Cue(t: 0.2, id: "sfx_whoosh"), Cue(t: 0.5, id: "sfx_whoosh_down"), Cue(t: 1.2, id: "sfx_pop"), Cue(t: 2.0, id: "sfx_ding", vol: 0.7)]
        case "t-wipe": return [Cue(t: 0.8, id: "sfx_swipe"), Cue(t: 2.6, id: "sfx_swipe", vol: 0.7)]
        case "t-when": return [Cue(t: 0.1, id: "sfx_pop"), Cue(t: dur / 2 - 0.15, id: "sfx_scratch"), Cue(t: dur / 2, id: "sfx_bassdrop", vol: 0.8)]
        case "t-pov": return [Cue(t: 0.3, id: "sfx_typing", vol: 0.5)]
        case "t-nobody": return [Cue(t: 0.2, id: "sfx_pop", vol: 0.6), Cue(t: 1.6, id: "sfx_pop_hi", vol: 0.6)]
        case "t-react": return [Cue(t: 0, id: "sfx_buzzer", vol: 0.6)]
        default: return []
        }
    }

    static func sceneName(_ id: String) -> String {
        switch id {
        case "logo": return "الشعار"; case "k-reveal": return "كشف ثلاثي الأبعاد"; case "k-split": return "شرائح"
        case "k-slam": return "كلمات تضرب"; case "k-count": return "عدّاد"; case "k-321": return "عدّ تنازلي"
        case "k-quote": return "آلة كاتبة"; case "k-rate": return "التقييم"; case "k-rank": return "الترتيب"
        case "k-versus": return "مقارنة"; case "k-grid": return "جدار بوسترات"; case "k-carousel": return "دوّامة"
        case "k-plus": return "الباقات"; case "k-hook", "k-hookover": return "مقدّمة غليتش"; case "k-match": return "المباراة"
        case "k-goal": return "هدف"; case "k-outro": return "الختام"; case "k-bg": return "خلفيّة"
        case "t-duck": return "البطّات"; case "t-duck-answer": return "الجواب"; case "t-duckwalk": return "طابور بطّ"
        case "t-loading": return "تحميل"; case "t-born": return "حلم وواقع"; case "t-blind": return "ترتيب أعمى"
        case "t-pick": return "عجلة"; case "t-guess": return "تخمين"; case "t-emoji": return "إيموجي"
        case "t-coexist": return "سوا"; case "t-wipe": return "قبل وبعد"; case "t-when": return "لمّا الحياة"
        case "t-pov": return "POV"; case "t-nobody": return "محّد وأنا"; case "t-react": return "تحدّي"
        default: return "مشهد"
        }
    }

    /// المشاهد اللي يكدر المستخدم يضيفها يدويًّا من المحرّر
    static let sceneIds = ["logo", "k-slam", "k-reveal", "k-split", "k-count", "k-321", "k-quote", "k-rate", "k-rank", "k-versus", "k-grid", "k-carousel", "k-plus", "k-hook", "k-hookover", "k-match", "k-goal", "k-outro", "k-bg",
                           "t-duck", "t-duck-answer", "t-duckwalk", "t-loading", "t-born", "t-blind", "t-pick", "t-guess", "t-emoji", "t-coexist", "t-wipe", "t-when", "t-pov", "t-nobody", "t-react"]
}

/// موسيقى تتولّد بالكود (للمشاريع القديمة اللي بيها mood:)
enum Synth {
    static let rate = 44_100.0
    static func render(_ mood: Mood, seconds: Double) -> [Float] {
        let n = Int(seconds * rate)
        var out = [Float](repeating: 0, count: n * 2)
        guard mood != .none else { return out }
        let beat = 60 / mood.bpm
        let chords: [[Double]] = [[220, 261.63, 329.63], [174.61, 220, 261.63], [261.63, 329.63, 392], [196, 246.94, 293.66]]
        let bars = 4.0 * beat
        for i in 0..<n {
            let t = Double(i) / rate
            let inBeat = t.truncatingRemainder(dividingBy: beat)
            let chord = chords[Int(t / bars) % 4]
            var v = 0.0
            for f in chord { v += sin(2 * .pi * f * t) * 0.05 }
            v += sin(2 * .pi * (55 + 90 * exp(-inBeat * 30)) * inBeat) * exp(-inBeat * 18) * 0.6
            let s = Float(max(-1, min(1, v * min(1, t / 0.4))))
            out[i * 2] = s; out[i * 2 + 1] = s
        }
        return out
    }
}
