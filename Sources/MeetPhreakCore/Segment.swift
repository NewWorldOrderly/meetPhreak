import Foundation

public enum Speaker: String, Codable {
    case you = "You"       // the microphone track
    case them = "Them"     // system audio: everyone else on the call
}

public struct Segment: Codable, Equatable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var speaker: Speaker
    public var text: String

    public init(start: TimeInterval, end: TimeInterval, speaker: Speaker, text: String) {
        self.start = start; self.end = end; self.speaker = speaker; self.text = text
    }
}

public enum Merge {
    /// Placeholder text whisper emits for silence or noise; never useful in a transcript.
    static let noise: Set<String> = ["[BLANK_AUDIO]", "[SILENCE]", "[MUSIC]", "[NOISE]", "(silence)"]

    /// Phrases whisper invents from its video training data when the audio is quiet.
    static let artifacts = ["thanks for watching", "thank you for watching", "subtitles by the amara",
                            "please subscribe", "like and subscribe"]

    /// Lowercased words without punctuation, for comparing text across tracks.
    public static func words(_ text: String) -> [String] {
        text.lowercased()
            .map { $0.isLetter || $0.isNumber || $0 == "'" || $0 == "’" ? $0 : " " }
            .reduce(into: "") { $0.append($1) }
            .split(separator: " ").map(String.init)
    }

    /// Trims, drops silence markers and known artifacts, and collapses a line whisper repeated 3+ times in a row.
    public static func clean(_ segments: [Segment]) -> [Segment] {
        var out: [Segment] = []
        for var s in segments.sorted(by: { $0.start < $1.start }) {
            s.text = s.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = words(s.text).joined(separator: " ")
            if s.text.isEmpty || noise.contains(s.text) || key.isEmpty { continue }
            if artifacts.contains(where: { key.contains($0) }) { continue }
            out.append(s)
        }
        // a run of two is plausible speech; three or more is a looping hallucination, so keep one
        var result: [Segment] = []
        var i = 0
        while i < out.count {
            var j = i
            while j + 1 < out.count, words(out[j + 1].text) == words(out[i].text) { j += 1 }
            result.append(out[i])
            if j - i == 1 { result.append(out[j]) }
            i = j + 1
        }
        return result
    }

    /// On speakers, the microphone hears the call. Drops "You" lines whose word pairs mostly appear in
    /// the "Them" track around the same time; the call-audio copy is the cleaner one.
    public static func removeEcho(you: [Segment], them: [Segment],
                                  tolerance: TimeInterval = 3, threshold: Double = 0.5) -> [Segment] {
        func pairs(_ w: [String]) -> [String] { zip(w, w.dropFirst()).map { "\($0) \($1)" } }
        return you.filter { y in
            let yp = pairs(words(y.text))
            guard yp.count >= 2 else { return true }          // too short to judge: keep
            let nearby = them.filter { $0.end + tolerance >= y.start && $0.start - tolerance <= y.end }
            guard !nearby.isEmpty else { return true }
            let known = Set(nearby.flatMap { pairs(words($0.text)) })
            let shared = yp.filter { known.contains($0) }.count
            return Double(shared) / Double(yp.count) < threshold
        }
    }

    public static func merge(_ a: [Segment], _ b: [Segment]) -> [Segment] {
        let all = clean(a.filter { $0.speaker == .you }) + clean(b.filter { $0.speaker == .you })
            + clean(a.filter { $0.speaker == .them }) + clean(b.filter { $0.speaker == .them })
        let them = all.filter { $0.speaker == .them }
        let you = removeEcho(you: all.filter { $0.speaker == .you }, them: them)
        return (you + them).sorted {
            $0.start != $1.start ? $0.start < $1.start : $0.speaker.rawValue < $1.speaker.rawValue
        }
    }

    /// Joins consecutive segments from the same speaker when the pause between them is short.
    public static func coalesce(_ segments: [Segment], maxGap: TimeInterval = 3) -> [Segment] {
        var out: [Segment] = []
        for s in segments {
            if var last = out.last, last.speaker == s.speaker, s.start - last.end <= maxGap {
                last.end = max(last.end, s.end)
                last.text += " " + s.text
                out[out.count - 1] = last
            } else {
                out.append(s)
            }
        }
        return out
    }
}
