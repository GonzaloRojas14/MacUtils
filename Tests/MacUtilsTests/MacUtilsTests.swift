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
        #expect(Format.percent(battery.health) == "95 %")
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

    @Test func searchFiltersText() {
        let picker = ClipboardPicker(history: ClipboardHistory())
        picker.history.add(.init(text: "Hola Mundo"))
        picker.history.add(.init(text: "chau"))
        picker.query = "mundo"
        #expect(picker.results.map(\.text) == ["Hola Mundo"])
    }
}
