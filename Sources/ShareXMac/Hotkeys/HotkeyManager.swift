import AppKit
import Carbon

/// Registers global keyboard shortcuts using Carbon `RegisterEventHotKey`.
/// Does not require Accessibility access — Carbon hotkeys work without it.
final class HotkeyManager {

    private weak var coordinator: CaptureCoordinator?
    private var registeredHotkeys: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?

    // 'SHRX' as a FourCharCode (big-endian ASCII)
    private let kHotKeySignature: FourCharCode = 0x53485258

    func setUp(coordinator: CaptureCoordinator) {
        self.coordinator = coordinator
    }

    func registerHotkeys() {
        unregisterAll()

        let settings = AppSettings.shared

        if settings.hotkeyFullScreen.isSet   { register(settings.hotkeyFullScreen,   id: 1) }
        if settings.hotkeyActiveWindow.isSet { register(settings.hotkeyActiveWindow, id: 2) }
        if settings.hotkeyRegion.isSet       { register(settings.hotkeyRegion,       id: 3) }

        installEventHandler()
    }

    func unregisterAll() {
        registeredHotkeys.forEach { UnregisterEventHotKey($0) }
        registeredHotkeys.removeAll()
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
    }

    // MARK: - Carbon registration

    private func register(_ hotkey: HotkeyConfig, id: UInt32) {
        var ref: EventHotKeyRef?
        var eventID = EventHotKeyID(signature: kHotKeySignature, id: id)
        let status = RegisterEventHotKey(
            UInt32(hotkey.keyCode),
            UInt32(hotkey.carbonModifiers),
            eventID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr, let ref { registeredHotkeys.append(ref) }
    }

    private func installEventHandler() {
        var eventTypes = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passRetained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, event, userData) -> OSStatus in
                guard let userData, let event else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                return manager.handleHotKeyEvent(event)
            },
            1,
            &eventTypes,
            selfPtr,
            &eventHandler
        )
    }

    private func handleHotKeyEvent(_ event: EventRef) -> OSStatus {
        var hotkeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotkeyID
        )
        guard status == noErr else { return OSStatus(eventNotHandledErr) }

        DispatchQueue.main.async { [weak self] in
            switch hotkeyID.id {
            case 1: self?.coordinator?.capture(.fullScreen)
            case 2: self?.coordinator?.capture(.activeWindow)
            case 3: self?.coordinator?.capture(.region)
            default: break
            }
        }
        return noErr
    }
}

// MARK: - HotkeyConfig

struct HotkeyConfig: Codable {
    var keyCode: Int
    var modifiers: Int

    var isSet: Bool { keyCode != 0 }

    var carbonModifiers: Int {
        var carbon = 0
        let flags = NSEvent.ModifierFlags(rawValue: UInt(modifiers))
        if flags.contains(.command) { carbon |= cmdKey }
        if flags.contains(.shift)   { carbon |= shiftKey }
        if flags.contains(.option)  { carbon |= optionKey }
        if flags.contains(.control) { carbon |= controlKey }
        return carbon
    }

    var displayString: String {
        guard isSet else { return "—" }
        var parts: [String] = []
        let flags = NSEvent.ModifierFlags(rawValue: UInt(modifiers))
        if flags.contains(.control) { parts.append("⌃") }
        if flags.contains(.option)  { parts.append("⌥") }
        if flags.contains(.shift)   { parts.append("⇧") }
        if flags.contains(.command) { parts.append("⌘") }
        if let key = KeyCodeMap.name(for: keyCode) { parts.append(key) }
        return parts.joined()
    }
}

// Very small lookup for common keys
private struct KeyCodeMap {
    static func name(for code: Int) -> String? {
        let map: [Int: String] = [
            0:"A",  1:"S",  2:"D",  3:"F",  4:"H",  5:"G",
            6:"Z",  7:"X",  8:"C",  9:"V", 11:"B", 12:"Q",
           13:"W", 14:"E", 15:"R", 16:"Y", 17:"T",
           18:"1", 19:"2", 20:"3", 21:"4", 22:"6", 23:"5",
           24:"=", 25:"9", 26:"7", 27:"-", 28:"8", 29:"0",
           31:"O", 32:"U", 34:"I", 35:"P", 37:"L", 38:"J",
           39:"'", 40:"K", 41:";", 42:"\\",43:",", 44:"/",
           45:"N", 46:"M", 47:".",
           96:"F5",97:"F6",98:"F7",99:"F3",100:"F8",101:"F9",103:"F11",
          109:"F10",111:"F12",114:"Help",115:"Home",116:"PgUp",117:"Del",
          118:"F4",119:"End",120:"F2",121:"PgDn",122:"F1",
          123:"←",124:"→",125:"↓",126:"↑"
        ]
        return map[code]
    }
}
