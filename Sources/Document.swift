import AppKit

enum Format: String {
    case cue = "CUE sheet"
    case tags = "m-TAGS"
    case markdown = "Markdown"
    case text = "Text"

    init(_ url: URL) {
        switch url.pathExtension.lowercased() {
        case "cue": self = .cue
        case "tags", "mtags", "m-tags": self = .tags
        case "md", "markdown", "mdown", "mkd", "mkdn", "mdwn": self = .markdown
        default: self = .text
        }
    }

    var icon: String {
        switch self {
        case .cue: return "opticaldisc"
        case .tags: return "tag"
        case .markdown: return "text.alignleft"
        case .text: return "doc.plaintext"
        }
    }
}

struct PreviewDocument: Identifiable {
    enum Content {
        case music(MusicSheet)
        case markdown(NSAttributedString)
        case source(String)
    }
    // A newly opened file can have the same name as the last one (often !.tags).
    let id = UUID()
    let format: Format
    let filename: String
    let source: String
    let content: Content
    static let maxBytes = 2 * 1024 * 1024

    static func load(_ url: URL) throws -> PreviewDocument {
        guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while data.count <= maxBytes,
              let part = try handle.read(upToCount: maxBytes + 1 - data.count), !part.isEmpty {
            data.append(part)
        }
        return decode(data, at: url)
    }

    static func decode(_ data: Data, at url: URL) -> PreviewDocument {
        var format = Format(url)
        let truncated = data.count > maxBytes
        let bytes = truncated ? Data(data.prefix(256 * 1024)) : data
        let raw = decodeText(bytes, truncated: truncated)
        let text = raw ?? ""
        let content: Content
        if raw == nil || text.utf8.contains(0) {
            return PreviewDocument(format: format, filename: url.lastPathComponent, source: "",
                                   content: .source("This file does not appear to contain readable text."))
        } else if truncated {
            content = .source("Large file · Showing the first 256 KB of source.")
        } else if text.allSatisfy(\.isWhitespace) {
            content = .source("This file is empty.")
        } else {
            switch format {
            case .cue:
                content = MusicSheet.cue(text).map(Content.music)
                    ?? .source("No readable CUE tracks. Showing source.")
            case .tags:
                if let music = MusicSheet.tags(text) {
                    content = .music(music)
                } else if text.drop(while: { $0.isWhitespace }).first == "[" {
                    content = .source("Couldn’t build a track list. Showing source.")
                } else {
                    // BBEdit also registers .tags for source-code indexes.
                    format = .text
                    content = .source("")
                }
            case .markdown:
                if let rendered = try? Markdown.render(text) {
                    content = .markdown(rendered)
                } else {
                    content = .source("Couldn’t format this document. Showing source.")
                }
            case .text:
                content = .source("")
            }
        }
        return PreviewDocument(format: format, filename: url.lastPathComponent, source: text, content: content)
    }

    private static func decodeText(_ data: Data, truncated: Bool) -> String? {
        if data.starts(with: [0xff, 0xfe, 0, 0]) || data.starts(with: [0, 0, 0xfe, 0xff]) {
            return String(data: data, encoding: .utf32)
        }
        if data.starts(with: [0xff, 0xfe]) || data.starts(with: [0xfe, 0xff]) {
            return String(data: data, encoding: .utf16)
        }
        let bytes = data.dropFirst(data.starts(with: [0xef, 0xbb, 0xbf]) ? 3 : 0)
        // A prefix may end in the middle of a multibyte UTF-8 scalar.
        for n in 0...(truncated ? min(3, bytes.count) : 0) {
            if let s = String(data: bytes.dropLast(n), encoding: .utf8) { return s }
        }
        return String(data: bytes, encoding: .windowsCP1252) ?? String(data: bytes, encoding: .isoLatin1)
    }
}
