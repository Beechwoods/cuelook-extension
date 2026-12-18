import Quartz
import SwiftUI
import OSLog

@objc(CueLookPreviewController)
final class PreviewViewController: NSViewController, QLPreviewingController {
    private let host = NSHostingView(rootView: AnyView(ProgressView()))

    override func loadView() {
        let size = NSSize(width: 760, height: 640)
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        view = host
        preferredContentSize = size
    }

    func preparePreviewOfFile(at url: URL) async throws {
        _ = view
        let document = try await Task.detached(priority: .userInitiated) {
            try PreviewDocument.load(url)
        }.value
        try Task.checkCancellation()
        host.rootView = AnyView(Preview(document: document).id(document.id))
        // Keep routing diagnostics independent of file names, paths and contents.
        let log = Logger(subsystem: "com.weneedanark.cuelook.preview", category: "Rendering")
        switch document.content {
        case .music: log.info("Prepared \(document.format.rawValue, privacy: .public) track list")
        case .markdown: log.info("Prepared Markdown preview")
        case .source: log.info("Prepared plain text preview")
        }
    }
}
