import SwiftUI

/// El panel que se abre al hacer clic en la barra de menú.
struct PanelView: View {
    let monitor: SystemMonitor
    let clipboard: ClipboardPicker
    @Bindable var settings: AppSettings
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 12) {
            header
            if showingSettings {
                SettingsView(settings: settings, clipboard: clipboard)
                    .transition(.blurReplace)
            } else {
                dashboard
                    .transition(.blurReplace)
            }
            footer
        }
        .padding(14)
        .frame(width: 340)
        .background(Theme.backdrop)
        .tint(Theme.gold)
        .onAppear { monitor.panelVisible = true }
        .onDisappear { monitor.panelVisible = false }
    }

    private var readings: Readings { monitor.readings }

    private var header: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundStyle(Theme.gold)
            Text("MacUtils")
                .font(.headline)
            Spacer()
            StatusPill(charging: readings.isCharging, hasData: readings.systemWatts != nil)
        }
        .padding(.horizontal, 4)
    }

    private var dashboard: some View {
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
                VStack(spacing: 8) {
                    ValueRow(title: "Sistema", value: Format.watts(readings.systemWatts), symbol: "laptopcomputer")
                    ValueRow(title: "Cargador",
                             value: readings.isCharging ? Format.watts(readings.chargerWatts) : "Desconectado",
                             symbol: "powerplug")
                }
            }
        }
        .animation(.smooth, value: readings)
    }

    private var footer: some View {
        HStack {
            Button {
                withAnimation(.smooth) { showingSettings.toggle() }
            } label: {
                Label(showingSettings ? "Listo" : "Ajustes",
                      systemImage: showingSettings ? "checkmark" : "gearshape")
            }
            .buttonStyle(.glass)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Salir", systemImage: "power")
            }
            .buttonStyle(.glass)
            .keyboardShortcut("q")
        }
        .controlSize(.regular)
    }
}

private struct StatusPill: View {
    let charging: Bool
    let hasData: Bool

    var body: some View {
        Label(hasData ? (charging ? "Cargando" : "Batería") : "—",
              systemImage: charging ? "bolt.batteryblock.fill" : "battery.75percent")
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .glassEffect(.regular.tint(charging ? Theme.cool.opacity(0.25) : Theme.gold.opacity(0.18)),
                         in: .capsule)
    }
}
