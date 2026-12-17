import Foundation

typealias Fields = [String: String]

private extension Dictionary where Key == String, Value == String {
    func firstValue(_ keys: String...) -> String {
        for key in keys {
            if let value = self[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        return ""
    }
}

struct Track: Identifiable {
    let id: Int
    let fields: Fields
    var number: String {
        let n = fields.firstValue("TRACKNUMBER", "TRACK")
        return n.isEmpty ? String(id + 1) : n
    }
    var title: String { fields.firstValue("TITLE") }
    var artist: String { fields.firstValue("ARTIST", "PERFORMER") }
    var album: String { fields.firstValue("ALBUM") }
    var albumArtist: String { fields.firstValue("ALBUM ARTIST", "ALBUM_ARTIST", "ALBUMARTIST") }
    var disc: String { fields.firstValue("DISCNUMBER", "DISC") }
    var date: String { fields.firstValue("DATE", "YEAR") }
    var genre: String { fields.firstValue("GENRE") }
    var reference: String { fields.firstValue("@", "FILE") }
    var start: String { fields.firstValue("INDEX 01") }
    var duration: String {
        let value = fields.firstValue("DURATION", "LENGTH")
        guard let seconds = Double(value), seconds.isFinite, seconds >= 0, seconds < 1e9 else { return value }
        let total = Int(seconds.rounded())
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct MusicSheet {
    let title: String
    let artist: String
    let date: String
    let genre: String
    let tracks: [Track]
    let albumFields: Fields
    let sharedFile: String

    // Limit the cost of expanding a small, highly compressed set of inherited tags.
    private static let maxTracks = 5000
    private static let maxFields = 100_000

    private static func common(_ tracks: [Track], _ key: KeyPath<Track, String>) -> String {
        guard let first = tracks.first?[keyPath: key], !first.isEmpty else { return "" }
        return tracks.dropFirst().allSatisfy { $0[keyPath: key] == first } ? first : ""
    }

    static func tags(_ text: String) -> MusicSheet? {
        guard let entries = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]] else {
            return nil
        }
        var inherited: Fields = [:]
        var tracks = [Track]()
        var totalFields = 0
        var inheritedBytes = 0
        var expandedBytes = 0

        func scalar(_ value: Any) -> String? {
            switch value {
            case is NSNull: return ""
            case let string as String: return string
            case let number as NSNumber: return number.stringValue
            default: return nil
            }
        }
        for entry in entries {
            for (key, value) in entry where key != "@" {
                let name = key.uppercased()
                let values = (value as? [Any]) ?? [value]
                let parts = values.compactMap(scalar)
                guard parts.count == values.count else { return nil }
                let newValue = parts.joined(separator: "; ")
                let previous = inherited.updateValue(newValue, forKey: name)
                inheritedBytes += newValue.utf8.count - (previous?.utf8.count ?? 0)
            }
            // Metadata may carry forward, but a row without its own @ is not a new track.
            guard let ref = entry["@"] as? String,
                  !ref.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            totalFields += inherited.count + 1
            expandedBytes += inheritedBytes
            guard tracks.count < maxTracks, totalFields <= maxFields, expandedBytes <= 32 * 1024 * 1024 else {
                return nil
            }
            var fields = inherited
            fields["@"] = ref
            tracks.append(Track(id: tracks.count, fields: fields))
        }
        guard !tracks.isEmpty else { return nil }
        let albumArtist = common(tracks, \.albumArtist)
        return MusicSheet(title: common(tracks, \.album),
                          artist: albumArtist.isEmpty ? common(tracks, \.artist) : albumArtist,
                          date: common(tracks, \.date), genre: common(tracks, \.genre),
                          tracks: tracks, albumFields: [:], sharedFile: "")
    }

    static func cue(_ text: String) -> MusicSheet? {
        var album: Fields = [:]
        var current: Fields = [:]
        var file = ""
        var tracks = [Track]()
        var totalFields = 0

        func split(_ line: String) -> (String, String) {
            let parts = line.split(maxSplits: 1, whereSeparator: { $0.isWhitespace })
            let rest = parts.count == 2 ? String(parts[1]).trimmingCharacters(in: .whitespaces) : ""
            return (parts.first?.uppercased() ?? "", rest)
        }
        func unquote(_ s: String) -> String {
            guard s.hasPrefix("\""), s.hasSuffix("\""), s.utf8.count >= 2 else { return s }
            return String(s.dropFirst().dropLast())
        }
        func finish() {
            if !current.isEmpty {
                tracks.append(Track(id: tracks.count, fields: current))
                current = [:]
            }
        }

        for line in text.split(whereSeparator: { $0.isNewline }) {
            let (command, value) = split(String(line))
            guard !value.isEmpty else { continue }
            totalFields += 1
            guard totalFields <= maxFields else { return nil }
            switch command {
            case "FILE":
                // Strip the trailing file type, preserving spaces in unquoted paths too.
                if value.hasPrefix("\""), let end = value.dropFirst().lastIndex(of: "\"") {
                    file = String(value[value.index(after: value.startIndex)..<end])
                } else if let space = value.lastIndex(where: { $0.isWhitespace }) {
                    file = String(value[..<space]).trimmingCharacters(in: .whitespaces)
                } else {
                    file = value
                }
            case "TRACK":
                finish()
                guard tracks.count < maxTracks else { return nil }
                let (number, mode) = split(value)
                current = ["TRACK": number, "MODE": mode, "FILE": file]
            case "INDEX":
                guard !current.isEmpty else { continue }
                let (index, time) = split(value)
                let key = index == "1" ? "01" : index
                current["INDEX " + key] = time
                // Some discs switch files between INDEX 00 (pregap) and 01.
                if key == "01" { current["FILE"] = file }
            default:
                let (key, raw) = command == "REM" ? split(value) : (command, value)
                let name = command == "REM" ? "REM " + key : key
                if current.isEmpty {
                    album[name] = unquote(raw)
                } else {
                    current[name] = unquote(raw)
                }
            }
        }
        finish()
        guard !tracks.isEmpty else { return nil }
        return MusicSheet(title: album.firstValue("TITLE", "REM ALBUM"),
                          artist: album.firstValue("PERFORMER", "REM ALBUMARTIST", "REM ALBUM ARTIST"),
                          date: album.firstValue("REM DATE", "REM YEAR"), genre: album.firstValue("REM GENRE"),
                          tracks: tracks, albumFields: album, sharedFile: common(tracks, \.reference))
    }
}
