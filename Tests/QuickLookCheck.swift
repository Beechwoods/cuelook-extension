import AppKit
import Quartz
import UniformTypeIdentifiers

/// Route each sample through the system instead of directly constructing CueLook's controller.
@main
struct QuickLookCheck {
    @MainActor static func main() async throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let frame = NSRect(x: 0, y: 0, width: 760, height: 640)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "CueLook preview test"
        window.isReleasedWhenClosed = false
        window.center()
        let view = QLPreviewView(frame: frame, style: .normal)!
        window.contentView = view
        window.orderBack(nil)
        defer { view.close(); window.close() }
        for name in ["Room Tone.cue", "!.tags", "Notes.md"] {
            let url = URL(fileURLWithPath: "Samples/" + name)
            let type = try url.resourceValues(forKeys: [.contentTypeKey]).contentType
            print(name, type?.identifier ?? "unknown")
            view.autostarts = true
            view.previewItem = url as NSURL
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }
}
