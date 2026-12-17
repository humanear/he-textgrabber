// HotKey: a keyboard shortcut that works no matter which app is in front.
// This uses Carbon, an old Apple toolkit, on purpose: it is the one way to do
// this that does not need the Accessibility or Input Monitoring permission.

import Carbon

// Carbon calls a plain C function, which cannot remember anything itself,
// so the action to run has to live out here.
private var hotKeyAction: (() -> Void)?
private var hotKeyRef: EventHotKeyRef?

enum HotKey {

    /// Returns false if macOS refuses the shortcut.
    static func register(keyCode: Int, modifiers: Int, action: @escaping () -> Void) -> Bool {
        hotKeyAction = action

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            hotKeyAction?()
            return noErr
        }, 1, &eventType, nil, nil)

        // The signature is just a label ("HETG") that marks the shortcut as ours.
        let id = EventHotKeyID(signature: 0x48455447, id: 1)
        let keyStatus = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), id,
                                            GetApplicationEventTarget(), 0, &hotKeyRef)
        return handlerStatus == noErr && keyStatus == noErr
    }
}
