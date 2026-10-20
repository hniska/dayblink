import SwiftUI

/// Minimal panel content for the Milestone 1 focus spike (see docs/focus-spike.md).
struct FocusSpikeView: View {
    @State private var text = ""
    @State private var selection = 0
    @State private var log: [String] = []
    @FocusState private var listFocused: Bool
    private let items = ["Daily standup", "Product review", "Team check-in"]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Type here", text: $text)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("spikeTextField")
            VStack(alignment: .leading, spacing: 2) {
                ForEach(items.indices, id: \.self) { i in
                    Text(items[i])
                        .padding(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(i == selection ? Color.accentColor.opacity(0.25) : .clear)
                }
            }
            .focusable()
            .focused($listFocused)
            .focusEffectDisabled()
            .onKeyPress(.upArrow) { selection = max(0, selection - 1); note("up"); return .handled }
            .onKeyPress(.downArrow) { selection = min(items.count - 1, selection + 1); note("down"); return .handled }
            .onKeyPress(.space) { note("space"); return .handled }
            .accessibilityIdentifier("spikeList")
            Text(log.suffix(4).joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("spikeLog")
            Spacer()
        }
        .padding(16)
        .onAppear { listFocused = true }
    }

    private func note(_ s: String) { log.append(s) }
}
