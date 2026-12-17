// AppDelegate: the menu bar icon, its menu, and the capture steps.

import Cocoa
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {

    // Kept as a property because macOS removes the icon if nothing holds on to it.
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    let captureItem = NSMenuItem(title: "Capture Text", action: #selector(capture), keyEquivalent: "")
    let lineBreaksItem = NSMenuItem(title: "Keep Line Breaks", action: #selector(toggleLineBreaks), keyEquivalent: "")
    let correctWordsItem = NSMenuItem(title: "Correct Words", action: #selector(toggleCorrectWords), keyEquivalent: "")
    let soundItem = NSMenuItem(title: "Play Sound", action: #selector(toggleSound), keyEquivalent: "")
    let loginItem = NSMenuItem(title: "Start at Login", action: #selector(toggleLogin), keyEquivalent: "")

    let shortcutWindow = ShortcutWindow()
    let settings = UserDefaults.standard
    var isCapturing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Starting values, used only until the user changes a setting.
        settings.register(defaults: ["keepLineBreaks": true, "correctWords": true, "playSound": true])

        showIcon("text.viewfinder")
        buildMenu()

        HotKey.onPress { [weak self] in self?.capture() }
        useSavedShortcut()

        shortcutWindow.tryShortcut = { [weak self] shortcut in
            guard let self = self, HotKey.turnOn(shortcut) else { return false }
            shortcut.save(to: self.settings)
            return true
        }
        // Covers both outcomes: turns on the new shortcut, or brings back the old one.
        shortcutWindow.onClose = { [weak self] in self?.useSavedShortcut() }
    }

    func useSavedShortcut() {
        let shortcut = Shortcut.load(from: settings)
        let works = HotKey.turnOn(shortcut)
        captureItem.title = works ? "Capture Text" : "Capture Text (shortcut unavailable)"
        // This only displays the shortcut in the menu. HotKey does the real work.
        captureItem.keyEquivalent = shortcut.key
        captureItem.keyEquivalentModifierMask = shortcut.cocoaModifiers
    }

    func buildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(captureItem)
        menu.addItem(NSMenuItem(title: "Change Shortcut...", action: #selector(changeShortcut), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(lineBreaksItem)
        correctWordsItem.toolTip = "Turn off for part numbers, license keys, and code"
        menu.addItem(correctWordsItem)
        menu.addItem(soundItem)
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit HE TextGrabber", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        statusItem.menu = menu
    }

    // MARK: - Capturing

    @objc func capture() {
        // Pressing the shortcut twice should not open two selection boxes.
        if isCapturing { return }

        // Without this permission macOS hands back only the wallpaper, which looks
        // like "no text found". Better to ask than to fail in a confusing way.
        guard CGPreflightScreenCaptureAccess() else {
            askForPermission()
            return
        }
        isCapturing = true

        // A random name in the private temp folder avoids clashing with other files.
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("HETextGrabber-\(UUID().uuidString).png")

        // Apple's own screenshot tool gives us the familiar crosshair for free.
        // -i = let the user select an area, -x = no camera shutter sound
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        tool.arguments = ["-i", "-x", file.path]
        tool.terminationHandler = { [weak self] _ in
            self?.readText(from: file)
        }
        do {
            try tool.run()
        } catch {
            NSLog("HETextGrabber: could not start the screenshot tool: \(error)")
            finish(success: false)
        }
    }

    func askForPermission() {
        // This shows Apple's own prompt, but usually only the first time ever.
        // It also adds us to the list in System Settings, so call it every time.
        CGRequestScreenCaptureAccess()
        if !settings.bool(forKey: "askedForPermission") {
            settings.set(true, forKey: "askedForPermission")
            return   // Apple's prompt is on screen, so a second message would be clutter
        }

        // After that macOS stays silent, and the shortcut would seem broken.
        // So explain the problem ourselves and offer a way to the right setting.
        isCapturing = true   // Keeps the shortcut from stacking up more messages
        defer { isCapturing = false }
        NSSound.beep()
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "HE TextGrabber needs permission to read the screen"
        alert.informativeText = """
            Turn on HE TextGrabber under Screen Recording in System Settings, then quit and reopen it.

            Already on? Select it in the list, remove it with the minus button, then try the shortcut again.
            """
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    // Runs in the background, so a large capture cannot freeze the menu.
    func readText(from file: URL) {
        // Screenshots can hold private information, so delete it however this ends.
        defer { try? FileManager.default.removeItem(at: file) }

        // No file means the user pressed Escape. That is not an error, so stay quiet.
        guard FileManager.default.fileExists(atPath: file.path) else {
            DispatchQueue.main.async { self.isCapturing = false }
            return
        }

        var text = ""
        do {
            text = try TextReader.read(imageAt: file,
                                       keepLineBreaks: settings.bool(forKey: "keepLineBreaks"),
                                       correctWords: settings.bool(forKey: "correctWords"))
        } catch {
            NSLog("HETextGrabber: could not read the image: \(error)")
        }

        // Clipboard and menu bar changes belong on the main thread.
        DispatchQueue.main.async {
            // With no text found, leave whatever was already on the clipboard alone.
            if !text.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
            self.finish(success: !text.isEmpty)
        }
    }

    func finish(success: Bool) {
        isCapturing = false
        // The icon changes too, so there is still a signal when sound is off.
        showIcon(success ? "checkmark.circle" : "xmark.circle")
        if settings.bool(forKey: "playSound") {
            NSSound(named: success ? "Glass" : "Basso")?.play()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.showIcon("text.viewfinder")
        }
    }

    func showIcon(_ name: String) {
        statusItem.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "HE TextGrabber")
    }

    // MARK: - Settings

    @objc func changeShortcut() {
        // Off while choosing, so pressing the current shortcut doesn't start a capture.
        HotKey.turnOff()
        shortcutWindow.show()
    }

    @objc func toggleLineBreaks() { flip("keepLineBreaks") }
    @objc func toggleCorrectWords() { flip("correctWords") }
    @objc func toggleSound() { flip("playSound") }
    func flip(_ key: String) { settings.set(!settings.bool(forKey: key), forKey: key) }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("HETextGrabber: could not change start at login: \(error)")
            NSSound.beep()
        }
    }

    @objc func quit() { NSApp.terminate(nil) }
}

extension AppDelegate: NSMenuDelegate {
    // Refresh checkmarks on every open, because Start at Login can also be
    // changed in System Settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        lineBreaksItem.state = settings.bool(forKey: "keepLineBreaks") ? .on : .off
        correctWordsItem.state = settings.bool(forKey: "correctWords") ? .on : .off
        soundItem.state = settings.bool(forKey: "playSound") ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
}
