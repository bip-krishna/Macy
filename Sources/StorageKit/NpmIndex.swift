import CryptoKit
import Darwin
import Foundation

/// Read-only reader for npm's cacache index-v5 and content-v2/sha512.
/// The result is an estimate. Reinspect before acting on any candidate.
public enum NpmIndex {
    public struct Report: Sendable {
        public let totalBytes: Int64
        public let candidates: [URL]
        public let otherBytes: Int64
        public let recentlyActive: Bool
    }

    public enum InspectionError: LocalizedError {
        case incomplete

        public var errorDescription: String? {
            "The npm cache changed or couldn't be verified. Try again when npm is idle."
        }
    }

    public static func inspect(root: URL, now: Date) throws -> Report {
        do {
            var scan = Scan()
            return try scan.read(root: root, now: now.timeIntervalSince1970)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Neither raw bucket paths nor errors containing registry keys belong in the UI.
            throw InspectionError.incomplete
        }
    }

    private struct Scan {
        var snapshot: [Node] = []
        var references: Set<String> = []

        mutating func read(root: URL, now: TimeInterval) throws -> Report {
            guard root.isFileURL, isPhysicalDirectory(root) else {
                throw InspectionError.incomplete
            }
            let base = try record(root, directory: true)
            let index = root.appendingPathComponent("index-v5", isDirectory: true)
            let content = root.appendingPathComponent("content-v2", isDirectory: true)
            let children = Set(try FileManager.default.contentsOfDirectory(atPath: root.path))
            guard children.isSubset(of: ["index-v5", "content-v2", "_lastverified", "tmp"]) else {
                throw InspectionError.incomplete
            }
            if children.contains("_lastverified") {
                _ = try record(root.appendingPathComponent("_lastverified", isDirectory: false), directory: false)
            }
            let tmp = root.appendingPathComponent("tmp", isDirectory: true)
            var busy = false
            if children.contains("tmp") {
                // Never follow or traverse a redirected temporary directory.
                do {
                    _ = try record(tmp, directory: true)
                    busy = !FileManager.default.isReadableFile(atPath: tmp.path)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    busy = true
                }
            }
            try walk(index, lengths: [2, 2, 60]) { scan, bucket, keyHash in
                try scan.readBucket(bucket, keyHash: keyHash)
            }
            guard !references.isEmpty else { throw InspectionError.incomplete }
            // Includes tmp and the index directories: a newly added bucket also counts as activity.
            busy = busy || snapshot.contains { !$0.olderThan(now - 300) }
            _ = try record(content, directory: true)
            guard try FileManager.default.contentsOfDirectory(atPath: content.path) == ["sha512"] else {
                throw InspectionError.incomplete
            }

            var candidates: [URL] = []
            var total: Int64 = 0
            var eligible: Int64 = 0
            let blobs = content.appendingPathComponent("sha512", isDirectory: true)
            try walk(blobs, lengths: [2, 2, 124]) { scan, blob, digest in
                total += blob.bytes
                guard !scan.references.contains(digest), blob.bytes > 0,
                      blob.olderThan(now - 30 * 86_400) else { return }
                candidates.append(blob.url)
                eligible += blob.bytes
            }

            // Recheck directories too, to catch buckets added or removed during enumeration.
            for node in snapshot.reversed() {
                try Task.checkCancellation()
                let current = try Node(node.url)
                guard current.matches(node.info), current.info.st_dev == base.info.st_dev else {
                    throw InspectionError.incomplete
                }
            }
            return Report(totalBytes: total, candidates: candidates, otherBytes: total - eligible,
                          recentlyActive: busy)
        }

        mutating func record(_ url: URL, directory: Bool) throws -> Node {
            try Task.checkCancellation()
            let node = try Node(url)
            let kind = node.info.st_mode & mode_t(S_IFMT)
            guard node.info.st_uid == geteuid(),
                  directory ? kind == mode_t(S_IFDIR) : (kind == mode_t(S_IFREG) && node.info.st_nlink == 1)
            else { throw InspectionError.incomplete }
            snapshot.append(node)
            return node
        }

        /// Both layouts split a lowercase hex digest into two directory prefixes and a leaf.
        mutating func walk(
            _ directory: URL, lengths: ArraySlice<Int>, prefix: String = "",
            visit: (inout Scan, Node, String) throws -> Void
        ) throws {
            _ = try record(directory, directory: true)
            let leaf = lengths.count == 1
            for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) {
                guard name.utf8.count == lengths.first,
                      name.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
                else { throw InspectionError.incomplete }
                let child = directory.appendingPathComponent(name, isDirectory: !leaf)
                if leaf {
                    let file = try record(child, directory: false)
                    try visit(&self, file, prefix + name)
                } else {
                    try walk(child, lengths: lengths.dropFirst(), prefix: prefix + name, visit: visit)
                }
            }
        }

        mutating func readBucket(_ bucket: Node, keyHash: String) throws {
            let fd = open(bucket.url.path, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { throw InspectionError.incomplete }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { try? handle.close() }
            var current = stat()
            guard fstat(fd, &current) == 0, bucket.matches(current),
                  current.st_size > 1, current.st_size <= 16 * 1024 * 1024,
                  let data = try handle.read(upToCount: Int(current.st_size)),
                  data.count == current.st_size, data.first == 10 else { throw InspectionError.incomplete }
            for line in data.dropFirst().split(separator: 10, omittingEmptySubsequences: false) {
                // cacache prefixes each JSON record with its SHA-1 checksum and a tab.
                let json = line.dropFirst(41)
                guard line.count > 41, line.dropFirst(40).first == 9,
                      line.prefix(40).elementsEqual(hex(Insecure.SHA1.hash(data: json)).utf8),
                      let entry = try JSONSerialization.jsonObject(with: json) as? [String: Any],
                      let key = entry["key"] as? String, !key.isEmpty,
                      hex(SHA256.hash(data: Data(key.utf8))) == keyHash else {
                    throw InspectionError.incomplete
                }
                // A null integrity is a tombstone. Keep even superseded references as a precaution.
                if entry["integrity"] is NSNull { continue }
                guard let integrity = entry["integrity"] as? String, integrity.hasPrefix("sha512-"),
                      let hash = Data(base64Encoded: String(integrity.dropFirst(7))),
                      hash.count == 64, "sha512-" + hash.base64EncodedString() == integrity else {
                    throw InspectionError.incomplete
                }
                references.insert(hex(hash))
            }
        }
    }

    private struct Node {
        let url: URL
        let info: stat
        var bytes: Int64 { info.st_blocks * 512 }

        init(_ url: URL) throws {
            var value = stat()
            guard lstat(url.path, &value) == 0 else { throw InspectionError.incomplete }
            self.url = url
            self.info = value
        }

        func olderThan(_ cutoff: TimeInterval) -> Bool {
            let seconds = max(info.st_mtimespec.tv_sec, info.st_ctimespec.tv_sec)
            return Double(seconds) + 1 <= cutoff
        }

        func matches(_ other: stat) -> Bool {
            info.st_dev == other.st_dev && info.st_ino == other.st_ino &&
            info.st_size == other.st_size && info.st_blocks == other.st_blocks &&
            info.st_mtimespec.tv_sec == other.st_mtimespec.tv_sec &&
            info.st_mtimespec.tv_nsec == other.st_mtimespec.tv_nsec &&
            info.st_ctimespec.tv_sec == other.st_ctimespec.tv_sec &&
            info.st_ctimespec.tv_nsec == other.st_ctimespec.tv_nsec
        }
    }

    private static func hex(_ bytes: some Sequence<UInt8>) -> String {
        let digits = Array("0123456789abcdef".utf8)
        var result: [UInt8] = []
        result.reserveCapacity(bytes.underestimatedCount * 2)
        for byte in bytes {
            result.append(digits[Int(byte >> 4)])
            result.append(digits[Int(byte & 15)])
        }
        return String(decoding: result, as: UTF8.self)
    }
}
