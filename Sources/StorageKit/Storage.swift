import Foundation

public struct Capacity: Sendable {
    public let free: Int64
    public let total: Int64

    public static func read() -> Self? {
        guard let data = try? FileManager.default.homeDirectoryForCurrentUser
            .resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey]),
            let free = data.volumeAvailableCapacity, let total = data.volumeTotalCapacity,
            free >= 0, total > 0, free <= total else { return nil }
        return Self(free: Int64(free), total: Int64(total))
    }
}

public struct Survey: Sendable {
    public let date: Date
    public let recoveryGroups: [URL]
    public let npm: CacheReport?
    public let bottles: CacheReport?
    public var counts: [Category: Measurement]

    public static func read(progress: @Sendable (Category?) async -> Void = { _ in }) async throws -> Survey {
        let cleaner = Cleanup()
        await progress(nil)
        let npm = try? await cleaner.scan(.npm)
        try Task.checkCancellation()
        await progress(.homebrew)
        let bottles = try? await cleaner.scan(.homebrew)
        var counts = [Category: Measurement]()
        for category in Category.allCases where category != .docker && category != .homebrew {
            try Task.checkCancellation()
            await progress(category)
            counts[category] = try await measure(category)
        }
        try Task.checkCancellation()
        return Self(date: Date(), recoveryGroups: await cleaner.recoveryGroups(), npm: npm, bottles: bottles, counts: counts)
    }

    @concurrent public static func measure(_ category: Category) async throws -> Measurement {
        try Inventory.measure(category, home: FileManager.default.homeDirectoryForCurrentUser,
                              includingDocker: category == .docker)
    }
}

extension Cleanup {
    @concurrent func scan(_ kind: CacheKind) async throws -> CacheReport {
        try inspect(kind)
    }

    @concurrent public func sendToTrash(_ files: [CacheFile]) async throws {
        try moveToTrash(files)
    }
}

// Foundation can strip /private from canonical file URLs. Let the kernel check the whole path.
func isPhysicalDirectory(_ url: URL) -> Bool {
    let fd = open(url.path, O_DIRECTORY | O_CLOEXEC | O_RDONLY | O_NOFOLLOW_ANY)
    guard fd >= 0 else { return false }
    close(fd)
    return true
}
