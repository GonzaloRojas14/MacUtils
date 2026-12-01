import AppKit
import SwiftUI

/// Paleta de MacUtils: vidrio negro con acento dorado en oscuro, y vidrio
/// claro con dorado más profundo (para que se lea bien) en claro.
enum Theme {
    static let gold = dynamic(
        light: NSColor(red: 0.66, green: 0.46, blue: 0.05, alpha: 1),
        dark: NSColor(red: 0.98, green: 0.80, blue: 0.40, alpha: 1)
    )

    /// Capa que va detrás de todo el panel, sobre el vidrio de macOS.
    /// En oscuro lo vuelve casi negro; en claro apenas lo aclara.
    static let backdrop = dynamic(
        light: NSColor(white: 1, alpha: 0.18),
        dark: NSColor(white: 0, alpha: 0.55)
    )

    /// Pista de fondo de las barras de temperatura.
    static let track = dynamic(
        light: NSColor(white: 0, alpha: 0.08),
        dark: NSColor(white: 1, alpha: 0.08)
    )

    static let cool = Color(red: 0.36, green: 0.82, blue: 0.78)
    static let hot = Color(red: 1.00, green: 0.42, blue: 0.30)

    /// Color según la temperatura: turquesa (fresco) → dorado → naranja → rojo.
    static func heat(_ celsius: Double) -> Color {
        switch celsius {
        case ..<45: cool
        case ..<70: gold
        case ..<85: Color(red: 1.0, green: 0.62, blue: 0.25)
        default: hot
        }
    }

    /// Cuánto llenar la barra: 20 °C = vacía, 105 °C = llena.
    static func heatFraction(_ celsius: Double) -> Double {
        min(1, max(0.04, (celsius - 20) / 85))
    }

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}
