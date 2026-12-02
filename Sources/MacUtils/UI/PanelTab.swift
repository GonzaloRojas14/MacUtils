import SwiftUI

/// Pestañas del popup. El monitor usa la pestaña visible para leer solo lo
/// que se está mirando.
enum PanelTab: String, CaseIterable, Identifiable {
    case monitor, apps, sound, tasks, cleaner, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monitor: "Monitor"
        case .apps: "Apps"
        case .sound: "Sonido"
        case .tasks: "Tareas"
        case .cleaner: "Limpieza"
        case .settings: "Ajustes"
        }
    }

    var symbol: String {
        switch self {
        case .monitor: "gauge.with.dots.needle.67percent"
        case .apps: "square.grid.2x2"
        case .sound: "speaker.wave.2"
        case .tasks: "checklist"
        case .cleaner: "sparkles.rectangle.stack"
        case .settings: "gearshape"
        }
    }
}

/// Barra de pestañas de vidrio: la elegida lleva tinte dorado.
struct TabBar: View {
    @Binding var selection: PanelTab

    var body: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(PanelTab.allCases) { tab in
                    Button {
                        withAnimation(.smooth) { selection = tab }
                    } label: {
                        Label(tab.title, systemImage: tab.symbol)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 14, weight: .medium))
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .help(tab.title)
                    .glassEffect(tab == selection ? .regular.tint(Theme.gold.opacity(0.35)).interactive()
                                                  : .regular.interactive(),
                                 in: .capsule)
                }
            }
        }
    }
}
