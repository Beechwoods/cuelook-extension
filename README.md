# CueLook

CueLook is a read-only macOS Quick Look extension and companion app for previewing CUE sheets, m-TAGS and Markdown files in Finder.

**[Download the latest CueLook release (universal ZIP)](https://github.com/Beechwoods/cuelook-extension/releases/latest/download/CueLook-universal.zip)**

Requires macOS 13 Ventura or later on Apple silicon or Intel.

## Install CueLook

CueLook v1.2.2 is signed with Developer ID and notarised by Apple. The notarisation ticket is attached to the app.

1. Double-click `CueLook-universal.zip` to extract it.
2. Move **CueLook.app** to **Applications** or your home Applications folder. Keep the extension inside the app.
3. Double-click **CueLook.app** to open it once. If macOS asks you to confirm that you downloaded it, click **Open**. You can then close the companion app.

**Upgrading?** Quit CueLook and replace the old app. Keep only one copy, especially if you’re upgrading from v1.0, since the bundle identifiers changed in v1.1.

If macOS says it can’t verify CueLook or the app is damaged, stop and download a fresh copy from the [latest release](https://github.com/Beechwoods/cuelook-extension/releases/latest). You can compare the ZIP’s SHA-256 checksum with the one in the release notes. See [Apple’s guidance on opening apps safely](https://support.apple.com/en-us/102445).

## Use in Finder

1. Select a supported file in Finder and press **Space**. If necessary, search System Settings for **Quick Look** and enable **CueLook**.
2. Use **Source** to inspect the text. The disclosure arrows show sheet and track metadata. Some compact preview hosts restrict interaction. The app also offers **Choose File…** and **Try a Sample**.

### Open With and double-click in v1.2

Control-click a CUE sheet, m-TAGS file or Markdown document and choose **Open With → CueLook**. CueLook displays the file in its read-only window. Opening another file replaces the current preview.

To use CueLook on double-click, select a file and press **⌘I**. Under **Open with**, choose **CueLook**, click **Change All…** and confirm. Repeat for each file type you want to associate. This affects all files of that type, including code indexes if they share the `.tags` type. You can switch back the same way.

## What you can preview

These screenshots show the Quick Look extension displaying the [sample files](Samples) included with CueLook. Choose **Try a Sample** in the companion app to explore them.

### CUE sheets

For `.cue` files (including `!.flac.cue`), CueLook shows the album, performer, referenced audio files and each track’s original INDEX 01 time in minutes, seconds and frames. Expand a track to see pregaps, additional indexes and flags.

![Room Tone CUE sheet with five tracks and their INDEX 01 start times](docs/screenshots/cue.png)

### m-TAGS

For `.tags`, `.mtags` and `.m-tags` files, CueLook shows each track’s file reference, subsong selector and declared duration when available. Expand a track to inspect multiple artists, disc numbers and custom fields.

![Room Tone m-TAGS track list with CUE subsong selectors, guest artist credits and durations](docs/screenshots/mtags.png)

### Markdown

CueLook displays `.md`, `.markdown`, `.mdown`, `.mkd`, `.mkdn` and `.mdwn` files as native text with headings, emphasis, lists, quotes, code, native tables and web links. Tables have bold, shaded headers and lighter grey gridlines in Dark Mode. Text wraps within each cell to keep the columns aligned. Image descriptions stand in for images. HTML stays inert.

![Room Tone session notes with a block quote, a bulleted list and a code block of track references](docs/screenshots/markdown.png)

## File handling and limits

CueLook reads m-TAGS as JSON arrays. Each row inherits metadata from earlier rows. Empty arrays clear values. A row needs its own `@` reference to become a track. BBEdit can assign its ctags type to `.tags`, so CueLook also handles that identifier and shows non-music indexes as text.

The sandbox grants read-only access to selected files. CueLook does not open referenced audio, resolve paths from tags, fetch images or write to the documents. Installing CueLook leaves your existing file associations in place. Input supports UTF-8, BOM-marked UTF-16 and UTF-32, and a Western legacy encoding fallback.

For malformed or unusually complex data, CueLook displays source where possible. Markdown formatting is limited to 512 KiB. The music view supports up to 5,000 tracks subject to field and expansion limits. For files larger than 2 MiB, the preview shows the first 256 KiB of source.

## Build and verify

The build script uses an ad hoc signature by default and accepts a `CODESIGN_IDENTITY` for signing. It never uploads anything or requests notarization.

Run these commands in this folder with Xcode and a macOS SDK that supports both target architectures. No package downloads are needed.

```sh
./test.sh
./build.sh
./render-test.sh
```

- `test.sh` exercises parsing, encoding, Markdown attributes and fallback behaviour. It optionally accepts additional sample file paths.
- `build.sh` produces `build/CueLook.app` and `build/CueLook-universal.zip`. It checks both slices of each binary and validates the nested signatures.
- `render-test.sh` renders the extension controller offscreen in a macOS GUI session and writes normal and narrow dark-mode PNGs to `build/screens/`.
- After registering the app, `./quicklook-test.sh` asks macOS to preview all three samples through QLPreviewView. It checks for per-format completion messages in the extension’s unified log. This check requires access to those logs. Messages contain no file names or document text.

For local development, if macOS hasn't discovered the build folder, you can register that copy explicitly.

```sh
open build/CueLook.app
pluginkit -a "$PWD/build/CueLook.app/Contents/PlugIns/CueLookPreview.appex"
./quicklook-test.sh
```

Keep only one registered copy to avoid testing a stale build. To remove a development registration, run `pluginkit -r "$PWD/build/CueLook.app/Contents/PlugIns/CueLookPreview.appex"`. For a normal installation you can disable the extension in System Settings and move the app to the Trash.
