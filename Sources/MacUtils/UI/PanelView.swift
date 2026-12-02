import SwiftUI

/// El popup que se abre al hacer clic en la barra de menú.
struct PanelView: View {
    let monitor: SystemMonitor
    let clipboard: ClipboardPicker
    let mixer: AudioMixer
    let reminders: RemindersStore
    let quickTask: QuickTask
    @Bindable var settings: AppSettings
    @State private var tab = PanelTab.monitor

    var body: some View {
        VStack(spacing: 12) {
            header
            TabBar(selection: $tab)
            Group {
                switch tab {
                case .monitor: MonitorView(monitor: monitor)
                case .apps: AppsView(monitor: monitor)
                case .sound: SoundView(mixer: mixer)
                case .tasks: TasksView(store: reminders)
                case .cleaner: CleanerView()
                case .settings: SettingsView(settings: settings, clipboard: clipboard, reminders: reminders, quickTask: quickTask)
                }
            }
            .transition(.blurReplace)
            footer
        }
        .padding(14)
        .frame(width: 340)
        .background(Theme.backdrop)
        .tint(Theme.gold)
        .onAppear { monitor.visibleTab = tab }
        .onChange(of: tab) { monitor.visibleTab = tab }
        .onDisappear { monitor.visibleTab = nil }
    }

    private var header: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundStyle(Theme.gold)
            Text("MacUtils")
                .font(.headline)
            Spacer()
            StatusPill(charging: monitor.readings.isCharging, hasData: monitor.readings.systemWatts != nil)
        }
        .padding(.horizontal, 4)
    }

    private var footer: some View {
        HStack {
            Text("v\(settings.version)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Spacer()
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Salir", systemImage: "power")
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
            .keyboardShortcut("q")
        }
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
