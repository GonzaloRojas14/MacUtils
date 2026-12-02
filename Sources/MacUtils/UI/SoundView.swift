import SwiftUI

/// Pestaña Sonido: volumen y silencio por app.
struct SoundView: View {
    let mixer: AudioMixer

    var body: some View {
        VStack(spacing: 12) {
            GlassCard(title: "Volumen por app", symbol: "speaker.wave.2") {
                if mixer.apps.isEmpty {
                    Text("Ninguna app está usando audio.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 12) {
                        ForEach(mixer.apps) { app in
                            VolumeRow(app: app, mixer: mixer)
                        }
                    }
                }
            }
            Text("Solo gasta mientras alguna app está bajada o silenciada. Al salir de MacUtils, todo vuelve a la normalidad.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // Mientras la pestaña está a la vista, refresca qué apps están sonando.
        .task {
            while !Task.isCancelled {
                mixer.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}

private struct VolumeRow: View {
    let app: AudioApp
    let mixer: AudioMixer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                if let icon = app.icon {
                    Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                }
                Text(app.name).font(.callout).lineLimit(1)
                if app.playing {
                    Image(systemName: "waveform")
                        .font(.caption)
                        .foregroundStyle(Theme.gold)
                        .symbolEffect(.variableColor.iterative, options: .repeating)
                }
                Spacer()
                Text(app.muted ? "Silencio" : Format.percent(Double(app.volume)))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(app.muted ? Theme.hot : .secondary)
                Button {
                    mixer.toggleMute(app)
                } label: {
                    Image(systemName: app.muted ? "speaker.slash.fill" : "speaker.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 22)
                }
                .buttonStyle(.plain)
                .glassEffect(app.muted ? .regular.tint(Theme.hot.opacity(0.3)).interactive() : .regular.interactive(),
                             in: .capsule)
                .help(app.muted ? "Activar sonido" : "Silenciar")
            }
            Slider(value: Binding(get: { Double(app.volume) },
                                  set: { mixer.setVolume(Float($0), for: app) }),
                   in: 0...1)
                .controlSize(.small)
                .disabled(app.muted)
        }
    }
}
