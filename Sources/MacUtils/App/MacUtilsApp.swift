import AppKit
import SwiftUI

@main
struct MacUtilsApp: App {
    @State private var settings = AppSettings.shared
    @State private var monitor: SystemMonitor

    init() {
        // `MacUtils --dump`: imprime los sensores encontrados y una lectura, y sale.
        if CommandLine.arguments.contains("--dump") {
            print((try? SensorReader())?.dump() ?? "No se pudo abrir el SMC.")
            exit(0)
        }
        _monitor = State(initialValue: SystemMonitor())
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView(monitor: monitor, settings: settings)
        } label: {
            // "6.2W · 48°". Solo se redibuja cuando cambia `menuBarText`.
            Text(monitor.menuBarText)
                .monospacedDigit()
                .task { settings.applyAppearance() }
        }
        .menuBarExtraStyle(.window)
    }
}
