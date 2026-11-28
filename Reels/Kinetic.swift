import UIKit
import AVFoundation
import QuartzCore
import CoreText

// ═══════════════════════════════════════════════════════════════════
//  مشاهد v2: حركة كاينتك + خطوط عربيّة + ألوان يختارها المستخدم
//  كلّ التوقيتات هنا لازم تطابق Templates.cues
// ═══════════════════════════════════════════════════════════════════

extension SC {
    var pal: Palette { Palette.get(p("pal", "pom")) }
    var fid: String { p("font", "Lalezar") }
    var clear: Bool { c.params["clear"] == "1" }
    var n: Int { c.images.count }
}

enum K {
    // ── الخطوط ──
    static func registerFonts() {
        let urls = (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []) + (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
        for u in urls where u.lastPathComponent.hasPrefix("DW") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
    }
    static func font(_ id: String, _ size: CGFloat) -> UIFont { UIFont(name: "DW" + id, size: size) ?? .systemFont(ofSize: size, weight: .black) }

    static func att(_ s: SC, _ str: String, size: CGFloat, color: UInt32, font: String? = nil, align: NSTextAlignment = .center, stroke: UInt32? = nil, strokeOnly: Bool = false, glow: UInt32? = nil, shadow: Bool = false, lh: CGFloat = 1.0, alpha: CGFloat = 1) -> NSAttributedString {
        let p = NSMutableParagraphStyle(); p.alignment = align; p.lineBreakMode = .byWordWrapping; p.lineHeightMultiple = lh
        p.baseWritingDirection = .rightToLeft
        var a: [NSAttributedString.Key: Any] = [.font: K.font(font ?? s.fid, size * s.u), .foregroundColor: UIColor(rgb: color, a: alpha), .paragraphStyle: p]
        if let stroke { a[.strokeColor] = UIColor(rgb: stroke); a[.strokeWidth] = strokeOnly ? 3.0 : -4.0 }
        if let glow { let sh = NSShadow(); sh.shadowColor = UIColor(rgb: glow); sh.shadowBlurRadius = size * s.u * 0.35; sh.shadowOffset = .zero; a[.shadow] = sh }
        else if shadow { let sh = NSShadow(); sh.shadowColor = UIColor.black.withAlphaComponent(0.45); sh.shadowBlurRadius = size * s.u * 0.18; sh.shadowOffset = CGSize(width: 0, height: size * s.u * 0.05); a[.shadow] = sh }
        return NSAttributedString(string: str.isEmpty ? " " : str, attributes: a)
    }
    @discardableResult
    static func text(_ s: SC, _ root: CALayer?, _ str: String, size: CGFloat, color: UInt32, font: String? = nil, center: CGPoint, maxW: CGFloat? = nil, align: NSTextAlignment = .center, stroke: UInt32? = nil, strokeOnly: Bool = false, glow: UInt32? = nil, shadow: Bool = false, lh: CGFloat = 1.0, alpha: CGFloat = 1) -> CATextLayer {
        let at = att(s, str, size: size, color: color, font: font, align: align, stroke: stroke, strokeOnly: strokeOnly, glow: glow, shadow: shadow, lh: lh, alpha: alpha)
        let sz = Typo.measure(at, width: maxW ?? s.W * 0.88)
        let t = Typo.textLayer(at, size: CGSize(width: sz.width + size * s.u * 0.3, height: sz.height + size * s.u * 0.25))
        t.alignmentMode = align == .right ? .right : align == .left ? .left : .center
        t.position = center
        root?.addSublayer(t)
        return t
    }
    /// أكبر حجم (≤ max) يخلّي الجملة بسطر واحد بعرض w
    static func fit(_ s: SC, _ str: String, max m: CGFloat, w: CGFloat, font: String? = nil) -> CGFloat {
        var size = m
        while size > 30 {
            let at = att(s, str, size: size, color: 0, font: font)
            if at.boundingRect(with: CGSize(width: 100_000, height: 1000), options: [.usesLineFragmentOrigin], context: nil).width <= w { break }
            size *= 0.92
        }
        return size
    }
    static func wordW(_ s: SC, _ w: String, size: CGFloat, font: String? = nil) -> CGFloat {
        ceil(att(s, w, size: size, color: 0, font: font).boundingRect(with: CGSize(width: 100_000, height: 1000), options: [.usesLineFragmentOrigin], context: nil).width) + size * s.u * 0.18
    }

    // ── خلفيّة القالب ──
    static func bg(_ s: SC, _ root: CALayer, img: CGImage? = nil, dim: CGFloat = 0.62, blobs: Bool = true) {
        guard !s.clear else { return }
        let P = s.pal
        let g = CAGradientLayer(); g.frame = root.bounds
        g.colors = [UIColor(rgb: P.bg2).cgColor, UIColor(rgb: P.bg).cgColor]
        g.startPoint = CGPoint(x: 0.2, y: 0); g.endPoint = CGPoint(x: 0.8, y: 1)
        root.addSublayer(g)
        if let img {
            let b = Motion.image(s, img, root.bounds)
            s.key(b, "transform.scale", [(0, 1.18), (s.dur, 1.02)], ease: nil)
            root.addSublayer(b)
            root.addSublayer(Motion.box(s, root.bounds, color: P.light ? 0xFFFFFF : 0x000000, a: dim))
        }
        if blobs {
            for (i, (x, y, col)) in [(0.12, 0.18, P.a), (0.9, 0.82, P.b)].enumerated() {
                let r = CAGradientLayer(); r.type = .radial
                r.colors = [UIColor(rgb: col, a: P.light ? 0.45 : 0.4).cgColor, UIColor(rgb: col, a: 0).cgColor]
                r.startPoint = CGPoint(x: 0.5, y: 0.5); r.endPoint = CGPoint(x: 1, y: 1)
                let d = s.W * 1.2; r.bounds = CGRect(x: 0, y: 0, width: d, height: d); r.position = CGPoint(x: s.W * x, y: s.H * y)
                let to = CGPoint(x: r.position.x + (i == 0 ? 160 : -160) * s.u, y: r.position.y + (i == 0 ? 120 : -120) * s.u)
                s.key(r, "position", [(0, NSValue(cgPoint: r.position)), (s.dur, NSValue(cgPoint: to))], ease: nil)
                root.addSublayer(r)
            }
        }
        // حبيبات خفيفة = ملمس سينمائي
        if !P.light {
            let v = CAGradientLayer(); v.type = .radial; v.frame = root.bounds
            v.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.5).cgColor]
            v.startPoint = CGPoint(x: 0.5, y: 0.5); v.endPoint = CGPoint(x: 1.1, y: 1.1)
            root.addSublayer(v)
        }
    }

    // ── حركات ──
    static func shake(_ s: SC, _ l: CALayer, at times: [Double], amp: CGFloat = 22) {
        var px: [(Double, Any)] = [(0, 0.0)], py: [(Double, Any)] = [(0, 0.0)]
        for t in times {
            let a = amp * s.u
            px += [(t, 0.0), (t + 0.04, Double(a)), (t + 0.08, Double(-a * 0.7)), (t + 0.12, Double(a * 0.4)), (t + 0.18, 0.0)]
            py += [(t, 0.0), (t + 0.04, Double(-a * 0.6)), (t + 0.08, Double(a * 0.5)), (t + 0.12, Double(-a * 0.2)), (t + 0.18, 0.0)]
        }
        s.key(l, "transform.translation.x", dedupe(px), ease: nil)
        s.key(l, "transform.translation.y", dedupe(py), ease: nil)
    }
    static func dedupe(_ pts: [(Double, Any)]) -> [(Double, Any)] {
        var out: [(Double, Any)] = []
        for p in pts.sorted(by: { $0.0 < $1.0 }) { if let l = out.last, abs(l.0 - p.0) < 0.0005 { out[out.count - 1] = p } else { out.append(p) } }
        return out
    }
    /// يضرب من حجم كبير (ظهور + سكيل) — بطبقة وحدة
    static func punch(_ s: SC, _ l: CALayer, at t: Double, from: Double = 1.7, hold: Double? = nil, out: Double? = nil) {
        var sc: [(Double, Any)] = [(t, from), (t + 0.16, 0.94), (t + 0.26, 1.0)]
        var op: [(Double, Any)] = [(t - 0.001, 0.0), (t, 1.0)]
        if let o = out { sc += [(o, 1.0), (o + 0.12, 0.6)]; op += [(o, 1.0), (o + 0.1, 0.0)] }
        if let h = hold { sc.append((h, 1.06)) }
        s.key(l, "transform.scale", dedupe(sc), ease: nil)
        s.key(l, "opacity", dedupe(op), ease: nil, discrete: false)
    }
    static func show(_ s: SC, _ l: CALayer, from a: Double, to b: Double? = nil) {
        var op: [(Double, Any)] = [(max(0, a - 0.001), 0.0), (a, 1.0)]
        if let b { op += [(b - 0.001, 1.0), (b, 0.0)] }
        s.key(l, "opacity", dedupe(op), ease: nil)
    }
    static func slide(_ s: SC, _ l: CALayer, _ path: String, from: CGFloat, at t: Double, d: Double = 0.5, to: CGFloat = 0, ease: CAMediaTimingFunction? = Typo.out) {
        s.key(l, path, [(t, Double(from)), (t + d, Double(to))], ease: ease)
    }

    /// جملة كلمة كلمة تطلع من وراء قناع (سطور تلقائيّة، من اليمين لليسار)
    @discardableResult
    static func words(_ s: SC, _ root: CALayer, _ str: String, size: CGFloat, color: UInt32, centerY: CGFloat, t0: Double, stagger: Double = 0.08, maxW: CGFloat? = nil, font: String? = nil, accentLast: UInt32? = nil, glow: UInt32? = nil) -> CGFloat {
        let ws = Templates.words(str)
        guard !ws.isEmpty else { return 0 }
        let mw = maxW ?? s.W * 0.86
        var lines: [[(String, CGFloat)]] = [[]]
        var cur: CGFloat = 0
        let sp = size * s.u * 0.22
        for w in ws {
            let ww = wordW(s, w, size: size, font: font)
            if cur + ww > mw, !lines[lines.count - 1].isEmpty { lines.append([]); cur = 0 }
            lines[lines.count - 1].append((w, ww)); cur += ww + sp
        }
        let lh = size * s.u * 1.22
        let top = centerY - CGFloat(lines.count - 1) * lh / 2
        var k = 0
        for (li, line) in lines.enumerated() {
            let total = line.map(\.1).reduce(0, +) + sp * CGFloat(line.count - 1)
            var x = s.W / 2 + total / 2
            for (w, ww) in line {
                let mask = CALayer(); mask.frame = CGRect(x: x - ww - 10 * s.u, y: top + CGFloat(li) * lh - lh * 0.62, width: ww + 20 * s.u, height: lh * 1.24); mask.masksToBounds = true
                let isLast = li == lines.count - 1 && w == line.last?.0
                let t = text(s, mask, w, size: size, color: isLast ? (accentLast ?? color) : color, font: font, center: CGPoint(x: mask.bounds.midX, y: mask.bounds.midY), glow: glow)
                let tt = t0 + Double(k) * stagger
                slide(s, t, "transform.translation.y", from: lh * 1.05, at: tt, d: 0.45)
                root.addSublayer(mask)
                x -= ww + sp; k += 1
            }
        }
        return CGFloat(lines.count) * lh
    }

    /// رقم ينعدّ (طبقة نصّ بقيم متقطّعة)
    static func counter(_ s: SC, _ root: CALayer, to v: Double, decimals: Int = 0, from t0: Double, dur: Double, size: CGFloat, color: UInt32, center: CGPoint, font: String = "Anton", suffix: String = "", prefix: String = "", glow: UInt32? = nil) -> CATextLayer {
        let final = (decimals == 0 ? "\(Int(v.rounded()))" : String(format: "%.\(decimals)f", v))
        let l = text(s, root, prefix + final + suffix, size: size, color: color, font: font, center: center, glow: glow)
        let n = 26
        var times: [(Double, Any)] = []
        for i in 0...n {
            let k = Double(i) / Double(n), e = 1 - pow(1 - k, 3)
            let str = prefix + (decimals == 0 ? "\(Int((v * e).rounded()))" : String(format: "%.\(decimals)f", v * e)) + suffix
            times.append((t0 + dur * k, att(s, str, size: size, color: color, font: font, glow: glow)))
        }
        l.string = times.first?.1
        s.key(l, "string", times, discrete: true)
        return l
    }

    static func pill(_ s: SC, _ root: CALayer?, _ str: String, center: CGPoint, bg: UInt32, fg: UInt32, size: CGFloat = 40, font: String? = nil) -> CALayer {
        let t = text(s, nil, str, size: size, color: fg, font: font, center: .zero)
        let w = t.bounds.width + size * 0.9 * s.u, h = t.bounds.height + size * 0.3 * s.u
        let l = CALayer(); l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.position = center
        l.backgroundColor = UIColor(rgb: bg).cgColor; l.cornerRadius = h / 2
        t.position = CGPoint(x: w / 2, y: h / 2); l.addSublayer(t)
        root?.addSublayer(l)
        return l
    }
    static func ring(_ s: SC, d: CGFloat, color: UInt32, width: CGFloat, center: CGPoint, a: CGFloat = 1) -> CAShapeLayer {
        let r = CAShapeLayer()
        r.path = UIBezierPath(arcCenter: .zero, radius: d / 2, startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: true).cgPath
        r.position = center; r.fillColor = nil; r.strokeColor = UIColor(rgb: color, a: a).cgColor; r.lineWidth = width; r.lineCap = .round
        return r
    }
    /// رقم مزيّف ثابت لكلّ i (توزيع بلا عشوائيّة حقيقيّة حتى المعاينة = التصدير)
    static func rnd(_ i: Int, _ salt: Int = 0) -> CGFloat {
        var x = UInt32(truncatingIfNeeded: i &* 2654435761 &+ salt &* 40503 &+ 12345)
        x ^= x >> 13; x = x &* 0x5bd1e995; x ^= x >> 15
        return CGFloat(x % 10_000) / 10_000
    }
    static func posterSize(_ s: SC, w frac: CGFloat) -> CGSize { let w = s.W * frac; return CGSize(width: w, height: w * 1.5) }
    static func lines(_ s: SC, _ k: String) -> [String] { s.p(k).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }

    // ═══ الموزّع ═══
    static func scene(_ s: SC, _ root: CALayer) -> Bool {
        switch s.c.scene {
        case "k-bg": bg(s, root); if s.clear { root.backgroundColor = UIColor(rgb: s.pal.bg).cgColor }
        case "k-slam": slam(s, root)
        case "k-reveal": reveal(s, root)
        case "k-split": split(s, root)
        case "k-count": count(s, root)
        case "k-321": c321(s, root)
        case "k-quote": quote(s, root)
        case "k-rate": rate(s, root)
        case "k-rank": rank(s, root)
        case "k-versus": versus(s, root)
        case "k-grid": grid(s, root)
        case "k-carousel": carousel(s, root)
        case "k-plus": plus(s, root)
        case "k-hook", "k-hookover": hook(s, root)
        case "k-match": match(s, root)
        case "k-goal": goal(s, root)
        case "k-outro": outro(s, root)
        case "t-duck": duck(s, root)
        case "t-duck-answer": duckAnswer(s, root)
        case "t-duckwalk": duckWalk(s, root)
        case "t-loading": loading(s, root)
        case "t-born": born(s, root)
        case "t-blind": blind(s, root)
        case "t-pick": pick(s, root)
        case "t-guess": guess(s, root)
        case "t-emoji": emoji(s, root)
        case "t-coexist": coexist(s, root)
        case "t-wipe": wipe(s, root)
        case "t-when": when(s, root)
        case "t-pov": pov(s, root)
        case "t-nobody": nobody(s, root)
        case "t-react": react(s, root)
        default: return false
        }
        return true
    }

    // ═══════════ المشاهد ═══════════

    /// كلمات تضرب ويّا الإيقاع والخلفيّة تتقلّب ألوان
    static func slam(_ s: SC, _ root: CALayer) {
        let P = s.pal
        var ws = Templates.words(s.p("title", "دورلي")); if ws.isEmpty { ws = ["دورلي"] }
        let ts = Templates.slamTimes(ws.count, dur: s.dur)
        let cam = CALayer(); cam.frame = root.bounds
        if !s.clear { root.backgroundColor = UIColor(rgb: P.bg).cgColor }
        let cols: [(UInt32, UInt32)] = [(P.bg, P.a), (P.a, P.light ? 0xFFFFFF : P.bg), (P.b, P.light ? P.tx : P.bg), (P.bg2, P.tx)]
        for (i, w) in ws.enumerated() {
            let t0 = ts[i], t1 = i + 1 < ts.count ? ts[i + 1] : (ts.last! + 0.45)
            let (bgc, fg) = cols[i % cols.count]
            if !s.clear {
                let panel = Motion.box(s, root.bounds, color: bgc)
                show(s, panel, from: t0, to: t1); cam.addSublayer(panel)
            }
            let size = fit(s, w, max: w.count <= 3 ? 330 : 250, w: s.W * 0.84)
            let tl = text(s, cam, w, size: size, color: s.clear ? 0xFFFFFF : fg, center: CGPoint(x: s.W / 2, y: s.H * 0.47), stroke: s.clear ? 0x000000 : nil)
            let holder = CALayer(); holder.frame = root.bounds
            tl.removeFromSuperlayer(); holder.addSublayer(tl); cam.addSublayer(holder)
            holder.transform = CATransform3DMakeRotation((i % 2 == 0 ? 1 : -1) * 0.05, 0, 0, 1)
            punch(s, tl, at: t0, from: 2.2, out: t1)
        }
        // النهاية: الجملة كاملة صغيرة + سطر
        let end = (ts.last ?? 0) + 0.45
        let fin = CALayer(); fin.frame = root.bounds
        if !s.clear { fin.addSublayer(Motion.box(s, root.bounds, color: P.bg)) }
        let h = words(s, fin, s.p("title", "دورلي"), size: 96, color: s.clear ? 0xFFFFFF : P.tx, centerY: s.H * 0.44, t0: end, stagger: 0.05, accentLast: P.a)
        let sub = s.p("sub")
        if !sub.isEmpty { let p = pill(s, fin, sub, center: CGPoint(x: s.W / 2, y: s.H * 0.44 + h / 2 + 90 * s.u), bg: P.a, fg: P.light ? 0xFFFFFF : P.bg, size: 44); punch(s, p, at: end + 0.35, from: 0.3) }
        show(s, fin, from: end)
        cam.addSublayer(fin)
        shake(s, cam, at: ts + [end], amp: 18)
        root.addSublayer(cam)
    }

    /// البوستر يطير من العمق + لمعة + عنوان كلمة كلمة + شارة تختم
    static func reveal(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, img: s.blur(0), dim: 0.6)
        // أشعّة ضوء خلف البوستر
        let cy = s.tall ? s.H * 0.36 : s.H * 0.42
        let rays = CALayer(); rays.frame = root.bounds
        for i in 0..<12 {
            let r = CAGradientLayer(); r.bounds = CGRect(x: 0, y: 0, width: 70 * s.u, height: s.H * 1.3)
            r.colors = [UIColor(rgb: P.a, a: 0).cgColor, UIColor(rgb: P.a, a: 0.28).cgColor, UIColor(rgb: P.a, a: 0).cgColor]
            r.position = CGPoint(x: s.W / 2, y: cy); r.transform = CATransform3DMakeRotation(CGFloat(i) * .pi / 12, 0, 0, 1)
            rays.addSublayer(r)
        }
        rays.position = CGPoint(x: s.W / 2, y: s.H / 2)
        s.key(rays, "transform.rotation.z", [(0, 0.0), (s.dur, 0.5)], ease: nil)
        s.key(rays, "opacity", [(0.7, 0.0), (1.1, 1.0)], ease: nil)
        root.addSublayer(rays)
        let ps = posterSize(s, w: s.tall ? 0.56 : 0.34)
        let persp = CALayer(); persp.frame = root.bounds
        var m = CATransform3DIdentity; m.m34 = -1 / (1200 * s.u); persp.sublayerTransform = m
        let card = Motion.poster(s, s.img(0), CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height))
        let far = CATransform3DConcat(CATransform3DMakeRotation(1.1, 1, 0.3, 0), CATransform3DMakeScale(0.15, 0.15, 1))
        s.key(card, "transform", [(0, NSValue(caTransform3D: far)), (0.85, NSValue(caTransform3D: CATransform3DMakeRotation(-0.08, 0, 1, 0))), (s.dur, NSValue(caTransform3D: CATransform3DMakeRotation(0.12, 0.15, 1, 0)))], ease: Typo.out)
        s.key(card, "opacity", [(0, 0.0), (0.25, 1.0)], ease: nil)
        // لمعة
        let mask = CALayer(); mask.frame = card.bounds; mask.masksToBounds = true; mask.cornerRadius = 26 * s.u
        let shine = CAGradientLayer(); shine.frame = CGRect(x: 0, y: -ps.height * 0.2, width: ps.width * 0.5, height: ps.height * 1.4)
        shine.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.5).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        shine.startPoint = CGPoint(x: 0, y: 0.5); shine.endPoint = CGPoint(x: 1, y: 0.5)
        shine.transform = CATransform3DMakeRotation(0.3, 0, 0, 1)
        s.key(shine, "position.x", [(1.1, -ps.width * 0.5), (1.8, ps.width * 1.5)])
        mask.addSublayer(shine); card.addSublayer(mask)
        persp.addSublayer(card); root.addSublayer(persp)
        // النصوص
        let ty = cy + ps.height / 2 + 110 * s.u
        let h = words(s, root, s.p("title", "عنوان العمل"), size: 104, color: P.light ? P.tx : 0xFFFFFF, centerY: ty, t0: 1.0, stagger: 0.09, glow: P.light ? nil : P.a)
        let badge = pill(s, root, s.p("badge", s.p("date", "جديد على دورلي")), center: CGPoint(x: s.W / 2 + ps.width * 0.32, y: cy - ps.height / 2 + 40 * s.u), bg: P.a, fg: P.light ? 0xFFFFFF : 0xFFFFFF, size: 40)
        badge.transform = CATransform3DMakeRotation(-0.12, 0, 0, 1)
        let bh = CALayer(); bh.frame = root.bounds; badge.removeFromSuperlayer(); bh.addSublayer(badge); root.addSublayer(bh)
        punch(s, badge, at: 1.7, from: 2.6)
        var y2 = ty + h / 2 + 46 * s.u
        let meta = s.p("meta", s.p("date"))
        if !meta.isEmpty { let ml = text(s, root, meta, size: 40, color: P.light ? P.tx : 0xE8DDD3, font: "Tajawal", center: CGPoint(x: s.W / 2, y: y2)); s.fadeIn(ml, 1.9, 0.4); y2 += 90 * s.u }
        let cta = s.p("cta")
        if !cta.isEmpty {
            let c = pill(s, root, cta, center: CGPoint(x: s.W / 2, y: y2 + 20 * s.u), bg: P.light ? P.tx : 0xFFFFFF, fg: P.light ? 0xFFFFFF : P.bg, size: 46)
            s.key(c, "transform.scale", [(2.3, 0.2), (2.55, 1.08), (2.7, 1.0), (3.4, 1.0), (3.6, 1.06), (3.8, 1.0), (4.4, 1.0), (4.6, 1.06), (4.8, 1.0)], ease: nil)
            s.key(c, "opacity", [(2.29, 0.0), (2.3, 1.0)], ease: nil)
        }
    }

    /// البوستر شرائح عموديّة تنزل وتصعد وتتركّب + عنوان مفرّغ ضخم وراه
    static func split(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, img: s.blur(0), dim: 0.72)
        let title = s.p("title", "مسلسل جديد")
        let big = text(s, root, title, size: fit(s, title, max: 300, w: s.W * 1.6), color: P.a, center: CGPoint(x: s.W / 2, y: s.H * 0.5), maxW: s.W * 3, stroke: P.a, strokeOnly: true, alpha: 0.6)
        s.key(big, "transform.translation.x", [(0, Double(-s.W * 0.4)), (s.dur, Double(s.W * 0.4))], ease: nil)
        let ps = posterSize(s, w: s.tall ? 0.62 : 0.36)
        let cy = s.tall ? s.H * 0.4 : s.H * 0.45
        let frame = CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height)
        let holder = CALayer(); holder.frame = frame
        holder.shadowColor = UIColor.black.cgColor; holder.shadowOpacity = 0.6; holder.shadowRadius = 40 * s.u
        let parts = 3
        for i in 0..<parts {
            let sl = CALayer(); let w = ps.width / CGFloat(parts)
            sl.frame = CGRect(x: CGFloat(i) * w, y: 0, width: w + 1, height: ps.height)
            sl.contents = s.img(0); sl.contentsGravity = .resizeAspectFill
            sl.contentsRect = CGRect(x: CGFloat(i) / CGFloat(parts), y: 0, width: 1 / CGFloat(parts), height: 1)
            if s.img(0) == nil { sl.backgroundColor = UIColor(rgb: i % 2 == 0 ? P.bg2 : P.a).cgColor }
            sl.masksToBounds = true
            let from = (i % 2 == 0 ? -1 : 1) * s.H
            s.key(sl, "transform.translation.y", [(0.05 + 0.25 * Double(i), Double(from)), (0.55 + 0.25 * Double(i), 0.0), (s.dur, Double((i % 2 == 0 ? 1 : -1) * 14 * s.u))])
            holder.addSublayer(sl)
        }
        holder.cornerRadius = 22 * s.u; holder.masksToBounds = false
        root.addSublayer(holder)
        let flash = Motion.box(s, root.bounds, color: 0xFFFFFF)
        s.key(flash, "opacity", [(0.9, 0.0), (0.95, 0.7), (1.25, 0.0)], ease: nil)
        root.addSublayer(flash)
        let ty = cy + ps.height / 2 + 100 * s.u
        let h = words(s, root, title, size: 100, color: P.light ? P.tx : 0xFFFFFF, centerY: ty, t0: 1.2, stagger: 0.08, accentLast: P.b)
        let badge = pill(s, root, s.p("badge", "مسلسل جديد"), center: CGPoint(x: s.W / 2, y: cy - ps.height / 2 - 60 * s.u), bg: P.a, fg: 0xFFFFFF, size: 40)
        punch(s, badge, at: 1.6, from: 0.2)
        let meta = s.p("meta")
        if !meta.isEmpty { let ml = text(s, root, meta, size: 40, color: P.light ? P.tx : 0xE4E8F5, font: "Tajawal", center: CGPoint(x: s.W / 2, y: ty + h / 2 + 50 * s.u)); s.fadeIn(ml, 2.0) }
    }

    /// رقم الحلقة ينعدّ وحلقة ضوء ترسم حوله
    static func count(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, img: s.blur(0), dim: 0.7)
        let ep = Double(s.p("episode", "1")) ?? 1
        let cy = s.H * (s.tall ? 0.34 : 0.4)
        let d = 560 * s.u
        let track = ring(s, d: d, color: P.tx, width: 18 * s.u, center: CGPoint(x: s.W / 2, y: cy), a: 0.12); root.addSublayer(track)
        let r = ring(s, d: d, color: P.a, width: 18 * s.u, center: CGPoint(x: s.W / 2, y: cy))
        r.shadowColor = UIColor(rgb: P.a).cgColor; r.shadowRadius = 24 * s.u; r.shadowOpacity = 0.9; r.shadowOffset = .zero
        s.key(r, "strokeEnd", [(0.2, 0.0), (1.75, 1.0)])
        root.addSublayer(r)
        let lab = text(s, root, "الحلقة", size: 56, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy - 150 * s.u)); s.fadeIn(lab, 0.3)
        let num = counter(s, root, to: ep, from: 0.2, dur: 1.55, size: 270, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy + 30 * s.u), glow: P.light ? nil : P.a)
        s.key(num, "transform.scale", [(1.75, 1.0), (1.85, 1.15), (2.0, 1.0)], ease: nil)
        // بوستر صغير ينزلق + الاسم
        let ps = posterSize(s, w: 0.26)
        let py = cy + d / 2 + ps.height / 2 + 60 * s.u
        let card = Motion.poster(s, s.img(0), CGRect(x: s.W * 0.74 - ps.width / 2, y: py - ps.height / 2, width: ps.width, height: ps.height))
        slide(s, card, "transform.translation.x", from: s.W * 0.6, at: 2.1, d: 0.6); s.fadeIn(card, 2.1, 0.2)
        root.addSublayer(card)
        let tx = CALayer(); tx.frame = CGRect(x: s.W * 0.08, y: py - ps.height / 2, width: s.W * 0.5, height: ps.height); root.addSublayer(tx)
        let t = text(s, tx, s.p("title", "اسم المسلسل"), size: 72, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: tx.bounds.width / 2, y: tx.bounds.height * 0.38), maxW: s.W * 0.5)
        slide(s, t, "transform.translation.x", from: -s.W * 0.5, at: 2.3, d: 0.6); s.fadeIn(t, 2.3, 0.2)
        let m = pill(s, tx, s.p("meta", "نزلت هسّه"), center: CGPoint(x: tx.bounds.width / 2, y: tx.bounds.height * 0.7), bg: P.a, fg: 0xFFFFFF, size: 36)
        punch(s, m, at: 2.6, from: 0.3)
    }

    /// ٣-٢-١ ويّا حلقة تنقص وألوان تنقلب
    static func c321(_ s: SC, _ root: CALayer) {
        let P = s.pal
        let step = s.dur / 3
        for i in 0..<3 {
            let t0 = Double(i) * step, t1 = t0 + step
            let L = CALayer(); L.frame = root.bounds
            if !s.clear { L.backgroundColor = UIColor(rgb: i % 2 == 0 ? P.bg : P.a).cgColor }
            let fg: UInt32 = i % 2 == 0 ? P.a : (P.light ? 0xFFFFFF : P.bg)
            let rr = ring(s, d: 640 * s.u, color: fg, width: 14 * s.u, center: CGPoint(x: s.W / 2, y: s.H * 0.46))
            s.key(rr, "strokeEnd", [(t0, 1.0), (t1, 0.0)], ease: nil)
            L.addSublayer(rr)
            let num = text(s, L, "\(3 - i)", size: 420, color: i % 2 == 0 ? (P.light ? P.tx : 0xFFFFFF) : fg, font: "Anton", center: CGPoint(x: s.W / 2, y: s.H * 0.46))
            punch(s, num, at: t0, from: 1.8, hold: t1)
            show(s, L, from: t0, to: i == 2 ? nil : t1)
            root.addSublayer(L)
        }
    }

    /// آلة كاتبة: الكلمات تنكتب ويّا مؤشّر يرمش
    static func quote(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, img: s.blur(0), dim: 0.66)
        let q = "«" + s.p("quote", "…") + "»"
        let ws = Templates.words(q)
        let size: CGFloat = ws.count > 10 ? 74 : 92
        let t = text(s, nil, q, size: size, color: P.light ? P.tx : 0xFFFFFF, font: s.fid, center: CGPoint(x: s.W / 2, y: s.H * 0.44), maxW: s.W * 0.82, lh: 1.15)
        // نبني نسخ تراكميّة (كلمة، كلمتين…) بقيم متقطّعة
        var times: [(Double, Any)] = []
        let per = min(0.22, 3.0 / Double(max(1, ws.count)))
        for i in 0...ws.count {
            let part = ws.prefix(i).joined(separator: " ") + (i < ws.count ? " ▍" : "")
            times.append((0.3 + Double(i) * per, att(s, part.isEmpty ? "▍" : part, size: size, color: P.light ? P.tx : 0xFFFFFF, font: s.fid, lh: 1.15)))
        }
        t.string = times.first?.1
        s.key(t, "string", times, discrete: true)
        root.addSublayer(t)
        let line = Motion.box(s, CGRect(x: s.W / 2 - 80 * s.u, y: t.frame.maxY + 30 * s.u, width: 160 * s.u, height: 8 * s.u), color: P.a, radius: 4 * s.u)
        s.key(line, "transform.scale.x", [(0.3 + per * Double(ws.count), 0.0), (0.8 + per * Double(ws.count), 1.0)])
        root.addSublayer(line)
        let src = s.p("title")
        if !src.isEmpty {
            let l = text(s, root, "— " + src, size: 50, color: P.a, font: "Tajawal", center: CGPoint(x: s.W / 2, y: line.frame.maxY + 70 * s.u))
            s.rise(l, 0.6 + per * Double(ws.count))
        }
        let ps = posterSize(s, w: 0.2)
        let card = Motion.poster(s, s.img(0), CGRect(x: s.W / 2 - ps.width / 2, y: s.H * 0.1, width: ps.width, height: ps.height))
        s.fadeIn(card, 0.1, 0.6); root.addSublayer(card)
    }

    /// نجوم + رقم ينعدّ + ٣ أشرطة
    static func rate(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, img: s.blur(0), dim: 0.7)
        let v = min(10, max(0, Double(s.p("rating", "8")) ?? 8))
        let ps = posterSize(s, w: s.tall ? 0.42 : 0.26)
        let cy = s.H * (s.tall ? 0.26 : 0.34)
        let card = Motion.poster(s, s.img(0), CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height))
        s.key(card, "transform.scale", [(0, 0.6), (0.5, 1.0)]); s.fadeIn(card, 0, 0.3); root.addSublayer(card)
        let ny = cy + ps.height / 2 + 140 * s.u
        _ = counter(s, root, to: v, decimals: 1, from: 0.8, dur: 1.2, size: 190, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2 + 60 * s.u, y: ny), glow: P.light ? nil : P.b)
        let of = text(s, root, "/10", size: 70, color: P.b, font: "Anton", center: CGPoint(x: s.W / 2 - 200 * s.u, y: ny + 40 * s.u)); s.fadeIn(of, 0.8)
        let st = Motion.stars(s, fill: v / 10, center: CGPoint(x: s.W / 2, y: ny + 140 * s.u), size: 70 * s.u, t0: 0.9)
        s.fadeIn(st, 0.8); root.addSublayer(st)
        let names = ["القصّة", "التمثيل", "الإخراج"]
        for i in 0..<3 {
            let val = min(10, max(0, Double(s.p("r\(i + 1)", "8")) ?? 8))
            let y = ny + (250 + CGFloat(i) * 90) * s.u
            let lab = text(s, root, names[i], size: 40, color: P.light ? P.tx : 0xFFFFFF, font: "Tajawal", center: CGPoint(x: s.W * 0.82, y: y))
            s.fadeIn(lab, 2.6 + 0.15 * Double(i))
            let w = s.W * 0.52
            let base = Motion.box(s, CGRect(x: s.W * 0.14, y: y - 12 * s.u, width: w, height: 24 * s.u), color: P.tx, a: 0.15, radius: 12 * s.u); root.addSublayer(base)
            let fill = Motion.box(s, CGRect(x: s.W * 0.14, y: y - 12 * s.u, width: w, height: 24 * s.u), color: i == 1 ? P.b : P.a, radius: 12 * s.u)
            fill.anchorPoint = CGPoint(x: 1, y: 0.5); fill.position = CGPoint(x: s.W * 0.14 + w, y: y)
            s.key(fill, "transform.scale.x", [(2.6 + 0.15 * Double(i), 0.0), (3.4 + 0.15 * Double(i), val / 10)])
            root.addSublayer(fill)
        }
        let tt = text(s, root, s.p("title"), size: 60, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.06 + 40 * s.u)); s.fadeIn(tt, 0.4)
    }

    /// الترتيب ٥←١: بطاقة تنقلب ورقم مفرّغ ضخم وراها
    static func rank(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let names = lines(s, "names")
        let n = max(1, min(5, Int(s.p("_n")) ?? 5))
        let ts = Templates.rankSlots(s.dur, n: n)
        for i in 0..<n {
            let rankNo = n - i
            let t0 = ts[i], t1 = i + 1 < n ? ts[i + 1] : s.dur + 1
            let L = CALayer(); L.frame = root.bounds
            let num = text(s, L, "\(rankNo)", size: 760, color: P.a, font: "Anton", center: CGPoint(x: s.W * 0.5, y: s.H * 0.42), stroke: P.a, strokeOnly: true, alpha: 0.9)
            s.key(num, "transform.scale", [(t0, 0.6), (t0 + 0.5, 1.0), (t1, 1.08)], ease: Typo.out)
            let ps = posterSize(s, w: s.tall ? 0.52 : 0.3)
            let persp = CALayer(); persp.frame = root.bounds
            var m = CATransform3DIdentity; m.m34 = -1 / (1000 * s.u); persp.sublayerTransform = m
            let card = Motion.poster(s, s.img(rankNo - 1), CGRect(x: s.W / 2 - ps.width / 2, y: s.H * 0.42 - ps.height / 2, width: ps.width, height: ps.height))
            s.key(card, "transform", [(t0, NSValue(caTransform3D: CATransform3DMakeRotation(.pi / 2, 0, 1, 0))), (t0 + 0.45, NSValue(caTransform3D: CATransform3DIdentity)), (min(t1, s.dur), NSValue(caTransform3D: CATransform3DMakeRotation(-0.08, 0, 1, 0)))], ease: Typo.out)
            persp.addSublayer(card); L.addSublayer(persp)
            let name = rankNo - 1 < names.count ? names[rankNo - 1] : ""
            if !name.isEmpty {
                let nl = text(s, L, name, size: 80, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.42 + ps.height / 2 + 90 * s.u))
                s.rise(nl, t0 + 0.3)
            }
            let tag = pill(s, L, "رقم \(rankNo)", center: CGPoint(x: s.W / 2, y: s.H * 0.42 - ps.height / 2 - 60 * s.u), bg: rankNo == 1 ? P.b : P.a, fg: rankNo == 1 ? P.bg : 0xFFFFFF, size: 44)
            punch(s, tag, at: t0 + 0.2, from: 0.3)
            show(s, L, from: t0, to: i + 1 < n ? t1 : nil)
            root.addSublayer(L)
        }
        let title = s.p("title")
        if !title.isEmpty { let tl = text(s, root, title, size: 54, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.08)); s.fadeIn(tl, 0) }
    }

    /// بوسترين يضربون من الجانبين + VS برق + تصويت
    static func versus(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let ps = posterSize(s, w: s.tall ? 0.42 : 0.28)
        let cy = s.H * 0.46
        for i in 0..<2 {
            let x = i == 0 ? s.W * 0.73 : s.W * 0.27
            let card = Motion.poster(s, s.img(i), CGRect(x: x - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height))
            let h = CALayer(); h.frame = root.bounds; h.addSublayer(card)
            h.transform = CATransform3DMakeRotation(i == 0 ? 0.06 : -0.06, 0, 0, 1)
            slide(s, card, "transform.translation.x", from: (i == 0 ? 1 : -1) * s.W, at: 0.05 + 0.3 * Double(i), d: 0.4)
            root.addSublayer(h)
            let lab = s.p(i == 0 ? "a" : "b")
            if !lab.isEmpty { let l = pill(s, root, lab, center: CGPoint(x: x, y: cy + ps.height / 2 + 60 * s.u), bg: i == 0 ? P.a : P.b, fg: i == 0 ? 0xFFFFFF : P.bg, size: 40); punch(s, l, at: 2.0 + 0.2 * Double(i), from: 0.3) }
        }
        let vs = text(s, root, "VS", size: 230, color: 0xFFFFFF, font: "Anton", center: CGPoint(x: s.W / 2, y: cy), stroke: P.a, glow: P.a)
        punch(s, vs, at: 0.8, from: 3.0)
        // ومضات برق
        for i in 0..<3 {
            let bolt = CAShapeLayer(); let p = UIBezierPath()
            var x = s.W / 2 + (rnd(i) - 0.5) * 200 * s.u; var y: CGFloat = 0
            p.move(to: CGPoint(x: x, y: y))
            while y < s.H { y += 90 * s.u; x += (rnd(i, Int(y)) - 0.5) * 120 * s.u; p.addLine(to: CGPoint(x: x, y: y)) }
            bolt.path = p.cgPath; bolt.strokeColor = UIColor(rgb: i == 1 ? P.b : 0xFFFFFF).cgColor; bolt.fillColor = nil; bolt.lineWidth = 6 * s.u
            bolt.shadowColor = UIColor(rgb: P.a).cgColor; bolt.shadowRadius = 20 * s.u; bolt.shadowOpacity = 1; bolt.shadowOffset = .zero
            s.key(bolt, "opacity", [(0, 0.0), (0.78 + 0.06 * Double(i), 1.0), (0.84 + 0.06 * Double(i), 0.0), (1.0 + 0.05 * Double(i), 0.8), (1.05 + 0.05 * Double(i), 0.0)], discrete: true)
            root.addSublayer(bolt)
        }
        let q = s.p("title", "شنو تختار؟")
        _ = words(s, root, q, size: 86, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.13, t0: 1.1, stagger: 0.07, accentLast: P.a)
        let cta = s.p("cta")
        if !cta.isEmpty { let c = text(s, root, cta, size: 46, color: P.light ? P.tx : 0xFFFFFF, font: "Tajawal", center: CGPoint(x: s.W / 2, y: s.H * 0.86)); s.rise(c, 2.6) }
    }

    /// كاميرا تبتعد من بوستر واحد لجدار ٣×٣ + عنوان
    static func grid(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, blobs: false)
        let wall = CALayer(); wall.frame = root.bounds
        let cols = 3, rows = s.tall ? 4 : 3
        let gap = 22 * s.u
        let cw = (s.W * 1.1 - gap * CGFloat(cols - 1)) / CGFloat(cols), ch = cw * 1.5
        let totalH = ch * CGFloat(rows) + gap * CGFloat(rows - 1)
        for r in 0..<rows {
            let row = CALayer(); row.frame = root.bounds
            for c in 0..<cols {
                let idx = r * cols + c
                let x = -s.W * 0.05 + CGFloat(c) * (cw + gap), y = s.H / 2 - totalH / 2 + CGFloat(r) * (ch + gap)
                row.addSublayer(Motion.image(s, s.img(idx), CGRect(x: x, y: y, width: cw, height: ch), radius: 20 * s.u))
            }
            let dir: CGFloat = r % 2 == 0 ? 1 : -1
            s.key(row, "transform.translation.x", [(0, Double(-dir * 60 * s.u)), (s.dur, Double(dir * 60 * s.u))], ease: nil)
            wall.addSublayer(row)
        }
        // تبدي مقرّبة على البوستر الوسطاني
        let k = min(s.W / cw, s.H / ch) * 1.05
        s.key(wall, "transform.scale", [(0, Double(k)), (0.3, Double(k)), (1.5, 1.0), (s.dur, 0.94)], ease: Typo.io)
        wall.transform = CATransform3DMakeRotation(-0.06, 0, 0, 1)
        root.addSublayer(wall)
        let shade = CAGradientLayer(); shade.frame = root.bounds
        shade.colors = [UIColor(rgb: P.bg, a: 0.2).cgColor, UIColor(rgb: P.bg, a: 0.92).cgColor, UIColor(rgb: P.bg, a: 0.2).cgColor]
        shade.locations = [0, 0.5, 1]
        s.key(shade, "opacity", [(1.3, 0.0), (1.7, 1.0)], ease: nil)
        root.addSublayer(shade)
        let h = words(s, root, s.p("title", "ترشيحات دورلي"), size: 108, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.46, t0: 1.6, stagger: 0.08, accentLast: P.a)
        let sub = s.p("sub")
        if !sub.isEmpty { let p = pill(s, root, sub, center: CGPoint(x: s.W / 2, y: s.H * 0.46 + h / 2 + 80 * s.u), bg: P.a, fg: 0xFFFFFF, size: 42); punch(s, p, at: 2.2, from: 0.3) }
    }

    /// حلقة بوسترات ثلاثيّة الأبعاد تلفّ
    static func carousel(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let n = max(5, min(8, s.n == 0 ? 7 : s.n))
        let ps = posterSize(s, w: s.tall ? 0.34 : 0.2)
        let R = s.W * (s.tall ? 0.42 : 0.36)
        let cy = s.H * (s.tall ? 0.4 : 0.44)
        let persp = CALayer(); persp.frame = root.bounds
        var m = CATransform3DIdentity; m.m34 = -1 / (1600 * s.u); persp.sublayerTransform = m
        let steps = 40
        for i in 0..<n {
            let card = Motion.poster(s, s.img(i), CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height))
            var tr: [(Double, Any)] = [], z: [(Double, Any)] = [], op: [(Double, Any)] = []
            for k in 0...steps {
                let t = s.dur * Double(k) / Double(steps)
                let spin = 0.35 + 1.6 * (t / s.dur) + (t < 1.2 ? (1.2 - t) * 1.4 : 0)
                let th = Double(i) / Double(n) * 2 * .pi + spin
                let x = CGFloat(sin(th)) * R, zz = CGFloat(cos(th)) * R
                tr.append((t, NSValue(caTransform3D: CATransform3DRotate(CATransform3DMakeTranslation(x, 0, zz - R * 0.4), CGFloat(th), 0, 1, 0))))
                z.append((t, Double(zz)))
                op.append((t, 0.35 + 0.65 * Double((cos(th) + 1) / 2)))
            }
            s.key(card, "transform", tr, ease: nil); s.key(card, "zPosition", z, ease: nil); s.key(card, "opacity", op, ease: nil)
            persp.addSublayer(card)
        }
        root.addSublayer(persp)
        let ty = cy + ps.height / 2 + 150 * s.u
        let h = words(s, root, s.p("title", "بالسينما هسّه"), size: 96, color: P.light ? P.tx : 0xFFFFFF, centerY: ty, t0: 1.3, stagger: 0.08, accentLast: P.a)
        let sub = s.p("sub")
        if !sub.isEmpty { let l = text(s, root, sub, size: 44, color: P.b, font: "Tajawal", center: CGPoint(x: s.W / 2, y: ty + h / 2 + 50 * s.u)); s.fadeIn(l, 2.0) }
    }

    /// ٣ بطاقات أسعار تنفرش مثل ورق اللعب
    static func plus(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let crown = text(s, root, "👑", size: 150, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.13)); punch(s, crown, at: 0.1, from: 0.2)
        let t = text(s, root, s.p("title", "دورلي بلس"), size: 120, color: P.light ? P.tx : P.a, center: CGPoint(x: s.W / 2, y: s.H * 0.23), glow: P.light ? nil : P.a); s.rise(t, 0.2)
        let sub = text(s, root, s.p("sub", "بلا ولا إعلان"), size: 46, color: P.light ? P.tx : 0xFFFFFF, font: "Tajawal", center: CGPoint(x: s.W / 2, y: s.H * 0.3)); s.fadeIn(sub, 0.5)
        let names = ["شهر", "٣ أشهر", "سنة"], prices = [s.p("p1", "2$"), s.p("p2", "5$"), s.p("p3", "15$")]
        let cw = s.W * 0.3, ch = cw * 1.35, cy = s.H * 0.55
        for i in 0..<3 {
            let best = i == 2
            let card = CALayer(); card.bounds = CGRect(x: 0, y: 0, width: cw, height: ch); card.position = CGPoint(x: s.W / 2, y: cy)
            card.backgroundColor = UIColor(rgb: best ? P.a : P.bg2).cgColor; card.cornerRadius = 30 * s.u
            card.borderColor = UIColor(rgb: best ? P.b : P.tx, a: best ? 1 : 0.2).cgColor; card.borderWidth = 3 * s.u
            card.shadowColor = UIColor.black.cgColor; card.shadowOpacity = 0.5; card.shadowRadius = 30 * s.u
            text(s, card, names[i], size: 46, color: best ? 0xFFFFFF : (P.light ? P.tx : 0xFFFFFF), font: "Tajawal", center: CGPoint(x: cw / 2, y: ch * 0.24))
            text(s, card, prices[i], size: 110, color: best ? 0xFFFFFF : P.a, font: "Anton", center: CGPoint(x: cw / 2, y: ch * 0.56))
            if best { let b = pill(s, card, "الأوفر", center: CGPoint(x: cw / 2, y: ch * 0.86), bg: P.b, fg: P.bg, size: 34); b.opacity = 1 }
            let dx = CGFloat(1 - i) * (cw + 26 * s.u)
            let t0 = 0.3 + 0.25 * Double(i)
            s.key(card, "position", [(t0, NSValue(cgPoint: CGPoint(x: s.W / 2, y: s.H + ch))), (t0 + 0.4, NSValue(cgPoint: CGPoint(x: s.W / 2, y: cy))), (1.2, NSValue(cgPoint: CGPoint(x: s.W / 2, y: cy))), (1.6, NSValue(cgPoint: CGPoint(x: s.W / 2 + dx, y: cy)))])
            s.key(card, "transform.rotation.z", [(t0, Double(CGFloat(i - 1) * 0.2)), (1.2, Double(CGFloat(i - 1) * 0.12)), (1.6, 0.0)])
            if best { s.key(card, "transform.scale", [(1.6, 1.0), (1.8, 1.12), (2.0, 1.08)]) }
            root.addSublayer(card)
        }
        let cta = pill(s, root, Templates.site, center: CGPoint(x: s.W / 2, y: s.H * 0.8), bg: P.light ? P.tx : 0xFFFFFF, fg: P.light ? 0xFFFFFF : P.bg, size: 44)
        punch(s, cta, at: 2.4, from: 0.3)
    }

    /// غليتش RGB: ثلاث نسخ ملوّنة تتزحزح وتثبت
    static func hook(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let title = s.p("title", "لا تفوّت هذا")
        let size = fit(s, title, max: 150, w: s.W * 0.86)
        let cy = s.clear ? s.H * 0.2 : s.H * 0.46
        let jit: [(Double, Any)] = [(0, 30.0), (0.06, -20.0), (0.12, 14.0), (0.18, -8.0), (0.3, 0.0), (1.2, 0.0), (1.24, 18.0), (1.3, -10.0), (1.36, 0.0)]
        for (i, col) in [(0, P.b), (1, P.a)] {
            let l = text(s, root, title, size: size, color: col, center: CGPoint(x: s.W / 2, y: cy), maxW: s.W * 0.9, alpha: 0.85)
            s.key(l, "transform.translation.x", jit.map { ($0.0, ($0.1 as! Double) * (i == 0 ? 1 : -1) * Double(s.u)) }, discrete: true)
            s.key(l, "opacity", [(0, 0.9), (0.35, 0.0), (1.2, 0.0), (1.22, 0.85), (1.4, 0.0)], discrete: true)
        }
        let main = text(s, root, title, size: size, color: s.clear ? 0xFFFFFF : (P.light ? P.tx : 0xFFFFFF), center: CGPoint(x: s.W / 2, y: cy), maxW: s.W * 0.9, stroke: s.clear ? 0x000000 : nil)
        s.key(main, "transform.scale", [(0, 1.5), (0.25, 1.0), (s.dur, 1.06)], ease: Typo.out)
        for i in 0..<6 {
            let bar = Motion.box(s, CGRect(x: 0, y: s.H * rnd(i, 3), width: s.W, height: s.H * (0.01 + 0.03 * rnd(i, 9))), color: i % 2 == 0 ? P.a : P.b, a: 0.7)
            s.key(bar, "opacity", [(0, 0.0), (0.03 * Double(i), 1.0), (0.05 + 0.03 * Double(i), 0.0), (1.2, 1.0), (1.26, 0.0)], discrete: true)
            root.addSublayer(bar)
        }
        let sub = s.p("sub")
        if !sub.isEmpty { let p = pill(s, root, sub, center: CGPoint(x: s.W / 2, y: cy + 150 * s.u), bg: P.a, fg: 0xFFFFFF, size: 42); punch(s, p, at: 0.45, from: 0.3) }
    }

    /// الشاشة تنقسم مائل بين فريقين + ساعة
    static func match(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, blobs: false)
        for i in 0..<2 {
            let sh = CAShapeLayer(); let p = UIBezierPath()
            if i == 0 { p.move(to: .zero); p.addLine(to: CGPoint(x: s.W, y: 0)); p.addLine(to: CGPoint(x: s.W, y: s.H * 0.38)); p.addLine(to: CGPoint(x: 0, y: s.H * 0.5)) }
            else { p.move(to: CGPoint(x: 0, y: s.H * 0.54)); p.addLine(to: CGPoint(x: s.W, y: s.H * 0.42)); p.addLine(to: CGPoint(x: s.W, y: s.H)); p.addLine(to: CGPoint(x: 0, y: s.H)) }
            p.close(); sh.path = p.cgPath; sh.fillColor = UIColor(rgb: i == 0 ? P.bg2 : P.bg, a: 0.95).cgColor
            slide(s, sh, "transform.translation.x", from: (i == 0 ? 1 : -1) * s.W, at: 0.3 + 0.2 * Double(i), d: 0.45)
            root.addSublayer(sh)
            let name = s.p(i == 0 ? "t1" : "t2", i == 0 ? "الفريق الأوّل" : "الفريق الثاني")
            let y = i == 0 ? s.H * 0.24 : s.H * 0.72
            let l = text(s, root, name, size: fit(s, name, max: 130, w: s.W * 0.84), color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: y), glow: i == 0 ? P.a : nil)
            slide(s, l, "transform.translation.x", from: (i == 0 ? 1 : -1) * s.W * 0.8, at: 0.4 + 0.2 * Double(i), d: 0.5)
        }
        let line = Motion.box(s, CGRect(x: -s.W * 0.1, y: s.H * 0.46 - 6 * s.u, width: s.W * 1.2, height: 12 * s.u), color: P.a)
        line.transform = CATransform3DMakeRotation(-0.115, 0, 0, 1)
        s.key(line, "transform.scale.x", [(0.9, 0.0), (1.1, 1.0)]); root.addSublayer(line)
        let clock = CALayer(); clock.bounds = CGRect(x: 0, y: 0, width: 330 * s.u, height: 330 * s.u); clock.position = CGPoint(x: s.W / 2, y: s.H * 0.46)
        clock.backgroundColor = UIColor(rgb: P.a).cgColor; clock.cornerRadius = 165 * s.u
        clock.borderColor = UIColor.white.cgColor; clock.borderWidth = 8 * s.u
        text(s, clock, s.p("time", "21:00"), size: 92, color: P.bg, font: "Anton", center: CGPoint(x: 165 * s.u, y: 150 * s.u))
        text(s, clock, "VS", size: 44, color: 0xFFFFFF, font: "Anton", center: CGPoint(x: 165 * s.u, y: 240 * s.u))
        root.addSublayer(clock); punch(s, clock, at: 1.0, from: 2.4)
        let lg = pill(s, root, s.p("league", "الدوري"), center: CGPoint(x: s.W / 2, y: s.H * 0.08), bg: 0xFFFFFF, fg: P.bg, size: 40); punch(s, lg, at: 1.3, from: 0.3)
        let cta = pill(s, root, s.p("cta", "مباشر"), center: CGPoint(x: s.W / 2, y: s.H * 0.9), bg: P.a, fg: P.bg, size: 44); punch(s, cta, at: 1.6, from: 0.3)
    }

    /// هدف: انفجار خطوط + قصاصات + نتيجة
    static func goal(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let cam = CALayer(); cam.frame = root.bounds
        let c = CGPoint(x: s.W / 2, y: s.H * 0.44)
        for i in 0..<24 {
            let a = CGFloat(i) / 24 * 2 * .pi
            let ln = CAShapeLayer(); let p = UIBezierPath()
            p.move(to: CGPoint(x: c.x + cos(a) * 120 * s.u, y: c.y + sin(a) * 120 * s.u))
            p.addLine(to: CGPoint(x: c.x + cos(a) * s.H, y: c.y + sin(a) * s.H))
            ln.path = p.cgPath; ln.strokeColor = UIColor(rgb: i % 2 == 0 ? P.a : 0xFFFFFF, a: 0.6).cgColor; ln.lineWidth = 10 * s.u; ln.lineCap = .round
            s.key(ln, "strokeEnd", [(0.1, 0.0), (0.4, 1.0)]); s.key(ln, "strokeStart", [(0.3, 0.0), (0.9, 1.0)])
            cam.addSublayer(ln)
        }
        for i in 0..<40 {
            let piece = Motion.box(s, CGRect(x: -12 * s.u, y: -6 * s.u, width: 24 * s.u, height: 12 * s.u), color: [P.a, P.b, 0xFFFFFF, 0xFFC83D][i % 4])
            let sx = c.x + (rnd(i) - 0.5) * 300 * s.u, ex = s.W * rnd(i, 5), ey = s.H * (0.6 + 0.5 * rnd(i, 7))
            piece.position = CGPoint(x: sx, y: c.y)
            s.key(piece, "position", [(0.15, NSValue(cgPoint: CGPoint(x: sx, y: c.y))), (0.6, NSValue(cgPoint: CGPoint(x: ex, y: s.H * 0.1 * rnd(i, 2)))), (s.dur, NSValue(cgPoint: CGPoint(x: ex + 80 * s.u, y: ey)))], ease: nil)
            s.key(piece, "transform.rotation.z", [(0.15, 0.0), (s.dur, Double(rnd(i, 4) * 20))], ease: nil)
            s.key(piece, "opacity", [(0.14, 0.0), (0.15, 1.0)], ease: nil)
            cam.addSublayer(piece)
        }
        let title = s.p("title", "هدف!")
        let t = text(s, cam, title, size: fit(s, title, max: 300, w: s.W * 0.9), color: 0xFFFFFF, center: c, stroke: P.a, glow: P.a)
        punch(s, t, at: 0.12, from: 3.2, hold: s.dur)
        let sc = text(s, cam, s.p("score", ""), size: 170, color: P.a, font: "Anton", center: CGPoint(x: s.W / 2, y: c.y + 260 * s.u))
        punch(s, sc, at: 0.9, from: 0.3)
        let pl = s.p("player")
        if !pl.isEmpty { let p = pill(s, cam, pl, center: CGPoint(x: s.W / 2, y: c.y + 420 * s.u), bg: 0xFFFFFF, fg: P.bg, size: 46); punch(s, p, at: 1.3, from: 0.3) }
        shake(s, cam, at: [0.15, 0.9], amp: 30)
        root.addSublayer(cam)
    }

    /// الختام: الشعار يتركّب + حساباتنا + الرابط ينبض
    static func outro(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let cy = s.H * 0.36
        for i in 0..<3 {
            let r = ring(s, d: (330 + CGFloat(i) * 120) * s.u, color: P.a, width: 4 * s.u, center: CGPoint(x: s.W / 2, y: cy), a: 0.5 - CGFloat(i) * 0.13)
            r.lineDashPattern = [NSNumber(value: Double(40 + i * 24) * Double(s.u)), NSNumber(value: Double(26) * Double(s.u))]
            s.key(r, "transform.rotation.z", [(0, 0.0), (s.dur, (i % 2 == 0 ? 1 : -1) * Double.pi * 0.7)], ease: nil)
            s.key(r, "strokeEnd", [(0.1 * Double(i), 0.0), (0.6 + 0.1 * Double(i), 1.0)])
            root.addSublayer(r)
        }
        let (m, parts) = Motion.mark(s, size: 230 * s.u, center: CGPoint(x: s.W / 2, y: cy))
        for (i, pl) in parts.enumerated() { s.pop(pl, 0.08 * Double(i), from: 0.1) }
        root.addSublayer(m)
        let name = text(s, root, "دورلي", size: 130, color: P.light ? P.tx : 0xFFFFFF, font: "Lalezar", center: CGPoint(x: s.W / 2, y: cy + 290 * s.u)); s.rise(name, 0.45)
        let sub = text(s, root, s.p("sub", "تابعنا حتى ما يفوتك شي"), size: 44, color: P.light ? P.tx : 0xEEE4DA, font: "Tajawal", center: CGPoint(x: s.W / 2, y: cy + 390 * s.u)); s.fadeIn(sub, 0.7)
        let ig = pill(s, root, "Instagram  " + Brand.ig, center: CGPoint(x: s.W / 2, y: cy + 490 * s.u), bg: P.bg2, fg: P.light ? P.tx : 0xFFFFFF, size: 36, font: "Changa"); punch(s, ig, at: 0.9, from: 0.4)
        let tg = pill(s, root, "Telegram  " + Brand.tg, center: CGPoint(x: s.W / 2, y: cy + 575 * s.u), bg: P.bg2, fg: P.light ? P.tx : 0xFFFFFF, size: 36, font: "Changa"); punch(s, tg, at: 1.05, from: 0.4)
        let url = pill(s, root, s.p("cta", Templates.site), center: CGPoint(x: s.W / 2, y: cy + 680 * s.u), bg: P.a, fg: 0xFFFFFF, size: 44, font: "Changa")
        s.key(url, "transform.scale", [(1.2, 0.2), (1.45, 1.08), (1.6, 1.0), (2.2, 1.0), (2.4, 1.07), (2.6, 1.0)], ease: nil)
        s.key(url, "opacity", [(1.19, 0.0), (1.2, 1.0)], ease: nil)
    }

    // ═══════════ الترند ═══════════

    static func duckSpots(_ s: SC, _ n: Int) -> [CGPoint] {
        var pts: [CGPoint] = []
        let top = s.H * 0.22, bottom = s.H * 0.86
        var i = 0
        while pts.count < n && i < 600 {
            let p = CGPoint(x: s.W * (0.12 + 0.76 * rnd(i, 1)), y: top + (bottom - top) * rnd(i, 2))
            if pts.allSatisfy({ hypot($0.x - p.x, $0.y - p.y) > 190 * s.u }) || i > 500 { pts.append(p) }
            i += 1
        }
        return pts
    }
    static func pond(_ s: SC, _ root: CALayer) {
        let P = s.pal
        if s.clear { return }
        bg(s, root, blobs: false)
        // موج الماء
        for i in 0..<4 {
            let w = CAShapeLayer(); let p = UIBezierPath()
            let y0 = s.H * (0.3 + 0.18 * CGFloat(i))
            p.move(to: CGPoint(x: -s.W * 0.2, y: y0))
            var x = -s.W * 0.2
            while x < s.W * 1.3 { p.addQuadCurve(to: CGPoint(x: x + 120 * s.u, y: y0), controlPoint: CGPoint(x: x + 60 * s.u, y: y0 - 28 * s.u)); x += 120 * s.u }
            w.path = p.cgPath; w.strokeColor = UIColor(white: 1, alpha: 0.28).cgColor; w.fillColor = nil; w.lineWidth = 7 * s.u; w.lineCap = .round
            s.key(w, "transform.translation.x", [(0, 0.0), (s.dur, Double((i % 2 == 0 ? -1 : 1) * 120 * s.u))], ease: nil)
            root.addSublayer(w)
        }
        _ = P
    }
    static func duckLayer(_ s: SC, size: CGFloat, flip: Bool) -> CATextLayer {
        let d = text(s, nil, "🦆", size: size, color: 0xFFFFFF, center: .zero)
        if flip { d.transform = CATransform3DMakeScale(-1, 1, 1) }
        return d
    }
    /// البطّات تطلع ويّا الإيقاع
    static func duck(_ s: SC, _ root: CALayer) {
        let P = s.pal
        pond(s, root)
        let n = Templates.duckCount(s.c.params)
        let ts = Templates.duckTimes(n, dur: s.dur)
        let spots = duckSpots(s, n)
        let showCount = s.p("mode") == "عدّاد ظاهر"
        for (i, p) in spots.enumerated() {
            let holder = CALayer(); holder.frame = CGRect(x: p.x - 100 * s.u, y: p.y - 100 * s.u, width: 200 * s.u, height: 200 * s.u)
            let d = duckLayer(s, size: 150 + 40 * rnd(i, 8), flip: rnd(i, 6) > 0.5)
            d.position = CGPoint(x: 100 * s.u, y: 100 * s.u); holder.addSublayer(d)
            let t0 = ts[i]
            s.key(holder, "transform.scale", [(t0 - 0.001, 0.0), (t0, 0.2), (t0 + 0.14, 1.25), (t0 + 0.26, 0.92), (t0 + 0.36, 1.0)], ease: nil)
            // تتمايل
            var bob: [(Double, Any)] = [(0, 0.0)]
            var t = t0 + 0.4; var k = 0
            while t < s.dur { bob.append((t, Double((k % 2 == 0 ? 1 : -1) * 0.12))); t += 0.45; k += 1 }
            s.key(d, "transform.rotation.z", bob, ease: Typo.io)
            root.addSublayer(holder)
        }
        let q = s.p("q", "كم بطّة عدّيت؟ 🦆")
        let qp = CALayer(); qp.frame = root.bounds
        let tl = text(s, qp, q, size: fit(s, q, max: 96, w: s.W * 0.8), color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.13), stroke: P.light ? 0xFFFFFF : nil)
        let back = CALayer(); back.frame = tl.frame.insetBy(dx: -30 * s.u, dy: -14 * s.u); back.backgroundColor = UIColor(white: 1, alpha: P.light ? 0.75 : 0.12).cgColor; back.cornerRadius = back.bounds.height / 2
        qp.insertSublayer(back, at: 0)
        s.key(qp, "transform.translation.y", [(0, Double(-260 * s.u)), (0.5, 0.0)])
        root.addSublayer(qp)
        if showCount {
            let badge = CALayer(); badge.bounds = CGRect(x: 0, y: 0, width: 210 * s.u, height: 210 * s.u); badge.position = CGPoint(x: s.W * 0.82, y: s.H * 0.93)
            badge.backgroundColor = UIColor(rgb: P.a).cgColor; badge.cornerRadius = 105 * s.u
            let num = text(s, badge, "0", size: 120, color: 0xFFFFFF, font: "Anton", center: CGPoint(x: 105 * s.u, y: 105 * s.u))
            var vals: [(Double, Any)] = [(0, att(s, "0", size: 120, color: 0xFFFFFF, font: "Anton"))]
            for (i, t) in ts.enumerated() { vals.append((t, att(s, "\(i + 1)", size: 120, color: 0xFFFFFF, font: "Anton"))) }
            num.string = vals.first?.1
            s.key(num, "string", vals, discrete: true)
            var pulse: [(Double, Any)] = [(0, 1.0)]
            for t in ts { pulse += [(t, 1.0), (t + 0.08, 1.2), (t + 0.2, 1.0)] }
            s.key(badge, "transform.scale", dedupe(pulse), ease: nil)
            root.addSublayer(badge)
        }
    }
    /// الجواب: قرع طبول وبعدين الرقم الكبير والبطّات تقفز
    static func duckAnswer(_ s: SC, _ root: CALayer) {
        let P = s.pal
        pond(s, root)
        let n = Templates.duckCount(s.c.params)
        let dim = Motion.box(s, root.bounds, color: P.light ? 0xFFFFFF : 0x000000, a: 0.25); root.addSublayer(dim)
        let lab = text(s, root, s.p("answer", "الجواب الصحيح"), size: 80, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.28))
        s.key(lab, "opacity", [(0, 0.0), (0.2, 1.0)], ease: nil)
        s.key(lab, "transform.translation.x", [(0.2, 0.0), (0.25, Double(8 * s.u)), (0.3, Double(-8 * s.u)), (0.35, 0.0), (0.6, 0.0), (0.65, Double(8 * s.u)), (0.7, Double(-8 * s.u)), (0.75, 0.0), (1.0, 0.0), (1.05, Double(10 * s.u)), (1.1, Double(-10 * s.u)), (1.15, 0.0)], ease: nil)
        let num = text(s, root, "\(n)", size: 460, color: P.a, font: "Anton", center: CGPoint(x: s.W / 2, y: s.H * 0.5), stroke: 0xFFFFFF, glow: P.b)
        punch(s, num, at: 1.45, from: 3.0, hold: s.dur)
        for i in 0..<min(n, 7) {
            let d = duckLayer(s, size: 120, flip: i % 2 == 0)
            let x = s.W * (0.12 + 0.76 * CGFloat(i) / CGFloat(max(1, min(n, 7) - 1)))
            d.position = CGPoint(x: x, y: s.H * 0.78)
            var hop: [(Double, Any)] = [(1.5, 0.0)]
            var t = 1.55 + 0.05 * Double(i)
            while t < s.dur { hop += [(t, 0.0), (t + 0.15, Double(-70 * s.u)), (t + 0.3, 0.0)]; t += 0.34 }
            s.key(d, "transform.translation.y", dedupe(hop), ease: Typo.io)
            s.key(d, "opacity", [(1.49, 0.0), (1.5, 1.0)], ease: nil)
            root.addSublayer(d)
        }
    }
    /// طابور بطّ يعبر الشاشة
    static func duckWalk(_ s: SC, _ root: CALayer) {
        let P = s.pal
        pond(s, root)
        let y = s.H * 0.62
        for i in 0..<5 {
            let size: CGFloat = i == 0 ? 220 : 130
            let d = duckLayer(s, size: size, flip: true)
            let gap = 170 * s.u
            let x0 = s.W + 150 * s.u + CGFloat(i) * gap, x1 = -400 * s.u + CGFloat(i) * gap - s.W * 0.2
            d.position = CGPoint(x: x0, y: y + (i == 0 ? -40 * s.u : 20 * s.u))
            s.key(d, "position.x", [(0, Double(x0)), (s.dur, Double(x1))], ease: nil)
            var bob: [(Double, Any)] = []
            var t = 0.0; var k = 0
            while t <= s.dur { bob.append((t, Double((k % 2 == 0 ? 1 : -1) * 0.14))); t += 0.22; k += 1 }
            s.key(d, "transform.rotation.z", bob, ease: Typo.io)
            root.addSublayer(d)
        }
        _ = words(s, root, s.p("title", "أنا رايح أشوف فلم"), size: 96, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.24, t0: 0.3, stagger: 0.1, accentLast: P.b)
        let sub = s.p("sub")
        if !sub.isEmpty { let p = pill(s, root, sub, center: CGPoint(x: s.W / 2, y: s.H * 0.38), bg: P.a, fg: P.tx, size: 44); punch(s, p, at: 1.0, from: 0.3) }
    }

    /// تحميل ٠←١٠٠٪ وكلّ مرحلة صورة
    static func loading(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let labels = lines(s, "labels")
        let stages = 5
        let t0 = 0.4, span = s.dur - 1.4
        let ps = CGSize(width: s.W * 0.7, height: s.W * 0.7 * (s.tall ? 1.25 : 0.8))
        let cy = s.H * 0.42
        for i in 0..<stages {
            let a = t0 + Double(i) * span / Double(stages), b = t0 + Double(i + 1) * span / Double(stages)
            let L = CALayer(); L.frame = root.bounds
            let img = Motion.image(s, s.img(i), CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height), radius: 36 * s.u)
            img.borderColor = UIColor(rgb: P.a).cgColor; img.borderWidth = 6 * s.u
            if s.img(i) == nil { img.backgroundColor = UIColor(rgb: [P.bg2, P.a, P.b, P.bg2, P.a][i]).cgColor; text(s, img, ["🍿", "🛋️", "💡", "🎬", "✅"][i], size: 200, color: 0xFFFFFF, center: CGPoint(x: ps.width / 2, y: ps.height / 2)) }
            L.addSublayer(img)
            s.key(img, "transform.scale", [(a, 0.85), (a + 0.25, 1.0), (b, 1.03)])
            if i < labels.count || i == stages - 1 {
                let lab = i < labels.count ? labels[i] : "جاهز!"
                let l = pill(s, L, lab, center: CGPoint(x: s.W / 2, y: cy + ps.height / 2 + 70 * s.u), bg: P.b, fg: P.bg, size: 46)
                punch(s, l, at: a + 0.1, from: 0.4)
            }
            show(s, L, from: a, to: i == stages - 1 ? nil : b)
            root.addSublayer(L)
        }
        let by = cy + ps.height / 2 + 190 * s.u
        let bw = s.W * 0.78
        let base = Motion.box(s, CGRect(x: s.W / 2 - bw / 2, y: by - 22 * s.u, width: bw, height: 44 * s.u), color: P.tx, a: 0.15, radius: 22 * s.u); root.addSublayer(base)
        let fill = Motion.box(s, CGRect(x: s.W / 2 - bw / 2, y: by - 22 * s.u, width: bw, height: 44 * s.u), color: P.a, radius: 22 * s.u)
        fill.anchorPoint = CGPoint(x: 1, y: 0.5); fill.position = CGPoint(x: s.W / 2 + bw / 2, y: by)
        fill.shadowColor = UIColor(rgb: P.a).cgColor; fill.shadowRadius = 20 * s.u; fill.shadowOpacity = 0.9; fill.shadowOffset = .zero
        var pts: [(Double, Any)] = [(0, 0.0)]
        for i in 0...stages { pts.append((t0 + Double(i) * span / Double(stages), Double(i) / Double(stages))) }
        s.key(fill, "transform.scale.x", pts, ease: Typo.io)
        root.addSublayer(fill)
        _ = counter(s, root, to: 100, from: t0, dur: span, size: 110, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: by + 110 * s.u), suffix: "%", glow: P.light ? nil : P.a)
        _ = words(s, root, s.p("title", "تحميل…"), size: 80, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.08, t0: 0.05, stagger: 0.06)
        let flash = Motion.box(s, root.bounds, color: 0xFFFFFF)
        s.key(flash, "opacity", [(s.dur - 0.72, 0.0), (s.dur - 0.68, 0.85), (s.dur - 0.3, 0.0)], ease: nil)
        root.addSublayer(flash)
    }

    /// خُلقت لـ / مجبور على
    static func born(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, blobs: false)
        let half = s.H / 2
        for i in 0..<2 {
            let y0 = CGFloat(i) * half
            let img = Motion.image(s, s.img(i), CGRect(x: 0, y: y0, width: s.W, height: half))
            if s.img(i) == nil { img.backgroundColor = UIColor(rgb: i == 0 ? P.bg2 : P.bg).cgColor }
            let shade = CAGradientLayer(); shade.frame = img.bounds
            shade.colors = [UIColor.black.withAlphaComponent(0.1).cgColor, UIColor.black.withAlphaComponent(0.65).cgColor]
            img.addSublayer(shade)
            s.key(img, "opacity", [(i == 0 ? 0.0 : 2.6, 0.0), (i == 0 ? 0.2 : 2.75, 1.0)], ease: nil)
            root.addSublayer(img)
            let head = i == 0 ? "خُلقت حتى…" : "بس مجبور…"
            let hl = text(s, root, head, size: 56, color: i == 0 ? P.b : P.a, font: "Tajawal", center: CGPoint(x: s.W / 2, y: y0 + half * 0.32))
            s.fadeIn(hl, i == 0 ? 0.2 : 2.7)
            let body = s.p(i == 0 ? "born" : "forced")
            let bl = text(s, root, body, size: fit(s, body, max: 110, w: s.W * 0.86), color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: y0 + half * 0.55), maxW: s.W * 0.9)
            punch(s, bl, at: i == 0 ? 0.25 : 2.75, from: 1.8)
            if i == 0 {
                // شطب أحمر
                let st = CAShapeLayer(); let p = UIBezierPath()
                p.move(to: CGPoint(x: bl.frame.minX - 20 * s.u, y: bl.frame.midY + 10 * s.u)); p.addLine(to: CGPoint(x: bl.frame.maxX + 20 * s.u, y: bl.frame.midY - 16 * s.u))
                st.path = p.cgPath; st.strokeColor = UIColor(rgb: 0xFF2D3D).cgColor; st.lineWidth = 16 * s.u; st.lineCap = .round
                s.key(st, "strokeEnd", [(1.8, 0.0), (2.05, 1.0)])
                root.addSublayer(st)
            }
        }
        let div = Motion.box(s, CGRect(x: 0, y: half - 5 * s.u, width: s.W, height: 10 * s.u), color: P.a)
        s.key(div, "transform.scale.x", [(2.55, 0.0), (2.75, 1.0)]); root.addSublayer(div)
    }

    /// ترتيب أعمى: خانات ١-٥ وكلّ عمل يطلع بالنصّ ويروح لخانته
    static func blind(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let ranks = s.p("ranks", "3,1,5,2,4").split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }.map { max(1, min(5, $0)) }
        let names = lines(s, "names")
        let top = s.H * 0.2, slotH = s.H * 0.6 / 5
        let slotW = s.W * 0.86, sx = s.W * 0.07
        for k in 0..<5 {
            let y = top + CGFloat(k) * slotH
            let slot = Motion.box(s, CGRect(x: sx, y: y + 8 * s.u, width: slotW, height: slotH - 16 * s.u), color: P.tx, a: 0.1, radius: 24 * s.u)
            slot.borderColor = UIColor(rgb: P.tx, a: 0.25).cgColor; slot.borderWidth = 3 * s.u
            root.addSublayer(slot)
            let num = text(s, root, "\(k + 1)", size: 110, color: k == 0 ? P.b : P.a, font: "Anton", center: CGPoint(x: sx + slotW - 70 * s.u, y: y + slotH / 2))
            s.fadeIn(num, 0.1 * Double(k))
        }
        _ = words(s, root, s.p("title", "ترتيب أعمى"), size: 66, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.09, t0: 0, stagger: 0.05, maxW: s.W * 0.9)
        let n = 5
        var used = Set<Int>()
        for i in 0..<n {
            var r = i < ranks.count ? ranks[i] : i + 1
            while used.contains(r) { r = r % 5 + 1 }
            used.insert(r)
            let t = 0.9 + Double(i) * (s.dur - 1.6) / Double(n)
            let big = CGSize(width: s.W * 0.46, height: s.W * 0.69)
            let small = CGSize(width: (slotH - 30 * s.u) / 1.5, height: slotH - 30 * s.u)
            let ty = top + CGFloat(r - 1) * slotH + slotH / 2
            let card = Motion.image(s, s.img(i), CGRect(x: -big.width / 2, y: -big.height / 2, width: big.width, height: big.height), radius: 22 * s.u)
            let holder = CALayer(); holder.addSublayer(card)
            holder.position = CGPoint(x: s.W / 2, y: s.H * 0.5)
            let endScale = small.height / big.height
            let endPos = CGPoint(x: sx + 40 * s.u + small.width / 2, y: ty)
            s.key(holder, "position", [(t, NSValue(cgPoint: CGPoint(x: s.W / 2, y: s.H * 0.5))), (t + 0.7, NSValue(cgPoint: CGPoint(x: s.W / 2, y: s.H * 0.5))), (t + 1.05, NSValue(cgPoint: endPos))], ease: Typo.io)
            s.key(holder, "transform.scale", [(t, 0.2), (t + 0.18, 1.08), (t + 0.3, 1.0), (t + 0.7, 1.0), (t + 1.05, Double(endScale))], ease: Typo.io)
            s.key(holder, "opacity", [(t - 0.001, 0.0), (t, 1.0)], ease: nil)
            root.addSublayer(holder)
            let name = i < names.count ? names[i] : ""
            if !name.isEmpty {
                let nl = text(s, root, name, size: 54, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: sx + slotW / 2, y: ty), maxW: slotW * 0.55)
                s.fadeIn(nl, t + 1.0, 0.3)
            }
        }
    }

    /// عجلة الاختيار: مؤشّر يقفز بين ٤ ويوقف
    static func pick(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        _ = words(s, root, s.p("title", "شنو نشوف الليلة؟"), size: 90, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.1, t0: 0, stagger: 0.07, accentLast: P.a)
        let cw = s.W * 0.4, ch = cw * 1.5, gap = 30 * s.u
        let gx = s.W / 2 - cw - gap / 2, gy = s.H * 0.5 - ch - gap / 2
        var frames: [CGRect] = []
        let order = [1, 0, 2, 3]  // مع عقارب الساعة بالشاشة العربيّة
        for k in 0..<4 {
            let c = k % 2, r = k / 2
            let f = CGRect(x: gx + CGFloat(c) * (cw + gap), y: gy + CGFloat(r) * (ch + gap), width: cw, height: ch)
            frames.append(f)
            root.addSublayer(Motion.image(s, s.img(k), f, radius: 24 * s.u))
        }
        let win = max(1, min(4, Int(s.p("win", "3")) ?? 3)) - 1
        let sel = CALayer(); sel.bounds = CGRect(x: 0, y: 0, width: cw + 24 * s.u, height: ch + 24 * s.u)
        sel.borderColor = UIColor(rgb: P.a).cgColor; sel.borderWidth = 14 * s.u; sel.cornerRadius = 32 * s.u
        sel.shadowColor = UIColor(rgb: P.a).cgColor; sel.shadowRadius = 30 * s.u; sel.shadowOpacity = 1; sel.shadowOffset = .zero
        var t = 0.6, gapT = 0.08, k = 0
        var pos: [(Double, Any)] = []
        let stopAt = 4.1
        var seq: [Int] = []
        while t < stopAt { seq.append(order[k % 4]); pos.append((t, NSValue(cgPoint: CGPoint(x: frames[order[k % 4]].midX, y: frames[order[k % 4]].midY)))); k += 1; t += gapT; if t > 2.4 { gapT *= 1.22 } }
        pos.append((stopAt, NSValue(cgPoint: CGPoint(x: frames[win].midX, y: frames[win].midY))))
        sel.position = CGPoint(x: frames[order[0]].midX, y: frames[order[0]].midY)
        s.key(sel, "position", pos, discrete: true)
        s.key(sel, "opacity", [(0.59, 0.0), (0.6, 1.0)], ease: nil)
        root.addSublayer(sel)
        // الفائز يكبر والباقي يعتم
        let dim = CAShapeLayer(); let path = UIBezierPath(rect: root.bounds); path.append(UIBezierPath(roundedRect: frames[win], cornerRadius: 24 * s.u)); dim.path = path.cgPath; dim.fillRule = .evenOdd
        dim.fillColor = UIColor.black.withAlphaComponent(0.62).cgColor
        s.key(dim, "opacity", [(4.15, 0.0), (4.4, 1.0)], ease: nil); root.addSublayer(dim)
        let cta = pill(s, root, s.p("cta", "هذا هو!"), center: CGPoint(x: s.W / 2, y: s.H * 0.9), bg: P.a, fg: 0xFFFFFF, size: 56)
        punch(s, cta, at: 4.3, from: 0.3)
        _ = seq
    }

    /// تعرف الفيلم؟ تقريب على تفصيلة + عدّاد ثمّ الكشف
    static func guess(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, blobs: false)
        let reveal = s.dur - 1.6
        let ps = posterSize(s, w: s.tall ? 0.7 : 0.4)
        let cy = s.H * 0.46
        let frame = CGRect(x: s.W / 2 - ps.width / 2, y: cy - ps.height / 2, width: ps.width, height: ps.height)
        let card = Motion.image(s, s.img(0), frame, radius: 28 * s.u)
        let ax = 0.25 + 0.5 * rnd(7), ay = 0.2 + 0.4 * rnd(9)
        card.anchorPoint = CGPoint(x: ax, y: ay); card.position = CGPoint(x: frame.minX + ps.width * ax, y: frame.minY + ps.height * ay)
        s.key(card, "transform.scale", [(0, 5.5), (reveal - 0.05, 4.6), (reveal + 0.45, 1.0), (s.dur, 1.03)], ease: Typo.io)
        s.key(card, "position", [(reveal - 0.05, NSValue(cgPoint: CGPoint(x: s.W / 2, y: cy))), (reveal + 0.45, NSValue(cgPoint: card.position))], ease: Typo.io)
        let clip = CALayer(); clip.frame = root.bounds; clip.masksToBounds = true; clip.addSublayer(card); root.addSublayer(clip)
        // شبكة عدسة
        let lens = ring(s, d: s.W * 0.7, color: 0xFFFFFF, width: 6 * s.u, center: CGPoint(x: s.W / 2, y: cy), a: 0.7)
        s.key(lens, "opacity", [(0, 1.0), (reveal - 0.1, 1.0), (reveal, 0.0)], ease: nil); root.addSublayer(lens)
        let qt = s.p("q", "تعرف هذا الفيلم؟")
        let ql = text(s, root, qt, size: fit(s, qt, max: 84, w: s.W * 0.86), color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.1), glow: P.a)
        s.key(ql, "opacity", [(0, 0.0), (0.3, 1.0), (reveal, 1.0), (reveal + 0.2, 0.0)], ease: nil)
        // عدّاد
        let secs = max(1, Int(reveal - 1))
        for i in 0..<secs {
            let n = text(s, root, "\(secs - i)", size: 150, color: P.a, font: "Anton", center: CGPoint(x: s.W / 2, y: s.H * 0.88))
            punch(s, n, at: 1.0 + Double(i), from: 1.8, out: 1.0 + Double(i) + 0.9)
        }
        let name = text(s, root, s.p("title", "الجواب"), size: 96, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy + ps.height / 2 + 90 * s.u), glow: P.a)
        punch(s, name, at: reveal + 0.4, from: 2.0)
        let flash = Motion.box(s, root.bounds, color: 0xFFFFFF)
        s.key(flash, "opacity", [(reveal, 0.0), (reveal + 0.04, 0.8), (reveal + 0.35, 0.0)], ease: nil); root.addSublayer(flash)
    }

    /// خمّن من الإيموجي
    static func emoji(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        let es = Array(s.p("emojis", "🦁👑🌍")).filter { !$0.isWhitespace }.prefix(6).map(String.init)
        let qt = text(s, root, "خمّن الفيلم!", size: 110, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.12))
        punch(s, qt, at: 0.05, from: 2)
        let size: CGFloat = es.count > 3 ? 180 : 240
        let gap = size * 1.15 * s.u
        let total = gap * CGFloat(es.count - 1)
        let reveal = s.dur - 1.9
        for (i, e) in es.enumerated() {
            let l = text(s, root, e, size: size, color: 0xFFFFFF, center: CGPoint(x: s.W / 2 + total / 2 - CGFloat(i) * gap, y: s.H * 0.36))
            s.key(l, "transform.scale", [(0.5 + 0.55 * Double(i) - 0.001, 0.0), (0.5 + 0.55 * Double(i), 0.3), (0.62 + 0.55 * Double(i), 1.3), (0.75 + 0.55 * Double(i), 1.0), (reveal, 1.0), (reveal + 0.3, 0.55)], ease: nil)
            s.key(l, "position.y", [(reveal, Double(s.H * 0.36)), (reveal + 0.3, Double(s.H * 0.2))])
        }
        // شريط وقت
        let bw = s.W * 0.7
        let bar = Motion.box(s, CGRect(x: s.W / 2 - bw / 2, y: s.H * 0.56, width: bw, height: 26 * s.u), color: P.a, radius: 13 * s.u)
        s.key(bar, "transform.scale.x", [(0.5 + 0.55 * Double(es.count), 1.0), (reveal, 0.0)], ease: nil)
        s.key(bar, "opacity", [(0.5 + 0.55 * Double(es.count), 1.0), (reveal, 1.0), (reveal + 0.01, 0.0)], ease: nil)
        root.addSublayer(bar)
        let ps = posterSize(s, w: s.tall ? 0.44 : 0.26)
        let card = Motion.poster(s, s.img(0), CGRect(x: s.W / 2 - ps.width / 2, y: s.H * 0.58 - ps.height / 2 + 60 * s.u, width: ps.width, height: ps.height))
        punch(s, card, at: reveal + 0.15, from: 0.2)
        root.addSublayer(card)
        let name = text(s, root, s.p("title", "الجواب"), size: 90, color: P.light ? P.tx : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.58 + ps.height / 2 + 130 * s.u))
        punch(s, name, at: reveal + 0.35, from: 1.8)
    }

    /// يگدرون يعيشون سوا
    static func coexist(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root)
        _ = words(s, root, s.p("title", "هذولي يگدرون يعيشون سوا"), size: 80, color: P.light ? P.tx : 0xFFFFFF, centerY: s.H * 0.14, t0: 1.6, stagger: 0.07, accentLast: P.a)
        let w = s.W * 0.42, h = w * 1.3, cy = s.H * 0.48
        for i in 0..<2 {
            let x = i == 0 ? s.W * 0.74 : s.W * 0.26
            let img = Motion.image(s, s.img(i), CGRect(x: x - w / 2, y: cy - h / 2, width: w, height: h), radius: 30 * s.u)
            if s.img(i) == nil { img.backgroundColor = UIColor(rgb: i == 0 ? P.a : P.b).cgColor }
            img.borderColor = UIColor.white.cgColor; img.borderWidth = 8 * s.u
            let hold = CALayer(); hold.frame = root.bounds; hold.addSublayer(img)
            hold.transform = CATransform3DMakeRotation(i == 0 ? 0.07 : -0.07, 0, 0, 1)
            slide(s, img, "transform.translation.y", from: (i == 0 ? -1 : 1) * s.H, at: 0.2 + 0.3 * Double(i), d: 0.5)
            root.addSublayer(hold)
            let lab = pill(s, root, s.p(i == 0 ? "l1" : "l2"), center: CGPoint(x: x, y: cy + h / 2 + 60 * s.u), bg: 0xFFFFFF, fg: P.tx == 0xFFFFFF ? P.bg : P.tx, size: 44)
            punch(s, lab, at: 0.8 + 0.2 * Double(i), from: 0.3)
        }
        let heart = text(s, root, "🤝", size: 170, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy))
        s.key(heart, "transform.scale", [(1.2, 0.0), (1.35, 1.3), (1.5, 1.0), (2.2, 1.0), (2.35, 1.15), (2.5, 1.0), (3.2, 1.0), (3.35, 1.15), (3.5, 1.0)], ease: nil)
    }

    /// قبل / بعد: خطّ يمسح
    static func wipe(_ s: SC, _ root: CALayer) {
        let P = s.pal
        bg(s, root, blobs: false)
        let after = Motion.image(s, s.img(1), root.bounds); if s.img(1) == nil { after.backgroundColor = UIColor(rgb: P.a).cgColor }
        root.addSublayer(after)
        let before = Motion.image(s, s.img(0), root.bounds); if s.img(0) == nil { before.backgroundColor = UIColor(rgb: P.bg2).cgColor }
        let m = CALayer(); m.backgroundColor = UIColor.black.cgColor; m.anchorPoint = CGPoint(x: 0, y: 0.5); m.bounds = root.bounds; m.position = CGPoint(x: 0, y: s.H / 2)
        s.key(m, "bounds.size.width", [(0.8, Double(s.W)), (1.6, Double(s.W * 0.5)), (2.6, Double(s.W * 0.5)), (3.4, 0.0)], ease: Typo.io)
        before.mask = m
        root.addSublayer(before)
        let line = Motion.box(s, CGRect(x: -5 * s.u, y: 0, width: 10 * s.u, height: s.H), color: 0xFFFFFF)
        line.shadowColor = UIColor.black.cgColor; line.shadowRadius = 10 * s.u; line.shadowOpacity = 0.6
        s.key(line, "position.x", [(0.8, Double(s.W)), (1.6, Double(s.W * 0.5)), (2.6, Double(s.W * 0.5)), (3.4, 0.0)], ease: Typo.io)
        root.addSublayer(line)
        let knob = text(s, root, "⇆", size: 80, color: P.bg, font: "ReadexPro", center: CGPoint(x: s.W, y: s.H / 2))
        let kb = CALayer(); kb.bounds = CGRect(x: 0, y: 0, width: 120 * s.u, height: 120 * s.u); kb.cornerRadius = 60 * s.u; kb.backgroundColor = UIColor.white.cgColor
        knob.removeFromSuperlayer(); knob.position = CGPoint(x: 60 * s.u, y: 60 * s.u); kb.addSublayer(knob)
        kb.position = CGPoint(x: s.W, y: s.H / 2)
        s.key(kb, "position.x", [(0.8, Double(s.W)), (1.6, Double(s.W * 0.5)), (2.6, Double(s.W * 0.5)), (3.4, 0.0)], ease: Typo.io)
        root.addSublayer(kb)
        let b = pill(s, root, s.p("l1", "قبل"), center: CGPoint(x: s.W * 0.78, y: s.H * 0.1), bg: 0x000000, fg: 0xFFFFFF, size: 48)
        s.fadeIn(b, 0.2)
        let a = pill(s, root, s.p("l2", "بعد"), center: CGPoint(x: s.W * 0.22, y: s.H * 0.1), bg: P.a, fg: 0xFFFFFF, size: 48)
        s.fadeIn(a, 1.4)
    }

    /// لمّا الحياة تنطيك… سوّي…
    static func when(_ s: SC, _ root: CALayer) {
        let P = s.pal
        let mid = s.dur / 2
        for i in 0..<2 {
            let L = CALayer(); L.frame = root.bounds
            let img = Motion.image(s, s.img(i), root.bounds); if s.img(i) == nil { img.backgroundColor = UIColor(rgb: i == 0 ? P.bg2 : P.a).cgColor }
            L.addSublayer(img)
            L.addSublayer(Motion.box(s, root.bounds, color: 0x000000, a: 0.45))
            s.key(img, "transform.scale", [(i == 0 ? 0 : mid, 1.15), (i == 0 ? mid : s.dur, 1.0)], ease: nil)
            let line = s.p(i == 0 ? "l1" : "l2")
            _ = words(s, L, line, size: 104, color: 0xFFFFFF, centerY: s.H * (i == 0 ? 0.42 : 0.5), t0: i == 0 ? 0.15 : mid + 0.05, stagger: 0.08, accentLast: i == 0 ? P.b : P.a)
            show(s, L, from: i == 0 ? 0 : mid, to: i == 0 ? mid : nil)
            root.addSublayer(L)
        }
    }

    // ── فوق فيديو المستخدم (شفّاف) ──
    static func caption(_ s: SC, _ root: CALayer, _ str: String, y: CGFloat, size: CGFloat, t0: Double, typing: Bool) {
        let t = text(s, nil, str, size: size, color: 0x111111, font: s.fid, center: CGPoint(x: s.W / 2, y: y), maxW: s.W * 0.8, lh: 1.1)
        let box = CALayer(); box.frame = t.frame.insetBy(dx: -28 * s.u, dy: -16 * s.u); box.backgroundColor = UIColor.white.cgColor; box.cornerRadius = 22 * s.u
        box.shadowColor = UIColor.black.cgColor; box.shadowOpacity = 0.3; box.shadowRadius = 14 * s.u
        root.addSublayer(box); root.addSublayer(t)
        if typing {
            let ws = Templates.words(str)
            var times: [(Double, Any)] = []
            for i in 1...max(1, ws.count) { times.append((t0 + Double(i - 1) * 0.12, att(s, ws.prefix(i).joined(separator: " "), size: size, color: 0x111111, font: s.fid, lh: 1.1))) }
            t.string = times.first?.1
            s.key(t, "string", times, discrete: true)
        }
        punch(s, box, at: t0, from: 0.6); s.key(t, "opacity", [(t0 - 0.001, 0.0), (t0, 1.0)], ease: nil)
    }
    static func pov(_ s: SC, _ root: CALayer) {
        caption(s, root, s.p("title", "POV: …"), y: s.H * 0.17, size: 60, t0: 0.3, typing: true)
    }
    static func nobody(_ s: SC, _ root: CALayer) {
        let tx = CALayer(); tx.frame = root.bounds; root.addSublayer(tx)
        let a = text(s, tx, "محّد:  " + s.p("l1", "(ولا أحد سأل)"), size: 58, color: 0xFFFFFF, font: s.fid, center: CGPoint(x: s.W / 2, y: s.H * 0.12), maxW: s.W * 0.9, align: .right, stroke: 0x000000)
        s.fadeIn(a, 0.2, 0.2)
        let b = text(s, tx, "أنا:  " + s.p("l2", "…"), size: 58, color: 0xFFFFFF, font: s.fid, center: CGPoint(x: s.W / 2, y: s.H * 0.2), maxW: s.W * 0.9, align: .right, stroke: 0x000000)
        s.fadeIn(b, 1.6, 0.2)
    }
    static func react(_ s: SC, _ root: CALayer) {
        let P = s.pal
        caption(s, root, s.p("title", "أوّل واحد يضحك يخسر 😂"), y: s.H * 0.14, size: 62, t0: 0.1, typing: false)
        let bw = s.W * 0.86
        let base = Motion.box(s, CGRect(x: s.W / 2 - bw / 2, y: s.H * 0.9, width: bw, height: 22 * s.u), color: 0xFFFFFF, a: 0.35, radius: 11 * s.u); root.addSublayer(base)
        let fill = Motion.box(s, CGRect(x: s.W / 2 - bw / 2, y: s.H * 0.9, width: bw, height: 22 * s.u), color: P.a, radius: 11 * s.u)
        fill.anchorPoint = CGPoint(x: 1, y: 0.5); fill.position = CGPoint(x: s.W / 2 + bw / 2, y: s.H * 0.9 + 11 * s.u)
        s.key(fill, "transform.scale.x", [(0, 0.0), (s.dur, 1.0)], ease: nil)
        root.addSublayer(fill)
    }
}
