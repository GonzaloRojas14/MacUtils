import Observation
import SwiftUI

/// Estado del campo de tarea: lo escrito más lo elegido con los botones
/// (lo elegido gana sobre lo que se entendió del texto).
@MainActor
@Observable
final class TaskComposerModel {
    var text = ""
    var dueOverride: (date: Date?, hasTime: Bool)?
    /// `.some(nil)` = "No se repite" elegido a mano.
    var repeatOverride: Repeat??
    var listOverride: String?
    var priorityOverride: Int?
    var pickingDate = false
    var pickedDate = TaskComposerModel.nextHour() {
        didSet { dueOverride = (pickedDate, true) }
    }

    var draft: TaskDraft {
        var draft = TaskParser.parse(text)
        if let dueOverride {
            draft.due = dueOverride.date
            draft.hasTime = dueOverride.hasTime
        }
        if let repeatOverride {
            draft.repeats = repeatOverride
            if repeatOverride != nil, draft.due == nil { draft.due = Calendar.current.startOfDay(for: .now) }
        }
        if let listOverride { draft.listName = listOverride }
        if let priorityOverride { draft.priority = priorityOverride }
        return draft
    }

    /// Guarda y limpia. Devuelve false si no había nada para guardar.
    @discardableResult
    func submit(to store: RemindersStore) -> Bool {
        let draft = self.draft
        guard !draft.title.isEmpty, store.access == .granted else { return false }
        store.add(draft)
        reset()
        return true
    }

    func reset() {
        text = ""
        dueOverride = nil
        repeatOverride = nil
        listOverride = nil
        priorityOverride = nil
        pickingDate = false
    }

    static func nextHour() -> Date {
        let calendar = Calendar.current
        let next = calendar.date(byAdding: .hour, value: 1, to: .now) ?? .now
        return calendar.date(bySettingHour: calendar.component(.hour, from: next), minute: 0, second: 0, of: next) ?? next
    }
}

/// Campo de tarea con botones 📅 🔁 📋 ❗. Se usa en el panel de ⌃⌥R y en la
/// pestaña Tareas.
struct TaskComposer: View {
    @Bindable var model: TaskComposerModel
    let store: RemindersStore
    var placeholder = "Nueva tarea"
    var large = false
    /// Cambiarlo vuelve a enfocar el campo (al abrir el panel).
    var focusTrigger = 0
    @FocusState private var focused: Bool

    var body: some View {
        let draft = model.draft
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").foregroundStyle(Theme.gold)
                TextField(placeholder, text: $model.text)
                    .textFieldStyle(.plain)
                    .font(large ? .title3 : .body)
                    .focused($focused)
                    .onSubmit { model.submit(to: store) }
            }
            FlowLayout(spacing: 6) {
                dateChip(draft)
                repeatChip(draft)
                listChip(draft)
                priorityChip(draft)
            }
            if model.pickingDate {
                DatePicker("Fecha y hora", selection: $model.pickedDate)
                    .datePickerStyle(.stepperField) // sin ventana emergente: no cierra el panel
                    .font(.caption)
            }
        }
        .task(id: focusTrigger) { focused = true }
    }

    private func dateChip(_ draft: TaskDraft) -> some View {
        Chip(symbol: "calendar", text: draft.due.map { TaskRow.format($0, hasTime: draft.hasTime) } ?? "Sin fecha",
             active: draft.due != nil) {
            Button("Hoy") { set(day: 0) }
            Button("Mañana") { set(day: 1) }
            Button("En una semana") { set(day: 7) }
            Button("Elegir fecha y hora…") {
                model.pickingDate = true
                model.dueOverride = (model.pickedDate, true)
            }
            Divider()
            Button("Sin fecha") {
                model.pickingDate = false
                model.dueOverride = (nil, false)
            }
        }
    }

    private func repeatChip(_ draft: TaskDraft) -> some View {
        Chip(symbol: "repeat", text: draft.repeats?.title ?? "No se repite", active: draft.repeats != nil) {
            ForEach(Repeat.menu, id: \.self) { option in
                Button(option.title) { model.repeatOverride = .some(option) }
            }
            Divider()
            Button("No se repite") { model.repeatOverride = .some(nil) }
        }
    }

    private func listChip(_ draft: TaskDraft) -> some View {
        let current = draft.listName ?? store.lists.first { $0.id == store.defaultListID }?.title ?? "Lista predeterminada"
        return Chip(symbol: "list.bullet", text: current, active: draft.listName != nil) {
            ForEach(store.lists) { list in
                Button(list.title) { model.listOverride = list.title }
            }
            Divider()
            Text("Escribí #Nombre para crear una lista")
        }
    }

    private func priorityChip(_ draft: TaskDraft) -> some View {
        let names = [0: "Sin prioridad", 9: "Baja", 5: "Media", 1: "Alta"]
        return Chip(symbol: "exclamationmark", text: names[draft.priority] ?? "Sin prioridad", active: draft.priority != 0) {
            ForEach([1, 5, 9, 0], id: \.self) { value in
                Button(names[value]!) { model.priorityOverride = value }
            }
        }
    }

    private func set(day offset: Int) {
        model.pickingDate = false
        let day = Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: .now))
        model.dueOverride = (day, false)
    }
}

/// Botón con menú en forma de cápsula de vidrio; dorado si tiene un valor.
private struct Chip<Content: View>: View {
    let symbol: String
    let text: String
    let active: Bool
    @ViewBuilder var content: Content

    var body: some View {
        Menu {
            content
        } label: {
            Label(text, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(active ? Theme.gold : .secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .glassEffect(active ? .regular.tint(Theme.gold.opacity(0.18)) : .regular, in: .capsule)
    }
}

/// Pone las vistas en fila y pasa a la línea siguiente cuando no entran
/// (como el texto), así ningún botón queda cortado.
private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if let last = rows.indices.last, rows[last].width + spacing + size.width <= width {
                rows[last].items.append(index)
                rows[last].width += spacing + size.width
                rows[last].height = max(rows[last].height, size.height)
            } else {
                rows.append(([index], size.width, size.height))
            }
        }
        return rows
    }
}
