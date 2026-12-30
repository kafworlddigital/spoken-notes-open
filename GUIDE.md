# Spoken Notes Local

In Terminal, enter the repository folder on a Mac with Apple's Swift build tools.

```sh
swift test
bash script/build_and_run.sh
```

This builds a locally signed app under `dist` and opens it paused. Use `bash script/build_and_run.sh --build-only` to skip launch. This is a developer build, without notarisation or an installer.

1. Type a note and press Return to try the notebook without microphone access.
2. With everyone’s permission, choose your input and click **Start listening** or the floating **Off** switch. Allow microphone access when macOS asks. The meter responds to sound. It cannot distinguish people, speech, music or room noise.
3. **Pause & save** flushes a pending clip. Play it back while the mic is off. Closing the window stops capture. Quitting saves a non-empty draft as a text note. Clear the field first to discard it. Use **Show files** to inspect the originals.

## The floating microphone

![Floating microphone, paused and listening](docs/artwork/switch.png)

The switch starts near the lower right of the screen. Drag it to move it. The app remembers its position. Minimise the notebook to leave the switch in view.

| Switch | What it means |
| --- | --- |
| **Off** with a hollow circle | Listening is paused. Click to start. If the input is unavailable, hover for help or click to open the notebook. |
| **…** | The microphone is starting or pausing. You can click to cancel a pending start. |
| **On** with a red dot | The Mac has received microphone input. Click to pause and finish any clip in progress. |

Choose **View → Show floating microphone** to hide or show the switch. Hiding it leaves the microphone setting unchanged. Closing the notebook stops capture.

## Files and timing

Notes are plain text and audio is mono 16 kHz PCM WAV. The folder is `~/Library/Application Support/Spoken Notes Local/Clips`. Each filename starts with Unix milliseconds followed by a random suffix. Camera Takes matches these names and WAV durations without copying the text.

The sound detector keeps up to 1.2 seconds of lead-in. Quiet sounds may be missed. Long clips split at roughly 45 seconds with some overlap. Partial WAV checkpoints are written during capture. After a crash you may find a playable `.partial.wav` in Show files. Check its ending. Partial files do not enter the list of completed notes or the time matcher.

Files stay on the Mac unless you move or sync them. The app makes no network calls and does not transcribe or determine who is speaking.
