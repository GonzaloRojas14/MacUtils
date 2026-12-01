import Foundation

/// Grupos de sensores que muestra la app.
///
/// Apple no documenta las claves del SMC y cambian según el chip, pero en
/// todos los Apple Silicon (M1…M5) respetan el mismo prefijo por grupo.
/// Por eso clasificamos por prefijo en vez de usar listas fijas por modelo.
enum SensorGroup: String, CaseIterable, Sendable {
    case cpuPerformance  // Tp…  núcleos de rendimiento
    case cpuEfficiency   // Te…  núcleos de eficiencia
    case gpu             // Tg…
    case battery         // TB0T, TB1T, TB2T…
    case ssd             // TH0x, TH0T… (memoria NAND del SSD)

    var title: String {
        switch self {
        case .cpuPerformance: "CPU · rendimiento"
        case .cpuEfficiency: "CPU · eficiencia"
        case .gpu: "GPU"
        case .battery: "Batería"
        case .ssd: "SSD"
        }
    }

    /// Qué representa la barra de uso de cada componente.
    var usageLabel: String {
        switch self {
        case .cpuPerformance, .cpuEfficiency, .gpu: "uso"
        case .battery: "carga"
        case .ssd: "ocupado"
        }
    }

    var symbol: String {
        switch self {
        case .cpuPerformance: "cpu"
        case .cpuEfficiency: "leaf"
        case .gpu: "square.grid.3x3.fill"
        case .battery: "battery.75percent"
        case .ssd: "internaldrive"
        }
    }

    /// Devuelve el grupo de una clave de temperatura, o nil si no nos interesa.
    static func classify(_ key: String) -> SensorGroup? {
        guard key.count == 4, key.first == "T" else { return nil }
        let chars = Array(key)
        switch (chars[1], chars[2], chars[3]) {
        case ("p", _, _): return .cpuPerformance
        case ("e", _, _): return .cpuEfficiency
        case ("g", _, _): return .gpu
        case ("B", let n, "T") where n.isNumber: return .battery
        case ("H", "0", _): return .ssd
        default: return nil
        }
    }
}

/// Claves de potencia (en watts) que usamos.
enum PowerKey {
    /// Consumo total del sistema, venga de la batería o del cargador.
    static let systemTotal = "PSTR"
    /// Potencia que entra por el cargador (0 si está desenchufada).
    static let chargerInput = "PDTR"
}

/// Rango razonable para una temperatura real. Algunas claves "T…" existen
/// pero devuelven 0 o basura: las descartamos al descubrir los sensores.
let plausibleTemperature: ClosedRange<Float> = 5...130
