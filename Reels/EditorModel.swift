import SwiftUI
import AVFoundation
import QuartzCore

// ═══ حالة المحرّر: المشروع + التراجع + المشغّل + إعادة التركيب ═══
@MainActor
final class EditorModel: ObservableObject {
    @Published private(set) var p: Project
    @Published var selected: UUID?
    @Published var time: Double = 0
    @Published var playing = false
    @Published var building = false
    @Published var error: String?
    @Published var thumbs: [UUID: [CGImage]] = [:]
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    let player = AVPlayer()
    /// الطبقة اللي تنعرض فوق الفيديو (تتبدّل كلّ ما تتغيّر النصوص/المشاهد)
    let syncHost = CALayer()
    private(set) var assets: Assets
    private var undo: [Project] = [], redo: [Project] = []
    private var buildTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var compKey = ""
    private var observer: Any?
    private var sync: AVSynchronizedLayer?
    var onSave: ((Project) -> Void)?

    init(_ p: Project) {
        self.p = p
        assets = Assets(p.id)
        player.actionAtItemEnd = .pause
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] t in
            Task { @MainActor [weak self] in
                guard let self, self.playing else { return }
                self.time = min(self.p.duration, t.seconds)
                if t.seconds >= self.p.duration - 0.04 {
                    if self.loop { self.time = 0; self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero); self.player.play() }
                    else { self.playing = false; self.player.pause() }
                }
            }
        }
        rebuild(force: true)
    }
    deinit { if let observer { player.removeTimeObserver(observer) } }

    var project: Project { p }
    /// معاينة القالب: تعيد من البداية لحالها
    var loop = false
    /// تبديل المشروع كلّه (معاينة صفحة التعبئة)
    func load(_ q: Project) { p = q; time = min(time, q.duration); rebuild() }
    var selectedClip: Clip? { selected.flatMap { Edit.clip(p, $0) } }
    var selectedTrack: Track? { selected.flatMap { Edit.locate(p, $0) }.map { p.tracks[$0.track] } }

    // ── التعديل ──
    /// تعديل بنقطة تراجع
    func change(_ f: (inout Project) -> Void) {
        undo.append(p); if undo.count > 60 { undo.removeFirst() }
        redo.removeAll()
        var q = p; f(&q); q.updated = Date(); p = q
        after()
    }
    /// تعديل حيّ (أثناء السحب) بلا نقطة تراجع جديدة
    func live(_ f: (inout Project) -> Void, rebuildNow: Bool = false) {
        var q = p; f(&q); p = q
        if rebuildNow { after() }
    }
    func checkpoint() { undo.append(p); if undo.count > 60 { undo.removeFirst() }; redo.removeAll(); refreshFlags() }
    func commit() { p.updated = Date(); after() }

    func doUndo() { guard let last = undo.popLast() else { return }; redo.append(p); p = last; after() }
    func doRedo() { guard let n = redo.popLast() else { return }; undo.append(p); p = n; after() }
    private func refreshFlags() { canUndo = !undo.isEmpty; canRedo = !redo.isEmpty }

    private func after() {
        refreshFlags()
        if let s = selected, Edit.locate(p, s) == nil { selected = nil }
        time = min(time, p.duration)
        rebuild()
        saveTask?.cancel()
        let snap = p
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            if !Task.isCancelled { self?.onSave?(snap) }
        }
    }
    func flush() { saveTask?.cancel(); onSave?(p) }

    // ── التركيب ──
    /// المفتاح: كلّ اللي يأثّر على الفيديو والصوت (إذا ما تغيّر نبدّل الطبقة بس)
    private func key(_ p: Project) -> String {
        var s = "\(p.ratio.rawValue)|\(Int(p.duration * 1000))"
        for t in p.tracks {
            s += "#\(t.kind.rawValue)\(t.muted)\(t.hidden)"
            for c in t.clips where c.kind == .video || c.kind == .audio || t.kind == .main {
                s += "[\(c.id)\(c.kind.rawValue)\(Int(c.start * 1000)),\(Int(c.duration * 1000)),\(Int(c.srcIn * 1000)),\(c.speed),\(c.volume),\(c.muted),\(c.fadeIn),\(c.fadeOut),\(c.transition.rawValue),\(c.file)"
                if c.kind == .video { s += ",\(c.place.x),\(c.place.y),\(c.place.scale),\(c.place.rotation),\(c.place.opacity)" }
                s += "]"
            }
        }
        return s
    }

    func rebuild(force: Bool = false) {
        buildTask?.cancel()
        let snap = p
        let k = key(snap)
        if !force && k == compKey { replaceOverlay(snap); return }
        buildTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: force ? 0 : 220_000_000)
            guard let self, !Task.isCancelled else { return }
            self.building = true
            defer { self.building = false }
            do {
                let b = try await Engine.build(snap, scale: 0.5, waitMusic: false)
                guard !Task.isCancelled else { return }
                let item = AVPlayerItem(asset: b.comp)
                item.videoComposition = b.video
                item.audioMix = b.audio
                let wasPlaying = self.playing
                self.player.replaceCurrentItem(with: item)
                self.compKey = k
                self.error = nil
                self.mountSync(item, snap)
                await self.player.seek(to: Engine.cm(self.time), toleranceBefore: .zero, toleranceAfter: .zero)
                if wasPlaying { self.player.play() }
                self.loadThumbs(snap)
                // الموسيقى المولّدة تتجهّز بالخلفيّة وبعدين نعيد التركيب
                let moods = Set(snap.tracks.flatMap(\.clips).filter { $0.file.hasPrefix("mood:") }.compactMap { Mood(rawValue: String($0.file.dropFirst(5))) }).filter { !Engine.moodReady($0) }
                if !moods.isEmpty {
                    Task { [weak self] in
                        for md in moods { _ = try? await Engine.moodFile(md) }
                        self?.rebuild(force: true)
                    }
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func mountSync(_ item: AVPlayerItem, _ snap: Project) {
        sync?.removeFromSuperlayer()
        let s = AVSynchronizedLayer(playerItem: item)
        let full = Engine.size(snap)
        s.frame = CGRect(origin: .zero, size: full)
        s.addSublayer(Engine.overlay(snap, assets: assets, size: full))
        syncHost.addSublayer(s)
        sync = s
        layoutSync()
    }
    private func replaceOverlay(_ snap: Project) {
        guard let s = sync else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        s.sublayers?.forEach { $0.removeFromSuperlayer() }
        s.addSublayer(Engine.overlay(snap, assets: assets, size: Engine.size(snap)))
        CATransaction.commit()
    }
    /// يكبّر/يصغّر طبقة النصوص على حجم المعاينة
    func layoutSync() {
        guard let s = sync else { return }
        let full = Engine.size(p), b = syncHost.bounds
        guard b.width > 0 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let k = min(b.width / full.width, b.height / full.height)
        s.anchorPoint = .zero
        s.bounds = CGRect(origin: .zero, size: full)
        s.transform = CATransform3DMakeScale(k, k, 1)
        s.position = CGPoint(x: (b.width - full.width * k) / 2, y: (b.height - full.height * k) / 2)
        CATransaction.commit()
    }

    private func loadThumbs(_ snap: Project) {
        for t in snap.tracks where t.kind == .main || t.kind == .overlay {
            for c in t.clips where c.kind == .video && thumbs[c.id] == nil {
                let u = Files.url(snap.id, c.file), id = c.id, a = c.srcIn, b = c.srcOut
                let n = max(1, min(12, Int(c.duration / 1.2)))
                Task { [weak self] in
                    let imgs = await Engine.thumbs(u, from: a, to: b, count: n, height: 70)
                    self?.thumbs[id] = imgs
                }
            }
        }
    }
    func invalidateThumb(_ id: UUID) { thumbs[id] = nil }

    // ── التشغيل ──
    func toggle() {
        Haptic.tap()
        if playing { player.pause(); playing = false; return }
        if time >= p.duration - 0.05 { time = 0 }
        player.seek(to: Engine.cm(time), toleranceBefore: .zero, toleranceAfter: .zero)
        player.play(); playing = true
    }
    private var seeking = false, pendingSeek: Double?
    func scrub(_ t: Double) {
        if playing { player.pause(); playing = false }
        time = min(max(0, t), p.duration)
        if seeking { pendingSeek = time; return }
        seeking = true
        player.seek(to: Engine.cm(time), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.seeking = false
                if let n = self.pendingSeek { self.pendingSeek = nil; self.scrub(n) }
            }
        }
    }

    // ── عمليّات سريعة ──
    func add(_ c: Clip, to kind: TrackKind, at t: Double? = nil, select: Bool = true) {
        var newId: UUID?
        change { newId = Edit.add(&$0, c, to: kind, at: t ?? time) }
        if select { selected = newId }
    }
    func splitSelected() {
        guard let s = selected, let c = selectedClip, c.contains(time) else { Haptic.bad(); return }
        Haptic.thud()
        var nid: UUID?
        change { nid = Edit.split(&$0, s, at: time) }
        if nid == nil { Haptic.bad() } else { invalidateThumb(s) }
    }
    func deleteSelected() { guard let s = selected else { return }; Haptic.thud(); change { Edit.delete(&$0, s) }; selected = nil }
    func duplicateSelected() { guard let s = selected else { return }; var n: UUID?; change { n = Edit.duplicate(&$0, s) }; selected = n }
    func update(_ id: UUID, _ f: @escaping (inout Clip) -> Void) {
        change { q in if let (ti, ci) = Edit.locate(q, id) { f(&q.tracks[ti].clips[ci]); Edit.pack(&q.tracks[ti]) } }
    }
    func liveOverlay(_ f: (inout Project) -> Void) { live(f); replaceOverlay(p) }
    func updateLive(_ id: UUID, _ f: (inout Clip) -> Void) {
        live { q in if let (ti, ci) = Edit.locate(q, id) { f(&q.tracks[ti].clips[ci]) } }
        replaceOverlay(p)
    }
}
