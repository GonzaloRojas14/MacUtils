import Darwin
import Foundation
import IOKit

/// Todo lo que no viene del SMC: uso de cada componente, RAM, batería y red.
/// Salvo el uso total de CPU (para el historial), se lee solo con la pestaña
/// Monitor abierta.
///
/// - CPU: diferencia de "ticks" ocupados/totales de cada núcleo entre dos
///   lecturas. macOS numera primero los núcleos de eficiencia y después los de
///   rendimiento (verificado en un M5: 0–5 eficiencia, 6–9 Super).
/// - GPU: "Device Utilization %" del driver de la GPU.
/// - Batería: registro de `AppleSmartBattery` (carga, mAh, ciclos, tiempo).
/// - SSD: porcentaje de espacio ocupado.
/// - RAM: `host_statistics64`, igual que "Memoria usada" del Monitor de Actividad.
/// - Red: bytes de cada interfaz (`getifaddrs`) entre dos lecturas.
final class UsageReader {
    typealias Ticks = (busy: UInt64, total: UInt64)

    private var previousTicks: [Ticks] = []
    private var previousNetwork: (bytes: [String: (rx: UInt32, tx: UInt32)], time: TimeInterval)?
    /// "Capacidad máxima" de macOS. Se lee una vez (ver `macOSMaximumCapacity`).
    var maximumCapacity: Int?

    private let efficiencyCores = UsageReader.sysctlInt("hw.perflevel1.logicalcpu")
    private let gpu = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    private let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))

    deinit {
        IOObjectRelease(gpu)
        IOObjectRelease(battery)
    }

    /// Uso total de CPU desde la lectura anterior. Es una sola llamada al
    /// sistema: se hace siempre, para el historial y para que al abrir el
    /// Monitor el uso por grupo ya tenga base.
    func cpuTotal() -> Double? {
        let ticks = Self.cpuTicks()
        defer { previousTicks = ticks }
        guard ticks.count == previousTicks.count else { return nil }
        return Self.load(ticks, previousTicks, 0..<ticks.count)
    }

    /// Lectura completa (pestaña Monitor).
    func sample(into readings: inout Readings) {
        let ticks = Self.cpuTicks()
        if ticks.count == previousTicks.count {
            let split = min(efficiencyCores, ticks.count)
            readings.usage[.cpuEfficiency] = Self.load(ticks, previousTicks, 0..<split)
            readings.usage[.cpuPerformance] = Self.load(ticks, previousTicks, split..<ticks.count)
            readings.cpuTotal = Self.load(ticks, previousTicks, 0..<ticks.count)
        }
        previousTicks = ticks

        if let stats = property(gpu, "PerformanceStatistics") as? [String: Any],
           let percent = stats["Device Utilization %"] as? Int {
            readings.usage[.gpu] = Double(percent) / 100
        }
        readings.battery = batteryStats()
        readings.usage[.battery] = readings.battery.map { Double($0.percent) / 100 }
        var fs = statfs()
        if statfs(NSHomeDirectory(), &fs) == 0, fs.f_blocks > 0 {
            readings.usage[.ssd] = 1 - Double(fs.f_bavail) / Double(fs.f_blocks)
        }
        readings.memory = Self.memoryStats()
        readings.network = networkRates()
    }

    /// Uso promedio de los núcleos `cores` entre dos lecturas de ticks.
    static func load(_ now: [Ticks], _ before: [Ticks], _ cores: Range<Int>) -> Double? {
        var busy: UInt64 = 0, total: UInt64 = 0
        for i in cores {
            busy += now[i].busy &- before[i].busy
            total += now[i].total &- before[i].total
        }
        return total > 0 ? Double(busy) / Double(total) : nil
    }

    // MARK: - Batería

    private func batteryStats() -> BatteryStats? {
        guard let percent = property(battery, "CurrentCapacity") as? Int else { return nil }
        let data = property(battery, "BatteryData") as? [String: Any]
        let minutes = property(battery, "TimeRemaining") as? Int
        return BatteryStats(
            percent: percent,
            capacity: data?["NominalChargeCapacity"] as? Int ?? 0,
            designCapacity: data?["DesignCapacity"] as? Int ?? 0,
            cycles: property(battery, "CycleCount") as? Int ?? 0,
            designCycles: property(battery, "DesignCycleCount9C") as? Int ?? 1000,
            charging: property(battery, "IsCharging") as? Bool ?? false,
            pluggedIn: property(battery, "ExternalConnected") as? Bool ?? false,
            // 65535 = macOS todavía lo está calculando.
            minutesRemaining: minutes.flatMap { $0 > 0 && $0 < 65535 ? $0 : nil },
            maximumCapacity: maximumCapacity
        )
    }

    /// La "Capacidad máxima" que muestra macOS no está en ninguna API pública:
    /// solo la da `system_profiler` (~60 ms). Cambia unas décimas por mes, así
    /// que se lee una sola vez al abrir la app, en segundo plano.
    static func macOSMaximumCapacity() -> Int? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPPowerDataType"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = json["SPPowerDataType"] as? [[String: Any]] else { return nil }
        for section in sections {
            if let health = section["sppower_battery_health_info"] as? [String: Any],
               let text = health["sppower_battery_health_maximum_capacity"] as? String {
                return Int(text.filter(\.isNumber)) // "98 %" → 98
            }
        }
        return nil
    }

    // MARK: - RAM

    private static func memoryStats() -> MemoryStats? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = UInt64(getpagesize())
        // Igual que el Monitor de Actividad: memoria de apps + fija + comprimida.
        let appPages = UInt64(stats.internal_page_count) - UInt64(stats.purgeable_count)
        let used = (appPages + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page

        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0)

        return MemoryStats(used: used,
                           total: ProcessInfo.processInfo.physicalMemory,
                           swapUsed: swap.xsu_used,
                           pressure: sysctlInt("kern.memorystatus_vm_pressure_level"))
    }

    // MARK: - Red

    private func networkRates() -> NetworkRates? {
        var bytes: [String: (rx: UInt32, tx: UInt32)] = [:]
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var cursor = list
        while let entry = cursor?.pointee {
            cursor = entry.ifa_next
            guard entry.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  entry.ifa_flags & UInt32(IFF_UP) != 0,
                  entry.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self).pointee else { continue }
            bytes[String(cString: entry.ifa_name)] = (data.ifi_ibytes, data.ifi_obytes)
        }
        let now = ProcessInfo.processInfo.systemUptime
        defer { previousNetwork = (bytes, now) }
        guard let previous = previousNetwork, now > previous.time else { return nil }
        // Los contadores son de 32 bits: la resta con &- tolera que den la vuelta.
        var down: UInt64 = 0, up: UInt64 = 0
        for (name, current) in bytes {
            guard let before = previous.bytes[name] else { continue }
            down += UInt64(current.rx &- before.rx)
            up += UInt64(current.tx &- before.tx)
        }
        let elapsed = now - previous.time
        return NetworkRates(download: Double(down) / elapsed, upload: Double(up) / elapsed)
    }

    // MARK: - Ayudas

    private static func cpuTicks() -> [Ticks] {
        var count: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO,
                                  &count, &info, &infoCount) == KERN_SUCCESS, let info else { return [] }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        return (0..<Int(count)).map { core in
            let base = core * Int(CPU_STATE_MAX)
            let tick: (Int32) -> UInt64 = { UInt64(UInt32(bitPattern: info[base + Int($0)])) }
            let busy = tick(CPU_STATE_USER) + tick(CPU_STATE_SYSTEM) + tick(CPU_STATE_NICE)
            return (busy, busy + tick(CPU_STATE_IDLE))
        }
    }

    private func property(_ service: io_service_t, _ key: String) -> Any? {
        guard service != 0 else { return nil }
        return IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue()
    }

    private static func sysctlInt(_ name: String) -> Int {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : 0
    }
}
