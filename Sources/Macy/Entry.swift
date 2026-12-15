import AppKit
import StorageKit

@main struct Entry {
    static func main() {
        // A read-only diagnostic, with no filenames or command-line cleanup options.
        if CommandLine.arguments.contains("--scan-only") {
            Task {
                do {
                    let scan = try await Survey.read()
                    for (kind, report) in [("npm", scan.npm), ("homebrew", scan.bottles)] {
                        if let report {
                            print(kind, "total", report.total, "eligible", report.eligible,
                                  "files", report.files.count, "busy", report.busy)
                        } else { print(kind, "unavailable") }
                    }
                    for category in Category.allCases {
                        guard let item = scan.counts[category] else { continue }
                        print(category.rawValue, item.bytes, item.incomplete ? "partial" : "scanned")
                    }
                    if let disk = Capacity.read() { print("free", disk.free, "total", disk.total) }
                    exit(0)
                } catch { exit(1) }
            }
            dispatchMain()
        }
        let app = NSApplication.shared
        #if DEBUG
        if CommandLine.arguments.contains("--render-previews") {
            app.setActivationPolicy(.prohibited)
            Task {
                do { try await Preview.export(); exit(0) }
                catch { print(error.localizedDescription); exit(1) }
            }
            app.run()
            return
        }
        #endif
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
