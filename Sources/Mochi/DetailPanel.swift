import SwiftUI
import StorageKit

struct DetailPanel: View {
    let model: Model
    let topic: Detail
    let colors: Palette
    @State private var picks = Set<URL>()
    @State private var confirm = false
    @State private var showFiles = true

    private var report: CacheReport? {
        switch topic {
        case .npm: model.npm
        case .category(.homebrew): model.bottles
        default: nil
        }
    }

    private var selected: [CacheFile] {
        guard let report else { return [] }
        return topic == .npm ? report.files : report.files.filter { picks.contains($0.url) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: topic.icon).font(.system(size: 23)).foregroundStyle(colors.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.size(for: topic)).font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(topic == .npm ? "Potential cleanup" : "Space on disk").font(.caption).foregroundStyle(colors.sub)
                }
                Spacer()
            }
            Text(topic.advice).font(.system(size: 13)).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            if let report {
                editable(report)
            } else if topic == .npm || topic == .category(.homebrew) {
                Label("Couldn’t verify the cache. Scan again when downloads have finished. Cleanup is disabled.", systemImage: "lock.fill")
                    .foregroundStyle(colors.saffron).fixedSize(horizontal: false, vertical: true)
                Spacer()
            } else {
                guidance
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
        .disabled(model.inProgress)
        .alert("Move the selection to Trash?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Move to Trash", role: .destructive) { model.clean(selected) }
        } message: {
            Text("Mochi will recheck the selection (\(sizeText(selected.reduce(0) { $0 + $1.bytes }))) and move it to a folder in Trash. Future installs may need internet. Space is reclaimed when you delete that folder from Trash in Finder.")
        }
    }

    @ViewBuilder private func editable(_ report: CacheReport) -> some View {
        if report.busy {
            Label("Cleanup paused. Wait at least five minutes after the last cache activity, then scan again.",
                  systemImage: "clock.fill").foregroundStyle(colors.saffron).fixedSize(horizontal: false, vertical: true)
        }
        if report.files.isEmpty {
            Label("No files meet the cleanup rules.", systemImage: "checkmark.circle.fill").foregroundStyle(colors.green)
            Spacer()
        } else {
            HStack {
                Text("\(report.files.count) eligible files · \(sizeText(report.eligible))").fontWeight(.semibold)
                Spacer()
                if topic == .npm {
                    Button(showFiles ? "Hide files" : "Show files") { showFiles.toggle() }.buttonStyle(.link)
                } else if !picks.isEmpty {
                    Button("Deselect all") { picks.removeAll() }.buttonStyle(.link)
                }
            }
            if topic != .npm || showFiles {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(report.files) { file in
                            HStack {
                                if topic != .npm {
                                    Toggle(isOn: Binding(get: { picks.contains(file.url) }, set: { on in
                                        if on { picks.insert(file.url) } else { picks.remove(file.url) }
                                    })) { Text(file.name).lineLimit(1).truncationMode(.middle) }
                                        .toggleStyle(.checkbox)
                                } else {
                                    Text(file.name).font(.system(size: 12, design: .monospaced))
                                }
                                Spacer()
                                Text(sizeText(file.bytes)).monospacedDigit().foregroundStyle(colors.sub)
                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([file.url])
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                }.buttonStyle(.plain).help("Show in Finder").accessibilityLabel("Show file in Finder")
                            }
                            .help(file.url.path).padding(.horizontal, 10).frame(height: 32)
                            Divider()
                        }
                    }
                }.frame(maxHeight: .infinity).background(colors.surface, in: RoundedRectangle(cornerRadius: 10))
            } else {
                Spacer()
            }
            Text("Wait for any installs to finish. Files go to one folder in Trash. You decide when to remove it permanently.")
                .font(.system(size: 12)).foregroundStyle(colors.sub).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(selected.isEmpty ? "Choose files above" : "\(sizeText(selected.reduce(0) { $0 + $1.bytes })) selected")
                    .monospacedDigit()
                Spacer()
                Button("Move to Trash…") { confirm = true }
                    .controlSize(.large).buttonStyle(.borderedProminent).tint(Color(hex: 0x08725f))
                    .disabled(selected.isEmpty || report.busy || model.inProgress)
            }
        }
    }

    private var guidance: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Mochi won’t change these files.", systemImage: "lock.fill").foregroundStyle(colors.green)
            if topic == .category(.docker) {
                Button(model.survey?.counts[.docker] == nil ? "Measure Docker disk image" : "Check Docker again") {
                    model.checkDocker()
                }
                if let docker = model.survey?.counts[.docker], docker.incomplete {
                    Text("The image couldn’t be read with current permissions.").foregroundStyle(colors.saffron)
                } else if let docker = model.survey?.counts[.docker], docker.locations.isEmpty {
                    Text("No disk image at Docker’s default location.").foregroundStyle(colors.sub)
                }
            }
            if let bundle = topic.application,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                Button("Open \(url.deletingPathExtension().lastPathComponent)") {
                    NSWorkspace.shared.open(url)
                }.buttonStyle(.borderedProminent).tint(Color(hex: 0x08725f))
            }
            if case let .category(c) = topic, let value = model.survey?.counts[c], !value.locations.isEmpty {
                Divider()
                Text("Measured locations").font(.headline)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(value.locations, id: \.self) { url in
                            Text((url.path as NSString).abbreviatingWithTildeInPath)
                                .font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
