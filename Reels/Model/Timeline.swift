import Foundation

// ═══════════════════════════════════════════════════════════════════
//  ريلز دورلي — نموذج الخطّ الزمنيّ (Foundation فقط، منفحوص بـTests/reels)
//  المسار الرئيسيّ «مغناطيسيّ» مثل كاب كات: المقاطع ورا بعض بلا فراغات.
//  باقي المسارات (فيديو فوق فيديو، نصوص، ملصقات، صوت) حرّة التوقيت.
// ═══════════════════════════════════════════════════════════════════

enum ClipKind: String, Codable, CaseIterable {
    case video, image, text, audio, sticker, scene
    var isVisual: Bool { self != .audio }
    var hasSourceTime: Bool { self == .video || self == .audio }
}

enum TrackKind: String, Codable, CaseIterable {
    case main, overlay, text, audio, captions
    var name: String {
        switch self {
        case .main: return "الرئيسيّ"
        case .overlay: return "طبقة فوق"
        case .text: return "نصوص"
        case .audio: return "صوت"
        case .captions: return "ترجمة"
        }
    }
}

enum Ratio: String, Codable, CaseIterable, Identifiable {
    case r9x16, r4x5, r1x1, r16x9
    var id: String { rawValue }
    var name: String {
        switch self { case .r9x16: return "9:16"; case .r4x5: return "4:5"; case .r1x1: return "1:1"; case .r16x9: return "16:9" }
    }
    var use: String {
        switch self { case .r9x16: return "ريلز · ستوري · تيك توك"; case .r4x5: return "منشور إنستغرام"; case .r1x1: return "مربّع"; case .r16x9: return "يوتيوب" }
    }
    /// دقّة التصدير الكاملة
    var size: (w: Double, h: Double) {
        switch self { case .r9x16: return (1080, 1920); case .r4x5: return (1080, 1350); case .r1x1: return (1080, 1080); case .r16x9: return (1920, 1080) }
    }
}

/// مكان العنصر على الشاشة: المركز كنسبة (0…1) + تكبير + دوران بالدرجات
struct Placement: Codable, Hashable {
    var x: Double = 0.5
    var y: Double = 0.5
    var scale: Double = 1
    var rotation: Double = 0
    var opacity: Double = 1
    static let center = Placement()
}

enum TextAnim: String, Codable, CaseIterable, Identifiable {
    case none, fade, pop, rise, drop, wipe, zoom, bounce, glitch, typewriter, slam, swing
    var id: String { rawValue }
    var name: String {
        switch self {
        case .none: return "بلا"; case .fade: return "تلاشي"; case .pop: return "قفزة"; case .rise: return "صعود"
        case .drop: return "سقوط"; case .wipe: return "مسح"; case .zoom: return "تقريب"; case .bounce: return "ارتداد"
        case .glitch: return "غليتش"; case .typewriter: return "آلة كاتبة"; case .slam: return "ضربة"; case .swing: return "تأرجح"
        }
    }
}

enum LoopAnim: String, Codable, CaseIterable, Identifiable {
    case none, pulse, float, shake, spin, glow
    var id: String { rawValue }
    var name: String {
        switch self { case .none: return "بلا"; case .pulse: return "نبض"; case .float: return "طفو"; case .shake: return "اهتزاز"; case .spin: return "دوران"; case .glow: return "توهّج" }
    }
}

enum TextLook: String, Codable, CaseIterable, Identifiable {
    case clean, bold, outline, box, neon, shadow, gradient, tag
    var id: String { rawValue }
    var name: String {
        switch self {
        case .clean: return "نظيف"; case .bold: return "عريض"; case .outline: return "حدود"; case .box: return "صندوق"
        case .neon: return "نيون"; case .shadow: return "ظلّ"; case .gradient: return "متدرّج"; case .tag: return "شارة"
        }
    }
}

enum FontKind: String, Codable, CaseIterable, Identifiable {
    case system, rounded, serif, mono, condensed
    // خطوط عربيّة حقيقيّة مضمّنة بالتطبيق (القيمة = اسم الملفّ بعد DW)
    case lalezar = "Lalezar", reemKufi = "ReemKufi", arefRuqaa = "ArefRuqaa", cairo = "Cairo", tajawal = "Tajawal", changa = "Changa"
    case marhey = "Marhey", rakkas = "Rakkas", elMessiri = "ElMessiri", lemonada = "Lemonada", blaka = "Blaka", amiri = "Amiri"
    case readex = "ReadexPro", kufam = "Kufam", mada = "Mada"
    var id: String { rawValue }
    var bundled: String? { [.system, .rounded, .serif, .mono, .condensed].contains(self) ? nil : rawValue }
    var name: String {
        switch self {
        case .system: return "أساسي"; case .rounded: return "مدوّر"; case .serif: return "كلاسيكي"; case .mono: return "تقني"; case .condensed: return "مضغوط"
        default: return Fonts.name(rawValue)
        }
    }
}

struct TextStyle: Codable, Hashable {
    var font: FontKind = .system
    var size: Double = 0.07          // نسبة من عرض الفيديو
    var weight: Double = 0.8         // 0 خفيف … 1 أثقل شي
    var color: UInt32 = 0xFFFFFF
    var accent: UInt32 = 0xE2445C    // لون الكلمة المميّزة/الصندوق/الحدود
    var look: TextLook = .bold
    var align: Int = 0               // 0 وسط، 1 يمين، 2 يسار
    var animIn: TextAnim = .pop
    var animOut: TextAnim = .fade
    var loop: LoopAnim = .none
    var wordByWord: Bool = false     // ترجمة كاب كات: الكلمة الحاليّة تتلوّن
}

enum Filter: String, Codable, CaseIterable, Identifiable {
    case none, vivid, cinema, mono, warm, cool, fade, noir, teal
    var id: String { rawValue }
    var name: String {
        switch self {
        case .none: return "أصلي"; case .vivid: return "حيوي"; case .cinema: return "سينما"; case .mono: return "أبيض وأسود"
        case .warm: return "دافئ"; case .cool: return "بارد"; case .fade: return "باهت"; case .noir: return "نوار"; case .teal: return "فيروزي"
        }
    }
}

/// انتقال بين مقطعين بالمسار الرئيسيّ (يصير على حافّة المقطع، بلا تداخل)
enum Transition: String, Codable, CaseIterable, Identifiable {
    case cut, fade, flash, zoom, whip, slideUp, spin, glitch, blur
    var id: String { rawValue }
    var name: String {
        switch self {
        case .cut: return "قطع"; case .fade: return "تلاشي"; case .flash: return "ومضة"; case .zoom: return "تقريب"
        case .whip: return "سحبة"; case .slideUp: return "صعود"; case .spin: return "لفّة"; case .glitch: return "غليتش"; case .blur: return "ضباب"
        }
    }
    var duration: Double { self == .cut ? 0 : (self == .flash || self == .glitch ? 0.3 : 0.45) }
}

struct Clip: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: ClipKind
    var start: Double = 0            // بداية المقطع على الخطّ الزمنيّ
    var duration: Double = 3         // طوله على الخطّ الزمنيّ (بعد السرعة)
    var srcIn: Double = 0            // من وين يبدي بالملفّ الأصليّ
    var srcLength: Double = 0        // طول الملفّ الأصليّ كلّه (0 = غير محدود: صورة/نصّ)
    var speed: Double = 1
    var file: String = ""            // اسم الملفّ داخل مجلّد المشروع
    var label: String = ""           // اسم يطلع على المقطع بالخطّ الزمنيّ
    var text: String = ""
    var style = TextStyle()
    var place = Placement()
    var volume: Double = 1
    var muted = false
    var fadeIn: Double = 0
    var fadeOut: Double = 0
    var filter: Filter = .none
    var kenBurns = true              // للصور: حركة تقريب ناعمة
    var transition: Transition = .cut // للحافّة اللي بعد هذا المقطع
    var scene: String = ""           // للقوالب: معرّف المشهد
    var params: [String: String] = [:]
    var images: [String] = []        // صور المشهد (بوسترات)
    var words: [Word] = []           // للترجمة كلمة بكلمة

    struct Word: Codable, Hashable { var s: Double; var e: Double; var w: String }

    var end: Double { start + duration }
    /// كم ثانية من الملفّ الأصليّ يغطّي المقطع
    var srcSpan: Double { duration * speed }
    var srcOut: Double { srcIn + srcSpan }

    func contains(_ t: Double) -> Bool { t >= start - 1e-9 && t < end - 1e-9 }
}

struct Track: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: TrackKind
    var clips: [Clip] = []
    var muted = false
    var hidden = false
    var end: Double { clips.map(\.end).max() ?? 0 }
}

struct Project: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String = "مشروع جديد"
    var created = Date()
    var updated = Date()
    var ratio: Ratio = .r9x16
    var background: UInt32 = 0x121011
    var tracks: [Track] = [Track(kind: .main)]
    var template: String = ""
    var cover: String = ""           // صورة الغلاف (اسم ملفّ)
    var fps: Int = 30
    var lang: String = "ar"          // لغة النصوص الحاليّة

    var duration: Double { max(0.1, tracks.map(\.end).max() ?? 0) }
    var mainIndex: Int { tracks.firstIndex { $0.kind == .main } ?? 0 }
    var main: Track { tracks[mainIndex] }
}

// ═══ عمليّات التحرير ═══
enum Edit {
    static let minClip = 0.2

    /// المسار الرئيسيّ: كلّ مقطع يبدي وين يخلص اللي قبله
    static func pack(_ t: inout Track) {
        guard t.kind == .main else { t.clips.sort { $0.start < $1.start }; return }
        var at = 0.0
        for i in t.clips.indices { t.clips[i].start = at; at += t.clips[i].duration }
    }
    static func packAll(_ p: inout Project) { for i in p.tracks.indices { pack(&p.tracks[i]) } }

    static func locate(_ p: Project, _ id: UUID) -> (track: Int, clip: Int)? {
        for (ti, t) in p.tracks.enumerated() { if let ci = t.clips.firstIndex(where: { $0.id == id }) { return (ti, ci) } }
        return nil
    }
    static func clip(_ p: Project, _ id: UUID) -> Clip? { locate(p, id).map { p.tracks[$0.track].clips[$0.clip] } }

    /// أوّل مسار من هالنوع (أو نسوّي واحد جديد)؛ للمسارات الحرّة ندوّر على مسار ما يتعارض
    static func track(_ p: inout Project, _ kind: TrackKind, free from: Double = 0, to: Double = 0) -> Int {
        if kind == .main { return p.mainIndex }
        if let i = p.tracks.indices.first(where: { p.tracks[$0].kind == kind && !p.tracks[$0].clips.contains { $0.start < to - 1e-9 && $0.end > from + 1e-9 } }) { return i }
        p.tracks.append(Track(kind: kind))
        return p.tracks.count - 1
    }

    /// إضافة مقطع: الرئيسيّ ينضاف بعد المقطع الحاليّ (أو بالآخر)، والحرّ بوقت المؤشّر
    @discardableResult
    static func add(_ p: inout Project, _ c: Clip, to kind: TrackKind, at time: Double) -> UUID {
        var c = c
        if locate(p, c.id) != nil { c.id = UUID() }   // نفس المقطع مرّتين ⇒ معرّف جديد
        if kind == .main {
            let mi = p.mainIndex
            let idx = p.tracks[mi].clips.firstIndex { $0.contains(time) }.map { $0 + 1 } ?? p.tracks[mi].clips.count
            p.tracks[mi].clips.insert(c, at: min(idx, p.tracks[mi].clips.count))
            pack(&p.tracks[mi])
        } else {
            c.start = max(0, time)
            let ti = track(&p, kind, free: c.start, to: c.end)
            p.tracks[ti].clips.append(c)
            pack(&p.tracks[ti])
        }
        p.updated = Date()
        return c.id
    }

    /// قصّ المقطع لنصّين عند وقت معيّن
    @discardableResult
    static func split(_ p: inout Project, _ id: UUID, at time: Double) -> UUID? {
        guard let (ti, ci) = locate(p, id) else { return nil }
        let c = p.tracks[ti].clips[ci]
        let cut = time - c.start
        guard cut >= minClip, c.duration - cut >= minClip else { return nil }
        var a = c, b = c
        b.id = UUID()
        a.duration = cut
        a.transition = .cut
        a.fadeOut = 0
        b.start = c.start + cut
        b.duration = c.duration - cut
        b.fadeIn = 0
        if c.kind.hasSourceTime { b.srcIn = c.srcIn + cut * c.speed }
        if !c.words.isEmpty {
            a.words = c.words.filter { $0.s < cut }
            b.words = c.words.filter { $0.e > cut }.map { Clip.Word(s: max(0, $0.s - cut), e: $0.e - cut, w: $0.w) }
        }
        p.tracks[ti].clips[ci] = a
        p.tracks[ti].clips.insert(b, at: ci + 1)
        pack(&p.tracks[ti])
        p.updated = Date()
        return b.id
    }

    static func delete(_ p: inout Project, _ id: UUID) {
        guard let (ti, ci) = locate(p, id) else { return }
        p.tracks[ti].clips.remove(at: ci)
        pack(&p.tracks[ti])
        if p.tracks[ti].kind != .main && p.tracks[ti].clips.isEmpty { p.tracks.remove(at: ti) }
        p.updated = Date()
    }

    @discardableResult
    static func duplicate(_ p: inout Project, _ id: UUID) -> UUID? {
        guard let (ti, ci) = locate(p, id) else { return nil }
        var c = p.tracks[ti].clips[ci]
        c.id = UUID()
        if p.tracks[ti].kind == .main {
            p.tracks[ti].clips.insert(c, at: ci + 1)
            pack(&p.tracks[ti])
        } else {
            c.start = p.tracks[ti].clips[ci].end
            let kind = p.tracks[ti].kind
            let nt = track(&p, kind, free: c.start, to: c.end)
            p.tracks[nt].clips.append(c)
            pack(&p.tracks[nt])
        }
        p.updated = Date()
        return c.id
    }

    /// أقصى طول ممكن للمقطع من الجهة اليمنى (حسب الملفّ الأصليّ)
    static func maxDuration(_ c: Clip) -> Double {
        guard c.kind.hasSourceTime, c.srcLength > 0 else { return 600 }
        return max(minClip, (c.srcLength - c.srcIn) / c.speed)
    }

    /// سحب طرف النهاية
    static func trimEnd(_ p: inout Project, _ id: UUID, to newEnd: Double) {
        guard let (ti, ci) = locate(p, id) else { return }
        var c = p.tracks[ti].clips[ci]
        c.duration = min(maxDuration(c), max(minClip, newEnd - c.start))
        p.tracks[ti].clips[ci] = c
        pack(&p.tracks[ti])
        p.updated = Date()
    }

    /// سحب طرف البداية: المقطع يبقى نهايته بمكانها (بالمسار الحرّ) ويتغيّر مصدره
    static func trimStart(_ p: inout Project, _ id: UUID, to newStart: Double) {
        guard let (ti, ci) = locate(p, id) else { return }
        var c = p.tracks[ti].clips[ci]
        var delta = newStart - c.start                       // موجب = نقص من البداية
        delta = min(delta, c.duration - minClip)
        if c.kind.hasSourceTime { delta = max(delta, -c.srcIn / c.speed) }   // ما نرجع قبل بداية الملفّ
        else if p.tracks[ti].kind != .main { delta = max(delta, -c.start) }
        if c.kind.hasSourceTime { c.srcIn += delta * c.speed }
        if p.tracks[ti].kind != .main { c.start = max(0, c.start + delta) }
        c.duration -= delta
        p.tracks[ti].clips[ci] = c
        pack(&p.tracks[ti])
        p.updated = Date()
    }

    /// تحريك مقطع حرّ بالوقت (أو ترتيب جديد بالمسار الرئيسيّ)
    static func move(_ p: inout Project, _ id: UUID, to time: Double) {
        guard let (ti, ci) = locate(p, id) else { return }
        if p.tracks[ti].kind == .main {
            let c = p.tracks[ti].clips.remove(at: ci)
            var idx = p.tracks[ti].clips.count
            for (i, o) in p.tracks[ti].clips.enumerated() where time < o.start + o.duration / 2 { idx = i; break }
            p.tracks[ti].clips.insert(c, at: idx)
        } else {
            p.tracks[ti].clips[ci].start = max(0, time)
        }
        pack(&p.tracks[ti])
        p.updated = Date()
    }

    /// إعادة ترتيب بالمسار الرئيسيّ
    static func reorder(_ p: inout Project, from: Int, to: Int) {
        let mi = p.mainIndex
        guard p.tracks[mi].clips.indices.contains(from) else { return }
        let c = p.tracks[mi].clips.remove(at: from)
        p.tracks[mi].clips.insert(c, at: min(max(0, to), p.tracks[mi].clips.count))
        pack(&p.tracks[mi])
        p.updated = Date()
    }

    /// السرعة: الطول على الخطّ يتغيّر والمصدر نفسه
    static func setSpeed(_ p: inout Project, _ id: UUID, _ speed: Double) {
        guard let (ti, ci) = locate(p, id) else { return }
        var c = p.tracks[ti].clips[ci]
        let s = min(8, max(0.25, speed))
        let span = c.srcSpan
        c.speed = s
        c.duration = max(minClip, span / s)
        if c.srcLength > 0 { c.duration = min(c.duration, maxDuration(c)) }
        p.tracks[ti].clips[ci] = c
        pack(&p.tracks[ti])
        p.updated = Date()
    }

    /// نقاط الالتصاق: حواف كلّ المقاطع + المؤشّر
    static func snapPoints(_ p: Project, except id: UUID?, playhead: Double) -> [Double] {
        var pts: [Double] = [0, playhead]
        for t in p.tracks { for c in t.clips where c.id != id { pts.append(c.start); pts.append(c.end) } }
        return pts
    }
    static func snap(_ t: Double, to pts: [Double], within tol: Double) -> Double {
        var best = t, bd = tol
        for x in pts { let d = abs(x - t); if d < bd { bd = d; best = x } }
        return best
    }

    /// المقطع اللي تحت المؤشّر بمسار معيّن
    static func clipAt(_ t: Track, _ time: Double) -> Clip? { t.clips.first { $0.contains(time) } }

    /// قطع زمنيّة متجانسة (للتركيب): كلّ حدود المقاطع البصريّة
    static func slices(_ p: Project) -> [(Double, Double)] {
        var cuts = Set<Double>([0, p.duration])
        for t in p.tracks where t.kind == .main || t.kind == .overlay {
            for c in t.clips { cuts.insert((c.start * 1000).rounded() / 1000); cuts.insert((c.end * 1000).rounded() / 1000) }
        }
        let s = cuts.filter { $0 >= 0 && $0 <= p.duration }.sorted()
        var out: [(Double, Double)] = []
        for i in 0..<max(0, s.count - 1) where s[i + 1] - s[i] > 1e-4 { out.append((s[i], s[i + 1])) }
        return out
    }

    /// وقت مقروء 0:07.3
    static func clock(_ t: Double, tenths: Bool = true) -> String {
        let x = max(0, t)
        let m = Int(x) / 60, s = Int(x) % 60
        if tenths { return String(format: "%d:%02d.%d", m, s, Int((x - floor(x)) * 10)) }
        return String(format: "%d:%02d", m, s)
    }
}
