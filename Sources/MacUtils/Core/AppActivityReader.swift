import AppKit
import Darwin

/// Una app abierta con su consumo (sumando todos sus procesos auxiliares).
struct AppActivity: Identifiable, Equatable {
    let id: pid_t
    let name: String
    let icon: NSImage?
    /// Uso de CPU como el Monitor de Actividad: 1.0 = un núcleo completo.
    /// nil en la primera lectura (hacen falta dos para medir).
    var cpu: Double?
    /// Memoria física ("footprint"), en bytes.
    var memory: UInt64
}

/// Lee CPU y memoria de cada proceso (`proc_pid_rusage`) y los agrupa por la
/// app a la que pertenecen: un proceso cuyo ejecutable está dentro de
/// `/Applications/Google Chrome.app/…` cuenta para Chrome.
///
/// macOS no da la energía real por proceso a apps comunes (ese dato viene en
/// 0), así que se ordena por CPU, que es lo que más pesa en el consumo.
final class AppActivityReader {
    private var previousCPU: [pid_t: UInt64] = [:]
    private var previousTime: UInt64 = 0
    private var appPathOfPid: [pid_t: String] = [:]

    /// Olvida la lectura anterior (al salir de la pestaña), para no promediar
    /// el tiempo que estuvo cerrada.
    func reset() {
        previousCPU.removeAll()
        previousTime = 0
    }

    func sample() -> [AppActivity] {
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != getpid()
        }
        var results = apps.map { AppActivity(id: $0.processIdentifier, name: $0.localizedName ?? "?",
                                             icon: $0.icon, cpu: nil, memory: 0) }
        var indexOfPath: [String: Int] = [:]
        for (index, app) in apps.enumerated() {
            if let path = app.bundleURL?.path { indexOfPath[path] = index }
        }

        let now = mach_absolute_time()
        let elapsed = previousTime > 0 ? Double(now - previousTime) : 0
        var currentCPU: [pid_t: UInt64] = [:]

        let pids = Self.allPids()
        for pid in pids {
            guard let path = appPath(of: pid), let index = indexOfPath[path] else { continue }
            var usage = rusage_info_v2()
            let status = withUnsafeMutablePointer(to: &usage) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
                }
            }
            guard status == 0 else { continue }
            let cpu = usage.ri_user_time + usage.ri_system_time
            currentCPU[pid] = cpu
            results[index].memory += usage.ri_phys_footprint
            // CPU y reloj vienen en la misma unidad (ticks de mach): el cociente
            // es directamente "núcleos ocupados".
            if elapsed > 0 {
                let delta = previousCPU[pid].map { cpu >= $0 ? Double(cpu - $0) : 0 } ?? 0
                results[index].cpu = (results[index].cpu ?? 0) + delta / elapsed
            }
        }

        previousCPU = currentCPU
        previousTime = now
        let alive = Set(pids)
        appPathOfPid = appPathOfPid.filter { alive.contains($0.key) }
        return results.sorted { ($0.cpu ?? 0, $0.memory) > ($1.cpu ?? 0, $1.memory) }
    }

    /// Con caché: la ruta no cambia mientras el proceso vive.
    private func appPath(of pid: pid_t) -> String? {
        if let cached = appPathOfPid[pid] { return cached.isEmpty ? nil : cached }
        let app = Self.appPath(of: pid)
        appPathOfPid[pid] = app ?? ""
        return app
    }

    /// Ruta del ".app" más externo que contiene al ejecutable del proceso:
    /// ".../Google Chrome.app/Contents/Frameworks/…/Helper" → ".../Google Chrome.app".
    static func appPath(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let path = String(cString: buffer)
        return path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" }
    }

    private static func allPids() -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return Array(pids.prefix(Int(max(filled, 0))))
    }
}
