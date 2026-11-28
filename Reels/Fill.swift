import SwiftUI
import PhotosUI

// ═══ تعبئة القالب: معاينة حيّة فوق + الحقول + الألوان والخطّ ═══
struct FillView: View {
    let template: Template
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @StateObject private var pm: EditorModel
    @State private var values: [String: String] = [:]
    @State private var images: [String: [String]] = [:]
    @State private var video: (String, Double)?
    @State private var ratio: Ratio
    @State private var draft: UUID
    @State private var libFor: TemplateField?
    @State private var photoFor: TemplateField?
    @State private var picks: [PhotosPickerItem] = []
    @State private var moviePick: [PhotosPickerItem] = []
    @State private var videoPicker = false
    @State private var cutFromDW = false
    @State private var busy: String?
    @State private var tab = 0
    @State private var demo = true      // قبل ما يضيف صوره، المعاينة تستعمل بوسترات تجريبيّة

    init(template: Template) {
        self.template = template
        let id = UUID()
        var p = DemoFill.project(template)
        p.id = id
        _pm = StateObject(wrappedValue: EditorModel(p))
        _draft = State(initialValue: id)
        _ratio = State(initialValue: template.ratio)
    }

    var body: some View {
        let a = AnyView(stack.onAppear { start() }.onDisappear { pm.player.pause() })
        let b = AnyView(a.onChange(of: values) { _ in refresh() }.onChange(of: ratio) { _ in refresh() })
        let c = AnyView(b.sheet(item: $libFor) { f in posterLib(f) }.sheet(isPresented: $cutFromDW) { cutLib })
        let d = AnyView(c.photosPicker(isPresented: photoShown, selection: $picks, maxSelectionCount: photoFor.map { limit($0) } ?? 1, matching: .images))
        let e = AnyView(d.photosPicker(isPresented: $videoPicker, selection: $moviePick, maxSelectionCount: 1, matching: .videos))
        return e.onChange(of: picks) { items in gotPhotos(items) }.onChange(of: moviePick) { items in gotMovie(items) }
    }

    var stack: some View {
        NavigationStack {
            VStack(spacing: 0) {
                preview
                Picker("", selection: $tab) { Text("المحتوى").tag(0); Text("الألوان والخطّ").tag(1) }
                    .pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 10)
                ScrollView { formBody.padding(.horizontal, 18).padding(.bottom, 110) }
            }
            .background(RT.bg)
            .safeAreaInset(edge: .bottom) { makeBar }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { cleanup(); dismiss() } } }
            .navigationTitle(template.name).navigationBarTitleDisplayMode(.inline)
            .overlay { busyView }
        }
    }
    @ViewBuilder var formBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            if tab == 0 { ForEach(template.fields) { f in field(f) } } else { style }
        }
    }
    @ViewBuilder var busyView: some View {
        if let busy { ProgressView(busy).padding(20).background(RT.s2, in: RoundedRectangle(cornerRadius: 14)) }
    }
    var photoShown: Binding<Bool> { Binding(get: { photoFor != nil }, set: { if !$0 && picks.isEmpty { photoFor = nil } }) }
    func posterLib(_ f: TemplateField) -> some View {
        LibraryView(mode: .poster) { item in Task { await addPoster(item, to: f) } }.environment(\.layoutDirection, .rightToLeft)
    }
    var cutLib: some View {
        LibraryView(mode: .cutInto(draft, { file, len in video = (file, len); refresh() })) { _ in }.environment(\.layoutDirection, .rightToLeft)
    }
    func start() {
        for f in template.fields where values[f.id] == nil { values[f.id] = f.value }
        values["pal"] = template.pal; values["font"] = template.font
        pm.loop = true
        if !Shot.on { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if !pm.playing { pm.toggle() } } }
    }
    func gotPhotos(_ items: [PhotosPickerItem]) {
        guard let f = photoFor, !items.isEmpty else { return }
        Task {
            busy = "أضيف الصور…"; defer { busy = nil }
            var names: [String] = []
            for it in items {
                if let d = try? await it.loadTransferable(type: Data.self), let ui = UIImage(data: d), let n = Files.save(ui, into: draft) { names.append(n) }
            }
            set(f, names, append: limit(f) > 1)
            picks = []; photoFor = nil
        }
    }
    func gotMovie(_ items: [PhotosPickerItem]) {
        guard let it = items.first else { return }
        Task {
            busy = "أجهّز الفيديو…"; defer { busy = nil; moviePick = [] }
            guard let mv = try? await it.loadTransferable(type: PickedMovie.self), let name = try? Files.adopt(mv.url, into: draft) else { Haptic.bad(); return }
            try? FileManager.default.removeItem(at: mv.url)
            let d = await Engine.duration(Files.url(draft, name))
            video = (name, max(0.5, d)); refresh(); Haptic.ok()
        }
    }

    // ── المعاينة الحيّة ──
    var preview: some View {
        let r = CGFloat(ratio.size.w / ratio.size.h)
        return ZStack {
            RT.s1
            PreviewView(m: pm).aspectRatio(r, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .bottom) {
                    HStack(spacing: 10) {
                        Button { pm.toggle() } label: { Image(systemName: pm.playing ? "pause.fill" : "play.fill").font(.system(size: 15, weight: .bold)).frame(width: 36, height: 36).background(.black.opacity(0.55), in: Circle()) }
                        ProgressView(value: min(1, pm.time / max(0.1, pm.project.duration))).tint(RT.pom).frame(maxWidth: 140)
                        if pm.building { ProgressView().scaleEffect(0.7) }
                    }.foregroundStyle(.white).padding(10)
                }
                .overlay(alignment: .topLeading) {
                    if demo { Text("معاينة بصور تجريبيّة").font(rnd(10, .bold)).padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.55), in: Capsule()).padding(8).foregroundStyle(.white) }
                }
                .padding(.vertical, 10)
        }
        .frame(height: ratio == .r16x9 ? 230 : 330)
    }

    var makeBar: some View {
        VStack(spacing: 6) {
            Button { make() } label: {
                HStack { Spacer(); Image(systemName: "wand.and.stars"); Text("سوّي الفيديو").font(rnd(17, .heavy)); Spacer() }
                    .padding(.vertical, 15).background(RT.pom, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }.buttonStyle(Press()).foregroundStyle(.white)
            Text("\(template.scenes.count) مشاهد · \(Edit.clock(pm.project.duration, tenths: false)) · \(SoundLib.find(template.music)?.name ?? "بلا موسيقى") · تعدّل كلّ شي بعدين بالمحرّر")
                .font(rnd(11)).foregroundStyle(RT.tx3).lineLimit(1)
        }
        .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }

    // ── الألوان والخطّ والمقاس ──
    var style: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                label("الألوان")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                    ForEach(Palette.all) { p in
                        Button { Haptic.tap(); values["pal"] = p.id } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    p.swatch
                                    HStack(spacing: 3) { Circle().fill(RT.hex(p.a)).frame(width: 14); Circle().fill(RT.hex(p.b)).frame(width: 14) }
                                }
                                .frame(height: 46).clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(values["pal"] == p.id ? RT.ivory : .white.opacity(0.1), lineWidth: values["pal"] == p.id ? 3 : 1))
                                Text(p.name).font(rnd(10, .bold)).foregroundStyle(values["pal"] == p.id ? .white : RT.tx3).lineLimit(1)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                label("الخطّ")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                    ForEach(Fonts.all, id: \.id) { f in
                        Button { Haptic.tap(); values["font"] = f.id } label: {
                            VStack(spacing: 2) {
                                Text("دورلي").font(.custom("DW" + f.id, size: 24)).lineLimit(1)
                                Text(f.name).font(rnd(10, .bold)).opacity(0.7)
                            }
                            .frame(maxWidth: .infinity, minHeight: 62)
                            .background(values["font"] == f.id ? RT.ivory : RT.s2, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(values["font"] == f.id ? RT.pomDeep : .white)
                        }.buttonStyle(.plain)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                label("المقاس")
                HStack(spacing: 8) {
                    ForEach(Ratio.allCases) { r in
                        Button { Haptic.tap(); ratio = r } label: {
                            Text(r.name).font(rnd(13, .bold)).frame(maxWidth: .infinity).padding(.vertical, 9)
                                .background(ratio == r ? RT.ivory : RT.s2, in: Capsule()).foregroundStyle(ratio == r ? RT.pomDeep : RT.tx2)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
    func label(_ s: String) -> some View { Text(s).font(rnd(13, .bold)).foregroundStyle(RT.tx2) }

    func limit(_ f: TemplateField) -> Int {
        if case .posters(let n) = f.kind { return n }
        return 1
    }

    @ViewBuilder func field(_ f: TemplateField) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            label(f.label)
            switch f.kind {
            case .text:
                TextField(f.label, text: bind(f), axis: .vertical)
                    .lineLimit(1...3).font(rnd(16)).padding(12).card(RT.s2, 12)
            case .lines:
                TextField("سطر لكلّ عنصر", text: bind(f), axis: .vertical)
                    .lineLimit(3...7).font(rnd(16)).padding(12).card(RT.s2, 12)
            case .number:
                HStack(spacing: 10) {
                    Button { step(f, -1) } label: { Image(systemName: "minus").frame(width: 44, height: 44).background(RT.s2, in: Circle()) }
                    TextField("0", text: bind(f)).keyboardType(.decimalPad).multilineTextAlignment(.center).font(rnd(20, .heavy)).padding(10).card(RT.s2, 12)
                    Button { step(f, 1) } label: { Image(systemName: "plus").frame(width: 44, height: 44).background(RT.s2, in: Circle()) }
                }.buttonStyle(.plain).foregroundStyle(.white)
            case .choice(let opts):
                Picker(f.label, selection: bind(f)) { ForEach(opts, id: \.self) { Text($0).tag($0) } }.pickerStyle(.segmented)
            case .poster, .posters:
                posterSlots(f)
            case .video:
                videoSlot
            }
        }
    }
    func step(_ f: TemplateField, _ d: Double) {
        Haptic.tap()
        let v = (Double(values[f.id] ?? "") ?? 0) + d
        values[f.id] = String(Int(max(0, min(f.id == "count" ? 24 : 99, v))))
    }

    var videoSlot: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let v = video {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("فيديوك جاهز · \(Edit.clock(v.1, tenths: false))").font(rnd(14, .bold))
                    Spacer()
                    Button("شيله") { video = nil; refresh() }.font(rnd(13, .bold)).foregroundStyle(RT.pom)
                }.padding(12).card(RT.s2, 12)
            } else {
                Text("القالب يحطّ الكتابة والأصوات فوق فيديوك — بدونه تطلع خلفيّة ملوّنة").font(rnd(11)).foregroundStyle(RT.tx3)
            }
            HStack(spacing: 8) {
                Button { Haptic.tap(); videoPicker = true } label: { Label("من الألبوم", systemImage: "video").font(rnd(13, .bold)).frame(maxWidth: .infinity).padding(.vertical, 10).background(RT.s2, in: Capsule()).foregroundStyle(RT.tx2) }
                Button { Haptic.tap(); cutFromDW = true } label: { Label("مقطع من دورلي", systemImage: "scissors").font(rnd(13, .bold)).frame(maxWidth: .infinity).padding(.vertical, 10).background(RT.pom.opacity(0.22), in: Capsule()).foregroundStyle(RT.pom) }
            }.buttonStyle(.plain)
        }
    }

    func bind(_ f: TemplateField) -> Binding<String> {
        Binding(get: { values[f.id] ?? "" }, set: { values[f.id] = $0 })
    }

    func posterSlots(_ f: TemplateField) -> some View {
        let list = images[f.id] ?? []
        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(list.enumerated()), id: \.offset) { i, n in
                        ZStack(alignment: .topTrailing) {
                            if let ui = UIImage(contentsOfFile: Files.url(draft, n).path) {
                                Image(uiImage: ui).resizable().scaledToFill().frame(width: 74, height: 110).clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            Button { images[f.id]?.remove(at: i); refresh() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white, .black.opacity(0.6)) }.padding(3)
                        }
                    }
                    if list.count < limit(f) {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(RT.tx3, style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                            .frame(width: 74, height: 110).overlay(Image(systemName: "photo.badge.plus").font(.system(size: 22)).foregroundStyle(RT.tx3))
                    }
                }
            }
            HStack(spacing: 8) {
                Button { Haptic.tap(); libFor = f } label: { Label("من مكتبة دورلي", systemImage: "film.stack").font(rnd(13, .bold)).frame(maxWidth: .infinity).padding(.vertical, 10).background(RT.pom.opacity(0.22), in: Capsule()).foregroundStyle(RT.pom) }
                Button { Haptic.tap(); photoFor = f } label: { Label("من الألبوم", systemImage: "photo").font(rnd(13, .bold)).frame(maxWidth: .infinity).padding(.vertical, 10).background(RT.s2, in: Capsule()).foregroundStyle(RT.tx2) }
            }.buttonStyle(.plain)
            if limit(f) > 1 { Text("حتى \(limit(f)) صور").font(rnd(11)).foregroundStyle(RT.tx3) }
        }
    }

    func set(_ f: TemplateField, _ names: [String], append: Bool) {
        if append { images[f.id] = Array(((images[f.id] ?? []) + names).prefix(limit(f))) } else { images[f.id] = names }
        refresh()
    }

    func addPoster(_ item: DW.Item, to f: TemplateField) async {
        busy = "أجيب البوستر…"
        defer { busy = nil }
        guard let u = DW.img(item.poster, "w780"), let (d, _) = try? await DW.session.data(from: u), let ui = UIImage(data: d), let n = Files.save(ui, into: draft) else { Haptic.bad(); return }
        set(f, [n], append: limit(f) > 1)
        let has = { (k: String) in template.fields.contains { $0.id == k } }
        if limit(f) == 1, has("title") { values["title"] = item.title }
        if has("meta"), (values["meta"] ?? "").isEmpty || values["meta"] == template.fields.first(where: { $0.id == "meta" })?.value { values["meta"] = item.meta }
        if has("rating"), item.rating > 0 { values["rating"] = String(format: "%.1f", item.rating) }
        if has("names"), limit(f) > 1 {
            var names = (values["names"] ?? "").split(separator: "\n").map(String.init)
            if names.count < limit(f) { names.append(item.title); values["names"] = names.joined(separator: "\n") }
        }
        Haptic.ok()
    }

    /// الصور الحقيقيّة إذا موجودة وإلّا بوسترات تجريبيّة حتى المعاينة ما تطلع فارغة
    func previewImages() -> [String: [String]] {
        let real = images.values.contains { !$0.isEmpty }
        demo = !real && template.fields.contains { if case .video = $0.kind { return false }; if case .poster = $0.kind { return true }; if case .posters = $0.kind { return true }; return false }
        return real ? images : DemoFill.values(template).1
    }
    func build(_ imgs: [String: [String]]) -> Project {
        var p = Templates.project(template, values: values, images: imgs, ratio: ratio, video: video)
        p.id = draft
        return p
    }
    func refresh() { pm.load(build(previewImages())) }

    func make() {
        Haptic.thud()
        pm.player.pause()
        var p = build(images)
        if let first = template.fields.compactMap({ images[$0.id]?.first }).first { p.cover = first }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.create(p) }
    }

    func cleanup() { pm.player.pause(); if store.project(draft) == nil { try? FileManager.default.removeItem(at: Files.dir(draft)) } }
}
