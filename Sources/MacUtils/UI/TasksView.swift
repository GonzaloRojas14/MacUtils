import SwiftUI

/// Pestaña Tareas: Recordatorios de Apple con elección de listas.
struct TasksView: View {
    @Bindable var store: RemindersStore

    var body: some View {
        GlassCard(title: "Tareas · \(store.tasks.count)", symbol: "checklist") {
            if store.access == .granted, !store.lists.isEmpty {
                ListPicker(store: store)
            }
            RemindersView(store: store)
        }
    }
}

/// Menú para elegir qué listas se ven y en cuál se agregan las tareas nuevas.
struct ListPicker: View {
    @Bindable var store: RemindersStore

    var body: some View {
        Menu {
            Section("Mostrar") {
                Button(store.visibleListIDs.isEmpty ? "✓ Todas" : "Todas") { store.visibleListIDs = [] }
                ForEach(store.lists) { list in
                    Button((store.visibleListIDs.contains(list.id) ? "✓ " : "") + list.title) { toggle(list.id) }
                }
            }
            Section("Agregar nuevas en") {
                ForEach(store.lists) { list in
                    Button((store.defaultListID == list.id ? "✓ " : "") + list.title) { store.defaultListID = list.id }
                }
            }
        } label: {
            Label(title, systemImage: "list.bullet")
                .font(.caption)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private var title: String {
        let names = store.lists.filter { store.visibleListIDs.contains($0.id) }.map(\.title)
        return names.isEmpty ? "Todas las listas" : names.joined(separator: ", ")
    }

    private func toggle(_ id: String) {
        if store.visibleListIDs.contains(id) {
            store.visibleListIDs.remove(id)
        } else {
            store.visibleListIDs.insert(id)
        }
    }
}
