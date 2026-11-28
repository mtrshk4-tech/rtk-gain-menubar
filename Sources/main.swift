import SwiftUI
import AppKit
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = Model()
    let updater = Updater()
    var item: NSStatusItem!
    let popover = NSPopover()
    var settingsWindow: NSWindow?
    var frames: [NSImage] = []
    var frame = 0
    var animTimer: Timer?
    var lastSaved = -1
    var delta = 0
    var pinSub: AnyCancellable?
    var problemSub: AnyCancellable?
    var modeSub: AnyCancellable?
    var statusSub: AnyCancellable?
    var errorFrame: NSImage?

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Draw every frame into the same fixed-size canvas so the status item never changes width
        // (different symbols have different widths, which made the icon and popover jitter).
        let canvas = NSSize(width: 20, height: 18)
        frames = ["figure.walk", "figure.run"].compactMap { name in
            guard let sym = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 14, weight: .regular)) else { return nil }
            let img = NSImage(size: canvas, flipped: false) { rect in
                let r = NSRect(x: (rect.width - sym.size.width) / 2, y: (rect.height - sym.size.height) / 2,
                               width: sym.size.width, height: sym.size.height)
                sym.draw(in: r); return true
            }
            img.isTemplate = true; return img
        }
        errorFrame = Self.makeErrorFrame(canvas: canvas)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "RTKGainMenubar"   // macOS remembers where the user cmd-dragged it
        render()
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        item.button?.imagePosition = .imageLeft
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        popover.behavior = .transient
        popover.animates = false
        // Pinned = stays open when focus moves elsewhere (screenshot tool, other apps). Click the icon to close.
        pinSub = model.$pinned.sink { [weak self] on in self?.popover.behavior = on ? .applicationDefined : .transient }
        let host = NSHostingController(
            rootView: PopoverView(m: model, u: updater, openSettings: { [weak self] in self?.openSettings() }))
        host.sizingOptions = []              // don't let SwiftUI resize (and re-anchor) the popover after it's shown
        popover.contentViewController = host
        popover.contentSize = NSSize(width: 200, height: 190)

        // Re-render the status item whenever any input changes. @Published fires before the value is
        // stored, so hop to the next runloop turn first.
        let rerender: (Any) -> Void = { [weak self] _ in DispatchQueue.main.async { self?.render() } }
        modeSub = model.$displayMode.sink(receiveValue: rerender)
        problemSub = model.$problem.sink { [weak self] _ in
            DispatchQueue.main.async { self?.render(); self?.scheduleAnimation() }
        }
        statusSub = model.$status.sink(receiveValue: rerender)

        model.onUpdate = { [weak self] g in
            guard let self else { return }
            if self.lastSaved >= 0 { self.delta = max(0, g.saved - self.lastSaved) }
            self.lastSaved = g.saved
            self.render()
            self.scheduleAnimation()
        }
        scheduleAnimation()
        if CommandLine.arguments.contains("--open-settings") { openSettings() }

        // First launch without rtk: take the user straight to Settings.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            if self?.model.status == .missing { self?.openSettings() }
        }
    }

    static func makeErrorFrame(canvas: NSSize) -> NSImage? {
        guard let man = NSImage(systemSymbolName: "figure.run", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .regular)) else { return nil }
        let bang = NSAttributedString(string: "!", attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .heavy)])
        let img = NSImage(size: canvas, flipped: false) { rect in
            man.draw(in: NSRect(x: 0, y: (rect.height - man.size.height) / 2, width: man.size.width, height: man.size.height))
            bang.draw(at: NSPoint(x: rect.width - bang.size().width - 1, y: (rect.height - bang.size().height) / 2))
            return true
        }
        img.isTemplate = true
        return img
    }

    func scheduleAnimation() {
        guard model.problem == nil else { return }
        animTimer?.invalidate()
        let period = delta == 0 ? 1.0 : max(0.08, 0.5 / (1 + log2(1 + Double(delta))))
        animTimer = Timer.scheduledTimer(withTimeInterval: period, repeats: true) { [weak self] _ in
            guard let self, !self.frames.isEmpty else { return }
            self.frame = (self.frame + 1) % self.frames.count
            self.render()
        }
    }

    /// Draws the status item for the current display mode. Problems show a running man with "!".
    func render() {
        guard let button = item?.button else { return }
        let mode = model.displayMode
        let failing = model.problem != nil || model.status == .missing
        var image: NSImage?
        var title = ""
        if failing {
            if mode == .numberOnly { title = "!" } else { image = errorFrame }
        } else {
            if mode != .numberOnly, !frames.isEmpty { image = frames[frame % frames.count] }
            if mode != .iconOnly, lastSaved >= 0 {
                title = (image == nil ? "" : " ") + fmtCompact(model.gain.saved)
            }
        }
        button.image = image
        button.title = title
        button.imagePosition = image == nil ? .noImage : .imageLeft
    }

    @objc func clicked() {
        guard let button = item.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
            menu.addItem(.separator())
            menu.addItem(NSMenuItem(title: "Quit RTK Gain Menubar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
            item.menu = menu; button.performClick(nil); item.menu = nil
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    @objc func openSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(m: model, u: updater)))
            w.title = "RTK Gain Menubar Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
