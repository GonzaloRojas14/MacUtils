import SwiftUI

/// Lista de tareas con el campo para agregar (pestaña Tareas).
struct RemindersView: View {
    let store: RemindersStore
    @State private var composer = TaskComposerModel()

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
            TaskComposer(model: composer, store: store)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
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
                .frame(maxHeight: 360)
            }
        }
    }
}

struct TaskRow: View {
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
                HStack(spacing: 4) {
                    if let marks = [9: "!", 5: "!!", 1: "!!!"][task.priority] {
                        Text(marks).font(.callout.weight(.bold)).foregroundStyle(Theme.hot)
                    }
                    Text(task.title)
                        .font(.callout)
                        .strikethrough(checked)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if task.due != nil || task.repeats != nil {
                    HStack(spacing: 6) {
                        if let due = task.due {
                            Text(Self.format(due, hasTime: task.hasTime))
                                .foregroundStyle(due < .now && !Calendar.current.isDateInToday(due) || (task.hasTime && due < .now) ? Theme.hot : .secondary)
                        }
                        if let repeats = task.repeats {
                            Label(repeats.title, systemImage: "repeat").foregroundStyle(.secondary)
                        }
                    }
                    .font(.caption2)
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
