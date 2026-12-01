import Carbon.HIToolbox

/// Atajos disponibles para abrir el historial del portapapeles.
enum ClipboardShortcut: String, CaseIterable, Identifiable {
    case commandShiftV, controlCommandV, optionCommandV

    var id: String { rawValue }

    var title: String {
        switch self {
        case .commandShiftV: "⇧⌘V"
        case .controlCommandV: "⌃⌘V"
        case .optionCommandV: "⌥⌘V"
        }
    }

    fileprivate var carbonModifiers: Int {
        switch self {
        case .commandShiftV: cmdKey | shiftKey
        case .controlCommandV: cmdKey | controlKey
        case .optionCommandV: cmdKey | optionKey
        }
    }
}

/// Atajo de teclado global (funciona con cualquier app al frente).
///
/// Usa `RegisterEventHotKey` de Carbon: es la API que usa el propio macOS
/// para esto y, a diferencia de escuchar todo el teclado, no necesita permisos.
@MainActor
enum GlobalHotKey {
    private static var reference: EventHotKeyRef?
    private static var action: (() -> Void)?
    private static var handlerInstalled = false

    static func register(_ shortcut: ClipboardShortcut, action: @escaping () -> Void) {
        unregister()
        self.action = action
        if !handlerInstalled {
            var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                MainActor.assumeIsolated { GlobalHotKey.action?() }
                return noErr
            }, 1, &event, nil, nil)
            handlerInstalled = true
        }
        let id = EventHotKeyID(signature: OSType(0x4D55_544C), id: 1) // "MUTL"
        RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(shortcut.carbonModifiers), id,
                            GetApplicationEventTarget(), 0, &reference)
    }

    static func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }
}
