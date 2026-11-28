import SwiftUI

// ═══ الخطّ الزمنيّ بأسلوب كاب كات: المؤشّر ثابت بالنصّ والمسارات تتحرّك تحته ═══
struct TimelineView: View {
    @ObservedObject var m: EditorModel
    @State private var pps: CGFloat = 64           // نقطة لكلّ ثانية
    @State private var basePPS: CGFloat = 64
    @State private var scrubFrom: Double?
    @State private var trim: (UUID, Bool, Clip)?    // (المقطع، بداية؟، نسخته الأصليّة)
    @State private var moving: (UUID, Double)?

    let mainH: CGFloat = 58, rowH: CGFloat = 34

    var rows: [(Int, Track)] {
        let t = Array(m.project.tracks.enumerated())
        let top = t.filter { $0.1.kind == .text || $0.1.kind == .captions }.reversed()
        let ov = t.filter { $0.1.kind == .overlay }.reversed()
        let main = t.filter { $0.1.kind == .main }
        let au = t.filter { $0.1.kind == .audio }
        return Array(top) + Array(ov) + main + au
    }

    var body: some View {
        GeometryReader { g in
            let x0 = g.size.width / 2 - CGFloat(m.time) * pps
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle())
                    .gesture(scrub)
                    .onTapGesture { m.selected = nil }
                VStack(alignment: .leading, spacing: 6) {
                    ruler(x0: x0, width: g.size.width)
                    ForEach(rows, id: \.1.id) { _, t in row(t, x0: x0) }
                }
                .padding(.top, 2)
                // المؤشّر
                Rectangle().fill(.white).frame(width: 2).shadow(color: .black.opacity(0.6), radius: 2)
                    .frame(maxHeight: .infinity).position(x: g.size.width / 2, y: g.size.height / 2).allowsHitTesting(false)
            }
            .clipped()
            .simultaneousGesture(MagnificationGesture().onChanged { v in pps = min(320, max(14, basePPS * v)) }.onEnded { _ in basePPS = pps })
        }
        .environment(\.layoutDirection, .leftToRight)
        .background(RT.s1)
    }

    var scrub: some Gesture {
        DragGesture(minimumDistance: 2).onChanged { v in
            if scrubFrom == nil { scrubFrom = m.time }
            m.scrub((scrubFrom ?? 0) - Double(v.translation.width / pps))
        }.onEnded { _ in scrubFrom = nil }
    }

    func ruler(x0: CGFloat, width: CGFloat) -> some View {
        let step: Double = pps > 120 ? 0.5 : pps > 40 ? 1 : pps > 20 ? 2 : 5
        let n = Int(m.project.duration / step) + 1
        return ZStack(alignment: .topLeading) {
            ForEach(0..<min(n, 400), id: \.self) { i in
                let t = Double(i) * step
                VStack(spacing: 1) {
                    Text(Edit.clock(t, tenths: false)).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(RT.tx3).fixedSize()
                    Rectangle().fill(RT.tx3).frame(width: 1, height: 4)
                }.offset(x: x0 + CGFloat(t) * pps - 14)
            }
        }.frame(height: 18, alignment: .topLeading)
    }

    func row(_ t: Track, x0: CGFloat) -> some View {
        let h = t.kind == .main ? mainH : rowH
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(height: h)
            ForEach(t.clips) { c in
                clip(c, t, h: h)
                    .offset(x: x0 + CGFloat(c.start) * pps + (moving?.0 == c.id ? CGFloat(moving!.1) * pps : 0))
                    .zIndex(m.selected == c.id ? 2 : 0)
            }
        }
        .opacity(t.hidden ? 0.4 : 1)
    }

    @ViewBuilder func clip(_ c: Clip, _ t: Track, h: CGFloat) -> some View {
        let w = max(6, CGFloat(c.duration) * pps - 2)
        let sel = m.selected == c.id
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(RT.kind(c.kind).opacity(t.kind == .main ? 0.35 : 0.8))
            content(c, w: w, h: h)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            if c.transition != .cut && t.kind == .main {
                Image(systemName: "arrow.left.and.right.square.fill").font(.system(size: 13)).foregroundStyle(.white)
                    .background(RT.bg, in: RoundedRectangle(cornerRadius: 3)).offset(x: w - 6)
            }
        }
        .frame(width: w, height: h)
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(sel ? Color.white : .clear, lineWidth: 2))
        .overlay(alignment: .leading) { if sel { handle(c, start: true, h: h).offset(x: -14) } }
        .overlay(alignment: .trailing) { if sel { handle(c, start: false, h: h).offset(x: 14) } }
        .contentShape(Rectangle())
        .onTapGesture { Haptic.tap(); m.selected = sel ? nil : c.id }
        .gesture(moveGesture(c, t), including: sel ? .all : .subviews)
    }

    @ViewBuilder func content(_ c: Clip, w: CGFloat, h: CGFloat) -> some View {
        switch c.kind {
        case .video:
            HStack(spacing: 0) {
                if let th = m.thumbs[c.id], !th.isEmpty {
                    let n = max(1, Int(w / (h * 0.75)) + 1)
                    ForEach(0..<n, id: \.self) { i in
                        Image(decorative: th[min(th.count - 1, i * th.count / n)], scale: 1).resizable().scaledToFill().frame(width: h * 0.75, height: h).clipped()
                    }
                }
            }.frame(width: w, height: h, alignment: .leading)
            .overlay(alignment: .bottomLeading) { tag(c.label.isEmpty ? "فيديو" : c.label, icon: c.muted ? "speaker.slash.fill" : (c.speed != 1 ? "gauge.with.dots.needle.67percent" : nil)) }
        case .image:
            HStack(spacing: 0) {
                if let i = m.assets.image(c.file) {
                    ForEach(0..<max(1, Int(w / (h * 0.75)) + 1), id: \.self) { _ in Image(decorative: i, scale: 1).resizable().scaledToFill().frame(width: h * 0.75, height: h).clipped() }
                }
            }.frame(width: w, height: h, alignment: .leading)
        case .scene:
            HStack(spacing: 5) {
                Image(systemName: "sparkles").font(.system(size: 12, weight: .bold))
                Text(c.label).font(rnd(12, .bold)).lineLimit(1)
                Spacer(minLength: 0)
            }.padding(.horizontal, 8).foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LinearGradient(colors: [RT.pom, RT.pomDeep], startPoint: .leading, endPoint: .trailing))
        case .audio:
            HStack(spacing: 4) {
                Image(systemName: c.muted ? "speaker.slash.fill" : "music.note").font(.system(size: 11, weight: .bold))
                Wave(seed: c.id.hashValue).frame(height: h * 0.6)
                Text(c.label).font(rnd(11, .bold)).lineLimit(1).fixedSize()
            }.padding(.horizontal, 6).foregroundStyle(.white)
        case .text, .sticker:
            HStack(spacing: 4) {
                Image(systemName: c.kind == .text ? "textformat" : "face.smiling").font(.system(size: 11, weight: .bold))
                Text(c.text.replacingOccurrences(of: "\n", with: " ")).font(rnd(11, .bold)).lineLimit(1)
                Spacer(minLength: 0)
            }.padding(.horizontal, 6).foregroundStyle(.white)
            .environment(\.layoutDirection, .rightToLeft)
        }
    }

    func tag(_ s: String, icon: String?) -> some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.system(size: 9, weight: .bold)) }
            Text(s).font(rnd(10, .bold)).lineLimit(1)
        }.padding(.horizontal, 5).padding(.vertical, 2).background(.black.opacity(0.55), in: Capsule()).foregroundStyle(.white).padding(4)
    }

    func handle(_ c: Clip, start: Bool, h: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 5).fill(.white)
            .frame(width: 14, height: h)
            .overlay(Capsule().fill(RT.bg).frame(width: 3, height: h * 0.4))
            .contentShape(Rectangle().inset(by: -8))
            .highPriorityGesture(DragGesture(minimumDistance: 1).onChanged { v in
                if trim == nil { m.checkpoint(); trim = (c.id, start, c) }
                guard let (id, isStart, orig) = trim else { return }
                let dt = Double(v.translation.width / pps)
                let pts = Edit.snapPoints(m.project, except: id, playhead: m.time)
                let tol = Double(10 / pps)
                m.live { q in
                    if isStart {
                        // نرجّع الأصل ثمّ نطبّق (حتى ما يتراكم)
                        if let (ti, ci) = Edit.locate(q, id) { q.tracks[ti].clips[ci] = orig; Edit.pack(&q.tracks[ti]) }
                        Edit.trimStart(&q, id, to: Edit.snap(orig.start + dt, to: pts, within: tol))
                    } else {
                        if let (ti, ci) = Edit.locate(q, id) { q.tracks[ti].clips[ci] = orig; Edit.pack(&q.tracks[ti]) }
                        Edit.trimEnd(&q, id, to: Edit.snap(orig.end + dt, to: pts, within: tol))
                    }
                }
            }.onEnded { _ in
                if let id = trim?.0 { m.invalidateThumb(id) }
                trim = nil; Haptic.tap(); m.commit()
            })
    }

    func moveGesture(_ c: Clip, _ t: Track) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25).sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { v in
                if case .second(true, let d?) = v {
                    if moving == nil { Haptic.thud() }
                    moving = (c.id, Double(d.translation.width / pps))
                }
            }
            .onEnded { _ in
                guard let (id, dt) = moving else { return }
                moving = nil
                guard abs(dt) > 0.02, let cur = Edit.clip(m.project, id) else { return }
                let pts = Edit.snapPoints(m.project, except: id, playhead: m.time)
                let target = Edit.snap(cur.start + dt, to: pts, within: Double(10 / pps))
                m.change { Edit.move(&$0, id, to: t.kind == .main ? target + (dt > 0 ? cur.duration : 0) : target) }
            }
    }
}

/// موجة صوت شكليّة
struct Wave: View {
    let seed: Int
    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = 0, k = UInt64(bitPattern: Int64(seed)) | 1
            while x < size.width {
                k ^= k << 13; k ^= k >> 7; k ^= k << 17
                let h = size.height * (0.25 + 0.75 * CGFloat(k % 1000) / 1000)
                ctx.fill(Path(CGRect(x: x, y: (size.height - h) / 2, width: 2, height: h)), with: .color(.white.opacity(0.7)))
                x += 4
            }
        }
    }
}
