[![Spoken Notes · KAF World Digital. Watch the simulated train journey.](docs/artwork/banner.png)](https://kafworlddigital.github.io/spoken-notes-open/)

# Spoken Notes

Type a note or let sound start a recording. The Mac app, **Spoken Notes Local**, saves both as timestamped files. It records audio and text only. It does not transcribe speech. Any loud enough sound can trigger a clip.

The demo and silent films simulate how notes and video fit together. They jump to a note automatically. With a real take, use the saved offset in your video player.

[**Try the train demo**](https://kafworlddigital.github.io/spoken-notes-open/demo/) · [20-second simulation trailer](https://kafworlddigital.github.io/spoken-notes-open/) · [60-second simulation tour](https://kafworlddigital.github.io/spoken-notes-open/?tour) · [Download the source](https://github.com/kafworlddigital/spoken-notes-open/archive/refs/heads/main.zip)

## Try it in a browser

Press **Play**. As the orange engine crosses the bridge, write a note. Let the train move on, then select the note’s timestamp. Both camera angles jump back to that instant.

Try [the gap at 24 seconds](https://kafworlddigital.github.io/spoken-notes-open/demo/#t=24000). Press **Play** and add a note before 30 seconds. The note stays in the list, with no link to footage that doesn’t exist.

The train is a simulation. It uses no camera or microphone and clears your notes on reload. To run it offline, open [docs/demo/index.html](docs/demo/index.html) in the downloaded folder.

## Run on your Mac

This developer build targets macOS 14 or later. Its tests use generated audio. A physical microphone was not tested with this build. With Swift 5.9 or later and Apple’s developer tools installed, run the following from the repository root.

```sh
bash script/build_and_run.sh
```

The app opens paused. Type a thought and press **Return**. Choose **Show files** to see the text file. You can do this without granting microphone access.

To record, get everyone’s permission, choose a microphone and select **Start listening**. Select **Pause & save** to finish and play it back. Quitting saves any non-empty draft.

## What gets saved

| Item | Format | Timing |
| --- | --- | --- |
| Typed note | Plain text | The moment you save it |
| Audio clip | Mono 16 kHz PCM WAV | Start time and duration, including up to 1.2 seconds of lead-in |

The files live in `~/Library/Application Support/Spoken Notes Local/Clips`. The app makes no network requests. It does not transcribe speech or identify speakers.

## Find the same moment in a recording

Run [Camera Takes](https://github.com/kafworlddigital/camera-takes-open) on the same Mac. Save a note during a take, stop recording and choose **Refresh links** in Camera Takes. Its `Time links.json` gives the note ID and the offset to use in your video player. Automatic two-angle replay is a feature of the train demo.

[Recording and recovery guide](GUIDE.md) · [Timing format](TIMING.md) · [Development and tests](CONTRIBUTING.md) · [Credits and rights](NOTICE.md)

## Licence

The code is available under the [MIT licence](LICENSE). KAF World Digital retains all rights to the [branding, icons, artwork and videos](NOTICE.md).

Built by [KAF World Digital](https://github.com/kafworlddigital).
