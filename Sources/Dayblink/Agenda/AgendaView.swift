import SwiftUI

struct AgendaView: View {
    @Bindable var model: AgendaViewModel
    let openSettings: () -> Void
    @FocusState private var listFocused: Bool
    @AppStorage(PreferenceKey.showMonthCalendar) private var showMonthCalendar = true

    var body: some View {
        VStack(spacing: 0) {
            if let snapshot = model.snapshot {
                if showMonthCalendar {
                    MonthCalendarView(
                        grid: model.monthGrid,
                        selected: snapshot.day,
                        today: model.today,
                        select: model.goToDay,
                        shiftMonth: model.showMonth(offset:)
                    )
                    Divider().opacity(0.5)
                }
                DayHeader(
                    day: snapshot.day,
                    isToday: snapshot.isToday,
                    previous: model.previousDay,
                    next: model.nextDay,
                    today: model.goToToday,
                    settings: openSettings,
                    refresh: model.refresh,
                    restart: { AppRelauncher.relaunch() },
                    quit: { NSApp.terminate(nil) }
                )
                banner
                Divider().opacity(0.5)
                content(snapshot)
                Divider().opacity(0.5)
                FooterBar(model: model)
            } else {
                LoadingView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .onChange(of: model.openCount) { listFocused = true }
        .onChange(of: model.isQuickAddActive) { _, active in if !active { listFocused = true } }
        .onAppear { listFocused = true }
        .task(id: model.openCount) {
            // Keeps "now" and "Synced n min ago" current while the panel is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                model.tick()
            }
        }
    }

    @ViewBuilder private var banner: some View {
        if case .signedOut(let reason) = model.repository.account {
            SignedOutBanner(reason: reason) {
                Task { try? await model.repository.signIn() }
            }
        } else if let message = model.errorBanner ?? model.syncErrorMessage {
            ErrorBanner(message: message) {
                model.errorBanner = nil
            }
        }
    }

    private func content(_ snapshot: AgendaSnapshot) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    scheduleSection(snapshot)
                    tasksSection(snapshot)
                    if !snapshot.overdue.isEmpty { overdueSection(snapshot) }
                    if !snapshot.inbox.isEmpty { inboxSection(snapshot) }
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.automatic)
            .focusable()
            .focused($listFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow, .return, .space, "t"]) { press in
                handle(press)
            }
            .onChange(of: model.selectedItem) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo(id) }
            }
            .accessibilityIdentifier("agendaList")
        }
    }

    private func handle(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
        switch press.key {
        case .downArrow: model.moveSelection(down: true)
        case .upArrow: model.moveSelection(down: false)
        case .leftArrow: model.previousDay()
        case .rightArrow: model.nextDay()
        case .return: model.openSelected()
        case .space: model.toggleSelectedTask()
        case "t": model.goToToday()
        default: return .ignored
        }
        return .handled
    }

    // MARK: - Sections

    @ViewBuilder private func scheduleSection(_ s: AgendaSnapshot) -> some View {
        SectionHeader(title: "Schedule", detail: countText(s.schedule.count, "event"), identifier: "section.schedule")
        if s.schedule.isEmpty {
            EmptyRow(text: "No events")
        }
        ForEach(s.schedule) { event in
            EventRow(
                event: event,
                isSelected: model.selectedItem == .event(event.key),
                isCurrent: s.currentEventID == event.key,
                isNext: s.nextEventID == event.key,
                day: s.day
            )
            .id(AgendaItemID.event(event.key))
            .onTapGesture(count: 2) { model.select(.event(event.key)); model.openSelected() }
            .onTapGesture { model.select(.event(event.key)) }
        }
    }

    @ViewBuilder private func tasksSection(_ s: AgendaSnapshot) -> some View {
        SectionHeader(
            title: "Tasks",
            detail: s.progress.total == 0 ? "None" : "\(s.progress.done) of \(s.progress.total) done",
            identifier: "section.tasks"
        )
        if s.tasks.allSatisfy(\.isCompleted) {
            EmptyRow(text: s.tasks.isEmpty ? "No tasks for this day" : "All done")
        }
        taskRows(s.tasks)
    }

    @ViewBuilder private func overdueSection(_ s: AgendaSnapshot) -> some View {
        SectionHeader(title: "Overdue", detail: countText(s.overdue.count, "task"), identifier: "section.overdue")
        taskRows(s.overdue, showDue: true)
    }

    @ViewBuilder private func inboxSection(_ s: AgendaSnapshot) -> some View {
        Button(action: model.toggleInbox) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(model.inboxExpanded ? 90 : 0))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
                SectionHeader(title: "Inbox", detail: countText(s.inbox.count, "task"), identifier: "section.inbox")
                    .padding(.leading, -14)
            }
            .padding(.leading, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inboxToggle")
        if model.inboxExpanded {
            taskRows(s.inbox)
        }
    }

    private func taskRows(_ tasks: [AgendaTask], showDue: Bool = false) -> some View {
        ForEach(tasks) { task in
            TaskRow(
                task: task,
                isSelected: model.selectedItem == .task(task.id),
                showDue: showDue,
                isDisabled: model.isOffline
            ) { model.toggle(task) }
                .id(AgendaItemID.task(task.id))
                .onTapGesture(count: 2) { model.select(.task(task.id)); model.openSelected() }
                .onTapGesture { model.select(.task(task.id)) }
        }
    }

    private func countText(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }
}

private struct EmptyRow: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text("Loading agenda…")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("loadingView")
    }
}

private struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.system(size: 12))
                .lineLimit(2)
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Dismiss")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("errorBanner")
    }
}

private struct SignedOutBanner: View {
    let reason: SignedOutReason
    let connect: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .foregroundStyle(.secondary)
            Text(message)
                .font(.system(size: 12))
                .lineLimit(2)
            Spacer()
            Button(reason == .expired ? "Reconnect" : "Connect", action: connect)
                .controlSize(.small)
                .accessibilityIdentifier("connectButton")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("signedOutBanner")
    }

    private var message: String {
        switch reason {
        case .never: "Connect Google account to see your agenda."
        case .expired: "Google sign-in expired. Reconnect Google."
        case .missingScopes: "Dayblink needs access to Calendar and Tasks."
        }
    }
}
