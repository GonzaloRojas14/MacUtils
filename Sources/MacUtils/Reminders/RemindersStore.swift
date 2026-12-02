import AppKit
import EventKit
import Observation
import SwiftUI

/// Una tarea, como valor simple para la interfaz (el `EKReminder` real se
/// busca por id solo al modificarla).
struct TaskItem: Identifiable, Equatable {
    let id: String
    let title: String
    let due: Date?
    /// Si el aviso tiene hora (si no, es "todo el día").
    let hasTime: Bool
    let listID: String
    let listColor: Color
    var repeats: Repeat? = nil
    /// Prioridad de EventKit: 0 ninguna, 9 baja, 5 media, 1 alta.
    var priority = 0
}

/// Una lista de Recordatorios (Facultad, Personal, etc.).
struct TaskList: Identifiable, Equatable {
    let id: String
    let title: String
    let color: Color
}

/// Las tareas viven en los Recordatorios de Apple: se sincronizan con el iPhone
/// por iCloud, sirven con Siri y macOS manda las notificaciones.
///
/// Sin sondeo: se relee solo cuando macOS avisa que algo cambió
/// (`EKEventStoreChanged`), venga de acá, del iPhone o de Siri.
@MainActor
@Observable
final class RemindersStore {
    enum Access { case unknown, granted, denied }

    private(set) var access: Access = .unknown
    private(set) var lists: [TaskList] = []
    private(set) var tasks: [TaskItem] = []

    /// Listas que se muestran (vacío = todas). Se guarda entre sesiones.
    var visibleListIDs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "remindersVisibleLists") ?? []) {
        didSet {
            UserDefaults.standard.set(Array(visibleListIDs), forKey: "remindersVisibleLists")
            reload()
        }
    }

    /// Lista donde se agregan las tareas nuevas (nil = la predeterminada de Recordatorios).
    var defaultListID: String? = UserDefaults.standard.string(forKey: "remindersDefaultList") {
        didSet { UserDefaults.standard.set(defaultListID, forKey: "remindersDefaultList") }
    }

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observing = false

    init() {
        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess { start() }
    }

    /// Pide el permiso de Recordatorios (solo la primera vez muestra el aviso).
    func requestAccess() {
        Task {
            let granted = (try? await store.requestFullAccessToReminders()) ?? false
            if granted { start() } else { access = .denied }
        }
    }

    private func start() {
        access = .granted
        if !observing {
            observing = true
            NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reload() }
            }
        }
        reload()
    }

    func reload() {
        guard access == .granted else { return }
        let calendars = store.calendars(for: .reminder)
        lists = calendars.map { TaskList(id: $0.calendarIdentifier, title: $0.title, color: Color(nsColor: $0.color)) }
            .sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
        let shown = visibleListIDs.isEmpty ? calendars : calendars.filter { visibleListIDs.contains($0.calendarIdentifier) }
        guard !shown.isEmpty else { tasks = []; return }

        let colors = Dictionary(uniqueKeysWithValues: lists.map { ($0.id, $0.color) })
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: shown)
        // EventKit responde en su propio hilo: el bloque tiene que ser @Sendable
        // (si no, Swift lo asume del hilo principal y cierra la app al verificarlo).
        store.fetchReminders(matching: predicate) { @Sendable [weak self] reminders in
            // Se convierte a valores simples acá, en el hilo de EventKit.
            let items = (reminders ?? []).map { reminder in
                let components = reminder.dueDateComponents
                return TaskItem(id: reminder.calendarItemIdentifier,
                                title: reminder.title ?? "",
                                due: components.flatMap { Calendar.current.date(from: $0) },
                                hasTime: components?.hour != nil,
                                listID: reminder.calendar.calendarIdentifier,
                                listColor: colors[reminder.calendar.calendarIdentifier] ?? .gray,
                                repeats: reminder.recurrenceRules?.first.flatMap(Repeat.init(rule:)),
                                priority: reminder.priority)
            }
            .sorted(by: Self.order)
            Task { @MainActor in
                if self?.tasks != items { self?.tasks = items }
            }
        }
    }

    /// Primero las que tienen fecha (las más próximas o vencidas arriba),
    /// después las sin fecha, por título.
    nonisolated static func order(_ a: TaskItem, _ b: TaskItem) -> Bool {
        switch (a.due, b.due) {
        case let (x?, y?): return x < y
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return a.title.localizedCompare(b.title) == .orderedAscending
        }
    }

    /// Guarda la tarea. Con hora, macOS avisa a esa hora; sin hora, es "todo el
    /// día". Si la lista (#Facultad) no existe, la crea.
    func add(_ draft: TaskDraft) {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard access == .granted, !title.isEmpty else { return }
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = draft.listName.flatMap(list(named:))
            ?? defaultListID.flatMap { store.calendar(withIdentifier: $0) }
            ?? store.defaultCalendarForNewReminders()
        reminder.priority = draft.priority
        if let due = draft.due {
            let units: Set<Calendar.Component> = draft.hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
            reminder.dueDateComponents = Calendar.current.dateComponents(units, from: due)
            if draft.hasTime { reminder.addAlarm(EKAlarm(absoluteDate: due)) }
        }
        if let repeats = draft.repeats { reminder.addRecurrenceRule(repeats.rule) }
        try? store.save(reminder, commit: true)
    }

    /// La lista con ese nombre (sin importar mayúsculas), o una nueva.
    private func list(named name: String) -> EKCalendar? {
        let calendars = store.calendars(for: .reminder)
        if let existing = calendars.first(where: { $0.title.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
            return existing
        }
        guard let source = store.defaultCalendarForNewReminders()?.source else { return nil }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = name
        list.source = source
        return (try? store.saveCalendar(list, commit: true)) != nil ? list : nil
    }

    func complete(_ task: TaskItem) {
        guard let reminder = store.calendarItem(withIdentifier: task.id) as? EKReminder else { return }
        reminder.isCompleted = true
        try? store.save(reminder, commit: true)
    }
}
