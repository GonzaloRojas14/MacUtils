import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let clipboard: ClipboardPicker
    let reminders: RemindersStore
    let quickTask: QuickTask
    @State private var canAutoPaste = Accessibility.isTrusted

    var body: some View {
        VStack(spacing: 12) {
            GlassCard(title: "Apariencia", symbol: "circle.lefthalf.filled") {
                Picker("Apariencia", selection: $settings.appearance) {
                    ForEach(AppSettings.Appearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            GlassCard(title: "Portapapeles", symbol: "doc.on.clipboard") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Guardar historial (últimos 50)", isOn: $settings.clipboardEnabled)
                        .toggleStyle(.switch)
                    if settings.clipboardEnabled {
                        Picker("Atajo", selection: $settings.clipboardShortcut) {
                            ForEach(ClipboardShortcut.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        HStack {
                            Text("\(clipboard.history.recent.count) recientes (en memoria) · \(clipboard.history.pinned.count) fijados")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Borrar recientes") { clipboard.history.clear() }
                                .buttonStyle(.glass)
                                .controlSize(.small)
                        }
                        if canAutoPaste {
                            Label("Pegado automático activado", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.cool)
                        } else {
                            Button("Activar pegado automático…") {
                                Accessibility.request()
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                            Text("macOS pide permiso de Accesibilidad para que MacUtils pueda apretar ⌘V por vos.")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            GlassCard(title: "Tareas", symbol: "checklist") {
                Toggle("Widget en el escritorio", isOn: $settings.tasksWidget)
                    .toggleStyle(.switch)
                Text("Queda detrás de las ventanas, en todos los escritorios. Arrastralo desde el fondo para moverlo.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Toggle("Atajo para anotar una tarea rápida", isOn: $settings.quickTaskEnabled)
                    .toggleStyle(.switch)
                if settings.quickTaskEnabled {
                    Picker("Atajo", selection: $settings.quickTaskShortcut) {
                        ForEach(TaskShortcut.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }

            GlassCard(title: "Minimizar todo", symbol: "menubar.dock.rectangle") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Atajo para minimizar todo", isOn: $settings.desktopShortcutEnabled)
                        .toggleStyle(.switch)
                    if settings.desktopShortcutEnabled {
                        Picker("Atajo", selection: $settings.desktopShortcut) {
                            ForEach(DesktopShortcut.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Text("Minimiza todas las ventanas y deja el escritorio al frente. Las recuperás desde el Dock. Usa el permiso de Accesibilidad (el mismo del pegado automático).")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            GlassCard(title: "Sistema", symbol: "gearshape.2") {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Abrir al iniciar sesión", isOn: $settings.launchAtLogin)
                        .toggleStyle(.switch)
                    if let error = settings.launchAtLoginError {
                        Text(error).font(.caption).foregroundStyle(Theme.hot)
                    }
                    Text("MacUtils \(settings.version) · barra cada 5 s, panel cada 3 s, en pausa con la pantalla bloqueada.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .onAppear { canAutoPaste = Accessibility.isTrusted }
        .onChange(of: settings.clipboardEnabled) { applyClipboard() }
        .onChange(of: settings.clipboardShortcut) { applyClipboard() }
        .onChange(of: settings.desktopShortcutEnabled) { applyDesktop() }
        .onChange(of: settings.desktopShortcut) { applyDesktop() }
        .onChange(of: settings.quickTaskEnabled) { applyQuickTask() }
        .onChange(of: settings.quickTaskShortcut) { applyQuickTask() }
        .onChange(of: settings.tasksWidget) { DesktopWidget.setVisible(settings.tasksWidget, store: reminders) }
    }

    private func applyQuickTask() {
        quickTask.configure(enabled: settings.quickTaskEnabled, shortcut: settings.quickTaskShortcut)
    }

    private func applyDesktop() {
        ShowDesktop.configure(enabled: settings.desktopShortcutEnabled, shortcut: settings.desktopShortcut)
    }

    private func applyClipboard() {
        clipboard.configure(enabled: settings.clipboardEnabled, shortcut: settings.clipboardShortcut)
    }
}
