import SwiftUI
import Quartz

@main
struct Render {
    @MainActor
    static func main() async throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.finishLaunching()
        let output = URL(fileURLWithPath: "build/screens", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for name in ["Room Tone.cue", "!.tags", "Notes.md"] {
            let url = URL(fileURLWithPath: "Samples/" + name)
            for compact in [false, true] {
                let rect = NSRect(x: 0, y: 0, width: compact ? 340 : 760, height: compact ? 480 : 640)
                let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: compact ? .darkAqua : .aqua)
                let controller = PreviewViewController()
                try await controller.preparePreviewOfFile(at: url)
                let view = controller.view
                window.contentView?.addSubview(view)
                view.frame = rect
                view.layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds: 180_000_000)
                view.layoutSubtreeIfNeeded()
                let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                view.cacheDisplay(in: view.bounds, to: rep)
                let png = rep.representation(using: .png, properties: [:])!
                let filename = url.pathExtension + (compact ? "-compact" : "") + ".png"
                try png.write(to: output.appendingPathComponent(filename))
                print(filename, Int(view.frame.width), Int(view.frame.height), png.count)
                precondition(view.bounds.size == rect.size)
                view.removeFromSuperview()
            }
        }
    }
}
