import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI

/// Atajos disponibles para anotar una tarea rápida.
enum TaskShortcut: String, CaseIterable, Identifiable {
    case controlOptionR, controlOptionCommandR, controlOptionT

    var id: String { rawValue }

    var title: String {
        switch self {
        case .controlOptionR: "⌃⌥R"
        case .controlOptionCommandR: "⌃⌥⌘R"
        case .controlOptionT: "⌃⌥T"
        }
    }

    var keyCode: Int { self == .controlOptionT ? kVK_ANSI_T : kVK_ANSI_R }
    var modifiers: Int { self == .controlOptionCommandR ? controlKey | optionKey | cmdKey : controlKey | optionKey }
}

/// Campo flotante para anotar una tarea desde cualquier app (⌃⌥R).
@MainActor
@Observable
final class QuickTask {
    let composer = TaskComposerModel()
    private(set) var openCount = 0
    let store: RemindersStore
    @ObservationIgnored private var panel: FloatingPanel?

    init(store: RemindersStore) {
        self.store = store
    }

    func configure(enabled: Bool, shortcut: TaskShortcut) {
        if enabled {
            GlobalHotKey.register(.quickTask, keyCode: shortcut.keyCode, modifiers: shortcut.modifiers) { [weak self] in self?.show() }
        } else {
            GlobalHotKey.unregister(.quickTask)
        }
    }

    func show() {
        composer.reset()
        openCount += 1
        let panel = self.panel ?? makePanel()
        let mouse = NSEvent.mouseLocation
        if let frame = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.midY + frame.height * 0.15))
        }
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { panel.invalidateShadow() }
    }

    func close() {
        panel?.orderOut(nil)
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if composer.submit(to: store) { close() }
        case kVK_Escape: close()
        default: return false
        }
        return true
    }

    private func makePanel() -> FloatingPanel {
        let host = NSHostingController(rootView: QuickTaskView(quick: self))
        host.sizingOptions = [.preferredContentSize] // crece si se abre la fecha
        let panel = FloatingPanel(size: NSSize(width: 480, height: 140),
                                  onKey: { [weak self] in self?.handleKey($0) ?? false },
                                  onResignKey: { [weak self] in self?.close() })
        panel.contentViewController = host
        self.panel = panel
        return panel
    }
}

private struct QuickTaskView: View {
    let quick: QuickTask

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TaskComposer(model: quick.composer, store: quick.store,
                         placeholder: "Nueva tarea… (ej.: Gym todos los lunes a las 19 #Personal)",
                         large: true, focusTrigger: quick.openCount)
            Text(quick.store.access == .granted
                 ? "↩ agregar · esc cancelar · escribí la fecha y la repetición (\"al día\", \"cada lunes\"), #lista y ! !! !!! para la prioridad"
                 : "Primero conectá Recordatorios desde la pestaña Tareas de MacUtils.")
                .font(.caption2)
                .foregroundStyle(quick.store.access == .granted ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Theme.hot))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(width: 480, alignment: .leading)
        .background(Theme.backdrop, in: .rect(cornerRadius: 24))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .tint(Theme.gold)
    }
}
