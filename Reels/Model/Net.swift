import Foundation

/// سيرفرنا للذكاء: Whisper للتفريغ بتوقيت الكلمات + ترجمة. إذا محجوب نترجم مباشرةً من الموبايل.
enum ProApi {
    static let bases = ["https://dawwirli.watch/proapi", "https://premium.dawwirli.watch/proapi"]
    static let key = "pk_mt_c92d5e17a8b4"
    static var base = bases[0]

    struct W: Codable { let s: Double; let e: Double; let w: String }
    struct Seg: Codable { var s: Double; var e: Double; var text: String; var words: [W]? = nil }
    struct Heard: Codable { let lang: String; let text: String; let segments: [Seg] }
    struct Translated: Codable { let lines: [String] }

    struct Fail: LocalizedError { let msg: String; var errorDescription: String? { msg } }

    static func send(_ path: String, query: [String: String] = [:], body: Data, type: String, timeout: Double) async throws -> Data {
        var last: Error = Fail(msg: "سيرفرنا ما يوصل هسّه")
        for b in [base] + bases.filter({ $0 != base }) {
            var c = URLComponents(string: b + path)!
            if !query.isEmpty { c.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
            var r = URLRequest(url: c.url!)
            r.httpMethod = "POST"; r.httpBody = body; r.timeoutInterval = timeout
            r.setValue(type, forHTTPHeaderField: "Content-Type")
            r.setValue(key, forHTTPHeaderField: "X-Key")
            do {
                let (d, resp) = try await URLSession.shared.data(for: r)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200 { base = b; return d }
                let m = (try? JSONDecoder().decode([String: String].self, from: d))?["error"] ?? ""
                last = Fail(msg: m.isEmpty ? "السيرفر ردّ بخطأ \(code)" : m)
                if code >= 400 && code < 500 { throw last }
            } catch let e as Fail { throw e } catch { last = error }
        }
        throw last
    }

    /// تفريغ صوت (m4a) ← كلمات بتوقيتها
    static func words(audio: Data, lang: Lang?) async throws -> (lang: String, words: [Clip.Word]) {
        var q = ["words": "1"]
        if let l = lang { q["lang"] = l.rawValue }
        let h = try JSONDecoder().decode(Heard.self, from: try await send("/stt", query: q, body: audio, type: "audio/mp4", timeout: 300))
        var out: [Clip.Word] = []
        for s in h.segments {
            if let ws = s.words, !ws.isEmpty { out += ws.map { Clip.Word(s: $0.s, e: $0.e, w: $0.w) } }
            else { out += Captions.spread(s.text, s: s.s, e: s.e) }
        }
        return (h.lang, out)
    }

    struct TrBody: Codable { let lines: [String]; let from: String; let to: String }
    /// ترجمة سطور (يحافظ على عددها)
    static func translate(_ lines: [String], from: String, to: Lang) async throws -> [String] {
        if lines.isEmpty || from == to.rawValue { return lines }
        if let d = try? await send("/tr", body: (try? JSONEncoder().encode(TrBody(lines: lines, from: from, to: to.rawValue))) ?? Data(), type: "application/json", timeout: 90),
           let t = try? JSONDecoder().decode(Translated.self, from: d), t.lines.count == lines.count {
            return t.lines
        }
        return try await Gtx.lines(lines, from: from, to: to)
    }
}

/// ترجمة مباشرة من الموبايل (احتياط)
enum Gtx {
    static func one(_ text: String, from: String, to: Lang) async throws -> String {
        var c = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        c.queryItems = [URLQueryItem(name: "client", value: "gtx"), URLQueryItem(name: "sl", value: from.isEmpty ? "auto" : from),
                        URLQueryItem(name: "tl", value: to.gtx), URLQueryItem(name: "dt", value: "t"), URLQueryItem(name: "q", value: text)]
        var r = URLRequest(url: c.url!)
        r.timeoutInterval = 20
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: d) as? [Any], let parts = root.first as? [Any] else { throw ProApi.Fail(msg: "الترجمة ما اشتغلت — تأكّد من النت") }
        var out = ""
        for p in parts { if let a = p as? [Any], let s = a.first as? String { out += s } }
        return out
    }
    static func lines(_ lines: [String], from: String, to: Lang) async throws -> [String] {
        let joined = lines.map { $0.replacingOccurrences(of: "\n", with: " ") }.joined(separator: "\n")
        if joined.count < 4500 {
            let r = try await one(joined, from: from, to: to).components(separatedBy: "\n")
            if r.count == lines.count { return r }
        }
        var out: [String] = []
        for l in lines { out.append(l.trimmingCharacters(in: .whitespaces).isEmpty ? "" : try await one(l, from: from, to: to)) }
        return out
    }
}

/// مكتبة دورلي (نفس مسارات الموقع وتطبيق دورلي)
enum DW {
    static let base = "https://premium.dawwirli.watch"
    typealias J = [String: Any]

    struct Item: Identifiable, Hashable, Codable {
        var id: String; var kind: String; var name: String; var poster: String; var ext: String
        var year: String = ""; var rating: Double = 0; var genre: String = ""; var plot: String = ""
        var title: String { DW.clean(name) }
        var isSeries: Bool { kind == "series" }
        var meta: String {
            var a: [String] = [isSeries ? "مسلسل" : "فيلم"]
            if !year.isEmpty && year != "0" { a.append(year) }
            if let g = genre.split(separator: ",").first { a.append(g.trimmingCharacters(in: .whitespaces)) }
            return a.joined(separator: " · ")
        }
    }
    struct Ep: Identifiable, Hashable { var id: String; var num: Int; var season: Int; var title: String; var ext: String; var still: String }
    struct Cat: Identifiable, Hashable { var id: String; var label: String }

    static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 25
        c.httpAdditionalHeaders = ["User-Agent": "DawwirliReels-iOS/1.0"]
        c.urlCache = URLCache(memoryCapacity: 30 << 20, diskCapacity: 200 << 20)
        return c
    }().makeSession()

    static func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s }
    static func obj(_ path: String) async throws -> J {
        guard let u = URL(string: base + path) else { throw URLError(.badURL) }
        let (d, r) = try await session.data(from: u)
        guard let h = r as? HTTPURLResponse, (200..<300).contains(h.statusCode) else { throw URLError(.badServerResponse) }
        return (try JSONSerialization.jsonObject(with: d) as? J) ?? [:]
    }
    static func str(_ o: J, _ k: String) -> String {
        if let s = o[k] as? String { return s }
        if let n = o[k] as? NSNumber { return n.stringValue }
        return ""
    }
    static func clean(_ n: String) -> String {
        var s = n
        for r in ["^\\s*\\[[^\\]]{1,10}\\]\\s*", "^\\s*[A-Z]{2}[A-Z0-9\\- ]{0,12}\\|\\s*", "^\\s*[A-Z0-9]{1,4}(?:-[A-Z0-9]{1,5}){0,3}\\s*[-–]\\s+",
                  "\\[[^\\]]*\\]", "\\s*[-–]\\s*(19|20)\\d{2}\\s*$"] { s = s.replacingOccurrences(of: r, with: "", options: .regularExpression) }
        return s.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }
    /// صور TMDB تمرّ بوكيل السيرفر
    static func img(_ u: String, _ size: String = "w500") -> URL? {
        var s = u
        if s.isEmpty { return nil }
        if s.contains("image.tmdb.org") {
            s = s.replacingOccurrences(of: "/t/p/[^/]+/", with: "/t/p/\(size)/", options: .regularExpression)
            return URL(string: base + "/api/img?u=" + enc(s))
        }
        if s.hasPrefix("/") { return URL(string: base + s) }
        return URL(string: s)
    }
    static func item(_ o: J) -> Item {
        let k = str(o, "kind").isEmpty ? str(o, "_kind") : str(o, "kind")
        let name = str(o, "name").isEmpty ? str(o, "title") : str(o, "name")
        var y = str(o, "year")
        if y.isEmpty || y == "0", let r = name.range(of: "(19|20)\\d{2}", options: .regularExpression) { y = String(name[r]) }
        let poster = [str(o, "poster"), str(o, "icon"), str(o, "cover")].first { !$0.isEmpty } ?? ""
        let ext = str(o, "ext").isEmpty ? (str(o, "container_extension").isEmpty ? "mp4" : str(o, "container_extension")) : str(o, "ext")
        return Item(id: str(o, "id"), kind: k == "series" ? "series" : "movie", name: name, poster: poster, ext: ext, year: y,
                    rating: (o["rating"] as? NSNumber)?.doubleValue ?? 0, genre: str(o, "genre"), plot: str(o, "plot"))
    }
    static func items(_ a: Any?) -> [Item] { ((a as? [J]) ?? []).map(item).filter { !$0.poster.isEmpty && !$0.id.isEmpty } }

    /// صفوف الرئيسيّة
    static func home() async throws -> [(String, [Item])] {
        let d = try await obj("/api/ar/home")
        return ((d["rows"] as? [J]) ?? []).compactMap { r in
            let its = items(r["items"]); return its.count >= 4 ? (str(r, "title"), its) : nil
        }
    }
    static func search(_ q: String) async throws -> [Item] {
        let d = try await obj("/api/search?q=" + enc(q))
        var seen = Set<String>(), out: [Item] = []
        for it in items(d["items"]) where seen.insert(it.kind + it.title).inserted { out.append(it); if out.count >= 60 { break } }
        return out
    }
    static func cats(_ section: String) async throws -> [Cat] {
        let d = try await obj("/api/section?id=" + section)
        var out: [Cat] = []
        for g in (d["groups"] as? [J]) ?? [] { for c in (g["cards"] as? [J]) ?? [] where !str(c, "id").contains("~") { out.append(Cat(id: str(c, "id"), label: str(c, "label"))) } }
        return out
    }
    static func cat(_ id: String, page: Int) async throws -> (items: [Item], pages: Int) {
        let d = try await obj("/api/cat?id=\(enc(id))&kind=mixed&page=\(page)")
        return (items(d["items"]), (d["pages"] as? Int) ?? 1)
    }
    static func episodes(_ id: String) async throws -> [Ep] {
        let d = try await obj("/api/series_info?series_id=" + enc(id))
        let e = (d["episodes"] as? J) ?? [:]
        var out: [Ep] = []
        for k in e.keys.sorted(by: { (Int($0) ?? 0) < (Int($1) ?? 0) }) {
            guard let arr = e[k] as? [J], let s = Int(k) else { continue }
            for (i, o) in arr.enumerated() {
                let inf = (o["info"] as? J) ?? [:]
                let t = clean(str(o, "title")).replacingOccurrences(of: "(?i)^.*?S\\d+E\\d+\\s*[-–]?\\s*", with: "", options: .regularExpression)
                out.append(Ep(id: str(o, "id"), num: Int(str(o, "episode_num")) ?? (i + 1), season: s, title: t,
                              ext: str(o, "container_extension").isEmpty ? "mp4" : str(o, "container_extension"), still: str(inf, "movie_image")))
            }
        }
        return out
    }

    /// رابط mp4 يقبل القصّ (Range). نفس منطق مشغّل دورلي: mp4 مباشر ← نسخة جاهزة ← mp4 بديل
    static func playable(kind: String, id: String, ext: String) async -> URL? {
        let e = ext.lowercased()
        let q = "kind=\(kind)&id=\(enc(id))&ext=\(enc(e))"
        if e == "mp4" { return URL(string: base + "/vod?" + q) }
        if await code(base + "/vodx?" + q + "&probe=1", range: "bytes=0-0") / 100 == 2 { return URL(string: base + "/vodx?" + q) }
        if await code(base + "/raw?" + q, range: "bytes=0-1") == 422 { return URL(string: base + "/vod?kind=\(kind)&id=\(enc(id))&ext=mp4") }
        return nil
    }
    /// مثل playable بس إذا العمل يحتاج تحويل (mkv) يبدي التحويل المشترك بالسيرفر وينتظره
    static func playableWait(kind: String, id: String, ext: String, status: @escaping (String) -> Void) async -> URL? {
        if let u = await playable(kind: kind, id: id, ext: ext) { return u }
        let q = "kind=\(kind)&id=\(enc(id))&ext=\(enc(ext.lowercased()))"
        status("العمل يتحوّل بالسيرفر حتى ينقصّ… انتظر شوية")
        _ = await code(base + "/vodx?" + q, range: "bytes=0-0")
        for i in 1...24 {
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            if Task.isCancelled { return nil }
            if await code(base + "/vodx?" + q + "&probe=1", range: "bytes=0-0") / 100 == 2 { return URL(string: base + "/vodx?" + q) }
            status("يتحوّل بالسيرفر… \(i * 10) ثانية")
        }
        return nil
    }
    static func code(_ u: String, range: String?) async -> Int {
        guard let url = URL(string: u) else { return 0 }
        var r = URLRequest(url: url); r.timeoutInterval = 12
        if let range { r.setValue(range, forHTTPHeaderField: "Range") }
        guard let (_, resp) = try? await session.data(for: r) else { return 0 }
        return (resp as? HTTPURLResponse)?.statusCode ?? 0
    }
}

private extension URLSessionConfiguration { func makeSession() -> URLSession { URLSession(configuration: self) } }
