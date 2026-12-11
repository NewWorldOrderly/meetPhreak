# meetPhreak

Free, local macOS app that records a meeting (your mic plus the call audio from Zoom, Teams,
or anything else) and turns it into a transcript on this Mac. No subscription, no cloud.

Plan: `projects/meetphreak.md` in the projects repo.

## Rules

- **Local only.** Audio never leaves the Mac. The only network use is the one-time model download.
- **Transcript is the product.** Audio is temporary: deleted only after the transcript is
  written successfully; kept if transcription fails so it can be retried.
- **Data lives outside this repo:** `~/Documents/Meetings/YYYY-MM-DD_HHMM/`
  (`transcript.md`, `transcript.txt`, `transcript.srt`, `meta.json`). Nothing personal is committed.
- **Two tracks:** mic = "You", system audio = "Them". Transcribed separately, merged by timestamp.

## v1 scope

Window + menu bar item with a red recording indicator, global shortcut (default ⌃⌥⌘R),
auto-transcribe on stop with whisper.cpp (large-v3-turbo). Not in v1: summaries, speaker
identification, meeting auto-detect, live captions.
