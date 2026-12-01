import AppKit
import Observation

/// Lee los sensores con un `Timer` y publica el resultado a la interfaz.
///
/// Para gastar lo mínimo:
/// - Panel cerrado: cada 5 s lee solo consumo + CPU y actualiza el texto de la
///   barra únicamente si cambió.
/// - Popup abierto: cada 3 s. Solo la pestaña Monitor lee todos los sensores
///   y el uso de cada componente.
/// - Pantalla apagada o bloqueada: no lee nada.
/// - `tolerance` del 20 % para que macOS agrupe este despertar con otros.
///
/// Una lectura liviana (8 claves del SMC, ~150 µs cada una) tarda ~1.2 ms, así que alcanza con el hilo
/// principal: no hacen falta colas ni hilos extra.
@MainActor
@Observable
final class SystemMonitor {
    private(set) var readings = Readings()
    private(set) var menuBarText = "—"
    /// Historial para los gráficos. Se publica solo con el popup abierto.
    private(set) var history = History()

    /// Apps abiertas con su CPU y memoria. Solo se calcula con la pestaña Apps.
    private(set) var apps: [AppActivity] = []

    /// Pestaña que se está mirando, o nil con el popup cerrado.
    var visibleTab: PanelTab? {
        didSet {
            guard visibleTab != oldValue else { return }
            if oldValue == .apps { appReader.reset() }
            schedule()
            // CPU por app necesita dos lecturas: la segunda a 1 s, no a 3.
            if visibleTab == .apps {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.tick() }
            }
        }
    }

    private var panelVisible: Bool { visibleTab != nil }

    @ObservationIgnored private let reader = try? SensorReader()
    @ObservationIgnored private let usageReader = UsageReader()
    @ObservationIgnored private let appReader = AppActivityReader()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var paused = false
    @ObservationIgnored private var historyBuffer = History()

    init() {
        ScreenLock.observe { [weak self] locked in
            guard let self, self.paused != locked else { return }
            self.paused = locked
            self.schedule()
        }
        schedule()
        Task { [weak self] in
            let capacity = await Task.detached(priority: .utility) { UsageReader.macOSMaximumCapacity() }.value
            self?.usageReader.maximumCapacity = capacity
        }
    }

    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard !paused else { return }
        tick()
        let interval: TimeInterval = panelVisible ? 3 : 5
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard let reader else { return }
        let onMonitor = visibleTab == .monitor
        var new = reader.sample(full: onMonitor)
        if onMonitor {
            usageReader.sample(into: &new)
        } else {
            new.cpuTotal = usageReader.cpuTotal() // una llamada: alimenta el historial
        }
        historyBuffer.append(new)
        let text = Format.menuBar(new)
        if text != menuBarText { menuBarText = text }
        if panelVisible { history = historyBuffer }
        if onMonitor, new != readings { readings = new }
        if visibleTab == .apps {
            let current = appReader.sample()
            if current != apps { apps = current }
        }
    }
}
