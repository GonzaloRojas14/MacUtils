import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(spacing: 12) {
            GlassCard(title: "Apariencia", symbol: "circle.lefthalf.filled") {
                Picker("Apariencia", selection: $settings.appearance) {
                    ForEach(AppSettings.Appearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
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
    }
}
