import UIKit
import AVFoundation
import QuartzCore

/// النصوص: ستايلات + حركات دخول/خروج/تكرار + ترجمة كلمة بكلمة. كلّ الأوقات مطلقة على خطّ المشروع.
enum Typo {
    static func font(_ st: TextStyle, size: CGFloat) -> UIFont {
        let w: UIFont.Weight = st.weight < 0.25 ? .regular : st.weight < 0.5 ? .medium : st.weight < 0.7 ? .semibold : st.weight < 0.9 ? .bold : .heavy
        var f: UIFont
        if let b = st.font.bundled, let bf = UIFont(name: "DW" + b, size: size) { return bf }
        if st.font == .condensed { f = UIFont.systemFont(ofSize: size, weight: w, width: .condensed) }
        else { f = UIFont.systemFont(ofSize: size, weight: w) }
        let design: UIFontDescriptor.SystemDesign? = st.font == .rounded ? .rounded : st.font == .serif ? .serif : st.font == .mono ? .monospaced : nil
        if let design, let d = f.fontDescriptor.withDesign(design) { f = UIFont(descriptor: d, size: size) }
        return f
    }

    static func attributed(_ text: String, _ st: TextStyle, size: CGFloat, highlight: Int? = nil) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.alignment = st.align == 1 ? .right : st.align == 2 ? .left : .center
        p.lineBreakMode = .byWordWrapping
        p.lineHeightMultiple = 1.05
        let base = UIColor(rgb: st.color)
        var attrs: [NSAttributedString.Key: Any] = [.font: font(st, size: size), .foregroundColor: base, .paragraphStyle: p]
        switch st.look {
        case .outline:
            attrs[.strokeColor] = UIColor.black; attrs[.strokeWidth] = -7.0
        case .bold:
            let sh = NSShadow(); sh.shadowColor = UIColor.black.withAlphaComponent(0.55); sh.shadowBlurRadius = size * 0.12; sh.shadowOffset = CGSize(width: 0, height: size * 0.05)
            attrs[.shadow] = sh
        case .neon:
            attrs[.foregroundColor] = UIColor.white
            let sh = NSShadow(); sh.shadowColor = UIColor(rgb: st.accent); sh.shadowBlurRadius = size * 0.5; sh.shadowOffset = .zero
            attrs[.shadow] = sh
        case .shadow:
            let sh = NSShadow(); sh.shadowColor = UIColor.black.withAlphaComponent(0.9); sh.shadowBlurRadius = size * 0.3; sh.shadowOffset = CGSize(width: 0, height: size * 0.06)
            attrs[.shadow] = sh
        case .clean, .box, .gradient, .tag: break
        }
        let s = NSMutableAttributedString(string: text, attributes: attrs)
        if let h = highlight {
            var loc = 0
            for (i, w) in text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
                let len = (String(w) as NSString).length
                if i == h { s.addAttribute(.foregroundColor, value: st.look == .neon ? UIColor(rgb: st.accent) : UIColor(rgb: st.accent), range: NSRange(location: loc, length: len)) }
                loc += len + 1
            }
        }
        return s
    }

    static func measure(_ s: NSAttributedString, width: CGFloat) -> CGSize {
        let r = s.boundingRect(with: CGSize(width: width, height: 100_000), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return CGSize(width: ceil(r.width) + 10, height: ceil(r.height) + 8)
    }

    static func textLayer(_ a: NSAttributedString, size: CGSize) -> CATextLayer {
        let t = CATextLayer()
        t.string = a
        t.isWrapped = true
        t.alignmentMode = .center
        t.contentsScale = 2
        t.bounds = CGRect(origin: .zero, size: size)
        return t
    }

    /// طبقة نصّ كاملة بمكانها وحركاتها
    static func layer(_ c: Clip, R: CGSize) -> CALayer {
        let st = c.style
        let fs = R.width * CGFloat(st.size)
        let maxW = R.width * 0.86
        let text = c.text.isEmpty ? " " : c.text
        let plain = attributed(text, st, size: fs)
        let sz = measure(plain, width: maxW)
        let padX: CGFloat = (st.look == .box || st.look == .tag) ? fs * 0.45 : 0
        let padY: CGFloat = (st.look == .box || st.look == .tag) ? fs * 0.22 : 0
        let box = CGSize(width: sz.width + padX * 2, height: sz.height + padY * 2)

        // البنية: مكان ← خروج ← دخول ← تكرار ← المحتوى
        let place = CALayer()
        place.bounds = CGRect(origin: .zero, size: box)
        place.position = CGPoint(x: R.width * CGFloat(c.place.x), y: R.height * CGFloat(c.place.y))
        place.transform = CATransform3DScale(CATransform3DMakeRotation(CGFloat((c.place.rotation + (st.look == .tag ? -3 : 0)) * .pi / 180), 0, 0, 1), CGFloat(c.place.scale), CGFloat(c.place.scale), 1)
        place.opacity = Float(c.place.opacity)
        let outL = sub(place), inL = sub(outL), loopL = sub(inL)

        let content = CALayer()
        content.frame = loopL.bounds
        if st.look == .box || st.look == .tag {
            content.backgroundColor = (st.look == .box && st.accent == 0 ? UIColor.black.withAlphaComponent(0.62) : UIColor(rgb: st.accent)).cgColor
            content.cornerRadius = st.look == .tag ? box.height / 2 : fs * 0.22
        }
        loopL.addSublayer(content)
        let inner = CGRect(x: padX, y: padY, width: sz.width, height: sz.height)

        if st.wordByWord && !c.words.isEmpty {
            // كلّ كلمة لمّا تنلفظ تتلوّن (مثل كاب كات)
            let ws = text.split(separator: " ").map(String.init)
            for (i, w) in c.words.enumerated() where i < ws.count {
                let end = i + 1 < c.words.count ? c.words[i + 1].s : c.duration
                let t = textLayer(attributed(text, st, size: fs, highlight: i), size: sz)
                t.frame = inner
                t.opacity = 0
                let show = CABasicAnimation(keyPath: "opacity")
                show.fromValue = 1; show.toValue = 1
                show.beginTime = Engine.bt(c.start + max(0, i == 0 ? 0 : w.s))
                show.duration = max(0.04, end - (i == 0 ? 0 : w.s))
                show.isRemovedOnCompletion = false; show.fillMode = .removed
                t.add(show, forKey: "w")
                content.addSublayer(t)
                // نبضة صغيرة للكلمة الجديدة
                if st.look == .outline || st.look == .tag {
                    let pop = CAKeyframeAnimation(keyPath: "transform.scale")
                    pop.values = [1, 1.05, 1]; pop.keyTimes = [0, 0.4, 1]
                    pop.beginTime = show.beginTime; pop.duration = 0.16
                    content.add(pop, forKey: "pop\(i)")
                }
            }
        } else if st.look == .gradient {
            let g = CAGradientLayer()
            g.frame = inner
            g.colors = [UIColor(rgb: st.color).cgColor, UIColor(rgb: st.accent).cgColor]
            g.startPoint = CGPoint(x: 0, y: 0); g.endPoint = CGPoint(x: 1, y: 1)
            var m = st; m.color = 0xFFFFFF
            let mask = textLayer(attributed(text, m, size: fs), size: sz)
            mask.frame = g.bounds
            g.mask = mask
            content.addSublayer(g)
        } else {
            let t = textLayer(plain, size: sz)
            t.frame = inner
            content.addSublayer(t)
        }

        animIn(inL, st.animIn, start: c.start, R: R, box: box)
        animOut(outL, st.animOut, end: c.end, R: R)
        loop(loopL, st.loop, start: c.start, dur: c.duration, R: R, color: st.accent)
        return place
    }

    static func sub(_ p: CALayer) -> CALayer {
        let l = CALayer(); l.frame = p.bounds; p.addSublayer(l); return l
    }

    static func kf(_ l: CALayer, _ key: String, _ values: [Any], _ times: [NSNumber], begin: Double, dur: Double, ease: CAMediaTimingFunction? = nil, discrete: Bool = false) {
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = values; a.keyTimes = times
        a.beginTime = Engine.bt(begin); a.duration = max(0.01, dur)
        a.isRemovedOnCompletion = false; a.fillMode = .both
        if discrete { a.calculationMode = .discrete }
        if let ease { a.timingFunctions = Array(repeating: ease, count: max(1, values.count - 1)) }
        l.add(a, forKey: key + "-\(begin)")
    }

    static let out = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
    static let inE = CAMediaTimingFunction(controlPoints: 0.7, 0, 0.84, 0)
    static let io = CAMediaTimingFunction(controlPoints: 0.87, 0, 0.13, 1)

    static func animIn(_ l: CALayer, _ a: TextAnim, start: Double, R: CGSize, box: CGSize) {
        let u = R.width / 1080
        switch a {
        case .none: break
        case .fade: kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.35)
        case .pop:
            kf(l, "transform.scale", [0.5, 1.12, 1], [0, 0.65, 1], begin: start, dur: 0.4, ease: out)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.15)
        case .rise:
            kf(l, "transform.translation.y", [60 * u, 0], [0, 1], begin: start, dur: 0.5, ease: out)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.3)
        case .drop:
            kf(l, "transform.translation.y", [-140 * u, 12 * u, 0], [0, 0.7, 1], begin: start, dur: 0.55, ease: out)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.2)
        case .zoom:
            kf(l, "transform.scale", [2.2, 1], [0, 1], begin: start, dur: 0.45, ease: out)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.25)
        case .bounce:
            kf(l, "transform.scale", [0, 1.25, 0.9, 1.05, 1], [0, 0.4, 0.6, 0.8, 1], begin: start, dur: 0.6)
        case .glitch:
            kf(l, "transform.translation.x", [0, -18 * u, 14 * u, -8 * u, 10 * u, 0], [0, 0.2, 0.4, 0.6, 0.8, 1], begin: start, dur: 0.4, discrete: true)
            kf(l, "opacity", [0, 1, 0.3, 1, 0.6, 1], [0, 0.15, 0.3, 0.5, 0.7, 1], begin: start, dur: 0.4, discrete: true)
        case .slam:
            kf(l, "transform.scale", [3.2, 0.94, 1], [0, 0.6, 1], begin: start, dur: 0.28, ease: inE)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.12)
            kf(l, "transform.translation.x", [0, 0, 10 * u, -9 * u, 6 * u, -3 * u, 0], [0, 0.45, 0.55, 0.65, 0.75, 0.88, 1], begin: start, dur: 0.6)
        case .swing:
            kf(l, "transform.rotation.z", [-0.5, 0.12, -0.05, 0], [0, 0.5, 0.75, 1], begin: start, dur: 0.6, ease: out)
            kf(l, "opacity", [0, 1], [0, 1], begin: start, dur: 0.2)
        case .wipe, .typewriter:
            // قناع يكشف من اليمين (عربي) لليسار
            let m = CALayer()
            m.backgroundColor = UIColor.black.cgColor
            m.anchorPoint = CGPoint(x: 1, y: 0.5)
            m.bounds = CGRect(x: 0, y: 0, width: box.width + 20, height: box.height + 40)
            m.position = CGPoint(x: box.width + 10, y: box.height / 2)
            l.mask = m
            if a == .wipe {
                kf(m, "bounds.size.width", [0, box.width + 20], [0, 1], begin: start, dur: 0.6, ease: out)
            } else {
                let n = 14
                kf(m, "bounds.size.width", (0...n).map { (box.width + 20) * CGFloat($0) / CGFloat(n) }, (0...n).map { NSNumber(value: Double($0) / Double(n)) }, begin: start, dur: 0.9, discrete: true)
            }
        }
    }

    static func animOut(_ l: CALayer, _ a: TextAnim, end: Double, R: CGSize) {
        let u = R.width / 1080, d = 0.3
        switch a {
        case .none: break
        case .zoom, .pop, .slam:
            kf(l, "transform.scale", [1, 1.35], [0, 1], begin: end - d, dur: d, ease: inE)
            kf(l, "opacity", [1, 0], [0, 1], begin: end - d, dur: d)
        case .drop, .rise:
            kf(l, "transform.translation.y", [0, (a == .drop ? 120 : -120) * u], [0, 1], begin: end - d, dur: d, ease: inE)
            kf(l, "opacity", [1, 0], [0, 1], begin: end - d, dur: d)
        case .glitch:
            kf(l, "opacity", [1, 0.2, 1, 0], [0, 0.3, 0.6, 1], begin: end - d, dur: d, discrete: true)
        default:
            kf(l, "opacity", [1, 0], [0, 1], begin: end - d, dur: d)
        }
    }

    static func loop(_ l: CALayer, _ a: LoopAnim, start: Double, dur: Double, R: CGSize, color: UInt32) {
        guard a != .none else { return }
        let u = R.width / 1080
        let x: CAKeyframeAnimation
        switch a {
        case .pulse: x = CAKeyframeAnimation(keyPath: "transform.scale"); x.values = [1, 1.06, 1]; x.duration = 0.9
        case .float: x = CAKeyframeAnimation(keyPath: "transform.translation.y"); x.values = [0, -10 * u, 0]; x.duration = 2.2
        case .shake: x = CAKeyframeAnimation(keyPath: "transform.rotation.z"); x.values = [0, 0.04, -0.04, 0]; x.duration = 0.35
        case .spin: x = CAKeyframeAnimation(keyPath: "transform.rotation.z"); x.values = [0, Double.pi * 2]; x.duration = 4
        case .glow:
            l.shadowColor = UIColor(rgb: color).cgColor; l.shadowRadius = 22 * u; l.shadowOffset = .zero
            x = CAKeyframeAnimation(keyPath: "shadowOpacity"); x.values = [0.2, 1, 0.2]; x.duration = 1.4
        case .none: return
        }
        x.beginTime = Engine.bt(start)
        x.repeatCount = Float(max(1, dur / x.duration))
        x.isRemovedOnCompletion = false
        x.calculationMode = .linear
        l.add(x, forKey: "loop")
    }

    /// ملصق: إيموجي كبير أو شكل
    static func sticker(_ c: Clip, R: CGSize) -> CALayer {
        let fs = R.width * CGFloat(c.style.size * 2.2)
        let a = NSAttributedString(string: c.text, attributes: [.font: UIFont.systemFont(ofSize: fs)])
        let sz = measure(a, width: R.width)
        let place = CALayer()
        place.bounds = CGRect(origin: .zero, size: sz)
        place.position = CGPoint(x: R.width * CGFloat(c.place.x), y: R.height * CGFloat(c.place.y))
        place.transform = CATransform3DScale(CATransform3DMakeRotation(CGFloat(c.place.rotation * .pi / 180), 0, 0, 1), CGFloat(c.place.scale), CGFloat(c.place.scale), 1)
        let outL = sub(place), inL = sub(outL), loopL = sub(inL)
        let t = textLayer(a, size: sz); t.frame = loopL.bounds
        loopL.addSublayer(t)
        animIn(inL, c.style.animIn, start: c.start, R: R, box: sz)
        animOut(outL, c.style.animOut, end: c.end, R: R)
        loop(loopL, c.style.loop, start: c.start, dur: c.duration, R: R, color: c.style.accent)
        return place
    }
}
