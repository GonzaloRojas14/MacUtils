import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Mostrar el escritorio: minimiza al Dock todas las ventanas y deja el Finder
/// (el escritorio) al frente, para poder trabajar sobre él. Con el mismo atajo
/// vuelven las ventanas que se minimizaron y la app que estaba al frente.
///
/// Usa la API de Accesibilidad (la misma del pegado automático): sin ese
/// permiso, macOS no deja minimizar ventanas de otras apps.
///
/// Se descartaron dos caminos más simples: ocultar las apps (macOS le pasa el
/// foco a otra y la vuelve a mostrar) y el "Mostrar escritorio" nativo (corre
/// las ventanas, pero el escritorio no queda activo y vuelven al tocar algo).
@MainActor
enum ShowDesktop {
    private static var minimizedWindows: [AXUIElement] = []
    private static var previousFront: NSRunningApplication?

    static func configure(enabled: Bool, shortcut: DesktopShortcut) {
        if enabled {
            GlobalHotKey.register(.desktop, keyCode: kVK_ANSI_D, modifiers: shortcut.modifiers) { toggle() }
        } else {
            GlobalHotKey.unregister(.desktop)
        }
    }

    static func toggle() {
        guard AXIsProcessTrusted() else {
            ClipboardPicker.requestAutoPaste() // pide el permiso de Accesibilidad
            return
        }
        // Si quedan ventanas que minimizamos nosotros, este toque las devuelve.
        let toRestore = minimizedWindows.filter { isMinimized($0) }
        if !toRestore.isEmpty {
            toRestore.forEach { setMinimized($0, false) }
            previousFront?.activate()
            minimizedWindows = []
            previousFront = nil
            return
        }

        previousFront = NSWorkspace.shared.frontmostApplication
        minimizedWindows = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && !app.isHidden {
            let element = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(element, 0.3) // una app colgada no frena al resto
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, "AXWindows" as CFString, &value) == .success,
                  let windows = value as? [AXUIElement] else { continue }
            for window in windows where isStandard(window) && !isMinimized(window) {
                if setMinimized(window, true) { minimizedWindows.append(window) }
            }
        }
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
    }

    private static func isMinimized(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(window, "AXMinimized" as CFString, &value)
        return (value as? Bool) ?? false
    }

    /// Solo ventanas normales: no paletas, diálogos ni paneles flotantes.
    private static func isStandard(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(window, "AXSubrole" as CFString, &value)
        return (value as? String) == "AXStandardWindow"
    }

    @discardableResult
    private static func setMinimized(_ window: AXUIElement, _ minimized: Bool) -> Bool {
        AXUIElementSetAttributeValue(window, "AXMinimized" as CFString, minimized as CFBoolean) == .success
    }
}
