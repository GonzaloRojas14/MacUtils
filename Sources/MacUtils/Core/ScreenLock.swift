import AppKit

/// Avisa cuando nadie puede ver la pantalla (apagada, bloqueada o con otra
/// sesión activa) y cuando vuelve. Lo usan los sensores y el portapapeles
/// para no trabajar al pedo.
@MainActor
enum ScreenLock {
    static func observe(_ handler: @escaping @MainActor (_ locked: Bool) -> Void) {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let events: [(NotificationCenter, Notification.Name, locked: Bool)] = [
            (workspace, NSWorkspace.screensDidSleepNotification, true),
            (workspace, NSWorkspace.screensDidWakeNotification, false),
            (workspace, NSWorkspace.sessionDidResignActiveNotification, true),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification, false),
            (distributed, Notification.Name("com.apple.screenIsLocked"), true),
            (distributed, Notification.Name("com.apple.screenIsUnlocked"), false),
        ]
        for (center, name, locked) in events {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { handler(locked) }
            }
        }
    }
}
