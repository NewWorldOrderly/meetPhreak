import AVFoundation

/// Converts microphone buffers of any format (it changes when a headset connects or disconnects) to the one
/// format the mic file is written in: 16 kHz mono float. That keeps the file valid across device changes,
/// and 16 kHz mono is what the transcription engine wants anyway.
public final class MicConverter {
    public static let outputFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                                   channels: 1, interleaved: false)!
    private let converter: AVAudioConverter?     // nil when the input is already in the output format
    private let inputRate: Double

    public init?(from input: AVAudioFormat) {
        guard input.sampleRate > 0, input.channelCount > 0 else { return nil }
        inputRate = input.sampleRate
        if input.sampleRate == Self.outputFormat.sampleRate, input.channelCount == 1,
           input.commonFormat == .pcmFormatFloat32 {
            converter = nil                       // AVAudioConverter drops frames when it has nothing to convert
        } else {
            guard let c = AVAudioConverter(from: input, to: Self.outputFormat) else { return nil }
            converter = c
        }
    }

    public func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let converter else { return buffer.frameLength > 0 ? buffer : nil }
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * Self.outputFormat.sampleRate / inputRate) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: Self.outputFormat, frameCapacity: capacity) else { return nil }
        var supplied = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if supplied { status.pointee = .noDataNow; return nil }
            supplied = true; status.pointee = .haveData; return buffer
        }
        return (error == nil && out.frameLength > 0) ? out : nil
    }
}
