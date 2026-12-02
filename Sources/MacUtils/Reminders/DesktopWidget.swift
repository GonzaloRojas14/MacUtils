import AppKit
import SwiftUI

/// Widget de tareas sobre el escritorio: un panel de vidrio en el nivel de los
/// íconos del escritorio (+1), así queda detrás de todas las ventanas, como un
/// widget de macOS. Está en todos los escritorios, se arrastra desde el fondo
/// y recuerda dónde lo dejaste.
///
/// No es un widget de WidgetKit a propósito: eso obligaría a pasar el proyecto
/// a Xcode, con una extensión aparte y App Groups.
@MainActor
enum DesktopWidget {
    private static var panel: NSPanel?

    static func setVisible(_ visible: Bool, store: RemindersStore) {
        if visible {
            show(store)
        } else {
            panel?.orderOut(nil)
            panel = nil
        }
    }

    private static func show(_ store: RemindersStore) {
        guard panel == nil else { return }
        let host = NSHostingController(rootView: WidgetView(store: store))
        host.sizingOptions = [.preferredContentSize] // el panel crece con las tareas
        let panel = WidgetPanel(contentViewController: host)
        panel.styleMask = [.borderless, .nonactivatingPanel, .fullSizeContentView]
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.setContentSize(host.view.fittingSize) // tamaño real antes de ubicarlo
        // Donde lo dejaste; si no hay posición guardada o quedó fuera de las
        // pantallas (por ejemplo, desconectaste un monitor), arriba a la derecha.
        let restored = panel.setFrameUsingName("MacUtilsTasksWidget")
        let visible = NSScreen.screens.contains { $0.visibleFrame.contains(panel.frame) }
        if !restored || !visible, let screen = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 24,
                                         y: screen.maxY - panel.frame.height - 24))
        }
        panel.setFrameAutosaveName("MacUtilsTasksWidget")
        panel.orderFront(nil)
        self.panel = panel
    }
}

/// Puede recibir el teclado (para escribir una tarea) sin activar la app.
private final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private struct WidgetView: View {
    let store: RemindersStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "checklist").foregroundStyle(Theme.gold)
                Text("Tareas").font(.headline)
                Spacer()
                if store.access == .granted {
                    Text("\(store.tasks.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            RemindersView(store: store, maxListHeight: 300)
        }
        .padding(16)
        .frame(width: 300)
        .background(Theme.backdrop, in: .rect(cornerRadius: 24))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .tint(Theme.gold)
    }
}
