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
    /// Uso de cada componente (0…1). Solo se llena con el panel abierto.
    var usage: [SensorGroup: Double] = [:]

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

/// Formatos de texto compartidos por la barra y el panel.
enum Format {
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
