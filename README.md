# CueLook

CueLook is a read-only macOS Quick Look extension and companion app. Both executables contain Apple silicon (arm64) and Intel (x86_64) code and target macOS 13 Ventura or later.

## Use in Finder

1. On a new Mac, extract `CueLook-universal.zip`, put the whole **CueLook.app** in Applications or your home Applications folder, and open it once. Keep the extension inside the app.
2. Select a file in Finder and press **Space**. If necessary, search System Settings for **Quick Look** and enable **CueLook**. You can close the companion app.
3. Use **Source** to inspect the text. The disclosure arrows show sheet and track metadata. Some compact preview hosts restrict interaction. The app also offers **Choose File…** and **Try a Sample**.

The default build uses an ad hoc signature for local use. It has no Developer ID signature or notarization. macOS may block a copy downloaded onto another Mac. You can build locally from source there. The build script also accepts a `CODESIGN_IDENTITY` for signing. It never uploads anything or requests notarization.

## What you can preview

- **CUE** (`.cue`, including `!.flac.cue`) shows the album, performer, file references and original INDEX 01 minute, second and frame values. Expand a track for pregaps, additional indexes and flags.
- **m-TAGS** (`.tags`, `.mtags`, `.m-tags`) reads JSON arrays. Each row inherits metadata from earlier rows. Empty arrays clear values. A row needs its own `@` reference to become a track. Subsong selectors, multiple artists, disc numbers, declared durations and custom fields remain available. BBEdit can assign its ctags type to `.tags`, so CueLook also handles that identifier and shows non-music indexes as text.
- **Markdown** (`.md`, `.markdown`, `.mdown`, `.mkd`, `.mkdn`, `.mdwn`) uses native text with headings, emphasis, lists, quotes, code, simple tables and web links. Image descriptions stand in for images. HTML stays inert.

The sandbox grants read-only access to selected files. CueLook does not open referenced audio, resolve paths from tags, fetch images or write to the documents. It doesn't request default editor status. Input supports UTF-8, BOM-marked UTF-16 and UTF-32, and a Western legacy encoding fallback.

For malformed or unusually complex data, CueLook displays source where possible. Markdown formatting is limited to 512 KiB. The music view supports up to 5,000 tracks subject to field and expansion limits. For files larger than 2 MiB, the preview shows the first 256 KiB of source.

## Build and verify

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
