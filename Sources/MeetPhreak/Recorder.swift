import AVFoundation
import CoreGraphics
import CoreMedia
import ScreenCaptureKit

enum RecorderError: LocalizedError {
    case micDenied, screenDenied, noDisplay, noMic
    var errorDescription: String? {
        switch self {
        case .micDenied:
            return "Microphone access is off. Enable meetPhreak in System Settings > Privacy & Security > Microphone."
        case .screenDenied:
            return "System audio access is off. Enable meetPhreak in System Settings > Privacy & Security > Screen & System Audio Recording, then quit and reopen the app."
        case .noDisplay:
            return "No display found to capture system audio from."
        case .noMic:
            return "No working microphone input was found."
        }
    }
}

struct RecordingResult {
    let startedAt: Date
    let duration: TimeInterval
    let directory: URL
    let tracks: [RecordedTrack]
}

/// Records the microphone (AVAudioEngine) and all system audio (ScreenCaptureKit) to two separate
/// files, streaming to disk as it goes so a crash loses at most the last few seconds.
final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate {
    private let engine = AVAudioEngine()
    private var stream: SCStream?
    private let sysQueue = DispatchQueue(label: "meetphreak.system-audio")
    private let lock = NSLock()

    private var micFile: AVAudioFile?
    private var sysFile: AVAudioFile?
    private var micFirst: Date?
    private var sysFirst: Date?
    private var startedAt = Date()
    private var dir = URL(fileURLWithPath: "/")
    private var micConverter: MicConverter?
    private var routeObserver: NSObjectProtocol?
    private var isRecording = false

    /// Called (on any thread) if capture dies mid-meeting, e.g. permission revoked.
    var onFailure: ((String) -> Void)?

    // MARK: permissions

    static func ensurePermissions() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: break
        case .notDetermined:
            if !(await AVCaptureDevice.requestAccess(for: .audio)) { throw RecorderError.micDenied }
        default: throw RecorderError.micDenied
        }
        // Screen recording is checked by actually trying to capture (see start); the up-front
        // preflight call can report a stale "denied" until the app restarts.
        if !CGPreflightScreenCaptureAccess() { _ = CGRequestScreenCaptureAccess() }
    }

    // MARK: start / stop

    func start(in directory: URL) async throws {
        try await Self.ensurePermissions()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        dir = directory
        startedAt = Date()
        micFirst = nil; sysFirst = nil; micFile = nil; sysFile = nil

        // System audio. Start first: it can fail on permissions, and the mic is cheap to start after.
        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            throw RecorderError.screenDenied
        }
        guard let display = content.displays.first else { throw RecorderError.noDisplay }
        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = true
        config.sampleRate = 48_000
        config.channelCount = 2
        config.width = 2; config.height = 2                       // we only want audio
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        let s = SCStream(filter: SCContentFilter(display: display, excludingWindows: []),
                         configuration: config, delegate: self)
        try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: sysQueue)
        do { try await s.startCapture() } catch { throw RecorderError.screenDenied }
        stream = s

        // Microphone. Always written as 16 kHz mono, so a headset connecting mid-call can't break the file.
        let micURL = directory.appendingPathComponent("you.caf")
        let file = try AVAudioFile(forWriting: micURL, settings: MicConverter.outputFormat.settings,
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        lock.withLock { micFile = file }
        try installMicTap()
        try engine.start()
        isRecording = true
        // The engine stops itself when the input device changes (AirPods in or out, USB mic unplugged).
        routeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.micRouteChanged()
        }
        Recovery.write(SessionInfo(startedAt: startedAt), to: directory)
    }

    private func installMicTap() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard let converter = MicConverter(from: format) else { throw RecorderError.noMic }
        lock.withLock { micConverter = converter }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            self.lock.withLock {
                guard let converted = self.micConverter?.convert(buffer) else { return }
                if self.micFirst == nil { self.micFirst = Date() }
                try? self.micFile?.write(from: converted)
            }
        }
    }

    private func micRouteChanged() {
        guard isRecording else { return }
        do {
            try installMicTap()
            if !engine.isRunning { try engine.start() }
        } catch {
            onFailure?("The microphone stopped when the audio device changed (\(error.localizedDescription)). Stop and start again to keep recording your side.")
        }
    }

    func stop() async -> RecordingResult {
        isRecording = false
        if let o = routeObserver { NotificationCenter.default.removeObserver(o); routeObserver = nil }
        if let s = stream { try? await s.stopCapture() }
        stream = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let duration = Date().timeIntervalSince(startedAt)

        // Closing the files: dropping the last reference finalizes them.
        let (mic, sys, mFirst, sFirst) = lock.withLock { () -> (Bool, Bool, Date?, Date?) in
            let r = (micFile != nil, sysFile != nil, micFirst, sysFirst)
            micFile = nil; sysFile = nil
            return r
        }
        var tracks: [RecordedTrack] = []
        if mic { tracks.append(RecordedTrack(url: dir.appendingPathComponent("you.caf"), speaker: .you,
                                             startOffset: max(0, (mFirst ?? startedAt).timeIntervalSince(startedAt)))) }
        if sys { tracks.append(RecordedTrack(url: dir.appendingPathComponent("them.caf"), speaker: .them,
                                             startOffset: max(0, (sFirst ?? startedAt).timeIntervalSince(startedAt)))) }
        Recovery.write(SessionInfo(startedAt: startedAt, duration: duration,
                                   tracks: tracks.map { .init(file: $0.url.lastPathComponent, speaker: $0.speaker, startOffset: $0.startOffset) }),
                       to: dir)
        return RecordingResult(startedAt: startedAt, duration: duration, directory: dir, tracks: tracks)
    }

    // MARK: SCStreamOutput / SCStreamDelegate

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sb.isValid, let pcm = Self.pcmBuffer(from: sb) else { return }
        lock.withLock {
            if sysFile == nil {
                sysFirst = Date()
                sysFile = try? AVAudioFile(forWriting: dir.appendingPathComponent("them.caf"),
                                           settings: pcm.format.settings,
                                           commonFormat: pcm.format.commonFormat,
                                           interleaved: pcm.format.isInterleaved)
            }
            try? sysFile?.write(from: pcm)
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onFailure?("System audio capture stopped: \(error.localizedDescription)")
    }

    private static func pcmBuffer(from sb: CMSampleBuffer) -> AVAudioPCMBuffer? {
        guard let desc = CMSampleBufferGetFormatDescription(sb),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc) else { return nil }
        var copy = asbd.pointee
        guard let format = AVAudioFormat(streamDescription: &copy) else { return nil }
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sb))
        guard frames > 0, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buf.frameLength = frames
        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(sb, at: 0, frameCount: Int32(frames),
                                                                  into: buf.mutableAudioBufferList)
        return status == noErr ? buf : nil
    }
}
