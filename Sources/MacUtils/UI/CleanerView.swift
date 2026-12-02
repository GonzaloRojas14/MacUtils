import SwiftUI

/// Pestaña Limpieza: analizar (solo al tocar el botón), elegir y confirmar.
struct CleanerView: View {
    @State private var categories: [CleanupCategory]?
    @State private var selected: Set<CleanupCategory.Kind> = []
    @State private var busy = false
    @State private var confirming = false
    @State private var outcome: DiskCleaner.Outcome?

    private var chosen: [CleanupCategory] { (categories ?? []).filter { selected.contains($0.kind) } }
    private var chosenBytes: Int64 { chosen.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        VStack(spacing: 12) {
            if let outcome {
                Label("Liberaste \(Format.bytes(UInt64(outcome.freed), style: .file))", systemImage: "checkmark.circle.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Theme.cool)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .glassEffect(.regular.tint(Theme.cool.opacity(0.15)), in: .capsule)
                if !outcome.failed.isEmpty {
                    Label("No se pudieron borrar \(outcome.failed.count) (en uso o sin permiso): \(outcome.failed.prefix(3).joined(separator: ", "))\(outcome.failed.count > 3 ? "…" : "")",
                          systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(Theme.hot)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            GlassCard(title: "Espacio recuperable", symbol: "internaldrive") {
                if busy {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(categories == nil ? "Analizando…" : "Borrando…")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                } else if let categories {
                    if categories.isEmpty {
                        Text("No hay nada para limpiar.").font(.callout).foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(categories) { category in
                                CategoryRow(category: category, isOn: binding(for: category.kind))
                            }
                        }
                    }
                } else {
                    Text("Busca cachés, registros, archivos de Xcode, instaladores viejos y dependencias de proyectos. No borra nada sin que confirmes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if confirming {
                GlassCard(title: "¿Borrar \(Format.bytes(UInt64(chosenBytes), style: .file))?", symbol: "exclamationmark.triangle") {
                    Text("Los instaladores van a la Papelera. El resto se borra directo: son archivos que las apps y herramientas vuelven a generar solas.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Cancelar") { confirming = false }.buttonStyle(.glass)
                        Spacer()
                        Button("Borrar") { clean() }.buttonStyle(.glassProminent)
                    }
                }
            } else {
                HStack {
                    Button(categories == nil ? "Analizar" : "Volver a analizar") { scan() }
                        .buttonStyle(.glass)
                    Spacer()
                    if categories != nil {
                        Button("Liberar \(Format.bytes(UInt64(chosenBytes), style: .file))") {
                            withAnimation(.smooth) { confirming = true }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(chosenBytes == 0)
                    }
                }
                .disabled(busy)
            }
        }
        .animation(.smooth, value: busy)
    }

    private func binding(for kind: CleanupCategory.Kind) -> Binding<Bool> {
        Binding(get: { selected.contains(kind) },
                set: { if $0 { selected.insert(kind) } else { selected.remove(kind) } })
    }

    private func scan() {
        busy = true
        categories = nil
        Task {
            let result = await Task.detached(priority: .utility) { DiskCleaner.scan() }.value
            categories = result
            selected = Set(result.map(\.kind).filter(\.selectedByDefault))
            busy = false
        }
    }

    private func clean() {
        let targets = chosen
        confirming = false
        busy = true
        Task {
            outcome = await Task.detached(priority: .utility) { DiskCleaner.clean(targets) }.value
            busy = false
            scan()
        }
    }
}

private struct CategoryRow: View {
    let category: CleanupCategory
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 10) {
                Image(systemName: category.kind.symbol)
                    .frame(width: 18)
                    .foregroundStyle(Theme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.kind.title).font(.callout)
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer()
                Text(Format.bytes(UInt64(category.bytes), style: .file))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
            }
        }
        .toggleStyle(.checkbox)
    }

    /// Para dependencias, de qué proyectos son; para el resto, cuántos elementos.
    private var detail: String {
        guard category.kind == .devDependencies else { return "\(category.items.count) elementos" }
        let projects = category.items.map { $0.url.deletingLastPathComponent().lastPathComponent }
        return Array(Set(projects)).sorted().prefix(3).joined(separator: ", ")
            + (Set(projects).count > 3 ? "…" : "")
    }
}
