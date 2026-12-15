import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = Model()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let pet = floatingPanel(size: CGSize(width: 100, height: 100), desktopPet: true)
    private let board = floatingPanel(size: CGSize(width: 440, height: 624), desktopPet: false)
    private var monitor: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        item.button?.target = self
        item.button?.action = #selector(menuBarClick)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.setAccessibilityLabel("Macy storage")
        item.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Macy")

        let sprite = PetView(rootView: DesktopPet(model: model))
        sprite.clicked = { [weak self] in self?.showBoard() }
        sprite.relocated = { [weak self] in self?.finishDrag() }
        sprite.rightClickMenu = menu
        sprite.setAccessibilityElement(true)
        sprite.setAccessibilityRole(.button)
        sprite.setAccessibilityLabel("Macy. Open Mac storage")
        pet.contentView = sprite
        pet.setContentSize(CGSize(width: 100, height: 100))
        if let saved = UserDefaults.standard.string(forKey: "petPosition") {
            pet.setFrameOrigin(NSPointFromString(saved))
        } else { homePosition() }
        keepOnScreen()

        let host = NSHostingView(rootView: Dashboard(model: model, close: { [weak self] in self?.board.orderOut(nil) }))
        host.sizingOptions = []
        board.contentView = host
        board.isMovableByWindowBackground = true
        board.title = "Macy storage"
        model.refreshStatus = { [weak self] in self?.refresh() }
        model.resetPosition = { [weak self] in
            self?.homePosition()
            self?.finishDrag()
            self?.model.visible = true
        }
        refresh()
        showBoard()
        model.scan()
        monitor = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1800), tolerance: .seconds(60)) } catch { return }
                guard let self else { return }
                self.model.readCapacity()
                guard self.model.automatic, self.model.page == nil, !self.model.inProgress,
                      let last = self.model.survey?.date, Date().timeIntervalSince(last) >= 86_400
                else { continue }
                self.model.scan()
            }
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        keepOnScreen()
        if board.isVisible { positionBoard() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showBoard()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if model.moved { return .terminateCancel }
        model.stopScan()
        monitor?.cancel()
        return .terminateNow
    }

    @objc private func menuBarClick() {
        if let button = item.button, let event = NSApp.currentEvent,
           event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            menu.popUp(positioning: nil, at: .init(x: 0, y: button.bounds.maxY + 4), in: button)
        } else if board.isVisible && board.isKeyWindow {
            board.orderOut(nil)
        } else { showBoard() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, enabled: Bool = true) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }
        menu.autoenablesItems = false
        add("Open storage", #selector(showBoard))
        add("Scan now", #selector(runScan), enabled: !model.inProgress)
        menu.addItem(.separator())
        let selector = NSMenuItem(title: "Choose pet", action: nil, keyEquivalent: "")
        let choices = NSMenu(title: "Choose pet")
        for kind in PetKind.allCases {
            let choice = NSMenuItem(title: kind.title, action: #selector(selectPet(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = kind.rawValue
            choice.state = kind == model.pet ? .on : .off
            choices.addItem(choice)
        }
        selector.submenu = choices
        menu.addItem(selector)
        add(model.visible ? "Hide Macy" : "Show Macy", #selector(togglePet))
        add("Preferences…", #selector(preferences), enabled: !model.moved)
        menu.addItem(.separator())
        add("Quit Macy", #selector(quit), enabled: !model.moved)
    }

    @objc private func selectPet(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let kind = PetKind(rawValue: id) else { return }
        model.pet = kind
    }

    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func togglePet() { model.visible.toggle() }
    @objc private func preferences() { model.page = .settings; showBoard() }
    @objc private func runScan() { model.page = nil; showBoard(); model.scan() }

    @objc private func showBoard() {
        model.readCapacity()
        model.wake()
        if !board.isVisible { positionBoard() }
        NSApp.activate()
        board.makeKeyAndOrderFront(nil)
    }

    private func refresh() {
        let info = model.capacity.map { "\(sizeText($0.free)) free" } ?? "Storage"
        item.button?.toolTip = "Macy · \(info)\nClick for storage, right-click for options."
        item.button?.title = model.low ? "!" : ""
        pet.contentView?.setAccessibilityLabel("Macy the \(model.pet.title). Open Mac storage")
        pet.contentView?.toolTip = "\(info) · Click for storage or drag to move me"
        if model.visible && !pet.isVisible { pet.orderFrontRegardless() }
        if !model.visible && pet.isVisible { pet.orderOut(nil) }
    }

    private func homePosition() {
        guard let bounds = NSScreen.main?.visibleFrame else { return }
        pet.setFrameOrigin(.init(x: bounds.maxX - pet.frame.width - 22, y: bounds.minY + 14))
    }

    private func finishDrag() {
        keepOnScreen()
        UserDefaults.standard.set(NSStringFromPoint(pet.frame.origin), forKey: "petPosition")
    }

    private func keepOnScreen() {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: pet.frame.midX, y: pet.frame.midY)) })
        else { homePosition(); return }
        let bounds = screen.visibleFrame
        pet.setFrameOrigin(CGPoint(x: min(max(bounds.minX, pet.frame.minX), bounds.maxX - pet.frame.width),
                                   y: min(max(bounds.minY, pet.frame.minY), bounds.maxY - pet.frame.height)))
    }

    private func positionBoard() {
        let screen = model.visible ? pet.screen : item.button?.window?.screen
        guard let frame = (screen ?? NSScreen.main)?.visibleFrame.insetBy(dx: 10, dy: 10) else { return }
        let w = min(frame.width, 440)
        let h = min(frame.height, 624)
        let left = pet.frame.minX - 12 - w
        let x = model.visible ? (left >= frame.minX ? left : pet.frame.maxX + 12) : frame.maxX - w
        let y = model.visible ? pet.frame.midY - h / 2 : frame.maxY - h
        board.setFrame(CGRect(x: min(max(frame.minX, x), frame.maxX - w),
                              y: min(max(frame.minY, y), frame.maxY - h), width: w, height: h), display: true)
    }
}

private final class StoragePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            if event.charactersIgnoringModifiers == "w" { orderOut(nil); return true }
            if event.charactersIgnoringModifiers == "q" { NSApp.terminate(nil); return true }
        }
        return super.performKeyEquivalent(with: event)
    }
}

private func floatingPanel(size: CGSize, desktopPet: Bool) -> NSPanel {
    let rect = CGRect(origin: .zero, size: size)
    let panel = desktopPet
        ? NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        : StoragePanel(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.isOpaque = false
    panel.hasShadow = !desktopPet
    panel.backgroundColor = .clear
    panel.collectionBehavior = desktopPet ? [.canJoinAllSpaces, .ignoresCycle] : [.moveToActiveSpace]
    return panel
}

private struct DesktopPet: View {
    let model: Model
    var body: some View {
        PetSprite(model.pet, mood: model.mood, animated: model.visible && model.animations)
            .frame(width: 100, height: 100)
    }
}

private final class PetView: NSHostingView<DesktopPet> {
    var clicked: (() -> Void)?
    var relocated: (() -> Void)?
    var rightClickMenu: NSMenu?
    private var grab: CGPoint?
    private var start: CGPoint = .zero
    private var dragging = false
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { bounds.contains(point) ? self : nil }
    override func accessibilityPerformPress() -> Bool { clicked?(); return true }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = rightClickMenu { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        grab = NSEvent.mouseLocation
        start = window?.frame.origin ?? .zero
        dragging = false
        alphaValue = 0.86
    }

    override func mouseDragged(with event: NSEvent) {
        guard let grab else { return }
        let pos = NSEvent.mouseLocation
        let dx = pos.x - grab.x, dy = pos.y - grab.y
        guard dragging || hypot(dx, dy) > 4 else { return }
        dragging = true
        alphaValue = 1
        window?.setFrameOrigin(CGPoint(x: start.x + dx, y: start.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        guard grab != nil else { return }
        grab = nil
        alphaValue = 1
        if dragging { relocated?() } else { clicked?() }
        dragging = false
    }
}
