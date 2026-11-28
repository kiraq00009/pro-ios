import SwiftUI
import UIKit

// ═══ معاينة حيّة للقوالب: المشهد نفسه يتحرّك بالبطاقة (بلا فيديو ولا صوت) ═══

/// قيم تجريبيّة لكلّ قالب حتى تطلع البطاقة مليانة
enum DemoFill {
    static let posters = (1...12).map { String(format: "lib:dwp%02d", $0) }
    static let names = ["ظلّ المدينة", "الرحلة الأخيرة", "ليلة بلا نجوم", "سرّ البحر", "الحيّ القديم"]
    static func seed(_ id: String) -> Int { id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } }

    static func values(_ t: Template, pal: String? = nil, font: String? = nil) -> ([String: String], [String: [String]]) {
        var v: [String: String] = [:], im: [String: [String]] = [:]
        var k = seed(t.id)
        for f in t.fields {
            if !f.value.isEmpty { v[f.id] = f.value }
            switch f.kind {
            case .poster: im[f.id] = [posters[k % 12]]; k += 1
            case .posters(let n): im[f.id] = (0..<n).map { posters[(k + $0) % 12] }; k += n
            case .lines where f.value.isEmpty: v[f.id] = names.joined(separator: "\n")
            case .text where f.value.isEmpty && f.id == "title": v[f.id] = names[k % names.count]
            default: break
            }
        }
        if let pal { v["pal"] = pal }
        if let font { v["font"] = font }
        return (v, im)
    }
    static func project(_ t: Template, pal: String? = nil, font: String? = nil) -> Project {
        let (v, im) = values(t, pal: pal, font: font)
        return Templates.project(t, values: v, images: im)
    }
}

/// طبقة مشهد تتحرّك بحلقة لا نهائيّة
final class LiveSceneView: UIView {
    private var shown = ""
    private let box = CALayer()
    private var full = CGSize(width: 1, height: 1)
    override init(frame: CGRect) { super.init(frame: frame); clipsToBounds = true; layer.addSublayer(box) }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ p: Project, key: String, still: Double? = nil) {
        guard key != shown else { return }
        shown = key
        box.sublayers?.forEach { $0.removeFromSuperlayer() }
        box.removeAllAnimations()
        // نرسم بدقّة صغيرة (أسرع) ونكبّر للبطاقة
        let base = Engine.size(p)
        let k = 360 / base.width
        full = CGSize(width: (base.width * k).rounded(), height: (base.height * k).rounded())
        let ov = Engine.overlay(p, assets: Assets(p.id), size: full)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        box.bounds = CGRect(origin: .zero, size: full)
        box.anchorPoint = .zero
        box.backgroundColor = UIColor(rgb: p.background).cgColor
        box.addSublayer(ov)
        if let still {
            box.speed = 0; box.timeOffset = still
        } else {
            box.speed = 1
            box.beginTime = CACurrentMediaTime() - 0.05
            box.duration = max(0.5, p.duration)
            box.repeatCount = .infinity
        }
        CATransaction.commit()
        setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard full.width > 1, bounds.width > 0 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let s = max(bounds.width / full.width, bounds.height / full.height)
        box.transform = CATransform3DMakeScale(s, s, 1)
        box.position = CGPoint(x: (bounds.width - full.width * s) / 2, y: (bounds.height - full.height * s) / 2)
        CATransaction.commit()
    }
    func stop() { shown = ""; box.sublayers?.forEach { $0.removeFromSuperlayer() } }
}

struct LiveScene: UIViewRepresentable {
    let project: Project
    let key: String
    var still: Double? = nil
    func makeUIView(context: Context) -> LiveSceneView { LiveSceneView() }
    func updateUIView(_ v: LiveSceneView, context: Context) { v.show(project, key: key, still: still) }
    static func dismantleUIView(_ v: LiveSceneView, coordinator: ()) { v.stop() }
}

/// بطاقة قالب حيّة: المعاينة تتحرّك فعلًا + شارة رائج + الطول
struct TemplateTile: View {
    let t: Template
    var width: CGFloat = 160
    @State private var on = false
    var ratio: CGFloat { CGFloat(t.ratio.size.h / t.ratio.size.w) }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topLeading) {
                Palette.get(t.pal).swatch
                if on || Shot.on {
                    LiveScene(project: DemoFill.project(t), key: t.id, still: Shot.on ? min(t.duration * 0.55, 3.2) : nil)
                        .transition(.opacity)
                }
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom).allowsHitTesting(false)
                HStack(spacing: 5) {
                    if t.hot { Label("رائج", systemImage: "flame.fill").font(rnd(10, .heavy)).padding(.horizontal, 7).padding(.vertical, 4).background(RT.pom, in: Capsule()) }
                    if t.video { Image(systemName: "video.fill").font(.system(size: 9, weight: .bold)).padding(5).background(.black.opacity(0.5), in: Circle()) }
                    Spacer()
                    Text(Edit.clock(t.duration, tenths: false)).font(rnd(10, .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(.black.opacity(0.5), in: Capsule())
                }.padding(7).foregroundStyle(.white)
            }
            .frame(width: width, height: width * min(ratio, 1.78))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.09)))
            .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
            Text(t.name).font(rnd(14, .heavy)).foregroundStyle(.white).lineLimit(1)
            Text(t.note).font(rnd(11)).foregroundStyle(RT.tx3).lineLimit(2).frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { withAnimation(.easeOut(duration: 0.25)) { on = true } } }
        .onDisappear { on = false }
    }
}

extension Palette {
    var swatch: LinearGradient { LinearGradient(colors: [RT.hex(bg2), RT.hex(bg)], startPoint: .top, endPoint: .bottom) }
}
