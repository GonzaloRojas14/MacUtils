import Darwin
import Foundation
import IOKit

/// Uso de cada componente (0…1). Solo se lee con el panel abierto.
///
/// - CPU: diferencia de "ticks" ocupados/totales de cada núcleo entre dos
///   lecturas. macOS numera primero los núcleos de eficiencia y después los de
///   rendimiento (verificado en un M5: 0–5 eficiencia, 6–9 Super).
/// - GPU: "Device Utilization %" del driver de la GPU.
/// - Batería: porcentaje de carga.
/// - SSD: porcentaje de espacio ocupado.
final class UsageReader {
    typealias Ticks = (busy: UInt64, total: UInt64)

    private var previousTicks: [Ticks] = []

    private let efficiencyCores = UsageReader.sysctlInt("hw.perflevel1.logicalcpu")
    private let gpu = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    private let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))

    deinit {
        IOObjectRelease(gpu)
        IOObjectRelease(battery)
    }

    /// Guarda los contadores de CPU sin calcular nada (una llamada al sistema).
    /// Se usa con el panel cerrado para que, al abrirlo, el uso salga al instante.
    func recordCPUTicks() {
        previousTicks = Self.cpuTicks()
    }

    func sample() -> [SensorGroup: Double] {
        var usage: [SensorGroup: Double] = [:]

        let ticks = Self.cpuTicks()
        if ticks.count == previousTicks.count {
            let split = min(efficiencyCores, ticks.count)
            usage[.cpuEfficiency] = Self.load(ticks, previousTicks, 0..<split)
            usage[.cpuPerformance] = Self.load(ticks, previousTicks, split..<ticks.count)
        }
        previousTicks = ticks

        if let stats = property(gpu, "PerformanceStatistics") as? [String: Any],
           let percent = stats["Device Utilization %"] as? Int {
            usage[.gpu] = Double(percent) / 100
        }
        if let current = property(battery, "CurrentCapacity") as? Int,
           let max = property(battery, "MaxCapacity") as? Int, max > 0 {
            usage[.battery] = Double(current) / Double(max)
        }
        var fs = statfs()
        if statfs(NSHomeDirectory(), &fs) == 0, fs.f_blocks > 0 {
            usage[.ssd] = 1 - Double(fs.f_bavail) / Double(fs.f_blocks)
        }
        return usage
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
