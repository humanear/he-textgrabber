// ShortcutWindow: the small window for choosing a new keyboard shortcut.

import Carbon
import Cocoa

final class ShortcutWindow: NSObject, NSWindowDelegate {

    /// Tries a shortcut and returns true if it worked. Set by AppDelegate.
    var tryShortcut: (Shortcut) -> Bool = { _ in false }
    /// Runs when the window closes, however it was closed.
    var onClose: () -> Void = {}

    private let message = NSTextField(wrappingLabelWithString: "")
    private var keyMonitor: Any?

    lazy var window: NSWindow = {
        let title = NSTextField(labelWithString: "Press the new shortcut")
        title.font = .boldSystemFont(ofSize: 15)
        message.alignment = .center
        message.preferredMaxLayoutWidth = 290

        let buttons = NSStackView(views: [
            NSButton(title: "Use Default", target: self, action: #selector(useDefault)),
            NSButton(title: "Cancel", target: self, action: #selector(cancel))
        ])
        let stack = NSStackView(views: [title, message, buttons])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 330, height: 150),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "HE TextGrabber"
        window.contentView = stack
        window.delegate = self
        // We reuse this window, so macOS must not throw it away on close.
        window.isReleasedWhenClosed = false
        return window
    }()

    func show() {
        message.stringValue = "Hold at least two of ⌃ ⌥ ⇧ ⌘, then press a key. Escape cancels."
        message.textColor = .secondaryLabelColor
        // This listens only while the window is open, and only to keys sent to this app.
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.handle(event)
                return nil   // We dealt with it, so nothing else should react to it
            }
        }
        window.center()
        // Menu bar apps stay in the background, so ask to come forward or we get no keys.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func handle(_ event: NSEvent) {
        let shortcut = Shortcut(event: event)
        if shortcut.keyCode == kVK_Escape && shortcut.modifiers == 0 {
            window.close()
        } else if let problem = shortcut.problem {
            showProblem(problem)
        } else {
            use(shortcut)
        }
    }

    private func use(_ shortcut: Shortcut) {
        if tryShortcut(shortcut) {
            window.close()
        } else {
            showProblem("Another app may be using that one. Try another.")
        }
    }

    private func showProblem(_ text: String) {
        message.stringValue = text
        message.textColor = .systemRed
        NSSound.beep()
    }

    @objc private func useDefault() { use(.standard) }
    @objc private func cancel() { window.close() }

    func windowWillClose(_ notification: Notification) {
        if let monitor = keyMonitor { NSEvent.removeMonitor(monitor) }
        keyMonitor = nil
        onClose()
    }
}
