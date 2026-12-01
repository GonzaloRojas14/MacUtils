import SwiftUI

/// Pestaña Monitor: consumo, temperaturas y uso de cada componente.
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
                             tint: Theme.gold)
                    HeroTile(symbol: "thermometer.medium",
                             value: Format.temperature(readings.cpuAverage),
                             caption: "CPU promedio",
                             tint: readings.cpuAverage.map(Theme.heat) ?? Theme.cool)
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

            GlassCard(title: "Energía", symbol: "bolt.horizontal") {
                ValueRow(title: "Cargador",
                         value: readings.isCharging ? Format.watts(readings.chargerWatts) : "Desconectado",
                         symbol: "powerplug")
            }
        }
        .animation(.smooth, value: readings)
    }
}
