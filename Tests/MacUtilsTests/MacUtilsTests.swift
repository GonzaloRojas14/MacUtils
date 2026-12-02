import Foundation
import Testing
@testable import MacUtils

@Suite("Clasificación de sensores")
struct SensorCatalogTests {
    @Test(arguments: [
        ("Tp00", SensorGroup.cpuPerformance), ("Tp1E", .cpuPerformance),
        ("Te04", .cpuEfficiency), ("Tg0K", .gpu),
        ("TB0T", .battery), ("TB2T", .battery),
        ("TH0x", .ssd), ("TH0T", .ssd),
    ])
    func classifiesKnownKeys(key: String, group: SensorGroup) {
        #expect(SensorGroup.classify(key) == group)
    }

    @Test(arguments: ["PSTR", "Ts0P", "TAOL", "TBXT", "TB0", "Tp000", "", "tp00"])
    func ignoresOtherKeys(key: String) {
        #expect(SensorGroup.classify(key) == nil)
    }
}

@Suite("FourCC")
struct FourCCTests {
    @Test func roundTrip() {
        #expect(FourCC.encode("PSTR") == 0x5053_5452)
        #expect(FourCC.decode(0x5053_5452) == "PSTR")
        #expect(FourCC.decode(FourCC.encode("flt ")) == "flt ")
    }
}

@Suite("Lecturas y formato")
struct ReadingsTests {
    @Test func groupStats() throws {
        let stats = try #require(GroupStats([40, 42, 44]))
        #expect(stats.average == 42)
        #expect(stats.maximum == 44)
        #expect(stats.sensorCount == 3)
        #expect(GroupStats([]) == nil)
    }

    @Test func cpuAverageIsWeightedBySensorCount() {
        var readings = Readings()
        readings.groups[.cpuPerformance] = GroupStats(average: 50, maximum: 55, sensorCount: 3)
        readings.groups[.cpuEfficiency] = GroupStats(average: 30, maximum: 31, sensorCount: 1)
        #expect(readings.cpuAverage == 45)
        #expect(readings.cpuMaximum == 55)
    }

    @Test func menuBarText() {
        var readings = Readings()
        #expect(Format.menuBar(readings) == "— · —")
        readings.systemWatts = 6.24
        readings.groups[.cpuPerformance] = GroupStats(average: 47.6, maximum: 50, sensorCount: 1)
        #expect(Format.menuBar(readings) == "6.2W · 48°")
        readings.systemWatts = 123.4
        #expect(Format.watts(readings.systemWatts) == "123W")
    }

    @Test func cpuLoadFromTicks() {
        let before: [UsageReader.Ticks] = [(10, 100), (0, 100), (50, 100)]
        let now: [UsageReader.Ticks] = [(60, 200), (0, 200), (150, 200)]
        #expect(UsageReader.load(now, before, 0..<1) == 0.5)  // 50 de 100
        #expect(UsageReader.load(now, before, 1..<3) == 0.5)  // (0 + 100) de 200
        #expect(UsageReader.load(before, before, 0..<3) == nil) // sin tiempo transcurrido
        #expect(Format.percent(0.234) == "23 %")
        #expect(Format.percent(nil) == "—")
    }

    @Test func historyKeepsLastSixty() {
        var history = History()
        for i in 0..<(History.capacity + 5) {
            var readings = Readings()
            readings.systemWatts = Double(i)
            readings.cpuTotal = i.isMultiple(of: 2) ? 0.5 : nil // sin dato = no se agrega
            history.append(readings)
        }
        #expect(history.watts.count == History.capacity)
        #expect(history.watts.first == 5)
        #expect(history.temperature.isEmpty)
        #expect(history.cpu.count == 33)
    }

    @Test func batteryHealthAndFormats() {
        let battery = BatteryStats(percent: 54, capacity: 4404, designCapacity: 4629, cycles: 60,
                                   designCycles: 1000, charging: false, pluggedIn: false, minutesRemaining: 417)
        #expect(Format.percent(battery.health) == "95 %") // sin el dato de macOS: mAh / mAh
        var withMacOS = battery
        withMacOS.maximumCapacity = 98
        #expect(Format.percent(withMacOS.health) == "98 %") // con el dato de macOS, ese manda
        #expect(Format.duration(minutes: 417) == "6 h 57 min")
        #expect(Format.duration(minutes: 42) == "42 min")
        #expect(!Format.rate(0).contains("Zero"))
    }

    @Test func charging() {
        var readings = Readings()
        #expect(!readings.isCharging)
        readings.chargerWatts = 0.2
        #expect(!readings.isCharging)
        readings.chargerWatts = 30
        #expect(readings.isCharging)
    }
}

@Suite("Historial del portapapeles")
@MainActor
struct ClipboardHistoryTests {
    @Test func newestFirstWithoutDuplicates() {
        let history = ClipboardHistory()
        history.add(.init(text: "uno"))
        history.add(.init(text: "dos"))
        history.add(.init(text: "uno"))
        #expect(history.items.map(\.text) == ["uno", "dos"])
    }

    @Test func keepsOnlyTheLimit() {
        let history = ClipboardHistory()
        for i in 0..<(ClipboardHistory.limit + 10) { history.add(.init(text: "\(i)")) }
        #expect(history.items.count == ClipboardHistory.limit)
        #expect(history.items.first?.text == "\(ClipboardHistory.limit + 9)")
    }

    @Test func pinsGoFirstSurviveRestartAndDontDuplicate() throws {
        let defaults = try #require(UserDefaults(suiteName: "macutils-test-\(UUID().uuidString)"))
        let history = ClipboardHistory(defaults: defaults)
        history.add(.init(text: "dirección de casa"))
        history.add(.init(text: "otro"))
        history.togglePin(try #require(history.recent.first { $0.text == "dirección de casa" }))

        #expect(history.items.map(\.text) == ["dirección de casa", "otro"])
        #expect(history.items.first?.pinned == true)

        history.add(.init(text: "dirección de casa")) // copiarlo de nuevo no lo duplica
        #expect(history.items.count == 2)

        history.clear() // borra recientes, no fijados
        #expect(history.items.map(\.text) == ["dirección de casa"])

        let reopened = ClipboardHistory(defaults: defaults) // "reinicio"
        #expect(reopened.pinned.map(\.text) == ["dirección de casa"])
        #expect(reopened.recent.isEmpty)
    }

    @Test func imagesCannotBePinnedAndFilesHaveTitles() {
        let history = ClipboardHistory(defaults: UserDefaults(suiteName: "macutils-test-\(UUID().uuidString)")!)
        history.add(.init(imageData: Data([1, 2, 3])))
        history.togglePin(history.recent[0])
        #expect(history.pinned.isEmpty)

        let files = ClipboardHistory.Item(files: [URL(fileURLWithPath: "/tmp/a.pdf"), URL(fileURLWithPath: "/tmp/b.txt")])
        #expect(files.title == "a.pdf, b.txt")
        #expect(files.canPin)
    }

    @Test func searchFiltersText() {
        let picker = ClipboardPicker(history: ClipboardHistory())
        picker.history.add(.init(text: "Hola Mundo"))
        picker.history.add(.init(text: "chau"))
        picker.query = "mundo"
        #expect(picker.results.map(\.text) == ["Hola Mundo"])
    }
}

@Suite("Limpieza de disco")
struct DiskCleanerTests {
    /// Arma un "home" falso en una carpeta temporal.
    private func makeHome() throws -> URL {
        let home = FileManager.default.temporaryDirectory.appending(path: "macutils-test-\(UUID().uuidString)")
        let files = [
            "Library/Caches/com.spotify.client/data.bin",
            "Library/Caches/com.apple.Safari/data.bin",       // de Apple: no se toca
            "Library/Logs/app.log",
            "Downloads/Instalador.dmg",
            "Downloads/foto.jpg",                               // no es instalador
            "Desktop/Proyectos/web/node_modules/react/index.js",
            "Desktop/Proyectos/web/node_modules/a/node_modules/b.js", // anidado: no se cuenta aparte
            "Desktop/Proyectos/web/src/app.js",
        ]
        for file in files {
            let url = home.appending(path: file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: 10_000).write(to: url)
        }
        return home
    }

    @Test func findsOnlyWhatIsSafe() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        let found = Dictionary(uniqueKeysWithValues: DiskCleaner.scan(home: home).map { ($0.kind, $0) })

        #expect(found[.caches]?.items.map(\.url.lastPathComponent) == ["com.spotify.client"])
        #expect(found[.logs]?.items.count == 1)
        #expect(found[.installers]?.items.map(\.url.lastPathComponent) == ["Instalador.dmg"])
        #expect(found[.devDependencies]?.items.map(\.url.lastPathComponent) == ["node_modules"])
        #expect(found[.xcode] == nil)
        #expect((found[.devDependencies]?.bytes ?? 0) >= 20_000) // incluye el anidado
    }

    @Test func cleansOnlyTheChosenCategories() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        let caches = try #require(DiskCleaner.scan(home: home).first { $0.kind == .caches })

        let outcome = DiskCleaner.clean([caches])

        #expect(outcome.freed >= 10_000)
        #expect(outcome.failed.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: home.appending(path: "Library/Caches/com.spotify.client").path))
        #expect(FileManager.default.fileExists(atPath: home.appending(path: "Library/Caches/com.apple.Safari").path))
        #expect(FileManager.default.fileExists(atPath: home.appending(path: "Library/Logs/app.log").path))
        #expect(FileManager.default.fileExists(atPath: home.appending(path: "Desktop/Proyectos/web/src/app.js").path))
    }
}

extension DiskCleanerTests {
    @Test func reportsWhatCouldNotBeDeleted() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "macutils-test-\(UUID().uuidString)")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: home.appending(path: "Library/Caches").path)
            try? FileManager.default.removeItem(at: home)
        }
        let cache = home.appending(path: "Library/Caches/com.bloqueada/data.bin")
        try FileManager.default.createDirectory(at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: 10_000).write(to: cache)
        let caches = try #require(DiskCleaner.scan(home: home).first { $0.kind == .caches })
        // Sin permiso de escritura en la carpeta padre: no se puede borrar.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: home.appending(path: "Library/Caches").path)

        let outcome = DiskCleaner.clean([caches])

        #expect(outcome.freed == 0)
        #expect(outcome.failed == ["com.bloqueada"])
    }
}

@Suite("Volumen por app")
struct AudioTapModeTests {
    @Test func onlyCreatesATapWhenNeeded() {
        #expect(AppTap.gain(volume: 1, muted: false) == nil)       // 100 %: nada activo
        #expect(AppTap.gain(volume: 0.998, muted: false) == nil)
        #expect(AppTap.gain(volume: 0.5, muted: false) == 0.5)
        #expect(AppTap.gain(volume: 0, muted: false) == 0)         // 0 % = silencio
        #expect(AppTap.gain(volume: 0.7, muted: true) == 0)        // silenciar = volumen 0
        #expect(AppTap.gain(volume: 1, muted: true) == 0)          // aunque esté al 100 %
    }
}

@Suite("Tareas")
struct TasksTests {
    private func task(_ title: String, in hours: Double?) -> TaskItem {
        TaskItem(id: title, title: title, due: hours.map { Date.now.addingTimeInterval($0 * 3600) },
                 hasTime: true, listID: "l", listColor: .gray)
    }

    @Test func datedFirstThenUndatedByTitle() {
        let sorted = [task("b sin fecha", in: nil), task("mañana", in: 24), task("vencida", in: -2),
                      task("a sin fecha", in: nil), task("en una hora", in: 1)]
            .sorted(by: RemindersStore.order)
        #expect(sorted.map(\.title) == ["vencida", "en una hora", "mañana", "a sin fecha", "b sin fecha"])
    }
}

@Suite("Tareas escritas en español")
struct TaskParserTests {
    private let calendar = Calendar.current

    @Test(arguments: [
        ("Entregar TP mañana a las 9", "Entregar TP", 9),
        ("llamar a mamá a las 21", "llamar a mamá", 21),
        ("parcial el viernes 18:30", "parcial", 18),
        ("turno médico 10/12 a las 10:30", "turno médico", 10),
    ])
    func dateWithTime(text: String, title: String, hour: Int) throws {
        let draft = TaskParser.parse(text)
        #expect(draft.title == title)
        #expect(draft.hasTime)
        #expect(calendar.component(.hour, from: try #require(draft.due)) == hour)
        #expect(draft.repeats == nil)
    }

    @Test(arguments: [("pagar la luz mañana", "pagar la luz"), ("estudiar el 15/12", "estudiar"), ("reunión el lunes", "reunión")])
    func dayOnlyIsAllDay(text: String, title: String) {
        let draft = TaskParser.parse(text)
        #expect(draft.title == title)
        #expect(draft.due != nil)
        #expect(!draft.hasTime) // sin hora inventada: todo el día
    }

    @Test func studyOneHourADay() throws {
        let draft = TaskParser.parse("Estudiar una hora al día")
        #expect(draft.title == "Estudiar una hora")
        #expect(draft.repeats == .daily)
        #expect(calendar.isDateInToday(try #require(draft.due))) // se repite desde hoy
        #expect(!draft.hasTime)
    }

    @Test func gymEveryMondayWithListAndPriority() throws {
        let draft = TaskParser.parse("Gym todos los lunes a las 19 #Personal !!")
        #expect(draft.title == "Gym")
        #expect(draft.repeats == .weeklyOn(2))
        #expect(draft.listName == "Personal")
        #expect(draft.priority == 5)
        let due = try #require(draft.due)
        #expect(calendar.component(.weekday, from: due) == 2)
        #expect(calendar.component(.hour, from: due) == 19)
        #expect(draft.hasTime)
    }

    @Test(arguments: [
        ("Regar plantas cada 3 días", "Regar plantas", Repeat.everyDays(3)),
        ("Repasar de lunes a viernes #Facultad", "Repasar", .weekdays),
        ("Limpiar el cuarto cada semana", "Limpiar el cuarto", .weekly),
        ("Pagar alquiler todos los meses !!!", "Pagar alquiler", .monthly),
        ("Revisar el auto cada 2 semanas", "Revisar el auto", .everyWeeks(2)),
        ("Renovar dominio cada año", "Renovar dominio", .yearly),
        ("Feria los sábados", "Feria", .weeklyOn(7)),
        ("Misa cada domingo", "Misa", .weeklyOn(1)),
        ("Clase de inglés los miércoles", "Clase de inglés", .weeklyOn(4)),
    ])
    func repetitions(text: String, title: String, repeats: Repeat) {
        let draft = TaskParser.parse(text)
        #expect(draft.title == title)
        #expect(draft.repeats == repeats)
        #expect(draft.due != nil) // una tarea que se repite siempre tiene fecha
    }

    @Test func listAndPriorityAlone() {
        let draft = TaskParser.parse("Comprar apuntes #Facultad !")
        #expect(draft == TaskDraft(title: "Comprar apuntes", listName: "Facultad", priority: 9))
    }

    @Test(arguments: ["Estudiar (1 - 2 hs) | todos los días #Facultad", "Estudiar (1 - 2 hs) - al día", "Estudiar (1 - 2 hs), cada día"])
    func dropsDanglingSeparators(text: String) {
        let draft = TaskParser.parse(text)
        #expect(draft.title == "Estudiar (1 - 2 hs)") // el guion de adentro queda
        #expect(draft.repeats == .daily)
    }

    @Test(arguments: ["Leer un poco (20 min) al día", "Leer 20 min por día", "Estudiar 2 hs todos los días"])
    func durationsAreNotDates(text: String) {
        let draft = TaskParser.parse(text)
        #expect(draft.title.contains("20 min") || draft.title.contains("2 hs"))
        #expect(draft.hasTime == false)
        #expect(draft.repeats == .daily)
    }

    @Test func plainText() {
        #expect(TaskParser.parse("  leer apunte ") == TaskDraft(title: "leer apunte"))
    }

    @Test func tomorrowIsTomorrow() throws {
        #expect(calendar.isDateInTomorrow(try #require(TaskParser.parse("Entregar TP mañana a las 9").due)))
    }

    @Test func repeatRuleRoundTrip() {
        for repeats in [Repeat.daily, .weekdays, .weekly, .monthly, .yearly, .everyDays(3), .everyWeeks(2), .weeklyOn(2)] {
            #expect(Repeat(rule: repeats.rule) == repeats)
        }
    }
}
