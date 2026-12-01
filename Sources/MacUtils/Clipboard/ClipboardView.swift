import SwiftUI

struct ClipboardView: View {
    @Bindable var picker: ClipboardPicker
    @FocusState private var searchFocused: Bool

    var body: some View {
        let results = picker.results
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Buscar en el portapapeles", text: $picker.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: .capsule)

            if results.isEmpty {
                Spacer()
                Label(picker.history.items.isEmpty ? "Todavía no copiaste nada" : "Sin resultados",
                      systemImage: "doc.on.clipboard")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                ClipRow(item: item, index: index, selected: index == picker.selection)
                                    .id(item.id)
                                    .onTapGesture { picker.paste(item) }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    .onChange(of: picker.selection) { _, new in
                        if results.indices.contains(new) { proxy.scrollTo(results[new].id) }
                    }
                }
            }

            Text(ClipboardPicker.canAutoPaste
                 ? "↑↓ elegir · ↩ pegar · ⌘1–9 directo · esc cerrar"
                 : "↩ copia · pegá con ⌘V (activá el pegado automático en Ajustes)")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .frame(width: 440, height: 500)
        .background(Theme.backdrop, in: .rect(cornerRadius: 26))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .tint(Theme.gold)
        .task(id: picker.openCount) { searchFocused = true }
    }
}

private struct ClipRow: View {
    let item: ClipboardHistory.Item
    let index: Int
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(index < 9 ? "⌘\(index + 1)" : "")
                .font(.caption2.monospaced())
                .foregroundStyle(.tertiary)
                .frame(width: 26, alignment: .leading)
            if let text = item.text {
                Text(text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.callout)
                    .lineLimit(2)
            } else if let image = item.image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 56)
                    .clipShape(.rect(cornerRadius: 6))
            }
            Spacer(minLength: 8)
            if let app = item.app {
                Text(app)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(selected ? Theme.gold.opacity(0.22) : .clear, in: .rect(cornerRadius: 12))
        .contentShape(.rect)
    }
}
