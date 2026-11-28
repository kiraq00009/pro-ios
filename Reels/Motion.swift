import UIKit
import AVFoundation
import QuartzCore

// ═══════════════════════════════════════════════════════════════════
//  مشاهد القوالب (هويّة دورلي): كلّ مشهد شجرة CALayer بحركات مطلقة الوقت
//  الوحدة u = عرض الإطار / 1080 ⇒ نفس الشكل بكلّ المقاسات
// ═══════════════════════════════════════════════════════════════════

enum Brand {
    static let pom: UInt32 = 0xE2445C
    static let ink: UInt32 = 0x121011
    static let ivory: UInt32 = 0xFFF8F0
    static let ig = "@dawwirli.app"
    static let tg = "t.me/dawwirli"
}

/// سياق المشهد: الحجم والبداية والطول + مساعدات الحركة
struct SC {
    let R: CGSize
    let start: Double
    let dur: Double
    let c: Clip
    let assets: Assets
    var u: CGFloat { R.width / 1080 }
    var W: CGFloat { R.width }
    var H: CGFloat { R.height }
    var tall: Bool { R.height / R.width > 1.4 }
    func p(_ k: String, _ d: String = "") -> String { let v = c.params[k] ?? ""; return v.isEmpty ? d : v }
    func img(_ i: Int) -> CGImage? { c.images.isEmpty ? nil : assets.image(c.images[i % c.images.count]) }
    func blur(_ i: Int) -> CGImage? { c.images.isEmpty ? nil : assets.blurred(c.images[i % c.images.count]) }

    /// مفاتيح على طول المشهد: [(وقت محلّي، قيمة)]
    func key(_ l: CALayer, _ path: String, _ pts: [(Double, Any)], ease: CAMediaTimingFunction? = Typo.out, discrete: Bool = false) {
        var pts = pts.sorted { $0.0 < $1.0 }
        guard let first = pts.first, let last = pts.last else { return }
        if first.0 > 0 { pts.insert((0, first.1), at: 0) }
        if last.0 < dur { pts.append((dur, last.1)) }
        let a = CAKeyframeAnimation(keyPath: path)
        a.values = pts.map { $0.1 }
        a.keyTimes = pts.map { NSNumber(value: min(1, max(0, $0.0 / dur))) }
        a.beginTime = Engine.bt(start); a.duration = dur
        a.isRemovedOnCompletion = false; a.fillMode = .both
        if discrete { a.calculationMode = .discrete }
        else if let ease { a.timingFunctions = Array(repeating: ease, count: pts.count - 1) }
        l.add(a, forKey: path)
    }
    /// ظهور: من وقت t بطول d (شفافيّة)
    func fadeIn(_ l: CALayer, _ t: Double, _ d: Double = 0.35, out: Double? = nil) {
        var pts: [(Double, Any)] = [(t, 0.0), (t + d, 1.0)]
        if let o = out { pts += [(o, 1.0), (o + 0.3, 0.0)] }
        key(l, "opacity", pts, ease: nil)
    }
    func pop(_ l: CALayer, _ t: Double, from: Double = 0.4) {
        key(l, "transform.scale", [(t, from), (t + 0.28, 1.08), (t + 0.42, 1.0)])
        fadeIn(l, t, 0.15)
    }
    func rise(_ l: CALayer, _ t: Double, by: CGFloat = 70) {
        key(l, "transform.translation.y", [(t, by * u), (t + 0.55, 0.0)])
        fadeIn(l, t, 0.3)
    }
}

enum Motion {
    // ═══ أدوات رسم ═══
    static func box(_ s: SC, _ r: CGRect, color: UInt32, a: CGFloat = 1, radius: CGFloat = 0) -> CALayer {
        let l = CALayer(); l.frame = r; l.backgroundColor = UIColor(rgb: color, a: a).cgColor; l.cornerRadius = radius; return l
    }
    static func text(_ s: SC, _ str: String, size: CGFloat, weight: UIFont.Weight = .heavy, color: UInt32 = 0xFFFFFF, maxW: CGFloat? = nil, center: CGPoint, align: NSTextAlignment = .center, shadow: Bool = true, a: CGFloat = 1, mono: Bool = false) -> CATextLayer {
        let p = NSMutableParagraphStyle(); p.alignment = align; p.lineBreakMode = .byWordWrapping; p.lineHeightMultiple = 1.02
        var f = UIFont.systemFont(ofSize: size * s.u, weight: weight)
        if mono, let d = f.fontDescriptor.withDesign(.rounded) { f = UIFont(descriptor: d, size: size * s.u) }
        var attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: UIColor(rgb: color, a: a), .paragraphStyle: p]
        if shadow { let sh = NSShadow(); sh.shadowColor = UIColor.black.withAlphaComponent(0.5); sh.shadowBlurRadius = size * s.u * 0.25; sh.shadowOffset = CGSize(width: 0, height: size * s.u * 0.06); attrs[.shadow] = sh }
        let at = NSAttributedString(string: str.isEmpty ? " " : str, attributes: attrs)
        let sz = Typo.measure(at, width: maxW ?? s.W * 0.86)
        let t = Typo.textLayer(at, size: sz)
        t.alignmentMode = align == .right ? .right : align == .left ? .left : .center
        t.position = center
        return t
    }
    static func image(_ s: SC, _ img: CGImage?, _ r: CGRect, radius: CGFloat = 0) -> CALayer {
        let l = CALayer(); l.frame = r
        l.contents = img; l.contentsGravity = .resizeAspectFill; l.masksToBounds = true; l.cornerRadius = radius
        if img == nil { l.backgroundColor = UIColor(rgb: 0x2A2224).cgColor }
        return l
    }
    /// بطاقة بوستر بظلّ وحافّة
    static func poster(_ s: SC, _ img: CGImage?, _ r: CGRect) -> CALayer {
        let holder = CALayer(); holder.frame = r
        holder.shadowColor = UIColor.black.cgColor; holder.shadowOpacity = 0.6; holder.shadowRadius = 40 * s.u; holder.shadowOffset = CGSize(width: 0, height: 24 * s.u)
        let im = image(s, img, holder.bounds, radius: 26 * s.u)
        im.borderColor = UIColor(white: 1, alpha: 0.12).cgColor; im.borderWidth = 2 * s.u
        holder.addSublayer(im)
        return holder
    }
    /// خلفيّة دورلي: تدرّج داكن + توهّجين يتحرّكون (+ بوستر مموّه اختياريًّا)
    static func backdrop(_ s: SC, blur: CGImage? = nil, dim: CGFloat = 0.55) -> CALayer {
        let root = CALayer(); root.frame = CGRect(origin: .zero, size: s.R)
        root.backgroundColor = UIColor(rgb: Brand.ink).cgColor
        if let blur {
            let b = image(s, blur, root.bounds)
            s.key(b, "transform.scale", [(0, 1.15), (s.dur, 1.0)], ease: nil)
            root.addSublayer(b)
            root.addSublayer(box(s, root.bounds, color: 0x000000, a: dim))
        }
        for (i, (x, y, col)) in [(0.15, 0.2, Brand.pom), (0.85, 0.78, UInt32(0x7A1E35))].enumerated() {
            let g = CAGradientLayer()
            g.type = .radial
            g.colors = [UIColor(rgb: col, a: blur == nil ? 0.55 : 0.35).cgColor, UIColor(rgb: col, a: 0).cgColor]
            g.startPoint = CGPoint(x: 0.5, y: 0.5); g.endPoint = CGPoint(x: 1, y: 1)
            let d = s.W * 1.3
            g.bounds = CGRect(x: 0, y: 0, width: d, height: d)
            g.position = CGPoint(x: s.W * x, y: s.H * y)
            s.key(g, "position", [(0, NSValue(cgPoint: g.position)), (s.dur, NSValue(cgPoint: CGPoint(x: g.position.x + (i == 0 ? 120 : -120) * s.u, y: g.position.y + (i == 0 ? 90 : -90) * s.u)))], ease: nil)
            root.addSublayer(g)
        }
        // تظليل الحواف
        let v = CAGradientLayer(); v.type = .radial; v.frame = root.bounds
        v.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.55).cgColor]
        v.startPoint = CGPoint(x: 0.5, y: 0.5); v.endPoint = CGPoint(x: 1.15, y: 1.15)
        root.addSublayer(v)
        return root
    }
    /// شارة كبسولة
    static func pill(_ s: SC, _ str: String, center: CGPoint, color: UInt32 = Brand.pom, textColor: UInt32 = 0xFFFFFF, size: CGFloat = 40) -> CALayer {
        let t = text(s, str, size: size, weight: .heavy, color: textColor, center: .zero, shadow: false)
        let w = t.bounds.width + size * 1.1 * s.u, h = t.bounds.height + size * 0.45 * s.u
        let l = CALayer(); l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.position = center
        l.backgroundColor = UIColor(rgb: color).cgColor; l.cornerRadius = h / 2
        t.position = CGPoint(x: w / 2, y: h / 2)
        l.addSublayer(t)
        return l
    }

    // ═══ شعار دورلي (قطعه الأربع بتدرّجاتها) ═══
    static func markPaths() -> [(CGPath, [UInt32], CGPoint, CGPoint, CGPoint)] {
        func p(_ pts: [(CGFloat, CGFloat)]) -> CGPath { let m = CGMutablePath(); m.addLines(between: pts.map { CGPoint(x: $0.0, y: $0.1) }); m.closeSubpath(); return m }
        return [
            (p([(21, 5), (31, 5), (31, 14), (16, 14)]), [0xB8304B, 0xB8304B], CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 23.5, y: 9.5)),
            (p([(31, 33), (40, 33), (40, 43), (5, 43), (11, 33)]), [0xC93652, 0x9C2441], CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 22.5, y: 38)),
            (p([(30, 5), (40, 5), (40, 43), (30, 43)]), [0xFF8D9E, Brand.pom, 0xA22743], CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 35, y: 24)),
            (p([(19, 16.5), (25.5, 23), (19, 29.5), (12.5, 23)]), [0xFFF8F0, 0xE4CDB6], CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 19, y: 23)),
        ]
    }
    /// الشعار بحجم size حول center؛ يرجّع الحاوية وقطعها
    static func mark(_ s: SC, size: CGFloat, center: CGPoint) -> (CALayer, [CALayer]) {
        let k = size / 38
        let holder = CALayer(); holder.bounds = CGRect(x: 0, y: 0, width: 48 * k, height: 48 * k); holder.position = center
        var parts: [CALayer] = []
        for (path, cols, sp, ep, pc) in markPaths() {
            var t = CGAffineTransform(scaleX: k, y: k)
            guard let sp2 = path.copy(using: &t) else { continue }
            let g = CAGradientLayer()
            g.frame = holder.bounds
            g.colors = cols.map { UIColor(rgb: $0).cgColor }
            g.startPoint = sp; g.endPoint = ep
            let m = CAShapeLayer(); m.path = sp2; m.frame = holder.bounds
            g.mask = m
            // المحور = مركز القطعة
            g.anchorPoint = CGPoint(x: pc.x / 48, y: pc.y / 48)
            g.position = CGPoint(x: pc.x * k, y: pc.y * k)
            holder.addSublayer(g)
            parts.append(g)
        }
        return (holder, parts)
    }

    // ═══ الومضة بين المقاطع ═══
    static func flash(at t: Double, R: CGSize, glitch: Bool) -> CALayer {
        let l = CALayer(); l.frame = CGRect(origin: .zero, size: R)
        l.opacity = 0
        if glitch {
            for i in 0..<7 {
                let bar = CALayer()
                let h = R.height * CGFloat(0.02 + Double((i * 37) % 9) / 100)
                bar.frame = CGRect(x: 0, y: R.height * CGFloat(Double((i * 53) % 97) / 100), width: R.width, height: h)
                bar.backgroundColor = (i % 2 == 0 ? UIColor(rgb: Brand.pom) : UIColor.cyan).withAlphaComponent(0.8).cgColor
                l.addSublayer(bar)
            }
        } else { l.backgroundColor = UIColor.white.cgColor }
        let a = CAKeyframeAnimation(keyPath: "opacity")
        a.values = glitch ? [0, 1, 0.2, 1, 0] : [0, 0.95, 0]
        a.keyTimes = glitch ? [0, 0.2, 0.5, 0.7, 1] : [0, 0.35, 1]
        if glitch { a.calculationMode = .discrete }
        a.beginTime = Engine.bt(max(0, t - 0.12)); a.duration = 0.3
        a.isRemovedOnCompletion = false; a.fillMode = .removed
        l.add(a, forKey: "f")
        return l
    }

    // ═══ المشاهد ═══
    static func scene(_ c: Clip, assets: Assets, R: CGSize) -> CALayer {
        let s = SC(R: R, start: c.start, dur: c.duration, c: c, assets: assets)
        let root = CALayer(); root.frame = CGRect(origin: .zero, size: R); root.masksToBounds = true
        if K.scene(s, root) { return root }
        switch c.scene {
        case "logo": logo(s, root)
        case "title": title(s, root)
        case "hook": hook(s, root)
        case "newTitle": newTitle(s, root)
        case "spotlight": spotlight(s, root)
        case "episode": episode(s, root)
        case "glitch": glitch(s, root)
        case "wall": wall(s, root)
        case "top5": top5(s, root)
        case "rating": rating(s, root)
        case "versus": versus(s, root)
        case "quote": quote(s, root)
        case "plus": plus(s, root)
        case "update": update(s, root)
        case "stats": stats(s, root)
        case "match": match(s, root)
        case "goal": goal(s, root)
        case "countdown": countdown(s, root)
        case "outro": outro(s, root)
        default: root.addSublayer(backdrop(s))
        }
        return root
    }

    static func logo(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let cy = s.H * 0.44
        // حلقة ضوء تتوسّع
        let ring = CAShapeLayer()
        ring.path = UIBezierPath(ovalIn: CGRect(x: -200 * s.u, y: -200 * s.u, width: 400 * s.u, height: 400 * s.u)).cgPath
        ring.position = CGPoint(x: s.W / 2, y: cy); ring.fillColor = nil
        ring.strokeColor = UIColor(rgb: Brand.pom, a: 0.8).cgColor; ring.lineWidth = 6 * s.u
        s.key(ring, "transform.scale", [(0.55, 0.3), (1.3, 1.9)])
        s.key(ring, "opacity", [(0.5, 0.0), (0.6, 1.0), (1.3, 0.0)], ease: nil)
        root.addSublayer(ring)
        let (m, parts) = mark(s, size: 300 * s.u, center: CGPoint(x: s.W / 2, y: cy))
        let from: [(CGFloat, CGFloat, Double)] = [(-420, -380, -1.2), (380, 420, 0.9), (460, -300, 1.6), (0, 0, 3.14)]
        for (i, pl) in parts.enumerated() {
            let t0 = 0.08 * Double(i)
            let f = from[i]
            s.key(pl, "transform", [(t0, NSValue(caTransform3D: CATransform3DRotate(CATransform3DMakeTranslation(f.0 * s.u, f.1 * s.u, 0), CGFloat(f.2), 0, 0, 1))),
                                    (t0 + 0.62, NSValue(caTransform3D: CATransform3DMakeScale(1.08, 1.08, 1))), (t0 + 0.8, NSValue(caTransform3D: CATransform3DIdentity))])
            s.fadeIn(pl, t0, 0.2)
        }
        if parts.count == 4 { s.key(parts[3], "transform.rotation.z", [(0.9, 0.0), (1.4, Double.pi / 2)]) }
        s.key(m, "transform.scale", [(1.0, 1.0), (s.dur, 1.06)], ease: nil)
        root.addSublayer(m)
        let name = text(s, "دورلي", size: 120, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy + 260 * s.u))
        s.rise(name, 0.85)
        root.addSublayer(name)
        let sub = s.p("sub", "")
        if !sub.isEmpty {
            let t = text(s, sub, size: 40, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: cy + 360 * s.u))
            s.fadeIn(t, 1.2, 0.5)
            root.addSublayer(t)
        }
    }

    static func title(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.7))
        let words = s.p("title", "دورلي").split(separator: " ").map(String.init)
        // كلمة كلمة تضرب
        var lines: [[String]] = [[]]
        for w in words { if (lines.last!.joined(separator: " ") + " " + w).count > 14 && !lines.last!.isEmpty { lines.append([]) }; lines[lines.count - 1].append(w) }
        let lh: CGFloat = 130 * s.u
        let top = s.H * 0.45 - CGFloat(lines.count - 1) * lh / 2
        var k = 0
        for (li, line) in lines.enumerated() {
            let t = text(s, line.joined(separator: " "), size: 110, color: li == lines.count - 1 && lines.count > 1 ? Brand.pom : 0xFFFFFF, center: CGPoint(x: s.W / 2, y: top + CGFloat(li) * lh))
            s.key(t, "transform.scale", [(0.12 * Double(k), 2.4), (0.12 * Double(k) + 0.26, 0.95), (0.12 * Double(k) + 0.36, 1.0)], ease: Typo.inE)
            s.fadeIn(t, 0.12 * Double(k), 0.12)
            k += line.count
            root.addSublayer(t)
        }
        let bar = box(s, CGRect(x: s.W / 2 - 90 * s.u, y: top + CGFloat(lines.count) * lh - 30 * s.u, width: 180 * s.u, height: 10 * s.u), color: Brand.pom, radius: 5 * s.u)
        s.key(bar, "transform.scale.x", [(0.5, 0.0), (0.95, 1.0)])
        root.addSublayer(bar)
        let sub = s.p("sub")
        if !sub.isEmpty {
            let t = text(s, sub, size: 42, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: top + CGFloat(lines.count) * lh + 50 * s.u))
            s.rise(t, 0.8)
            root.addSublayer(t)
        }
    }

    static func hook(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let t = text(s, s.p("title", "لا تفوّت هذا"), size: 116, center: CGPoint(x: s.W / 2, y: s.H * 0.46))
        s.key(t, "transform.scale", [(0, 3.0), (0.22, 0.96), (0.3, 1.0), (s.dur, 1.08)], ease: Typo.inE)
        s.key(t, "transform.translation.x", [(0.22, 0.0), (0.27, 14 * s.u), (0.32, -12 * s.u), (0.37, 7 * s.u), (0.44, 0.0)], ease: nil)
        root.addSublayer(t)
        let b = pill(s, s.p("badge", "من دورلي"), center: CGPoint(x: s.W / 2, y: s.H * 0.46 + 140 * s.u))
        s.pop(b, 0.4)
        root.addSublayer(b)
    }

    static func newTitle(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.62))
        let pw = s.W * (s.tall ? 0.56 : 0.36), ph = pw * 1.5
        let py = s.tall ? s.H * 0.36 : s.H * 0.42
        // البوستر بميلان ثلاثيّ الأبعاد
        let persp = CALayer(); persp.frame = root.bounds
        var tr = CATransform3DIdentity; tr.m34 = -1 / (1400 * s.u)
        persp.sublayerTransform = tr
        let card = poster(s, s.img(0), CGRect(x: s.W / 2 - pw / 2, y: py - ph / 2, width: pw, height: ph))
        s.key(card, "transform", [(0, NSValue(caTransform3D: CATransform3DConcat(CATransform3DMakeRotation(0.75, 0, 1, 0), CATransform3DMakeTranslation(0, 200 * s.u, 0)))),
                                  (0.9, NSValue(caTransform3D: CATransform3DMakeRotation(-0.16, 0, 1, 0))),
                                  (s.dur, NSValue(caTransform3D: CATransform3DMakeRotation(0.1, 0.2, 1, 0)))])
        s.fadeIn(card, 0, 0.3)
        // لمعة تمرّ
        let shine = CAGradientLayer()
        shine.frame = CGRect(x: -pw, y: 0, width: pw * 0.6, height: ph)
        shine.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.35).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        shine.startPoint = CGPoint(x: 0, y: 0.3); shine.endPoint = CGPoint(x: 1, y: 0.7)
        let shineMask = CALayer(); shineMask.frame = card.bounds; shineMask.masksToBounds = true; shineMask.cornerRadius = 26 * s.u
        shineMask.addSublayer(shine)
        s.key(shine, "position.x", [(1.1, -pw * 0.3), (1.9, pw * 1.4)])
        card.addSublayer(shineMask)
        persp.addSublayer(card)
        root.addSublayer(persp)
        let ty = py + ph / 2 + 90 * s.u
        let b = pill(s, s.p("badge", "جديد على دورلي"), center: CGPoint(x: s.W / 2, y: ty))
        s.pop(b, 0.9)
        let t = text(s, s.p("title", "عنوان العمل"), size: 92, center: CGPoint(x: s.W / 2, y: ty + 120 * s.u))
        s.rise(t, 1.1)
        let m = text(s, s.p("meta"), size: 40, weight: .medium, color: 0xD9CBC0, center: CGPoint(x: s.W / 2, y: ty + 205 * s.u), shadow: false)
        s.fadeIn(m, 1.4, 0.4)
        let cta = pill(s, s.p("cta", "شاهده هسّه"), center: CGPoint(x: s.W / 2, y: ty + 310 * s.u), color: Brand.ivory, textColor: 0x7A1E35, size: 44)
        s.pop(cta, 1.7)
        s.key(cta, "shadowOpacity", [(1.9, 0.0), (2.6, 0.8), (3.4, 0.2), (4.2, 0.8)], ease: nil)
        cta.shadowColor = UIColor(rgb: Brand.pom).cgColor; cta.shadowRadius = 30 * s.u; cta.shadowOffset = .zero
        [b, t, m, cta].forEach(root.addSublayer)
    }

    static func spotlight(_ s: SC, _ root: CALayer) {
        root.backgroundColor = UIColor.black.cgColor
        let bg = backdrop(s, blur: s.blur(0), dim: 0.72)
        s.fadeIn(bg, 0.6, 1.0)
        root.addSublayer(bg)
        let pw = s.W * (s.tall ? 0.6 : 0.38), ph = pw * 1.5
        let py = s.tall ? s.H * 0.38 : s.H * 0.43
        let card = poster(s, s.img(0), CGRect(x: s.W / 2 - pw / 2, y: py - ph / 2, width: pw, height: ph))
        // قناع دائريّ يكبر = ضوء يكشف
        let m = CAShapeLayer()
        let d = max(pw, ph) * 1.6
        m.path = UIBezierPath(ovalIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)).cgPath
        m.position = CGPoint(x: pw / 2, y: ph * 0.3)
        s.key(m, "transform.scale", [(0.1, 0.02), (1.4, 1.0)])
        card.mask = m
        s.key(card, "transform.scale", [(0, 1.0), (s.dur, 1.05)], ease: nil)
        root.addSublayer(card)
        // شعاع ضوء مائل يمرّ
        let beam = CAGradientLayer()
        beam.bounds = CGRect(x: 0, y: 0, width: 220 * s.u, height: s.H * 1.6)
        beam.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(rgb: Brand.ivory, a: 0.22).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        beam.startPoint = CGPoint(x: 0, y: 0.5); beam.endPoint = CGPoint(x: 1, y: 0.5)
        beam.position = CGPoint(x: -200 * s.u, y: s.H / 2)
        beam.transform = CATransform3DMakeRotation(0.35, 0, 0, 1)
        s.key(beam, "position.x", [(0.2, -300 * s.u), (1.6, s.W + 300 * s.u)])
        root.addSublayer(beam)
        let ty = py + ph / 2 + 80 * s.u
        let b = pill(s, s.p("badge", s.p("meta", "ترشيح اليوم")), center: CGPoint(x: s.W / 2, y: ty))
        s.pop(b, 1.2)
        let t = text(s, s.p("title", "عنوان العمل"), size: 88, center: CGPoint(x: s.W / 2, y: ty + 115 * s.u))
        s.rise(t, 1.4)
        root.addSublayer(b); root.addSublayer(t)
        let extra = s.p("date", s.p("time", s.p("cta")))
        if !extra.isEmpty {
            let e = text(s, extra, size: 42, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: ty + 200 * s.u))
            s.fadeIn(e, 1.8, 0.4)
            root.addSublayer(e)
        }
    }

    static func countUp(_ s: SC, _ l: CATextLayer, to v: Double, decimals: Int, from t0: Double, dur: Double, size: CGFloat, color: UInt32, suffix: String = "") {
        let n = 24
        var vals: [Any] = [], times: [(Double, Any)] = []
        for i in 0...n {
            let k = Double(i) / Double(n)
            let e = 1 - pow(1 - k, 3)
            let str = decimals == 0 ? "\(Int((v * e).rounded()))" + suffix : String(format: "%.\(decimals)f", v * e) + suffix
            let a = NSAttributedString(string: str, attributes: [.font: UIFont.systemFont(ofSize: size * s.u, weight: .black), .foregroundColor: UIColor(rgb: color)])
            vals.append(a); times.append((t0 + dur * k, a))
        }
        l.string = vals.first
        s.key(l, "string", times, discrete: true)
    }

    static func episode(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.6))
        let pw = s.W * 0.5, ph = pw * 1.5
        let card = poster(s, s.img(0), CGRect(x: s.W / 2 - pw / 2, y: s.H * 0.12, width: pw, height: ph))
        s.key(card, "transform.translation.y", [(0, -120 * s.u), (0.6, 0.0)]); s.fadeIn(card, 0, 0.3)
        root.addSublayer(card)
        let y0 = s.H * 0.12 + ph + 110 * s.u
        let lab = text(s, "الحلقة", size: 54, weight: .bold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: y0))
        s.fadeIn(lab, 0.6)
        let num = text(s, "00", size: 200, center: CGPoint(x: s.W / 2, y: y0 + 150 * s.u), shadow: false)
        num.bounds = CGRect(x: 0, y: 0, width: s.W, height: 240 * s.u)
        countUp(s, num, to: Double(s.p("episode", "1")) ?? 1, decimals: 0, from: 0.6, dur: 1.2, size: 200, color: Brand.pom)
        let t = text(s, s.p("title", "المسلسل"), size: 70, center: CGPoint(x: s.W / 2, y: y0 + 300 * s.u))
        s.rise(t, 1.3)
        let m = text(s, s.p("meta", "نزلت الحلقة هسّه"), size: 40, weight: .medium, color: 0xD9CBC0, center: CGPoint(x: s.W / 2, y: y0 + 375 * s.u), shadow: false)
        s.fadeIn(m, 1.6)
        let cta = pill(s, s.p("cta", "شاهدها هسّه"), center: CGPoint(x: s.W / 2, y: y0 + 470 * s.u), color: Brand.ivory, textColor: 0x7A1E35, size: 42)
        s.pop(cta, 1.9)
        [lab, num, t, m, cta].forEach(root.addSublayer)
    }

    static func glitch(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.78))
        let str = s.p("title", "دورلي")
        let cy = s.H * 0.44
        // ثلاث نسخ: أحمر / فيروزي / أبيض — تنفصل وترجع
        for (i, col) in [UInt32(0xFF2A55), 0x2AF5FF, 0xFFFFFF].enumerated() {
            let t = text(s, str, size: 130, color: col, center: CGPoint(x: s.W / 2, y: cy), shadow: false, a: i == 2 ? 1 : 0.85)
            if i < 2 {
                let d: CGFloat = (i == 0 ? -1 : 1) * 16 * s.u
                s.key(t, "transform.translation.x", [(0, d * 3), (0.15, -d), (0.3, d * 2), (0.45, 0.0), (1.6, 0.0), (1.65, d * 2), (1.72, 0.0), (2.6, 0.0), (2.64, -d * 2), (2.7, 0.0)], discrete: true)
            }
            s.key(t, "opacity", [(0, 0.0), (0.08, 1.0), (0.16, 0.2), (0.24, 1.0), (0.32, 0.5), (0.4, 1.0)], discrete: true)
            root.addSublayer(t)
        }
        // أشرطة تشويش
        for i in 0..<5 {
            let bar = box(s, CGRect(x: 0, y: cy - 120 * s.u + CGFloat(i) * 52 * s.u, width: s.W, height: CGFloat(6 + i * 3) * s.u), color: i % 2 == 0 ? 0xFF2A55 : 0x2AF5FF, a: 0.5)
            s.key(bar, "opacity", [(0, 0.0), (0.05 + 0.04 * Double(i), 1.0), (0.12 + 0.04 * Double(i), 0.0), (1.62, 1.0), (1.7, 0.0)], discrete: true)
            root.addSublayer(bar)
        }
        let b = pill(s, s.p("badge", s.p("sub", "قريبًا على دورلي")), center: CGPoint(x: s.W / 2, y: cy + 150 * s.u))
        s.pop(b, 0.6)
        root.addSublayer(b)
        let d = s.p("date")
        if !d.isEmpty {
            let t = text(s, d, size: 64, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy + 260 * s.u))
            s.rise(t, 0.9)
            root.addSublayer(t)
        }
    }

    static func wall(_ s: SC, _ root: CALayer) {
        root.backgroundColor = UIColor(rgb: Brand.ink).cgColor
        let grid = CALayer()
        let cols = 4, rows = 7
        let pw = s.W * 0.3, ph = pw * 1.5, gap = 22 * s.u
        let gw = CGFloat(cols) * (pw + gap), gh = CGFloat(rows) * (ph + gap)
        grid.bounds = CGRect(x: 0, y: 0, width: gw, height: gh)
        grid.position = CGPoint(x: s.W / 2, y: s.H / 2)
        var n = 0
        for r in 0..<rows {
            for c in 0..<cols {
                let off: CGFloat = c % 2 == 0 ? 0 : ph * 0.4
                let im = image(s, s.img(n), CGRect(x: CGFloat(c) * (pw + gap), y: CGFloat(r) * (ph + gap) - off, width: pw, height: ph), radius: 18 * s.u)
                s.fadeIn(im, 0.05 * Double((r + c) % 8), 0.4)
                grid.addSublayer(im); n += 1
            }
        }
        grid.transform = CATransform3DMakeRotation(-0.21, 0, 0, 1)
        s.key(grid, "position", [(0, NSValue(cgPoint: CGPoint(x: s.W / 2 + 80 * s.u, y: s.H / 2 + 260 * s.u))), (s.dur, NSValue(cgPoint: CGPoint(x: s.W / 2 - 80 * s.u, y: s.H / 2 - 260 * s.u)))], ease: nil)
        s.key(grid, "transform.scale", [(0, 1.15), (s.dur, 1.0)], ease: nil)
        root.addSublayer(grid)
        let shade = CAGradientLayer(); shade.frame = root.bounds
        shade.colors = [UIColor(rgb: Brand.ink, a: 0.2).cgColor, UIColor(rgb: Brand.ink, a: 0.55).cgColor, UIColor(rgb: Brand.ink, a: 0.95).cgColor]
        shade.locations = [0, 0.5, 0.85]
        root.addSublayer(shade)
        let t = text(s, s.p("title", "آلاف الأفلام والمسلسلات"), size: 86, center: CGPoint(x: s.W / 2, y: s.H * 0.7))
        s.rise(t, 0.6)
        root.addSublayer(t)
        let sub = s.p("sub")
        if !sub.isEmpty { let l = text(s, sub, size: 40, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: s.H * 0.7 + 100 * s.u)); s.fadeIn(l, 1.0); root.addSublayer(l) }
        let cta = pill(s, s.p("cta", Templates.site), center: CGPoint(x: s.W / 2, y: s.H * 0.7 + 200 * s.u))
        s.pop(cta, 1.4)
        root.addSublayer(cta)
    }

    static func top5(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let names = s.p("names").split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
        let head = text(s, s.p("title", "أفضل ٥"), size: 70, center: CGPoint(x: s.W / 2, y: s.H * 0.1))
        s.rise(head, 0)
        root.addSublayer(head)
        let rowH = min(s.H * 0.15, 300 * s.u), top = s.H * 0.17
        let step = max(0.6, (s.dur - 1.2) / 5)
        for i in 0..<5 {
            let y = top + CGFloat(i) * (rowH + 18 * s.u)
            let row = CALayer(); row.frame = CGRect(x: 50 * s.u, y: y, width: s.W - 100 * s.u, height: rowH)
            row.backgroundColor = UIColor(white: 1, alpha: 0.06).cgColor; row.cornerRadius = 24 * s.u
            row.borderColor = UIColor(white: 1, alpha: 0.08).cgColor; row.borderWidth = 2 * s.u
            let ph = rowH - 24 * s.u, pw = ph / 1.5
            row.addSublayer(image(s, s.img(i), CGRect(x: row.bounds.width - pw - 12 * s.u, y: 12 * s.u, width: pw, height: ph), radius: 14 * s.u))
            let num = text(s, "\(5 - i)", size: 120, color: Brand.pom, center: CGPoint(x: 90 * s.u, y: rowH / 2), shadow: false)
            row.addSublayer(num)
            let nm = text(s, i < names.count ? names[i] : "", size: 50, color: 0xFFFFFF, maxW: row.bounds.width - pw - 220 * s.u, center: CGPoint(x: (row.bounds.width - pw) / 2 + 60 * s.u, y: rowH / 2), shadow: false)
            row.addSublayer(nm)
            let t0 = 0.6 + Double(4 - i) * step   // من الخامس للأوّل
            s.key(row, "transform.translation.x", [(t0, s.W), (t0 + 0.5, 0.0)])
            s.key(row, "opacity", [(t0, 0.0), (t0 + 0.15, 1.0)], ease: nil)
            s.key(row, "backgroundColor", [(t0 + 0.4, UIColor(rgb: Brand.pom, a: 0.35).cgColor), (t0 + 1.0, UIColor(white: 1, alpha: 0.06).cgColor)], ease: nil)
            root.addSublayer(row)
        }
    }

    static func stars(_ s: SC, fill: Double, center: CGPoint, size: CGFloat, t0: Double) -> CALayer {
        let holder = CALayer(); holder.bounds = CGRect(x: 0, y: 0, width: size * 5.4, height: size); holder.position = center
        func star(_ r: CGRect) -> CGPath {
            let p = UIBezierPath(); let c = CGPoint(x: r.midX, y: r.midY); let R = r.width / 2, rr = R * 0.45
            for i in 0..<10 { let a = CGFloat(i) * .pi / 5 - .pi / 2; let rad = i % 2 == 0 ? R : rr
                let pt = CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad); i == 0 ? p.move(to: pt) : p.addLine(to: pt) }
            p.close(); return p.cgPath
        }
        let path = CGMutablePath()
        for i in 0..<5 { path.addPath(star(CGRect(x: CGFloat(i) * size * 1.1, y: 0, width: size, height: size))) }
        let base = CAShapeLayer(); base.path = path; base.fillColor = UIColor(white: 1, alpha: 0.18).cgColor
        holder.addSublayer(base)
        let gold = CALayer(); gold.frame = holder.bounds; gold.backgroundColor = UIColor(rgb: 0xFFC83D).cgColor
        let m = CAShapeLayer(); m.path = path; gold.mask = m
        let clip = CALayer(); clip.frame = holder.bounds; clip.masksToBounds = true
        clip.anchorPoint = CGPoint(x: 1, y: 0.5); clip.position = CGPoint(x: holder.bounds.width, y: size / 2)  // يتعبّى من اليمين
        clip.addSublayer(gold)
        gold.frame = CGRect(x: 0, y: 0, width: holder.bounds.width, height: size)
        s.key(clip, "bounds.size.width", [(t0, 0.0), (t0 + 1.2, holder.bounds.width * CGFloat(min(1, max(0, fill))))])
        holder.addSublayer(clip)
        return holder
    }

    static func rating(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.66))
        let pw = s.W * 0.42, ph = pw * 1.5
        let card = poster(s, s.img(0), CGRect(x: s.W / 2 - pw / 2, y: s.H * 0.14, width: pw, height: ph))
        s.pop(card, 0, from: 0.8)
        root.addSublayer(card)
        let r = min(10, max(0, Double(s.p("rating", "8")) ?? 8))
        let y0 = s.H * 0.14 + ph + 120 * s.u
        let num = text(s, "0.0", size: 170, center: CGPoint(x: s.W / 2, y: y0), shadow: false)
        num.bounds = CGRect(x: 0, y: 0, width: s.W, height: 210 * s.u)
        countUp(s, num, to: r, decimals: 1, from: 0.4, dur: 1.3, size: 170, color: 0xFFC83D)
        root.addSublayer(num)
        root.addSublayer(stars(s, fill: r / 10, center: CGPoint(x: s.W / 2, y: y0 + 140 * s.u), size: 80 * s.u, t0: 0.5))
        let t = text(s, s.p("title", ""), size: 70, center: CGPoint(x: s.W / 2, y: y0 + 260 * s.u))
        s.rise(t, 1.0)
        root.addSublayer(t)
    }

    static func versus(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let q = text(s, s.p("title", "شنو تختار؟"), size: 78, center: CGPoint(x: s.W / 2, y: s.H * 0.13))
        s.rise(q, 0.1)
        root.addSublayer(q)
        let pw = s.W * 0.42, ph = pw * 1.5, cy = s.H * 0.47
        for i in 0..<2 {
            let x = i == 0 ? s.W * 0.27 : s.W * 0.73
            let card = poster(s, s.img(i), CGRect(x: x - pw / 2, y: cy - ph / 2, width: pw, height: ph))
            s.key(card, "transform", [(0.2, NSValue(caTransform3D: CATransform3DMakeTranslation((i == 0 ? -1 : 1) * s.W * 0.7, 0, 0))),
                                      (0.75, NSValue(caTransform3D: CATransform3DMakeRotation(i == 0 ? 0.05 : -0.05, 0, 0, 1))),
                                      (s.dur, NSValue(caTransform3D: CATransform3DMakeRotation(i == 0 ? 0.02 : -0.02, 0, 0, 1)))])
            root.addSublayer(card)
        }
        let vsD = 190 * s.u
        let vs = CALayer(); vs.bounds = CGRect(x: 0, y: 0, width: vsD, height: vsD); vs.position = CGPoint(x: s.W / 2, y: cy)
        vs.cornerRadius = vsD / 2; vs.backgroundColor = UIColor(rgb: Brand.pom).cgColor
        vs.borderColor = UIColor.white.cgColor; vs.borderWidth = 8 * s.u
        let vt = text(s, "VS", size: 84, center: CGPoint(x: vsD / 2, y: vsD / 2), shadow: false); vs.addSublayer(vt)
        s.key(vs, "transform.scale", [(0.8, 3.0), (1.05, 0.9), (1.15, 1.0)], ease: Typo.inE)
        s.fadeIn(vs, 0.8, 0.1)
        root.addSublayer(vs)
        let cta = text(s, s.p("cta", "اكتب اختيارك بالتعليقات"), size: 46, weight: .bold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: cy + ph / 2 + 110 * s.u))
        s.fadeIn(cta, 1.4)
        root.addSublayer(cta)
    }

    static func quote(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s, blur: s.blur(0), dim: 0.7))
        let qm = text(s, "”", size: 360, color: Brand.pom, center: CGPoint(x: s.W / 2, y: s.H * 0.24), shadow: false)
        s.pop(qm, 0)
        root.addSublayer(qm)
        let q = text(s, s.p("quote", "…"), size: 74, weight: .bold, color: 0xFFFFFF, maxW: s.W * 0.8, center: CGPoint(x: s.W / 2, y: s.H * 0.46))
        // كشف تدريجيّ مثل الكتابة
        let m = CALayer(); m.backgroundColor = UIColor.black.cgColor
        m.anchorPoint = CGPoint(x: 0.5, y: 0); m.bounds = CGRect(x: 0, y: 0, width: q.bounds.width, height: q.bounds.height)
        m.position = CGPoint(x: q.bounds.width / 2, y: 0)
        q.mask = m
        s.key(m, "bounds.size.height", [(0.4, 0.0), (2.2, q.bounds.height)], ease: nil)
        root.addSublayer(q)
        let who = s.p("title")
        if !who.isEmpty {
            let w = text(s, "— " + who, size: 44, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: s.H * 0.46 + q.bounds.height / 2 + 80 * s.u))
            s.fadeIn(w, 2.3)
            root.addSublayer(w)
        }
        let pw = 170 * s.u
        let card = poster(s, s.img(0), CGRect(x: s.W / 2 - pw / 2, y: s.H * 0.72, width: pw, height: pw * 1.5))
        s.rise(card, 2.5)
        if s.img(0) != nil { root.addSublayer(card) }
    }

    static func plus(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let (m, _) = mark(s, size: 150 * s.u, center: CGPoint(x: s.W / 2, y: s.H * 0.11))
        s.pop(m, 0)
        root.addSublayer(m)
        let t = text(s, s.p("title", "دورلي بلس"), size: 100, center: CGPoint(x: s.W / 2, y: s.H * 0.2))
        s.rise(t, 0.2)
        let sub = text(s, s.p("sub", "بلا ولا إعلان"), size: 42, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: s.H * 0.2 + 90 * s.u))
        s.fadeIn(sub, 0.5)
        root.addSublayer(t); root.addSublayer(sub)
        let plans = [("شهر", s.p("p1", "2$"), ""), ("3 أشهر", s.p("p2", "5$"), "توفّر ١٧٪"), ("سنة كاملة", s.p("p3", "15$"), "الأوفر")]
        let ch = min(220 * s.u, s.H * 0.13), top = s.H * 0.33
        for (i, pl) in plans.enumerated() {
            let y = top + CGFloat(i) * (ch + 28 * s.u)
            let card = CALayer(); card.frame = CGRect(x: 70 * s.u, y: y, width: s.W - 140 * s.u, height: ch)
            card.cornerRadius = 30 * s.u
            card.backgroundColor = i == 2 ? UIColor(rgb: Brand.pom).cgColor : UIColor(white: 1, alpha: 0.07).cgColor
            card.borderColor = UIColor(white: 1, alpha: i == 2 ? 0.4 : 0.1).cgColor; card.borderWidth = 2 * s.u
            card.addSublayer(text(s, pl.0, size: 54, center: CGPoint(x: card.bounds.width - 200 * s.u, y: ch / 2 - (pl.2.isEmpty ? 0 : 18 * s.u)), shadow: false))
            if !pl.2.isEmpty { card.addSublayer(text(s, pl.2, size: 32, weight: .semibold, color: i == 2 ? 0xFFF1E6 : 0xFFC83D, center: CGPoint(x: card.bounds.width - 200 * s.u, y: ch / 2 + 36 * s.u), shadow: false)) }
            card.addSublayer(text(s, pl.1, size: 96, weight: .black, center: CGPoint(x: 170 * s.u, y: ch / 2), shadow: false))
            let t0 = 0.8 + 0.45 * Double(i)
            s.key(card, "transform.translation.y", [(t0, 160 * s.u), (t0 + 0.5, 0.0)])
            s.fadeIn(card, t0, 0.25)
            if i == 2 { s.key(card, "transform.scale", [(t0 + 0.9, 1.0), (t0 + 1.2, 1.05), (t0 + 1.5, 1.0)]) }
            root.addSublayer(card)
        }
        let foot = text(s, "بدورلي و90 دقيقة · بنفس حسابك", size: 38, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: top + 3 * (ch + 28 * s.u) + 50 * s.u))
        s.fadeIn(foot, 2.6)
        root.addSublayer(foot)
    }

    static func update(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let t = text(s, s.p("title", "تحديث جديد"), size: 92, center: CGPoint(x: s.W / 2, y: s.H * 0.09))
        s.rise(t, 0)
        let v = pill(s, "v" + s.p("version", "2.0"), center: CGPoint(x: s.W / 2, y: s.H * 0.09 + 100 * s.u), size: 38)
        s.pop(v, 0.3)
        root.addSublayer(t); root.addSublayer(v)
        // هاتف
        let phW = s.W * 0.46, phH = phW * 2.05
        let phone = CALayer(); phone.frame = CGRect(x: s.W / 2 - phW / 2, y: s.H * 0.2, width: phW, height: phH)
        phone.cornerRadius = 70 * s.u; phone.backgroundColor = UIColor.black.cgColor
        phone.borderColor = UIColor(white: 1, alpha: 0.25).cgColor; phone.borderWidth = 6 * s.u
        let scr = image(s, s.img(0), phone.bounds.insetBy(dx: 14 * s.u, dy: 14 * s.u), radius: 58 * s.u)
        if s.img(0) == nil { scr.backgroundColor = UIColor(rgb: 0x2A1A1E).cgColor; let (mk, _) = mark(s, size: 160 * s.u, center: CGPoint(x: scr.bounds.midX, y: scr.bounds.midY)); scr.addSublayer(mk) }
        phone.addSublayer(scr)
        s.key(phone, "transform.translation.y", [(0.2, s.H * 0.6), (0.95, 0.0)])
        s.key(phone, "transform.rotation.z", [(0.95, 0.0), (s.dur, -0.04)], ease: nil)
        root.addSublayer(phone)
        let pts = s.p("points").split(separator: "\n").map(String.init).prefix(4)
        let py = s.H * 0.2 + phH + 70 * s.u
        for (i, line) in pts.enumerated() {
            let row = pill(s, "✓  " + line, center: CGPoint(x: s.W / 2, y: py + CGFloat(i) * 92 * s.u), color: i % 2 == 0 ? 0x2A2124 : 0x3A2228, size: 40)
            s.key(row, "transform.translation.x", [(1.1 + 0.35 * Double(i), -s.W), (1.6 + 0.35 * Double(i), 0.0)])
            root.addSublayer(row)
        }
    }

    static func stats(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        for i in 0..<2 {
            let cy = s.H * (i == 0 ? 0.28 : 0.6)
            let d = 380 * s.u
            let track = CAShapeLayer(); track.path = UIBezierPath(ovalIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)).cgPath
            track.position = CGPoint(x: s.W / 2, y: cy); track.fillColor = nil; track.strokeColor = UIColor(white: 1, alpha: 0.08).cgColor; track.lineWidth = 18 * s.u
            let ring = CAShapeLayer(); ring.path = track.path; ring.position = track.position; ring.fillColor = nil
            ring.strokeColor = UIColor(rgb: i == 0 ? Brand.pom : 0xFFC83D).cgColor; ring.lineWidth = 18 * s.u; ring.lineCap = .round
            ring.transform = CATransform3DMakeRotation(-.pi / 2, 0, 0, 1)
            s.key(ring, "strokeEnd", [(0.3 + 0.6 * Double(i), 0.0), (1.8 + 0.6 * Double(i), 0.86)])
            root.addSublayer(track); root.addSublayer(ring)
            let num = text(s, "0", size: 104, center: CGPoint(x: s.W / 2, y: cy - 16 * s.u), shadow: false)
            num.bounds = CGRect(x: 0, y: 0, width: d, height: 130 * s.u)
            countUp(s, num, to: Double(s.p(i == 0 ? "n1" : "n2", "100")) ?? 100, decimals: 0, from: 0.3 + 0.6 * Double(i), dur: 1.5, size: 96, color: 0xFFFFFF, suffix: "+")
            root.addSublayer(num)
            let l = text(s, s.p(i == 0 ? "l1" : "l2"), size: 40, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: cy + 70 * s.u), shadow: false)
            s.fadeIn(l, 0.8 + 0.6 * Double(i))
            root.addSublayer(l)
        }
        let t = text(s, s.p("title", "كلّه بمكان واحد"), size: 78, center: CGPoint(x: s.W / 2, y: s.H * 0.84))
        s.rise(t, 2.2)
        root.addSublayer(t)
    }

    static func match(_ s: SC, _ root: CALayer) {
        root.backgroundColor = UIColor(rgb: 0x0B0D14).cgColor
        // نصّين مائلين بلونين
        for i in 0..<2 {
            let sh = CAShapeLayer()
            let p = UIBezierPath()
            if i == 0 { p.move(to: .zero); p.addLine(to: CGPoint(x: s.W, y: 0)); p.addLine(to: CGPoint(x: s.W, y: s.H * 0.38)); p.addLine(to: CGPoint(x: 0, y: s.H * 0.56)) }
            else { p.move(to: CGPoint(x: 0, y: s.H * 0.56)); p.addLine(to: CGPoint(x: s.W, y: s.H * 0.38)); p.addLine(to: CGPoint(x: s.W, y: s.H)); p.addLine(to: CGPoint(x: 0, y: s.H)) }
            p.close(); sh.path = p.cgPath
            sh.fillColor = UIColor(rgb: i == 0 ? 0x8E1B32 : 0x1B2A6B).cgColor
            s.key(sh, "transform.translation.x", [(0, (i == 0 ? -1 : 1) * s.W), (0.5, 0.0)])
            root.addSublayer(sh)
        }
        let lg = text(s, s.p("league", ""), size: 40, weight: .bold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: s.H * 0.08))
        s.fadeIn(lg, 0.5)
        root.addSublayer(lg)
        let t1 = text(s, s.p("t1", "الفريق الأوّل"), size: 96, center: CGPoint(x: s.W / 2, y: s.H * 0.24))
        let t2 = text(s, s.p("t2", "الفريق الثاني"), size: 96, center: CGPoint(x: s.W / 2, y: s.H * 0.72))
        s.key(t1, "transform.translation.x", [(0.4, s.W), (0.85, 0.0)]); s.key(t2, "transform.translation.x", [(0.5, -s.W), (0.95, 0.0)])
        root.addSublayer(t1); root.addSublayer(t2)
        let d = 200 * s.u
        let vs = CALayer(); vs.bounds = CGRect(x: 0, y: 0, width: d, height: d); vs.position = CGPoint(x: s.W / 2, y: s.H * 0.47)
        vs.cornerRadius = d / 2; vs.backgroundColor = UIColor.white.cgColor
        vs.addSublayer(text(s, "VS", size: 86, color: 0x0B0D14, center: CGPoint(x: d / 2, y: d / 2), shadow: false))
        s.key(vs, "transform.scale", [(1.0, 3.0), (1.25, 0.9), (1.35, 1.0)], ease: Typo.inE)
        s.fadeIn(vs, 1.0, 0.1)
        root.addSublayer(vs)
        let tm = pill(s, s.p("time", "الليلة"), center: CGPoint(x: s.W / 2, y: s.H * 0.84), color: 0xFFFFFF, textColor: 0x0B0D14, size: 52)
        s.pop(tm, 1.6)
        let cta = text(s, s.p("cta"), size: 40, weight: .bold, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.84 + 110 * s.u))
        s.fadeIn(cta, 2.0)
        root.addSublayer(tm); root.addSublayer(cta)
    }

    static func goal(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let fl = box(s, root.bounds, color: 0xFFFFFF)
        s.key(fl, "opacity", [(0, 1.0), (0.35, 0.0)], ease: nil)
        let t = text(s, s.p("title", "هدف!"), size: 230, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.42))
        s.key(t, "transform.scale", [(0.1, 4.0), (0.32, 0.92), (0.42, 1.0), (s.dur, 1.1)], ease: Typo.inE)
        s.key(t, "transform.translation.x", [(0.32, 0.0), (0.36, 22 * s.u), (0.4, -18 * s.u), (0.45, 10 * s.u), (0.52, 0.0)], ease: nil)
        root.addSublayer(t)
        // قصاصات
        for i in 0..<40 {
            let r = { (k: Int) -> CGFloat in let x = sin(Double(i * 97 + k * 31) * 12.9898) * 43758.5453; return CGFloat(x - floor(x)) }
            let c = box(s, CGRect(x: 0, y: 0, width: (12 + r(1) * 14) * s.u, height: (20 + r(2) * 18) * s.u), color: [Brand.pom, 0xFFC83D, 0xFFFFFF, 0x2AF5FF][i % 4])
            let x0 = s.W / 2, y0 = s.H * 0.42
            let x1 = x0 + (r(3) - 0.5) * s.W * 1.2, y1 = y0 + (r(4) - 0.7) * s.H * 0.6
            c.position = CGPoint(x: x0, y: y0)
            s.key(c, "position", [(0.3, NSValue(cgPoint: CGPoint(x: x0, y: y0))), (1.0, NSValue(cgPoint: CGPoint(x: x1, y: y1))), (s.dur, NSValue(cgPoint: CGPoint(x: x1, y: y1 + s.H * 0.5)))])
            s.key(c, "transform.rotation.z", [(0.3, 0.0), (s.dur, Double(r(5) * 12))], ease: nil)
            s.fadeIn(c, 0.3, 0.05)
            root.addSublayer(c)
        }
        let sc = text(s, s.p("score", ""), size: 140, weight: .black, color: Brand.pom, center: CGPoint(x: s.W / 2, y: s.H * 0.6))
        s.pop(sc, 0.8)
        let pl = text(s, s.p("player", ""), size: 56, weight: .bold, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: s.H * 0.7))
        s.rise(pl, 1.1)
        root.addSublayer(sc); root.addSublayer(pl); root.addSublayer(fl)
    }

    static func countdown(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let cy = s.H * 0.45, d = 520 * s.u
        let ring = CAShapeLayer(); ring.path = UIBezierPath(ovalIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)).cgPath
        ring.position = CGPoint(x: s.W / 2, y: cy); ring.fillColor = nil; ring.strokeColor = UIColor(rgb: Brand.pom).cgColor
        ring.lineWidth = 16 * s.u; ring.lineCap = .round; ring.transform = CATransform3DMakeRotation(-.pi / 2, 0, 0, 1)
        s.key(ring, "strokeEnd", [(0, 1.0), (s.dur, 0.0)], ease: nil)
        root.addSublayer(ring)
        let step = s.dur / 3
        for (i, n) in ["3", "2", "1"].enumerated() {
            let t = text(s, n, size: 300, color: 0xFFFFFF, center: CGPoint(x: s.W / 2, y: cy), shadow: false)
            let a = step * Double(i)
            s.key(t, "transform.scale", [(a, 1.8), (a + 0.3, 1.0), (a + step - 0.15, 0.9), (a + step, 0.5)])
            s.key(t, "opacity", [(max(0, a - 0.001), 0.0), (a, 1.0), (a + step - 0.12, 1.0), (a + step, 0.0)], ease: nil)
            root.addSublayer(t)
        }
        let b = pill(s, s.p("badge", "يُعرض الليلة") + (s.p("time").isEmpty ? "" : " · " + s.p("time")), center: CGPoint(x: s.W / 2, y: cy + d / 2 + 110 * s.u))
        s.pop(b, 0.2)
        root.addSublayer(b)
    }

    static func outro(_ s: SC, _ root: CALayer) {
        root.addSublayer(backdrop(s))
        let cy = s.H * 0.38
        for i in 0..<3 {
            let d = (320 + CGFloat(i) * 110) * s.u
            let ring = CAShapeLayer()
            ring.path = UIBezierPath(ovalIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)).cgPath
            ring.position = CGPoint(x: s.W / 2, y: cy); ring.fillColor = nil
            ring.strokeColor = UIColor(rgb: Brand.pom, a: 0.5 - CGFloat(i) * 0.13).cgColor; ring.lineWidth = 4 * s.u
            ring.lineDashPattern = [NSNumber(value: Double(40 + i * 20) * Double(s.u)), NSNumber(value: Double(26) * Double(s.u))]
            s.key(ring, "transform.rotation.z", [(0, 0.0), (s.dur, (i % 2 == 0 ? 1 : -1) * Double.pi * 0.8)], ease: nil)
            s.fadeIn(ring, 0.1 * Double(i), 0.5)
            root.addSublayer(ring)
        }
        let (m, parts) = mark(s, size: 230 * s.u, center: CGPoint(x: s.W / 2, y: cy))
        for (i, pl) in parts.enumerated() { s.pop(pl, 0.1 * Double(i), from: 0.2) }
        root.addSublayer(m)
        let name = text(s, "دورلي", size: 110, center: CGPoint(x: s.W / 2, y: cy + 290 * s.u))
        s.rise(name, 0.5)
        let sub = text(s, s.p("sub", "تابعنا حتى ما يفوتك شي"), size: 40, weight: .semibold, color: 0xE9DCD0, center: CGPoint(x: s.W / 2, y: cy + 380 * s.u))
        s.fadeIn(sub, 0.8)
        let row = text(s, "Instagram " + Brand.ig + "   ·   Telegram " + Brand.tg, size: 34, weight: .semibold, color: 0xFFFFFF, maxW: s.W * 0.95, center: CGPoint(x: s.W / 2, y: cy + 470 * s.u), shadow: false)
        s.fadeIn(row, 1.0)
        let url = pill(s, s.p("cta", Templates.site), center: CGPoint(x: s.W / 2, y: cy + 570 * s.u), color: Brand.ivory, textColor: 0x7A1E35, size: 42)
        s.pop(url, 1.2)
        [name, sub, row, url].forEach(root.addSublayer)
    }
}
