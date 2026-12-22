import AppKit
import Carbon.HIToolbox

/// A key plus modifiers, parsed from strings like "opt+space" or "ctrl+cmd+q".
struct KeyCombo: Equatable {
    let keyCode: UInt32
    var command = false, option = false, control = false, shift = false

    init?(_ text: String) {
        var key: UInt32?
        for part in text.lowercased().split(separator: "+").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            switch part {
            case "cmd", "command": command = true
            case "opt", "option", "alt": option = true
            case "ctrl", "control": control = true
            case "shift": shift = true
            default:
                guard key == nil, let code = Self.codes[Self.aliases[part] ?? part] else { return nil }
                key = UInt32(code)
            }
        }
        guard let key else { return nil }
        keyCode = key
    }

    /// The combo in a key-down event, or nil for a key Halo has no name for.
    init?(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) {
        guard Self.names[Int(keyCode)] != nil else { return nil }
        self.keyCode = UInt32(keyCode)
        command = modifiers.contains(.command)
        option = modifiers.contains(.option)
        control = modifiers.contains(.control)
        shift = modifiers.contains(.shift)
    }

    private var keyName: String { Self.names[Int(keyCode)] ?? "" }

    /// The form saved in the config, e.g. "ctrl+opt+v".
    var text: String {
        [control ? "ctrl" : nil, option ? "opt" : nil, shift ? "shift" : nil, command ? "cmd" : nil, keyName]
            .compactMap { $0 }.joined(separator: "+")
    }

    /// The form shown to people, e.g. "⌃⌥V".
    var display: String {
        (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "")
            + (Self.symbols[keyName] ?? keyName.capitalized)
    }

    /// A global hotkey without a modifier would swallow that key in every app. F-keys are fine alone.
    var worksAsHotkey: Bool { command || option || control || Self.functionKeys.contains(keyName) }

    private static let functionKeys = Set((1...12).map { "f\($0)" })
    private static let aliases = ["enter": "return", "escape": "esc", "backspace": "delete"]
    private static let symbols = ["return": "↩", "tab": "⇥", "esc": "⎋", "delete": "⌫", "forwarddelete": "⌦",
                                  "left": "←", "right": "→", "up": "↑", "down": "↓", "pageup": "Page Up", "pagedown": "Page Down"]
    private static let names = Dictionary(uniqueKeysWithValues: codes.map { ($1, $0) })

    var carbonModifiers: UInt32 {
        var flags = 0
        if command { flags |= cmdKey }
        if option { flags |= optionKey }
        if control { flags |= controlKey }
        if shift { flags |= shiftKey }
        return UInt32(flags)
    }

    var eventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if command { flags.insert(.maskCommand) }
        if option { flags.insert(.maskAlternate) }
        if control { flags.insert(.maskControl) }
        if shift { flags.insert(.maskShift) }
        return flags
    }

    private static let codes: [String: Int] = [
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E, "f": kVK_ANSI_F,
        "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L,
        "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R,
        "s": kVK_ANSI_S, "t": kVK_ANSI_T, "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X,
        "y": kVK_ANSI_Y, "z": kVK_ANSI_Z,
        "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4,
        "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9,
        "-": kVK_ANSI_Minus, "=": kVK_ANSI_Equal, "[": kVK_ANSI_LeftBracket, "]": kVK_ANSI_RightBracket,
        ";": kVK_ANSI_Semicolon, "'": kVK_ANSI_Quote, ",": kVK_ANSI_Comma, ".": kVK_ANSI_Period,
        "/": kVK_ANSI_Slash, "\\": kVK_ANSI_Backslash, "`": kVK_ANSI_Grave,
        "space": kVK_Space, "return": kVK_Return, "tab": kVK_Tab, "esc": kVK_Escape,
        "delete": kVK_Delete, "forwarddelete": kVK_ForwardDelete,
        "left": kVK_LeftArrow, "right": kVK_RightArrow, "up": kVK_UpArrow, "down": kVK_DownArrow,
        "home": kVK_Home, "end": kVK_End, "pageup": kVK_PageUp, "pagedown": kVK_PageDown,
        "f1": kVK_F1, "f2": kVK_F2, "f3": kVK_F3, "f4": kVK_F4, "f5": kVK_F5, "f6": kVK_F6,
        "f7": kVK_F7, "f8": kVK_F8, "f9": kVK_F9, "f10": kVK_F10, "f11": kVK_F11, "f12": kVK_F12,
    ]
}

/// System-wide hotkeys through Carbon, which needs no Accessibility permission and reports key release.
@MainActor
final class HotkeyCenter {
    static let shared = HotkeyCenter()
    private static let signature: OSType = 0x48414C4F  // "HALO"

    private var refs: [EventHotKeyRef] = []
    private var combos: [UInt32: KeyCombo] = [:]
    private var handlers: [UInt32: (_ pressed: Bool) -> Void] = [:]
    private var installed = false

    /// While paused, hotkeys reach the focused window as ordinary keys, so Settings can record them.
    var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            releaseAll()
            if !isPaused { for (id, combo) in combos { _ = claim(combo, id: id) } }
        }
    }

    /// Returns false when another app already owns the combo.
    func register(_ combo: KeyCombo, handler: @escaping (_ pressed: Bool) -> Void) -> Bool {
        installHandlerIfNeeded()
        let id = UInt32(combos.count + 1)
        guard claim(combo, id: id) else { return false }
        combos[id] = combo
        handlers[id] = handler
        return true
    }

    private func claim(_ combo: KeyCombo, id: UInt32) -> Bool {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(combo.keyCode, combo.carbonModifiers, EventHotKeyID(signature: Self.signature, id: id),
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        return true
    }

    func unregisterAll() {
        releaseAll()
        combos = [:]
        handlers = [:]
    }

    private func releaseAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs = []
    }

    private func installHandlerIfNeeded() {
        guard !installed else { return }
        installed = true
        var specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotkey = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hotkey)
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let id = hotkey.id
            MainActor.assumeIsolated { HotkeyCenter.shared.handlers[id]?(pressed) }
            return noErr
        }, specs.count, &specs, nil, nil)
    }
}
