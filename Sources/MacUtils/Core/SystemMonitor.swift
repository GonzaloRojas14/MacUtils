import AppKit
import Observation

/// Lee los sensores con un `Timer` y publica el resultado a la interfaz.
///
/// Para gastar lo mínimo:
/// - Panel cerrado: cada 5 s lee solo consumo + CPU y actualiza el texto de la
///   barra únicamente si cambió.
/// - Panel abierto: cada 3 s lee todo, incluido el uso de cada componente.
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

    var panelVisible = false {
        didSet { if panelVisible != oldValue { schedule() } }
    }

    @ObservationIgnored private let reader = try? SensorReader()
    @ObservationIgnored private let usageReader = UsageReader()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var paused = false

    init() {
        observeScreen()
        schedule()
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
        var new = reader.sample(full: panelVisible)
        if panelVisible {
            new.usage = usageReader.sample()
        } else {
            usageReader.recordCPUTicks() // así al abrir el panel el uso de CPU ya tiene base
        }
        let text = Format.menuBar(new)
        if text != menuBarText { menuBarText = text }
        if panelVisible, new != readings { readings = new }
    }

    private func observeScreen() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let events: [(NotificationCenter, Notification.Name, pause: Bool)] = [
            (workspace, NSWorkspace.screensDidSleepNotification, true),
            (workspace, NSWorkspace.screensDidWakeNotification, false),
            (workspace, NSWorkspace.sessionDidResignActiveNotification, true),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification, false),
            (distributed, Notification.Name("com.apple.screenIsLocked"), true),
            (distributed, Notification.Name("com.apple.screenIsUnlocked"), false),
        ]
        for (center, name, pause) in events {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.paused != pause else { return }
                    self.paused = pause
                    self.schedule()
                }
            }
        }
    }
}
