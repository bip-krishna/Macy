import SwiftUI
import StorageKit

struct Dashboard: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var model: Model
    var close: () -> Void
    var staticPet = false
    @State private var showingPets = false
    private var colors: Palette { Palette(dark: scheme == .dark) }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 18).frame(height: 54)
            if let page = model.page {
                if page == .settings {
                    preferences
                } else {
                    DetailPanel(model: model, topic: page, colors: colors).id(page)
                }
            } else {
                overview
            }
            Divider().opacity(0.7)
            footer.padding(.horizontal, 20).frame(height: 51)
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .foregroundStyle(colors.ink)
        .tint(colors.green)
        .background(colors.paper)
        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).strokeBorder(colors.line))
        .onExitCommand(perform: dismiss)
    }

    private func dismiss() {
        if model.moved { return }
        if model.page == nil { close() } else { model.page = nil }
    }

    private var header: some View {
        HStack(spacing: 9) {
            if model.page != nil {
                iconButton("chevron.left", "Back to storage") { model.page = nil }
                    .disabled(model.moved)
            } else {
                Image(systemName: "pawprint.fill").foregroundStyle(colors.green)
                    .font(.system(size: 17, weight: .semibold))
            }
            Text(model.page?.title ?? "Macy")
                .font(.system(size: model.page == nil ? 19 : 16, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer()
            if model.page == nil {
                if model.low {
                    Text("Low space").foregroundStyle(colors.saffron)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(colors.saffron.opacity(0.10), in: Capsule())
                }
                Button {
                    showingPets.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Text("Pets").font(.system(size: 12, weight: .semibold, design: .rounded))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(colors.green)
                    .padding(.horizontal, 10).frame(height: 26)
                    .background(colors.green.opacity(0.1), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Choose your desktop pet")
                .accessibilityValue(model.pet.title)
                .popover(isPresented: $showingPets, arrowEdge: .bottom) {
                    PetChooser(model: model) { showingPets = false }
                        .frame(width: 372).padding(16).background(colors.paper)
                }
                iconButton("gearshape", "Preferences") { model.page = .settings }
            }
            iconButton("xmark", "Close") { close() }.disabled(model.moved)
        }
    }

    private func iconButton(_ icon: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                .frame(width: 26, height: 26).foregroundStyle(colors.sub)
                .background(colors.ink.opacity(0.055), in: Circle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
    }

    private var overview: some View {
        VStack(spacing: 0) {
            Meadow(model: model, staticPet: staticPet).padding(.horizontal, 18)
            if model.survey != nil {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let groups = model.survey?.recoveryGroups, !groups.isEmpty {
                            VStack(alignment: .leading, spacing: 7) {
                                Label("Check a previous transfer", systemImage: "folder.badge.questionmark")
                                    .foregroundStyle(colors.saffron)
                                Text("A transfer was interrupted or put back from Trash. The original files may be in this folder.")
                                    .fixedSize(horizontal: false, vertical: true)
                                Button("Show in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting(groups)
                                }
                            }.padding(12).background(colors.saffron.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                        }
                        if let note = model.note {
                            HStack(alignment: .top, spacing: 10) {
                                Text(note).fixedSize(horizontal: false, vertical: true)
                                Spacer()
                                iconButton("xmark", "Dismiss message") { model.note = nil }
                            }.padding(12).background(colors.green.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                        }
                        quick
                        group("Review first", topics: [.category(.homebrew), .category(.chrome), .category(.pip)])
                        group("Protected", locked: true, topics: [.category(.simulators), .category(.deviceSupport),
                              .category(.docker), .keptNpm, .category(.updates), .category(.uv),
                              .category(.runtimes), .category(.playwright), .category(.derivedData)])
                        Text("Sizes show disk use in the folders Macy checks. Some files may share disk space. macOS manages the full System Data category.")
                            .font(.system(size: 12)).foregroundStyle(colors.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }.padding(18)
                }
            } else {
                VStack(spacing: 10) {
                    if let activity = model.activity {
                        ProgressView().controlSize(.small)
                        Text("Checking \(activity)…").font(.headline)
                        Text("This scan only measures files.").foregroundStyle(colors.sub)
                    } else {
                        Image(systemName: "magnifyingglass").font(.title).foregroundStyle(colors.green)
                        Text(model.note ?? "Ready to check your caches").font(.headline)
                        Text("Run a scan to see what can be cleaned.").foregroundStyle(colors.sub)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var quick: some View {
        let report = model.npm
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Quick cleanup").font(.system(size: 15, weight: .bold))
                Spacer()
                Text("Confirmation required").font(.system(size: 11)).foregroundStyle(colors.sub)
            }
            Button {
                model.page = .npm
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "shippingbox.fill")
                        .font(.system(size: 18)).foregroundStyle(colors.green)
                        .frame(width: 38, height: 38)
                        .background(colors.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Unindexed npm files").fontWeight(.semibold)
                        if let report {
                            Text(report.busy ? "Paused · recent activity" :
                                 report.files.isEmpty ? "No eligible files" : "\(report.files.count) files · 30+ days old")
                                .foregroundStyle(report.busy ? colors.saffron : colors.sub)
                        } else {
                            Text("Index unavailable").foregroundStyle(colors.saffron)
                        }
                    }.font(.system(size: 12))
                    Spacer(minLength: 3)
                    if let report {
                        Text(sizeText(report.eligible)).font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(colors.green).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    chevron
                }
                .padding(.horizontal, 13).frame(height: 67).background(colors.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(colors.green.opacity(0.24)))
                .contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(model.activity != nil)
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(colors.sub)
    }

    private func group(_ title: String, locked: Bool = false, topics: [Detail]) -> some View {
        let items = topics.filter { topic in
            if case let .category(c) = topic, model.survey?.counts[c]?.incomplete == true { return true }
            return model.bytes(for: topic) != 0
        }
        return VStack(alignment: .leading, spacing: 8) {
            if !items.isEmpty {
                HStack(spacing: 7) {
                    Text(title).font(.system(size: 15, weight: .bold))
                    Spacer()
                    Text(locked ? "View only" : "Choose what to keep")
                        .font(.system(size: 11)).foregroundStyle(colors.sub)
                }
                VStack(spacing: 0) {
                    ForEach(items, id: \.self) { topic in
                        if topic != items.first { Divider().padding(.leading, 45) }
                        Button {
                            model.page = topic
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: topic.icon).frame(width: 22)
                                    .foregroundStyle(locked ? colors.sub : colors.saffron)
                                Text(topic.title).lineLimit(1)
                                Spacer()
                                Text(model.size(for: topic)).foregroundStyle(colors.sub).monospacedDigit()
                                chevron
                            }.padding(.horizontal, 13).frame(height: 40).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(model.activity != nil)
                    }
                }.background(colors.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(colors.line))
            }
        }
    }

    private func preference(_ label: String, _ value: Binding<Bool>) -> some View {
        HStack {
            Text(label)
            Spacer()
            Toggle(label, isOn: value).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }

    private var preferences: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                PetChooser(model: model)
                VStack(spacing: 14) {
                    preference("Show desktop pet", $model.visible)
                    preference("Animate Macy", $model.animations)
                    Button("Return Macy to the corner") { model.resetPosition?() }
                        .buttonStyle(.link).frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                HStack {
                    Text("Look worried below")
                    Spacer()
                    Picker("Low space", selection: $model.threshold) {
                        ForEach([5, 10, 15, 20, 30, 50], id: \.self) { value in Text("\(value) GB").tag(value) }
                    }.labelsHidden().frame(width: 90)
                }
                preference("Scan daily while running", $model.automatic)
                Text("Macy checks free space every 30 minutes. Drag to move the pet or right-click for shortcuts.")
                    .fixedSize(horizontal: false, vertical: true).foregroundStyle(colors.sub)
                Divider()
                Label("Local only", systemImage: "lock.fill").fontWeight(.semibold)
                Text("Scans never move files. Cleanup needs your approval every time. Macy never empties Trash.")
                    .fixedSize(horizontal: false, vertical: true).foregroundStyle(colors.sub)
                Button("Quit Macy") { NSApp.terminate(nil) }
            }.padding(.horizontal, 20).padding(.bottom, 16)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if model.inProgress {
                ProgressView().controlSize(.small)
                Text(model.activity ?? (model.moved ? "Checking files and moving to Trash…" : "Measuring Docker…"))
                    .lineLimit(1)
                Spacer()
                if model.activity != nil {
                    Button("Stop") { model.stopScan() }.buttonStyle(.bordered)
                }
            } else {
                if let survey = model.survey {
                    Image(systemName: "clock")
                    Text("Scanned \(survey.date.formatted(date: .abbreviated, time: .shortened))")
                } else {
                    Image(systemName: "lock")
                    Text("On this Mac only")
                }
                Spacer()
                Button {
                    model.page = nil
                    model.scan()
                } label: {
                    Label(model.survey == nil ? "Scan now" : "Scan again", systemImage: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                }.buttonStyle(.borderedProminent).tint(Color(hex: 0x0d7764))
                    .keyboardShortcut("r")
            }
        }.font(.system(size: 12)).foregroundStyle(colors.sub)
    }
}
