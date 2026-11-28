import Foundation

var failures = 0
var passed = 0
func check(_ ok: Bool, _ msg: @autoclosure () -> String) {
    if ok { passed += 1 } else { failures += 1; print("FAIL:", msg()) }
}
func near(_ a: Double, _ b: Double, _ e: Double = 1e-6) -> Bool { abs(a - b) < e }

func vid(_ d: Double, src: Double = 30) -> Clip {
    var c = Clip(kind: .video); c.duration = d; c.srcLength = src; return c
}

// ——— المسار الرئيسيّ المغناطيسيّ ———
var p = Project()
let a = Edit.add(&p, vid(4), to: .main, at: 0)
let b = Edit.add(&p, vid(3), to: .main, at: 99)
check(p.main.clips.count == 2, "مقطعين بالرئيسيّ")
check(near(Edit.clip(p, b)!.start, 4), "الثاني يبدي بعد الأوّل")
check(near(p.duration, 7), "الطول 7")

// إضافة بالنصّ تنحطّ بعد المقطع الحاليّ
let c = Edit.add(&p, vid(2), to: .main, at: 1)
check(p.main.clips.map(\.id) == [a, c, b], "الإضافة بعد المقطع اللي تحت المؤشّر")
check(near(Edit.clip(p, b)!.start, 6), "الأخير انزاح")

// ——— القصّ ———
var q = Project()
var v = vid(10, src: 60); v.srcIn = 5
let vid1 = Edit.add(&q, v, to: .main, at: 0)
let second = Edit.split(&q, vid1, at: 4)!
let s1 = Edit.clip(q, vid1)!, s2 = Edit.clip(q, second)!
check(near(s1.duration, 4) && near(s2.duration, 6), "القصّ 4 + 6")
check(near(s2.srcIn, 9), "المصدر للنصّ الثاني يبدي 9 (\(s2.srcIn))")
check(near(s2.start, 4), "الثاني يبدي 4")
check(Edit.split(&q, vid1, at: 0.05) == nil, "قصّ قريب من الحافّة مرفوض")

// القصّ مع السرعة
var r = Project()
var fast = vid(5, src: 60); fast.speed = 2
let fid = Edit.add(&r, fast, to: .main, at: 0)
let f2 = Edit.split(&r, fid, at: 2)!
check(near(Edit.clip(r, f2)!.srcIn, 4), "بسرعة 2× المصدر يتقدّم الضعف")

// ——— التشذيب ———
var t = Project()
var tv = vid(10, src: 12); tv.srcIn = 1
let tid = Edit.add(&t, tv, to: .main, at: 0)
Edit.trimEnd(&t, tid, to: 50)
check(near(Edit.clip(t, tid)!.duration, 11), "النهاية ما تتعدّى الملفّ (\(Edit.clip(t, tid)!.duration))")
Edit.trimStart(&t, tid, to: -5)
check(near(Edit.clip(t, tid)!.srcIn, 0), "البداية ما ترجع قبل الصفر")
check(near(Edit.clip(t, tid)!.duration, 12), "رجع لكلّ الملفّ")
Edit.trimStart(&t, tid, to: 3)
check(near(Edit.clip(t, tid)!.srcIn, 3) && near(Edit.clip(t, tid)!.duration, 9), "قصّ 3 من البداية")
check(near(Edit.clip(t, tid)!.start, 0), "الرئيسيّ يبقى يبدي من الصفر")

// ——— المسارات الحرّة ———
var o = Project()
_ = Edit.add(&o, vid(10), to: .main, at: 0)
var txt = Clip(kind: .text); txt.duration = 3; txt.text = "هلا"
let t1 = Edit.add(&o, txt, to: .text, at: 2)
let t2 = Edit.add(&o, txt, to: .text, at: 3)
check(o.tracks.filter { $0.kind == .text }.count == 2, "نصّين متداخلين ⇒ مسارين")
let t3 = Edit.add(&o, txt, to: .text, at: 6)
check(Edit.locate(o, t3)!.track == Edit.locate(o, t1)!.track, "نصّ ما يتداخل يرجع للمسار الأوّل")
Edit.move(&o, t2, to: -4)
check(near(Edit.clip(o, t2)!.start, 0), "التحريك ما ينزل تحت الصفر")
Edit.delete(&o, t2)
check(o.tracks.filter { $0.kind == .text }.count == 1, "مسار فارغ ينشال")
Edit.trimStart(&o, t3, to: 7)
check(near(Edit.clip(o, t3)!.start, 7) && near(Edit.clip(o, t3)!.duration, 2), "تشذيب بداية نصّ حرّ")

// ——— السرعة ———
var sp = Project()
let sid = Edit.add(&sp, vid(10, src: 100), to: .main, at: 0)
Edit.setSpeed(&sp, sid, 2)
check(near(Edit.clip(sp, sid)!.duration, 5), "سرعة 2× تنصّف الطول")
Edit.setSpeed(&sp, sid, 0.5)
check(near(Edit.clip(sp, sid)!.duration, 20), "سرعة 0.5× تضاعف الطول (\(Edit.clip(sp, sid)!.duration))")

// ——— الترتيب والتكرار ———
var ro = Project()
let x1 = Edit.add(&ro, vid(1), to: .main, at: 0)
let x2 = Edit.add(&ro, vid(2), to: .main, at: 9)
let x3 = Edit.add(&ro, vid(3), to: .main, at: 9)
Edit.reorder(&ro, from: 2, to: 0)
check(ro.main.clips.map(\.id) == [x3, x1, x2], "إعادة الترتيب")
check(near(Edit.clip(ro, x2)!.start, 4), "بعد الترتيب الأوقات تنحسب من جديد")
let dup = Edit.duplicate(&ro, x1)!
check(ro.main.clips.count == 4 && ro.main.clips[2].id == dup, "التكرار يجي بعد الأصل")
Edit.move(&ro, x3, to: 100)
check(ro.main.clips.last?.id == x3, "السحب للآخر بالرئيسيّ")

// ——— الالتصاق والشرائح ———
check(near(Edit.snap(4.07, to: [0, 4, 9], within: 0.1), 4), "يلتصق بالحافّة")
check(near(Edit.snap(4.5, to: [0, 4, 9], within: 0.1), 4.5), "بعيد ما يلتصق")
var sl = Project()
_ = Edit.add(&sl, vid(4), to: .main, at: 0)
_ = Edit.add(&sl, vid(4), to: .main, at: 9)
var ov = vid(2); ov.kind = .image
_ = Edit.add(&sl, ov, to: .overlay, at: 3)
let cuts = Edit.slices(sl)
check(cuts.count == 4, "شرائح: 0-3,3-4,4-5,5-8 (\(cuts))")
check(cuts.allSatisfy { $0.1 > $0.0 }, "كلّ شريحة لها طول")
check(Edit.clock(65.4) == "1:05.4", "الوقت المقروء \(Edit.clock(65.4))")

// ——— الترجمة ———
let words: [Clip.Word] = [("هلا", 0.0, 0.3), ("بيكم", 0.35, 0.7), ("بدورلي", 0.75, 1.2), ("اليوم", 1.25, 1.5), ("عدنا", 1.55, 1.8), ("فلم.", 1.85, 2.1), ("بعد", 3.5, 3.8), ("السكتة", 3.85, 4.3)]
    .map { Clip.Word(s: $0.1, e: $0.2, w: $0.0) }
let ls = Captions.lines(words, maxWords: 4, maxChars: 26)
check(ls.count == 3, "ثلاث سطور (\(ls.map(\.text)))")
check(ls[0].words.count == 4, "السطر الأوّل 4 كلمات")
check(ls[1].text.hasSuffix("فلم."), "النقطة تنهي السطر")
check(ls[2].text == "بعد السكتة", "السكتة تبدي سطر جديد")
let sp2 = Captions.spread("واحد اثنين ثلاثة", s: 1, e: 4)
check(sp2.count == 3 && near(sp2.first!.s, 1) && near(sp2.last!.e, 4), "توزيع الكلمات على الوقت")
let srt = Captions.srt(ls)
check(srt.contains("00:00:00,000 --> ") && srt.contains("\n2\n"), "ملفّ SRT")
let cc = Captions.clips(ls, style: TextStyle())
check(cc.count == 3 && near(cc[0].words.first!.s, 0), "مقاطع الترجمة بوقت نسبيّ")

// ——— القوالب ———
check(Set(Templates.all.map(\.id)).count == Templates.all.count, "معرّفات القوالب فريدة")
for tp in Templates.all {
    check(!tp.scenes.isEmpty && tp.duration >= 2, "قالب \(tp.id) له مشاهد")
    for s in tp.scenes { check(Templates.sceneIds.contains(s.0), "مشهد معروف \(s.0) بقالب \(tp.id)") }
}
let nm = Templates.project(Templates.byId("new-movie")!, values: ["title": "الحارس"], images: ["poster": ["p.jpg"]])
check(nm.name == "الحارس", "اسم المشروع من العنوان")
check(nm.main.clips.count == 3 && nm.main.clips[1].images == ["p.jpg"], "صور القالب توصل للمشاهد")
check(nm.tracks.contains { $0.kind == .audio }, "القالب بيه موسيقى")
check(near(nm.tracks.flatMap(\.clips).first { $0.file.hasPrefix("lib:m_") }!.duration, nm.main.end), "الموسيقى بطول الفيديو")
check(nm.main.clips.last!.transition == .cut, "آخر مشهد بلا انتقال")

// ——— قوالب v2: الأصوات والتوقيت ———
check(SoundLib.sfx.count >= 100 && SoundLib.music.count >= 8, "مكتبة الأصوات مليانة")
check(Set((SoundLib.sfx + SoundLib.music).map(\.id)).count == SoundLib.sfx.count + SoundLib.music.count, "معرّفات الأصوات فريدة")
for s in SoundLib.sfx { check(SoundLib.sfxCats.contains(s.cat), "صنف معروف للصوت \(s.id)") }
check(Templates.all.count >= 30, "قوالب كثيرة \(Templates.all.count)")
check(Templates.trends.count >= 10, "قوالب ترند")
check(Templates.byId("duck-count") != nil && Templates.byId("duck-walk") != nil, "قوالب البطّة موجودة")
for tp in Templates.all {
    check(tp.music.isEmpty || SoundLib.find(tp.music) != nil, "موسيقى معروفة بقالب \(tp.id)")
    check(Palette.all.contains { $0.id == tp.pal }, "ألوان معروفة بقالب \(tp.id)")
    check(Fonts.all.contains { $0.id == tp.font }, "خطّ معروف بقالب \(tp.id)")
    let pr = Templates.project(tp, values: [:], images: [:])
    check(near(pr.duration, tp.duration, 0.01), "طول مشروع \(tp.id)")
    for t in pr.tracks where t.kind == .audio {
        let cs = t.clips.sorted { $0.start < $1.start }
        for i in 1..<max(1, cs.count) { check(cs[i].start >= cs[i - 1].end - 0.001, "مؤثّرات \(tp.id) ما تتداخل بنفس المسار") }
        for c in cs where c.file.hasPrefix("lib:") { check(SoundLib.find(String(c.file.dropFirst(4))) != nil, "صوت موجود \(c.file)") }
    }
    for c in pr.tracks.flatMap(\.clips) where c.kind == .scene {
        for q in Templates.cues(c.scene, dur: c.duration, params: c.params) { check(SoundLib.find(q.id) != nil, "مؤثّر معروف \(q.id) بمشهد \(c.scene)") }
    }
    if tp.video {
        check(pr.tracks.first?.kind == .main && pr.tracks.contains { $0.kind == .overlay }, "قالب فيديو \(tp.id) له طبقة فوق الأساس")
        check(pr.tracks.first { $0.kind == .overlay }!.clips.allSatisfy { $0.params["clear"] == "1" }, "مشاهد \(tp.id) شفّافة")
    }
}
let dk = Templates.project(Templates.byId("duck-count")!, values: ["count": "7"], images: [:])
let quacks = dk.tracks.filter { $0.kind == .audio }.flatMap(\.clips).filter { $0.file.hasPrefix("lib:sfx_quack") && $0.file != "lib:sfx_quacks" }
check(quacks.count == 7, "كلّ بطّة إلها كواك \(quacks.count)")
check(Templates.duckCount(["count": "99"]) == 24 && Templates.duckCount([:]) == 9, "حدود عدد البطّات")
let dt = Templates.duckTimes(9, dur: 7.6)
check(dt.count == 9 && dt.last! < 7.6 - 0.3 && zip(dt, dt.dropFirst()).allSatisfy { $0 < $1 }, "توقيت البطّات متصاعد وداخل المشهد")
let pv = Templates.project(Templates.byId("pov")!, values: [:], images: [:], video: ("v.mp4", 9.5))
check(near(pv.duration, 9.5, 0.01) && pv.main.clips.first?.kind == .video, "قالب الفيديو يمتدّ على طول فيديوك")
check(FontKind.lalezar.bundled == "Lalezar" && FontKind.system.bundled == nil, "خطوط مضمّنة بالنصوص")

// ——— الموسيقى ———
for m in [Mood.energetic, .cinematic, .calm, .suspense] {
    let pcm = Synth.render(m, seconds: 2)
    check(pcm.count == Int(2 * Synth.rate) * 2, "طول العيّنات \(m)")
    let peak = pcm.map { abs($0) }.max() ?? 0
    check(peak > 0.05 && peak <= 1, "الموسيقى مسموعة وما تتشبّع \(m) \(peak)")
}
check(Synth.render(.none, seconds: 1).allSatisfy { $0 == 0 }, "بلا موسيقى = سكوت")

// ——— الحفظ ———
let data = try! JSONEncoder().encode(nm)
let back = try! JSONDecoder().decode(Project.self, from: data)
check(back.tracks == nm.tracks && back.id == nm.id && back.ratio == nm.ratio, "المشروع يرجع مثل ما هو بعد الحفظ")

print("reels: \(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
