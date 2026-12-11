import Foundation

// meetphreak-cli transcribe [--you FILE] [--them FILE] [--title TEXT]
// Runs the same pipeline as the app on existing audio files. Source files are never deleted.
var tracks: [RecordedTrack] = []
var title: String?
var args = CommandLine.arguments.dropFirst()
guard args.first == "transcribe" else {
    print("usage: meetphreak-cli transcribe [--you FILE] [--them FILE]"); exit(2)
}
args = args.dropFirst()
while let flag = args.first {
    args = args.dropFirst()
    guard let path = args.first else { break }
    args = args.dropFirst()
    switch flag {
    case "--you": tracks.append(RecordedTrack(url: URL(fileURLWithPath: path), speaker: .you))
    case "--them": tracks.append(RecordedTrack(url: URL(fileURLWithPath: path), speaker: .them))
    case "--title": title = path
    default: print("unknown flag \(flag)"); exit(2)
    }
}
guard !tracks.isEmpty else { print("give at least one of --you / --them"); exit(2) }

do {
    let runner = try WhisperRunner()
    let work = FileManager.default.temporaryDirectory.appendingPathComponent("meetphreak-cli-\(UUID().uuidString)")
    let folder = try Pipeline.run(tracks: tracks, startedAt: Date(), duration: nil, title: title, runner: runner, workDir: work)
    print(folder.path)
} catch {
    FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8)); exit(1)
}
