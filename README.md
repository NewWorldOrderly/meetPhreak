# meetPhreak

Free, local macOS app that records a meeting (your mic plus the call audio from Zoom, Teams,
or anything else) and turns it into a transcript on this Mac. No subscription, no cloud.

Plan: `projects/meetphreak.md` in the projects repo.

## Install (Apple Silicon Mac, macOS 14+)

One line in Terminal. It downloads the latest release and installs it to `/Applications`:

    curl -fsSL https://raw.githubusercontent.com/NewWorldOrderly/meetPhreak/main/get.sh | bash

No Homebrew or developer tools needed: the transcription engine is inside the app. On first launch it asks
for your name (used to label your side of the transcript), then downloads the speech model once (1.5 GB,
checked against a known SHA-256). On the first recording macOS asks for **Microphone** and
**Screen & System Audio Recording** (how call audio is captured; no video is recorded). Approve both, then
quit and reopen the app once.

Prefer a browser download? Get `meetPhreak.zip` from the Releases page and move the app to Applications.
The app isn't notarized (that needs a paid Apple Developer account), so macOS blocks a browser-downloaded
copy the first time: open **System Settings > Privacy & Security** and click **Open Anyway**.

Shortcut: **Control-Option-Command-R** starts/stops. The menu bar ghost opens a quick popover with the record
button; it turns hot pink while recording.

### Building from source (developers)

    ./install.sh          # needs Homebrew (whisper-cpp is copied into the app at build time) and Apple's command line tools
    ./build.sh            # build only: build/meetPhreak.app
    scripts/test.sh       # unit tests (plain swiftc; no SwiftPM or XCTest needed)
    scripts/release.sh 0.2.0   # test, build, and publish a GitHub release

Look: yellow and purple after the *Hackers* posters (`Sources/MeetPhreak/Theme.swift`). The app icon is
drawn by `scripts/IconGen.swift`; `scripts/make-icon.sh` regenerates `Resources/AppIcon.icns`.
`meetPhreak --snapshot DIR` renders the UI to PNGs without opening a window.

## Rules

- **Local only.** Audio never leaves the Mac. The only network use is the one-time model download.
- **Transcript is the product.** Audio is temporary: deleted only after the transcript is
  written successfully; kept if transcription fails so it can be retried.
- **Data lives outside this repo:** `~/Documents/Meetings/YYYY-MM-DD_HHMM/` (default; changeable in the app)
  (`transcript.md`, `meta.json`). Nothing personal is committed.
- **Two tracks:** mic = your name (asked on first launch), system audio = "Others". Transcribed separately, merged by timestamp, with mic lines that merely echo the call removed.
- **Written for LLMs:** `transcript.md` has a short header (date, duration, who is who, a note that it is automatic) then plain `[HH:MM:SS] Name: text` lines. Use **Copy** next to a meeting to paste it into ChatGPT or Claude.

## v1 scope

Window + menu bar item with a red recording indicator, global shortcut (default ⌃⌥⌘R),
auto-transcribe on stop with whisper.cpp (large-v3-turbo). Not in v1: summaries, speaker
identification, meeting auto-detect, live captions.

## Known limits

- **Menu bar icon hidden?** On a MacBook with a notch, macOS drops menu bar icons that don't fit, newest
  first. Hold ⌘ and drag other icons off the bar, or hide some under System Settings > Menu Bar. While
  recording, the Dock icon also gets a red dot and a "REC" badge, and ⌃⌥⌘R works regardless.
- Save location: the **Save to** dropdown (window and popover) picks the folder, remembers recent ones, and
  can reset to the default `~/Documents/Meetings`. Stored in the `app.meetphreak` defaults domain.
- Interrupted or failed transcriptions keep their audio and show under **Unfinished recordings** with Transcribe and Delete.
- If a headset connects or disconnects mid-call, the mic recording continues (always saved as 16 kHz mono).
- Recordings of 15 seconds or less are discarded entirely: no transcript, folder, or audio.
- Give a meeting a title in the text box: the folder becomes `2026-12-11_1402 Weekly sync`.

- System audio is *all* system audio (music, notifications), not one app.
- On speakers (no headphones) the mic hears the call, so some lines can appear under both labels.
- The app is signed ad-hoc: after a rebuild macOS may ask for the permissions again.
- macOS 15 re-confirms Screen & System Audio Recording roughly monthly.
- `meetphreak-cli transcribe --you a.wav --them b.wav` runs the same pipeline on existing audio.

## License and responsible use

meetPhreak is MIT-licensed (`LICENSE`). Bundled third-party components and the downloaded model are listed
in `THIRD_PARTY_NOTICES.txt`, which is also inside the app.

Recording a call may require every participant's consent, depending on where they are, and some employers
and contracts forbid it. Tell people you're recording. The app shows a small reminder under the record
button but never blocks or interrupts recording. This is not legal advice.
