import SwiftUI

struct EventRow: View {
    let event: AgendaEvent
    let isSelected: Bool
    let isCurrent: Bool
    let isNext: Bool
    let day: AgendaDay

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill((Color(hex: event.calendarColor) ?? .accentColor).opacity(0.8))
                .frame(width: 3, height: 14)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            Text(timeText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                    .lineLimit(1)
                if let location = event.location, !location.isEmpty {
                    Text(location)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if isCurrent {
                Badge(text: "Now")
            } else if isNext {
                Badge(text: "Next")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RowBackground(isSelected: isSelected, isHighlighted: isCurrent))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier("event.\(event.id)")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private var timeText: String {
        if event.isAllDay { return "All day" }
        let style = Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale.current)
        let start = day.contains(event.start) ? event.start.formatted(style) : "…"
        let end = event.end <= day.end ? event.end.formatted(style) : "…"
        return "\(start)–\(end)"
    }

    private var accessibilityText: String {
        var parts = [event.title]
        if event.isAllDay {
            parts.append("all day")
        } else {
            let style = Date.FormatStyle(date: .omitted, time: .shortened)
            parts.append("\(event.start.formatted(style)) to \(event.end.formatted(style))")
        }
        if let name = event.calendarName { parts.append("\(name) calendar") }
        if isCurrent { parts.append("now") } else if isNext { parts.append("next") }
        return parts.joined(separator: ", ")
    }
}

private struct Badge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color.primary.opacity(0.08)))
    }
}
