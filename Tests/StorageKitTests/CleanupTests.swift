import Foundation
import Testing
@testable import StorageKit

struct CleanupTests {
    let fm = FileManager.default
    let later = Date.now.addingTimeInterval(32 * 86_400)
    private func fixture(_ run: (URL, URL, URL) throws -> Void) throws {
        let home = URL(filePath: "/private/tmp", directoryHint: .isDirectory).appending(path: "Macy-\(UUID())")
        let dir = home.appending(path: "Library/Caches/Homebrew/downloads", directoryHint: .isDirectory)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: home) }
        let eligible = dir.appending(path: String(repeating: "b", count: 64) + "--sample--1.0.arm64_tahoe.bottle.1.tar.gz")
        try Data(repeating: 22, count: 4096).write(to: eligible)
        try run(home, dir, eligible)
    }

    @Test func ignoresUnrecognizedFilesAndNeverMovesSiblings() throws {
        try fixture { home, dir, file in
            let extra = dir.appending(path: "my-project.tar.gz")
            try Data("project".utf8).write(to: extra)
            let bin = home.appending(path: "TestTrash")
            let cleanup = Cleanup(home: home, now: later) { try FileManager.default.moveItem(at: $0, to: bin) }
            let report = try cleanup.inspect(.homebrew)
            #expect(report.files.map(\.url.path) == [file.path])
            #expect(!report.busy)
            try cleanup.moveToTrash(report.files)
            #expect(fm.fileExists(atPath: extra.path))
            #expect(!fm.fileExists(atPath: file.path))
            #expect(try fm.contentsOfDirectory(atPath: bin.path) == [file.lastPathComponent])
        }
    }

    @Test(arguments: ["replace", "symlink", "hardlink", "partial", "duplicate", "empty", "recent"])
    func staleOrUnsafeRequestIsRejected(_ kind: String) throws {
        try fixture { home, dir, file in
            let cleanup = Cleanup(home: home, now: later) { _ in Issue.record("Unexpected transfer") }
            let initial = try cleanup.inspect(.homebrew).files
            let sibling = dir.appending(path: "other")
            var selection = initial
            switch kind {
            case "replace":
                try Data(repeating: 23, count: 4096).write(to: file, options: .atomic)
            case "symlink":
                try fm.moveItem(at: file, to: sibling)
                try fm.createSymbolicLink(at: file, withDestinationURL: sibling)
            case "hardlink": try fm.linkItem(at: file, to: sibling)
            case "partial": try Data().write(to: dir.appending(path: "test.incomplete"))
            case "duplicate": selection += initial
            case "empty": selection = []
            case "recent": try fm.setAttributes([.modificationDate: later], ofItemAtPath: file.path)
            default: Issue.record("Unknown case")
            }
            #expect(throws: (any Error).self) { try cleanup.moveToTrash(selection) }
            #expect(fm.fileExists(atPath: file.path))
        }
    }

    @Test func failedTrashRollsBack() throws {
        try fixture { home, _, file in
            let cleanup = Cleanup(home: home, now: later) { _ in throw CocoaError(.fileWriteNoPermission) }
            let report = try cleanup.inspect(.homebrew)
            #expect(report.files.count == 1)
            #expect(throws: CleanupError.self) { try cleanup.moveToTrash(report.files) }
            #expect(try Data(contentsOf: file) == Data(repeating: 22, count: 4096))
        }
    }

    @Test func rollbackDoesNotOverwriteNewDownload() throws {
        try fixture { home, _, file in
            let cleanup = Cleanup(home: home, now: later) { _ in
                try Data("new download".utf8).write(to: file)
                throw CocoaError(.fileWriteNoPermission)
            }
            let report = try cleanup.inspect(.homebrew)
            do {
                try cleanup.moveToTrash(report.files)
                Issue.record("Should have failed")
            } catch CleanupError.recovery(let folder) {
                #expect(try Data(contentsOf: folder.appending(path: file.lastPathComponent)).count == 4096)
                #expect(try Data(contentsOf: file) == Data("new download".utf8))
            }
        }
    }
}

extension CleanupTests {
    @Test func showsOnlyRecognizedPhysicalRecoveryGroups() async throws {
        let home = URL(filePath: "/private/tmp", directoryHint: .isDirectory).appending(path: "Macy-\(UUID())")
        let cache = home.appending(path: "Library/Caches")
        let group = cache.appending(path: "Macy - npm - 01234567-8", directoryHint: .isDirectory)
        try fm.createDirectory(at: group, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: home) }
        let previous = cache.appending(path: "Mochi - homebrew - ABCDEF12-3", directoryHint: .isDirectory)
        try fm.createDirectory(at: previous, withIntermediateDirectories: false)
        try fm.createSymbolicLink(at: cache.appending(path: "Macy - homebrew - 12345678-9"), withDestinationURL: home)
        let cleaner = Cleanup(home: home, now: .now) { _ in Issue.record("Read-only recovery check") }
        let found = await cleaner.recoveryGroups()
        #expect(found.map(\.path).sorted() == [group.path, previous.path].sorted())
    }
}
