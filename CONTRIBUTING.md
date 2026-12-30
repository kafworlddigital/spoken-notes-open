# Development

Use a Mac running macOS 14 or later with Swift 5.9 or later and Apple’s developer tools. These commands run the Swift tests and build without launching the recorder.

```sh
swift test
bash script/build_and_run.sh --build-only
```

The output is `dist/Spoken Notes Local.app`. The Swift package has no external dependencies. The tests use temporary files and generated audio. Start with [clip storage](Sources/SpokenNotes/Clips.swift), [audio capture](Sources/SpokenNotes/Audio.swift) or the [window and controls](Sources/SpokenNotes/App.swift).

The build script signs the app locally. It produces a developer build without a notarised installer. No build step starts a recording.

The [floating microphone](Sources/SpokenNotes/MicrophonePanel.swift) shares the notebook’s capture controller. [Switch tests](Tests/SpokenNotesTests/MicrophonePanelTests.swift) use simulated input. When changing the control, check that a delayed permission response cannot restart a cancelled session and that dragging never toggles recording.

## Train demo

Run `node --test docs/demo/timeline.test.js` with Node.js 18 or later. Open `docs/demo/index.html` in a browser to check playback, a note written during the gap and a note written while paused.

## Reporting a problem

Use a short, reproducible example with invented notes and generated media. Include the macOS version, the command you ran, what you expected and what happened. For camera issues, include the Chrome version and number of views.

Keep personal notes, recordings, private tab addresses, session files and local paths out of public issues.
