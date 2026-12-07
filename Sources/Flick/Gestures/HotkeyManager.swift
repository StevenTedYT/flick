import AppKit
import Carbon.HIToolbox
import Combine

/// Global keyboard shortcuts (⌃⌥ + key) acting on the focused window.
final class HotkeyManager {
    static let shared = HotkeyManager()

    struct Hotkey {
        let keyCode: Int
        let modifiers: Int
        let label: String
        let action: WindowAction
    }

    private static let base = controlKey | optionKey
    static let all: [Hotkey] = [
        Hotkey(keyCode: kVK_LeftArrow, modifiers: base, label: "⌃⌥←", action: .leftHalf),
        Hotkey(keyCode: kVK_RightArrow, modifiers: base, label: "⌃⌥→", action: .rightHalf),
        Hotkey(keyCode: kVK_UpArrow, modifiers: base, label: "⌃⌥↑", action: .topHalf),
        Hotkey(keyCode: kVK_DownArrow, modifiers: base, label: "⌃⌥↓", action: .bottomHalf),
        Hotkey(keyCode: kVK_ANSI_U, modifiers: base, label: "⌃⌥U", action: .topLeftQuarter),
        Hotkey(keyCode: kVK_ANSI_I, modifiers: base, label: "⌃⌥I", action: .topRightQuarter),
        Hotkey(keyCode: kVK_ANSI_J, modifiers: base, label: "⌃⌥J", action: .bottomLeftQuarter),
        Hotkey(keyCode: kVK_ANSI_K, modifiers: base, label: "⌃⌥K", action: .bottomRightQuarter),
        Hotkey(keyCode: kVK_ANSI_D, modifiers: base, label: "⌃⌥D", action: .leftThird),
        Hotkey(keyCode: kVK_ANSI_F, modifiers: base, label: "⌃⌥F", action: .centerThird),
        Hotkey(keyCode: kVK_ANSI_G, modifiers: base, label: "⌃⌥G", action: .rightThird),
        Hotkey(keyCode: kVK_Return, modifiers: base, label: "⌃⌥↩", action: .maximize),
        Hotkey(keyCode: kVK_ANSI_C, modifiers: base, label: "⌃⌥C", action: .center),
        Hotkey(keyCode: kVK_Delete, modifiers: base, label: "⌃⌥⌫", action: .restore),
        Hotkey(keyCode: kVK_RightArrow, modifiers: base | cmdKey, label: "⌃⌥⌘→", action: .nextDisplay),
        Hotkey(keyCode: kVK_LeftArrow, modifiers: base | cmdKey, label: "⌃⌥⌘←", action: .previousDisplay),
    ]

    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private var cancellable: AnyCancellable?

    func start() {
        installHandler()
        cancellable = Preferences.shared.$hotkeysEnabled
            .removeDuplicates()
            .sink { [weak self] enabled in
                enabled ? self?.registerAll() : self?.unregisterAll()
            }
    }

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            if status == noErr {
                HotkeyManager.shared.fire(index: Int(hotKeyID.id))
            }
            return noErr
        }, 1, &spec, nil, &handler)
    }

    private func registerAll() {
        unregisterAll()
        let signature = OSType(0x464C_434B) // 'FLCK'
        for (index, hotkey) in Self.all.enumerated() {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: signature, id: UInt32(index))
            let status = RegisterEventHotKey(UInt32(hotkey.keyCode), UInt32(hotkey.modifiers), id,
                                             GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref { refs.append(ref) }
        }
    }

    private func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
    }

    private func fire(index: Int) {
        guard Preferences.shared.isEnabled, Self.all.indices.contains(index),
              let window = AXWindow.focused(), window.isStandardWindow,
              !Preferences.shared.isExcluded(bundleID: window.app?.bundleIdentifier)
        else { return }
        WindowManager.shared.perform(Self.all[index].action, on: .window(window))
    }
}
