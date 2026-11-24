import AppKit
import SwiftUI

/// Month calendar at the top of the panel. A click on a day shows that day in the agenda.
/// Week numbers are ISO 8601 (see `MonthGrid`).
struct MonthCalendarView: View {
    let grid: MonthGrid
    let selected: AgendaDay
    let today: AgendaDay
    let select: (AgendaDay) -> Void
    let shiftMonth: (Int) -> Void

    private static let weekColumnWidth: CGFloat = 28
    private static let rowHeight: CGFloat = 26

    var body: some View {
        VStack(spacing: 6) {
            header
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    Text("W")
                        .foregroundStyle(.secondary)
                        .help("Week number")
                        .frame(width: Self.weekColumnWidth)
                    ForEach(Array(grid.weekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                        Text(symbol.uppercased())
                            .foregroundStyle(index >= 5 ? AnyShapeStyle(Self.weekendColor) : AnyShapeStyle(.secondary))
                            .frame(maxWidth: .infinity)
                    }
                }
                .font(.system(size: 10, weight: .semibold))
                .frame(height: 20)
                .accessibilityHidden(true)

                ForEach(grid.weeks) { week in
                    GridRow {
                        Text("\(week.number)")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: Self.weekColumnWidth)
                            .accessibilityLabel("Week \(week.number)")
                            .accessibilityIdentifier("week.\(week.number)")
                        ForEach(Array(week.days.enumerated()), id: \.element.ordinal) { index, day in
                            DayCell(
                                day: day,
                                isInMonth: grid.isInMonth(day),
                                isWeekend: index >= 5,
                                isToday: day == today,
                                isSelected: day == selected
                            ) { select(day) }
                        }
                    }
                    .frame(height: Self.rowHeight)
                }
            }
            .padding(.bottom, 4)
            .background { columnBands }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("monthCalendar")
    }

    /// Red for Saturday and Sunday, as in Swedish calendars. Opaque and dark (light in dark mode),
    /// so the numbers stay readable on the panel glass (see MonthCalendarColorTests).
    static let weekendNSColor = NSColor(name: "weekendRed") { appearance in
        if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
            NSColor(srgbRed: 1, green: 150 / 255, blue: 140 / 255, alpha: 1)
        } else {
            NSColor(srgbRed: 130 / 255, green: 0, blue: 10 / 255, alpha: 1)
        }
    }
    static let weekendColor = Color(nsColor: weekendNSColor)

    /// Shaded week-number column, and a light band behind Saturday and Sunday.
    private var columnBands: some View {
        GeometryReader { geo in
            let dayWidth = (geo.size.width - Self.weekColumnWidth) / 7
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
                    .frame(width: Self.weekColumnWidth, height: geo.size.height)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.red.opacity(0.05))
                    .frame(width: dayWidth * 2, height: geo.size.height)
                    .offset(x: Self.weekColumnWidth + dayWidth * 5)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(grid.firstDay.start.formatted(.dateTime.month(.wide).year()))
                .font(.system(size: 13, weight: .semibold))
                .accessibilityIdentifier("monthTitle")
                .allowsHitTesting(false)
            Spacer()
            HeaderButton(symbol: "chevron.left", help: "Previous month", id: "previousMonth") { shiftMonth(-1) }
            HeaderButton(symbol: "chevron.right", help: "Next month", id: "nextMonth") { shiftMonth(1) }
        }
        .padding(.leading, 4)
        .background(WindowDragArea())
    }
}

private struct DayCell: View {
    let day: AgendaDay
    let isInMonth: Bool
    let isWeekend: Bool
    let isToday: Bool
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    private static let size: CGFloat = 24

    var body: some View {
        Button(action: action) {
            Text("\(day.day)")
                .font(.system(size: 12, weight: isToday || isSelected ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(foreground)
                .frame(width: Self.size, height: Self.size)
                .background { background }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { isHovered = $0 }
        .accessibilityLabel(day.start.formatted(date: .complete, time: .omitted))
        .accessibilityIdentifier("calendarDay.\(day)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var foreground: AnyShapeStyle {
        if isSelected { return AnyShapeStyle(.white) }
        if isToday { return AnyShapeStyle(.red) }
        if isWeekend {
            return AnyShapeStyle(MonthCalendarView.weekendColor.opacity(isInMonth ? 1 : 0.45))
        }
        return isInMonth ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)
    }

    @ViewBuilder private var background: some View {
        if isSelected {
            Circle().fill(isToday ? Color.red : Color.accentColor)
        } else if isToday {
            Circle().strokeBorder(Color.red, lineWidth: 1.5)
        } else if isHovered {
            Circle().fill(Color.primary.opacity(0.08))
        }
    }
}
