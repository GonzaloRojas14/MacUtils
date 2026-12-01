import SwiftUI

/// Tarjeta de vidrio (Liquid Glass) con título.
struct GlassCard<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

/// Mosaico grande de arriba: un número protagonista y su descripción.
struct HeroTile: View {
    let symbol: String
    let value: String
    let caption: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(tint.opacity(0.12)), in: .rect(cornerRadius: 22))
    }
}

/// Fila de temperatura: ícono, nombre, barra de calor y valor.
struct TemperatureRow: View {
    let group: SensorGroup
    let stats: GroupStats

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: group.symbol)
                .frame(width: 18)
                .foregroundStyle(Theme.heat(stats.average))
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(group.title)
                        .font(.callout)
                    Spacer()
                    Text(Format.temperature(stats.average))
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                }
                HeatBar(celsius: stats.average)
                if stats.sensorCount > 1 {
                    Text("máx \(Format.temperature(stats.maximum)) · \(stats.sensorCount) sensores")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct HeatBar: View {
    let celsius: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(Theme.heat(celsius).gradient)
                    .frame(width: proxy.size.width * Theme.heatFraction(celsius))
            }
        }
        .frame(height: 5)
        .animation(.smooth(duration: 0.6), value: celsius)
    }
}

/// Fila simple de "nombre ........ valor".
struct ValueRow: View {
    let title: String
    let value: String
    var symbol: String? = nil

    var body: some View {
        HStack {
            if let symbol {
                Image(systemName: symbol)
                    .frame(width: 18)
                    .foregroundStyle(Theme.gold)
            }
            Text(title).font(.callout)
            Spacer()
            Text(value)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
        }
    }
}
