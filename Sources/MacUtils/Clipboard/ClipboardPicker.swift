import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Observation
import SwiftUI

/// El selector que aparece con el atajo: buscar, elegir y pegar.
@MainActor
@Observable
final class ClipboardPicker {
    let history: ClipboardHistory
    var query = "" { didSet { selection = 0 } }
    var selection = 0
    /// Cambia en cada apertura, para volver a enfocar el buscador.
    private(set) var openCount = 0

    @ObservationIgnored private var panel: FloatingPanel?

    init(history: ClipboardHistory) {
        self.history = history
    }

    /// Prende o apaga el historial y su atajo.
    func configure(enabled: Bool, shortcut: ClipboardShortcut) {
        history.setEnabled(enabled)
        if enabled {
            GlobalHotKey.register(.clipboard, keyCode: kVK_ANSI_V, modifiers: shortcut.modifiers) { [weak self] in self?.toggle() }
        } else {
            GlobalHotKey.unregister(.clipboard)
            close()
        }
    }

    var results: [ClipboardHistory.Item] {
        guard !query.isEmpty else { return history.items }
        return history.items.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    /// Pegar automáticamente necesita el permiso de Accesibilidad. Sin él, el
    /// ítem queda en el portapapeles y se pega con ⌘V.
    static var canAutoPaste: Bool { AXIsProcessTrusted() }

    static func requestAutoPaste() {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    func toggle() {
        panel?.isVisible == true ? close() : show()
    }

    func show() {
        query = ""
        selection = 0
        openCount += 1
        let panel = self.panel ?? makePanel()
        // Centrado (un poco arriba) en la pantalla donde está el mouse.
        let mouse = NSEvent.mouseLocation
        if let frame = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2,
                                         y: frame.midY - panel.frame.height / 2 + frame.height * 0.08))
        }
        panel.makeKeyAndOrderFront(nil)
        // La sombra se calcula con la forma real (redondeada) recién dibujada.
        DispatchQueue.main.async { panel.invalidateShadow() }
    }

    func close() {
        panel?.orderOut(nil)
    }

    /// - Parameter plainText: pegar solo el texto, sin formato (⇧↩).
    func paste(_ item: ClipboardHistory.Item, plainText: Bool = false) {
        history.copy(item, plainText: plainText)
        close()
        guard Self.canAutoPaste else { return }
        // Un instante para que la app de atrás vuelva a recibir el teclado.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            let source = CGEventSource(stateID: .combinedSessionState)
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    /// ↑ ↓ eligen, ↩ pega (⇧↩ sin formato), ⌘P fija, ⌘⌫ borra, esc cierra,
    /// ⌘1…⌘9 pegan directo. Devuelve false para que el resto de las teclas
    /// vayan al buscador.
    private func handleKey(_ event: NSEvent) -> Bool {
        let results = self.results
        let current = results.indices.contains(selection) ? results[selection] : nil
        let command = event.modifierFlags.contains(.command)
        switch Int(event.keyCode) {
        case kVK_DownArrow:
            selection = min(selection + 1, max(results.count - 1, 0))
        case kVK_UpArrow:
            selection = max(selection - 1, 0)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if let current { paste(current, plainText: event.modifierFlags.contains(.shift)) }
        case kVK_Escape:
            close()
        case kVK_ANSI_P where command:
            if let current { history.togglePin(current) }
        case kVK_Delete where command:
            if let current {
                history.remove(current)
                selection = min(selection, max(self.results.count - 1, 0))
            }
        default:
            guard event.modifierFlags.contains(.command),
                  let number = Int(event.charactersIgnoringModifiers ?? ""),
                  results.indices.contains(number - 1) else { return false }
            paste(results[number - 1])
        }
        return true
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel(size: NSSize(width: 440, height: 500),
                                  onKey: { [weak self] in self?.handleKey($0) ?? false },
                                  onResignKey: { [weak self] in self?.close() })
        panel.contentView = NSHostingView(rootView: ClipboardView(picker: self))
        self.panel = panel
        return panel
    }
}

/// Panel flotante que recibe el teclado sin activar la app: la app de atrás
/// sigue siendo la activa, así ⌘V pega ahí.
final class FloatingPanel: NSPanel {
    private let onKey: (NSEvent) -> Bool
    private let onResignKey: () -> Void

    init(size: NSSize, onKey: @escaping (NSEvent) -> Bool, onResignKey: @escaping () -> Void) {
        self.onKey = onKey
        self.onResignKey = onResignKey
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKey(event) { return }
        super.sendEvent(event)
    }

    /// Clic afuera = cerrar.
    override func resignKey() {
        super.resignKey()
        onResignKey()
    }
}
