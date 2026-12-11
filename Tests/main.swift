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
check(Formatting.srtTime(3.5) == "00:00:03,500", "srt time")

let m = Merge.merge([seg(5, 6, .you, " Hi "), seg(0, 1, .you, "[BLANK_AUDIO]")], [seg(2, 4, .them, "Hello")])
check(m.map(\.text) == ["Hello", "Hi"] && m.map(\.speaker) == [.them, .you], "merge orders by time, drops silence, trims")

let c = Merge.coalesce([seg(0, 1, .you, "a"), seg(2, 3, .you, "b"), seg(10, 11, .you, "c"), seg(11, 12, .them, "d")])
check(c.map(\.text) == ["a b", "c", "d"], "coalesce joins short gaps only")

let s = [seg(0, 2, .you, "Hi"), seg(3, 5, .them, "Hello")]
let md = Formatting.markdown(s, title: "T", duration: 5)
check(md.contains("**[00:00:00] You:** Hi") && md.contains("**[00:00:03] Them:** Hello"), "markdown")
check(Formatting.srt(s).contains("2\n00:00:03,000 --> 00:00:05,000\nThem: Hello"), "srt")
check(Formatting.plainText(s).hasPrefix("[00:00:00] You: Hi\n"), "plain text")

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
check(Formatting.markdown(s, title: "T", duration: 5, date: "2026-12-11 14:02").contains("Date: 2026-12-11 14:02\nDuration"), "markdown date line")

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

UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.environment["MEETPHREAK_SUITE"]!)
exit(failures == 0 ? 0 : 1)
