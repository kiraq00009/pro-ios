import Foundation

/// لغات التطبيق (الترجمة والتفريغ) — عالميّة
enum Lang: String, CaseIterable, Codable, Identifiable {
    case ar, en, fr, es, tr, fa, de, pt, ru, hi, ur, id, it, ku
    var id: String { rawValue }
    var name: String {
        switch self {
        case .ar: return "العربيّة"; case .en: return "English"; case .fr: return "Français"; case .es: return "Español"
        case .tr: return "Türkçe"; case .fa: return "فارسی"; case .de: return "Deutsch"; case .pt: return "Português"
        case .ru: return "Русский"; case .hi: return "हिन्दी"; case .ur: return "اردو"; case .id: return "Indonesia"
        case .it: return "Italiano"; case .ku: return "کوردی"
        }
    }
    var arName: String {
        switch self {
        case .ar: return "عربي"; case .en: return "إنكليزي"; case .fr: return "فرنسي"; case .es: return "إسباني"; case .tr: return "تركي"
        case .fa: return "فارسي"; case .de: return "ألماني"; case .pt: return "برتغالي"; case .ru: return "روسي"; case .hi: return "هندي"
        case .ur: return "أردو"; case .id: return "إندونيسي"; case .it: return "إيطالي"; case .ku: return "كردي"
        }
    }
    var rtl: Bool { [.ar, .fa, .ur, .ku].contains(self) }
    /// رمز التعرّف على الكلام بالجهاز
    var voice: String {
        switch self {
        case .ar: return "ar-SA"; case .en: return "en-US"; case .fr: return "fr-FR"; case .es: return "es-ES"; case .tr: return "tr-TR"
        case .fa: return "fa-IR"; case .de: return "de-DE"; case .pt: return "pt-BR"; case .ru: return "ru-RU"; case .hi: return "hi-IN"
        case .ur: return "ur-PK"; case .id: return "id-ID"; case .it: return "it-IT"; case .ku: return "ckb-IQ"
        }
    }
    /// رمز مترجم gtx
    var gtx: String { self == .ku ? "ckb" : rawValue }
}

/// تقطيع الكلام لسطور ترجمة قصيرة تناسب الريلز
enum Captions {
    struct Line: Hashable { var s: Double; var e: Double; var text: String; var words: [Clip.Word] }

    /// يجمع الكلمات بسطور: حدّ أعلى للكلمات والحروف، ويقطع عند سكتة أو علامة ترقيم
    static func lines(_ words: [Clip.Word], maxWords: Int = 4, maxChars: Int = 26, gap: Double = 0.6) -> [Line] {
        var out: [Line] = []
        var cur: [Clip.Word] = []
        func flush() {
            guard let f = cur.first, let l = cur.last else { return }
            out.append(Line(s: f.s, e: l.e, text: cur.map(\.w).joined(separator: " "), words: cur))
            cur = []
        }
        for w in words {
            let clean = w.w.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty { continue }
            let w2 = Clip.Word(s: w.s, e: max(w.e, w.s + 0.05), w: clean)
            if let last = cur.last {
                let chars = cur.map(\.w).joined(separator: " ").count + 1 + clean.count
                if w2.s - last.e > gap || cur.count >= maxWords || chars > maxChars { flush() }
            }
            cur.append(w2)
            if let ch = clean.last, ".!?؟،,;:".contains(ch) { flush() }
        }
        flush()
        // نملأ الفراغات الصغيرة حتى السطر ما يرمش
        for i in 0..<max(0, out.count - 1) where out[i + 1].s - out[i].e < 0.35 { out[i].e = out[i + 1].s }
        return out
    }

    /// كلمات بتوقيت تقريبيّ لنصّ بلا توقيت (مثلًا بعد الترجمة)
    static func spread(_ text: String, s: Double, e: Double) -> [Clip.Word] {
        let ws = text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        guard !ws.isEmpty else { return [] }
        let total = ws.reduce(0) { $0 + max(2, $1.count) }
        var at = s, out: [Clip.Word] = []
        for w in ws {
            let d = (e - s) * Double(max(2, w.count)) / Double(total)
            out.append(Clip.Word(s: at, e: at + d, w: w)); at += d
        }
        return out
    }

    /// ملفّ SRT للتصدير
    static func srt(_ lines: [Line]) -> String {
        func ts(_ t: Double) -> String {
            let ms = Int((t * 1000).rounded())
            return String(format: "%02d:%02d:%02d,%03d", ms / 3_600_000, (ms / 60_000) % 60, (ms / 1000) % 60, ms % 1000)
        }
        return lines.enumerated().map { i, l in "\(i + 1)\n\(ts(l.s)) --> \(ts(l.e))\n\(l.text)\n" }.joined(separator: "\n")
    }

    /// يحوّل السطور لمقاطع نصّ على مسار الترجمة
    static func clips(_ lines: [Line], style: TextStyle, y: Double = 0.74) -> [Clip] {
        lines.map { l in
            var c = Clip(kind: .text)
            c.start = l.s; c.duration = max(0.3, l.e - l.s)
            c.text = l.text; c.label = l.text
            c.style = style
            c.place = Placement(x: 0.5, y: y)
            c.words = l.words.map { Clip.Word(s: $0.s - l.s, e: $0.e - l.s, w: $0.w) }
            return c
        }
    }

    /// ستايلات الترجمة الجاهزة (مثل كاب كات)
    static let presets: [(String, TextStyle)] = {
        var a = TextStyle(); a.look = .outline; a.size = 0.068; a.weight = 1; a.wordByWord = true; a.accent = 0xFFD43B; a.animIn = .pop; a.animOut = .none
        var b = TextStyle(); b.look = .box; b.size = 0.05; b.weight = 0.7; b.animIn = .fade; b.animOut = .none; b.accent = 0x000000
        var c = TextStyle(); c.look = .neon; c.size = 0.062; c.weight = 0.9; c.wordByWord = true; c.accent = 0xE2445C; c.animIn = .zoom; c.animOut = .none
        var d = TextStyle(); d.look = .shadow; d.size = 0.052; d.weight = 0.6; d.animIn = .rise; d.animOut = .none
        var e = TextStyle(); e.look = .tag; e.size = 0.058; e.weight = 1; e.wordByWord = true; e.accent = 0xE2445C; e.animIn = .slam; e.animOut = .none
        return [("كاب كات", a), ("صندوق", b), ("نيون", c), ("سينما", d), ("شارة", e)]
    }()
}
