import AppKit
import SwiftUI

/// Pestaña Apps: apps abiertas ordenadas por CPU, con su memoria, y botones
/// para cerrarlas.
struct AppsView: View {
    let monitor: SystemMonitor
    @State private var confirmingQuitAll = false

    /// Finder no se cierra (macOS lo vuelve a abrir solo).
    private static let protected: Set<String> = ["com.apple.finder"]

    var body: some View {
        VStack(spacing: 12) {
            GlassCard(title: "Apps abiertas · \(monitor.apps.count)", symbol: "square.grid.2x2") {
                if monitor.apps.isEmpty {
                    Text("Leyendo…").font(.callout).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(monitor.apps) { app in
                                AppRow(app: app, canQuit: canQuit(app)) { quit(app.id) }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    .frame(maxHeight: 420)
                }
            }

            if confirmingQuitAll {
                GlassCard(title: "¿Cerrar todas?", symbol: "exclamationmark.triangle") {
                    Text("Se cierran \(quittable.count) apps (Finder no). Las que tengan cambios sin guardar te van a preguntar antes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Cancelar") { confirmingQuitAll = false }
                            .buttonStyle(.glass)
                        Spacer()
                        Button("Cerrar \(quittable.count)") {
                            quittable.forEach { quit($0.id) }
                            confirmingQuitAll = false
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
            } else {
                HStack {
                    Text("CPU: 100 % = un núcleo completo")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Spacer()
                    Button("Cerrar todas…") { withAnimation(.smooth) { confirmingQuitAll = true } }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .disabled(quittable.isEmpty)
                }
            }
        }
        .animation(.smooth, value: monitor.apps.map(\.id))
    }

    private var quittable: [AppActivity] { monitor.apps.filter(canQuit) }

    private func canQuit(_ app: AppActivity) -> Bool {
        guard let id = NSRunningApplication(processIdentifier: app.id)?.bundleIdentifier else { return true }
        return !Self.protected.contains(id)
    }

    /// Cierre normal (como ⌘Q): la app puede pedir guardar cambios.
    private func quit(_ pid: pid_t) {
        NSRunningApplication(processIdentifier: pid)?.terminate()
    }
}

private struct AppRow: View {
    let app: AppActivity
    let canQuit: Bool
    let quit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let icon = app.icon {
                Image(nsImage: icon).resizable().frame(width: 22, height: 22)
            }
            Text(app.name)
                .font(.callout)
                .lineLimit(1)
            Spacer(minLength: 6)
            Text("\(Format.percent(app.cpu)) · \(Format.bytes(app.memory))")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(app.cpu.map { $0 > 0.5 ? AnyShapeStyle(Theme.hot) : AnyShapeStyle(.secondary) }
                                 ?? AnyShapeStyle(.secondary))
            Button(action: quit) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .help("Cerrar \(app.name)")
            .opacity(canQuit ? 1 : 0)
            .disabled(!canQuit)
        }
    }
}
