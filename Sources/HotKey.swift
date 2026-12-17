// HotKey: a keyboard shortcut that works no matter which app is in front.
// This uses Carbon, an old Apple toolkit, on purpose: it is the one way to do
// this that does not need the Accessibility or Input Monitoring permission.

import Carbon
import Cocoa

/// One keyboard shortcut, plus the rules for which shortcuts are allowed.
struct Shortcut: Equatable {
    let keyCode: Int      // Which physical key
    let modifiers: Int    // Control, Option, Shift, Command, in Carbon's format
    let key: String       // What that key types, used only for showing it on screen

    static let standard = Shortcut(keyCode: kVK_ANSI_2, modifiers: controlKey | shiftKey, key: "2")

    // Carbon and Cocoa number the modifier keys differently, so this translates.
    // The order is the one Apple uses when showing shortcuts.
    private static let modifierTable: [(carbon: Int, cocoa: NSEvent.ModifierFlags, symbol: String)] = [
        (controlKey, .control, "⌃"), (optionKey, .option, "⌥"),
        (shiftKey, .shift, "⇧"), (cmdKey, .command, "⌘")
    ]

    init(keyCode: Int, modifiers: Int, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    /// Reads the shortcut out of a key press.
    init(event: NSEvent) {
        keyCode = Int(event.keyCode)
        modifiers = Shortcut.modifierTable.filter { event.modifierFlags.contains($0.cocoa) }
            .reduce(0) { $0 | $1.carbon }
        // Ask for the plain character, otherwise Shift + 2 would show up as "@".
        key = event.characters(byApplyingModifiers: [])?.lowercased() ?? ""
    }

    private var activeModifiers: [(carbon: Int, cocoa: NSEvent.ModifierFlags, symbol: String)] {
        Shortcut.modifierTable.filter { modifiers & $0.carbon != 0 }
    }

    /// The format the menu needs.
    var cocoaModifiers: NSEvent.ModifierFlags {
        activeModifiers.reduce(into: NSEvent.ModifierFlags()) { $0.insert($1.cocoa) }
    }

    /// Explains why a shortcut can't be used, or returns nil if it is fine.
    var problem: String? {
        // Two modifiers keeps people from taking over Command + C everywhere.
        // macOS also blocks apps from using Option and Shift by themselves.
        if activeModifiers.count < 2 || modifiers & (controlKey | cmdKey) == 0 {
            return "Use at least two of ⌃ ⌥ ⇧ ⌘, including ⌃ or ⌘."
        }
        if key.isEmpty { return "That key can't be used. Try another." }
        if isUsedByMacOS { return "macOS already uses that one. Try another." }
        return nil
    }

    // macOS will happily let us register its own shortcuts, such as the
    // screenshot keys, and then ours may never fire. So check its list first.
    private var isUsedByMacOS: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr,
              let entries = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return entries.contains {
            $0[kHISymbolicHotKeyEnabled as String] as? Bool == true
                && $0[kHISymbolicHotKeyCode as String] as? Int == keyCode
                && $0[kHISymbolicHotKeyModifiers as String] as? Int == modifiers
        }
    }

    // MARK: - Saving

    static func load(from settings: UserDefaults) -> Shortcut {
        guard let saved = settings.dictionary(forKey: "shortcut"),
              let keyCode = saved["keyCode"] as? Int,
              let modifiers = saved["modifiers"] as? Int,
              let key = saved["key"] as? String else { return standard }
        return Shortcut(keyCode: keyCode, modifiers: modifiers, key: key)
    }

    func save(to settings: UserDefaults) {
        settings.set(["keyCode": keyCode, "modifiers": modifiers, "key": key], forKey: "shortcut")
    }
}

// Carbon calls a plain C function, which cannot remember anything itself,
// so the action to run has to live out here.
private var hotKeyAction: (() -> Void)?
private var hotKeyRef: EventHotKeyRef?

enum HotKey {

    /// Call once at startup to say what the shortcut should do.
    static func onPress(_ action: @escaping () -> Void) {
        hotKeyAction = action
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            hotKeyAction?()
            return noErr
        }, 1, &eventType, nil, nil)
    }

    /// Turns a shortcut on, replacing any earlier one. Returns false if macOS refuses it.
    static func turnOn(_ shortcut: Shortcut) -> Bool {
        turnOff()
        // The signature is just a label ("HETG") that marks the shortcut as ours.
        let id = EventHotKeyID(signature: 0x48455447, id: 1)
        return RegisterEventHotKey(UInt32(shortcut.keyCode), UInt32(shortcut.modifiers), id,
                                   GetApplicationEventTarget(), 0, &hotKeyRef) == noErr
    }

    static func turnOff() {
        if let ref = hotKeyRef { UnregisterEventHotKey(ref) }
        hotKeyRef = nil
    }
}
