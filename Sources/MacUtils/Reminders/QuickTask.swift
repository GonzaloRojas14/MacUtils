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

/// Saca la fecha del texto: "Entregar TP mañana a las 9" → título "Entregar TP",
/// mañana 9:00 con aviso. Usa `NSDataDetector`, que entiende español.
enum QuickTaskParser {
    struct Result: Equatable {
        var title: String
        var due: Date?
        var hasTime: Bool
    }

    static func parse(_ text: String) -> Result {
        let ns = text as NSString
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
              let match = detector.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              let date = match.date else {
            return Result(title: text.trimmingCharacters(in: .whitespaces), due: nil, hasTime: false)
        }
        let matched = ns.substring(with: match.range)
        let before = ns.substring(to: match.range.location)
        // Si solo dijiste el día ("mañana", "el lunes"), macOS inventa las 12:00:
        // eso es una tarea de todo el día, sin aviso a una hora.
        let hasTime = matched.contains(":") || before.hasSuffix("a las ") || before.hasSuffix("a la ")
            || matched.range(of: #"\ba las?\b"#, options: .regularExpression) != nil
            || matched.allSatisfy(\.isNumber)
        var title = ns.replacingCharacters(in: match.range, with: " ")
            .split(separator: " ").joined(separator: " ")
        // "llamar a mamá a las" → "llamar a mamá"
        for connector in ["a las", "a la", "para el", "hasta el", "el", "para"] where title.hasSuffix(" " + connector) {
            title = String(title.dropLast(connector.count + 1))
            break
        }
        return Result(title: title, due: date, hasTime: hasTime)
    }
}

/// Campo flotante para anotar una tarea desde cualquier app (⌃⌥R).
@MainActor
@Observable
final class QuickTask {
    var text = ""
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
        text = ""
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

    private func submit() {
        let parsed = QuickTaskParser.parse(text)
        store.add(parsed.title, due: parsed.due, hasTime: parsed.hasTime)
        close()
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter: submit()
        case kVK_Escape: close()
        default: return false
        }
        return true
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel(size: NSSize(width: 460, height: 112),
                                  onKey: { [weak self] in self?.handleKey($0) ?? false },
                                  onResignKey: { [weak self] in self?.close() })
        panel.contentView = NSHostingView(rootView: QuickTaskView(quick: self))
        self.panel = panel
        return panel
    }
}

private struct QuickTaskView: View {
    @Bindable var quick: QuickTask
    @FocusState private var focused: Bool

    var body: some View {
        let parsed = QuickTaskParser.parse(quick.text)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "checklist").foregroundStyle(Theme.gold)
                TextField("Nueva tarea… (ej.: Entregar TP mañana a las 9)", text: $quick.text)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($focused)
            }
            Group {
                if quick.store.access != .granted {
                    Text("Primero conectá Recordatorios desde la pestaña Tareas de MacUtils.")
                        .foregroundStyle(Theme.hot)
                } else if let due = parsed.due {
                    Label("\(due.formatted(date: .abbreviated, time: parsed.hasTime ? .shortened : .omitted))\(parsed.hasTime ? " · con aviso" : " · todo el día")",
                          systemImage: "bell")
                        .foregroundStyle(Theme.gold)
                } else {
                    Text("↩ agregar · esc cancelar · podés escribir la fecha: \"el viernes 18:30\"")
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.caption)
        }
        .padding(18)
        .frame(width: 460, height: 112, alignment: .leading)
        .background(Theme.backdrop, in: .rect(cornerRadius: 24))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .tint(Theme.gold)
        .task(id: quick.openCount) { focused = true }
    }
}
