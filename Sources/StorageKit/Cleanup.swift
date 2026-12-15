import Darwin
import Foundation

// Only these two cache formats have a write path. Inventory categories aren't commands.
public enum CacheKind: String, Sendable { case npm, homebrew }

public struct CacheFile: Identifiable, Hashable, Sendable {
    public let url: URL
    public var id: URL { url }
    public var bytes: Int64 { fingerprint.blocks * 512 }
    public let kind: CacheKind
    fileprivate let fingerprint: Fingerprint

    public var name: String {
        switch kind {
        case .npm: String(url.lastPathComponent.prefix(12)) + "…"
        case .homebrew: String(url.lastPathComponent.dropFirst(66))
        }
    }

    /// Relative to ~/.npm/_cacache, preserving the two hex buckets under content-v2/sha512.
    /// The scanner has validated every component. Homebrew bottles are already flat.
    fileprivate var folders: [String] {
        kind == .npm ? Array(url.pathComponents.dropLast().suffix(4)) : []
    }
}

public struct CacheReport: Sendable {
    public let total: Int64
    public let files: [CacheFile]
    public let busy: Bool
    public var eligible: Int64 { files.reduce(0) { $0 + $1.bytes } }
}

public enum CleanupError: LocalizedError {
    case changed, busy, unavailable, rolledBack, recovery(URL)

    public var errorDescription: String? {
        switch self {
        case .changed: "The selection changed. Scan again and check the new results."
        case .busy: "The cache was recently active. Let downloads finish, wait five minutes and scan again."
        case .unavailable: "Macy couldn’t verify this cache. No cleanup is available."
        case .rolledBack: "Couldn’t move the group to Trash. The files are back in their original locations."
        case .recovery(let folder): "Some files could not be returned. Check \(folder.path) in Finder."
        }
    }
}

private struct Fingerprint: Hashable, Sendable {
    let device: dev_t
    let inode: ino_t
    let size: off_t
    let blocks: Int64
    let mtime, mns, ctime, cns: Int

    init(_ s: stat) throws {
        guard s.st_uid == geteuid(), (s.st_mode & S_IFMT) == S_IFREG,
              s.st_nlink == 1, s.st_blocks > 0 else { throw CleanupError.changed }
        device = s.st_dev
        inode = s.st_ino
        size = s.st_size
        blocks = s.st_blocks
        mtime = s.st_mtimespec.tv_sec
        mns = s.st_mtimespec.tv_nsec
        ctime = s.st_ctimespec.tv_sec
        cns = s.st_ctimespec.tv_nsec
    }

    func sameFile(as other: Self) -> Bool {
        // A successful rename can change ctime.
        device == other.device && inode == other.inode && size == other.size &&
        blocks == other.blocks && mtime == other.mtime && mns == other.mns
    }
}

public struct Cleanup: Sendable {
    private let home: URL
    private let clock: @Sendable () -> Date
    private let trash: @Sendable (URL) throws -> Void

    public init() {
        home = FileManager.default.homeDirectoryForCurrentUser
        clock = { Date() }
        trash = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    }

    // Internal fixture seam. There is no UI or command-line path override.
    init(home: URL, now: Date, trash: @escaping @Sendable (URL) throws -> Void) {
        self.home = home
        clock = { now }
        self.trash = trash
    }

    public func inspect(_ kind: CacheKind) throws -> CacheReport {
        let now = clock()
        let root = home.appending(path: kind == .npm ? ".npm/_cacache" : "Library/Caches/Homebrew/downloads",
                                  directoryHint: .isDirectory)
        var directory = stat()
        guard lstat(root.path, &directory) == 0 else {
            if errno == ENOENT { return CacheReport(total: 0, files: [], busy: false) }
            throw CleanupError.unavailable
        }
        guard (directory.st_mode & S_IFMT) == S_IFDIR, directory.st_uid == geteuid(),
              isPhysicalDirectory(root) else { throw CleanupError.unavailable }

        let sources: [URL]
        let total: Int64
        var busy: Bool
        switch kind {
        case .npm:
            let report = try NpmIndex.inspect(root: root, now: now)
            total = report.totalBytes
            sources = report.candidates
            busy = report.recentlyActive
        case .homebrew:
            let inventory = try Inventory.measure(.homebrew, home: home)
            guard !inventory.incomplete else { throw CleanupError.unavailable }
            total = inventory.bytes
            let children = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            busy = Double(directory.st_mtimespec.tv_sec) > now.timeIntervalSince1970 - 300 ||
                children.contains { $0.pathExtension == "incomplete" }
            // Only versioned, compressed Homebrew bottles. Exclude casks, executables and partial downloads.
            let pattern = /^[0-9a-f]{64}--[A-Za-z0-9+@_.-]+--[A-Za-z0-9+@_.-]+\.bottle(\.[0-9]+)?\.tar\.gz$/
            sources = children.filter { $0.lastPathComponent.wholeMatch(of: pattern) != nil }
        }
        var files = [CacheFile]()
        for url in sources {
            try Task.checkCancellation()
            var s = stat()
            guard lstat(url.path, &s) == 0 else { throw CleanupError.changed }
            guard let stamp = try? Fingerprint(s), stamp.device == directory.st_dev,
                  Double(max(stamp.mtime, stamp.ctime) + 1) <= now.timeIntervalSince1970 - 30 * 86400 else {
                continue
            }
            files.append(CacheFile(url: url, kind: kind, fingerprint: stamp))
        }
        files.sort { $0.bytes == $1.bytes ? $0.name < $1.name : $0.bytes > $1.bytes }
        return CacheReport(total: total, files: files, busy: busy)
    }

    /// Re-scan all rules, stage only the exact approved files, then ask macOS to trash one group.
    /// No permanent removal, no copying across volumes, no overwriting a file created during rollback.
    public func moveToTrash(_ selection: [CacheFile]) throws {
        guard let kind = selection.first?.kind, Set(selection.map(\.id)).count == selection.count,
              selection.allSatisfy({ $0.kind == kind }) else { throw CleanupError.changed }
        let report = try inspect(kind)
        guard !report.busy else { throw CleanupError.busy }
        guard Set(selection).isSubset(of: Set(report.files)) else { throw CleanupError.changed }
        try Task.checkCancellation()
        let parent = home.appending(path: "Library/Caches", directoryHint: .isDirectory)
        let group = parent.appending(path: "Macy - \(kind.rawValue) - \(UUID().uuidString.prefix(10))",
                                     directoryHint: .isDirectory)
        let cacheFD = try directoryFD(parent)
        defer { close(cacheFD) }
        guard mkdirat(cacheFD, group.lastPathComponent, 0o700) == 0 else { throw CleanupError.unavailable }
        let staging = try directoryFD(group)
        defer { close(staging) }
        var moved: [CacheFile] = []
        var expected: [[String]: Set<String>] = [[]: []]
        var created: [(parent: [String], name: String)] = []
        do {
            for file in selection {
                try Task.checkCancellation()
                var path: [String] = []
                for component in file.folders {
                    let child = path + [component]
                    if expected[child] == nil {
                        let fd = try subdirectory(staging, path)
                        defer { close(fd) }
                        guard mkdirat(fd, component, 0o700) == 0 else { throw CleanupError.changed }
                        created.append((path, component))
                        expected[path, default: []].insert(component)
                        expected[child] = []
                    }
                    path = child
                }
                let destination = try subdirectory(staging, path)
                defer { close(destination) }
                try transfer(file, group: destination, restoring: false)
                moved.append(file)
                expected[path, default: []].insert(file.url.lastPathComponent)
                guard file.fingerprint.sameFile(as: try identity(destination, file.url.lastPathComponent))
                else { throw CleanupError.changed }
            }
            // Recheck the index after staging. An intervening install or index write aborts the batch.
            if kind == .npm, try inspect(.npm).busy { throw CleanupError.busy }
            // Validate every level, including the staging root, and all the original identities.
            for (path, names) in expected {
                let fd = try subdirectory(staging, path)
                defer { close(fd) }
                let url = path.isEmpty ? group : group.appending(path: path.joined(separator: "/"))
                var pathInfo = stat(), opened = stat()
                guard fstat(fd, &opened) == 0, lstat(url.path, &pathInfo) == 0,
                      pathInfo.st_ino == opened.st_ino, pathInfo.st_dev == opened.st_dev,
                      Set(try FileManager.default.contentsOfDirectory(atPath: url.path)) == names
                else { throw CleanupError.changed }
            }
            for file in moved {
                let fd = try subdirectory(staging, file.folders)
                defer { close(fd) }
                guard file.fingerprint.sameFile(as: try identity(fd, file.url.lastPathComponent))
                else { throw CleanupError.changed }
            }
            try Task.checkCancellation()
            try trash(group)
        } catch {
            var recovered = true
            for file in moved.reversed() {
                do {
                    let fd = try subdirectory(staging, file.folders)
                    defer { close(fd) }
                    try transfer(file, group: fd, restoring: true)
                } catch { recovered = false }
            }
            guard recovered else { throw CleanupError.recovery(group) }
            // Prune only empty directories created by this transfer, children first.
            for (path, name) in created.reversed() {
                guard let fd = try? subdirectory(staging, path) else { continue }
                defer { close(fd) }
                _ = unlinkat(fd, name, AT_REMOVEDIR)
            }
            _ = unlinkat(cacheFD, group.lastPathComponent, AT_REMOVEDIR)
            if let reason = error as? CleanupError { throw reason }
            throw CleanupError.rolledBack
        }
    }

    private func directoryFD(_ url: URL) throws -> Int32 {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW_ANY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw CleanupError.unavailable }
        return fd
    }

    private func subdirectory(_ root: Int32, _ path: [String]) throws -> Int32 {
        let relative = path.isEmpty ? "." : path.joined(separator: "/")
        let fd = openat(root, relative, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
        guard fd >= 0 else { throw CleanupError.changed }
        return fd
    }

    private func identity(_ parent: Int32, _ name: String) throws -> Fingerprint {
        var current = stat()
        guard fstatat(parent, name, &current, AT_SYMLINK_NOFOLLOW) == 0 else { throw CleanupError.changed }
        return try Fingerprint(current)
    }

    private func transfer(_ file: CacheFile, group: Int32, restoring: Bool) throws {
        let parent = try directoryFD(file.url.deletingLastPathComponent())
        defer { close(parent) }
        let name = file.url.lastPathComponent
        if restoring {
            guard file.fingerprint.sameFile(as: try identity(group, name)),
                  renameatx_np(group, name, parent, name, UInt32(RENAME_EXCL)) == 0
            else { throw CleanupError.changed }
        } else {
            guard try identity(parent, name) == file.fingerprint,
                  renameatx_np(parent, name, group, name, UInt32(RENAME_EXCL)) == 0
            else { throw CleanupError.changed }
        }
    }
}

extension Cleanup {
    /// Surface interrupted groups or Finder "Put Back" folders. Never merge or erase them automatically.
    @concurrent public func recoveryGroups() async -> [URL] {
        let parent = home.appending(path: "Library/Caches", directoryHint: .isDirectory)
        guard isPhysicalDirectory(parent),
              let names = try? FileManager.default.contentsOfDirectory(atPath: parent.path)
        else { return [] }
        return names.compactMap { name in
            guard name.wholeMatch(of: /(Macy|Mochi) - (npm|homebrew) - [A-F0-9]{8}-[A-F0-9]/) != nil else { return nil }
            let group = parent.appending(component: name, directoryHint: .isDirectory)
            return isPhysicalDirectory(group) ? group : nil
        }
    }
}
