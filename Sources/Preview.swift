import SwiftUI

struct Preview: View {
    let document: PreviewDocument
    @State private var source = false

    private var hasPreview: Bool {
        if case .source = document.content { return false }
        return true
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 480
            VStack(spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: document.format.icon)
                        .foregroundStyle(Color.accentColor)
                    Text(document.format.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if hasPreview {
                        Picker("View", selection: $source) {
                            Text("Preview").tag(false)
                            Text("Source").tag(true)
                        }
                        .pickerStyle(.segmented).labelsHidden()
                        .frame(width: compact ? 128 : 156)
                        .controlSize(.small)
                    }
                }
                .padding(.horizontal, compact ? 12 : 20)
                .frame(height: 42)
                .background(Color(nsColor: .windowBackgroundColor))
                Divider()
                if source {
                    Reader(source: document.source, compact: compact).id("source")
                } else {
                    switch document.content {
                    case .music(let sheet):
                        MusicView(sheet: sheet, document: document, compact: compact)
                    case .markdown(let text):
                        Reader(text: text, compact: compact).id("formatted")
                    case .source(let reason):
                        if !reason.isEmpty {
                            Text(reason).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                        }
                        Reader(source: document.source, compact: compact)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

private struct Reader: NSViewRepresentable {
    let text: NSAttributedString
    let compact: Bool

    init(text: NSAttributedString, compact: Bool) {
        self.text = text
        self.compact = compact
    }

    init(source: String, compact: Bool) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        style.lineBreakMode = .byCharWrapping
        self.init(text: NSAttributedString(string: source, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: NSColor.labelColor, .paragraphStyle: style
        ]), compact: compact)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let view = scroll.documentView as! NSTextView
        view.isEditable = false
        view.isSelectable = true
        view.isAutomaticLinkDetectionEnabled = false
        view.isAutomaticDataDetectionEnabled = false
        view.allowsUndo = false
        view.usesFindBar = true
        view.textStorage?.setAttributedString(text)
        view.scrollToBeginningOfDocument(nil)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let view = scroll.documentView as! NSTextView
        view.textContainerInset = NSSize(width: compact ? 10 : 26, height: compact ? 14 : 22)
    }
}

private struct MusicView: View {
    let sheet: MusicSheet
    let document: PreviewDocument
    let compact: Bool
    private var isCue: Bool { document.format == .cue }
    private var margin: CGFloat { compact ? 16 : 30 }
    private var count: String { sheet.tracks.count == 1 ? "1 track" : "\(sheet.tracks.count) tracks" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(sheet.title.isEmpty ? document.filename : sheet.title)
                        .font(.system(size: compact ? 21 : 26, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    if !sheet.artist.isEmpty {
                        Text(sheet.artist).font(.system(size: compact ? 15 : 17, weight: .medium))
                    }
                    Text([sheet.date, sheet.genre, count].filter { !$0.isEmpty }.joined(separator: "   ·   "))
                        .foregroundStyle(.secondary)
                        .font(.system(size: 13))
                    if !sheet.sharedFile.isEmpty {
                        Label(sheet.sharedFile, systemImage: "waveform")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                            .padding(.top, 5)
                    }
                    if !sheet.albumFields.isEmpty {
                        DisclosureGroup("Sheet details") { FieldList(fields: sheet.albumFields) }
                            .font(.system(size: 12))
                            .padding(.top, 3)
                    }
                }.padding(.vertical, compact ? 16 : 24)
                HStack {
                    Text("TRACK")
                    Spacer()
                    if isCue {
                        Text("INDEX 01").padding(.trailing, compact ? 24 : 30)
                    } else if sheet.tracks.contains(where: { !$0.duration.isEmpty }) {
                        Text("DURATION").padding(.trailing, compact ? 24 : 30)
                    }
                }
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.7).foregroundStyle(.secondary)
                .padding(.bottom, 7)
                Divider()
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(sheet.tracks) { track in
                        if !track.disc.isEmpty && (track.id == 0 || sheet.tracks[track.id - 1].disc != track.disc) {
                            Text("Disc " + track.disc).font(.headline).padding(.vertical, 10)
                        }
                        TrackRow(track: track, sheet: sheet, isCue: isCue, compact: compact)
                        Divider()
                    }
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, margin).padding(.bottom, 24)
        }
    }
}

private struct TrackRow: View {
    let track: Track
    let sheet: MusicSheet
    let isCue: Bool
    let compact: Bool
    @State private var expanded = false

    var body: some View {
        let time = isCue ? track.start : track.duration
        let subtitle = [track.artist == sheet.artist ? "" : track.artist,
                        track.album == sheet.title ? "" : track.album].filter { !$0.isEmpty }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: compact ? 6 : 12) {
                Text(track.number)
                    .font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    .frame(minWidth: compact ? 17 : 26, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title.isEmpty ? "Track " + track.number : track.title)
                        .font(.system(size: 14, weight: .medium))
                    if !subtitle.isEmpty {
                        Text(subtitle.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    if !track.reference.isEmpty && track.reference != sheet.sharedFile {
                        Text(track.reference).font(.system(size: 12)).foregroundStyle(.secondary)
                            .lineLimit(expanded ? nil : 2).truncationMode(.middle)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !time.isEmpty {
                    Text(time).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                        .lineLimit(1).frame(maxWidth: compact ? 70 : 92, alignment: .trailing)
                        .layoutPriority(1)
                }
                Button {
                    expanded.toggle()
                } label: {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 18, height: 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(expanded ? "Hide track details" : "Show track details")
                .help(expanded ? "Hide track details" : "Show track details")
            }
            if expanded {
                FieldList(fields: track.fields)
            }
        }
        .padding(.vertical, 11)
    }
}

private struct FieldList: View {
    let fields: Fields

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 7) {
            ForEach(fields.keys.sorted(), id: \.self) { key in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(key).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        .frame(maxWidth: 125, alignment: .trailing)
                    Text(fields[key] ?? "").font(.system(size: 12))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
}
