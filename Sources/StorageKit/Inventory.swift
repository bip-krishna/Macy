import Darwin
import Foundation

public enum Category: String, CaseIterable, Sendable {
    case chrome, homebrew, pip, simulators, deviceSupport, docker
    case uv, runtimes, updates, playwright, derivedData
}

/// Allocated bytes seen in the selected locations, never an estimate of reclaimable space.
public struct Measurement: Sendable {
    public let category: Category
    public let bytes: Int64
    public let incomplete: Bool
    public let locations: [URL]

    public init(category: Category, bytes: Int64, incomplete: Bool, locations: [URL]) {
        self.category = category
        self.bytes = bytes
        self.incomplete = incomplete
        self.locations = locations
    }
}

public enum Inventory {
    /// Runs synchronously on the caller's worker task. Uninstalled tools contribute zero.
    /// Access to Docker's private container is opt-in because macOS may prompt for it.
    public static func measure(
        _ category: Category, home: URL, includingDocker: Bool = false
    ) throws -> Measurement {
        try Task.checkCancellation()
        var usage = Usage()
        let caches = home.appending(path: "Library/Caches", directoryHint: .isDirectory)
        let developer = home.appending(path: "Library/Developer", directoryHint: .isDirectory)
        switch category {
        case .chrome:
            try usage.chrome(caches.appending(path: "Google/Chrome", directoryHint: .isDirectory))
        case .homebrew:
            try usage.folders(in: caches, ["Homebrew/downloads"])
        case .pip:
            try usage.folders(in: caches, ["pip/http", "pip/http-v2"])
        case .simulators:
            try usage.folders(in: developer, ["CoreSimulator/Devices"])
        case .deviceSupport:
            try usage.folders(in: developer, ["Xcode/iOS DeviceSupport"])
        case .docker:
            if includingDocker {
                usage.docker(home.appending(
                    path: "Library/Containers/com.docker.docker/Data/vms/0/data", directoryHint: .isDirectory
                ))
            } else {
                usage.incomplete = true
            }
        case .uv:
            try usage.folders(in: home, [".cache/uv"])
        case .runtimes:
            try usage.folders(in: home, [".cache/codex-runtimes"])
        case .updates:
            try usage.folders(in: caches, [
                "com.electron.wispr-flow.ShipIt", "com.google.antigravity.ShipIt",
                "notion.id.ShipIt", "com.google.antigravity/pending", "notion-updater/pending",
            ])
        case .playwright:
            try usage.folders(in: caches, ["ms-playwright", "ms-playwright-mcp"])
        case .derivedData:
            try usage.folders(in: developer, ["Xcode/DerivedData"])
        }
        return Measurement(
            category: category, bytes: usage.bytes, incomplete: usage.incomplete,
            locations: usage.locations.sorted { $0.path < $1.path }
        )
    }
}

private struct Usage {
    private struct Identity: Hashable {
        let device: dev_t
        let inode: ino_t
    }

    var bytes: Int64 = 0
    var incomplete = false
    var locations: [URL] = []
    private var links: Set<Identity> = []

    /// O_NOFOLLOW_ANY applies to every path component, including profile and parent folders.
    private mutating func openRoot(_ url: URL) -> Int32? {
        let fd = open(url.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW_ANY)
        guard fd >= 0 else {
            if errno != ENOENT { incomplete = true }
            return nil
        }
        return fd
    }

    mutating func folders(in parent: URL, _ names: [String]) throws {
        for name in names {
            try Task.checkCancellation()
            let url = parent.appending(path: name, directoryHint: .isDirectory)
            guard let fd = openRoot(url) else { continue }
            locations.append(url)
            try walk(fd, depth: 0)
        }
    }

    mutating func chrome(_ root: URL) throws {
        guard let fd = openRoot(root) else { return }
        let complete = try forEachEntry(fd) { _, name in
            guard let profile = String(validatingCString: name) else { return }
            let suffix = profile.dropFirst("Profile ".count)
            guard profile == "Default" ||
                (profile.hasPrefix("Profile ") && !suffix.isEmpty && suffix.utf8.allSatisfy { (48...57).contains($0) })
            else { return }
            let folder = root.appending(component: profile, directoryHint: .isDirectory)
            try folders(in: folder, ["Cache", "Code Cache"])
        }
        if !complete { incomplete = true }
    }

    mutating func docker(_ parent: URL) {
        guard let fd = openRoot(parent) else { return }
        defer { close(fd) }
        var info = stat()
        guard fstatat(fd, "Docker.raw", &info, AT_SYMLINK_NOFOLLOW) == 0 else {
            if errno != ENOENT { incomplete = true }
            return
        }
        guard info.st_mode & S_IFMT == S_IFREG else {
            incomplete = true
            return
        }
        locations.append(parent.appending(component: "Docker.raw", directoryHint: .notDirectory))
        count(info)
    }

    private mutating func count(_ info: stat) {
        if info.st_nlink > 1 {
            let identity = Identity(device: info.st_dev, inode: info.st_ino)
            guard links.insert(identity).inserted else { return }
        }
        // Darwin reports st_blocks in 512-byte units, including for sparse VM images.
        bytes += info.st_blocks * 512
    }

    /// Descriptor-relative metadata lookups bound memory to traversal depth and hard links.
    /// Follow neither symlinks nor submounts. Only open directories, never file contents.
    private mutating func walk(_ fd: Int32, depth: Int) throws {
        var parent = stat()
        guard fstat(fd, &parent) == 0 else {
            close(fd)
            incomplete = true
            return
        }
        let complete = try forEachEntry(fd) { directory, name in
            var info = stat()
            guard fstatat(directory, name, &info, AT_SYMLINK_NOFOLLOW) == 0,
                  info.st_dev == parent.st_dev else {
                incomplete = true
                return
            }
            switch info.st_mode & S_IFMT {
            case S_IFREG:
                count(info)
            case S_IFDIR:
                guard depth < 96 else {
                    incomplete = true
                    return
                }
                let child = openat(directory, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard child >= 0 else {
                    incomplete = true
                    return
                }
                try walk(child, depth: depth + 1)
            default:
                break
            }
        }
        if !complete { incomplete = true }
    }
}

/// Consumes fd on every path. The entry name is valid only during the callback.
private func forEachEntry(
    _ fd: Int32, body: (Int32, UnsafePointer<CChar>) throws -> Void
) throws -> Bool {
    guard let stream = fdopendir(fd) else {
        close(fd)
        return false
    }
    defer { closedir(stream) }
    let directory = dirfd(stream)
    while true {
        try Task.checkCancellation()
        errno = 0
        guard let entry = readdir(stream) else { return errno == 0 }
        try withUnsafePointer(to: &entry.pointee.d_name) { field in
            let name = UnsafeRawPointer(field).assumingMemoryBound(to: CChar.self)
            if name[0] == 46 && (name[1] == 0 || (name[1] == 46 && name[2] == 0)) { return }
            try body(directory, name)
        }
    }
}
