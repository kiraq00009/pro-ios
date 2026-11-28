import SwiftUI
import PhotosUI

// ═══ الرئيسيّة: ترند + القوالب + ريل من دورلي + مشاريعي ═══
struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var tab = Shot.name == "projects" ? 3 : Shot.name == "templates" ? 1 : Shot.name == "dw" ? 2 : 0
    @State private var cat: Template.Cat? = nil
    @State private var filling: Template?
    @State private var blank = false
    @State private var reelLib = false
    @State private var renaming: Project?
    @State private var newName = ""
    @Namespace private var tabNS

    let tabs = [("ترند", "flame.fill"), ("القوالب", "square.grid.2x2.fill"), ("من دورلي", "scissors"), ("مشاريعي", "film.stack")]

    var body: some View {
        ZStack {
            RT.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                tabBar
                Group {
                    switch tab {
                    case 0: trend
                    case 1: gallery
                    case 2: fromDW
                    default: projectsGrid
                    }
                }.frame(maxHeight: .infinity)
            }
        }
        .fullScreenCover(item: Binding(get: { store.open.flatMap { store.project($0) } }, set: { if $0 == nil { store.open = nil } })) { p in
            EditorView(project: p).environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(item: $filling) { t in
            FillView(template: t).environmentObject(store).environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(isPresented: $reelLib) {
            LibraryView(mode: .reel({ p in DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.create(p) } })) { _ in }
                .environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear {
            guard Shot.on else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if Shot.name == "fill" { filling = Templates.byId("duck-count") }
                if Shot.name == "fill2" { filling = Templates.byId("new-movie") }
                if Shot.isAny("editor", "text", "captions", "export", "tools", "sounds", "render") { store.open = store.projects.first?.id }
            }
        }
        .sheet(isPresented: $blank) { BlankSheet().environmentObject(store).presentationDetents([.medium]) }
        .alert("اسم المشروع", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("الاسم", text: $newName)
            Button("حفظ") { if let r = renaming { store.rename(r.id, newName) }; renaming = nil }
            Button("إلغاء", role: .cancel) { renaming = nil }
        }
    }

    var header: some View {
        HStack(spacing: 12) {
            LogoMark().frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("ريلز دورلي").font(.custom("DWLalezar", size: 25))
                Text("قوالب ترند ومونتاج احترافي").font(rnd(12, .medium)).foregroundStyle(RT.tx3)
            }
            Spacer()
            Button { Haptic.tap(); blank = true } label: {
                Label("مشروع فارغ", systemImage: "plus").font(rnd(13, .bold))
                    .padding(.horizontal, 13).padding(.vertical, 9)
                    .background(RT.pom, in: Capsule())
            }.buttonStyle(Press()).foregroundStyle(.white)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 10)
    }

    var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { i, t in
                Button { Haptic.tap(); withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) { tab = i } } label: {
                    HStack(spacing: 5) {
                        Image(systemName: t.1).font(.system(size: 11, weight: .bold))
                        Text(t.0).font(rnd(13, .heavy)).lineLimit(1).fixedSize()
                    }
                    .padding(.vertical, 9).frame(maxWidth: .infinity)
                    .foregroundStyle(tab == i ? RT.pomDeep : RT.tx2)
                    .background { if tab == i { Capsule().fill(RT.ivory).matchedGeometryEffect(id: "tab", in: tabNS) } }
                }.buttonStyle(.plain)
            }
        }
        .padding(4).background(RT.s1, in: Capsule())
        .padding(.horizontal, 14).padding(.bottom, 10)
    }

    // ── ترند ──
    var trend: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("الرائج هسّه").font(.custom("DWLalezar", size: 28))
                    Text("قوالب على ترندات إنستغرام وتيك توك — تعبّي وتطلع بثواني ويّا أصواتها").font(rnd(12)).foregroundStyle(RT.tx3)
                }.padding(.horizontal, 16)
                // البطّة بالواجهة: أكبر بطاقة
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(Templates.trends.filter(\.hot)) { t in
                            Button { Haptic.tap(); filling = t } label: { TemplateTile(t: t, width: 210) }.buttonStyle(Press())
                        }
                    }.padding(.horizontal, 16)
                }
                reelBanner.padding(.horizontal, 16)
                Text("كلّ الترندات").font(rnd(18, .heavy)).padding(.horizontal, 16)
                grid(Templates.trends.filter { !$0.hot })
                Spacer(minLength: 30)
            }.padding(.top, 4)
        }
    }

    func grid(_ list: [Template]) -> some View {
        let w = (UIScreen.main.bounds.width - 16 * 2 - 12) / 2
        return LazyVGrid(columns: [GridItem(.fixed(w), spacing: 12), GridItem(.fixed(w), spacing: 12)], spacing: 18) {
            ForEach(list) { t in
                Button { Haptic.tap(); filling = t } label: { TemplateTile(t: t, width: w) }.buttonStyle(Press())
            }
        }.padding(.horizontal, 16)
    }

    var reelBanner: some View {
        Button { Haptic.tap(); reelLib = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [RT.pom, RT.pomDeep], startPoint: .top, endPoint: .bottom))
                    Image(systemName: "scissors").font(.system(size: 24, weight: .heavy))
                }.frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text("ريل من أي فيلم أو مسلسل").font(rnd(16, .heavy))
                    Text("اختار العمل، اقطع المشهد، ويطلع ريل عمودي جاهز للنشر").font(rnd(12)).foregroundStyle(RT.tx2).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.left").foregroundStyle(RT.tx3)
            }
            .padding(12).background(RT.s1, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(RT.pom.opacity(0.35)))
        }.buttonStyle(Press()).foregroundStyle(.white)
    }

    // ── القوالب ──
    var gallery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("الكلّ", cat == nil) { cat = nil }
                        ForEach(Template.Cat.allCases) { c in chip(c.name, cat == c) { cat = c } }
                    }.padding(.horizontal, 16)
                }
                if let cat {
                    grid(Templates.all.filter { $0.cat == cat })
                } else {
                    ForEach(Template.Cat.allCases) { c in
                        let list = Templates.all.filter { $0.cat == c }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(c.name).font(rnd(18, .heavy))
                                Text("\(list.count)").font(rnd(12, .bold)).foregroundStyle(RT.tx3)
                                Spacer()
                                Button("الكلّ") { withAnimation { self.cat = c } }.font(rnd(13, .bold)).foregroundStyle(RT.pom)
                            }.padding(.horizontal, 16)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(list) { t in
                                        Button { Haptic.tap(); filling = t } label: { TemplateTile(t: t, width: 150) }.buttonStyle(Press())
                                    }
                                }.padding(.horizontal, 16)
                            }
                        }
                    }
                }
                Spacer(minLength: 30)
            }.padding(.top, 4)
        }
    }

    func chip(_ s: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); withAnimation(.easeOut(duration: 0.2)) { a() } } label: {
            Text(s).font(rnd(13, .bold)).padding(.horizontal, 14).padding(.vertical, 8)
                .background(on ? RT.ivory : RT.s2, in: Capsule())
                .foregroundStyle(on ? RT.pomDeep : RT.tx2)
        }.buttonStyle(.plain)
    }

    // ── من دورلي ──
    var fromDW: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ريل من مكتبة دورلي").font(.custom("DWLalezar", size: 28))
                    Text("آلاف الأفلام والمسلسلات: تختار مشهد، نقطعه، ونحوّله لريل عمودي بعنوان وموسيقى — وبعدين تعدّله وتنشره.").font(rnd(13)).foregroundStyle(RT.tx2)
                }
                HStack(spacing: 10) {
                    step("1", "اختار العمل", "film")
                    step("2", "اقطع المشهد", "scissors")
                    step("3", "انشره", "paperplane.fill")
                }
                Button { Haptic.tap(); reelLib = true } label: {
                    HStack { Spacer(); Image(systemName: "magnifyingglass"); Text("تصفّح المكتبة").font(rnd(17, .heavy)); Spacer() }
                        .padding(.vertical, 15).background(RT.pom, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }.buttonStyle(Press()).foregroundStyle(.white)
                Text("قوالب تشتغل ويّا مقطعك").font(rnd(18, .heavy)).padding(.top, 6)
                Text("بعد ما تقطع المقطع تگدر تحطّه داخل هذي القوالب من خانة «الفيديو»").font(rnd(12)).foregroundStyle(RT.tx3)
            }.padding(.horizontal, 16)
            grid(Templates.all.filter(\.video)).padding(.top, 4)
            Spacer(minLength: 30)
        }
    }
    func step(_ n: String, _ s: String, _ icon: String) -> some View {
        VStack(spacing: 8) {
            ZStack { Circle().fill(RT.s2).frame(width: 46, height: 46); Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(RT.pom) }
            Text(s).font(rnd(12, .bold)).lineLimit(1)
        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(RT.s1, in: RoundedRectangle(cornerRadius: 16))
    }

    // ── المشاريع ──
    var projectsGrid: some View {
        Group {
            if store.projects.isEmpty {
                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "film.stack").font(.system(size: 46)).foregroundStyle(RT.tx3)
                    Text("ما عندك مشاريع بعد").font(rnd(18, .bold))
                    Text("اختار قالب ترند أو ابدي فيديو فارغ").font(rnd(14)).foregroundStyle(RT.tx3)
                    Button("شوف الترند") { tab = 0 }.font(rnd(15, .bold)).buttonStyle(.borderedProminent)
                    Spacer()
                }.frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                        ForEach(store.projects) { p in
                            Button { Haptic.tap(); store.open = p.id } label: { ProjectCard(p: p) }
                                .buttonStyle(Press())
                                .contextMenu {
                                    Button { newName = p.name; renaming = p } label: { Label("تغيير الاسم", systemImage: "pencil") }
                                    Button { store.duplicate(p.id) } label: { Label("نسخة", systemImage: "plus.square.on.square") }
                                    Button(role: .destructive) { store.remove(p.id) } label: { Label("حذف", systemImage: "trash") }
                                }
                        }
                    }.padding(16)
                }
            }
        }
    }
}

/// شعار دورلي (القطع الأربع) مرسوم بـ SwiftUI
struct LogoMark: View {
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / 48
            func poly(_ pts: [(CGFloat, CGFloat)]) -> Path { var p = Path(); p.addLines(pts.map { CGPoint(x: $0.0 * k, y: $0.1 * k) }); p.closeSubpath(); return p }
            ctx.fill(poly([(21, 5), (31, 5), (31, 14), (16, 14)]), with: .color(RT.hex(0xB8304B)))
            ctx.fill(poly([(31, 33), (40, 33), (40, 43), (5, 43), (11, 33)]), with: .linearGradient(Gradient(colors: [RT.hex(0xC93652), RT.hex(0x9C2441)]), startPoint: .zero, endPoint: CGPoint(x: 40 * k, y: 0)))
            ctx.fill(poly([(30, 5), (40, 5), (40, 43), (30, 43)]), with: .linearGradient(Gradient(colors: [RT.hex(0xFF8D9E), RT.pom, RT.hex(0xA22743)]), startPoint: CGPoint(x: 0, y: 5 * k), endPoint: CGPoint(x: 0, y: 43 * k)))
            ctx.fill(poly([(19, 16.5), (25.5, 23), (19, 29.5), (12.5, 23)]), with: .color(RT.ivory))
        }
    }
}

struct ProjectCard: View {
    let p: Project
    @State private var cover: UIImage?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RT.s2
                if let cover { Image(uiImage: cover).resizable().scaledToFill() }
                else if !p.template.isEmpty, !p.tracks.contains(where: { $0.clips.contains { $0.kind == .video } }) {
                    LiveScene(project: p, key: p.id.uuidString + String(p.updated.timeIntervalSince1970), still: min(p.duration * 0.5, 3))
                } else {
                    LinearGradient(colors: [RT.pomDeep, RT.s1], startPoint: .top, endPoint: .bottom)
                    LogoMark().frame(width: 46, height: 46).opacity(0.85)
                }
                VStack { Spacer(); HStack {
                    Text(p.ratio.name).font(rnd(10, .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(.black.opacity(0.5), in: Capsule())
                    Spacer()
                    Text(Edit.clock(p.duration, tenths: false)).font(rnd(10, .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(.black.opacity(0.5), in: Capsule())
                } }.padding(8)
            }
            .aspectRatio(0.72, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(p.name).font(rnd(14, .bold)).foregroundStyle(.white).lineLimit(1)
            Text(agoText(p.updated)).font(rnd(11)).foregroundStyle(RT.tx3)
        }
        .task(id: p.cover) { cover = p.cover.isEmpty ? Self.firstImage(p) : UIImage(contentsOfFile: Files.url(p.id, p.cover).path) }
    }
    static func firstImage(_ p: Project) -> UIImage? {
        for t in p.tracks { for c in t.clips {
            if let f = c.images.first ?? (c.kind == .image ? c.file : nil), let i = UIImage(contentsOfFile: Files.url(p.id, f).path) { return i }
        } }
        return nil
    }
}

/// مشروع فارغ: اختيار المقاس
struct BlankSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("فيديو فارغ").font(rnd(20, .heavy))
            Text("اختار المقاس وبعدين ضيف فيديوهات وصور ونصوص").font(rnd(13)).foregroundStyle(RT.tx3)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Ratio.allCases) { r in
                    Button {
                        Haptic.tap()
                        var p = Project(); p.ratio = r; p.name = "ريل جديد"
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.create(p) }
                    } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 4).stroke(RT.pom, lineWidth: 2)
                                .frame(width: 30 * CGFloat(min(1, r.size.w / r.size.h)), height: 30 * CGFloat(min(1, r.size.h / r.size.w)))
                                .frame(width: 32, height: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.name).font(rnd(15, .bold))
                                Text(r.use).font(rnd(11)).foregroundStyle(RT.tx3).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }.padding(12).card(RT.s2, 14)
                    }.buttonStyle(Press()).foregroundStyle(.white)
                }
            }
            Spacer()
        }.padding(20).background(RT.s1)
    }
}
