#if os(macOS)
import AppKit
import DiagramCore
import SwiftUI

@main
private enum TableSketchMain {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments.dropFirst()
        if arguments.first == "--screenshot" {
            guard arguments.count == 2, let path = arguments.last else {
                fputs("Usage: TableSketch --screenshot <output.png>\n", stderr)
                exit(2)
            }
            do {
                try captureSample(at: URL(fileURLWithPath: path))
            } catch {
                fputs("Screenshot failed: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
        } else {
            NSApplication.shared.setActivationPolicy(.regular)
            TableSketchApplication.main()
        }
    }

    @MainActor
    private static func captureSample(at destination: URL) throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()

        let bounds = NSRect(x: 0, y: 0, width: 1280, height: 820)
        let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
        let view = NSHostingView(rootView: WorkspaceView(document: .constant(.sample)))
        view.sizingOptions = []
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = view
        window.setContentSize(bounds.size)
        window.orderFrontRegardless()

        // Give SwiftUI and AppKit a display cycle to populate scroll views and Canvas.
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        view.layoutSubtreeIfNeeded()
        window.display()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            throw CocoaError(.fileWriteUnknown)
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: destination, options: .atomic)
    }
}

@MainActor
private struct TableSketchApplication: App {
    @StateObject private var store = WorkspaceStore()

    var body: some Scene {
        Window("TableSketch", id: "workspace") {
            WorkspaceView(document: Binding(get: { store.document }, set: { store.update($0) }))
                .frame(minWidth: 900, minHeight: 620)
                .onAppear { NSApp.activate(ignoringOtherApps: true) }
                .alert("Workspace storage", isPresented: Binding(
                    get: { store.storageMessage != nil },
                    set: { if !$0 { store.storageMessage = nil } }
                )) {
                    Button("OK") { store.storageMessage = nil }
                } message: {
                    Text(store.storageMessage ?? "")
                }
        }
        .defaultSize(width: 1280, height: 820)
    }
}

@MainActor
private final class WorkspaceStore: ObservableObject {
    @Published private(set) var document = SketchDocument.sample
    @Published var storageMessage: String?
    private var file: URL?

    init() {
        do {
            let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: false)
            let workspace = support.appendingPathComponent("TableSketch/workspace.json")
            do {
                document = try JSONDecoder().decode(SketchDocument.self, from: Data(contentsOf: workspace))
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                // A first launch starts with the record shop.
            }
            file = workspace
        } catch {
            // Preserve a damaged or inaccessible save until the user can recover it.
            storageMessage = "TableSketch opened the sample because it could not load the workspace. Changes will stay in memory for this session. \(error.localizedDescription)"
        }
    }

    func update(_ next: SketchDocument) {
        document = next
        guard let file else { return }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: file, options: .atomic)
        } catch {
            storageMessage = "Your changes are visible here, but TableSketch could not save them. \(error.localizedDescription)"
        }
    }
}
#endif
