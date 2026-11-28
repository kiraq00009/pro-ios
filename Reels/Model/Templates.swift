import Foundation

/// قوالب دورلي الجاهزة: كلّ قالب = مشاهد متتالية بالمسار الرئيسيّ + موسيقى، والمستخدم يعبّي الحقول
struct TemplateField: Hashable, Identifiable {
    enum Kind: Hashable { case text, poster, posters(Int), number, choice([String]) }
    var id: String
    var label: String
    var kind: Kind
    var value: String = ""
}

struct Template: Identifiable, Hashable {
    enum Cat: String, CaseIterable, Identifiable {
        case releases, picks, promo, sport, social, brand
        var id: String { rawValue }
        var name: String {
            switch self {
            case .releases: return "إصدارات"; case .picks: return "ترشيحات"; case .promo: return "إعلانات"
            case .sport: return "رياضة"; case .social: return "ستوري وتفاعل"; case .brand: return "هويّة دورلي"
            }
        }
    }
    var id: String
    var name: String
    var note: String
    var cat: Cat
    var ratio: Ratio = .r9x16
    var mood: Mood = .energetic
    var fields: [TemplateField]
    /// المشاهد: (معرّف المشهد، الطول بالثواني، الانتقال بعده)
    var scenes: [(String, Double, Transition)]

    static func == (a: Template, b: Template) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
    var duration: Double { scenes.reduce(0) { $0 + $1.1 } }
}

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

    static let all: [Template] = [
        // ── إصدارات ──
        Template(id: "new-movie", name: "فيلم جديد", note: "بوستر بميلان ثلاثيّ الأبعاد وشارة «جديد»", cat: .releases, mood: .cinematic,
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم الفيلم"), f("meta", "التفاصيل", .text, "فيلم · مترجم"), f("badge", "الشارة", .text, "جديد على دورلي"), f("cta", "الزرّ", .text, "شاهده هسّه")],
                 scenes: [("logo", 1.4, .zoom), ("newTitle", 5.6, .flash), ("outro", 2.6, .cut)]),
        Template(id: "new-series", name: "مسلسل جديد", note: "البوستر يتكشّف بالضوء + عدد الحلقات", cat: .releases, mood: .cinematic,
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم المسلسل"), f("meta", "التفاصيل", .text, "مسلسل · كلّ الحلقات"), f("badge", "الشارة", .text, "مسلسل جديد"), f("cta", "الزرّ", .text, "تابعه على دورلي")],
                 scenes: [("logo", 1.2, .whip), ("spotlight", 5.4, .fade), ("outro", 2.6, .cut)]),
        Template(id: "new-episode", name: "حلقة جديدة", note: "رقم الحلقة ينعدّ والبوستر يلمع", cat: .releases, mood: .energetic,
                 fields: [f("poster", "البوستر", .poster), f("title", "اسم المسلسل"), f("episode", "رقم الحلقة", .number, "12"), f("meta", "سطر", .text, "نزلت الحلقة هسّه"), f("cta", "الزرّ", .text, "شاهدها هسّه")],
                 scenes: [("episode", 5.2, .flash), ("outro", 2.4, .cut)]),
        Template(id: "coming", name: "قريبًا", note: "عنوان مكسّر غليتش + تاريخ العرض", cat: .releases, mood: .suspense,
                 fields: [f("poster", "البوستر", .poster), f("title", "العنوان"), f("date", "الموعد", .text, "الجمعة"), f("badge", "الشارة", .text, "قريبًا على دورلي")],
                 scenes: [("glitch", 4.6, .flash), ("spotlight", 3.6, .fade), ("outro", 2.2, .cut)]),
        Template(id: "cinema-now", name: "بالسينما هسّه", note: "شريط بوسترات يمرّ مثل شريط فيلم", cat: .releases, mood: .cinematic,
                 fields: [f("posters", "البوسترات", .posters(6)), f("title", "العنوان", .text, "بالسينما هسّه… وعلى دورلي"), f("cta", "الزرّ", .text, "شوف القائمة")],
                 scenes: [("logo", 1.2, .zoom), ("wall", 5.6, .whip), ("outro", 2.4, .cut)]),

        // ── ترشيحات ──
        Template(id: "top5", name: "أفضل ٥", note: "قائمة مرقّمة تنزل وحدة وحدة", cat: .picks, mood: .energetic,
                 fields: [f("title", "العنوان", .text, "أفضل ٥ أفلام هالأسبوع"), f("posters", "البوسترات", .posters(5)), f("names", "الأسماء (كلّ اسم بسطر)")],
                 scenes: [("title", 2.0, .zoom), ("top5", 8.0, .flash), ("outro", 2.4, .cut)]),
        Template(id: "daily", name: "ترشيح اليوم", note: "ضوء يكشف البوستر + التقييم ينعدّ", cat: .picks, mood: .calm,
                 fields: [f("poster", "البوستر", .poster), f("title", "الاسم"), f("rating", "التقييم", .number, "8.4"), f("meta", "سطر", .text, "دورلي يرشّحلك"), f("cta", "الزرّ", .text, "شاهد ترشيح اليوم")],
                 scenes: [("spotlight", 4.0, .fade), ("rating", 3.2, .zoom), ("outro", 2.4, .cut)]),
        Template(id: "versus", name: "شنو تختار؟", note: "بوسترين متقابلين وVS — للتفاعل", cat: .picks, mood: .energetic,
                 fields: [f("posters", "البوسترين", .posters(2)), f("title", "السؤال", .text, "شنو تختار الليلة؟"), f("cta", "سطر", .text, "اكتب اختيارك بالتعليقات")],
                 scenes: [("versus", 6.0, .flash), ("outro", 2.2, .cut)]),
        Template(id: "quote", name: "اقتباس", note: "جملة من فيلم بخطّ كبير فوق البوستر", cat: .picks, mood: .calm,
                 fields: [f("poster", "البوستر", .poster), f("quote", "الاقتباس", .text, "مو كلّ اللي يضيعون… تايهين"), f("title", "من فيلم")],
                 scenes: [("quote", 6.0, .fade), ("outro", 2.2, .cut)]),
        Template(id: "rating", name: "تقييم", note: "نجوم تتعبّى ورقم ينعدّ", cat: .picks, mood: .energetic,
                 fields: [f("poster", "البوستر", .poster), f("title", "الاسم"), f("rating", "التقييم من 10", .number, "9.1")],
                 scenes: [("rating", 5.0, .flash), ("outro", 2.2, .cut)]),

        // ── إعلانات ──
        Template(id: "insta-ad", name: "إعلان إنستغرام", note: "جدار بوسترات مائل + رسالة + رابط", cat: .promo, mood: .energetic,
                 fields: [f("posters", "البوسترات", .posters(9)), f("title", "العنوان", .text, "آلاف الأفلام والمسلسلات"), f("sub", "سطر", .text, "مترجمة · بلا اشتراك · على كلّ أجهزتك"), f("cta", "الرابط", .text, site)],
                 scenes: [("wall", 4.6, .zoom), ("title", 2.6, .flash), ("outro", 2.8, .cut)]),
        Template(id: "plus", name: "دورلي بلس", note: "الباقات الثلاث تدخل وحدة وحدة", cat: .promo, mood: .energetic,
                 fields: [f("title", "العنوان", .text, "دورلي بلس"), f("sub", "سطر", .text, "بلا ولا إعلان، بدورلي و90 دقيقة"), f("p1", "شهر", .text, "2$"), f("p2", "3 أشهر", .text, "5$"), f("p3", "سنة", .text, "15$")],
                 scenes: [("logo", 1.2, .zoom), ("plus", 6.0, .flash), ("outro", 2.4, .cut)]),
        Template(id: "update", name: "تحديث التطبيق", note: "هاتف يطلع وبيه المزايا الجديدة", cat: .promo, mood: .calm,
                 fields: [f("title", "العنوان", .text, "تحديث جديد"), f("version", "الإصدار", .text, "2.0"), f("points", "المزايا (كلّ ميزة بسطر)", .text, "أسرع بالتشغيل\nترجمة أوضح\nتنزيل للمشاهدة بلا نت"), f("poster", "صورة الشاشة", .poster)],
                 scenes: [("update", 6.4, .fade), ("outro", 2.4, .cut)]),
        Template(id: "count", name: "دورلي بالأرقام", note: "أرقام تنعدّ وحلقات تدور", cat: .promo, mood: .energetic,
                 fields: [f("n1", "رقم ١", .number, "50000"), f("l1", "وصف ١", .text, "فيلم ومسلسل"), f("n2", "رقم ٢", .number, "1200"), f("l2", "وصف ٢", .text, "قناة"), f("title", "العنوان", .text, "كلّه بمكان واحد")],
                 scenes: [("stats", 5.0, .flash), ("outro", 2.4, .cut)]),

        // ── رياضة ──
        Template(id: "match", name: "مباراة اليوم", note: "فريقين متقابلين ووقت المباراة", cat: .sport, mood: .energetic,
                 fields: [f("t1", "الفريق الأوّل", .text, "ريال مدريد"), f("t2", "الفريق الثاني", .text, "برشلونة"), f("time", "الوقت", .text, "10:00 مساءً"), f("league", "البطولة", .text, "الدوري الإسباني"), f("cta", "سطر", .text, "شاهدها مباشر على 90 دقيقة")],
                 scenes: [("match", 6.0, .flash), ("outro", 2.2, .cut)]),
        Template(id: "goal", name: "هدف!", note: "ومضة ونصّ يضرب ونتيجة", cat: .sport, mood: .energetic,
                 fields: [f("title", "النصّ", .text, "هدف!"), f("score", "النتيجة", .text, "2 - 1"), f("player", "اللاعب", .text, "")],
                 scenes: [("goal", 4.0, .flash), ("outro", 2.0, .cut)]),

        // ── ستوري وتفاعل ──
        Template(id: "story-tonight", name: "ستوري: الليلة", note: "عدّ تنازلي وبوستر — لستوري إنستغرام", cat: .social, mood: .suspense,
                 fields: [f("poster", "البوستر", .poster), f("title", "الاسم"), f("badge", "الشارة", .text, "يُعرض الليلة"), f("time", "الوقت", .text, "9:00")],
                 scenes: [("countdown", 3.2, .zoom), ("spotlight", 4.4, .fade)]),
        Template(id: "story-poll", name: "ستوري: سؤال", note: "سؤال كبير وخيارين — ضيف ملصق تصويت بإنستغرام", cat: .social, mood: .calm,
                 fields: [f("title", "السؤال", .text, "تحبّ الأفلام الكوريّة؟"), f("posters", "صورتين", .posters(2))],
                 scenes: [("versus", 6.0, .cut)]),
        Template(id: "reel-hook", name: "مقدّمة ريل", note: "ثانيتين تشدّ الانتباه بأوّل الريل", cat: .social, mood: .energetic,
                 fields: [f("title", "الجملة", .text, "لا تفوّت هذا المشهد"), f("badge", "سطر", .text, "من دورلي")],
                 scenes: [("hook", 2.0, .flash)]),

        // ── هويّة دورلي ──
        Template(id: "logo-build", name: "بناء الشعار", note: "قطع الشعار تدخل وتتركّب", cat: .brand, mood: .cinematic,
                 fields: [f("sub", "سطر تحت الشعار", .text, "أفلام ومسلسلات بلا حدود")],
                 scenes: [("logo", 3.4, .cut)]),
        Template(id: "logo-glitch", name: "شعار غليتش", note: "الشعار يطلع مكسّر بألوان ويثبت", cat: .brand, mood: .suspense,
                 fields: [f("title", "النصّ", .text, "دورلي"), f("sub", "سطر", .text, site)],
                 scenes: [("glitch", 3.2, .cut)]),
        Template(id: "outro", name: "ختام وتابعنا", note: "الشعار وحساباتنا والرابط", cat: .brand, mood: .calm,
                 fields: [f("sub", "سطر", .text, "تابعنا حتى ما يفوتك شي"), f("cta", "الرابط", .text, site)],
                 scenes: [("outro", 3.4, .cut)]),
    ]

    static func byId(_ id: String) -> Template? { all.first { $0.id == id } }

    /// يبني مشروع من قالب بعد تعبئة الحقول. الصور = أسماء ملفّات داخل مجلّد المشروع (حسب ترتيب حقول الصور)
    static func project(_ t: Template, values: [String: String], images: [String: [String]], ratio: Ratio? = nil) -> Project {
        var p = Project()
        p.name = values["title"].flatMap { $0.isEmpty ? nil : $0 } ?? t.name
        p.template = t.id
        p.ratio = ratio ?? t.ratio
        var clips: [Clip] = []
        var params = values
        params["site"] = params["site"] ?? site
        let allImages = t.fields.flatMap { images[$0.id] ?? [] }
        for (i, sc) in t.scenes.enumerated() {
            var c = Clip(kind: .scene)
            c.scene = sc.0
            c.duration = sc.1
            c.transition = i == t.scenes.count - 1 ? .cut : sc.2
            c.params = params
            c.images = allImages
            c.label = sceneName(sc.0)
            clips.append(c)
        }
        p.tracks = [Track(kind: .main, clips: clips)]
        Edit.pack(&p.tracks[0])
        if t.mood != .none {
            var m = Clip(kind: .audio)
            m.file = "mood:" + t.mood.rawValue
            m.label = "موسيقى " + t.mood.name
            m.duration = p.duration
            m.srcLength = 600
            m.volume = 0.8
            m.fadeOut = 1.2
            p.tracks.append(Track(kind: .audio, clips: [m]))
        }
        return p
    }

    static func sceneName(_ id: String) -> String {
        switch id {
        case "logo": return "الشعار"; case "newTitle": return "العمل الجديد"; case "spotlight": return "كشف بالضوء"
        case "episode": return "الحلقة"; case "glitch": return "غليتش"; case "wall": return "جدار بوسترات"
        case "title": return "عنوان"; case "top5": return "القائمة"; case "rating": return "التقييم"; case "versus": return "مقارنة"
        case "quote": return "اقتباس"; case "plus": return "دورلي بلس"; case "update": return "التحديث"; case "stats": return "الأرقام"
        case "match": return "المباراة"; case "goal": return "هدف"; case "countdown": return "عدّ تنازلي"; case "hook": return "مقدّمة"
        case "outro": return "الختام"
        default: return "مشهد"
        }
    }

    /// المشاهد اللي يكدر المستخدم يضيفها يدويًّا من المحرّر
    static let sceneIds = ["logo", "title", "hook", "newTitle", "spotlight", "episode", "glitch", "wall", "top5", "rating", "versus", "quote", "plus", "update", "stats", "match", "goal", "countdown", "outro"]
}

/// موسيقى تتولّد بالكود (بلا حقوق) — عيّنات PCM نقيّة؛ التطبيق يكتبها ملفّ
enum Synth {
    static let rate = 44_100.0

    /// يرجّع عيّنات ستيريو مدمجة [L,R,L,R…] بين -1 و1
    static func render(_ mood: Mood, seconds: Double) -> [Float] {
        let n = Int(seconds * rate)
        var out = [Float](repeating: 0, count: n * 2)
        guard mood != .none else { return out }
        let beat = 60 / mood.bpm
        // سلّم Am-F-C-G
        let chords: [[Double]] = [[220, 261.63, 329.63], [174.61, 220, 261.63], [261.63, 329.63, 392], [196, 246.94, 293.66]]
        let bars = 4.0 * beat
        var seed: UInt32 = 0x9E3779B9
        func noise() -> Double { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return Double(seed) / Double(UInt32.max) * 2 - 1 }
        var lp = 0.0
        for i in 0..<n {
            let t = Double(i) / rate
            let inBeat = t.truncatingRemainder(dividingBy: beat)
            let beatIdx = Int(t / beat)
            let chord = chords[Int(t / bars) % 4]
            var l = 0.0, r = 0.0
            // باد هادئ
            var pad = 0.0
            for (k, f) in chord.enumerated() { pad += sin(2 * .pi * f * t * (k == 1 ? 1.003 : 1)) + 0.4 * sin(2 * .pi * f * 2 * t) }
            let padAmp: Double = mood == .calm ? 0.07 : (mood == .cinematic ? 0.075 : 0.045)
            pad *= padAmp * (0.75 + 0.25 * sin(2 * .pi * t / bars))
            l += pad; r += pad
            switch mood {
            case .energetic, .suspense:
                // طبل: كيك على كلّ نبضة
                let kEnv = exp(-inBeat * 18)
                let kick = sin(2 * .pi * (55 + 90 * exp(-inBeat * 30)) * inBeat) * kEnv * (mood == .suspense ? 0.55 : 0.75)
                // هاي-هات بنصّ النبضة
                let half = (t + beat / 2).truncatingRemainder(dividingBy: beat)
                lp = 0.6 * lp + 0.4 * noise()
                let hat = (noise() - lp) * exp(-half * 60) * 0.12
                // سنير على 2 و4
                let snare = beatIdx % 2 == 1 ? noise() * exp(-inBeat * 22) * 0.18 : 0
                // باص
                let bass = sin(2 * .pi * chord[0] / 2 * t) * 0.16 * (1 - min(1, inBeat / beat))
                l += kick + hat * 0.9 + snare + bass; r += kick + hat * 1.1 + snare + bass
                if mood == .suspense {
                    let pulse = sin(2 * .pi * 880 * t) * exp(-inBeat * 40) * 0.04
                    l += pulse; r += pulse
                }
            case .cinematic:
                let boom = beatIdx % 8 == 0 ? sin(2 * .pi * (40 + 40 * exp(-inBeat * 8)) * inBeat) * exp(-inBeat * 3) * 0.6 : 0
                let strings = sin(2 * .pi * chord[2] * 2 * t) * 0.03 * (0.5 + 0.5 * sin(2 * .pi * t * 0.25))
                l += boom + strings; r += boom - strings * 0.5
            case .calm:
                let pluckT = t.truncatingRemainder(dividingBy: beat / 2)
                let note = chord[(Int(t / (beat / 2))) % 3] * 2
                let pluck = sin(2 * .pi * note * pluckT) * exp(-pluckT * 7) * 0.09
                l += pluck * 1.1; r += pluck * 0.9
            case .none: break
            }
            // تلاشي بالبداية
            let fade = min(1, t / 0.4)
            out[i * 2] = Float(max(-1, min(1, l * fade)))
            out[i * 2 + 1] = Float(max(-1, min(1, r * fade)))
        }
        return out
    }
}
