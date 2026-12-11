import Carbon.HIToolbox
import Foundation

/// System-wide shortcut through Carbon hot keys (no Accessibility permission needed).
final class GlobalHotKey {
    private var ref: EventHotKeyRef?
    private let action: () -> Void
    private static var instances: [UInt32: GlobalHotKey] = [:]
    private static var handler: EventHandlerRef?

    init?(keyCode: Int, modifiers: Int, id: UInt32, action: @escaping () -> Void) {
        self.action = action
        if Self.handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var hk = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                  nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
                let id = hk.id
                DispatchQueue.main.async { GlobalHotKey.instances[id]?.action() }
                return noErr
            }, 1, &spec, nil, &Self.handler)
            guard status == noErr else { return nil }
        }
        let hkID = EventHotKeyID(signature: OSType(0x4152_4331), id: id)   // "ARC1"
        guard RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hkID, GetApplicationEventTarget(), 0, &ref) == noErr else { return nil }
        Self.instances[id] = self
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
    }
}
