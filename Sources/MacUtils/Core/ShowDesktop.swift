import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Minimizar todo: manda al Dock todas las ventanas abiertas y deja el Finder
/// (el escritorio) al frente, para poder trabajar sobre él. Solo minimiza:
/// nunca vuelve a abrir nada. Las ventanas se recuperan desde el Dock.
///
/// Usa la API de Accesibilidad (la misma del pegado automático): sin ese
/// permiso, macOS no deja minimizar ventanas de otras apps.
///
/// Se descartaron dos caminos más simples: ocultar las apps (macOS le pasa el
/// foco a otra y la vuelve a mostrar) y el "Mostrar escritorio" nativo (corre
/// las ventanas, pero el escritorio no queda activo y vuelven al tocar algo).
@MainActor
enum ShowDesktop {
    static func configure(enabled: Bool, shortcut: DesktopShortcut) {
        if enabled {
            GlobalHotKey.register(.desktop, keyCode: kVK_ANSI_D, modifiers: shortcut.modifiers) { minimizeAll() }
        } else {
            GlobalHotKey.unregister(.desktop)
        }
    }

    static func minimizeAll() {
        guard AXIsProcessTrusted() else {
            Accessibility.request()
            return
        }
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && !app.isHidden {
            let element = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(element, 0.3) // una app colgada no frena al resto
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, "AXWindows" as CFString, &value) == .success,
                  let windows = value as? [AXUIElement] else { continue }
            for window in windows where isStandard(window) {
                AXUIElementSetAttributeValue(window, "AXMinimized" as CFString, kCFBooleanTrue)
            }
        }
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
    }

    /// Solo ventanas normales: no paletas, diálogos ni paneles flotantes.
    private static func isStandard(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(window, "AXSubrole" as CFString, &value)
        return (value as? String) == "AXStandardWindow"
    }
}
