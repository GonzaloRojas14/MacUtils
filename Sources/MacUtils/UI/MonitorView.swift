import SwiftUI

/// Pestaña Monitor: consumo y temperatura con historial, componentes,
/// memoria, red y batería.
struct MonitorView: View {
    let monitor: SystemMonitor

    private var readings: Readings { monitor.readings }

    var body: some View {
        VStack(spacing: 12) {
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    HeroTile(symbol: "bolt.fill",
                             value: Format.watts(readings.systemWatts),
                             caption: "Consumo del sistema",
                             tint: Theme.gold,
                             history: monitor.history.watts)
                    HeroTile(symbol: "thermometer.medium",
                             value: Format.temperature(readings.cpuAverage),
                             caption: "CPU promedio",
                             tint: readings.cpuAverage.map(Theme.heat) ?? Theme.cool,
                             history: monitor.history.temperature)
                }
            }

            GlassCard(title: "Componentes", symbol: "thermometer.variable") {
                let groups = SensorGroup.allCases.filter { readings.groups[$0] != nil }
                if groups.isEmpty {
                    Text("Leyendo sensores…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 12) {
                        ForEach(groups, id: \.self) { group in
                            ComponentRow(group: group,
                                         stats: readings.groups[group]!,
                                         usage: readings.usage[group])
                        }
                    }
                }
            }

            GlassCard(title: "Memoria y red", symbol: "memorychip") {
                VStack(spacing: 12) {
                    if let memory = readings.memory {
                        BarRow(title: "RAM", symbol: "memorychip",
                               value: "\(Format.bytes(memory.used)) de \(Format.bytes(memory.total))",
                               fraction: memory.fraction,
                               detail: "swap \(Format.bytes(memory.swapUsed)) · presión \(memory.pressureTitle)")
                    }
                    HStack(spacing: 10) {
                        Image(systemName: "cpu").frame(width: 18).foregroundStyle(Theme.gold)
                        Text("CPU total").font(.callout)
                        Sparkline(values: monitor.history.cpu, tint: Theme.gold)
                            .frame(height: 18)
                        Text(Format.percent(readings.cpuTotal))
                            .font(.callout.weight(.semibold))
                            .monospacedDigit()
                    }
                    ValueRow(title: "Red",
                             value: "↓ \(Format.rate(readings.network?.download))  ↑ \(Format.rate(readings.network?.upload))",
                             symbol: "network")
                }
            }

            GlassCard(title: "Batería", symbol: "battery.75percent") {
                VStack(spacing: 8) {
                    ValueRow(title: "Cargador",
                             value: readings.isCharging ? Format.watts(readings.chargerWatts) : "Desconectado",
                             symbol: "powerplug")
                    if let battery = readings.battery {
                        ValueRow(title: "Tiempo restante", value: remaining(battery), symbol: "clock")
                        ValueRow(title: "Salud",
                                 value: "\(Format.percent(battery.health)) · \(battery.capacity)/\(battery.designCapacity) mAh",
                                 symbol: "heart")
                        ValueRow(title: "Ciclos", value: "\(battery.cycles) de \(battery.designCycles)",
                                 symbol: "arrow.triangle.2.circlepath")
                    }
                }
            }
        }
        .animation(.smooth, value: readings)
    }

    private func remaining(_ battery: BatteryStats) -> String {
        if battery.pluggedIn { return battery.charging ? "Cargando" : "Enchufada" }
        return battery.minutesRemaining.map { Format.duration(minutes: $0) } ?? "Calculando…"
    }
}
