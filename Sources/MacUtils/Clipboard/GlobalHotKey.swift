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

    var modifiers: Int {
        switch self {
        case .commandShiftV: cmdKey | shiftKey
        case .controlCommandV: cmdKey | controlKey
        case .optionCommandV: cmdKey | optionKey
        }
    }
}

/// Atajos disponibles para mostrar el escritorio.
enum DesktopShortcut: String, CaseIterable, Identifiable {
    case controlOptionD, controlOptionCommandD, shiftCommandD

    var id: String { rawValue }

    var title: String {
        switch self {
        case .controlOptionD: "⌃⌥D"
        case .controlOptionCommandD: "⌃⌥⌘D"
        case .shiftCommandD: "⇧⌘D"
        }
    }

    var modifiers: Int {
        switch self {
        case .controlOptionD: controlKey | optionKey
        case .controlOptionCommandD: controlKey | optionKey | cmdKey
        case .shiftCommandD: shiftKey | cmdKey
        }
    }
}

/// Atajos de teclado globales (funcionan con cualquier app al frente).
///
/// Usa `RegisterEventHotKey` de Carbon: es la API que usa el propio macOS
/// para esto y, a diferencia de escuchar todo el teclado, no necesita permisos.
@MainActor
enum GlobalHotKey {
    enum Slot: UInt32 { case clipboard = 1, desktop = 2, quickTask = 3 }

    private static var references: [Slot: EventHotKeyRef] = [:]
    private static var actions: [Slot: () -> Void] = [:]
    private static var handlerInstalled = false

    static func register(_ slot: Slot, keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        unregister(slot)
        actions[slot] = action
        installHandler()
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x4D55_544C), id: slot.rawValue) // "MUTL"
        RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), id, GetApplicationEventTarget(), 0, &reference)
        references[slot] = reference
    }

    static func unregister(_ slot: Slot) {
        if let reference = references[slot] { UnregisterEventHotKey(reference) }
        references[slot] = nil
        actions[slot] = nil
    }

    /// Un solo manejador para todos los atajos: el id dice cuál se apretó.
    private static func installHandler() {
        guard !handlerInstalled else { return }
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            MainActor.assumeIsolated {
                if let slot = Slot(rawValue: id.id) { GlobalHotKey.actions[slot]?() }
            }
            return noErr
        }, 1, &event, nil, nil)
        handlerInstalled = true
    }
}
