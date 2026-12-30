import AppKit
import Foundation

enum Markdown {
    enum RenderError: Error {
        case documentTooComplex
        case emptyPreview
    }

    static func render(_ source: String) throws -> NSAttributedString {
        guard source.utf8.count <= 512 * 1024 else { throw RenderError.documentTooComplex }

        var previousByte: UInt8 = 0
        var lineBytes = 0
        var lines = 1
        var quotationMarkers = 0
        var tablePipes = 0
        for byte in source.utf8 {
            if byte == 10 || byte == 13 {
                lineBytes = 0
                quotationMarkers = 0
                tablePipes = 0
                if byte == 13 || previousByte != 13 { lines += 1 }
            } else {
                lineBytes += 1
                if byte == 62 { quotationMarkers += 1 }
                if byte == 124 { tablePipes += 1 }
            }
            // Limit individual lines before parsing, including nested quotes and wide tables.
            guard lineBytes <= 8_192, lines <= 24_000, quotationMarkers <= 96,
                  tablePipes <= 66, byte != 0 else {
                throw RenderError.documentTooComplex
            }
            previousByte = byte
        }

        let parsed = try AttributedString(
            markdown: source,
            options: .init(
                allowsExtendedAttributes: false,
                interpretedSyntax: .full,
                failurePolicy: .throwError
            )
        )
        var renderer = Renderer()
        for (index, run) in parsed.runs.enumerated() {
            let components = run.presentationIntent?.components ?? []
            guard index < 24_000, components.count <= 48, renderer.output.length <= 768 * 1024 else {
                throw RenderError.documentTooComplex
            }
            try renderer.append(String(parsed[run.range].characters), run: run, components: components)
        }
        renderer.finishTableRow()
        guard renderer.output.length > 0 || source.allSatisfy(\.isWhitespace) else {
            throw RenderError.emptyPreview
        }
        return renderer.output
    }

    private struct TableCell {
        let tableID: Int
        let rowID: Int
        let column: Int
        let columnCount: Int
        let isHeader: Bool

        init?(components: [PresentationIntent.IntentType]) {
            guard components.count >= 3, case .tableCell(let column) = components[0].kind,
                  case .table(let columns) = components[2].kind,
                  columns.indices.contains(column) else { return nil }
            self.tableID = components[2].identity
            self.rowID = components[1].identity
            self.column = column
            self.columnCount = columns.count
            if case .tableHeaderRow = components[1].kind {
                self.isHeader = true
            } else {
                self.isHeader = false
            }
        }
    }

    private struct Typography: Hashable {
        var size: CGFloat = 14
        var bold = false
        var italic = false
        var monospaced = false
    }

    private struct Renderer {
        let output = NSMutableAttributedString(string: "")
        private var blockID: Int?
        private var blockStyle = NSParagraphStyle.default
        private var typography = Typography()
        private var codeBlock = false
        private var muted = false
        private var seenListItems: Set<Int> = []
        private var table = NSTextTable()
        private var tableID: Int?
        private var row = 0
        private var column = 0
        private var cellCount = 0
        private var cell: TableCell?
        private var fonts: [Typography: NSFont] = [:]

        mutating func append(
            _ text: String,
            run: AttributedString.Runs.Run,
            components: [PresentationIntent.IntentType]
        ) throws {
            let nextCell = TableCell(components: components)
            guard (nextCell?.columnCount ?? 0) <= 32 else { throw RenderError.documentTooComplex }
            let nextID = nextCell?.rowID ?? components.first?.identity
            if nextID == nil || nextID != blockID {
                finishTableRow()
                if output.length > 0, output.mutableString.character(at: output.length - 1) != 10 {
                    output.append(NSAttributedString(string: "\n", attributes: [.paragraphStyle: blockStyle]))
                }
                startBlock(components: components, cell: nextCell)
                blockID = nextID
            }
            if let nextCell {
                if cell == nil {
                    cellCount += nextCell.columnCount
                    guard cellCount <= 24_000 else { throw RenderError.documentTooComplex }
                    if tableID != nextCell.tableID {
                        tableID = nextCell.tableID
                        table = NSTextTable()
                        table.numberOfColumns = nextCell.columnCount
                        table.setContentWidth(100, type: .percentageValueType)
                        table.collapsesBorders = true
                        row = 0
                    }
                    cell = nextCell
                    column = 0
                    startCell(header: nextCell.isHeader)
                }
                advance(to: nextCell.column, in: nextCell)
            }

            let inline = run.inlinePresentationIntent ?? []
            let isImage = run.imageURL != nil
            let value: String
            if isImage {
                let alt = text.replacingOccurrences(of: "\u{FFFC}", with: "")
                value = alt.isEmpty ? "[Image]" : "[Image: \(alt)]"
            } else if inline.contains(.lineBreak) {
                value = "\u{2028}"
            } else {
                value = text.replacingOccurrences(of: "\u{FFFC}", with: "[Image]")
            }
            var style = typography
            style.bold = style.bold || inline.contains(.stronglyEmphasized)
            style.italic = inline.contains(.emphasized)
            style.monospaced = codeBlock || inline.contains(.code)
            var attributes: [NSAttributedString.Key: Any] = [
                .font: font(for: style),
                .foregroundColor: muted || isImage ? NSColor.secondaryLabelColor : NSColor.labelColor,
                .paragraphStyle: blockStyle
            ]
            if codeBlock || inline.contains(.code) {
                attributes[.backgroundColor] = NSColor.quaternaryLabelColor.withAlphaComponent(0.12)
            }
            if inline.contains(.strikethrough) {
                attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            if !isImage, let url = run.link, let scheme = url.scheme?.lowercased(),
               (scheme == "https" || scheme == "http"), url.host != nil {
                attributes[.link] = url
                attributes[.foregroundColor] = NSColor.linkColor
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
            }
            output.append(NSAttributedString(string: value, attributes: attributes))
        }

        private static let gridColor = NSColor(name: nil) { appearance in
            guard appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua else {
                return .separatorColor
            }
            return NSColor(srgbRed: 0.41, green: 0.41, blue: 0.41, alpha: 1)
        }

        private mutating func startCell(header: Bool) {
            let block = NSTextTableBlock(table: table, startingRow: row, rowSpan: 1,
                                        startingColumn: column, columnSpan: 1)
            block.setWidth(5, type: .absoluteValueType, for: .padding)
            block.setWidth(1, type: .absoluteValueType, for: .border)
            block.setBorderColor(Self.gridColor)
            if header { block.backgroundColor = .quaternaryLabelColor }
            let paragraph = NSMutableParagraphStyle()
            paragraph.textBlocks = [block]
            paragraph.lineSpacing = 2
            blockStyle = paragraph
        }

        // Foundation can skip empty cells. Give each column its own paragraph,
        // keeping inline runs in the same cell until the column changes.
        private mutating func advance(to target: Int, in cell: TableCell) {
            while column < target {
                output.append(NSAttributedString(string: "\n", attributes: [
                    .paragraphStyle: blockStyle, .font: font(for: typography)
                ]))
                column += 1
                if column < cell.columnCount { startCell(header: cell.isHeader) }
            }
        }

        mutating func finishTableRow() {
            if let cell {
                advance(to: cell.columnCount, in: cell)
                row += 1
                self.cell = nil
            }
        }

        private mutating func startBlock(components: [PresentationIntent.IntentType], cell: TableCell?) {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 3
            if blockStyle.textBlocks.first is NSTextTableBlock { paragraph.paragraphSpacingBefore = 10 }
            paragraph.paragraphSpacing = 9
            typography = Typography()
            muted = false
            codeBlock = false

            if let cell {
                typography.bold = cell.isHeader
                return
            }

            switch components.first?.kind {
            case .header(let level):
                typography.size = [28, 23, 19, 17, 15, 14][min(6, max(1, level)) - 1]
                typography.bold = true
                paragraph.paragraphSpacingBefore = output.length == 0 ? 0 : 12
                paragraph.paragraphSpacing = 7
            case .codeBlock:
                typography.size = 12.5
                typography.monospaced = true
                codeBlock = true
                paragraph.lineSpacing = 2
                paragraph.paragraphSpacing = 0
                paragraph.paragraphSpacingBefore = 4
            case .thematicBreak:
                muted = true
            default:
                break
            }

            var listIndent: CGFloat = 0
            var quoteDepth = 0
            var listItem: (id: Int, ordinal: Int)?
            var ordered = false
            for component in components {
                switch component.kind {
                case .listItem(let ordinal) where listItem == nil:
                    listItem = (component.identity, ordinal)
                case .orderedList:
                    if listIndent == 0 { ordered = true }
                    listIndent += 16
                case .unorderedList:
                    listIndent += 16
                case .blockQuote:
                    quoteDepth += 1
                default:
                    break
                }
            }

            var marker = ""
            let quoteIndent = CGFloat(min(quoteDepth, 6)) * 20
            var indent = min(listIndent, 96) + quoteIndent
            if quoteDepth > 0 {
                muted = true
                marker = "▏"
            }
            if let listItem {
                let listMarker = ordered ? "\(listItem.ordinal)." : "•"
                indent += ordered ? CGFloat(listMarker.count * 8) : 4
                if seenListItems.insert(listItem.id).inserted {
                    if !marker.isEmpty { marker += " " }
                    marker += listMarker
                }
                paragraph.paragraphSpacing = 4
            }
            if codeBlock {
                indent += 12
            }
            paragraph.headIndent = indent
            paragraph.firstLineHeadIndent = marker.isEmpty ? indent : max(0, indent - CGFloat(marker.count * 8 + 12))
            paragraph.defaultTabInterval = 28
            paragraph.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
            blockStyle = paragraph

            if !marker.isEmpty {
                // A block glyph can be wider than the first tab stop in fallback fonts.
                let separator = marker == "▏" ? "\u{2002}" : "\t"
                output.append(NSAttributedString(string: marker + separator, attributes: [
                    .font: NSFont.systemFont(ofSize: 13),
                    .foregroundColor: NSColor.secondaryLabelColor,
                    .paragraphStyle: paragraph
                ]))
            }
        }

        private mutating func font(for style: Typography) -> NSFont {
            if let font = fonts[style] { return font }
            let weight: NSFont.Weight = style.bold ? .semibold : .regular
            let base = style.monospaced
                ? NSFont.monospacedSystemFont(ofSize: style.size, weight: weight)
                : NSFont.systemFont(ofSize: style.size, weight: weight)
            var font = base
            if style.italic {
                let descriptor = base.fontDescriptor.withSymbolicTraits(base.fontDescriptor.symbolicTraits.union(.italic))
                font = NSFont(descriptor: descriptor, size: style.size) ?? base
            }
            fonts[style] = font
            return font
        }
    }
}
