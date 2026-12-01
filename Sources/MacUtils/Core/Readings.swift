import Foundation

/// Estadísticas de un grupo de sensores (por ejemplo, los 14 de la GPU).
struct GroupStats: Equatable, Sendable {
    var average: Double
    var maximum: Double
    var sensorCount: Int

    init?(_ values: [Float]) {
        guard !values.isEmpty else { return nil }
        average = Double(values.reduce(0, +)) / Double(values.count)
        maximum = Double(values.max()!)
        sensorCount = values.count
    }

    init(average: Double, maximum: Double, sensorCount: Int) {
        self.average = average
        self.maximum = maximum
        self.sensorCount = sensorCount
    }
}

/// Una "foto" de los sensores en un instante.
struct Readings: Equatable, Sendable {
    /// Consumo total del sistema en watts.
    var systemWatts: Double?
    /// Watts que entran por el cargador (nil o ~0 si está desenchufada).
    var chargerWatts: Double?
    /// Temperatura por grupo. En modo liviano (panel cerrado) solo se llenan
    /// los grupos de CPU, que son los que se muestran en la barra.
    var groups: [SensorGroup: GroupStats] = [:]
    /// Uso de cada componente (0…1). Solo se llena con la pestaña Monitor.
    var usage: [SensorGroup: Double] = [:]
    /// Uso total de CPU (0…1).
    var cpuTotal: Double?
    var memory: MemoryStats?
    var battery: BatteryStats?
    var network: NetworkRates?

    var isCharging: Bool { (chargerWatts ?? 0) > 0.5 }

    /// Promedio de todos los núcleos de CPU (rendimiento + eficiencia),
    /// ponderado por cantidad de sensores. Es el número de la barra de menú.
    var cpuAverage: Double? {
        let parts = [groups[.cpuPerformance], groups[.cpuEfficiency]].compactMap { $0 }
        let count = parts.reduce(0) { $0 + $1.sensorCount }
        guard count > 0 else { return nil }
        return parts.reduce(0) { $0 + $1.average * Double($1.sensorCount) } / Double(count)
    }

    var cpuMaximum: Double? {
        [groups[.cpuPerformance], groups[.cpuEfficiency]].compactMap { $0?.maximum }.max()
    }
}

struct MemoryStats: Equatable, Sendable {
    var used: UInt64
    var total: UInt64
    var swapUsed: UInt64
    /// 1 = normal, 2 = advertencia, 4 = crítica (como el Monitor de Actividad).
    var pressure: Int

    var fraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    var pressureTitle: String {
        switch pressure {
        case 4: "crítica"
        case 2: "alta"
        default: "normal"
        }
    }
}

struct BatteryStats: Equatable, Sendable {
    var percent: Int
    /// Capacidad actual y de fábrica, en mAh.
    var capacity: Int
    var designCapacity: Int
    var cycles: Int
    var designCycles: Int
    var charging: Bool
    var pluggedIn: Bool
    var minutesRemaining: Int?
    /// "Capacidad máxima" tal cual la muestra macOS (Ajustes → Batería).
    var maximumCapacity: Int? = nil

    /// Salud: el número de macOS si lo tenemos; si no, mAh actuales sobre los
    /// de fábrica (da parecido, pero macOS usa una fórmula propia no pública).
    var health: Double? {
        if let maximumCapacity { return Double(maximumCapacity) / 100 }
        return designCapacity > 0 ? Double(capacity) / Double(designCapacity) : nil
    }
}

struct NetworkRates: Equatable, Sendable {
    /// Bytes por segundo.
    var download: Double
    var upload: Double
}

/// Últimos 60 valores de consumo, temperatura y uso de CPU, para los gráficos.
/// Con el popup cerrado se suma uno cada 5 s (≈ 5 minutos de historia).
struct History: Equatable, Sendable {
    static let capacity = 60
    private(set) var watts: [Double] = []
    private(set) var temperature: [Double] = []
    private(set) var cpu: [Double] = []

    mutating func append(_ readings: Readings) {
        Self.push(&watts, readings.systemWatts)
        Self.push(&temperature, readings.cpuAverage)
        Self.push(&cpu, readings.cpuTotal)
    }

    private static func push(_ values: inout [Double], _ value: Double?) {
        guard let value else { return }
        values.append(value)
        if values.count > capacity { values.removeFirst(values.count - capacity) }
    }
}

/// Formatos de texto compartidos por la barra y el panel.
enum Format {
    static func bytes(_ value: UInt64, style: ByteCountFormatter.CountStyle = .memory) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = style
        formatter.allowsNonnumericFormatting = false // "0 KB", no "Zero KB"
        return formatter.string(fromByteCount: Int64(clamping: value))
    }

    static func rate(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond else { return "—" }
        return bytes(UInt64(max(0, bytesPerSecond)), style: .decimal) + "/s"
    }

    static func duration(minutes: Int) -> String {
        minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }

    static func watts(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value < 100
            ? String(format: "%.1fW", value)
            : String(format: "%.0fW", value)
    }

    static func temperature(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.0f°", value.rounded())
    }

    static func percent(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.0f %%", (value * 100).rounded())
    }

    /// Texto de la barra de menú, por ejemplo "6.2W · 48°".
    static func menuBar(_ readings: Readings) -> String {
        "\(watts(readings.systemWatts)) · \(temperature(readings.cpuAverage))"
    }
}
