import AVFoundation
import Foundation
setenv("MEETPHREAK_SUITE", "test.meetphreak.\(UUID().uuidString)", 1)   // never touch the real app's settings

// Minimal test runner: SwiftPM and XCTest are not dependable on a Command Line Tools-only Mac.
// Compiled together with Sources/MeetPhreakCore by scripts/test.sh.
var failures = 0
func check(_ cond: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    if cond() { print("ok   \(name)") } else { print("FAIL \(name) (line \(line))"); failures += 1 }
}
func seg(_ s: Double, _ e: Double, _ who: Speaker, _ t: String) -> Segment {
    Segment(start: s, end: e, speaker: who, text: t)
}

check(Formatting.hms(3723) == "01:02:03", "hms")

let m = Merge.merge([seg(5, 6, .you, " Hi "), seg(0, 1, .you, "[BLANK_AUDIO]")], [seg(2, 4, .them, "Hello")])
check(m.map(\.text) == ["Hello", "Hi"] && m.map(\.speaker) == [.them, .you], "merge orders by time, drops silence, trims")

let c = Merge.coalesce([seg(0, 1, .you, "a"), seg(2, 3, .you, "b"), seg(10, 11, .you, "c"), seg(11, 12, .them, "d")])
check(c.map(\.text) == ["a b", "c", "d"], "coalesce joins short gaps only")

let s = [seg(0, 2, .you, "Hi"), seg(3, 5, .them, "Hello")]
let doc = Formatting.transcript(s, title: "Weekly sync", duration: 5, date: "2026-12-11 14:02",
                                labels: Formatting.Labels(you: "Bryan"))
check(doc.hasPrefix("# Weekly sync\n\nDate: 2026-12-11 14:02\nDuration: 00:00:05\n"), "transcript header")
check(doc.contains("Participants: Bryan (microphone); Others (everyone else on the call"), "transcript names participants")
check(doc.contains("\n[00:00:00] Bryan: Hi\n[00:00:03] Others: Hello\n"), "transcript turns are plain lines")
check(!doc.contains("**") && !doc.contains("You:"), "no markdown bold and no ambiguous 'You'")

let json = #"{"transcription":[{"offsets":{"from":1000,"to":2500},"text":" Hello there"}]}"#
let parsed = try! WhisperRunner.parse(json: Data(json.utf8), speaker: .you, offset: 0.5)
check(parsed == [seg(1.5, 3.0, .you, " Hello there")], "whisper JSON parse applies track offset")
check((try? WhisperRunner.parse(json: Data("{}".utf8), speaker: .you, offset: 0)) == nil, "bad whisper JSON throws")

let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: tmp) }
let a = try! Paths.uniqueFolder(in: tmp, name: "x")
let b = try! Paths.uniqueFolder(in: tmp, name: "x")
check(a.lastPathComponent == "x" && b.lastPathComponent == "x-2", "unique folder adds suffix")

check(Paths.safeTitle("  Q4 / budget: review?  ") == "Q4 budget review", "safeTitle strips path characters")
check(Paths.safeTitle("../../etc") == "etc", "safeTitle blocks leading dots")
check(Paths.safeTitle(String(repeating: "x", count: 200)).count == 80, "safeTitle caps length")
let d = Date(timeIntervalSince1970: 0)
check(Paths.folderName(for: d, title: "  ").count == Paths.folderName(for: d).count, "blank title keeps the plain date name")
check(Paths.folderName(for: d, title: "Sync").hasSuffix("_" + Paths.folderName(for: d).split(separator: "_").last! + " Sync"), "title is appended after the date")

check(Pipeline.isTooShort(15) && Pipeline.isTooShort(3) && !Pipeline.isTooShort(15.5), "15 seconds or less is too short")
let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try! FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
FileManager.default.createFile(atPath: scratch.appendingPathComponent("you.caf").path, contents: Data([1]))
check(!Pipeline.discardIfTooShort(duration: 60, deleting: [scratch]) && FileManager.default.fileExists(atPath: scratch.path), "long recording is kept")
check(Pipeline.discardIfTooShort(duration: 10, deleting: [scratch]) && !FileManager.default.fileExists(atPath: scratch.path), "short recording is deleted")

let chosen = FileManager.default.temporaryDirectory.appendingPathComponent("mp-chosen-\(UUID().uuidString)")
try! FileManager.default.createDirectory(at: chosen, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: chosen) }
check(Paths.meetingsDirIsDefault, "default location when nothing is chosen")
check(Paths.isUsableFolder(chosen) && !Paths.isUsableFolder(chosen.appendingPathComponent("nope")), "folder must exist to be usable")
Paths.setMeetingsDir(chosen)
check(Paths.meetingsDir.path == chosen.path && !Paths.meetingsDirIsDefault, "chosen location is used")
check(Paths.recentMeetingsDirs.first?.path == chosen.path, "chosen location is remembered as recent")
Paths.setMeetingsDir(nil)
check(Paths.meetingsDirIsDefault && Paths.recentMeetingsDirs.count == 1, "reset returns to default and keeps the recent")
Paths.setMeetingsDir(Paths.defaultMeetingsDir)
check(Paths.recentMeetingsDirs.count == 1, "choosing the default is not added to recents")

// Mic conversion: whatever the input device's format, the output is always 16 kHz mono with the audio intact.
func tone(rate: Double, channels: AVAudioChannelCount, seconds: Double) -> AVAudioPCMBuffer {
    let fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: channels, interleaved: false)!
    let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(rate * seconds))!
    buf.frameLength = buf.frameCapacity
    for c in 0..<Int(channels) { for i in 0..<Int(buf.frameLength) {
        buf.floatChannelData![c][i] = 0.5 * Float(sin(2 * Double.pi * 440 * Double(i) / rate)) } }
    return buf
}
for (rate, ch) in [(48_000.0, 1), (44_100.0, 2), (24_000.0, 1), (16_000.0, 1), (8_000.0, 1)] {
    // The mic delivers a continuous stream of chunks; nothing may be lost along the way.
    let chunk = tone(rate: rate, channels: AVAudioChannelCount(ch), seconds: 4096 / rate)
    let conv = MicConverter(from: chunk.format)
    var total = 0, rms = 0.0, count = 0
    for _ in 0..<20 {
        guard let out = conv?.convert(chunk) else { continue }
        total += Int(out.frameLength)
        let d = out.floatChannelData![0]
        for i in 0..<Int(out.frameLength) { rms += Double(d[i] * d[i]); count += 1 }
    }
    let expected = 20.0 * 4096 * 16_000 / rate
    check(conv != nil && abs(Double(total) - expected) < 800 && (rms / Double(max(count, 1))).squareRoot() > 0.25,
          "mic \(Int(rate)) Hz x\(ch): 20 chunks stay 16 kHz mono with no lost audio (\(total) of \(Int(expected)))")
}

// Recovery of interrupted recordings
func makeCaf(_ url: URL, seconds: Double) {
    let fmt = MicConverter.outputFormat
    let f = try! AVAudioFile(forWriting: url, settings: fmt.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(16_000 * seconds))!
    b.frameLength = b.frameCapacity
    try! f.write(from: b)
}
let root = FileManager.default.temporaryDirectory.appendingPathComponent("mp-rec-\(UUID().uuidString)")
defer { try? FileManager.default.removeItem(at: root) }
let fm = FileManager.default
let recA = root.appendingPathComponent("2026-12-11_1411"), recB = root.appendingPathComponent("2026-12-11_1500")
let recC = root.appendingPathComponent("2026-12-10_0900"), recD = root.appendingPathComponent("2026-12-12_0800")
for d in [recA, recB, recC, recD] { try! fm.createDirectory(at: d, withIntermediateDirectories: true) }
makeCaf(recA.appendingPathComponent("you.caf"), seconds: 2); makeCaf(recA.appendingPathComponent("them.caf"), seconds: 2)
Recovery.write(SessionInfo(startedAt: Date(), duration: 125, title: "Sync",
                           tracks: [.init(file: "them.caf", speaker: .them, startOffset: 0.4)]), to: recA)
makeCaf(recC.appendingPathComponent("them.caf"), seconds: 1)          // no session.json: date comes from the name
makeCaf(recD.appendingPathComponent("you.caf"), seconds: 1)           // the recording in progress
let found = Recovery.pending(in: root, excluding: recD)               // recB has no audio at all
check(found.count == 2, "only folders with audio are pending, the active one is excluded")
check(found.first?.id == "2026-12-11_1411" && found.first?.title == "Sync" && found.first?.duration == 125, "session info is used")
check(found.first?.tracks.first { $0.speaker == .them }?.startOffset == 0.4 && found.first?.tracks.count == 2, "track offsets are restored")
check(found.last?.id == "2026-12-10_0900" && found.last?.tracks.map(\.speaker) == [.them]
      && abs(found.last!.duration - 1) < 0.1, "no session.json: duration measured, date from folder name")
Recovery.setTitle("Renamed", in: recA)
check(Recovery.read(from: recA)?.title == "Renamed", "title can be updated for a retry")

UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.environment["MEETPHREAK_SUITE"]!)
// Echo removal, using the real text from a speaker-and-mic test (the clip played out loud, mic heard it).
let them2 = [seg(30, 33, .them, "You get one call. Uno. Understand?"),
             seg(60, 85, .them, "Hello, operator services. Hello, operator? I'm having trouble dialing a number. What number please? 555-4202. Hey, it's me. Freak? I'm freaking. He gave me the disc with the file he copied, and now I'm in jail. And this stuff I didn't even do, like, get this, inserting some virus called Da Vinci? And they keep asking about you guys."),
             seg(89, 93, .them, "You think they're going to bust us? Yeah. You better figure out what's on that disc, because we're being framed. It's in that place where I put that thing that time.")]
let you2 = [seg(0, 28, .you, "Okay, I'm testing out the recording here on Meet Freak, a new app that I created."),
            seg(57, 60, .you, "He is doing his phone call."),
            seg(85, 89, .you, "We're going to do like, get this, inserting some virus called Da Vinci, and they keep asking about you guys."),
            seg(93, 100, .you, "because we're being framed. It's in that place where I put that thing that time.")]
let kept = Merge.removeEcho(you: you2, them: them2).map(\.text)
check(kept.count == 2 && kept[0].hasPrefix("Okay, I'm testing") && kept[1] == "He is doing his phone call.", "echo lines dropped, real speech kept")
check(Merge.removeEcho(you: [seg(10, 12, .you, "Yeah I agree with that plan")], them: [seg(10, 14, .them, "We should ship it on Friday after testing")]).count == 1, "talking over each other is not echo")
check(Merge.removeEcho(you: [seg(10, 11, .you, "Yeah")], them: [seg(10, 14, .them, "Yeah")]).count == 1, "very short lines are kept")

// Whisper artifacts
check(Merge.clean([seg(0, 1, .them, "Thanks for watching!"), seg(2, 3, .them, "Real words here")]).count == 1, "video artifact removed")
check(Merge.clean((0..<5).map { seg(Double($0), Double($0) + 1, .them, "Thank you.") }).count == 1, "looping repeats collapse to one")
check(Merge.clean([seg(0, 1, .you, "Okay."), seg(2, 3, .you, "Okay.")]).count == 2, "two repeats are real speech")

// Names
check(Paths.userName == "Me" && !Paths.hasUserName, "name defaults to Me until set")
Paths.setUserName("  Bryan: D\n ")
check(Paths.userName == "Bryan D" && Paths.hasUserName, "name is cleaned and stored")

exit(failures == 0 ? 0 : 1)
