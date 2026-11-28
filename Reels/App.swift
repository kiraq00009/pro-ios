import SwiftUI
import AVFoundation
import Speech
import CoreTransferable
import UniformTypeIdentifiers

// ═══ ألوان «ريلز دورلي»: غرفة مونتاج داكنة + رمّانيّ دورلي ═══
enum RT {
    static let bg = Color(red: 0.055, green: 0.047, blue: 0.051)
    static let s1 = Color(red: 0.094, green: 0.082, blue: 0.086)
    static let s2 = Color(red: 0.137, green: 0.118, blue: 0.125)
    static let s3 = Color(red: 0.204, green: 0.176, blue: 0.184)
    static let pom = Color(red: 0.886, green: 0.267, blue: 0.361)
    static let pomDeep = Color(red: 0.478, green: 0.118, blue: 0.208)
    static let ivory = Color(red: 1.0, green: 0.973, blue: 0.941)
    static let gold = Color(red: 1.0, green: 0.784, blue: 0.239)
    static let cyan = Color(red: 0.33, green: 0.86, blue: 0.92)
    static let tx2 = Color(white: 1, opacity: 0.72), tx3 = Color(white: 1, opacity: 0.45)
    static func hex(_ h: UInt32) -> Color { Color(red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255, blue: Double(h & 0xFF) / 255) }
    /// لون كلّ نوع بالخطّ الزمنيّ
    static func kind(_ k: ClipKind) -> Color {
        switch k {
        case .video: return Color(red: 0.25, green: 0.45, blue: 0.85)
        case .image: return Color(red: 0.2, green: 0.62, blue: 0.55)
        case .text: return Color(red: 0.93, green: 0.62, blue: 0.2)
        case .sticker: return Color(red: 0.75, green: 0.4, blue: 0.9)
        case .scene: return pom
        case .audio: return Color(red: 0.3, green: 0.72, blue: 0.38)
        }
    }
}

/// ملفّ جاي من الألبوم (فيديو)
struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { m in SentTransferredFile(m.url) } importing: { r in
            let dst = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + (r.file.pathExtension.isEmpty ? "mov" : r.file.pathExtension))
            try FileManager.default.copyItem(at: r.file, to: dst)
            return PickedMovie(url: dst)
        }
    }
}

// ═══ المخزن: كلّ المشاريع (فهرس JSON + مجلّد لكلّ مشروع) ═══
@MainActor
final class Store: ObservableObject {
    @Published var projects: [Project] = []
    @Published var open: UUID?
    private let index = Files.root.appendingPathComponent("projects.json")

    init() {
        if Shot.on { projects = Demo.projects(); if Shot.isAny("editor", "text", "captions", "export", "tools") { open = projects.first?.id }; return }
        if let d = try? Data(contentsOf: index), let v = try? JSONDecoder().decode([Project].self, from: d) { projects = v }
    }

    func save() { if !Shot.on, let d = try? JSONEncoder().encode(projects) { try? d.write(to: index, options: .atomic) } }
    func project(_ id: UUID) -> Project? { projects.first { $0.id == id } }

    func upsert(_ p: Project) {
        if let i = projects.firstIndex(where: { $0.id == p.id }) { projects[i] = p } else { projects.insert(p, at: 0) }
        projects.sort { $0.updated > $1.updated }
        save()
    }
    func create(_ p: Project) { upsert(p); open = p.id }

    func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: Files.dir(id))
        projects.removeAll { $0.id == id }; save()
    }
    func duplicate(_ id: UUID) {
        guard var p = project(id) else { return }
        let old = p.id
        p.id = UUID(); p.name += " (نسخة)"; p.created = Date(); p.updated = Date()
        let src = Files.dir(old), dst = Files.dir(p.id)
        for f in (try? FileManager.default.contentsOfDirectory(atPath: src.path)) ?? [] {
            try? FileManager.default.copyItem(at: src.appendingPathComponent(f), to: dst.appendingPathComponent(f))
        }
        upsert(p)
    }
    func rename(_ id: UUID, _ name: String) {
        guard var p = project(id) else { return }
        p.name = name.isEmpty ? p.name : name; upsert(p)
    }
}

// ═══ تفريغ الكلام على الجهاز (إذا السيرفر ما يوصل) ═══
enum LocalEar {
    struct Denied: LocalizedError { var errorDescription: String? { "اسمح بالتعرّف على الكلام من الإعدادات، أو شغّل VPN حتى يشتغل سيرفرنا" } }
    struct Empty: LocalizedError { var errorDescription: String? { "ما سمعت كلام واضح بالفيديو" } }
    static func words(_ url: URL, lang: Lang?) async throws -> (String, [Clip.Word]) {
        let ok: Bool = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        guard ok else { throw Denied() }
        var last: Error = Empty()
        for l in lang.map({ [$0] }) ?? [.ar, .en, .tr] {
            guard let r = SFSpeechRecognizer(locale: Locale(identifier: l.voice)), r.isAvailable else { continue }
            let req = SFSpeechURLRecognitionRequest(url: url)
            req.shouldReportPartialResults = false
            if r.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
            do {
                let res: SFSpeechRecognitionResult = try await withCheckedThrowingContinuation { c in
                    var done = false
                    _ = r.recognitionTask(with: req) { res, err in
                        if done { return }
                        if let res, res.isFinal { done = true; c.resume(returning: res); return }
                        if let err { done = true; c.resume(throwing: err) }
                    }
                }
                let ws = res.bestTranscription.segments.map { Clip.Word(s: $0.timestamp, e: $0.timestamp + $0.duration, w: $0.substring) }
                guard ws.count >= 2 else { continue }
                return (l.rawValue, ws)
            } catch { last = error }
        }
        throw last
    }
}

@main
struct ReelsApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            HomeView().environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark).tint(RT.pom)
        }
    }
}

// ═══ بيانات تجريبيّة للتصوير ═══
enum Demo {
    static func projects() -> [Project] {
        var a = Templates.project(Templates.byId("new-movie")!, values: ["title": "ظلّ المدينة", "meta": "فيلم · أكشن · 2026", "badge": "جديد على دورلي", "cta": "شاهده هسّه"], images: [:])
        a.updated = Date().addingTimeInterval(-600)
        var cap = Clip(kind: .text); cap.text = "أقوى فيلم أكشن هالأسبوع 🔥"; cap.start = 1.6; cap.duration = 3.2
        cap.style = Captions.presets[0].1; cap.place = Placement(x: 0.5, y: 0.8); cap.label = cap.text
        cap.words = Captions.spread(cap.text, s: 0, e: 3.2)
        a.tracks.insert(Track(kind: .captions, clips: [cap]), at: 0)
        var b = Templates.project(Templates.byId("top5")!, values: ["title": "أفضل ٥ مسلسلات تركيّة", "names": "المؤسّس\nالحفرة\nقيامة\nالعشق الممنوع\nالبحر الأسود"], images: [:])
        b.updated = Date().addingTimeInterval(-86_400)
        var c = Templates.project(Templates.byId("match")!, values: ["t1": "ريال مدريد", "t2": "برشلونة", "time": "10:00 م", "league": "الدوري الإسباني"], images: [:])
        c.updated = Date().addingTimeInterval(-3 * 86_400)
        var d = Templates.project(Templates.byId("plus")!, values: [:], images: [:])
        d.updated = Date().addingTimeInterval(-5 * 86_400)
        return [a, b, c, d]
    }
    static let items: [DW.Item] = [
        DW.Item(id: "1", kind: "movie", name: "ظلّ المدينة", poster: "", ext: "mp4", year: "2026", genre: "أكشن"),
        DW.Item(id: "2", kind: "series", name: "بيت العائلة", poster: "", ext: "mp4", year: "2025", genre: "دراما"),
        DW.Item(id: "3", kind: "movie", name: "الرحلة الأخيرة", poster: "", ext: "mp4", year: "2024", genre: "مغامرة"),
        DW.Item(id: "4", kind: "movie", name: "ليلة بلا نجوم", poster: "", ext: "mp4", year: "2026", genre: "رعب"),
        DW.Item(id: "5", kind: "series", name: "الحيّ القديم", poster: "", ext: "mp4", year: "2025", genre: "كوميدي"),
        DW.Item(id: "6", kind: "movie", name: "سرّ البحر", poster: "", ext: "mp4", year: "2023", genre: "غموض"),
    ]
}
