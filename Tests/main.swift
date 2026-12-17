import AppKit

func sample(_ name: String) throws -> PreviewDocument {
    try PreviewDocument.load(URL(fileURLWithPath: "Samples/").appendingPathComponent(name))
}

func parse(_ data: Data, _ name: String = "!.tags") -> PreviewDocument {
    PreviewDocument.decode(data, at: URL(fileURLWithPath: name))
}

func sheet(_ doc: PreviewDocument) -> MusicSheet {
    guard case .music(let music) = doc.content else { preconditionFailure("Missing tracks in \(doc.filename)") }
    return music
}

func sourceOnly(_ doc: PreviewDocument) -> Bool {
    if case .source = doc.content { return true }
    return false
}

let cue = sheet(try sample("Room Tone.cue"))
precondition(cue.title == "Room Tone" && cue.artist == "Juniper Quartet" && cue.date == "2025")
precondition(cue.sharedFile == "Room Tone.flac" && cue.tracks.count == 5)
precondition(cue.tracks[1].fields["INDEX 00"] == "04:25:10")
precondition(cue.tracks[1].start == "04:27:10" && cue.tracks[2].artist.hasSuffix("Ella Lake"))
let many = """
    performer "Artist"
    file disc one.wav WAVE
      track 01 AUDIO
        title "Piano"
        index 01 00:00:00
      track 02 AUDIO
        index 00 05:55:01
    file "another.flac" WAVE
        index 01 00:00:00
      track 03 AUDIO
        index 01 100:01:74
    """.replacingOccurrences(of: "\n", with: "\r\n")
let multi = sheet(parse(many.data(using: .utf16)!, "!.flac.CUE"))
precondition(multi.tracks.map(\.reference) == ["disc one.wav", "another.flac", "another.flac"])
precondition(multi.sharedFile == "" && multi.tracks.last?.start == "100:01:74")
let legacy = "TITLE \"Café\"\rTRACK 01 AUDIO\rINDEX 01 00:00:00"
precondition(sheet(parse(legacy.data(using: .windowsCP1252)!, "legacy.cue")).title == "Café")
precondition(sourceOnly(parse(Data("bad cue".utf8), "broken.cue")))
print("CUE tests passed")

let tags = sheet(try sample("!.tags"))
precondition(tags.title == cue.title && tags.artist == cue.artist && tags.tracks.count == 5)
precondition(tags.tracks[2].artist == "Juniper Quartet; Ella Lake")
precondition(tags.tracks[4].duration == "5:08" && tags.tracks[4].reference == "Room Tone.cue|5")
let custom = Data("""
    \u{FEFF}[
      {"ALBUM":"東京","ARTIST":["One","Two"],"DATE":"1967~1969","MY FIELD":"123"},
      {"@":"track.dsf|1","TITLE":"A","TRACKNUMBER":"01","DURATION":3601.2},
      {"DISCNUMBER":2,"ARTIST":[]},
      {"@":"../disc.cue|12","TRACKNUMBER":2,"TITLE":"B"}
    ]
    """.utf8)
for name in ["!2.tags", "upper.TAGS", "test.mtags", "test.m-tags"] {
    let doc = parse(custom, name)
    let music = sheet(doc)
    precondition(!doc.source.hasPrefix("\u{FEFF}"))
    precondition(music.title == "東京" && music.date == "1967~1969" && music.tracks.count == 2)
    precondition(music.tracks[0].reference == "track.dsf|1" && music.tracks[0].duration == "1:00:01")
    let track = music.tracks[1]
    precondition(track.fields["MY FIELD"] == "123" && track.reference == "../disc.cue|12")
    precondition(track.number == "2" && track.disc == "2" && track.artist == "" && track.title == "B")
}
for bad in ["", "[", "{ \"TITLE\": 1 }", "[]", "[{\"ALBUM\":\"metadata only\"}]", "!_TAG_FILE_FORMAT\t2"] {
    let doc = parse(Data(bad.utf8))
    precondition(sourceOnly(doc) && doc.source == bad)
}
let tooMany = "[" + Array(repeating: "{\"@\":\"x\"}", count: 5001).joined(separator: ",") + "]"
precondition(sourceOnly(parse(Data(tooMany.utf8))))
print("m-TAGS tests passed")

try testMarkdown()
guard case .markdown(let rendered) = try sample("Notes.md").content else { fatalError("Markdown fallback") }
precondition(rendered.string.hasPrefix("Room Tone"))
for ext in ["MD", "markdown", "mkd", "mkdn", "mdwn", "mdown"] {
    let doc = parse(Data("# Music".utf8), "sample." + ext)
    guard case .markdown(let text) = doc.content else { fatalError("Missing Markdown") }
    precondition(text.string == "Music")
}
let large = parse(Data(repeating: 65, count: PreviewDocument.maxBytes + 1), "big.md")
precondition(large.source.count == 256 * 1024 && sourceOnly(large))
let binary = parse(Data([1, 0, 2]), "bad.cue")
precondition(binary.source.isEmpty && sourceOnly(binary))
print("Markdown, decoding and fallback tests passed")

for path in CommandLine.arguments.dropFirst() {
    let file = URL(fileURLWithPath: path)
    let doc = try PreviewDocument.load(file)
    if doc.format == .markdown {
        precondition(!sourceOnly(doc))
        print("Checked \(doc.filename) · Markdown")
    } else {
        let result = sheet(doc)
        print("Checked \(doc.filename) · \(result.tracks.count) tracks")
    }
}
