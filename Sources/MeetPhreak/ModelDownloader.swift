import CryptoKit
import Foundation

/// Downloads the speech model on first launch (1.5 GB, once) and checks it against a known SHA-256.
@MainActor
final class ModelDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    enum State: Equatable {
        case checking, ready
        case downloading(Double)
        case verifying
        case failed(String)
    }

    nonisolated static let url = URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin")!
    nonisolated static let sha256 = "1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69"
    nonisolated static let size: Int64 = 1_624_555_275

    @Published private(set) var state: State = .checking
    private var session: URLSession?

    var isReady: Bool { state == .ready }

    nonisolated private static var partURL: URL { Paths.modelPath.appendingPathExtension("part") }

    nonisolated private static func modelIsPresent() -> Bool {
        let attrs = try? FileManager.default.attributesOfItem(atPath: Paths.modelPath.path)
        return (attrs?[.size] as? Int64) == size
    }

    /// Call at launch and for "Retry". Does nothing if the model is already there.
    func start() {
        if Self.modelIsPresent() { state = .ready; return }
        if case .downloading = state { return }
        state = .downloading(0)
        try? FileManager.default.createDirectory(at: Paths.modelPath.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: Self.partURL)
        let s = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        session = s
        s.downloadTask(with: Self.url).resume()
    }

    // MARK: URLSessionDownloadDelegate (called off the main thread)

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData _: Int64, totalBytesWritten written: Int64,
                                totalBytesExpectedToWrite _: Int64) {
        let fraction = min(1, Double(written) / Double(Self.size))
        Task { @MainActor in self.state = .downloading(fraction) }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        // The temp file is deleted when this returns, so move it right away.
        let part = Self.partURL
        do {
            if let http = downloadTask.response as? HTTPURLResponse, http.statusCode != 200 {
                throw NSError(domain: "meetPhreak", code: http.statusCode,
                              userInfo: [NSLocalizedDescriptionKey: "The download server answered \(http.statusCode)."])
            }
            try? FileManager.default.removeItem(at: part)
            try FileManager.default.moveItem(at: location, to: part)
        } catch {
            Task { @MainActor in self.state = .failed(error.localizedDescription) }
            return
        }
        Task { @MainActor in self.state = .verifying }
        Task.detached(priority: .utility) {
            do {
                guard try Self.sha256Hex(of: part) == Self.sha256 else {
                    try? FileManager.default.removeItem(at: part)
                    throw NSError(domain: "meetPhreak", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded model failed its integrity check. Please retry."])
                }
                try? FileManager.default.removeItem(at: Paths.modelPath)
                try FileManager.default.moveItem(at: part, to: Paths.modelPath)
                await MainActor.run { self.state = .ready }
            } catch {
                await MainActor.run { self.state = .failed(error.localizedDescription) }
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        Task { @MainActor in
            if case .verifying = self.state { return }
            self.state = .failed("Couldn't download the speech model: \(error.localizedDescription)")
        }
    }

    nonisolated private static func sha256Hex(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 8 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
