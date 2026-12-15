#if DEBUG
import SwiftUI
import StorageKit

// Render the app's own view tree for layout checks. Never capture the desktop.
enum Preview {
    static func export() async throws {
        let folder = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory)
            .appending(path: ".build/previews", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let model = Model()
        model.survey = try await Survey.read()
        let cases: [(String, Detail?, ColorScheme)] = [
            ("storage", nil, .light), ("night", nil, .dark), ("npm", .npm, .light),
            ("homebrew", .category(.homebrew), .light), ("preferences", .settings, .light)
        ]
        for (name, page, scheme) in cases {
            model.page = page
            let view = Dashboard(model: model, close: {}, staticPet: true)
                .frame(width: 440, height: 624).environment(\.colorScheme, scheme)
            let host = NSHostingView(rootView: view)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 624),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            host.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(80))
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw CocoaError(.fileWriteUnknown) }
            host.cacheDisplay(in: host.bounds, to: rep)
            guard let png = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: folder.appending(path: name + ".png"))
        }
    }
}
#endif
