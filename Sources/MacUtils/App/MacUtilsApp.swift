import AppKit
import SwiftUI

@main
struct MacUtilsApp: App {
    @State private var settings = AppSettings.shared
    @State private var monitor: SystemMonitor
    @State private var clipboard: ClipboardPicker
    @State private var mixer = AudioMixer()
    @State private var reminders: RemindersStore
    @State private var quickTask: QuickTask

    init() {
        // `MacUtils --dump`: imprime los sensores encontrados y una lectura, y sale.
        if CommandLine.arguments.contains("--dump") {
            print((try? SensorReader())?.dump() ?? "No se pudo abrir el SMC.")
            let usageReader = UsageReader()
            usageReader.maximumCapacity = UsageReader.macOSMaximumCapacity()
            var r = Readings()
            usageReader.sample(into: &r) // CPU y red necesitan dos lecturas para medir
            Thread.sleep(forTimeInterval: 1)
            usageReader.sample(into: &r)
            print("Uso: " + SensorGroup.allCases.map { "\($0.title) \(Format.percent(r.usage[$0])) \($0.usageLabel)" }.joined(separator: " · "))
            print("CPU total: \(Format.percent(r.cpuTotal))")
            if let m = r.memory {
                print("RAM: \(Format.bytes(m.used)) de \(Format.bytes(m.total)) · swap \(Format.bytes(m.swapUsed)) · presión \(m.pressureTitle)")
            }
            if let b = r.battery {
                print("Batería: \(b.percent) % · salud \(Format.percent(b.health)) (\(b.capacity)/\(b.designCapacity) mAh) · \(b.cycles)/\(b.designCycles) ciclos · restante \(b.minutesRemaining.map { Format.duration(minutes: $0) } ?? "—")")
            }
            print("Red: ↓ \(Format.rate(r.network?.download)) ↑ \(Format.rate(r.network?.upload))")
            let appReader = AppActivityReader()
            _ = appReader.sample()
            Thread.sleep(forTimeInterval: 1)
            let start = Date()
            let apps = appReader.sample()
            print("Apps (\(Int(Date().timeIntervalSince(start) * 1000)) ms): " + apps.prefix(5).map { "\($0.name) \(Format.percent($0.cpu)) \(Format.bytes($0.memory))" }.joined(separator: " · "))
            exit(0)
        }
        _monitor = State(initialValue: SystemMonitor())

        let clipboard = ClipboardPicker(history: ClipboardHistory())
        let saved = AppSettings.shared
        clipboard.configure(enabled: saved.clipboardEnabled, shortcut: saved.clipboardShortcut)
        ShowDesktop.configure(enabled: saved.desktopShortcutEnabled, shortcut: saved.desktopShortcut)
        let reminders = RemindersStore()
        _reminders = State(initialValue: reminders)
        DispatchQueue.main.async { DesktopWidget.setVisible(saved.tasksWidget, store: reminders) }
        let quickTask = QuickTask(store: reminders)
        quickTask.configure(enabled: saved.quickTaskEnabled, shortcut: saved.quickTaskShortcut)
        _quickTask = State(initialValue: quickTask)
        _clipboard = State(initialValue: clipboard)
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView(monitor: monitor, clipboard: clipboard, mixer: mixer, reminders: reminders, quickTask: quickTask, settings: settings)
        } label: {
            // "6.2W · 48°". Solo se redibuja cuando cambia `menuBarText`.
            Text(monitor.menuBarText)
                .monospacedDigit()
                .task { settings.applyAppearance() }
        }
        .menuBarExtraStyle(.window)
    }
}
