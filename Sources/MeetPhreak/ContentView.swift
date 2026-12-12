import SwiftUI

/// Timer, big record button and status. Shared by the main window and the menu bar popover.
struct RecorderPanel: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        if model.needsName { NamePrompt() } else { recorder }
    }

    private var recorder: some View {
        VStack(spacing: 14) {
            Text(Formatting.hms(model.elapsed))
                .font(.system(size: 44, weight: .light, design: .monospaced))
                .foregroundStyle(model.phase == .recording ? Theme.hot : Theme.yellow)
                .shadow(color: (model.phase == .recording ? Theme.hot : Theme.magenta).opacity(0.8), radius: 8)

            TextField("Meeting title (optional)", text: $model.title)
                .textFieldStyle(.plain)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.white)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.magenta.opacity(0.6), lineWidth: 1))
                .disabled(model.phase == .transcribing)
                .onSubmit { }

            Button(action: model.toggle) {
                Label(title, systemImage: model.phase == .recording ? "stop.fill" : "record.circle")
            }
            .buttonStyle(NeonButtonStyle(recording: model.phase == .recording))
            .disabled(model.phase == .transcribing || (model.phase == .idle && !model.canStart))
            .opacity(model.phase == .idle && !model.canStart ? 0.45 : 1)

            ModelStatus()

            Text("Shortcut  ⌃⌥⌘R").font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.magenta)

            // A quiet reminder only: no dialog, no checkbox, nothing to dismiss. Never blocks recording.
            if model.phase == .idle {
                Text("Tell everyone on the call you're recording.")
                    .font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.42))
                    .help("Some places require everyone's consent to record a call.")
            }

            if model.phase == .transcribing {
                HStack { ProgressView().controlSize(.small).tint(Theme.yellow)
                         Text("Transcribing on this Mac…") }
                    .foregroundStyle(Theme.yellow).font(.callout)
            }
            if let n = model.notice { Text(n).foregroundStyle(Theme.yellow).font(.callout) }
            if let e = model.error {
                Text(e).foregroundStyle(Theme.hot).font(.callout).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var title: String {
        switch model.phase {
        case .idle: return "START RECORDING"
        case .recording: return "STOP + TRANSCRIBE"
        case .transcribing: return "TRANSCRIBING…"
        }
    }
}

/// Recordings whose transcription failed or was interrupted. The audio is kept so nothing is lost.
struct UnfinishedList: View {
    @EnvironmentObject var model: AppModel
    @State private var confirming: String?

    var body: some View {
        if !model.unfinished.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("UNFINISHED RECORDINGS").font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Theme.hot)
                ForEach(model.unfinished) { p in
                    HStack {
                        Text("\(p.id) · \(Formatting.hms(p.duration))")
                            .font(.system(.callout, design: .monospaced)).foregroundStyle(.white)
                            .lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 6)
                        Button("Transcribe") { model.retry(p) }.buttonStyle(SmallLinkStyle())
                            .disabled(model.phase != .idle)
                        Button("Delete") { confirming = p.id }.buttonStyle(SmallLinkStyle())
                            .confirmationDialog("Delete this recording?", isPresented: Binding(
                                get: { confirming == p.id }, set: { if !$0 { confirming = nil } })) {
                                Button("Delete audio", role: .destructive) { model.discard(p) }
                            } message: { Text("The audio can't be recovered.") }
                    }
                }
            }
            Rectangle().fill(Theme.magenta.opacity(0.4)).frame(height: 1)
        }
    }
}

/// "Save to" dropdown: default, recent folders, a folder picker, reset.
struct SaveLocation: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            Text("SAVE TO").font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Theme.magenta)
            Menu {
                Button("Default (\(Paths.abbreviated(Paths.defaultMeetingsDir)))") { model.setLocation(nil) }
                let others = model.recentDirs.filter { $0.standardizedFileURL != model.meetingsDir.standardizedFileURL }
                if !others.isEmpty {
                    Divider()
                    ForEach(others, id: \.path) { url in
                        Button(Paths.abbreviated(url)) { model.setLocation(url) }
                    }
                }
                Divider()
                Button("Choose folder…") { model.chooseLocation() }
                Button("Show in Finder") { model.openMeetingsFolder() }
            } label: {
                Text(Paths.abbreviated(model.meetingsDir))
                    .font(.system(.callout, design: .monospaced))
                    .lineLimit(1).truncationMode(.head)
            }
            .menuStyle(.borderlessButton)
            .tint(Theme.yellow)
            .help(model.meetingsDir.path)
            Spacer(minLength: 0)
        }
    }
}

/// First-launch setup: the speech model is a one-time 1.5 GB download.
struct ModelStatus: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        switch model.modelState {
        case .ready:
            EmptyView()
        case .checking:
            Text("Checking setup…").foregroundStyle(Theme.magenta).font(.callout)
        case .downloading(let f):
            VStack(spacing: 6) {
                ProgressView(value: f).tint(Theme.yellow)
                Text("Downloading the speech model, one time only (1.5 GB): \(Int(f * 100))%")
                    .font(.callout).foregroundStyle(Theme.yellow).multilineTextAlignment(.center)
            }
        case .verifying:
            HStack { ProgressView().controlSize(.small).tint(Theme.yellow)
                     Text("Checking the download…") }.foregroundStyle(Theme.yellow).font(.callout)
        case .failed(let msg):
            VStack(spacing: 6) {
                Text(msg).foregroundStyle(Theme.hot).font(.callout).fixedSize(horizontal: false, vertical: true)
                Button("Retry download") { model.retryModel() }.buttonStyle(SmallLinkStyle())
            }
        }
    }
}

/// Shown on first launch: the name that labels the microphone side of every transcript.
struct NamePrompt: View {
    @EnvironmentObject var model: AppModel
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("WHAT'S YOUR NAME?").font(.system(.headline, design: .monospaced)).foregroundStyle(Theme.yellow)
            Text("Your side of each call is labeled with it, so ChatGPT or Claude can tell who said what. You can change it later.")
                .font(.callout).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            TextField("Your name", text: $draft)
                .textFieldStyle(.plain).font(.system(.body, design: .monospaced)).foregroundStyle(.white)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.magenta.opacity(0.6), lineWidth: 1))
                .onSubmit { model.saveName(draft) }
            Button("CONTINUE") { model.saveName(draft) }
                .buttonStyle(NeonButtonStyle())
                .disabled(Paths.safeName(draft).isEmpty)
        }
    }
}

/// Lets the name be changed after first launch.
struct NameRow: View {
    @EnvironmentObject var model: AppModel
    @State private var draft = ""

    var body: some View {
        HStack(spacing: 8) {
            Text("YOUR NAME").font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Theme.magenta)
            TextField("Your name", text: $draft)
                .textFieldStyle(.plain).font(.system(.callout, design: .monospaced)).foregroundStyle(Theme.yellow)
                .onSubmit { model.saveName(draft) }
                .onAppear { draft = model.userName }
                .onChange(of: model.userName) { _, new in draft = new }
        }
    }
}

struct RecentList: View {
    @EnvironmentObject var model: AppModel
    var limit: Int
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("RECENT").font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Theme.magenta)
                Spacer()
                Button("Open folder") { model.openMeetingsFolder() }.buttonStyle(SmallLinkStyle())
            }
            if model.recent.isEmpty {
                Text("No meetings yet.").foregroundStyle(.white.opacity(0.6)).font(.callout)
            } else {
                ForEach(model.recent.prefix(limit)) { m in
                    HStack {
                        Text(m.id).font(.system(.callout, design: .monospaced)).foregroundStyle(.white)
                            .lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 6)
                        Button("Copy") { model.copyTranscript(m) }.buttonStyle(SmallLinkStyle())
                        Button("Open") { NSWorkspace.shared.open(m.transcript) }.buttonStyle(SmallLinkStyle())
                        if !compact {
                            Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([m.folder]) }
                                .buttonStyle(SmallLinkStyle())
                        }
                    }
                }
            }
        }
    }
}

struct ContentView: View {
    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 8) {
                Image(nsImage: MenuIcon.image(recording: false, template: false, tint: Theme.nsYellow))
                Text("meetPhreak").font(.system(.title3, design: .monospaced).weight(.bold)).foregroundStyle(Theme.yellow)
                Spacer()
            }
            RecorderPanel()
            Rectangle().fill(Theme.magenta.opacity(0.4)).frame(height: 1)
            SaveLocation()
            NameRow()
            UnfinishedList()
            RecentList(limit: 6)
        }
        .padding(22)
        .frame(width: 400)
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }
}

/// The menu bar popover: the same controls, compact.
struct MenuPopover: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 14) {
            RecorderPanel()
            Rectangle().fill(Theme.magenta.opacity(0.4)).frame(height: 1)
            SaveLocation()
            UnfinishedList()
            RecentList(limit: 3, compact: true)
            Rectangle().fill(Theme.magenta.opacity(0.4)).frame(height: 1)
            HStack {
                Button("Open window") { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }.buttonStyle(SmallLinkStyle())
        }
        .padding(18)
        .frame(width: 340)
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }
}
