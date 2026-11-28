import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

// ═══ أدوات مشتركة للأوراق ═══
struct SheetHead: View {
    let title: String; var sub: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(rnd(19, .heavy))
            if !sub.isEmpty { Text(sub).font(rnd(12)).foregroundStyle(RT.tx3) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct Pill: View {
    let text: String; let on: Bool; let action: () -> Void
    var body: some View {
        Button { Haptic.tap(); action() } label: {
            Text(text).font(rnd(13, .bold)).lineLimit(1).padding(.horizontal, 12).padding(.vertical, 8)
                .background(on ? RT.ivory : RT.s2, in: Capsule()).foregroundStyle(on ? RT.pomDeep : RT.tx2)
        }.buttonStyle(.plain)
    }
}
let swatches: [UInt32] = [0xFFFFFF, 0x121011, 0xE2445C, 0xFFD43B, 0xFFC83D, 0x2AF5FF, 0x4ADE80, 0x8B5CF6, 0xFF8A3D, 0xFFF8F0, 0x1E40AF, 0x000000]
struct Swatches: View {
    let value: UInt32; let set: (UInt32) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(swatches, id: \.self) { c in
                    Circle().fill(RT.hex(c)).frame(width: 30, height: 30)
                        .overlay(Circle().stroke(value == c ? RT.pom : .white.opacity(0.2), lineWidth: value == c ? 3 : 1))
                        .onTapGesture { Haptic.tap(); set(c) }
                }
            }.padding(.vertical, 2)
        }
    }
}
func row<V: View>(_ label: String, @ViewBuilder _ v: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 7) { Text(label).font(rnd(12, .bold)).foregroundStyle(RT.tx3); v() }
}

// ═══ النصّ ═══
struct TextSheet: View {
    @ObservedObject var m: EditorModel
    @State private var tab = 0
    var c: Clip { m.selectedClip ?? Clip(kind: .text) }
    func set(_ f: @escaping (inout Clip) -> Void) { if let id = m.selected { m.updateLive(id, f) } }
    var inCaptions: Bool { m.selectedTrack?.kind == .captions }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TextField("النصّ", text: Binding(get: { c.text }, set: { v in set { $0.text = v; $0.label = v; if !$0.words.isEmpty { $0.words = Captions.spread(v, s: 0, e: $0.duration) } } }), axis: .vertical)
                    .font(rnd(18, .bold)).lineLimit(1...4).padding(12).card(RT.s2, 12)
                Picker("", selection: $tab) { Text("الشكل").tag(0); Text("الحركة").tag(1); Text("الخطّ").tag(2) }.pickerStyle(.segmented)
                if tab == 0 { look } else if tab == 1 { motion } else { font }
                if inCaptions {
                    Button { applyAll() } label: { Label("طبّق على كلّ سطور الترجمة", systemImage: "rectangle.stack").font(rnd(14, .bold)).frame(maxWidth: .infinity).padding(.vertical, 11).background(RT.pom.opacity(0.2), in: Capsule()).foregroundStyle(RT.pom) }.buttonStyle(.plain)
                }
            }.padding(18)
        }
        .background(RT.s1)
        .onAppear { m.checkpoint() }
        .onDisappear { m.commit() }
    }

    var look: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("الستايل") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(TextLook.allCases) { l in
                        Button { Haptic.tap(); set { $0.style.look = l } } label: {
                            Text("أب").font(.system(size: 20, weight: .heavy)).frame(maxWidth: .infinity, minHeight: 46)
                                .modifier(LookPreview(look: l, accent: RT.hex(c.style.accent)))
                                .background(c.style.look == l ? RT.s3 : RT.s2, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(c.style.look == l ? RT.pom : .clear, lineWidth: 2))
                                .overlay(alignment: .bottom) { Text(l.name).font(rnd(9, .bold)).foregroundStyle(RT.tx3).offset(y: 14) }
                        }.buttonStyle(.plain).padding(.bottom, 12)
                    }
                }
            }
            row("لون النصّ") { Swatches(value: c.style.color) { v in set { $0.style.color = v } } }
            row("لون التمييز") { Swatches(value: c.style.accent) { v in set { $0.style.accent = v } } }
            row("الحجم") { Slider(value: Binding(get: { c.style.size }, set: { v in set { $0.style.size = v } }), in: 0.03...0.16) }
            row("المحاذاة") {
                HStack { ForEach([(0, "وسط"), (1, "يمين"), (2, "يسار")], id: \.0) { a in Pill(text: a.1, on: c.style.align == a.0) { set { $0.style.align = a.0 } } } }
            }
            Toggle("كلمة بكلمة (تتلوّن الكلمة الحاليّة)", isOn: Binding(get: { c.style.wordByWord }, set: { v in set { $0.style.wordByWord = v; if v && $0.words.isEmpty { $0.words = Captions.spread($0.text, s: 0, e: $0.duration) } } }))
                .font(rnd(14, .semibold)).tint(RT.pom)
        }
    }
    var motion: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("الدخول") { animRow(c.style.animIn) { a in set { $0.style.animIn = a } } }
            row("الخروج") { animRow(c.style.animOut) { a in set { $0.style.animOut = a } } }
            row("حركة مستمرّة") {
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(LoopAnim.allCases) { a in Pill(text: a.name, on: c.style.loop == a) { set { $0.style.loop = a } } } } }
            }
        }
    }
    func animRow(_ cur: TextAnim, _ f: @escaping (TextAnim) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(TextAnim.allCases) { a in Pill(text: a.name, on: cur == a) { f(a) } } } }
    }
    var font: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("الخطّ") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(FontKind.allCases) { f in
                        Button { Haptic.tap(); set { $0.style.font = f } } label: {
                            VStack(spacing: 2) {
                                Text("دورلي").font(f.bundled.map { Font.custom("DW" + $0, size: 22) } ?? rnd(20, .heavy)).lineLimit(1)
                                Text(f.name).font(rnd(10, .bold)).opacity(0.7)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(c.style.font == f ? RT.ivory : RT.s2, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(c.style.font == f ? RT.pomDeep : Color.white)
                        }.buttonStyle(.plain)
                    }
                }
            }
            row("السماكة") { Slider(value: Binding(get: { c.style.weight }, set: { v in set { $0.style.weight = v } }), in: 0...1) }
            row("الشفافيّة") { Slider(value: Binding(get: { c.place.opacity }, set: { v in set { $0.place.opacity = v } }), in: 0.1...1) }
        }
    }
    func applyAll() {
        let st = c.style, y = c.place.y
        guard let ti = m.selected.flatMap({ Edit.locate(m.project, $0) })?.track else { return }
        Haptic.ok()
        m.liveOverlay { q in
            for i in q.tracks[ti].clips.indices { q.tracks[ti].clips[i].style = st; q.tracks[ti].clips[i].place.y = y }
        }
    }
}

struct LookPreview: ViewModifier {
    let look: TextLook; let accent: Color
    @ViewBuilder func body(content: Content) -> some View {
        switch look {
        case .clean: content.foregroundStyle(.white).fontWeight(.regular)
        case .bold: content.foregroundStyle(.white)
        case .outline: content.foregroundStyle(.white).shadow(color: .black, radius: 0, x: 1.5, y: 1.5).shadow(color: .black, radius: 0, x: -1.5, y: -1.5)
        case .box: content.foregroundStyle(.white).padding(.horizontal, 6).background(accent, in: RoundedRectangle(cornerRadius: 4))
        case .neon: content.foregroundStyle(.white).shadow(color: accent, radius: 6).shadow(color: accent, radius: 3)
        case .shadow: content.foregroundStyle(.white).shadow(color: .black.opacity(0.9), radius: 3, y: 3)
        case .gradient: content.foregroundStyle(LinearGradient(colors: [.white, accent], startPoint: .top, endPoint: .bottom))
        case .tag: content.foregroundStyle(.white).padding(.horizontal, 8).background(accent, in: Capsule())
        }
    }
}

// ═══ الملصقات ═══
struct StickerSheet: View {
    @ObservedObject var m: EditorModel
    @Environment(\.dismiss) var dismiss
    let all = ["🔥", "⭐", "🎬", "🍿", "❤️", "😱", "👇", "👆", "✅", "🆕", "📺", "⚽", "🏆", "💯", "👀", "😂", "🎉", "⚡", "🎯", "📢", "💥", "🤯", "😍", "🥶", "👑", "🚨", "📌", "🔔", "💎", "🎁", "🕒", "▶️"]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "ملصق", sub: "ينضاف بمكان المؤشّر، وتگدر تسحبه وتكبّره بالمعاينة")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 12) {
                ForEach(all, id: \.self) { e in
                    Text(e).font(.system(size: 32)).onTapGesture { pick(e) }
                }
            }
            Spacer()
        }.padding(18).background(RT.s1)
    }
    func pick(_ e: String) {
        Haptic.tap()
        if let c = m.selectedClip, c.kind == .sticker { m.update(c.id) { $0.text = e; $0.label = e } }
        else {
            var c = Clip(kind: .sticker); c.text = e; c.label = e
            c.start = m.time; c.duration = 2.5
            c.style.size = 0.07; c.style.animIn = .pop; c.style.animOut = .fade; c.style.loop = .float
            c.place = Placement(x: 0.5, y: 0.3)
            m.add(c, to: .text)
        }
        dismiss()
    }
}

// ═══ الموسيقى ═══
struct MusicSheet: View {
    @ObservedObject var m: EditorModel
    @Environment(\.dismiss) var dismiss
    @State private var importing = false
    @State private var preview: AVAudioPlayer?
    @State private var playing: String?
    @State private var tab = Shot.name == "sounds" ? 1 : 0
    @State private var cat = "ترند"
    @State private var q = ""

    var body: some View {
        VStack(spacing: 0) {
            SheetHead(title: "الأصوات", sub: "\(SoundLib.music.count) موسيقى و\(SoundLib.sfx.count) مؤثّر — كلّها بلا حقوق").padding(.horizontal, 18).padding(.top, 18)
            Picker("", selection: $tab) { Text("موسيقى").tag(0); Text("مؤثّرات").tag(1); Text("من جهازك").tag(2) }
                .pickerStyle(.segmented).padding(.horizontal, 18).padding(.vertical, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    switch tab {
                    case 0:
                        ForEach(SoundLib.music) { s in rowView(s, music: true) }
                    case 1:
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundStyle(RT.tx3)
                            TextField("دوّر: بطّة، ضربة، تصفيق…", text: $q)
                        }.font(rnd(15)).padding(11).card(RT.s2, 12)
                        if q.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) { ForEach(SoundLib.sfxCats, id: \.self) { c in Pill(text: c, on: cat == c) { cat = c } } }
                            }
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            ForEach(sfxList) { s in sfxCell(s) }
                        }
                    default:
                        Button { importing = true } label: {
                            Label("ملفّ صوت من جهازك", systemImage: "folder").font(rnd(15, .bold)).frame(maxWidth: .infinity).padding(.vertical, 13).background(RT.s2, in: RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain)
                        Text("الصوت ينضاف من بداية الفيديو وتگدر تحرّكه وتقصّه بالخطّ الزمني.").font(rnd(12)).foregroundStyle(RT.tx3)
                    }
                }.padding(.horizontal, 18).padding(.bottom, 24)
            }
        }
        .background(RT.s1)
        .onDisappear { preview?.stop() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { r in
            guard case .success(let u) = r else { return }
            let ok = u.startAccessingSecurityScopedResource()
            defer { if ok { u.stopAccessingSecurityScopedResource() } }
            guard let name = try? Files.adopt(u, into: m.project.id) else { Haptic.bad(); return }
            Task {
                let d = await Engine.duration(Files.url(m.project.id, name))
                var c = Clip(kind: .audio); c.file = name; c.srcLength = d
                c.duration = min(d, max(1, m.project.duration)); c.label = u.deletingPathExtension().lastPathComponent
                c.fadeOut = 1
                m.add(c, to: .audio, at: 0)
                dismiss()
            }
        }
    }

    var sfxList: [Sound] {
        let s = q.trimmingCharacters(in: .whitespaces)
        if !s.isEmpty { return SoundLib.sfx.filter { $0.name.contains(s) || $0.cat.contains(s) } }
        return SoundLib.sfx.filter { $0.cat == cat }
    }

    func rowView(_ s: Sound, music: Bool) -> some View {
        HStack(spacing: 12) {
            Button { listen(s) } label: {
                Image(systemName: playing == s.id ? "stop.fill" : "play.fill").frame(width: 42, height: 42).background(playing == s.id ? RT.pom : RT.s3, in: Circle())
            }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(s.name).font(rnd(16, .bold))
                Text(s.bpm > 0 ? "\(Int(s.bpm)) نبضة/دقيقة · تتكرّر بلا قطع" : s.cat).font(rnd(11)).foregroundStyle(RT.tx3)
            }
            Spacer()
            Button("ضيف") { addMusic(s) }.font(rnd(14, .bold)).buttonStyle(.borderedProminent)
        }.padding(12).card(RT.s2, 14)
    }

    func sfxCell(_ s: Sound) -> some View {
        HStack(spacing: 8) {
            Button { listen(s) } label: {
                Image(systemName: playing == s.id ? "stop.fill" : "play.fill").font(.system(size: 12, weight: .bold)).frame(width: 32, height: 32).background(playing == s.id ? RT.pom : RT.s3, in: Circle())
            }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.name).font(rnd(13, .bold)).lineLimit(1)
                Text(String(format: "%.1fث", s.len)).font(rnd(10)).foregroundStyle(RT.tx3)
            }
            Spacer(minLength: 0)
            Button { addSfx(s) } label: { Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).frame(width: 30, height: 30).background(RT.pom.opacity(0.25), in: Circle()).foregroundStyle(RT.pom) }.buttonStyle(.plain)
        }.padding(8).card(RT.s2, 12)
    }

    func listen(_ s: Sound) {
        preview?.stop()
        if playing == s.id { playing = nil; return }
        guard let u = Bundle.main.url(forResource: s.id, withExtension: "m4a"), let pl = try? AVAudioPlayer(contentsOf: u) else { return }
        preview = pl; playing = s.id; pl.play()
    }
    func addMusic(_ s: Sound) {
        Haptic.ok(); preview?.stop()
        m.change { q in
            for i in q.tracks.indices where q.tracks[i].kind == .audio { q.tracks[i].clips.removeAll { $0.file.hasPrefix("mood:") || $0.file.hasPrefix("lib:m_") } }
            q.tracks.removeAll { $0.kind == .audio && $0.clips.isEmpty }
            var c = Clip(kind: .audio); c.file = s.file; c.label = "موسيقى · " + s.name
            c.duration = max(1, q.duration); c.srcLength = 600; c.volume = 0.7; c.fadeOut = 1.2
            _ = Edit.add(&q, c, to: .audio, at: 0)
        }
        dismiss()
    }
    func addSfx(_ s: Sound) {
        Haptic.ok(); preview?.stop()
        var c = Clip(kind: .audio); c.file = s.file; c.label = s.name
        c.duration = max(0.15, min(s.len, max(0.15, m.project.duration - m.time))); c.srcLength = s.len; c.volume = 0.9
        m.add(c, to: .audio, at: m.time)
        dismiss()
    }
}

// ═══ الترجمة التلقائيّة (كلام الفيديو ← سطور) ═══
struct CaptionSheet: View {
    @ObservedObject var m: EditorModel
    @Environment(\.dismiss) var dismiss
    @State private var lang: Lang? = nil
    @State private var preset = 0
    @State private var status = ""
    @State private var running = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHead(title: "ترجمة تلقائيّة", sub: "نسمع كلام الفيديو ونكتبه سطور متزامنة كلمة بكلمة")
                row("لغة الكلام") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { Pill(text: "تلقائي", on: lang == nil) { lang = nil }; ForEach(Lang.allCases) { l in Pill(text: l.arName, on: lang == l) { lang = l } } }
                    }
                }
                row("الستايل") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(Captions.presets.enumerated()), id: \.offset) { i, pr in
                                Button { preset = i } label: {
                                    VStack(spacing: 8) {
                                        Text("هلا بيكم").font(.system(size: 17, weight: .heavy)).modifier(LookPreview(look: pr.1.look, accent: RT.hex(pr.1.accent)))
                                            .frame(width: 104, height: 56).background(LinearGradient(colors: [RT.s3, .black], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(preset == i ? RT.pom : .clear, lineWidth: 2))
                                        Text(pr.0).font(rnd(11, .bold)).foregroundStyle(RT.tx2)
                                    }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                if !status.isEmpty { HStack { if running { ProgressView() }; Text(status).font(rnd(13, .semibold)).foregroundStyle(RT.tx2) } }
                Button { Task { await run() } } label: {
                    HStack { Spacer(); Image(systemName: "waveform"); Text(running ? "دا أسمع…" : "اكتب الترجمة").font(rnd(16, .heavy)); Spacer() }
                        .padding(.vertical, 14).background(running ? RT.s3 : RT.pom, in: RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(Press()).foregroundStyle(.white).disabled(running)
                Text("بعدها تگدر تترجمها لأيّ لغة من «ترجم النصوص».").font(rnd(12)).foregroundStyle(RT.tx3)
            }.padding(18)
        }.background(RT.s1)
    }
    func run() async {
        guard !Shot.on else { return }
        running = true; defer { running = false }
        do {
            status = "أطلّع صوت الفيديو…"
            let u = try await Engine.audioOnly(m.project)
            let data = try Data(contentsOf: u)
            status = "دا أسمع الكلام…"
            var res: (String, [Clip.Word])
            do { let r = try await ProApi.words(audio: data, lang: lang); res = (r.lang, r.words) }
            catch { status = "السيرفر ما وصل — أسمع على الموبايل…"; res = try await LocalEar.words(u, lang: lang) }
            let lines = Captions.lines(res.1)
            guard !lines.isEmpty else { throw LocalEar.Empty() }
            let clips = Captions.clips(lines, style: Captions.presets[preset].1)
            m.change { q in
                q.tracks.removeAll { $0.kind == .captions }
                q.tracks.insert(Track(kind: .captions, clips: clips), at: 0)
                q.lang = res.0
            }
            Haptic.ok(); dismiss()
        } catch {
            Haptic.bad(); status = error.localizedDescription
        }
    }
}

// ═══ ترجمة كلّ النصوص لأيّ لغة ═══
struct TranslateSheet: View {
    @ObservedObject var m: EditorModel
    @Environment(\.dismiss) var dismiss
    @State private var to: Lang = .en
    @State private var both = false
    @State private var status = ""
    @State private var running = false
    static let sceneKeys = ["title", "meta", "badge", "cta", "sub", "names", "quote", "points", "date", "time", "league", "l1", "l2", "player"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHead(title: "ترجم النصوص", sub: "كلّ النصوص والترجمة ونصوص القالب تتحوّل للغة اللي تختارها")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(Lang.allCases) { l in
                        Button { Haptic.tap(); to = l } label: {
                            VStack(spacing: 2) { Text(l.name).font(rnd(14, .bold)); Text(l.arName).font(rnd(10)).foregroundStyle(RT.tx3) }
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .background(to == l ? RT.pom.opacity(0.3) : RT.s2, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(to == l ? RT.pom : .clear, lineWidth: 2))
                        }.buttonStyle(.plain).foregroundStyle(.white)
                    }
                }
                Toggle("خلّي الترجمة الأصليّة وزيد الجديدة تحتها (لغتين)", isOn: $both).font(rnd(14, .semibold)).tint(RT.pom)
                if !status.isEmpty { HStack { if running { ProgressView() }; Text(status).font(rnd(13)).foregroundStyle(RT.tx2) } }
                Button { Task { await run() } } label: {
                    HStack { Spacer(); Image(systemName: "globe"); Text("ترجم").font(rnd(16, .heavy)); Spacer() }
                        .padding(.vertical, 14).background(running ? RT.s3 : RT.pom, in: RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(Press()).foregroundStyle(.white).disabled(running)
            }.padding(18)
        }.background(RT.s1)
    }

    func run() async {
        running = true; defer { running = false }
        let p = m.project
        // نجمع: (مسار، مقطع، مفتاح) — مفتاح فارغ = نصّ المقطع
        var refs: [(UUID, String)] = [], lines: [String] = []
        for t in p.tracks {
            for c in t.clips {
                if c.kind == .text, !c.text.isEmpty { refs.append((c.id, "")); lines.append(c.text) }
                if c.kind == .scene, !both {
                    for k in Self.sceneKeys { if let v = c.params[k], !v.isEmpty, !refs.contains(where: { $0.1 == k }) { refs.append((c.id, k)); lines.append(v) } }
                }
            }
        }
        guard !lines.isEmpty else { status = "ماكو نصوص بالمشروع"; return }
        status = "دا أترجم \(lines.count) سطر…"
        var out: [String] = []
        do { out = try await ProApi.translate(lines, from: p.lang, to: to) }
        catch { out = (try? await Gtx.lines(lines, from: p.lang, to: to)) ?? [] }
        guard out.count == lines.count else { Haptic.bad(); status = "الترجمة ما اشتغلت — تأكّد من النت"; return }
        var map: [UUID: String] = [:], params: [String: String] = [:]
        for (i, r) in refs.enumerated() { if r.1.isEmpty { map[r.0] = out[i] } else { params[r.1] = out[i] } }
        let dst = to
        m.change { q in
            if both {
                var extra: [Track] = []
                for t in q.tracks where t.kind == .captions {
                    var nt = Track(kind: .captions)
                    nt.clips = t.clips.compactMap { c in
                        guard let tr = map[c.id] else { return nil }
                        var n = c; n.id = UUID(); n.text = tr; n.label = tr
                        n.style.size *= 0.72; n.style.wordByWord = false; n.style.look = .shadow
                        n.place.y = min(0.95, c.place.y + 0.075)
                        n.words = Captions.spread(tr, s: 0, e: c.duration)
                        return n
                    }
                    extra.append(nt)
                }
                q.tracks.insert(contentsOf: extra, at: 0)
            } else {
                for ti in q.tracks.indices {
                    for ci in q.tracks[ti].clips.indices {
                        let c = q.tracks[ti].clips[ci]
                        if let tr = map[c.id] {
                            q.tracks[ti].clips[ci].text = tr; q.tracks[ti].clips[ci].label = tr
                            if !c.words.isEmpty { q.tracks[ti].clips[ci].words = Captions.spread(tr, s: 0, e: c.duration) }
                        }
                        if c.kind == .scene { for (k, v) in params { q.tracks[ti].clips[ci].params[k] = v } }
                    }
                }
                q.lang = dst.rawValue
            }
        }
        Haptic.ok(); dismiss()
    }
}

// ═══ التصدير ═══
struct ExportSheet: View {
    @ObservedObject var m: EditorModel
    @Environment(\.dismiss) var dismiss
    @State private var quality: Engine.Quality = .hd1080
    @State private var progress: Double = Shot.on ? 0.62 : 0
    @State private var running = Shot.on
    @State private var out: URL?
    @State private var saved: String?
    @State private var error: String?
    @State private var srt: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SheetHead(title: out == nil ? "تصدير الفيديو" : "جاهز ✨", sub: "\(m.project.ratio.name) · \(Edit.clock(m.project.duration, tenths: false))")
            if out == nil {
                if !running {
                    ForEach(Engine.Quality.allCases) { q in
                        Button { quality = q } label: {
                            HStack { Image(systemName: quality == q ? "largecircle.fill.circle" : "circle").foregroundStyle(RT.pom); Text(q.name).font(rnd(15, .semibold)); Spacer() }
                                .padding(12).card(RT.s2, 12)
                        }.buttonStyle(.plain)
                    }
                    Button { Task { await run() } } label: {
                        HStack { Spacer(); Image(systemName: "square.and.arrow.up"); Text("صدّر").font(rnd(16, .heavy)); Spacer() }
                            .padding(.vertical, 14).background(RT.pom, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(Press()).foregroundStyle(.white)
                    Button("إلغاء") { dismiss() }.frame(maxWidth: .infinity).foregroundStyle(RT.tx2)
                } else {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle().stroke(RT.s3, lineWidth: 10)
                            Circle().trim(from: 0, to: progress).stroke(RT.pom, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                            Text("\(Int(progress * 100))٪").font(rnd(28, .heavy))
                        }.frame(width: 130, height: 130)
                        Text("دا أطبخ الفيديو… خلّي التطبيق مفتوح").font(rnd(13)).foregroundStyle(RT.tx2)
                    }.frame(maxWidth: .infinity)
                }
                if let error { Text(error).font(rnd(13, .semibold)).foregroundStyle(.red) }
            } else if let out {
                VStack(spacing: 10) {
                    Button { Task { saved = await Engine.saveToPhotos(out); if saved == nil { error = "اسمح بالوصول للألبوم من الإعدادات" } else { Haptic.ok() } } } label: {
                        big(saved == nil ? "احفظ بالألبوم" : "انحفظ بالألبوم ✓", "photo.on.rectangle", RT.s2)
                    }
                    Button { Task { await instagram(out) } } label: { big("انشر بإنستغرام", "camera", RT.pom) }
                    ShareLink(item: out) { big("مشاركة", "square.and.arrow.up", RT.s2) }
                    if let srt { ShareLink(item: srt) { big("ملفّ الترجمة SRT", "captions.bubble", RT.s2) } }
                    if let error { Text(error).font(rnd(12)).foregroundStyle(.red) }
                    Button("تمّ") { dismiss() }.font(rnd(15, .bold)).padding(.top, 4)
                }.buttonStyle(Press()).foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(18).background(RT.s1)
    }

    func big(_ t: String, _ i: String, _ bg: Color) -> some View {
        HStack { Image(systemName: i); Text(t).font(rnd(15, .bold)); Spacer() }.padding(14).background(bg, in: RoundedRectangle(cornerRadius: 14))
    }

    func run() async {
        running = true; error = nil
        m.player.pause(); m.playing = false
        do {
            out = try await Engine.export(m.project, quality: quality) { v in progress = v }
            Haptic.ok()
            let caps = m.project.tracks.filter { $0.kind == .captions }.first?.clips ?? []
            if !caps.isEmpty {
                let lines = caps.map { Captions.Line(s: $0.start, e: $0.end, text: $0.text, words: []) }
                let u = FileManager.default.temporaryDirectory.appendingPathComponent("dawwirli-captions.srt")
                try? Captions.srt(lines).write(to: u, atomically: true, encoding: .utf8)
                srt = u
            }
        } catch { self.error = error.localizedDescription; Haptic.bad() }
        running = false
    }

    func instagram(_ u: URL) async {
        if saved == nil { saved = await Engine.saveToPhotos(u) }
        guard let id = saved, !id.isEmpty, let ig = URL(string: "instagram://library?LocalIdentifier=" + (id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id)) else {
            error = "احفظه بالألبوم أوّلًا"; return
        }
        let ok = await UIApplication.shared.open(ig)
        if !ok { error = "إنستغرام مو منصّب — انحفظ الفيديو بالألبوم وتگدر تنشره من هناك" }
    }
}

// ═══ أوراق صغيرة ═══
struct SpeedSheet: View {
    @ObservedObject var m: EditorModel
    @State private var v: Double = 1
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SheetHead(title: "السرعة", sub: String(format: "%.2g×", v))
            Slider(value: $v, in: 0.25...4, step: 0.05, onEditingChanged: { e in if !e { apply() } })
            HStack { ForEach([0.5, 1, 1.5, 2, 3], id: \.self) { s in Pill(text: String(format: "%g×", s), on: abs(v - s) < 0.01) { v = s; apply() } } }
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1).onAppear { v = m.selectedClip?.speed ?? 1 }
    }
    func apply() { guard let id = m.selected else { return }; m.change { Edit.setSpeed(&$0, id, v) }; m.invalidateThumb(id) }
}

struct SoundSheet: View {
    @ObservedObject var m: EditorModel
    var c: Clip { m.selectedClip ?? Clip(kind: .audio) }
    func set(_ f: @escaping (inout Clip) -> Void) { if let id = m.selected { m.live({ q in if let (ti, ci) = Edit.locate(q, id) { f(&q.tracks[ti].clips[ci]) } }) } }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "الصوت")
            Toggle("كتم", isOn: Binding(get: { c.muted }, set: { v in set { $0.muted = v } })).tint(RT.pom).font(rnd(15, .semibold))
            row("مستوى الصوت \(Int(c.volume * 100))٪") { Slider(value: Binding(get: { c.volume }, set: { v in set { $0.volume = v } }), in: 0...2) }
            row("ظهور تدريجيّ \(String(format: "%.1f", c.fadeIn))ث") { Slider(value: Binding(get: { c.fadeIn }, set: { v in set { $0.fadeIn = v } }), in: 0...min(5, c.duration / 2)) }
            row("اختفاء تدريجيّ \(String(format: "%.1f", c.fadeOut))ث") { Slider(value: Binding(get: { c.fadeOut }, set: { v in set { $0.fadeOut = v } }), in: 0...min(5, c.duration / 2)) }
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1)
        .onAppear { m.checkpoint() }.onDisappear { m.commit() }
    }
}

struct FilterSheet: View {
    @ObservedObject var m: EditorModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "فلتر الصورة")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Filter.allCases) { f in
                        let on = m.selectedClip?.filter == f
                        VStack(spacing: 6) {
                            thumb(f).frame(width: 66, height: 88).clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? RT.pom : .clear, lineWidth: 3))
                            Text(f.name).font(rnd(11, .bold)).foregroundStyle(on ? .white : RT.tx3)
                        }.onTapGesture { Haptic.tap(); if let id = m.selected { m.update(id) { $0.filter = f } } }
                    }
                }
            }
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1)
    }
    @ViewBuilder func thumb(_ f: Filter) -> some View {
        if let c = m.selectedClip, let i = m.assets.filtered(c.file, f) { Image(decorative: i, scale: 1).resizable().scaledToFill() } else { RT.s3 }
    }
}

struct TransitionSheet: View {
    @ObservedObject var m: EditorModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "الانتقال للمقطع اللي بعده")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Transition.allCases) { t in
                    Pill(text: t.name, on: m.selectedClip?.transition == t) { if let id = m.selected { m.update(id) { $0.transition = t } } }
                }
            }
            Button("طبّق على كلّ المقاطع") {
                guard let t = m.selectedClip?.transition else { return }
                Haptic.ok()
                m.change { q in let mi = q.mainIndex; for i in q.tracks[mi].clips.indices.dropLast() { q.tracks[mi].clips[i].transition = t } }
            }.font(rnd(14, .bold))
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1)
    }
}

struct RatioSheet: View {
    @ObservedObject var m: EditorModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "المقاس")
            ForEach(Ratio.allCases) { r in
                Button { Haptic.tap(); m.change { $0.ratio = r } } label: {
                    HStack { Text(r.name).font(rnd(15, .bold)); Text(r.use).font(rnd(12)).foregroundStyle(RT.tx3); Spacer(); if m.project.ratio == r { Image(systemName: "checkmark").foregroundStyle(RT.pom) } }
                }.buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1)
    }
}

struct BackgroundSheet: View {
    @ObservedObject var m: EditorModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHead(title: "لون الخلفيّة", sub: "يبيّن وين ماكو فيديو أو صورة")
            Swatches(value: m.project.background) { v in m.change { $0.background = v } }
            Spacer(minLength: 0)
        }.padding(18).background(RT.s1)
    }
}

/// حقول مشهد القالب (تتغيّر بكلّ مشاهد القالب سوا)
struct SceneSheet: View {
    @ObservedObject var m: EditorModel
    var c: Clip? { m.selectedClip }
    var fields: [TemplateField] {
        if let t = Templates.byId(m.project.template) { return t.fields.filter { if case .text = $0.kind { return true }; if case .number = $0.kind { return true }; return false } }
        return (c?.params.keys.sorted() ?? []).filter { $0 != "site" }.map { TemplateField(id: $0, label: $0, kind: .text) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SheetHead(title: c?.label ?? "المشهد", sub: "النصوص تتغيّر بكلّ مشاهد القالب")
                ForEach(fields) { f in
                    row(f.label) {
                        TextField(f.label, text: Binding(get: { c?.params[f.id] ?? "" }, set: { v in
                            m.liveOverlay { q in for ti in q.tracks.indices { for ci in q.tracks[ti].clips.indices where q.tracks[ti].clips[ci].kind == .scene { q.tracks[ti].clips[ci].params[f.id] = v } } }
                        }), axis: .vertical).lineLimit(1...6).font(rnd(15)).padding(10).card(RT.s2, 10)
                    }
                }
                if let c {
                    row("طول المشهد \(String(format: "%.1f", c.duration))ث") {
                        Stepper("", onIncrement: { m.change { Edit.trimEnd(&$0, c.id, to: c.end + 0.5) } }, onDecrement: { m.change { Edit.trimEnd(&$0, c.id, to: c.end - 0.5) } }).labelsHidden()
                    }
                }
            }.padding(18)
        }
        .background(RT.s1)
        .onAppear { m.checkpoint() }.onDisappear { m.commit() }
    }
}
