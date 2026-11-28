import UIKit
import AVFoundation
import QuartzCore
import CoreImage
import Photos

// ═══════════════════════════════════════════════════════════════════
//  المحرّك: Project ← AVComposition (فيديو + صوت) + شجرة CALayer (صور/نصوص/مشاهد)
//  نفس الشجرة تنعرض بالمعاينة (AVSynchronizedLayer) وتنحرق بالتصدير (CoreAnimationTool)
// ═══════════════════════════════════════════════════════════════════

/// ملفّات كلّ مشروع بمجلّده
enum Files {
    static let root: URL = {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Reels", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    static let cache: URL = {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("reels", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    static func dir(_ id: UUID) -> URL {
        let d = root.appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func url(_ pid: UUID, _ file: String) -> URL { dir(pid).appendingPathComponent(file) }
    static func newName(_ ext: String) -> String { UUID().uuidString.prefix(10).lowercased() + "." + ext }
    /// ينسخ ملفّ للمشروع ويرجّع اسمه
    static func adopt(_ src: URL, into pid: UUID, ext: String? = nil) throws -> String {
        let name = newName(ext ?? (src.pathExtension.isEmpty ? "mp4" : src.pathExtension.lowercased()))
        let dst = url(pid, name)
        try? FileManager.default.removeItem(at: dst)
        try FileManager.default.copyItem(at: src, to: dst)
        return name
    }
    static func save(_ img: UIImage, into pid: UUID, quality: CGFloat = 0.9) -> String? {
        guard let d = img.jpegData(compressionQuality: quality) else { return nil }
        let name = newName("jpg")
        return (try? d.write(to: url(pid, name), options: .atomic)) == nil ? nil : name
    }
}

/// صور المشروع (مع نسخة مموّهة للخلفيّات ونسخة بالفلتر)
final class Assets {
    let pid: UUID
    private var cache: [String: CGImage] = [:]
    private static let ci = CIContext(options: [.useSoftwareRenderer: false])
    init(_ pid: UUID) { self.pid = pid }

    func image(_ file: String) -> CGImage? {
        if file.isEmpty { return nil }
        if let c = cache[file] { return c }
        let path = file.hasPrefix("lib:") ? (Bundle.main.path(forResource: String(file.dropFirst(4)), ofType: "jpg") ?? "") : Files.url(pid, file).path
        guard let ui = UIImage(contentsOfFile: path) else { return nil }
        let img = Self.normalized(ui, maxSide: 1600)
        cache[file] = img
        return img
    }
    func blurred(_ file: String) -> CGImage? {
        let k = "blur:" + file
        if let c = cache[k] { return c }
        guard let src = image(file) else { return nil }
        let ci = CIImage(cgImage: src).clampedToExtent().applyingGaussianBlur(sigma: 38)
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.15, kCIInputBrightnessKey: -0.18])
        let out = Self.ci.createCGImage(ci, from: CIImage(cgImage: src).extent)
        cache[k] = out
        return out
    }
    func filtered(_ file: String, _ f: Filter) -> CGImage? {
        if f == .none { return image(file) }
        let k = "f:\(f.rawValue):" + file
        if let c = cache[k] { return c }
        guard let src = image(file) else { return nil }
        let out = Self.ci.createCGImage(Self.apply(f, CIImage(cgImage: src)), from: CIImage(cgImage: src).extent)
        cache[k] = out
        return out
    }
    static func apply(_ f: Filter, _ i: CIImage) -> CIImage {
        switch f {
        case .none: return i
        case .vivid: return i.applyingFilter("CIVibrance", parameters: ["inputAmount": 0.8]).applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.08])
        case .cinema: return i.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.15, kCIInputSaturationKey: 0.85]).applyingFilter("CITemperatureAndTint", parameters: ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 5600, y: 0)])
        case .mono: return i.applyingFilter("CIPhotoEffectMono")
        case .warm: return i.applyingFilter("CITemperatureAndTint", parameters: ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 4800, y: 0)])
        case .cool: return i.applyingFilter("CITemperatureAndTint", parameters: ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 8800, y: 0)])
        case .fade: return i.applyingFilter("CIPhotoEffectFade")
        case .noir: return i.applyingFilter("CIPhotoEffectNoir")
        case .teal: return i.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.1]).applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: 1.0, y: 0.05, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0.12, z: 1.0, w: 0)])
        }
    }
    static func normalized(_ ui: UIImage, maxSide: CGFloat) -> CGImage? {
        let s = ui.size
        let k = min(1, maxSide / max(s.width, s.height))
        let size = CGSize(width: (s.width * k).rounded(), height: (s.height * k).rounded())
        let f = UIGraphicsImageRendererFormat.default(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in ui.draw(in: CGRect(origin: .zero, size: size)) }.cgImage
    }
}

enum Engine {
    struct Fail: LocalizedError { let msg: String; var errorDescription: String? { msg } }

    struct Built {
        let comp: AVMutableComposition
        let video: AVMutableVideoComposition
        let audio: AVMutableAudioMix
        let size: CGSize
    }

    static func size(_ p: Project) -> CGSize { CGSize(width: p.ratio.size.w, height: p.ratio.size.h) }
    static func bt(_ t: Double) -> CFTimeInterval { t <= 0.0001 ? AVCoreAnimationBeginTimeAtZero : t }
    static func cm(_ t: Double) -> CMTime { CMTime(seconds: t, preferredTimescale: 600) }
    static func range(_ a: Double, _ b: Double) -> CMTimeRange { CMTimeRange(start: cm(a), end: cm(b)) }

    // ═══ فيديو أسود صغير: أساس كلّ التركيب (للصور والمشاهد والنصوص) ═══
    static func blankVideo() async throws -> URL {
        let u = Files.cache.appendingPathComponent("blank-v2.mp4")
        if FileManager.default.fileExists(atPath: u.path) { return u }
        let tmp = Files.cache.appendingPathComponent("blank-tmp.mp4")
        try? FileManager.default.removeItem(at: tmp)
        let w = try AVAssetWriter(outputURL: tmp, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 64, AVVideoHeightKey: 64])
        let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 64, kCVPixelBufferHeightKey as String: 64])
        w.add(input)
        w.startWriting(); w.startSession(atSourceTime: .zero)
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &pb)
        if let pb { CVPixelBufferLockBaseAddress(pb, []); if let base = CVPixelBufferGetBaseAddress(pb) { memset(base, 0, CVPixelBufferGetDataSize(pb)) }; CVPixelBufferUnlockBaseAddress(pb, []) }
        for i in 0..<60 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
            if let pb { ad.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 30)) }
        }
        input.markAsFinished()
        await w.finishWriting()
        guard w.status == .completed else { throw Fail(msg: "ما گدرت أجهّز المحرّك") }
        try? FileManager.default.removeItem(at: u)
        try FileManager.default.moveItem(at: tmp, to: u)
        return u
    }

    /// موسيقى مولّدة (تنحفظ بالكاش)
    static func moodURL(_ mood: Mood) -> URL { Files.cache.appendingPathComponent("mood-\(mood.rawValue)-v1.caf") }
    static func moodReady(_ mood: Mood) -> Bool { FileManager.default.fileExists(atPath: moodURL(mood).path) }
    static func moodFile(_ mood: Mood) async throws -> URL {
        let u = moodURL(mood)
        if FileManager.default.fileExists(atPath: u.path) { return u }
        let secs = 32.0
        let pcm = await Task.detached(priority: .userInitiated) { Synth.render(mood, seconds: secs) }.value
        let fmt = AVAudioFormat(standardFormatWithSampleRate: Synth.rate, channels: 2)!
        let frames = AVAudioFrameCount(pcm.count / 2)
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frames) else { throw Fail(msg: "الموسيقى ما اشتغلت") }
        buf.frameLength = frames
        let l = buf.floatChannelData![0], r = buf.floatChannelData![1]
        for i in 0..<Int(frames) { l[i] = pcm[i * 2]; r[i] = pcm[i * 2 + 1] }
        let tmp = Files.cache.appendingPathComponent("mood-tmp.caf")
        try? FileManager.default.removeItem(at: tmp)
        do {
            let f = try AVAudioFile(forWriting: tmp, settings: fmt.settings)
            try f.write(from: buf)
        }
        try? FileManager.default.removeItem(at: u)
        try FileManager.default.moveItem(at: tmp, to: u)
        return u
    }

    static func audioURL(_ p: Project, _ c: Clip) async throws -> URL {
        if c.file.hasPrefix("mood:") { return try await moodFile(Mood(rawValue: String(c.file.dropFirst(5))) ?? .energetic) }
        if c.file.hasPrefix("lib:") {
            guard let u = Bundle.main.url(forResource: String(c.file.dropFirst(4)), withExtension: "m4a") else { throw Fail(msg: "الصوت مو موجود") }
            return u
        }
        return Files.url(p.id, c.file)
    }

    // ═══ التحويل الهندسيّ لمقطع فيديو داخل الإطار ═══
    struct VInfo { let natural: CGSize; let pt: CGAffineTransform }
    static func info(_ track: AVAssetTrack) async throws -> VInfo {
        VInfo(natural: try await track.load(.naturalSize), pt: try await track.load(.preferredTransform))
    }

    /// التحويل الكامل: الاتّجاه + ملء الإطار + مكان/تكبير/دوران + تأثير الانتقال
    static func transform(_ v: VInfo, render R: CGSize, place: Placement, fit: Bool, extraScale: Double = 1, dx: Double = 0, dy: Double = 0, rot: Double = 0) -> CGAffineTransform {
        let rect = CGRect(origin: .zero, size: v.natural).applying(v.pt)
        let w = abs(rect.width), h = abs(rect.height)
        guard w > 0, h > 0 else { return .identity }
        let base = fit ? min(R.width / w, R.height / h) : max(R.width / w, R.height / h)
        let s = base * CGFloat(place.scale * extraScale)
        var t = v.pt.concatenating(CGAffineTransform(translationX: -rect.origin.x, y: -rect.origin.y))
        t = t.concatenating(CGAffineTransform(translationX: -w / 2, y: -h / 2))
        t = t.concatenating(CGAffineTransform(scaleX: s, y: s))
        t = t.concatenating(CGAffineTransform(rotationAngle: CGFloat((place.rotation + rot) * .pi / 180)))
        t = t.concatenating(CGAffineTransform(translationX: R.width * CGFloat(place.x) + CGFloat(dx) * R.width, y: R.height * CGFloat(place.y) + CGFloat(dy) * R.height))
        return t
    }

    /// قيمة تأثير الانتقال لمقطع بوقت معيّن: (تكبير، إزاحة x، إزاحة y، دوران، شفافيّة)
    struct FX { var scale = 1.0, dx = 0.0, dy = 0.0, rot = 0.0, alpha = 1.0 }
    static func fx(_ c: Clip, prev: Clip?, at t: Double) -> FX {
        var f = FX()
        // الدخول (حسب انتقال المقطع اللي قبله)
        if let prev, prev.transition != .cut {
            let d = prev.transition.duration / 2, k = (t - c.start) / max(0.01, d)
            if k >= 0 && k < 1 { apply(&f, prev.transition, 1 - k, entering: true) }
        }
        // الخروج
        if c.transition != .cut {
            let d = c.transition.duration / 2, k = (c.end - t) / max(0.01, d)
            if k >= 0 && k < 1 { apply(&f, c.transition, 1 - k, entering: false) }
        }
        // تلاشي المقطع نفسه
        if c.fadeIn > 0 { f.alpha *= min(1, max(0, (t - c.start) / c.fadeIn)) }
        if c.fadeOut > 0 { f.alpha *= min(1, max(0, (c.end - t) / c.fadeOut)) }
        return f
    }
    /// a = شدّة التأثير (0 بلا، 1 كامل)
    static func apply(_ f: inout FX, _ tr: Transition, _ a: Double, entering: Bool) {
        let e = a * a
        switch tr {
        case .cut: break
        case .fade, .blur: f.alpha *= 1 - a
        case .flash: f.scale *= 1 + 0.06 * e
        case .zoom: f.scale *= entering ? 1 + 0.35 * e : 1 + 0.5 * e; f.alpha *= 1 - 0.3 * e
        case .whip: f.dx += (entering ? 0.9 : -0.9) * e
        case .slideUp: f.dy += (entering ? 1.0 : -1.0) * e
        case .spin: f.rot += (entering ? -18 : 18) * e; f.scale *= 1 + 0.25 * e
        case .glitch: f.dx += (entering ? 0.04 : -0.04) * a
        }
    }

    // ═══ التركيب ═══
    static func build(_ p: Project, scale: CGFloat = 1, waitMusic: Bool = true) async throws -> Built {
        let full = size(p)
        let R = CGSize(width: (full.width * scale / 2).rounded() * 2, height: (full.height * scale / 2).rounded() * 2)
        let D = p.duration
        let comp = AVMutableComposition()
        let blank = AVURLAsset(url: try await blankVideo())
        guard let bv = try await blank.loadTracks(withMediaType: .video).first,
              let baseTrack = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw Fail(msg: "المحرّك ما اشتغل") }
        // الأساس الأسود بطول المشروع كلّه
        try baseTrack.insertTimeRange(CMTimeRange(start: .zero, duration: CMTime(value: 1, timescale: 1)), of: bv, at: .zero)
        baseTrack.scaleTimeRange(CMTimeRange(start: .zero, duration: CMTime(value: 1, timescale: 1)), toDuration: cm(D))

        struct VTrack { let comp: AVMutableCompositionTrack; let clips: [(Clip, Clip?, VInfo)]; let fit: Bool }
        var vtracks: [VTrack] = []
        var mixParams: [AVMutableAudioMixInputParameters] = []
        var assets: [String: AVURLAsset] = [:]
        func asset(_ u: URL) -> AVURLAsset {
            if let a = assets[u.path] { return a }
            let a = AVURLAsset(url: u, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true]); assets[u.path] = a; return a
        }

        // مسارات الفيديو: الرئيسيّ ثمّ الطبقات (بالترتيب = من تحت لفوق)
        for t in p.tracks where (t.kind == .main || t.kind == .overlay) && !t.hidden {
            let vids = t.clips.filter { $0.kind == .video }
            guard !vids.isEmpty, let ct = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
            let at = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            let ap = at.map { AVMutableAudioMixInputParameters(track: $0) }
            var list: [(Clip, Clip?, VInfo)] = []
            for c in vids {
                let a = asset(Files.url(p.id, c.file))
                guard let src = try await a.loadTracks(withMediaType: .video).first else { continue }
                let span = range(c.srcIn, c.srcIn + c.srcSpan)
                do {
                    try ct.insertTimeRange(span, of: src, at: cm(c.start))
                    if abs(c.speed - 1) > 0.001 { ct.scaleTimeRange(CMTimeRange(start: cm(c.start), duration: span.duration), toDuration: cm(c.duration)) }
                } catch { continue }
                if let at, !c.muted, !t.muted, let asrc = try? await a.loadTracks(withMediaType: .audio).first {
                    if (try? at.insertTimeRange(span, of: asrc, at: cm(c.start))) != nil, abs(c.speed - 1) > 0.001 {
                        at.scaleTimeRange(CMTimeRange(start: cm(c.start), duration: span.duration), toDuration: cm(c.duration))
                    }
                    volume(ap, c)
                }
                let idx = t.clips.firstIndex(of: c) ?? 0
                let prev = t.kind == .main && idx > 0 ? t.clips[idx - 1] : nil
                list.append((c, prev, try await info(src)))
            }
            if let ap { mixParams.append(ap) }
            vtracks.append(VTrack(comp: ct, clips: list, fit: t.kind == .overlay))
        }

        // الصوت: موسيقى/مؤثّرات/تسجيلات — المقاطع المتداخلة تتوزّع على مسارات (حارات) منفصلة
        for t in p.tracks where t.kind == .audio && !t.muted {
            var lanes: [(AVMutableCompositionTrack, AVMutableAudioMixInputParameters, Double)] = []
            for c in t.clips.sorted(by: { $0.start < $1.start }) {
                if !waitMusic, c.file.hasPrefix("mood:"), !moodReady(Mood(rawValue: String(c.file.dropFirst(5))) ?? .energetic) { continue }
                guard let au = try? await audioURL(p, c) else { continue }
                guard let src = try? await asset(au).loadTracks(withMediaType: .audio).first else { continue }
                let len = (try? await src.load(.timeRange).duration.seconds) ?? 0
                guard len > 0.05 else { continue }
                var li = lanes.firstIndex { $0.2 <= c.start + 0.001 }
                if li == nil, let nt = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    lanes.append((nt, AVMutableAudioMixInputParameters(track: nt), 0)); li = lanes.count - 1
                }
                guard let li else { continue }
                let (at, ap, _) = lanes[li]
                // الموسيقى تتكرّر إذا أقصر من المقطع؛ المؤثّرات تنحطّ مرّة وحدة
                let loops = c.file.hasPrefix("mood:") || c.file.hasPrefix("lib:m_") || !c.file.hasPrefix("lib:")
                var placed = 0.0, from = c.srcIn.truncatingRemainder(dividingBy: len)
                repeat {
                    let take = min(len - from, (c.duration - placed) * c.speed)
                    guard take > 0.01 else { break }
                    try? at.insertTimeRange(range(from, from + take), of: src, at: cm(c.start + placed))
                    placed += take / c.speed; from = 0
                } while loops && placed < c.duration - 0.01
                if c.muted { ap.setVolume(0, at: cm(c.start)) } else { volume(ap, c) }
                lanes[li].2 = c.start + placed
            }
            for l in lanes { mixParams.append(l.1) }
        }

        // تعليمات الفيديو لكلّ شريحة زمنيّة
        var instructions: [AVMutableVideoCompositionInstruction] = []
        var cuts = Set<Double>([0, D])
        for vt in vtracks { for (c, _, _) in vt.clips { cuts.insert(c.start); cuts.insert(min(D, c.end)) } }
        let sorted = cuts.filter { $0 >= 0 && $0 <= D }.sorted()
        for i in 0..<max(0, sorted.count - 1) {
            let a = sorted[i], b = sorted[i + 1]
            guard b - a > 0.0005 else { continue }
            let ins = AVMutableVideoCompositionInstruction()
            ins.timeRange = range(a, b)
            ins.backgroundColor = UIColor(rgb: p.background).cgColor
            var layers: [AVMutableVideoCompositionLayerInstruction] = []
            let mid = (a + b) / 2
            for vt in vtracks.reversed() {
                guard let hit = vt.clips.first(where: { $0.0.start <= mid && $0.0.end > mid }) else { continue }
                let (c, prev, v) = hit
                let li = AVMutableVideoCompositionLayerInstruction(assetTrack: vt.comp)
                // نقاط المفاتيح داخل الشريحة (حدود الانتقالات والتلاشي)
                var keys = Set<Double>([a, b])
                for k in [c.start + (prev?.transition.duration ?? 0) / 2, c.end - c.transition.duration / 2, c.start + c.fadeIn, c.end - c.fadeOut] where k > a && k < b { keys.insert(k) }
                let ks = keys.sorted()
                func tr(_ t: Double) -> CGAffineTransform {
                    let f = fx(c, prev: prev, at: t)
                    return transform(v, render: R, place: c.place, fit: vt.fit, extraScale: f.scale, dx: f.dx, dy: f.dy, rot: f.rot)
                }
                func op(_ t: Double) -> Float { Float(fx(c, prev: prev, at: t).alpha * c.place.opacity) }
                for j in 0..<(ks.count - 1) {
                    let t0 = ks[j], t1 = min(ks[j + 1], b - 0.0001)
                    li.setTransformRamp(fromStart: tr(t0), toEnd: tr(t1), timeRange: range(ks[j], ks[j + 1]))
                    li.setOpacityRamp(fromStartOpacity: op(t0), toEndOpacity: op(t1), timeRange: range(ks[j], ks[j + 1]))
                }
                layers.append(li)
            }
            let bl = AVMutableVideoCompositionLayerInstruction(assetTrack: baseTrack)
            bl.setOpacity(0, at: cm(a))   // الأساس شفّاف ⇒ يطلع لون الخلفيّة
            layers.append(bl)
            ins.layerInstructions = layers
            instructions.append(ins)
        }

        let vc = AVMutableVideoComposition()
        vc.renderSize = R
        vc.frameDuration = CMTime(value: 1, timescale: CMTimeScale(p.fps))
        vc.instructions = instructions
        let mix = AVMutableAudioMix()
        mix.inputParameters = mixParams
        return Built(comp: comp, video: vc, audio: mix, size: R)
    }

    static func volume(_ ap: AVMutableAudioMixInputParameters?, _ c: Clip) {
        guard let ap else { return }
        let v = Float(c.volume)
        if c.fadeIn > 0 { ap.setVolumeRamp(fromStartVolume: 0, toEndVolume: v, timeRange: range(c.start, c.start + c.fadeIn)) }
        else { ap.setVolume(v, at: cm(c.start)) }
        if c.fadeOut > 0 { ap.setVolumeRamp(fromStartVolume: v, toEndVolume: 0, timeRange: range(max(c.start, c.end - c.fadeOut), c.end)) }
    }

    // ═══ طبقة كلّ شي غير الفيديو (إحداثيّات من فوق-يسار) ═══
    static func overlay(_ p: Project, assets: Assets, size R: CGSize) -> CALayer {
        let root = CALayer()
        root.frame = CGRect(origin: .zero, size: R)
        root.masksToBounds = true
        // الترتيب من تحت لفوق: الرئيسيّ ← الطبقات ← النصوص ← الترجمة
        let rank: [TrackKind: Int] = [.main: 0, .overlay: 1, .text: 2, .captions: 3, .audio: 4]
        let ordered = p.tracks.enumerated().sorted { (rank[$0.element.kind] ?? 0, $0.offset) < (rank[$1.element.kind] ?? 0, $1.offset) }.map(\.element)
        for t in ordered where !t.hidden {
            for (i, c) in t.clips.enumerated() where c.kind != .video && c.kind != .audio {
                let prev = t.kind == .main && i > 0 ? t.clips[i - 1] : nil
                let next = t.kind == .main && i + 1 < t.clips.count ? t.clips[i + 1] : nil
                let holder = CALayer()
                holder.frame = root.bounds
                // يظهر بس بوقته
                holder.opacity = 0
                let show = CABasicAnimation(keyPath: "opacity")
                show.fromValue = 1; show.toValue = 1
                show.beginTime = bt(c.start)
                show.duration = max(0.03, c.duration)
                show.isRemovedOnCompletion = false
                show.fillMode = .removed
                holder.add(show, forKey: "show")
                let body: CALayer
                switch c.kind {
                case .image: body = imageLayer(c, assets: assets, R: R, main: t.kind == .main)
                case .text: body = Typo.layer(c, R: R)
                case .sticker: body = Typo.sticker(c, R: R)
                case .scene: body = Motion.scene(c, assets: assets, R: R)
                default: continue
                }
                // انتقالات المقاطع اللي مو فيديو (بالرئيسيّ)
                let wrap = CALayer(); wrap.frame = root.bounds
                wrap.addSublayer(body)
                transitionAnims(wrap, c, prev: prev, R: R)
                holder.addSublayer(wrap)
                root.addSublayer(holder)
                if next != nil, c.transition == .flash || c.transition == .glitch { root.addSublayer(Motion.flash(at: c.end, R: R, glitch: c.transition == .glitch)) }
            }
            // الومضة على حافّة مقاطع الفيديو أيضًا
            if t.kind == .main {
                for c in t.clips.dropLast() where c.kind == .video && (c.transition == .flash || c.transition == .glitch) {
                    root.addSublayer(Motion.flash(at: c.end, R: R, glitch: c.transition == .glitch))
                }
            }
        }
        return root
    }

    /// يطبّق نفس دالّة fx على طبقة (بمفاتيح متقطّعة)
    static func transitionAnims(_ l: CALayer, _ c: Clip, prev: Clip?, R: CGSize) {
        let hasIn = (prev?.transition ?? .cut) != .cut, hasOut = c.transition != .cut
        guard hasIn || hasOut || c.fadeIn > 0 || c.fadeOut > 0 else { return }
        let n = 24
        var times: [NSNumber] = [], tf: [NSValue] = [], al: [NSNumber] = []
        for i in 0...n {
            let t = c.start + c.duration * Double(i) / Double(n)
            let f = fx(c, prev: prev, at: min(t, c.end - 0.001))
            var m = CATransform3DIdentity
            m = CATransform3DTranslate(m, CGFloat(f.dx) * R.width, CGFloat(f.dy) * R.height, 0)
            m = CATransform3DRotate(m, CGFloat(f.rot * .pi / 180), 0, 0, 1)
            m = CATransform3DScale(m, CGFloat(f.scale), CGFloat(f.scale), 1)
            times.append(NSNumber(value: Double(i) / Double(n))); tf.append(NSValue(caTransform3D: m)); al.append(NSNumber(value: f.alpha))
        }
        let a1 = CAKeyframeAnimation(keyPath: "transform"); a1.values = tf
        let a2 = CAKeyframeAnimation(keyPath: "opacity"); a2.values = al
        for a in [a1, a2] {
            a.keyTimes = times; a.beginTime = bt(c.start); a.duration = c.duration
            a.isRemovedOnCompletion = false; a.fillMode = .both
            l.add(a, forKey: a.keyPath)
        }
    }

    static func imageLayer(_ c: Clip, assets: Assets, R: CGSize, main: Bool) -> CALayer {
        let l = CALayer()
        guard let img = assets.filtered(c.file, c.filter) else { return l }
        let iw = CGFloat(img.width), ih = CGFloat(img.height)
        let s = (main ? max(R.width / iw, R.height / ih) : min(R.width / iw, R.height / ih)) * CGFloat(c.place.scale)
        let w = iw * s, h = ih * s
        l.contents = img
        l.contentsGravity = .resizeAspectFill
        l.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        l.position = CGPoint(x: R.width * CGFloat(c.place.x), y: R.height * CGFloat(c.place.y))
        l.opacity = Float(c.place.opacity)
        l.transform = CATransform3DMakeRotation(CGFloat(c.place.rotation * .pi / 180), 0, 0, 1)
        if !main { l.cornerRadius = min(w, h) * 0.04; l.masksToBounds = true }
        if c.kenBurns {
            let k = CABasicAnimation(keyPath: "transform.scale")
            k.fromValue = 1.0; k.toValue = 1.12
            k.beginTime = bt(c.start); k.duration = c.duration
            k.isRemovedOnCompletion = false; k.fillMode = .both
            l.add(k, forKey: "kb")
        }
        if main {   // خلفيّة مموّهة إذا الصورة ما تملأ (ما يصير مع الملء، بس للأمان)
            let holder = CALayer(); holder.frame = CGRect(origin: .zero, size: R)
            if let b = assets.blurred(c.file) { holder.contents = b; holder.contentsGravity = .resizeAspectFill }
            holder.addSublayer(l)
            return holder
        }
        return l
    }

    // ═══ التصدير ═══
    enum Quality: String, CaseIterable, Identifiable {
        case hd1080, hd720
        var id: String { rawValue }
        var name: String { self == .hd1080 ? "1080p · أعلى جودة" : "720p · أصغر حجم" }
    }

    @MainActor
    static func export(_ p: Project, quality: Quality, progress: @escaping (Double) -> Void) async throws -> URL {
        let b = try await build(p, scale: quality == .hd720 ? 2.0 / 3.0 : 1)
        let R = b.size
        let full = size(p)
        let vc = b.video
        let assets = Assets(p.id)
        let parent = CALayer(); parent.frame = CGRect(origin: .zero, size: R)
        parent.isGeometryFlipped = true
        let vlayer = CALayer(); vlayer.frame = parent.frame
        parent.addSublayer(vlayer)
        let ov = overlay(p, assets: assets, size: full)
        if R != full { ov.anchorPoint = .zero; ov.position = .zero; ov.transform = CATransform3DMakeScale(R.width / full.width, R.height / full.height, 1) }
        parent.addSublayer(ov)
        vc.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: vlayer, in: parent)

        let out = FileManager.default.temporaryDirectory.appendingPathComponent("dawwirli-reel-\(Int(Date().timeIntervalSince1970)).mp4")
        try? FileManager.default.removeItem(at: out)
        guard let ex = AVAssetExportSession(asset: b.comp, presetName: AVAssetExportPresetHighestQuality) else { throw Fail(msg: "التصدير ما اشتغل") }
        ex.videoComposition = vc
        ex.audioMix = b.audio
        ex.outputURL = out
        ex.outputFileType = .mp4
        ex.shouldOptimizeForNetworkUse = true
        ex.timeRange = CMTimeRange(start: .zero, duration: cm(p.duration))
        let timer = Task { @MainActor in
            while !Task.isCancelled { progress(Double(ex.progress)); try? await Task.sleep(nanoseconds: 200_000_000) }
        }
        await ex.export()
        timer.cancel()
        progress(1)
        if ex.status != .completed { throw Fail(msg: ex.error?.localizedDescription ?? "التصدير فشل") }
        return out
    }

    /// صوت المشروع كلّه (للترجمة التلقائيّة)
    static func audioOnly(_ p: Project) async throws -> URL {
        let b = try await build(p)
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("reel-audio-\(UUID().uuidString).m4a")
        guard !b.comp.tracks(withMediaType: .audio).isEmpty, let ex = AVAssetExportSession(asset: b.comp, presetName: AVAssetExportPresetAppleM4A) else { throw Fail(msg: "المشروع ما بيه صوت") }
        ex.audioMix = b.audio
        ex.outputURL = out
        ex.outputFileType = .m4a
        await ex.export()
        if ex.status != .completed { throw Fail(msg: ex.error?.localizedDescription ?? "ما گدرت أطلّع الصوت") }
        return out
    }

    /// صور مصغّرة لمقطع فيديو (للخطّ الزمنيّ)
    static func thumbs(_ u: URL, from: Double, to: Double, count: Int, height: CGFloat = 90) async -> [CGImage] {
        let a = AVURLAsset(url: u)
        let g = AVAssetImageGenerator(asset: a)
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: height * 2, height: height * 2)
        g.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        g.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
        var out: [CGImage] = []
        for i in 0..<max(1, count) {
            let t = from + (to - from) * (Double(i) + 0.5) / Double(max(1, count))
            if let img = try? await g.image(at: cm(t)).image { out.append(img) }
        }
        return out
    }

    static func duration(_ u: URL) async -> Double {
        (try? await AVURLAsset(url: u).load(.duration).seconds) ?? 0
    }

    /// ينقص مقطع من رابط (mp4 بالسيرفر) ويحفظه بالمشروع
    static func cut(remote: URL, from: Double, to: Double, into pid: UUID, progress: @escaping (Double) -> Void) async throws -> String {
        let a = AVURLAsset(url: remote, options: ["AVURLAssetHTTPHeaderFieldsKey": ["User-Agent": "DawwirliReels-iOS/1.0"]])
        guard try await !a.loadTracks(withMediaType: .video).isEmpty else { throw Fail(msg: "هذي النسخة ما تنقصّ — جرّب نسخة ثانية من نفس العمل") }
        let out = Files.url(pid, Files.newName("mp4"))
        let preset = AVAssetExportSession.exportPresets(compatibleWith: a).contains(AVAssetExportPresetPassthrough) ? AVAssetExportPresetPassthrough : AVAssetExportPresetHighestQuality
        guard let ex = AVAssetExportSession(asset: a, presetName: preset) else { throw Fail(msg: "القصّ ما اشتغل") }
        ex.outputURL = out
        ex.outputFileType = .mp4
        ex.timeRange = range(from, to)
        let timer = Task { @MainActor in while !Task.isCancelled { progress(Double(ex.progress)); try? await Task.sleep(nanoseconds: 250_000_000) } }
        await ex.export()
        timer.cancel()
        if ex.status != .completed { throw Fail(msg: ex.error?.localizedDescription ?? "القصّ فشل — تأكّد من النت") }
        return out.lastPathComponent
    }

    static func saveToPhotos(_ u: URL) async -> String? {
        let st = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard st == .authorized || st == .limited else { return nil }
        var localId: String?
        do {
            try await PHPhotoLibrary.shared().performChanges {
                localId = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: u)?.placeholderForCreatedAsset?.localIdentifier
            }
            return localId ?? ""
        } catch { return nil }
    }
}

extension UIColor {
    convenience init(rgb: UInt32, a: CGFloat = 1) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: a)
    }
}
