import Carbon

/// System-wide shortcut via Carbon's RegisterEventHotKey: works without Accessibility permission.
final class HotKey {
    private static var handler: (() -> Void)?
    private var ref: EventHotKeyRef?

    /// Default shortcut is Control-Option-Command-R.
    init(keyCode: UInt32 = UInt32(kVK_ANSI_R),
         modifiers: UInt32 = UInt32(controlKey | optionKey | cmdKey),
         handler: @escaping () -> Void) {
        HotKey.handler = handler
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            HotKey.handler?()
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x6D50_4858), id: 1)
        RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref)
    }
}
