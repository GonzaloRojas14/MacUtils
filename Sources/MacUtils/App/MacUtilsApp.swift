import AppKit
import SwiftUI

@main
struct MacUtilsApp: App {
    @State private var settings = AppSettings.shared
    @State private var monitor: SystemMonitor
    @State private var clipboard: ClipboardPicker

    init() {
        // `MacUtils --dump`: imprime los sensores encontrados y una lectura, y sale.
        if CommandLine.arguments.contains("--dump") {
            print((try? SensorReader())?.dump() ?? "No se pudo abrir el SMC.")
            let usageReader = UsageReader()
            _ = usageReader.sample() // la CPU necesita dos lecturas para medir
            Thread.sleep(forTimeInterval: 1)
            let usage = usageReader.sample()
            print("Uso: " + SensorGroup.allCases.map { "\($0.title) \(Format.percent(usage[$0])) \($0.usageLabel)" }.joined(separator: " · "))
            exit(0)
        }
        _monitor = State(initialValue: SystemMonitor())

        let clipboard = ClipboardPicker(history: ClipboardHistory())
        let saved = AppSettings.shared
        clipboard.configure(enabled: saved.clipboardEnabled, shortcut: saved.clipboardShortcut)
        _clipboard = State(initialValue: clipboard)
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView(monitor: monitor, clipboard: clipboard, settings: settings)
        } label: {
            // "6.2W · 48°". Solo se redibuja cuando cambia `menuBarText`.
            Text(monitor.menuBarText)
                .monospacedDigit()
                .task { settings.applyAppearance() }
        }
        .menuBarExtraStyle(.window)
    }
}
