import SwiftUI
import PhotosUI

// ═══ تعبئة القالب: الحقول + البوسترات (من مكتبة دورلي أو الألبوم) ═══
struct FillView: View {
    let template: Template
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var values: [String: String] = [:]
    @State private var images: [String: [String]] = [:]
    @State private var ratio: Ratio = .r9x16
    @State private var draft = UUID()
    @State private var libFor: TemplateField?
    @State private var photoFor: TemplateField?
    @State private var picks: [PhotosPickerItem] = []
    @State private var busy: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    head
                    ratioRow
                    ForEach(template.fields) { f in field(f) }
                    Button { make() } label: {
                        HStack { Spacer(); Image(systemName: "wand.and.stars"); Text("سوّي الفيديو").font(rnd(17, .heavy)); Spacer() }
                            .padding(.vertical, 15).background(RT.pom, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }.buttonStyle(Press()).foregroundStyle(.white).padding(.top, 6)
                    Text("تگدر تعدّل كلّ شي بعدين بالمحرّر: النصوص، الوقت، الموسيقى، وتضيف مقاطع من الأفلام.")
                        .font(rnd(12)).foregroundStyle(RT.tx3)
                }.padding(18)
            }
            .background(RT.bg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { cleanup(); dismiss() } } }
            .navigationTitle(template.name).navigationBarTitleDisplayMode(.inline)
            .overlay { if let busy { ProgressView(busy).padding(20).background(RT.s2, in: RoundedRectangle(cornerRadius: 14)) } }
        }
        .onAppear {
            ratio = template.ratio
            for f in template.fields where values[f.id] == nil { values[f.id] = f.value }
            if Shot.on { values["title"] = "ظلّ المدينة"; values["meta"] = "فيلم · أكشن · 2026" }
        }
        .sheet(item: $libFor) { f in
            LibraryView(mode: .poster) { item in Task { await addPoster(item, to: f) } }
                .environment(\.layoutDirection, .rightToLeft)
        }
        .photosPicker(isPresented: Binding(get: { photoFor != nil }, set: { if !$0 && picks.isEmpty { photoFor = nil } }),
                      selection: $picks, maxSelectionCount: photoFor.map { limit($0) } ?? 1, matching: .images)
        .onChange(of: picks) { items in
            guard let f = photoFor, !items.isEmpty else { return }
            Task {
                var names: [String] = []
                for it in items {
                    if let d = try? await it.loadTransferable(type: Data.self), let ui = UIImage(data: d), let n = Files.save(ui, into: draft) { names.append(n) }
                }
                set(f, names, append: limit(f) > 1)
                picks = []; photoFor = nil
            }
        }
    }

    var head: some View {
        HStack(spacing: 14) {
            TemplateCard(t: template).scaleEffect(0.62).frame(width: 82, height: 150)
            VStack(alignment: .leading, spacing: 6) {
                Text(template.name).font(rnd(22, .heavy))
                Text(template.note).font(rnd(13)).foregroundStyle(RT.tx2)
                Text("\(template.scenes.count) مشاهد · \(Edit.clock(template.duration, tenths: false)) · موسيقى \(template.mood.name)").font(rnd(12, .semibold)).foregroundStyle(RT.tx3)
            }
        }
    }

    var ratioRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("المقاس").font(rnd(13, .bold)).foregroundStyle(RT.tx2)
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

    func limit(_ f: TemplateField) -> Int {
        if case .posters(let n) = f.kind { return n }
        return 1
    }

    @ViewBuilder func field(_ f: TemplateField) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(f.label).font(rnd(13, .bold)).foregroundStyle(RT.tx2)
            switch f.kind {
            case .text:
                let multi = ["names", "points", "quote"].contains(f.id)
                TextField(multi ? "سطر لكلّ عنصر" : f.label, text: bind(f), axis: .vertical)
                    .lineLimit(multi ? 3...7 : 1...3).font(rnd(16)).padding(12).card(RT.s2, 12)
            case .number:
                TextField("0", text: bind(f)).keyboardType(.decimalPad).font(rnd(16)).padding(12).card(RT.s2, 12)
            case .choice(let opts):
                Picker(f.label, selection: bind(f)) { ForEach(opts, id: \.self) { Text($0).tag($0) } }.pickerStyle(.segmented)
            case .poster, .posters:
                posterSlots(f)
            }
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
                            Button { images[f.id]?.remove(at: i) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white, .black.opacity(0.6)) }.padding(3)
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
    }

    func addPoster(_ item: DW.Item, to f: TemplateField) async {
        busy = "أجيب البوستر…"
        defer { busy = nil }
        guard let u = DW.img(item.poster, "w780"), let (d, _) = try? await DW.session.data(from: u), let ui = UIImage(data: d), let n = Files.save(ui, into: draft) else { Haptic.bad(); return }
        set(f, [n], append: limit(f) > 1)
        if (values["title"] ?? "").isEmpty, template.fields.contains(where: { $0.id == "title" }), limit(f) == 1 { values["title"] = item.title }
        if (values["meta"] ?? "").isEmpty || values["meta"] == template.fields.first(where: { $0.id == "meta" })?.value, template.fields.contains(where: { $0.id == "meta" }) { values["meta"] = item.meta }
        if (values["rating"] ?? "").isEmpty, item.rating > 0, template.fields.contains(where: { $0.id == "rating" }) { values["rating"] = String(format: "%.1f", item.rating) }
        if template.id == "top5", item.title.count > 0 {
            var names = (values["names"] ?? "").split(separator: "\n").map(String.init)
            if names.count < 5 { names.append(item.title); values["names"] = names.joined(separator: "\n") }
        }
        Haptic.ok()
    }

    func make() {
        Haptic.thud()
        var p = Templates.project(template, values: values, images: images, ratio: ratio)
        p.id = draft
        if let first = template.fields.compactMap({ images[$0.id]?.first }).first { p.cover = first }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.create(p) }
    }

    func cleanup() { if store.project(draft) == nil { try? FileManager.default.removeItem(at: Files.dir(draft)) } }
}
