import EventKit
import Foundation

/// Cada cuánto se repite una tarea.
enum Repeat: Hashable {
    case daily, weekdays, weekly, monthly, yearly
    case everyDays(Int), everyWeeks(Int)
    /// Un día de la semana: 1 = domingo … 7 = sábado (como `Calendar`).
    case weeklyOn(Int)

    /// Las opciones del menú 🔁.
    static let menu: [Repeat] = [.daily, .weekdays, .weekly, .monthly, .yearly]

    static let weekdayNames = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]

    var title: String {
        switch self {
        case .daily: "Todos los días"
        case .weekdays: "Días hábiles"
        case .weekly: "Cada semana"
        case .monthly: "Cada mes"
        case .yearly: "Cada año"
        case .everyDays(let n): "Cada \(n) días"
        case .everyWeeks(let n): "Cada \(n) semanas"
        case .weeklyOn(let day): "Cada \(Self.weekdayNames[day - 1])"
        }
    }

    var rule: EKRecurrenceRule {
        func days(_ numbers: [Int]) -> [EKRecurrenceDayOfWeek] {
            numbers.compactMap { EKWeekday(rawValue: $0).map(EKRecurrenceDayOfWeek.init) }
        }
        func make(_ frequency: EKRecurrenceFrequency, _ interval: Int = 1, on weekdays: [Int]? = nil) -> EKRecurrenceRule {
            EKRecurrenceRule(recurrenceWith: frequency, interval: interval, daysOfTheWeek: weekdays.map(days),
                             daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil,
                             daysOfTheYear: nil, setPositions: nil, end: nil)
        }
        switch self {
        case .daily: return make(.daily)
        case .weekdays: return make(.weekly, on: [2, 3, 4, 5, 6])
        case .weekly: return make(.weekly)
        case .monthly: return make(.monthly)
        case .yearly: return make(.yearly)
        case .everyDays(let n): return make(.daily, n)
        case .everyWeeks(let n): return make(.weekly, n)
        case .weeklyOn(let day): return make(.weekly, on: [day])
        }
    }

    /// Para mostrar la repetición de una tarea que ya existe.
    init?(rule: EKRecurrenceRule) {
        let days = rule.daysOfTheWeek?.map(\.dayOfTheWeek.rawValue) ?? []
        switch (rule.frequency, rule.interval) {
        case (.daily, 1): self = .daily
        case (.daily, let n): self = .everyDays(n)
        case (.weekly, 1) where days == [2, 3, 4, 5, 6]: self = .weekdays
        case (.weekly, 1) where days.count == 1: self = .weeklyOn(days[0])
        case (.weekly, 1): self = .weekly
        case (.weekly, let n): self = .everyWeeks(n)
        case (.monthly, _): self = .monthly
        case (.yearly, _): self = .yearly
        default: return nil
        }
    }
}

/// Lo que se va a guardar: lo que se entendió del texto, más lo que se eligió
/// con los botones.
struct TaskDraft: Equatable {
    var title: String
    var due: Date?
    var hasTime = false
    var repeats: Repeat?
    /// Nombre de la lista (#Facultad). Si no existe, se crea.
    var listName: String?
    /// Prioridad de EventKit: 0 ninguna, 9 baja, 5 media, 1 alta.
    var priority = 0
}

/// Entiende una tarea escrita en español:
/// "Gym todos los lunes a las 19 #Personal !!" → "Gym", cada lunes 19:00,
/// lista Personal, prioridad media.
enum TaskParser {
    private static let day = #"d[ií]as?"#
    private static let weekday = #"(lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bados?|domingos?)"#

    /// Del más específico al más general: gana el primero que aparezca.
    private static let repeatPatterns: [(String, @Sendable (String) -> Repeat?)] = [
        (#"\bcada\s+(\d+)\s+\#(day)\b"#, { Int($0).map(Repeat.everyDays) }),
        (#"\bcada\s+(\d+)\s+semanas\b"#, { Int($0).map(Repeat.everyWeeks) }),
        (#"\b(?:todos\s+los|cada|los)\s+\#(weekday)\b"#, weekdayNumber),
        (#"\b(de\s+lunes\s+a\s+viernes|\#(day)\s+h[aá]biles|\#(day)\s+de\s+semana|entre\s+semana)\b"#, { _ in .weekdays }),
        (#"\b(todos\s+los\s+\#(day)|cada\s+\#(day)|diariamente|diario|al\s+\#(day)|por\s+\#(day))\b"#, { _ in .daily }),
        (#"\b(todas\s+las\s+semanas|cada\s+semana|semanalmente|semanal|por\s+semana|a\s+la\s+semana)\b"#, { _ in .weekly }),
        (#"\b(todos\s+los\s+meses|cada\s+mes|mensualmente|mensual|por\s+mes|al\s+mes)\b"#, { _ in .monthly }),
        (#"\b(todos\s+los\s+a[ñn]os|cada\s+a[ñn]o|anualmente|anual|por\s+a[ñn]o|al\s+a[ñn]o)\b"#, { _ in .yearly }),
    ]

    static func parse(_ input: String, now: Date = .now) -> TaskDraft {
        var text = input
        var draft = TaskDraft(title: "")

        if let marks = take(#"(?<!\S)(!{1,3})(?!\S)"#, from: &text) {
            draft.priority = [1: 9, 2: 5, 3: 1][marks.count] ?? 0
        }
        draft.listName = take(#"#([\p{L}\p{N}_-]+)"#, from: &text)
        for (pattern, make) in repeatPatterns {
            if let captured = take(pattern, from: &text) {
                draft.repeats = make(captured)
                break
            }
        }

        let date = detectDate(in: &text)
        draft.due = date?.date
        draft.hasTime = date?.hasTime ?? false

        // "cada lunes" sin fecha → el próximo lunes (a la hora dicha, si hay).
        if case .weeklyOn(let weekday) = draft.repeats {
            draft.due = nextDate(weekday: weekday, time: draft.hasTime ? draft.due : nil, after: now)
        } else if draft.repeats != nil, draft.due == nil {
            draft.due = Calendar.current.startOfDay(for: now) // una tarea que se repite necesita fecha
        }

        draft.title = cleanTitle(text)
        return draft
    }

    // MARK: - Ayudas

    /// Busca el patrón, lo saca del texto y devuelve el primer grupo (o todo).
    private static func take(_ pattern: String, from text: inout String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let whole = Range(match.range, in: text) else { return nil }
        let group = match.numberOfRanges > 1 ? Range(match.range(at: 1), in: text) : nil
        let captured = String(text[group ?? whole])
        text.replaceSubrange(whole, with: " ")
        return captured
    }

    private static func weekdayNumber(_ name: String) -> Repeat? {
        let normalized = name.lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "es"))
            .replacingOccurrences(of: #"s$"#, with: "", options: .regularExpression)
        let names = Repeat.weekdayNames.map { $0.folding(options: .diacriticInsensitive, locale: Locale(identifier: "es")) }
        // "lunes" termina en s: no se le saca.
        let index = names.firstIndex(of: normalized) ?? names.firstIndex(of: normalized + "s")
        return index.map { .weeklyOn($0 + 1) }
    }

    /// Fecha con `NSDataDetector` (entiende español). Si solo se dijo el día,
    /// el detector inventa las 12:00: eso es "todo el día", sin aviso.
    private static func detectDate(in text: inout String) -> (date: Date, hasTime: Bool)? {
        let ns = text as NSString
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        // "Estudiar (1 - 2 hs)", "Leer 20 min": eso es duración, no fecha. Se
        // ignora lo que esté entre paréntesis o vaya seguido de h/hs/horas/min.
        let match = detector.matches(in: text, range: NSRange(location: 0, length: ns.length)).first { match in
            let before = ns.substring(to: match.range.location)
            let after = ns.substring(from: match.range.location + match.range.length)
            let insideParentheses = before.filter { $0 == "(" }.count > before.filter { $0 == ")" }.count
            let isDuration = after.range(of: #"^\s*(h|hs|hrs|horas?|min|minutos?)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
            return !insideParentheses && !isDuration
        }
        guard let match, let date = match.date else { return nil }
        let matched = ns.substring(with: match.range)
        let before = ns.substring(to: match.range.location)
        let hasTime = matched.contains(":") || before.hasSuffix("a las ") || before.hasSuffix("a la ")
            || matched.range(of: #"\ba las?\b"#, options: .regularExpression) != nil
            || matched.allSatisfy(\.isNumber)
        text = ns.replacingCharacters(in: match.range, with: " ")
        return (date, hasTime)
    }

    private static func nextDate(weekday: Int, time: Date?, after now: Date) -> Date? {
        let calendar = Calendar.current
        var components = DateComponents(weekday: weekday)
        if let time {
            components.hour = calendar.component(.hour, from: time)
            components.minute = calendar.component(.minute, from: time)
        } else {
            components.hour = 0
        }
        return calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime)
    }

    /// Junta espacios y saca conectores y separadores colgados:
    /// "llamar a mamá a las" → "llamar a mamá", "Estudiar (1 - 2 hs) |" → "Estudiar (1 - 2 hs)".
    private static func cleanTitle(_ text: String) -> String {
        var title = text.split(separator: " ").joined(separator: " ")
        var trimmed = true
        while trimmed {
            trimmed = false
            if let last = title.last, "|-–—,;:/·".contains(last) {
                title = String(title.dropLast()).trimmingCharacters(in: .whitespaces)
                trimmed = true
                continue
            }
            for connector in ["a las", "a la", "para el", "hasta el", "el", "para", "a"] where title.lowercased().hasSuffix(" " + connector) {
                title = String(title.dropLast(connector.count + 1))
                trimmed = true
                break
            }
        }
        return title
    }
}
