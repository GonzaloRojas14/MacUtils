import CSMC
import Foundation

/// Lee los sensores del SMC.
///
/// Al crearse recorre UNA sola vez las ~2400 claves del SMC y se queda solo
/// con las que sirven (temperaturas plausibles y potencias). Después, cada
/// lectura consulta únicamente esas claves: en modo liviano 8 y en modo
/// completo ~50, en vez de miles.
///
/// No es thread-safe: se usa solo desde el hilo principal (`SystemMonitor`).
final class SensorReader {
    struct Sensor {
        let key: UInt32
        let name: String
        let size: UInt32
    }

    private(set) var temperatureSensors: [SensorGroup: [Sensor]] = [:]
    private var powerSensors: [String: Sensor] = [:]
    private static let floatType = FourCC.encode("flt ")

    enum ReaderError: Error { case cannotOpenSMC(Int32) }

    init() throws {
        let status = smc_open()
        guard status == 0 else { throw ReaderError.cannotOpenSMC(status) }
        discover()
    }

    deinit { smc_close() }

    /// Recorre todas las claves y arma el catálogo de sensores útiles.
    private func discover() {
        var count: UInt32 = 0
        guard smc_key_count(&count) == 0 else { return }
        let wantedPower: Set<String> = [PowerKey.systemTotal, PowerKey.chargerInput]

        for index in 0..<count {
            var key: UInt32 = 0
            guard smc_key_at_index(index, &key) == 0 else { continue }
            let name = FourCC.decode(key)
            let group = SensorGroup.classify(name)
            guard group != nil || wantedPower.contains(name) else { continue }

            var size: UInt32 = 0
            var type: UInt32 = 0
            guard smc_key_info(key, &size, &type) == 0, type == Self.floatType else { continue }
            let sensor = Sensor(key: key, name: name, size: size)

            if let group {
                // Solo nos quedamos con sensores que hoy dan un valor real.
                guard let value = read(sensor), plausibleTemperature.contains(value) else { continue }
                temperatureSensors[group, default: []].append(sensor)
            } else {
                powerSensors[name] = sensor
            }
        }
    }

    private func read(_ sensor: Sensor) -> Float? {
        var value: Float = 0
        guard smc_read_float(sensor.key, sensor.size, &value) == 0, value.isFinite else { return nil }
        return value
    }

    /// - Parameter every: lee uno de cada `every` sensores del grupo.
    private func readGroup(_ group: SensorGroup, every: Int = 1) -> GroupStats? {
        let sensors = temperatureSensors[group] ?? []
        let values = stride(from: 0, to: sensors.count, by: every).compactMap { read(sensors[$0]) }
            .filter { plausibleTemperature.contains($0) }
        return GroupStats(values)
    }

    /// Cada clave tarda ~150 µs en responder (el SMC es otro chip), así que
    /// conviene leer pocas.
    /// - Parameter full: si es false (panel cerrado) solo lee lo que muestra la
    ///   barra: consumo total y uno de cada tres sensores de CPU (en un M5, 8
    ///   claves en vez de 19). Los sensores de CPU están a menos de 1° entre sí,
    ///   así que el promedio casi no cambia.
    func sample(full: Bool) -> Readings {
        var readings = Readings()
        if let sensor = powerSensors[PowerKey.systemTotal], let value = read(sensor) {
            readings.systemWatts = Double(max(0, value))
        }
        let groups: [SensorGroup] = full ? SensorGroup.allCases : [.cpuPerformance, .cpuEfficiency]
        for group in groups {
            readings.groups[group] = readGroup(group, every: full ? 1 : 3)
        }
        if full, let sensor = powerSensors[PowerKey.chargerInput], let value = read(sensor) {
            readings.chargerWatts = Double(max(0, value))
        }
        return readings
    }

    /// Sensores encontrados + una lectura completa (para `MacUtils --dump`).
    func dump() -> String {
        let readings = sample(full: true)
        var lines = SensorGroup.allCases.map { group in
            let names = (temperatureSensors[group] ?? []).map(\.name)
            let stats = readings.groups[group]
            return "\(group.title): \(Format.temperature(stats?.average)) (máx \(Format.temperature(stats?.maximum))) · \(names.count) sensores: \(names.joined(separator: " "))"
        }
        lines.append("Consumo: \(Format.watts(readings.systemWatts)) · cargador: \(Format.watts(readings.chargerWatts))")
        lines.append("Barra de menú (todos los sensores): \(Format.menuBar(readings))")
        lines.append("Barra de menú (modo liviano):       \(Format.menuBar(sample(full: false)))")
        return lines.joined(separator: "\n")
    }
}
