import SwiftUI
import AVFoundation
import PhotosUI

enum EditorSheet: String, Identifiable {
    case text, sticker, music, captions, translate, export, library, speed, sound, filter, transition, ratio, scene, background
    var id: String { rawValue }
}

// ═══ المحرّر ═══
struct EditorView: View {
    @EnvironmentObject var store: Store
    @StateObject private var m: EditorModel
    @State private var sheet: EditorSheet?
    @State private var picks: [PhotosPickerItem] = []
    @State private var picking = false
    @State private var newText = false
    @State private var busy: String?

    init(project: Project) { _m = StateObject(wrappedValue: EditorModel(project)) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ZStack {
                Color.black
                PreviewView(m: m).aspectRatio(CGFloat(m.project.ratio.size.w / m.project.ratio.size.h), contentMode: .fit)
                    .overlay(PlaceGestures(m: m))
                if m.project.duration <= 0.15 && m.project.tracks.allSatisfy({ $0.clips.isEmpty }) { emptyState }
                if m.building { ProgressView().tint(.white).padding(8).background(.black.opacity(0.4), in: Circle()).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(10) }
                if let e = m.error { Text(e).font(rnd(12, .bold)).padding(8).background(.red.opacity(0.8), in: Capsule()).frame(maxHeight: .infinity, alignment: .bottom).padding(8) }
            }
            .frame(maxHeight: .infinity)
            transport
            TimelineView(m: m).frame(height: timelineHeight)
            tools
        }
        .background(RT.bg.ignoresSafeArea())
        .onAppear {
            let st = store; m.onSave = { [weak st] p in st?.upsert(p) }
            if Shot.isAny("text") { m.selected = m.project.tracks.first { $0.kind == .captions }?.clips.first?.id; sheet = .text }
            if Shot.isAny("captions") { sheet = .captions }
            if Shot.isAny("export") { sheet = .export }
            if Shot.isAny("sounds") { sheet = .music }
            if Shot.isAny("tools") { m.selected = m.project.main.clips.dropFirst().first?.id; m.time = 2.5 }
            if Shot.isAny("editor") { m.time = 3.2 }
        }
        .onDisappear { m.player.pause(); m.flush() }
        .sheet(item: $sheet) { s in sheetView(s).environment(\.layoutDirection, .rightToLeft).presentationDragIndicator(.visible) }
        .photosPicker(isPresented: $picking, selection: $picks, maxSelectionCount: 12, matching: .any(of: [.videos, .images]))
        .onChange(of: picks) { items in guard !items.isEmpty else { return }; Task { await importPicks(items) } }
        .overlay { if let busy { ProgressView(busy).padding(20).background(RT.s2, in: RoundedRectangle(cornerRadius: 14)) } }
    }

    var timelineHeight: CGFloat {
        let extra = m.project.tracks.filter { $0.kind != .main }.count
        return min(260, 18 + 6 + 58 + CGFloat(extra) * 40 + 24)
    }

    var topBar: some View {
        HStack(spacing: 14) {
            Button { m.flush(); store.open = nil } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)) }
            Text(m.project.name).font(rnd(15, .bold)).lineLimit(1)
            Spacer()
            Button { m.doUndo() } label: { Image(systemName: "arrow.uturn.backward") }.disabled(!m.canUndo)
            Button { m.doRedo() } label: { Image(systemName: "arrow.uturn.forward") }.disabled(!m.canRedo)
            Button { Haptic.tap(); m.player.pause(); m.playing = false; sheet = .export } label: {
                Text("تصدير").font(rnd(14, .heavy)).padding(.horizontal, 14).padding(.vertical, 7).background(RT.pom, in: Capsule())
            }
        }
        .foregroundStyle(.white).font(.system(size: 17, weight: .semibold))
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    var transport: some View {
        HStack {
            Text(Edit.clock(m.time) + " / " + Edit.clock(m.project.duration)).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(RT.tx2)
            Spacer()
            Button { m.toggle() } label: { Image(systemName: m.playing ? "pause.fill" : "play.fill").font(.system(size: 22)) }.foregroundStyle(.white)
            Spacer()
            Button { sheet = .ratio } label: { Text(m.project.ratio.name).font(rnd(12, .bold)).padding(.horizontal, 10).padding(.vertical, 5).background(RT.s2, in: Capsule()) }.foregroundStyle(RT.tx2)
        }
        .environment(\.layoutDirection, .leftToRight)
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "plus.rectangle.on.rectangle").font(.system(size: 40)).foregroundStyle(RT.tx2)
            Text("ابدي بفيديو أو صور").font(rnd(17, .bold))
            HStack(spacing: 10) {
                Button { picking = true } label: { Label("من الألبوم", systemImage: "photo.on.rectangle").font(rnd(14, .bold)).padding(.horizontal, 14).padding(.vertical, 10).background(RT.s3, in: Capsule()) }
                Button { sheet = .library } label: { Label("من أفلام دورلي", systemImage: "film.stack").font(rnd(14, .bold)).padding(.horizontal, 14).padding(.vertical, 10).background(RT.pom, in: Capsule()) }
            }.foregroundStyle(.white)
        }
    }

    // ── شريط الأدوات ──
    struct Tool: Identifiable { let id: String; let icon: String; let name: String; let run: () -> Void }

    var toolList: [Tool] {
        if let c = m.selectedClip, let t = m.selectedTrack {
            var a: [Tool] = [
                Tool(id: "split", icon: "scissors", name: "قصّ") { m.splitSelected() },
                Tool(id: "del", icon: "trash", name: "حذف") { m.deleteSelected() },
                Tool(id: "dup", icon: "plus.square.on.square", name: "تكرار") { m.duplicateSelected() },
            ]
            switch c.kind {
            case .text, .sticker: a.insert(Tool(id: "edit", icon: "character.cursor.ibeam", name: "تعديل") { sheet = c.kind == .text ? .text : .sticker }, at: 0)
            case .scene: a.insert(Tool(id: "scene", icon: "slider.horizontal.3", name: "الحقول") { sheet = .scene }, at: 0)
            case .video, .audio:
                a.append(Tool(id: "speed", icon: "gauge.with.dots.needle.67percent", name: "السرعة") { sheet = .speed })
                a.append(Tool(id: "sound", icon: c.muted ? "speaker.slash" : "speaker.wave.2", name: "الصوت") { sheet = .sound })
            case .image:
                a.append(Tool(id: "filter", icon: "camera.filters", name: "فلتر") { sheet = .filter })
                a.append(Tool(id: "kb", icon: "arrow.up.left.and.arrow.down.right", name: c.kenBurns ? "حركة: شغّالة" : "حركة: طافية") { m.update(c.id) { $0.kenBurns.toggle() } })
            }
            if t.kind == .main && c.kind != .audio { a.append(Tool(id: "tr", icon: "arrow.left.and.right.square", name: "انتقال") { sheet = .transition }) }
            if c.kind == .video || c.kind == .image, t.kind == .main {
                a.append(Tool(id: "toov", icon: "square.on.square", name: "طبقة فوق") { toOverlay(c) })
            }
            return a
        }
        return [
            Tool(id: "add", icon: "plus.rectangle.on.rectangle", name: "مقطع") { picking = true },
            Tool(id: "lib", icon: "film.stack", name: "أفلام دورلي") { sheet = .library },
            Tool(id: "text", icon: "textformat", name: "نصّ") { addText() },
            Tool(id: "cap", icon: "captions.bubble", name: "ترجمة تلقائيّة") { sheet = .captions },
            Tool(id: "trn", icon: "globe", name: "ترجم النصوص") { sheet = .translate },
            Tool(id: "music", icon: "music.note", name: "أصوات") { sheet = .music },
            Tool(id: "stk", icon: "face.smiling", name: "ملصق") { sheet = .sticker },
            Tool(id: "bg", icon: "paintpalette", name: "الخلفيّة") { sheet = .background },
        ]
    }

    var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                if m.selected != nil {
                    Button { m.selected = nil } label: { Image(systemName: "chevron.down").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 52).background(RT.s2, in: RoundedRectangle(cornerRadius: 12)) }
                }
                ForEach(toolList) { t in
                    Button { Haptic.tap(); t.run() } label: {
                        VStack(spacing: 5) {
                            Image(systemName: t.icon).font(.system(size: 19, weight: .semibold)).frame(height: 22)
                            Text(t.name).font(rnd(10.5, .semibold)).lineLimit(1)
                        }.frame(minWidth: 62).padding(.vertical, 8)
                    }.buttonStyle(Press())
                }
            }.padding(.horizontal, 10)
        }
        .foregroundStyle(.white)
        .padding(.vertical, 6)
        .background(RT.s1.ignoresSafeArea(edges: .bottom))
        .animation(.easeOut(duration: 0.2), value: m.selected)
    }

    func addText() {
        var c = Clip(kind: .text)
        c.text = "اكتب هنا"; c.label = c.text
        c.start = m.time; c.duration = min(3, max(1, m.project.duration - m.time))
        if m.project.duration < 0.5 { c.duration = 3 }
        c.place = Placement(x: 0.5, y: 0.45)
        m.add(c, to: .text)
        sheet = .text
    }

    func toOverlay(_ c: Clip) {
        m.change { q in
            Edit.delete(&q, c.id)
            var o = c; o.start = m.time; o.place.scale = 0.6; o.transition = .cut
            _ = Edit.add(&q, o, to: .overlay, at: m.time)
        }
    }

    func importPicks(_ items: [PhotosPickerItem]) async {
        busy = "أضيف المقاطع…"
        defer { busy = nil; picks = [] }
        let pid = m.project.id
        var at = m.time
        for it in items {
            if let mv = try? await it.loadTransferable(type: PickedMovie.self) {
                guard let name = try? Files.adopt(mv.url, into: pid) else { continue }
                try? FileManager.default.removeItem(at: mv.url)
                let d = await Engine.duration(Files.url(pid, name))
                var c = Clip(kind: .video); c.file = name; c.srcLength = d; c.duration = max(0.3, d); c.label = "فيديو"
                m.add(c, to: .main, at: at, select: false)
                at = (Edit.clip(m.project, m.project.main.clips.first { $0.file == name }?.id ?? UUID())?.end) ?? at
            } else if let d = try? await it.loadTransferable(type: Data.self), let ui = UIImage(data: d), let name = Files.save(ui, into: pid) {
                var c = Clip(kind: .image); c.file = name; c.duration = 3; c.label = "صورة"
                m.add(c, to: .main, at: at, select: false)
                at = (m.project.main.clips.first { $0.file == name }?.end) ?? at
                if m.project.cover.isEmpty { m.live { $0.cover = name } }
            }
        }
        Haptic.ok()
    }

    @ViewBuilder func sheetView(_ s: EditorSheet) -> some View {
        switch s {
        case .text: TextSheet(m: m).presentationDetents([.medium, .large])
        case .sticker: StickerSheet(m: m).presentationDetents([.medium])
        case .music: MusicSheet(m: m).presentationDetents([.medium, .large])
        case .captions: CaptionSheet(m: m).presentationDetents([.medium, .large])
        case .translate: TranslateSheet(m: m).presentationDetents([.medium, .large])
        case .export: ExportSheet(m: m).presentationDetents([.medium, .large]).interactiveDismissDisabled()
        case .library: LibraryView(mode: .clip(m)) { _ in }
        case .speed: SpeedSheet(m: m).presentationDetents([.height(260)])
        case .sound: SoundSheet(m: m).presentationDetents([.height(330)])
        case .filter: FilterSheet(m: m).presentationDetents([.height(250)])
        case .transition: TransitionSheet(m: m).presentationDetents([.height(250)])
        case .ratio: RatioSheet(m: m).presentationDetents([.height(250)])
        case .scene: SceneSheet(m: m).presentationDetents([.medium, .large])
        case .background: BackgroundSheet(m: m).presentationDetents([.height(220)])
        }
    }
}

// ═══ المعاينة: AVPlayerLayer + طبقة النصوص المتزامنة ═══
struct PreviewView: UIViewRepresentable {
    @ObservedObject var m: EditorModel
    func makeUIView(context: Context) -> PreviewUIView { let v = PreviewUIView(); v.m = m; return v }
    func updateUIView(_ v: PreviewUIView, context: Context) { v.setNeedsLayout() }
}
final class PreviewUIView: UIView {
    weak var m: EditorModel? { didSet { setup() } }
    private let playerLayer = AVPlayerLayer()
    private func setup() {
        guard let m else { return }
        backgroundColor = UIColor(rgb: m.project.background)
        clipsToBounds = true
        playerLayer.player = m.player
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)
        layer.addSublayer(m.syncHost)
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        m?.syncHost.frame = bounds
        CATransaction.commit()
        if let m { backgroundColor = UIColor(rgb: m.project.background); m.layoutSync() }
    }
}

/// سحب/تكبير/تدوير المقطع المختار مباشرة على المعاينة
struct PlaceGestures: View {
    @ObservedObject var m: EditorModel
    @State private var base: Placement?
    var editable: Bool {
        guard let c = m.selectedClip, let t = m.selectedTrack else { return false }
        return c.kind == .text || c.kind == .sticker || (t.kind == .overlay && c.kind != .audio)
    }
    var body: some View {
        GeometryReader { g in
            if editable, let c = m.selectedClip {
                ZStack {
                    Color.clear.contentShape(Rectangle())
                    Circle().stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                        .frame(width: 44, height: 44)
                        .position(x: g.size.width * c.place.x, y: g.size.height * c.place.y)
                        .allowsHitTesting(false)
                }
                .gesture(
                    SimultaneousGesture(
                        DragGesture(minimumDistance: 1),
                        SimultaneousGesture(MagnificationGesture(), RotationGesture())
                    ).onChanged { v in
                        if base == nil { m.checkpoint(); base = c.place }
                        guard let b = base, let id = m.selected else { return }
                        var np = b
                        if let d = v.first {
                            // المعاينة مقلوبة (RTL) بس الإزاحة بالنقاط ثابتة
                            np.x = min(1, max(0, b.x + Double(d.translation.width / g.size.width)))
                            np.y = min(1, max(0, b.y + Double(d.translation.height / g.size.height)))
                        }
                        if let s = v.second?.first { np.scale = min(6, max(0.15, b.scale * Double(s))) }
                        if let r = v.second?.second { np.rotation = b.rotation + r.degrees }
                        m.updateLive(id) { $0.place = np }
                    }.onEnded { _ in base = nil; m.commit() }
                )
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
