import SwiftUI
import PhotosUI

// ═══ الرئيسيّة: قوالب دورلي + مشاريعي ═══
struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var tab = Shot.name == "projects" ? 1 : 0
    @State private var cat: Template.Cat? = nil
    @State private var filling: Template?
    @State private var blank = false
    @State private var renaming: Project?
    @State private var newName = ""

    var body: some View {
        ZStack {
            RT.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Picker("", selection: $tab) { Text("القوالب").tag(0); Text("مشاريعي").tag(1) }
                    .pickerStyle(.segmented).padding(.horizontal, 16).padding(.bottom, 10)
                if tab == 0 { gallery } else { projectsGrid }
            }
        }
        .fullScreenCover(item: Binding(get: { store.open.flatMap { store.project($0) } }, set: { if $0 == nil { store.open = nil } })) { p in
            EditorView(project: p).environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(item: $filling) { t in
            FillView(template: t).environmentObject(store).environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear {
            guard Shot.on else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if Shot.name == "fill" { filling = Templates.byId("new-movie") }
                if Shot.isAny("editor", "text", "captions", "export", "tools") { store.open = store.projects.first?.id }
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
                Text("ريلز دورلي").font(rnd(22, .heavy))
                Text("قوالب ومونتاج لكلّ شي بدورلي").font(rnd(12, .medium)).foregroundStyle(RT.tx3)
            }
            Spacer()
            Button { Haptic.tap(); blank = true } label: {
                Label("فارغ", systemImage: "plus").font(rnd(14, .bold))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(RT.pom, in: Capsule())
            }.buttonStyle(Press()).foregroundStyle(.white)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
    }

    // ── القوالب ──
    var gallery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("الكلّ", cat == nil) { cat = nil }
                        ForEach(Template.Cat.allCases) { c in chip(c.name, cat == c) { cat = c } }
                    }.padding(.horizontal, 16)
                }
                ForEach(Template.Cat.allCases.filter { cat == nil || cat == $0 }) { c in
                    let list = Templates.all.filter { $0.cat == c }
                    VStack(alignment: .leading, spacing: 10) {
                        Text(c.name).font(rnd(17, .heavy)).padding(.horizontal, 16)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(list) { t in
                                    Button { Haptic.tap(); filling = t } label: { TemplateCard(t: t) }.buttonStyle(Press())
                                }
                            }.padding(.horizontal, 16)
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

    // ── المشاريع ──
    var projectsGrid: some View {
        Group {
            if store.projects.isEmpty {
                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "film.stack").font(.system(size: 46)).foregroundStyle(RT.tx3)
                    Text("ما عندك مشاريع بعد").font(rnd(18, .bold))
                    Text("اختار قالب أو ابدي فيديو فارغ").font(rnd(14)).foregroundStyle(RT.tx3)
                    Button("تصفّح القوالب") { tab = 0 }.font(rnd(15, .bold)).buttonStyle(.borderedProminent)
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

/// بطاقة قالب: معاينة مصغّرة بهويّة كلّ مشهد
struct TemplateCard: View {
    let t: Template
    @State private var glow = false
    var icon: String {
        switch t.id {
        case "new-movie": return "film"; case "new-series": return "tv"; case "new-episode": return "play.rectangle.on.rectangle"
        case "coming": return "calendar.badge.clock"; case "cinema-now": return "popcorn"; case "top5": return "list.number"
        case "daily": return "sparkles"; case "versus": return "arrow.left.arrow.right"; case "quote": return "quote.opening"
        case "rating": return "star.leadinghalf.filled"; case "insta-ad": return "megaphone"; case "plus": return "crown"
        case "update": return "iphone.gen3"; case "count": return "chart.bar.xaxis"; case "match": return "sportscourt"
        case "goal": return "soccerball"; case "story-tonight": return "moon.stars"; case "story-poll": return "questionmark.bubble"
        case "reel-hook": return "bolt"; case "logo-build", "logo-glitch": return "seal"; default: return "hand.wave"
        }
    }
    var tint: Color {
        switch t.cat {
        case .releases: return RT.pom; case .picks: return RT.gold; case .promo: return Color(red: 0.55, green: 0.4, blue: 1)
        case .sport: return Color(red: 0.2, green: 0.75, blue: 0.45); case .social: return RT.cyan; case .brand: return RT.ivory
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                LinearGradient(colors: [tint.opacity(0.55), RT.s1], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(tint.opacity(0.35)).frame(width: 110).blur(radius: 30).offset(x: glow ? 26 : -26, y: glow ? -40 : 30)
                VStack(spacing: 6) {
                    Image(systemName: icon).font(.system(size: 34, weight: .bold)).foregroundStyle(.white)
                        .shadow(color: tint, radius: 12)
                    // شريط المشاهد
                    HStack(spacing: 2) {
                        ForEach(Array(t.scenes.enumerated()), id: \.offset) { _, s in
                            RoundedRectangle(cornerRadius: 2).fill(.white.opacity(0.75)).frame(width: CGFloat(s.1) * 7, height: 4)
                        }
                    }
                }
                VStack { HStack { Spacer(); Text(Edit.clock(t.duration, tenths: false)).font(rnd(10, .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(.black.opacity(0.45), in: Capsule()) }; Spacer() }.padding(7)
            }
            .frame(width: 132, height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.08)))
            Text(t.name).font(rnd(14, .bold)).foregroundStyle(.white).lineLimit(1)
            Text(t.note).font(rnd(11)).foregroundStyle(RT.tx3).lineLimit(2).frame(width: 132, alignment: .leading)
        }
        .frame(width: 132)
        .onAppear { withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { glow = true } }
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
                else {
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
