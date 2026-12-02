import ApplicationServices
import Foundation

/// Permiso de Accesibilidad: lo usan el pegado automático del portapapeles y
/// "mostrar escritorio".
enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Pide el permiso. Antes borra el que pueda haber quedado de otra versión:
    /// macOS lo guarda atado a la firma, así que uno viejo aparece prendido en
    /// Ajustes del Sistema pero no sirve, y el pedido nunca agrega el bueno.
    /// Si no había ninguno, borrar no cambia nada.
    static func request() {
        if let bundleID = Bundle.main.bundleIdentifier {
            let reset = Process()
            reset.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            reset.arguments = ["reset", "Accessibility", bundleID]
            reset.standardOutput = FileHandle.nullDevice
            reset.standardError = FileHandle.nullDevice
            try? reset.run()
            reset.waitUntilExit()
        }
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}
