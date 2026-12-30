import AppKit
import Foundation

func testMarkdown() throws {
    let markdown = """
    # Heading 👋

    A **bold** and *italic* `command` with ~~removed text~~.\\
    After a hard break.

    7. First
    8. Second
       - Nested

       Continuing

    > Quoted

    ```swift
    let number = 42
        indented
    ```

    | Key | Value | Unit |
    | --- | --- | --- |
    | Example | | ms |
    | | **One** and *two* | |

    [Safe](https://example.org) [Local](file:///tmp/no) [Script](javascript:alert%281%29)
    ![Cover](https://example.org/picture.jpg) ![](file:///tmp/no)

    <script>literal()</script>

    ---

    Last paragraph.
    """
    let preview = try Markdown.render(markdown)
    let string = preview.string
    func attribute(_ key: NSAttributedString.Key, at text: String) -> Any? {
        let range = (string as NSString).range(of: text)
        precondition(range.location != NSNotFound, "Missing Markdown text: \(text)")
        return preview.attribute(key, at: range.location, effectiveRange: nil)
    }
    let heading = attribute(.font, at: "Heading 👋") as? NSFont
    let body = attribute(.font, at: "Last paragraph.") as? NSFont
    precondition((heading?.pointSize ?? 0) > (body?.pointSize ?? 0))
    precondition((attribute(.font, at: "bold") as? NSFont)?.fontDescriptor.symbolicTraits.contains(.bold) == true)
    precondition((attribute(.font, at: "italic") as? NSFont)?.fontDescriptor.symbolicTraits.contains(.italic) == true)
    precondition((attribute(.font, at: "command") as? NSFont)?.isFixedPitch == true)
    precondition(attribute(.strikethroughStyle, at: "removed text") as? Int == NSUnderlineStyle.single.rawValue)
    precondition(string.contains("text.\u{2028}After a hard break."))
    precondition(string.contains("7.\tFirst\n8.\tSecond\n•\tNested\nContinuing"))
    precondition(string.contains("▏\u{2002}Quoted"))
    precondition(string.contains("let number = 42\n    indented"))
    precondition((attribute(.font, at: "let number") as? NSFont)?.isFixedPitch == true)
    func cell(at text: String) -> NSTextTableBlock {
        let style = attribute(.paragraphStyle, at: text) as! NSParagraphStyle
        return style.textBlocks.first as! NSTextTableBlock
    }
    let key = cell(at: "Key")
    let unit = cell(at: "ms")
    precondition(key.table.numberOfColumns == 3 && key.startingRow == 0 && key.startingColumn == 0)
    precondition(unit.table === key.table && unit.startingRow == 1 && unit.startingColumn == 2)
    precondition(key.backgroundColor != nil && unit.backgroundColor == nil)
    precondition(string.contains("Key\nValue\nUnit\nExample\n\nms\n\nOne and two\n\nSafe"))
    precondition(cell(at: "One").startingColumn == 1 && cell(at: "One") === cell(at: "two"))
    precondition((attribute(.paragraphStyle, at: "Safe") as? NSParagraphStyle)?.textBlocks.isEmpty == true)
    precondition((attribute(.link, at: "Safe") as? URL)?.host == "example.org")
    precondition(attribute(.link, at: "Local") == nil)
    precondition(attribute(.link, at: "Script") == nil)
    precondition(string.contains("[Image: Cover] [Image]") && !string.contains("picture.jpg"))
    precondition(attribute(.attachment, at: "Cover") == nil)
    precondition(string.contains("<script>literal()</script>"))
    precondition(string.hasSuffix("Last paragraph."))

    let oversizedLine = String(repeating: "a", count: 8_193)
    do {
        _ = try Markdown.render(oversizedLine)
        preconditionFailure("Oversized line was accepted")
    } catch Markdown.RenderError.documentTooComplex {}
    let empty = try Markdown.render("")
    precondition(empty.length == 0)
}
