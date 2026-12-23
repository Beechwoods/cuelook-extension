import SwiftUI
import UniformTypeIdentifiers

@main
struct CueLookApp: App {
    var body: some Scene {
        Window("CueLook", id: "main") {
            Home()
        }
        .defaultSize(width: 690, height: 540)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}

struct Home: View {
    @State private var document: PreviewDocument?
    @State private var loadID: UUID?
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            if let document {
                HStack {
                    Button { self.document = nil } label: {
                        Label("Back", systemImage: "chevron.backward")
                    }
                    .keyboardShortcut(.cancelAction)
                    Spacer()
                    Text(document.filename).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    chooseFile
                }
                .padding(12)
                Divider()
                Preview(document: document).id(document.id)
            } else {
                Spacer()
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 96, height: 96)
                Text("CueLook").font(.system(size: 28, weight: .bold))
                Text("Quick Look for CUE sheets, m-TAGS and Markdown")
                    .font(.system(size: 15)).foregroundStyle(.secondary).padding(.top, 5)
                VStack(spacing: 7) {
                    Text("Select a file in Finder and press the space bar.").font(.headline)
                    Text("If the preview doesn’t appear, search System Settings for Quick Look and enable CueLook. You can quit this app after setup.")
                        .foregroundStyle(.secondary).frame(maxWidth: 390).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center).padding(.vertical, 25)
                HStack {
                    chooseFile.buttonStyle(.borderedProminent)
                    Menu("Try a Sample") {
                        ForEach(["Room Tone.cue", "!.tags", "Notes.md"], id: \.self) { name in
                            if let url = Bundle.main.url(forResource: name, withExtension: nil, subdirectory: "Samples") {
                                Button(Format(url).rawValue) { show(url) }
                            }
                        }
                    }.fixedSize()
                }.controlSize(.large)
                Spacer()
            }
        }
        .padding(document == nil ? 25 : 0)
        .frame(minWidth: 485, maxWidth: .infinity, minHeight: 400, maxHeight: .infinity)
        .navigationTitle(document?.filename ?? "CueLook")
        .onOpenURL { url in
            guard url.isFileURL else { return }
            show(url)
        }
        .disabled(loadID != nil)
        .overlay { if loadID != nil { ProgressView() } }
        .alert("Couldn’t preview file", isPresented: Binding(get: { error != nil }, set: { _ in error = nil })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }

    private var chooseFile: some View {
        Button("Choose File…") {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = ["cue", "tags", "mtags", "m-tags", "md", "markdown", "mdown", "mkd", "mkdn", "mdwn"]
                .compactMap { UTType(filenameExtension: $0) }
            panel.allowsMultipleSelection = false
            if panel.runModal() == .OK, let url = panel.url { show(url) }
        }
        .keyboardShortcut("o")
    }

    private func show(_ url: URL) {
        // Finder can send another open event while the previous file is loading.
        let id = UUID()
        loadID = id
        error = nil
        Task {
            defer { if loadID == id { loadID = nil } }
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try PreviewDocument.load(url)
                }.value
                if loadID == id { document = result }
            } catch {
                if loadID == id { self.error = error.localizedDescription }
            }
        }
    }
}
