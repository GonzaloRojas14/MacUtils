import Carbon.HIToolbox
import Foundation

/// Mostrar el escritorio con la función nativa de macOS (la de Mission
/// Control): corre todas las ventanas a los costados y, con el mismo atajo,
/// las vuelve a su lugar.
///
/// Se le pide al Dock con `CoreDockSendNotification`, una función privada pero
/// estable que usan muchas utilidades. Se busca con `dlsym`: si un día no está,
/// el atajo no hace nada en vez de romper la app. No necesita permisos.
///
/// (Ocultar las apps una por una no sirve: macOS le pasa el foco a otra y la
/// vuelve a mostrar.)
@MainActor
enum ShowDesktop {
    private typealias SendNotification = @convention(c) (CFString, UnsafeMutableRawPointer?) -> Void

    private static let send: SendNotification? = {
        let services = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY)
        return dlsym(services, "CoreDockSendNotification").map { unsafeBitCast($0, to: SendNotification.self) }
    }()

    static func configure(enabled: Bool, shortcut: DesktopShortcut) {
        if enabled {
            GlobalHotKey.register(.desktop, keyCode: kVK_ANSI_D, modifiers: shortcut.modifiers) { toggle() }
        } else {
            GlobalHotKey.unregister(.desktop)
        }
    }

    static func toggle() {
        send?("com.apple.showdesktop.awake" as CFString, nil)
    }
}
