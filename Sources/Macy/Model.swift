import AppKit
import Observation
import StorageKit

func sizeText(_ bytes: Int64) -> String {
    if bytes <= 0 { return "0 KB" }
    return bytes.formatted(.byteCount(style: .decimal, allowedUnits: [.kb, .mb, .gb, .tb],
                                      spellsOutZero: false))
}

enum Detail: Hashable {
    case npm, keptNpm, category(StorageKit.Category), settings

    var title: String {
        switch self {
        case .npm: "Unindexed npm files"
        case .keptNpm: "Other npm downloads"
        case .settings: "Preferences"
        case .category(let category):
            switch category {
            case .chrome: "Chrome cache"
            case .homebrew: "Homebrew downloads"
            case .pip: "Python package cache"
            case .docker: "Docker Desktop"
            case .simulators: "Xcode simulators"
            case .deviceSupport: "iPad & iPhone support"
            case .uv: "uv package cache"
            case .runtimes: "Codex runtimes"
            case .updates: "App updates"
            case .playwright: "Playwright browsers"
            case .derivedData: "Xcode build data"
            }
        }
    }

    var icon: String {
        switch self {
        case .npm: "shippingbox.fill"
        case .keptNpm: "shippingbox"
        case .settings: "gearshape"
        case .category(let c):
            switch c {
            case .chrome: "globe"
            case .homebrew: "arrow.down.circle"
            case .pip: "archivebox"
            case .simulators: "iphone.gen3"
            case .deviceSupport: "ipad"
            case .docker: "square.stack.3d.up"
            case .uv: "link"
            case .runtimes: "terminal"
            case .updates: "arrow.triangle.2.circlepath"
            case .playwright: "safari"
            case .derivedData: "hammer"
            }
        }
    }

    var advice: String {
        switch self {
        case .npm:
            "These files have been unchanged for 30 days or more and are absent from npm’s cache index. A lockfile can still use them. Keep them for offline installs. Your projects and installed packages stay in place."
        case .keptNpm:
            "These files are recent or still referenced by npm. Removing them can prevent offline installs. Macy leaves these downloads alone."
        case .category(let c):
            switch c {
            case .chrome:
                "In Chrome, press ⇧⌘Delete and choose a time range. Select only “Cached images and files”. Leave cookies, site data, history and passwords unchecked. Repeat for each profile if needed. Pages may load more slowly at first."
            case .homebrew:
                "Only compressed Homebrew bottles unchanged for 30 days are selectable. These are installers, separate from installed tools. Future installs may need to download them again."
            case .pip:
                "These are pip’s HTTP downloads. Keep them if you rely on offline installs. This estimate excludes installed packages, virtual environments and locally built wheels."
            case .simulators:
                "Simulator devices can contain app databases, test accounts and saved work. Review individual devices in Xcode under Window → Devices and Simulators. Keep any device with data you need."
            case .deviceSupport:
                "Xcode uses these symbols for physical device debugging and crash logs. Keep the versions used by your devices."
            case .docker:
                "The disk image can contain databases, images and running containers. Its size is not a cleanup estimate. Manage it in Docker Desktop. Measuring the image may prompt macOS to request access to Docker’s data."
            case .uv:
                "Some Python environments link directly to this cache. Check the link mode of your projects before considering uv’s own cache tools."
            case .runtimes:
                "These tools may be required by Codex to run tasks. Macy leaves installed runtimes in place."
            case .updates:
                "These files can belong to pending Wispr Flow, Notion or Antigravity updates. Let the apps finish their updates."
            case .playwright:
                "Automated tests and browser sessions may rely on these browser builds and profiles. Keep them until you’ve checked your test configurations."
            case .derivedData:
                "This includes build products, indexes and potentially local changes in package checkouts. Review it in Xcode after closing active builds."
            }
        case .settings: ""
        }
    }

    var application: String? {
        switch self {
        case .category(.chrome): "com.google.Chrome"
        case .category(.simulators), .category(.deviceSupport), .category(.derivedData): "com.apple.dt.Xcode"
        case .category(.docker): "com.docker.docker"
        default: nil
        }
    }
}

@Observable final class Model {
    var pet = PetKind.saved() {
        didSet {
            guard pet != oldValue else { return }
            pet.save()
            wake(greet: true)
            refreshStatus?()
        }
    }
    var capacity = Capacity.read()
    var survey: Survey?
    var page: Detail?
    var activity: String?
    var moved = false
    var probing = false
    var sleepy = false
    var greeting = false
    var note: String?
    var inProgress: Bool { activity != nil || moved || probing }
    var threshold = UserDefaults.standard.object(forKey: "threshold") as? Int ?? 20 {
        didSet { UserDefaults.standard.set(threshold, forKey: "threshold"); refreshStatus?() }
    }
    var automatic = UserDefaults.standard.object(forKey: "daily") as? Bool ?? true {
        didSet { UserDefaults.standard.set(automatic, forKey: "daily") }
    }
    var animations = !UserDefaults.standard.bool(forKey: "still") {
        didSet { UserDefaults.standard.set(!animations, forKey: "still") }
    }
    var visible = !UserDefaults.standard.bool(forKey: "hiddenPet") {
        didSet {
            UserDefaults.standard.set(!visible, forKey: "hiddenPet")
            refreshStatus?()
        }
    }

    @ObservationIgnored var refreshStatus: (() -> Void)?
    @ObservationIgnored var resetPosition: (() -> Void)?
    @ObservationIgnored private var scanJob: Task<Void, Never>?
    @ObservationIgnored private var sleepJob: Task<Void, Never>?
    @ObservationIgnored private var greetJob: Task<Void, Never>?

    var low: Bool { capacity.map { $0.free < Int64(threshold) * 1_000_000_000 } ?? false }

    var mood: PetMood {
        if inProgress { return .searching }
        if greeting { return .celebrating }
        if low { return .worried }
        return sleepy ? .sleepy : .happy
    }

    func wake(greet: Bool = false) {
        sleepy = false
        sleepJob?.cancel()
        sleepJob = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            self?.sleepy = true
        }
        if greet {
            greeting = true
            greetJob?.cancel()
            greetJob = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                self?.greeting = false
            }
        }
    }

    func readCapacity() {
        capacity = Capacity.read()
        refreshStatus?()
    }

    func scan() {
        guard !inProgress else { return }
        activity = "Starting scan"
        note = nil
        readCapacity()
        scanJob = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            defer { self.activity = nil; self.scanJob = nil; self.readCapacity() }
            do {
                let result = try await Survey.read { [weak self] category in
                    await self?.updateProgress(category)
                }
                try Task.checkCancellation()
                self.survey = result
            } catch is CancellationError {
                self.note = self.survey == nil ? "Scan stopped." : "Scan stopped. Showing the previous results."
            } catch {
                self.note = "The scan couldn’t finish. Try again when the disk is idle."
            }
        }
    }

    private func updateProgress(_ category: StorageKit.Category?) {
        activity = category.map { Detail.category($0).title } ?? "npm cache"
    }

    func stopScan() { scanJob?.cancel() }

    func checkDocker() {
        guard !inProgress else { return }
        probing = true
        Task {
            defer { probing = false }
            do { survey?.counts[.docker] = try await Survey.measure(.docker) }
            catch { note = "Docker’s storage could not be measured." }
        }
    }

    func clean(_ files: [CacheFile]) {
        guard !files.isEmpty, !inProgress else { return }
        moved = true
        let amount = sizeText(files.reduce(0) { $0 + $1.bytes })
        Task {
            let message: String
            do {
                try await Cleanup().sendToTrash(files)
                message = "Moved \(amount) to Trash. In Finder, delete only the Macy folder from Trash to reclaim space."
                wake(greet: true)
            } catch {
                message = error.localizedDescription
            }
            moved = false
            page = nil
            survey = nil
            scan()
            note = message
        }
    }

    var npm: CacheReport? { survey?.npm }
    var bottles: CacheReport? { survey?.bottles }

    func bytes(for topic: Detail) -> Int64? {
        switch topic {
        case .npm: npm?.eligible
        case .keptNpm: npm.map { $0.total - $0.eligible }
        case .category(.homebrew): bottles?.total
        case .category(let c): survey?.counts[c]?.bytes
        case .settings: nil
        }
    }

    func size(for topic: Detail) -> String {
        if case let .category(c) = topic {
            if c == .docker && survey?.counts[c] == nil { return "Check size" }
            if let item = survey?.counts[c], item.incomplete {
                return item.bytes == 0 ? "Unavailable" : "≥ " + sizeText(item.bytes)
            }
        }
        return bytes(for: topic).map(sizeText) ?? "Unavailable"
    }
}
