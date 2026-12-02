import AppKit
import Observation
import ServiceManagement

/// Preferencias del usuario, guardadas en UserDefaults.
@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()

    enum Appearance: String, CaseIterable, Identifiable {
        case dark, light, system
        var id: String { rawValue }
        var title: String {
            switch self {
            case .dark: "Oscuro"
            case .light: "Claro"
            case .system: "Sistema"
            }
        }
    }

    /// Por defecto, oscuro ("black glass").
    var appearance = Appearance(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "") ?? .dark {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: "appearance")
            applyAppearance()
        }
    }

    /// Historial del portapapeles (prendido por defecto).
    var clipboardEnabled = UserDefaults.standard.object(forKey: "clipboardEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(clipboardEnabled, forKey: "clipboardEnabled") }
    }

    var clipboardShortcut = ClipboardShortcut(rawValue: UserDefaults.standard.string(forKey: "clipboardShortcut") ?? "") ?? .commandShiftV {
        didSet { UserDefaults.standard.set(clipboardShortcut.rawValue, forKey: "clipboardShortcut") }
    }

    /// Atajo para mostrar el escritorio (prendido por defecto, ⌃⌥D).
    var desktopShortcutEnabled = UserDefaults.standard.object(forKey: "desktopShortcutEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(desktopShortcutEnabled, forKey: "desktopShortcutEnabled") }
    }

    var desktopShortcut = DesktopShortcut(rawValue: UserDefaults.standard.string(forKey: "desktopShortcut") ?? "") ?? .controlOptionD {
        didSet { UserDefaults.standard.set(desktopShortcut.rawValue, forKey: "desktopShortcut") }
    }

    /// Widget de tareas sobre el escritorio (prendido por defecto).
    var tasksWidget = UserDefaults.standard.object(forKey: "tasksWidget") as? Bool ?? true {
        didSet { UserDefaults.standard.set(tasksWidget, forKey: "tasksWidget") }
    }

    /// Atajo para anotar una tarea rápida (prendido por defecto, ⌃⌥R).
    var quickTaskEnabled = UserDefaults.standard.object(forKey: "quickTaskEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(quickTaskEnabled, forKey: "quickTaskEnabled") }
    }

    var quickTaskShortcut = TaskShortcut(rawValue: UserDefaults.standard.string(forKey: "quickTaskShortcut") ?? "") ?? .controlOptionR {
        didSet { UserDefaults.standard.set(quickTaskShortcut.rawValue, forKey: "quickTaskShortcut") }
    }

    /// Abrir MacUtils al iniciar sesión (lo administra macOS con SMAppService).
    var launchAtLogin = SMAppService.mainApp.status == .enabled {
        didSet {
            guard launchAtLogin != oldValue else { return }
            do {
                if launchAtLogin {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                launchAtLoginError = nil
            } catch {
                launchAtLoginError = "No se pudo cambiar: \(error.localizedDescription)"
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }
    private(set) var launchAtLoginError: String?

    var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    func applyAppearance() {
        NSApplication.shared.appearance = switch appearance {
        case .dark: NSAppearance(named: .darkAqua)
        case .light: NSAppearance(named: .aqua)
        case .system: nil
        }
    }
}
