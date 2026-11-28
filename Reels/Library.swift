import SwiftUI
import AVKit

// ═══ مكتبة دورلي: أفلام ومسلسلات ← بوستر أو مقطع مقصوص ═══
struct LibraryView: View {
    enum Mode { case poster, clip(EditorModel) }
    let mode: Mode
    let onPick: (DW.Item) -> Void
    @Environment(\.dismiss) var dismiss
    @State private var rows: [(String, [DW.Item])] = []
    @State private var q = ""
    @State private var results: [DW.Item] = []
    @State private var loading = false
    @State private var failed = false
    @State private var path: [Route] = []

    enum Route: Hashable { case item(DW.Item), cut(DW.Item, String, String, String) }  // عنصر، معرّف التشغيل، نوع، امتداد

    var isClip: Bool { if case .clip = mode { return true }; return false }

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
            .navigationTitle(isClip ? "مقطع من دورلي" : "بوستر من دورلي").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
            .navigationDestination(for: Route.self) { r in
                switch r {
                case .item(let it): ItemView(item: it, isClip: isClip, pickPoster: { pick(it) }, cut: { id, kind, ext in path.append(.cut(it, id, kind, ext)) })
                case .cut(let it, let id, let kind, let ext):
                    if case .clip(let m) = mode { CutterView(m: m, item: it, playId: id, kind: kind, ext: ext) { dismiss() } }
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
    @ObservedObject var m: EditorModel
    let item: DW.Item
    let playId: String, kind: String, ext: String
    let done: () -> Void
    @State private var player = AVPlayer()
    @State private var url: URL?
    @State private var total: Double = 0
    @State private var from: Double = 0
    @State private var length: Double = 8
    @State private var status = "أجهّز العمل…"
    @State private var working = false
    @State private var progress: Double = 0
    @State private var asOverlay = false
    @State private var loop: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VideoPlayer(player: player).aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay { if url == nil { VStack(spacing: 8) { ProgressView(); Text(status).font(rnd(12)).foregroundStyle(RT.tx2) } } }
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
                Toggle("حطّه طبقة فوق الفيديو (صورة بصورة)", isOn: $asOverlay).font(rnd(13, .semibold)).tint(RT.pom)
                Button { Task { await doCut() } } label: {
                    HStack { Spacer(); if working { ProgressView().tint(.white); Text("\(Int(progress * 100))٪") } else { Image(systemName: "scissors"); Text("اقطع وضيف") }; Spacer() }
                        .font(rnd(16, .heavy)).padding(.vertical, 14).background(working ? RT.s3 : RT.pom, in: RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(Press()).foregroundStyle(.white).disabled(working)
                Text("اختار مشهد قصير يشوّق — الريل الأحلى بين 5 و 15 ثانية.").font(rnd(11)).foregroundStyle(RT.tx3)
            } else if url != nil || status.contains("ما") {
                Text(status).font(rnd(13)).foregroundStyle(RT.tx2)
            }
            Spacer(minLength: 0)
        }
        .padding(16).background(RT.bg)
        .navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
        .task { await prepare() }
        .onDisappear { player.pause() }
    }

    func prepare() async {
        guard !Shot.on, url == nil else { return }
        guard let u = await DW.playable(kind: kind, id: playId, ext: ext) else { status = "هذا العمل ما ينقصّ حاليًّا (مو بصيغة mp4) — جرّب غيره"; return }
        url = u
        let a = AVURLAsset(url: u, options: ["AVURLAssetHTTPHeaderFieldsKey": ["User-Agent": "DawwirliReels-iOS/1.0"]])
        player.replaceCurrentItem(with: AVPlayerItem(asset: a))
        total = (try? await a.load(.duration).seconds) ?? 0
        if total.isNaN || total <= 0 { status = "ما گدرت أعرف طول العمل"; total = 0; return }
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
            let name = try await Engine.cut(remote: url, from: from, to: to, into: m.project.id) { v in progress = v }
            let d = await Engine.duration(Files.url(m.project.id, name))
            var c = Clip(kind: .video)
            c.file = name; c.srcLength = d > 0 ? d : (to - from); c.duration = c.srcLength; c.label = item.title
            if asOverlay { c.place.scale = 0.62; c.place.y = 0.36 }
            m.add(c, to: asOverlay ? .overlay : .main)
            Haptic.ok(); done()
        } catch {
            Haptic.bad(); status = error.localizedDescription; progress = 0
        }
    }
}
