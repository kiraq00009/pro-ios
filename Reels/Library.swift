import SwiftUI
import AVKit

// ═══ مكتبة دورلي: أفلام ومسلسلات ← بوستر أو مقطع مقصوص ═══
struct LibraryView: View {
    enum Mode { case poster, clip(EditorModel), reel((Project) -> Void), cutInto(UUID, (String, Double) -> Void) }
    let mode: Mode
    let onPick: (DW.Item) -> Void
    @Environment(\.dismiss) var dismiss
    @State private var rows: [(String, [DW.Item])] = []
    @State private var q = ""
    @State private var results: [DW.Item] = []
    @State private var loading = false
    @State private var failed = false
    @State private var path: [Route] = []
    @State private var reelId = UUID()

    enum Route: Hashable { case item(DW.Item), cut(DW.Item, String, String, String) }  // عنصر، معرّف التشغيل، نوع، امتداد

    var isClip: Bool { if case .poster = mode { return false }; return true }
    var isReel: Bool { if case .reel = mode { return true }; return false }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(RT.tx3)
                        TextField("دوّر فيلم أو مسلسل…", text: $q).submitLabel(.search).onSubmit { Task { await search() } }
                        if !q.isEmpty { Button { q = ""; results = [] } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(RT.tx3) } }
                    }.font(rnd(16)).padding(12).card(RT.s2, 14)
                    if loading { ProgressView().frame(maxWidth: .infinity).padding(30) }
                    if failed { Text("ما وصلت لمكتبة دورلي — تأكّد من النت أو شغّل VPN").font(rnd(13)).foregroundStyle(RT.tx2).frame(maxWidth: .infinity).padding() }
                    if !results.isEmpty {
                        grid(results)
                    } else {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(r.0).font(rnd(16, .heavy))
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 10) { ForEach(r.1) { it in cell(it).frame(width: 104) } }
                                }
                            }
                        }
                    }
                }.padding(16)
            }
            .background(RT.bg)
            .navigationTitle(isReel ? "ريل من أي عمل بدورلي" : isClip ? "مقطع من دورلي" : "بوستر من دورلي").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
            .navigationDestination(for: Route.self) { r in
                switch r {
                case .item(let it): ItemView(item: it, isClip: isClip, pickPoster: { pick(it) }, cut: { id, kind, ext in path.append(.cut(it, id, kind, ext)) })
                case .cut(let it, let id, let kind, let ext):
                    switch mode {
                    case .clip(let m):
                        CutterView(pid: m.project.id, reel: false, item: it, playId: id, kind: kind, ext: ext) { file, len, over in
                            var c = Clip(kind: .video)
                            c.file = file; c.srcLength = len; c.duration = len; c.label = it.title
                            if over { c.place.scale = 0.62; c.place.y = 0.36 }
                            m.add(c, to: over ? .overlay : .main)
                            dismiss()
                        }
                    case .reel(let done):
                        CutterView(pid: reelId, reel: true, item: it, playId: id, kind: kind, ext: ext) { file, len, _ in
                            done(ReelMaker.make(id: reelId, item: it, file: file, len: len))
                            dismiss()
                        }
                    case .cutInto(let pid, let done):
                        CutterView(pid: pid, reel: false, item: it, playId: id, kind: kind, ext: ext) { file, len, _ in done(file, len); dismiss() }
                    case .poster: EmptyView()
                    }
                }
            }
        }
        .task { await load() }
    }

    func grid(_ items: [DW.Item]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) { ForEach(items) { cell($0) } }
    }

    func cell(_ it: DW.Item) -> some View {
        Button {
            Haptic.tap()
            if isClip || it.isSeries { path.append(.item(it)) } else { pick(it) }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Poster(url: DW.img(it.poster, "w342")).aspectRatio(2 / 3, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(it.title).font(rnd(12, .bold)).lineLimit(1).foregroundStyle(.white)
                Text(it.meta).font(rnd(10)).lineLimit(1).foregroundStyle(RT.tx3)
            }
        }.buttonStyle(Press())
    }

    func pick(_ it: DW.Item) { Haptic.ok(); onPick(it); dismiss() }

    func load() async {
        if Shot.on { rows = [("الأحدث بدورلي", Demo.items), ("مسلسلات", Demo.items.reversed())]; return }
        guard rows.isEmpty else { return }
        loading = true; defer { loading = false }
        do { rows = try await DW.home(); failed = rows.isEmpty } catch { failed = true }
    }
    func search() async {
        let s = q.trimmingCharacters(in: .whitespaces)
        guard s.count >= 2 else { return }
        loading = true; defer { loading = false }
        results = (try? await DW.search(s)) ?? []
        failed = results.isEmpty
    }
}

struct Poster: View {
    let url: URL?
    var body: some View {
        AsyncImage(url: url) { ph in
            switch ph {
            case .success(let i): i.resizable().scaledToFill()
            default: ZStack { LinearGradient(colors: [RT.s3, RT.s1], startPoint: .top, endPoint: .bottom); LogoMark().frame(width: 28, height: 28).opacity(0.5) }
            }
        }
    }
}

/// صفحة العمل: للمسلسل حلقاته، وللفيلم زرّ القصّ
struct ItemView: View {
    let item: DW.Item
    let isClip: Bool
    let pickPoster: () -> Void
    let cut: (String, String, String) -> Void
    @State private var eps: [DW.Ep] = []
    @State private var season = 1
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    Poster(url: DW.img(item.poster, "w342")).frame(width: 110, height: 165).clipShape(RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title).font(rnd(20, .heavy))
                        Text(item.meta).font(rnd(12)).foregroundStyle(RT.tx3)
                        if item.rating > 0 { Label(String(format: "%.1f", item.rating), systemImage: "star.fill").font(rnd(12, .bold)).foregroundStyle(RT.gold) }
                        Button { pickPoster() } label: { Label("استخدم البوستر", systemImage: "photo").font(rnd(13, .bold)).padding(.horizontal, 12).padding(.vertical, 8).background(RT.s2, in: Capsule()) }.buttonStyle(.plain)
                        if isClip && !item.isSeries {
                            Button { cut(item.id, "movie", item.ext) } label: { Label("اقطع مقطع من الفيلم", systemImage: "scissors").font(rnd(13, .bold)).padding(.horizontal, 12).padding(.vertical, 8).background(RT.pom, in: Capsule()) }.buttonStyle(.plain)
                        }
                    }
                }
                if !item.plot.isEmpty { Text(item.plot).font(rnd(13)).foregroundStyle(RT.tx2).lineLimit(5) }
                if item.isSeries {
                    let seasons = Array(Set(eps.map(\.season))).sorted()
                    if seasons.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(seasons, id: \.self) { s in Pill(text: "موسم \(s)", on: season == s) { season = s } } } }
                    }
                    if loading { ProgressView().frame(maxWidth: .infinity) }
                    ForEach(eps.filter { $0.season == season }) { e in
                        Button { if isClip { cut(e.id, "series", e.ext) } else { pickPoster() } } label: {
                            HStack(spacing: 12) {
                                Text("\(e.num)").font(rnd(18, .heavy)).frame(width: 40, height: 40).background(RT.s3, in: RoundedRectangle(cornerRadius: 10))
                                Text(e.title.isEmpty ? "الحلقة \(e.num)" : e.title).font(rnd(14, .semibold)).lineLimit(1)
                                Spacer()
                                if isClip { Image(systemName: "scissors").foregroundStyle(RT.pom) }
                            }.padding(10).card(RT.s2, 12)
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(16)
        }
        .background(RT.bg)
        .navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
        .task {
            guard item.isSeries, eps.isEmpty, !Shot.on else { return }
            loading = true; defer { loading = false }
            eps = (try? await DW.episodes(item.id)) ?? []
            season = eps.first?.season ?? 1
        }
    }
}

/// القصّاصة: تشغيل العمل واختيار بداية وطول المقطع
struct CutterView: View {
    let pid: UUID
    let reel: Bool
    let item: DW.Item
    let playId: String, kind: String, ext: String
    let onCut: (String, Double, Bool) -> Void
    @State private var player = AVPlayer()
    @State private var url: URL?
    @State private var total: Double = 0
    @State private var from: Double = 0
    @State private var length: Double = 10
    @State private var status = "أجهّز العمل…"
    @State private var working = false
    @State private var progress: Double = 0
    @State private var asOverlay = false
    @State private var dead = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VideoPlayer(player: player).aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay { if url == nil { VStack(spacing: 8) { if !dead { ProgressView() }; Text(status).font(rnd(12)).foregroundStyle(RT.tx2).multilineTextAlignment(.center).padding(.horizontal) } } }
                if total > 0 {
                    row("البداية \(Edit.clock(from, tenths: false)) من \(Edit.clock(total, tenths: false))") {
                        Slider(value: $from, in: 0...max(1, total - 1), onEditingChanged: { e in if !e { seek() } })
                    }
                    HStack(spacing: 8) {
                        ForEach([-10.0, -2, 2, 10], id: \.self) { d in
                            Pill(text: d > 0 ? "+\(Int(d))ث" : "\(Int(d))ث", on: false) { from = min(max(0, from + d), max(0, total - 1)); seek() }
                        }
                    }
                    row("طول المقطع \(Int(length)) ثانية") { Slider(value: $length, in: 2...60, step: 1) }
                    HStack(spacing: 8) { ForEach([7.0, 10, 15, 30], id: \.self) { v in Pill(text: "\(Int(v))ث", on: length == v) { length = v } } }
                    if !reel { Toggle("حطّه طبقة فوق الفيديو (صورة بصورة)", isOn: $asOverlay).font(rnd(13, .semibold)).tint(RT.pom) }
                    Button { Task { await doCut() } } label: {
                        HStack { Spacer(); if working { ProgressView().tint(.white); Text("\(Int(progress * 100))٪") } else { Image(systemName: reel ? "wand.and.stars" : "scissors"); Text(reel ? "اقطع وسوّي الريل" : "اقطع وضيف") }; Spacer() }
                            .font(rnd(16, .heavy)).padding(.vertical, 14).background(working ? RT.s3 : RT.pom, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(Press()).foregroundStyle(.white).disabled(working)
                    Text(reel ? "يطلع ريل عمودي جاهز: المقطع بالنصّ وخلفيّته معتّمة، اسم العمل فوق، وموسيقى. بعدين تعدّل كلّ شي بالمحرّر." : "اختار مشهد قصير يشوّق — الريل الأحلى بين 5 و 15 ثانية.").font(rnd(11)).foregroundStyle(RT.tx3)
                }
            }.padding(16)
        }
        .background(RT.bg)
        .navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
        .task { await prepare() }
        .onDisappear { player.pause() }
    }

    func prepare() async {
        guard !Shot.on, url == nil else { return }
        guard let u = await DW.playableWait(kind: kind, id: playId, ext: ext, status: { s in status = s }) else {
            dead = true; status = "هذا العمل ما ينقصّ حاليًّا — جرّب غيره أو حلقة ثانية"; return
        }
        url = u
        let a = AVURLAsset(url: u, options: ["AVURLAssetHTTPHeaderFieldsKey": ["User-Agent": "DawwirliReels-iOS/2.0"]])
        player.replaceCurrentItem(with: AVPlayerItem(asset: a))
        total = (try? await a.load(.duration).seconds) ?? 0
        if total.isNaN || total <= 0 { status = "ما گدرت أعرف طول العمل"; total = 0; dead = true; return }
        from = min(total * 0.2, max(0, total - 10))
        seek()
    }
    func seek() {
        player.seek(to: CMTime(seconds: from, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        player.play()
    }
    func doCut() async {
        guard let url else { return }
        player.pause()
        working = true; defer { working = false }
        let to = min(total, from + length)
        do {
            let name = try await Engine.cut(remote: url, from: from, to: to, into: pid) { v in progress = v }
            let d = await Engine.duration(Files.url(pid, name))
            Haptic.ok()
            onCut(name, d > 0 ? d : (to - from), asOverlay)
        } catch {
            Haptic.bad(); status = error.localizedDescription; progress = 0
        }
    }
}

/// يحوّل مقطع أفقي لريل عمودي جاهز: خلفيّة معتّمة + المقطع بالنصّ + عنوان + موسيقى
enum ReelMaker {
    static func make(id: UUID, item: DW.Item, file: String, len: Double) -> Project {
        var p = Project(); p.id = id
        p.name = item.title; p.ratio = .r9x16
        var bg = Clip(kind: .video); bg.file = file; bg.srcLength = len; bg.duration = len; bg.label = "خلفيّة"
        bg.place.opacity = 0.32; bg.place.scale = 1.08; bg.muted = true
        var fg = Clip(kind: .video); fg.file = file; fg.srcLength = len; fg.duration = len; fg.label = item.title
        var t = Clip(kind: .text)
        t.text = item.title; t.label = t.text
        t.start = 0; t.duration = len
        t.style.font = .lalezar; t.style.size = 0.085; t.style.color = 0xFFFFFF
        t.place = Placement(x: 0.5, y: 0.2)
        var tag = Clip(kind: .text)
        tag.text = "شاهده على دورلي"; tag.label = tag.text
        tag.start = min(1.2, len / 3); tag.duration = max(1, len - tag.start)
        tag.style.font = .changa; tag.style.size = 0.05; tag.style.color = 0xFFC83D
        tag.place = Placement(x: 0.5, y: 0.8)
        var m = Clip(kind: .audio); m.file = "lib:m_cinematic"; m.label = "موسيقى · سينمائي"
        m.duration = len; m.srcLength = 600; m.volume = 0.35; m.fadeOut = 1; m.fadeIn = 0.3
        p.tracks = [Track(kind: .main, clips: [bg]), Track(kind: .overlay, clips: [fg]), Track(kind: .text, clips: [t, tag]), Track(kind: .audio, clips: [m])]
        return p
    }
}
