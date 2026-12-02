import SwiftUI

/// Lista de tareas con campo para agregar. La usan la pestaña Tareas y el
/// widget del escritorio.
struct RemindersView: View {
    let store: RemindersStore
    var maxListHeight: CGFloat = 360

    @State private var newTitle = ""
    @State private var due = Self.nextHour()
    @State private var withDate = false

    var body: some View {
        switch store.access {
        case .granted: content
        case .denied:
            Text("MacUtils no tiene permiso para ver tus Recordatorios. Activalo en Ajustes del Sistema → Privacidad y seguridad → Recordatorios.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        case .unknown:
            VStack(alignment: .leading, spacing: 8) {
                Text("Tus tareas viven en Recordatorios de Apple: se sincronizan con el iPhone y macOS te avisa a la hora.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Conectar con Recordatorios") { store.requestAccess() }
                    .buttonStyle(.glassProminent)
            }
        }
    }

    private var content: some View {
        VStack(spacing: 10) {
            addRow
            if store.tasks.isEmpty {
                Text("No hay tareas pendientes 🎉")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(store.tasks) { task in
                            TaskRow(task: task) { withAnimation(.smooth) { store.complete(task) } }
                        }
                    }
                }
                .scrollIndicators(.never)
                .frame(maxHeight: maxListHeight)
            }
        }
    }

    private var addRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").foregroundStyle(Theme.gold)
                TextField("Nueva tarea", text: $newTitle)
                    .textFieldStyle(.plain)
                    .onSubmit(add)
                Button {
                    withAnimation(.smooth) { withDate.toggle() }
                } label: {
                    Image(systemName: withDate ? "bell.fill" : "bell")
                        .foregroundStyle(withDate ? Theme.gold : .secondary)
                }
                .buttonStyle(.plain)
                .help("Fecha y hora de aviso")
            }
            if withDate {
                DatePicker("Avisar", selection: $due, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)
                    .font(.caption)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }

    private func add() {
        store.add(newTitle, due: withDate ? due : nil, hasTime: withDate)
        newTitle = ""
        withDate = false
        due = Self.nextHour()
    }

    private static func nextHour() -> Date {
        let calendar = Calendar.current
        let next = calendar.date(byAdding: .hour, value: 1, to: .now) ?? .now
        return calendar.date(bySettingHour: calendar.component(.hour, from: next), minute: 0, second: 0, of: next) ?? next
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let complete: () -> Void
    @State private var checked = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button {
                checked = true
                complete()
            } label: {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(checked ? Theme.gold : task.listColor)
            }
            .buttonStyle(.plain)
            .help("Marcar como hecha")
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.callout)
                    .strikethrough(checked)
                    .fixedSize(horizontal: false, vertical: true)
                if let due = task.due {
                    Text(Self.format(due, hasTime: task.hasTime))
                        .font(.caption2)
                        .foregroundStyle(due < .now ? Theme.hot : .secondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// "Hoy 18:00", "Mañana", "vie 5 dic 9:30"…
    static func format(_ date: Date, hasTime: Bool) -> String {
        let calendar = Calendar.current
        let time = hasTime ? " " + date.formatted(date: .omitted, time: .shortened) : ""
        if calendar.isDateInToday(date) { return "Hoy" + time }
        if calendar.isDateInTomorrow(date) { return "Mañana" + time }
        if calendar.isDateInYesterday(date) { return "Ayer" + time }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + time
    }
}
