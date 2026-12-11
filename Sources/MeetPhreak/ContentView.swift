import SwiftUI

/// Timer, big record button and status. Shared by the main window and the menu bar popover.
struct RecorderPanel: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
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
            .disabled(model.phase == .transcribing)

            Text("Shortcut  ⌃⌥⌘R").font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.magenta)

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

struct RecentList: View {
    @EnvironmentObject var model: AppModel
    var limit: Int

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
                        Spacer()
                        Button("Transcript") { NSWorkspace.shared.open(m.transcript) }.buttonStyle(SmallLinkStyle())
                        Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([m.folder]) }
                            .buttonStyle(SmallLinkStyle())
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
            RecentList(limit: 3)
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
