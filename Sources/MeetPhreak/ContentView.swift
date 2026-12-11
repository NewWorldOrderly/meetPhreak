import SwiftUI

struct ContentView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 16) {
            Text(clock(model.elapsed))
                .font(.system(size: 44, weight: .light, design: .monospaced))
                .foregroundStyle(model.phase == .recording ? .red : .primary)

            Button(action: model.toggle) {
                Label(buttonTitle, systemImage: model.phase == .recording ? "stop.circle.fill" : "record.circle")
                    .font(.title3).frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(model.phase == .recording ? .red : .accentColor)
            .disabled(model.phase == .transcribing)

            Text("Shortcut: ⌃⌥⌘R").font(.caption).foregroundStyle(.secondary)

            if model.phase == .transcribing {
                HStack { ProgressView().controlSize(.small); Text("Transcribing on this Mac…") }
            }
            if let n = model.notice { Text(n).foregroundStyle(.green).font(.callout) }
            if let e = model.error {
                Text(e).foregroundStyle(.red).font(.callout).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
            HStack {
                Text("Recent").font(.headline)
                Spacer()
                Button("Open folder") { NSWorkspace.shared.open(Paths.meetingsDir) }.buttonStyle(.link)
            }
            if model.recent.isEmpty {
                Text("No meetings yet.").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(model.recent) { m in
                            HStack {
                                Text(m.id).font(.system(.body, design: .monospaced))
                                Spacer()
                                Button("Transcript") { NSWorkspace.shared.open(m.transcript) }
                                Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([m.folder]) }
                            }
                        }
                    }
                }
                .frame(height: 160)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private var buttonTitle: String {
        switch model.phase {
        case .idle: return "Start recording"
        case .recording: return "Stop and transcribe"
        case .transcribing: return "Transcribing…"
        }
    }

    private func clock(_ t: TimeInterval) -> String { Formatting.hms(t) }
}
