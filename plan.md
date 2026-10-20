# Today for Mac
**Product Requirements & Technical Design — v0.1**

**Platform:** macOS 14+  
**Technology:** Swift, SwiftUI, AppKit  
**Integrations:** Google Calendar, Google Tasks  
**Architecture:** Local-first, no custom backend

---

## 1. Product vision

Create a minimal, keyboard-first daily planner that answers two questions:

1. What does my calendar look like today?
2. What do I need to get done?

The experience should be as immediate as opening Maccy's clipboard history.

**Primary workflow**

- Press `⌥⌘D` from any application.
- An agenda popup appears on the current screen.
- See today's meetings, remaining tasks, and overdue items.
- Complete or add tasks without leaving the popup.
- Press `Esc` to return to work.

The app should not attempt to replace Google Calendar or Google Tasks. It is a fast interface over the existing Workspace data.

## 2. Interface design

### Main popup

A compact floating window, approximately 440 pixels wide and up to 600 pixels tall.

**Wireframe — illustrative content**

| Today · Tuesday, October 20 | ◀  ▶  ⚙ |
|---|---|
| **SCHEDULE** | 3 events |
| 09:00–09:30 | Daily standup |
| 11:00–12:00 | Product review |
| 14:30–15:00 | Team check-in |
| **TASKS** | 2 of 5 done |
| ○ | Review proposal |
| ○ | Send customer follow-up |
| ○ | Prepare presentation |
| **OVERDUE** | 1 task |
| ○ | Submit expense report |
| + Add task | Synced 2 min ago |

### Visual direction

- Native macOS aesthetic, inspired by Spotlight and Raycast.
- Rounded floating panel with a subtle shadow.
- Automatic light/dark mode.
- SF Pro typography and SF Symbols.
- Muted calendar colors for event identification.
- Subtle indication of the current or next meeting.
- No full-size month grid in the default view.
- Minimal animations, fast keyboard navigation.

### Keyboard interaction

| Shortcut | Action |
|---|---|
| `⌥⌘D` | Toggle popup globally |
| `Esc` | Dismiss |
| `↑` / `↓` | Navigate items |
| `Enter` | Open selected event or task in Google |
| `Space` | Complete selected task |
| `⌘N` | Add task |
| `⌘R` | Refresh |
| `←` / `→` | Previous/next day, when focus permits |

The global shortcut is configurable in Settings.

### Popup behavior

- Opens on the display containing the cursor.
- Appears near the upper center of that display.
- Dismisses on Escape, clicking outside, or pressing the shortcut again.
- Does not require switching to a full application window.
- Supports scrollable sections.
- Retains the selected day during repeated openings within a session, with an easy return-to-today action.
- Opens today's view by default on a new session.

## 3. MVP functionality

### Google Calendar

- Connect one Google Workspace account.
- Display multiple selected Google calendars.
- Show today's events in chronological order.
- Display event title, time, calendar color, and optional location.
- Support all-day and recurring events.
- Indicate current and upcoming events.
- Open an event in Google Calendar when selected.
- Navigate between days.

Calendar editing and event creation are excluded from MVP.

### Google Tasks

- Read all selected Google Tasks lists.
- Show incomplete tasks scheduled for today.
- Include overdue tasks in a separate section.
- Optionally show undated tasks in a collapsed Inbox section.
- Mark tasks complete.
- Quickly create a task in a selected list.
- Show task completion progress.
- Open task details in Google where a suitable link is available.

Future-dated tasks remain hidden from today's task section unless the selected day changes.

### Settings

- Connect/disconnect Google account.
- Choose visible calendars and task lists.
- Customize keyboard shortcut.
- Launch at login.
- Toggle menu bar icon.
- Control startup view and undated-task visibility.
- Clear local cache and sign out.

## 4. Technical architecture

### Technology choices

| Component | Implementation |
|---|---|
| Language | Swift |
| UI | SwiftUI |
| Window behavior | AppKit `NSPanel` |
| Global shortcut | KeyboardShortcuts Swift package |
| HTTP client | `URLSession` |
| Authentication | OAuth 2.0 Authorization Code + PKCE |
| Credential storage | macOS Keychain |
| Cached data | SwiftData |
| Preferences | `UserDefaults` / `@AppStorage` |
| Background updates | In-process sync coordinator |

### Application modules

**AppShell**
- App lifecycle
- Menu bar integration
- Launch at login
- Global shortcut registration

**PanelController**
- Floating window management
- Screen positioning
- Focus and dismissal behavior

**AgendaUI**
- Day header
- Calendar event list
- Task sections
- Quick-add task interface
- Settings

**GoogleAuth**
- Workspace OAuth login
- Access and refresh token handling
- Authentication state and sign-out

**CalendarService**
- Calendar discovery
- Event fetching
- Event normalization

**TasksService**
- Task-list discovery
- Task fetching
- Task creation and completion

**SyncCoordinator**
- Request scheduling
- Cache updates
- Connectivity and error state
- Retry and authentication recovery

**LocalStore**
- Events, tasks and calendar metadata
- Sync state
- User preferences

### Data flow

Google Calendar API + Google Tasks API

↓ Authenticated network requests

CalendarService / TasksService

↓ Normalize and save

LocalStore + SyncCoordinator

↓ Publish current daily snapshot

AgendaViewModel

↓ Render immediately

SwiftUI popup inside NSPanel

The popup must never wait for a network request before appearing.

## 5. Google Workspace integration

### Authentication

Use a Google Cloud project with Google Calendar API and Google Tasks API enabled.

Register an OAuth client of type **Desktop app**.

Implement PKCE with the system browser and a local loopback redirect listener. No web backend is required.

**Required OAuth permissions**

- `calendar.readonly` — read calendar lists and events.
- `tasks` — read, create and complete Google Tasks.

Tokens are stored in Keychain, not plaintext files.

For personal/internal use, configure the Google OAuth consent application for the appropriate Workspace organization where possible. Workspace administrators may need to approve access.

### Calendar API

Read available calendars using `calendarList.list`.

Fetch events from selected calendars using `events.list`, with:

- A bounded date window.
- `singleEvents=true` to expand recurring events.
- Timezone-aware date bounds.
- Cancellation and pagination handling.

Normalize events for display, preserving all-day and timezone semantics.

### Tasks API

Read task lists with `tasklists.list`.

Retrieve tasks with `tasks.list`, including paginated results.

Use `tasks.insert` for creation and `tasks.patch` for completion.

**Task date handling**

Google Tasks dates are treated as calendar dates, not timed appointments.

The application must distinguish:

- Scheduled today
- Overdue
- Scheduled later
- No date
- Completed

Assigned tasks from Docs or Chat may require specific API options and may have different editing constraints. Add support only after testing the integration.

## 6. Local caching and synchronization

The product is local-first, but Google Workspace remains the source of truth.

### Initial strategy

- Load cached data immediately on startup.
- Fetch the current day and a rolling window of nearby dates.
- Refresh in the background while the app is running.
- Refresh on opening if the cached data is stale.
- Provide manual refresh.
- Continue displaying cached results when offline.

Suggested initial refresh interval: five minutes while active, with less frequent updates while idle.

### Cache structure

**CalendarEvent**
- Google event ID
- Calendar ID
- Title
- Start and end
- All-day flag
- Timezone
- Location
- Calendar color
- Google URL
- Updated timestamp

**TaskItem**
- Google task ID
- Task list ID
- Title
- Notes
- Scheduled date
- Status
- Position
- Updated timestamp
- Parent task ID

**SyncState**
- Resource ID
- Last successful refresh
- Last attempted refresh
- Error state

### Synchronization rules

Version 1 uses bounded event fetching and task polling rather than complex incremental synchronization.

Later versions can introduce Google Calendar sync tokens with a dedicated compatible synchronization strategy. Sync tokens cannot simply be combined with arbitrary date filters.

Handle API pagination, rate limits, token expiration, deleted events, network failures and local timezone changes.

Version 1 disables write operations while offline rather than pretending they have succeeded.

## 7. Implementation milestones

### Milestone 1 — Native app shell

**Build**
- Xcode macOS application.
- Menu bar icon.
- Global configurable shortcut.
- Floating NSPanel with SwiftUI.
- Open/close and focus management.

**Done when:** Pressing the shortcut opens a responsive popup from another application, and Escape reliably dismisses it.

### Milestone 2 — Agenda UI

**Build**
- Event and task components.
- Today header and day navigation.
- Keyboard navigation.
- Settings panel.
- Mock event/task data.
- Loading, empty and error states.

**Done when:** The entire intended user experience works with mock data without Google integration.

### Milestone 3 — Google authentication

**Build**
- Google Cloud project configuration.
- OAuth + PKCE.
- Token persistence in Keychain.
- Automatic access-token refresh.
- Account disconnection.

**Done when:** The app can connect the Workspace account, restart and access permitted APIs without requiring a fresh sign-in each time.

### Milestone 4 — Live calendar and tasks

**Build**
- Calendar list discovery.
- Events fetching and formatting.
- Task-list discovery and task fetching.
- Date categorization.
- Local caching and refresh.

**Done when:** Today displays actual Google Calendar events and Google Tasks, including after restarting the app.

### Milestone 5 — Task actions

**Build**
- Complete task.
- Add task.
- Choose task list.
- Handle API errors and refresh.
- Open items in their Google applications.

**Done when:** New tasks and completion changes appear in Google Tasks, with consistent local state.

### Milestone 6 — Polish and distribution

**Build**
- Launch at login.
- Calendar/task list selection.
- Offline indicators.
- Robust focus behavior across multiple displays and fullscreen apps.
- Accessibility labels.
- Performance tests.
- Signed and notarized macOS build.

**Done when:** The app is reliable enough for everyday background use.

## 8. Quality requirements

### Performance

- Target popup display in under 150 ms with warm local data.
- No blocking network requests during presentation.
- Minimize idle CPU usage and background API calls.
- Smooth scrolling with large calendars or task lists.

### Reliability

- No lost or duplicate tasks after refresh.
- Clear feedback when authentication expires.
- No duplicate calendar events from recurring-event processing.
- Correct behavior around daylight-saving transitions.
- Predictable handling of cancelled meetings, all-day events, and overlapping appointments.

### Privacy and security

- No custom cloud database.
- No telemetry by default.
- No Google passwords stored.
- OAuth tokens kept in macOS Keychain.
- Local calendar and task caches kept in the app's application-support directory, with appropriate file protection.
- Explicit sign-out and cache deletion.
- Minimize logged content that could reveal calendar or task details.

## 9. Testing strategy

**Unit tests**
- Event and task date classification.
- Timezone handling.
- Recurring events.
- Overdue/undated tasks.
- Sorting and section grouping.

**Integration tests**
- OAuth login and refresh.
- Paginated API results.
- Authentication failures.
- Rate limits and retry handling.
- Task creation and completion.

**macOS UI tests**
- Shortcut registration.
- Popup positioning.
- Escape and outside-click dismissal.
- Multiple monitors.
- Fullscreen applications.
- Dark mode.
- Accessibility and keyboard focus.

## 10. Out of scope for MVP

- Full calendar editing.
- Natural-language event creation.
- Meeting scheduling assistance.
- AI summaries.
- Team collaboration features.
- iOS/iPadOS application.
- Proprietary task database.
- Custom notification engine.
- Two-way offline write synchronization.

These should not delay the core Maccy-style experience.

## 11. Future enhancements

**v1.1 — Faster task workflows**
- Edit and reschedule tasks.
- Search tasks and meetings.
- More flexible task-list filters.
- Optional display of assigned Google Workspace tasks.

**v1.2 — Productivity tools**
- Next-meeting countdown.
- Join Google Meet from the popup.
- Daily free-time overview.
- User-configurable task grouping.

**v2 — Expanded agenda**
- Week overview.
- Multiple Google accounts.
- Event creation and editing.
- Optional local-only productivity statistics.

## 12. Definition of success

The MVP succeeds when the user can install the app, authenticate Google Workspace once, assign a global shortcut, and reliably view today's events and tasks in a fast native popup.

The experience should require fewer interactions than opening Google Calendar or Google Tasks in the browser.

**Build priority:** Shortcut → Panel → Mock UI → Google OAuth → Calendar → Tasks → Cache → Task actions → Polish.
