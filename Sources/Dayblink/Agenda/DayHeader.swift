import SwiftUI

struct DayHeader: View {
    let day: AgendaDay
    let isToday: Bool
    let previous: () -> Void
    let next: () -> Void
    let today: () -> Void
    let settings: () -> Void
    let refresh: () -> Void
    let restart: () -> Void
    let quit: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .accessibilityIdentifier("dayTitle")
                // Clicks go through to WindowDragArea, so a drag on the title moves the panel.
                .allowsHitTesting(false)
            Spacer()
            if !isToday {
                Button("Today", action: today)
                    .buttonStyle(.borderless)
                    .font(.system(size: 12))
                    .accessibilityIdentifier("todayButton")
            }
            HeaderButton(symbol: "chevron.left", help: "Previous day (←)", id: "previousDay", action: previous)
            HeaderButton(symbol: "chevron.right", help: "Next day (→)", id: "nextDay", action: next)
            AppMenuButton(settings: settings, refresh: refresh, restart: restart, quit: quit)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 6)
        .background(WindowDragArea())
    }

    private var title: String {
        let date = day.start.formatted(.dateTime.weekday(.wide).month(.wide).day())
        return isToday ? "Today · \(date)" : date
    }
}

struct HeaderButton: View {
    let symbol: String
    let help: String
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityIdentifier(id)
    }
}

/// Gear menu: Settings, Refresh, Restart and Quit. Works also when the menu bar icon is hidden.
private struct AppMenuButton: View {
    let settings: () -> Void
    let refresh: () -> Void
    let restart: () -> Void
    let quit: () -> Void

    var body: some View {
        Menu {
            Button("Settings…", action: settings).keyboardShortcut(",")
            Button("Refresh", action: refresh).keyboardShortcut("r")
            Divider()
            Button("Restart Dayblink", action: restart)
            Button("Quit Dayblink", action: quit).keyboardShortcut("q")
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 12, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .frame(width: 22, height: 22)
        .foregroundStyle(.secondary)
        .help("Settings, restart and quit")
        .accessibilityLabel("Dayblink menu")
        .accessibilityIdentifier("settingsButton")
    }
}

/// Lets the user move the panel with a drag on this area.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}
