import Darwin
import Foundation
import StorageKit
import Testing

struct InventoryTests {
    private let manager = FileManager.default

    private func fixture(_ body: (URL) throws -> Void) throws {
        // Use a physical path. macOS exposes /tmp and /var as symbolic links.
        let parent = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
        let home = parent.appending(component: "Mochi-\(UUID())", directoryHint: .isDirectory)
        try manager.createDirectory(at: home, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: home) }
        try body(home)
    }

    @discardableResult
    private func sample(_ url: URL) throws -> Int64 {
        try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x61, count: 16_384).write(to: url)
        var info = stat()
        try #require(lstat(url.path, &info) == 0)
        return info.st_blocks * 512
    }

    @Test func chromeUsesOnlyRecognizedProfileCaches() throws {
        try fixture { home in
            let chrome = home.appending(path: "Library/Caches/Google/Chrome")
            let first = try sample(chrome.appending(path: "Default/Cache/Cache_Data/block"))
            let second = try sample(chrome.appending(path: "Profile 12/Code Cache/js/block"))
            try sample(chrome.appending(path: "Profile 12/Storage/Cache/block"))
            try sample(chrome.appending(path: "Profile backup/Cache/block"))
            try sample(chrome.appending(path: "Default/Cookies"))
            let result = try Inventory.measure(.chrome, home: home)
            #expect(!result.incomplete)
            #expect(result.bytes == first + second)
            #expect(result.locations.map(\.lastPathComponent) == ["Cache", "Code Cache"])
        }
    }

    @Test func skipsSymlinksAndCountsSharedInodeOnceAcrossRoots() throws {
        try fixture { home in
            let cache = home.appending(path: "Library/Caches/pip")
            let original = cache.appending(path: "http/blob")
            let bytes = try sample(original)
            let newer = cache.appending(path: "http-v2")
            try manager.createDirectory(at: newer, withIntermediateDirectories: true)
            try manager.linkItem(at: original, to: newer.appending(path: "linked"))
            try sample(home.appending(path: "elsewhere/file"))
            try manager.createSymbolicLink(
                at: newer.appending(path: "escape"), withDestinationURL: home.appending(path: "elsewhere")
            )
            let result = try Inventory.measure(.pip, home: home)
            #expect(!result.incomplete)
            #expect(result.locations.count == 2)
            #expect(result.bytes == bytes)
        }
    }

    @Test func rejectsSymlinkedParentAndPreservesPartialResults() throws {
        try fixture { home in
            let caches = home.appending(path: "Library/Caches")
            let bytes = try sample(caches.appending(path: "ms-playwright/file"))
            try sample(home.appending(path: "external/downloads/file"))
            for name in ["Homebrew", "ms-playwright-mcp"] {
                try manager.createSymbolicLink(
                    at: caches.appending(component: name), withDestinationURL: home.appending(path: "external")
                )
            }
            let brew = try Inventory.measure(.homebrew, home: home)
            #expect(brew.incomplete)
            #expect(brew.bytes == 0)
            #expect(brew.locations.isEmpty)
            let browsers = try Inventory.measure(.playwright, home: home)
            #expect(browsers.incomplete)
            #expect(browsers.bytes == bytes)
            #expect(browsers.locations.count == 1)
        }
    }

    @Test func dockerIsOptInAndUsesAllocatedSpace() throws {
        try fixture { home in
            let image = home.appending(path: "Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw")
            try sample(image)
            let file = try FileHandle(forWritingTo: image)
            try file.truncate(atOffset: 64 * 1024 * 1024)
            try file.close()
            var info = stat()
            try #require(lstat(image.path, &info) == 0)
            let skipped = try Inventory.measure(.docker, home: home)
            #expect(skipped.incomplete)
            #expect(skipped.locations.isEmpty)
            let result = try Inventory.measure(.docker, home: home, includingDocker: true)
            #expect(!result.incomplete)
            #expect(result.bytes == info.st_blocks * 512)
            #expect(result.locations.map(\.path) == [image.path])
        }
    }

    @Test func absentToolsContributeZero() throws {
        try fixture { home in
            for type in Category.allCases {
                let result = try Inventory.measure(type, home: home, includingDocker: true)
                #expect(!result.incomplete)
                #expect(result.bytes == 0)
                #expect(result.locations.isEmpty)
            }
        }
    }

    @Test func cancellationIsNotReportedAsACompleteMeasurement() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try Inventory.measure(.pip, home: URL(filePath: "/does-not-exist"))
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
