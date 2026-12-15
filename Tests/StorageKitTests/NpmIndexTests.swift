import CryptoKit
import Foundation
@testable import StorageKit
import Testing

struct NpmIndexTests {
    @Test func cleanupStagesOnlyApprovedOrphansInFakeTrash() throws {
        try withCache { fixture in
            let referenced = try fixture.blob(1)
            let orphan = try fixture.blob(2)
            let trash = fixture.home.appending(path: "FakeTrash", directoryHint: .isDirectory)
            let cleaner = Cleanup(home: fixture.home, now: .now.addingTimeInterval(31 * 86_400)) { group in
                let fm = FileManager.default
                try fm.moveItem(at: group, to: trash)
            }
            let report = try cleaner.inspect(.npm)
            #expect(!report.busy)
            try #require(report.files.map(\.url.path) == [orphan.path])
            try cleaner.moveToTrash(report.files)
            let fm = FileManager.default
            #expect(fm.fileExists(atPath: referenced.path))
            #expect(!fm.fileExists(atPath: orphan.path))
            #expect(try fm.contentsOfDirectory(atPath: trash.path) == ["content-v2"])
            let restoredPath = trash.appending(path: orphan.pathComponents.suffix(5).joined(separator: "/"))
            #expect(try Data(contentsOf: restoredPath) == Data(repeating: 2, count: 16_384))
            #expect(try cleaner.inspect(.npm).files.isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func failedBatchRestoresOriginalLayoutWithoutOverwritingNewDownloads(_ conflict: Bool) throws {
        try withCache { fixture in
            let first = try fixture.blob(2)
            let second = try fixture.blob(3)
            let unselected = try fixture.blob(4)
            let fm = FileManager.default
            let cleaner = Cleanup(home: fixture.home, now: .now.addingTimeInterval(31 * 86_400)) { group in
                let fm = FileManager.default
                for original in [first, second] {
                    let staged = group.appending(path: original.pathComponents.suffix(5).joined(separator: "/"))
                    #expect(fm.fileExists(atPath: staged.path))
                    #expect(!fm.fileExists(atPath: original.path))
                }
                if conflict { try Data("new download".utf8).write(to: first) }
                throw CocoaError(.fileWriteNoPermission)
            }
            let files = try cleaner.inspect(.npm).files.filter { $0.url.path != unselected.path }
            try #require(files.count == 2)
            do {
                try cleaner.moveToTrash(files)
                Issue.record("The simulated Trash operation should have failed")
            } catch CleanupError.recovery(let group) {
                #expect(conflict)
                let saved = group.appending(path: first.pathComponents.suffix(5).joined(separator: "/"))
                #expect(try Data(contentsOf: saved) == Data(repeating: 2, count: 16_384))
                #expect(try Data(contentsOf: first) == Data("new download".utf8))
            } catch CleanupError.rolledBack {
                #expect(!conflict)
                #expect(try Data(contentsOf: first) == Data(repeating: 2, count: 16_384))
                let caches = fixture.home.appending(path: "Library/Caches")
                #expect(try fm.contentsOfDirectory(atPath: caches.path).isEmpty)
            }
            #expect(try Data(contentsOf: second) == Data(repeating: 3, count: 16_384))
            #expect(try Data(contentsOf: unselected) == Data(repeating: 4, count: 16_384))
        }
    }

    @Test func newNpmReferenceInvalidatesPreviousSelection() throws {
        try withCache { fixture in
            let file = try fixture.blob(2)
            let cleaner = Cleanup(home: fixture.home, now: .now.addingTimeInterval(31 * 86_400)) { _ in
                Issue.record("An indexed npm download must not reach Trash")
            }
            let files = try cleaner.inspect(.npm).files
            try #require(files.count == 1)
            try fixture.writeIndex([1, 2])
            #expect(throws: CleanupError.self) { try cleaner.moveToTrash(files) }
            #expect(try Data(contentsOf: file) == Data(repeating: 2, count: 16_384))
        }
    }

    @Test func preservesHistoricalReferencesAndFindsOnlyStaleOrphans() throws {
        try withCache { fixture in
            let old = try fixture.blob(1)
            let current = try fixture.blob(2)
            let orphan = try fixture.blob(3)
            let recent = try fixture.blob(4)
            let future = Date.now.addingTimeInterval(31 * 86_400)
            try FileManager.default.setAttributes([.modificationDate: future], ofItemAtPath: recent.path)
            try fixture.writeIndex([1, 2, nil])
            let result = try NpmIndex.inspect(root: fixture.root, now: future)
            #expect(result.candidates.map(\.path) == [orphan.path])
            #expect(result.totalBytes > result.otherBytes)
            #expect(result.otherBytes > 0)
            #expect(!result.recentlyActive)
            for item in [old, current, orphan, recent] {
                #expect(FileManager.default.fileExists(atPath: item.path))
            }
        }
    }

    @Test func recentIndexAndBackdatedContentAreProtected() throws {
        try withCache { fixture in
            let blob = try fixture.blob(3)
            try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-60 * 86_400)],
                                                  ofItemAtPath: blob.path)
            let result = try NpmIndex.inspect(root: fixture.root, now: .now)
            #expect(result.recentlyActive)
            #expect(result.candidates.isEmpty)
            #expect(result.totalBytes == result.otherBytes)
        }
    }

    @Test func redirectedTemporaryDirectoryBlocksCleanup() throws {
        try withCache { fixture in
            try FileManager.default.createSymbolicLink(at: fixture.root.appendingPathComponent("tmp"),
                                                        withDestinationURL: fixture.root)
            let result = try NpmIndex.inspect(root: fixture.root, now: .now.addingTimeInterval(31 * 86_400))
            #expect(result.recentlyActive)
        }
    }

    @Test(arguments: ["empty", "torn", "bad-hash", "bad-key", "bad-sri", "missing", "new-schema",
                      "wrong-name", "linked-file", "linked-directory", "hard-link", "null-only"])
    func refusesAmbiguousCache(_ problem: String) throws {
        try withCache { fixture in
            let fm = FileManager.default
            let blob = try fixture.blob(5)
            let bucket = fixture.bucket
            switch problem {
            case "empty":
                try Data().write(to: bucket)
            case "torn":
                var data = try Data(contentsOf: bucket)
                data.removeLast()
                try data.write(to: bucket)
            case "bad-hash":
                var data = try Data(contentsOf: bucket)
                data[1] = data[1] == 97 ? 98 : 97
                try data.write(to: bucket)
            case "bad-key":
                try fixture.writeIndex([1], key: "different-key")
            case "bad-sri":
                try fixture.record("invalid-integrity").write(to: bucket)
            case "missing":
                try fm.removeItem(at: fixture.root.appendingPathComponent("index-v5"))
            case "new-schema":
                try fm.createDirectory(at: fixture.root.appendingPathComponent("index-v6"),
                                       withIntermediateDirectories: false)
            case "wrong-name":
                try fm.moveItem(at: blob, to: blob.deletingLastPathComponent().appendingPathComponent("bad"))
            case "linked-file":
                try fm.removeItem(at: blob)
                try fm.createSymbolicLink(at: blob, withDestinationURL: bucket)
            case "linked-directory":
                let folder = blob.deletingLastPathComponent()
                try fm.removeItem(at: folder)
                try fm.createSymbolicLink(at: folder, withDestinationURL: fixture.root)
            case "hard-link":
                try fm.linkItem(at: blob, to: fixture.root.appendingPathComponent("_lastverified"))
            case "null-only":
                try fixture.writeIndex([nil])
            default:
                Issue.record("Unknown fixture")
            }
            #expect(throws: NpmIndex.InspectionError.self) {
                try NpmIndex.inspect(root: fixture.root, now: .now.addingTimeInterval(31 * 86_400))
            }
        }
    }

    private func withCache(_ run: (Cache) throws -> Void) throws {
        let root = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
            .appendingPathComponent("Mochi-npm-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = Cache(home: root)
        try FileManager.default.createDirectory(at: root.appending(path: "Library/Caches"),
                                                withIntermediateDirectories: true)
        try fixture.writeIndex([1])
        _ = try fixture.blob(1)
        try run(fixture)
    }

    private struct Cache {
        let home: URL
        var root: URL { home.appending(path: ".npm/_cacache", directoryHint: .isDirectory) }

        var bucket: URL {
            path("index-v5", hash: SHA256.hash(data: Data("example".utf8)))
        }

        func blob(_ byte: UInt8) throws -> URL {
            let data = Data(repeating: byte, count: 16_384)
            let file = path("content-v2/sha512", hash: SHA512.hash(data: data))
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: file)
            return file
        }

        func record(_ integrity: String?, key: String = "example") throws -> Data {
            let value: [String: Any] = ["key": key, "integrity": integrity as Any? ?? NSNull()]
            let json = try JSONSerialization.data(withJSONObject: value)
            let checksum = hex(Insecure.SHA1.hash(data: json))
            return Data("\n\(checksum)\t".utf8) + json
        }

        func writeIndex(_ bytes: [UInt8?], key: String = "example") throws {
            try FileManager.default.createDirectory(at: bucket.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            var data = Data()
            for byte in bytes {
                let integrity = byte.map {
                    "sha512-" + Data(SHA512.hash(data: Data(repeating: $0, count: 16_384))).base64EncodedString()
                }
                data.append(try record(integrity, key: key))
            }
            try data.write(to: bucket)
        }

        private func path(_ folder: String, hash: some Digest) -> URL {
            let name = hex(hash)
            let segments = "\(name.prefix(2))/\(name.dropFirst(2).prefix(2))/\(name.dropFirst(4))"
            return root.appendingPathComponent("\(folder)/\(segments)", isDirectory: false)
        }

        private func hex(_ digest: some Digest) -> String {
            digest.map { String(format: "%02x", $0) }.joined()
        }
    }
}
