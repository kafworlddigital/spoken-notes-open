# How a note finds its place in a take

Both apps can run independently on the same Mac. The only shared input is a folder of timestamped files. Camera Takes reads filenames and the duration fields in WAV headers. It does not copy the words, analyse the audio or change a note.

## A worked example

Imagine a completed take that starts at Unix time `1800000000000` milliseconds and lasts 40 seconds. A typed note called `1800000006250_a1b2c3d4e5f6.txt` belongs 6.25 seconds into the take. A four-second voice clip that begins at 38 seconds overlaps the last two seconds.

Camera Takes writes these entries to `Time links.json` in the take folder.

```json
[
  {"id":"1800000006250_a1b2c3d4e5f6","start_ms":6250,"end_ms":6250},
  {"id":"1800000038000_b2c3d4e5f6a1","start_ms":38000,"end_ms":40000}
]
```

Divide `start_ms` by 1,000 to get the position in seconds. To find a note, search its ID in `~/Library/Application Support/Spoken Notes Local/Clips`. The IDs above are invented.

## Boundaries

- A filename begins with 13 digits of Unix time, followed by an underscore and 12 lowercase hexadecimal characters. The ID excludes the extension.
- A typed note is a point. Its start and end are equal. A take includes its start and excludes its end.
- For a voice clip, only the part inside the take is included. Incomplete WAV files, partial checkpoints and symbolic links are skipped.
- A detected timing gap shortens the matching window to the last reliable offset. Only completed takes are eligible. **Refresh links** checks again after a late save.
- An empty array means the lookup ran and found no overlap. A missing file can mean the lookup has not run or the notes folder was unavailable.

The train simulation has its own clock. Its ten-second gap illustrates what happens when a note has no matching playback. No video analysis or speaker identification is involved.
