# Dayblink — Implementation Plan (from plan.md v0.1)

## Context

`plan.md` is a product and design document for a keyboard-first macOS daily planner ("Today for Mac"). It shows today's Google Calendar events and Google Tasks in a floating popup that opens with `⌥⌘D`. The project folder had only `plan.md`. There was no code and no VCS.

This plan changes the document into concrete build steps: project layout, files, types, API details, tests, and a check for each milestone. The order is the "build priority" from plan.md: Shortcut → Panel → Mock UI → OAuth → Calendar → Tasks → Cache → Task actions → Polish.

Decisions:
- App name **Dayblink**, bundle ID `se.niska.dayblink`.
- Project is generated with **XcodeGen** (`project.yml`). Xcode 26.6 and Swift 6.3 are installed.
- No Google Cloud OAuth client exists yet. Milestones 1–2 do not need one. Setup steps are in Milestone 3.
- Deployment target macOS 14. Swift 6 language mode (strict concurrency).
- VCS: `jj git init`. Make one `jj commit` per finished milestone step.

## Step 0 — Repository and project skeleton

Files:
- `.gitignore` — `*.xcodeproj` (generated), `DerivedData/`, `build/`, `Config/Secrets.xcconfig`.
- `mise.toml` — pin `xcodegen`. Add task `gen` = `xcodegen generate`, and task `test` = `xcodebuild test -scheme Dayblink -destination 'platform=macOS'`.
- `project.yml`:
  - Target `Dayblink` (application, macOS 14). `LSUIElement = YES` (no Dock icon). App Sandbox on, with `com.apple.security.network.client` and `com.apple.security.network.server` (the OAuth loopback listener needs the server entitlement). Hardened Runtime on.
  - Target `DayblinkTests` (unit, Swift Testing).
  - Target `DayblinkUITests` (XCUITest).
  - SwiftPM packages: `sindresorhus/KeyboardShortcuts` pinned `exact: 3.1.0` and `openid/AppAuth-iOS` (product `AppAuth`) pinned `exact: 2.1.0`. AppAuth 3.0.0 exists, but its main change is Xcode 27 support; we use Xcode 26.6. Update the pins only on purpose. Do not add other packages. Use `SMAppService` for launch at login.
  - `Config/Base.xcconfig` includes `Config/Secrets.xcconfig` (optional, ignored). It supplies `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` to `Info.plist`. Release builds do not use it: `scripts/release.sh` gives the client values on the `xcodebuild` command line, and `scripts/check-google-client.sh` makes sure that they are in the built app. Dayblink publishes no binary releases: each user builds from source with their own Google OAuth client (see README).
  - `Config/Secrets.example.xcconfig` — committed template.

Source layout (one folder for each module in plan.md §4):
```
Sources/Dayblink/
  App/          DayblinkApp.swift, AppDelegate.swift, MenuBar.swift, Shortcuts.swift, LaunchAtLogin.swift
  Panel/        AgendaPanel.swift (NSPanel subclass), PanelController.swift, ScreenPlacement.swift
  Domain/       AgendaEvent.swift, AgendaTask.swift, AgendaDay.swift, AgendaSnapshot.swift,
                TaskDateClassifier.swift, EventDayFilter.swift, AgendaBuilder.swift
  Agenda/       AgendaViewModel.swift, AgendaView.swift, DayHeader.swift, EventRow.swift,
                TaskRow.swift, SectionHeader.swift, QuickAddTask.swift, FooterBar.swift, SelectionModel.swift
  Settings/     SettingsView.swift, AccountSection.swift, SourcesSection.swift, GeneralSection.swift
  Data/         AgendaRepository.swift (protocol), MockAgendaRepository.swift, LiveAgendaRepository.swift
  Google/       Auth/ (OAuthConfig, GoogleAuthProviding, GoogleAuthService, AuthStateStore, Keychain)
                API/  (HTTPTransport, GoogleAPIClient, GoogleError, Pagination)
                CalendarService.swift, CalendarDTOs.swift, TasksService.swift, TasksDTOs.swift
  Store/        CachedEvent.swift, CachedTask.swift, CachedSource.swift, SyncStateRecord.swift, LocalStore.swift
  Sync/         SyncCoordinator.swift, RefreshPolicy.swift, Connectivity.swift, Backoff.swift
Tests/DayblinkTests/      (unit + integration with fixtures in Fixtures/*.json)
Tests/DayblinkUITests/
```

Main design rule: the UI reads only from `AgendaRepository` (protocol). Milestone 2 uses `MockAgendaRepository`. Milestone 4 adds `LiveAgendaRepository` (LocalStore + SyncCoordinator). The UI code does not change between them.

**Check:** `mise run gen && mise run test` builds an empty app and runs one placeholder test.

## Milestone 1 — Native app shell

- `DayblinkApp` (SwiftUI `App`) with `@NSApplicationDelegateAdaptor(AppDelegate)`, a `MenuBarExtra(isInserted:)` bound to `@AppStorage("showMenuBarIcon")`, and a `Settings` scene.
- `Shortcuts.swift`: `extension KeyboardShortcuts.Name { static let togglePanel = Self("togglePanel", default: .init(.d, modifiers: [.option, .command])) }`. `AppDelegate` calls `KeyboardShortcuts.onKeyUp(for: .togglePanel) { panelController.toggle() }`.
- `AgendaPanel: NSPanel`
  - styleMask `[.nonactivatingPanel, .titled, .fullSizeContentView]`, title bar hidden and transparent, `isMovableByWindowBackground = false`.
  - `level = .floating`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]`, so it shows over fullscreen apps.
  - `canBecomeKey = true`, `canBecomeMain = false`.
  - Content: `NSHostingView` inside `NSVisualEffectView` (`.popover` material, corner radius 12, shadow on).
- `PanelController`
  - `toggle()`, `show()`, `hide()`.
  - `show()`: find the screen that contains `NSEvent.mouseLocation`. Put the panel at the horizontal center, with the top edge at about 20% below the top of `visibleFrame`. The calculation is in pure function `ScreenPlacement.frame(panelSize:screenVisibleFrame:)` so that it can have unit tests. Then `makeKeyAndOrderFront`. Do **not** call `NSApp.activate` by default: a `.nonactivatingPanel` can become key and get keyboard input while the other app stays active (Spotlight/Raycast style). Use activation only if the focus spike below shows that it is necessary.
  - Dismiss when: `Esc` (`cancelOperation`), `windowDidResignKey` (outside click), or shortcut again.
  - Remember the app that was frontmost before `show()` (`NSWorkspace.shared.frontmostApplication`). If the spike shows that Dayblink became active, call `previousApp.activate()` on hide.
  - Opening Settings (`⌘,` or ⚙) is the only case that activates Dayblink, because a normal window needs it. Close the panel first.
- **Focus spike (do this first, before any agenda UI):** a minimal panel with a `TextField` and a list with `.onKeyPress`. Test and write down the results in `docs/focus-spike.md`:
  1. Arrow keys, `Space`, `Esc` and typing in the text field work in the panel, from Safari, Terminal and a fullscreen app.
  2. Outside click closes the panel (`windowDidResignKey` fires when Dayblink is not active).
  3. After `Esc` and after outside click, the previous app has focus and its key window is the same as before.
  4. The shortcut toggles the panel when the panel is key and when it is not.
  Choose "no activation" or "activate + restore previous app" from these results, then build the rest of Milestone 1.
- Menu bar menu: "Show Agenda", "Settings…", "Quit".

**Tests:** unit tests for `ScreenPlacement` (single display, second display with negative origin, small display where the panel height is clamped to 600 or less).
**Check (manual E2E):** the four focus-spike tests pass with the final panel. From Safari, `⌥⌘D` opens the panel on the display with the cursor. `Esc` closes it and Safari has focus again. Also test over a fullscreen app.

## Milestone 2 — Agenda UI with mock data

Domain types (value types, `Sendable`):
- `AgendaEvent`: id, calendarId, title, start, end, isAllDay, timeZone, location, calendarColor, url.
- `AgendaTask`: id, listId, title, notes, due (`DateComponents` year/month/day only, or nil), status, completedAt, position, parentId, url.
- `AgendaDay`: a calendar day in the current `TimeZone`/`Calendar`, with `start`/`end` `Date` and `next()`/`previous()`. It must be correct for DST days (23 h / 25 h days).
- `TaskBucket`: `.today, .overdue, .later, .undated, .completed`.
- `TaskDateClassifier.bucket(task, for: AgendaDay)`. Google `due` is RFC 3339 with time `00:00:00Z`. Use only the date part (parse in UTC). Compare it with the selected day as a date, not as a time instant.
- `EventDayFilter`: an event is on a day if `start < day.end && end > day.start`. All-day events use exclusive end dates. Sort: all-day first, then start time, then title. Remove duplicates by `(calendarId, eventId)`.
- `AgendaBuilder.snapshot(events:tasks:day:now:settings:) -> AgendaSnapshot` with sections: schedule, tasks (tasks due on the selected day; open first, then completed), overdue (only when the day is today), inbox (undated, optional and collapsed). It also marks the current event and the next event.
- **Progress rule:** "X of Y done": Y = all tasks with `due` on the selected day (open + completed). X = the completed ones in Y. Overdue or undated tasks completed on that day do not count. This rule is the same for every day.

UI:
- `AgendaViewModel` (`@Observable`, `@MainActor`): selected day (kept during the session; reset to today after 10 min hidden or after midnight), snapshot, selection, sync status text ("Synced 2 min ago" / "Offline" / error).
- Views follow the wireframe in plan.md §2: header with date, `◀ ▶ ⚙` and a "Today" button when not on today. Sections in a `ScrollView` with `ScrollViewReader`. Footer with "+ Add task" and sync status. Use SF Symbols, muted calendar colors, and a subtle highlight for the current/next event.
- Keyboard: use `.onKeyPress` (macOS 14) on the focused list. `↑/↓` moves selection across all sections. `Enter` opens the URL. `Space` completes a task. `⌘N` focuses quick-add. `⌘R` refreshes. `←/→` changes the day only when the quick-add field does not have focus.
- `QuickAddTask`: text field and task-list picker. `Enter` creates the task. `Esc` cancels.
- States: loading (first launch, no cache), empty ("No events" / "All done"), error banner, signed-out ("Connect Google account").
- Settings window (tabs: Account, Calendars & Lists, General). General contains: `KeyboardShortcuts.Recorder`, launch at login, menu bar icon, startup view, show undated tasks. Account and source tabs use mock data for now.
- `MockAgendaRepository` makes realistic data around "now": overlapping events, an all-day event, overdue, undated and completed tasks. It also has failure modes for the error state. You select it with launch argument `-useMockData YES`. Until Milestone 4 it is the default.

**Tests:**
- Unit (Swift Testing): `TaskDateClassifier` (all buckets, UTC-midnight due seen from `America/Los_Angeles` and `Pacific/Auckland`), `AgendaDay` across DST (`Europe/Stockholm` 2026-03-29 and 2026-10-25), `EventDayFilter` (multi-day, all-day exclusive end, events that cross midnight), sort and duplicate removal, `AgendaBuilder` sections and progress counts (an overdue task completed today does not change "X of Y"), `SelectionModel` navigation.
- UI (XCUITest): launch with `-useMockData YES -openPanelOnLaunch YES`. Check that sections show. Arrow keys move the selection. `Space` completes a task (progress changes). `⌘N` adds a task. `Esc` hides the panel. `←/→` changes the header date. Run one test in dark mode (`-AppleInterfaceStyle Dark`).

**Check:** the full user experience works with mock data (plan.md "Done when").

## Milestone 3 — Google authentication

One Google sign-in gives access to both Calendar and Tasks. There is no backend, no Firebase and no Supabase. Use **AppAuth** for the OAuth flow. Do not write PKCE, the loopback server or the token refresh yourself.

Scopes — use these exact strings. `openid` and `email` do **not** have a URL prefix:

```swift
let googleScopes = [
    "openid",                                                          // ID token
    "email",                                                           // show the account in Settings
    "https://www.googleapis.com/auth/calendar.calendarlist.readonly",  // find the user's calendars
    "https://www.googleapis.com/auth/calendar.events.readonly",        // read events
    "https://www.googleapis.com/auth/tasks",                           // read, create, complete tasks
]
```

The `tasks` scope also allows deletion. Dayblink must use only list, insert and patch (complete). Do not add a delete call.

Google Cloud setup (manual — the **maintainer** does these steps one time; users only click Connect. For the release, publish the app as External and get sensitive-scope verification, see README "Publish the Google OAuth app"):
1. Create a Google Cloud project named "Dayblink", in the Workspace organization.
2. Enable "Google Calendar API" and "Google Tasks API".
3. Configure the OAuth consent screen (Google Auth Platform). Set Audience to **Internal** if you can. Add the scopes above. A Workspace administrator can have to approve the app.
4. Create an OAuth client of type **Desktop app**.
5. Copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` and enter the client ID and secret. (For Desktop clients Google needs the secret at token exchange. It is not really secret, but do not commit it.)

**Caution:** if the app is **External** and in **Testing** mode, Google makes refresh tokens expire after 7 days for Calendar and Tasks scopes. If Dayblink asks you to sign in again each week, this is the likely cause. Use Internal, or publish the app.

Code:
- `GoogleAuthProviding` (protocol). The rest of the app knows only this protocol:
  ```swift
  protocol GoogleAuthProviding: Sendable {
      var state: AuthState { get async }          // .signedOut(reason), .signingIn, .signedIn(email)
      func signIn() async throws
      func validAccessToken(forceRefresh: Bool) async throws -> String
      func signOut() async throws
  }
  ```
  `CalendarService` and `TasksService` get a token from it, then send `Authorization: Bearer …` with `URLSession`.
- `GoogleAuthService` (`@MainActor` class, because AppAuth is Objective-C and not `Sendable`; use `@preconcurrency import AppAuth`):
  - `signIn()`:
    1. Make an `OIDRedirectHTTPHandler(successURL:)` and keep a strong reference to it in `GoogleAuthService` for the full flow. Call `startHTTPListener(_:)` (port 0 → random). AppAuth 2.1.0 binds to `INADDR_LOOPBACK` only and returns `http://127.0.0.1:<port>/` — use that URL as `redirectURL`. Stop the listener after the flow finishes or fails.
    2. Make an `OIDAuthorizationRequest` with the Google endpoints (`accounts.google.com/o/oauth2/v2/auth`, `oauth2.googleapis.com/token`), the scopes, PKCE S256 (AppAuth default), and the extra parameters `access_type=offline` and `prompt=consent`.
    3. `OIDAuthState.authState(byPresenting:externalUserAgent:)` with `OIDExternalUserAgentMac` opens the **system browser**. Assign the returned session to `redirectHandler.currentAuthorizationFlow`, otherwise the listener cannot finish the flow. Do not use `WKWebView` (Google rejects embedded web views).
    4. AppAuth checks `state` and exchanges the code.
    5. Check the granted scopes in the token response. If a required scope is missing (the user cleared a checkbox on the consent screen), show "Dayblink needs access to Calendar and Tasks" and do not save.
    6. Set `authState.stateChangeDelegate = self` and `errorDelegate = self`, save the auth state, and read the email from the ID token.
  - `OIDAuthStateChangeDelegate.didChange(_:)` saves the full auth state to Keychain **each time** AppAuth changes it (also after each token refresh). Without this, a refreshed state is lost after a restart.
  - `validAccessToken(forceRefresh: Bool = false)`: if `forceRefresh`, call `authState.setNeedsTokenRefresh()` first. Then use `OIDAuthState.performAction(freshTokens:)`. AppAuth refreshes the token shortly before it expires, and puts actions that come during a refresh in a queue, so Calendar and Tasks do not start two refreshes. Wrap it in `withCheckedThrowingContinuation`.
  - AppAuth keeps the old refresh token when a refresh response does not include one. Add a test for this.
  - `OIDAuthStateErrorDelegate` / error `invalid_grant` → delete the stored state, set `.signedOut(reason: .expired)`. The UI shows "Reconnect Google".
  - `signOut()`: POST to `https://oauth2.googleapis.com/revoke` with the refresh token (best effort), then delete the Keychain item and the local cache.
- `AuthStateStore` over `Keychain` (`SecItem*`, generic password, service `se.niska.dayblink`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`). Store the `OIDAuthState` archive (`NSKeyedArchiver`, secure coding). The access token is only valid for 1 hour and the Keychain protects it, so it is acceptable to keep it in the archive.
- `GoogleAPIClient`: uses `HTTPTransport` (protocol; default is `URLSession`). It adds the Bearer token. On 401 it calls `validAccessToken(forceRefresh: true)` (AppAuth can think that a rejected token is still valid until its recorded expiry, so a normal call can return the same token) and retries one time. A second 401 → `.unauthorized`. It maps errors to `GoogleError` (`.unauthorized`, `.rateLimited(retryAfter)`, `.server`, `.offline`, `.decoding`). It does not log request or response bodies.
- Settings › Account: "Connect Google Account", "Disconnect", and show the connected email.
- Future: Google installed-app OAuth does not support incremental authorization well. If a later version needs Calendar write access, start a new sign-in with the full scope set.

**Tests:**
- Unit: request builder has exactly the five scope strings above (`openid` and `email` without prefix), `access_type=offline`, `prompt=consent`, S256. Scope check (missing scope → error). `AuthStateStore` round-trip (test-only Keychain service, deleted in teardown).
- Integration with a fake `GoogleAuthProviding`: `GoogleAPIClient` adds the Bearer token. 401 → `validAccessToken(forceRefresh: true)` is called → one retry with the new token. `.unauthorized` after a second 401.
- Integration with a stubbed token endpoint (`URLProtocol`): refresh response without `refresh_token` keeps the old one. After a refresh, the state change delegate saved the new state to Keychain (load it again from the store and compare the access token). `setNeedsTokenRefresh` makes a refresh request even when the token is not expired. `invalid_grant` → signed-out state with reason `.expired`. Two concurrent `validAccessToken()` calls → one refresh request.

**Check (manual E2E — first acceptance test):** connect the account one time. Quit Dayblink completely and open it again. Dayblink gets both the calendar list and the task lists without a new sign-in. Also check with `lsof -iTCP -sTCP:LISTEN -P | grep Dayblink` during sign-in that the listener is on `127.0.0.1` only.

## Milestone 4 — Live calendar and tasks + cache

- `CalendarService`
  - `calendarList.list` (`GET /calendar/v3/users/me/calendarList`, with paging) → id, summary, backgroundColor, primary, selected.
  - `events.list(calendarId, timeMin, timeMax)` with `singleEvents=true`, `orderBy=startTime`, `showDeleted=false`, `maxResults=250`, and a `pageToken` loop. The window is day −3 … day +7 as local-midnight RFC 3339 with offset.
  - Remove `status == "cancelled"` events. Normalize `start.date` vs `start.dateTime`, `timeZone`, `htmlLink` → `AgendaEvent`.
- `TasksService`
  - `tasklists.list` (paging).
  - Two queries for each list, because `completedMin` filters by completion time and removes all open tasks:
    1. Open tasks: `tasks.list(listId)` with `showCompleted=false`, `maxResults=100`, paging. No date filter.
    2. Recently completed tasks: `showCompleted=true`, `showHidden=true`, `completedMin` = start of (today −7 days), `maxResults=100`, paging. Keep only `status == completed` from this result.
  - Merge both results by task id (if a task is in both, use the one with the newer `updated`). Do all date classification locally (`TaskDateClassifier`).
  - Map `due`, `status`, `completed`, `position`, `parent`, `webViewLink` → `AgendaTask`.
- `LocalStore` (SwiftData, `ModelContainer` in `Application Support/se.niska.dayblink/`). Models `CachedEvent`, `CachedTask`, `CachedSource` (calendars/lists, selected flag, color), `SyncStateRecord` (resourceId, lastSuccess, lastAttempt, lastError). Field lists come from plan.md §6.
  - **All-or-nothing:** the services return a complete result for a source only after all pages are received and decoded. If one page fails, the result is an error and the cache for that source does not change. Only then does the store write.
  - Event update rule: for each calendar, in one `save()`, delete all cached events in the fetched window, then insert the fetched events. This handles deleted events and recurring-event duplicates.
  - Task update rule: for each list, in one `save()`, upsert by id and delete ids that are not in the merged response. Completed tasks older than the `completedMin` bound are deleted too (they are outside the window).
  - **Isolation:** `LocalStore` is a `@ModelActor` actor. It is the only code that writes SwiftData. All writes (refresh results and task actions) go through it one by one.
  - **Pending changes:** `LocalStore` keeps a table of pending task changes (`PendingTaskChange`: taskId or local temp id, kind = complete/uncomplete/insert, payload, startedAt). When a refresh writes tasks, it does not overwrite a task that has a pending change. A refresh result that started before a pending change finished is applied, but the pending fields stay. The pending change is removed only when its API call finishes (success → write server response; failure → rollback).
  - Cached window: `LocalStore` records the covered date range per source (`SyncStateRecord.coveredFrom/coveredTo`).
- `SyncCoordinator` (actor)
  - `ensureLoaded(for day: AgendaDay)`: if `day` is outside the covered range of a source, fetch the window day −3 … day +7 around it for calendars and add it to the covered range. Tasks do not need this (tasks are fetched without a date window). The view model calls it on each day change; the UI shows cached data (or a small loading indicator for that day) at once and does not wait. Cancel the request when the user moves on to another day.
  - `refresh(reason:)` fetches the selected sources in parallel (`TaskGroup`, max 4 at the same time), writes to LocalStore, and then tells `LiveAgendaRepository` to make a new snapshot.
  - `RefreshPolicy`: every 5 min while the panel was used in the last 15 min, otherwise every 30 min. Refresh on open when data is older than 2 min. Refresh on `⌘R`. Refresh on wake (`NSWorkspace.didWakeNotification`), on `NSSystemTimeZoneDidChange`, and on `NSCalendarDayChanged`.
  - `Backoff`: for 429/5xx, exponential backoff with jitter (2 s → 60 s max), and use `Retry-After` when it is present.
  - `Connectivity`: `NWPathMonitor` → `isOnline`.
- `LiveAgendaRepository`: loads the snapshot from LocalStore at the same time as launch (before any network call), and publishes it to `AgendaViewModel`. The panel always shows cached data at once.
- Settings › Calendars & Lists: real source lists with toggles. On the first sign-in, select the primary calendar and all task lists.

**Tests:**
- Integration with JSON fixtures: calendar list paging (2 pages), events paging, cancelled event removed, all-day + timed + recurring instances (no duplicates), task paging, `due` mapping.
- Task queries: fixture with open tasks (with and without `due`, and due long ago), tasks completed 2 days ago, and tasks completed 30 days ago. Result: all open tasks are present, the recent completed task is present, the old completed task is absent. The stub checks that the open-tasks request has no `completedMin`.
- Pagination failure: page 1 OK, page 2 returns 500 → cache for that source is the same as before.
- LocalStore with an in-memory `ModelConfiguration`: window replace removes deleted events. Task upsert does not make duplicates after two refreshes (plan.md "No lost or duplicate tasks"). A refresh that runs while a task has a pending completion does not change the task back to open.
- `ensureLoaded`: navigate to day +20 → one events request with the new window; navigate again inside that range → no request.
- SyncCoordinator with a stubbed transport: 429 + Retry-After → retry, offline → keeps the cache and sets status `.offline`, `invalid_grant` → signed-out state is shown.
- Launch test: snapshot comes from the cache with the transport set to "always fail".

**Check (manual E2E):** real events and tasks show. Quit, turn Wi-Fi off, relaunch. Cached data shows with the "Offline" status.

## Milestone 5 — Task actions

- `TasksService.complete(task)` → `PATCH /tasks/v1/lists/{list}/tasks/{id}` with body `{"status":"completed"}`. `uncomplete` sends `{"status":"needsAction","completed":null}`.
- `TasksService.insert(title, listId, due)` → `POST /tasks/v1/lists/{list}/tasks`. `due` = selected day as `YYYY-MM-DDT00:00:00.000Z`.
- Optimistic UI with rollback: write a `PendingTaskChange` through `LocalStore` (see Milestone 4), then call the API. On success, write the server response to LocalStore. On failure, roll back and show an error banner. When offline, disable `Space` / quick-add and show a tooltip "Offline – changes are disabled" (plan.md §6).
- Quick-add list picker: remember the last list used (`@AppStorage`).
- `Enter`: `NSWorkspace.open(event.htmlLink)`. For tasks use `webViewLink`, or `https://tasks.google.com/` as fallback. Close the panel after it opens.

**Tests:** integration — the PATCH/POST body and path are correct. Failure → rollback. Offline → no request is sent. After a refresh, a created task shows one time only (no duplicate between the optimistic item and the server item; match by server id).
**Check (manual E2E):** complete and add a task in Dayblink. Make sure that the change shows in Google Tasks on the web, and that a change made on the web shows after `⌘R`.

## Milestone 6 — Polish and distribution

- Launch at login: `SMAppService.mainApp.register()/unregister()`, toggle in General.
- Offline indicator in the footer. Clear text for "authentication expired" with a "Reconnect" button.
- Focus behavior: test with multiple displays, fullscreen apps, Stage Manager, and a Space change while the panel is open.
- Accessibility: `accessibilityLabel` on rows ("Product review, 11:00 to 12:00, Work calendar"). Task rows have a completion action (`accessibilityAction`). VoiceOver check.
- Performance: `os_signpost` from shortcut to first frame. Target < 150 ms with warm data. Add an `XCTest` `measure` for `AgendaBuilder` with 2,000 tasks and 500 events. Lists use `LazyVStack`.
- Privacy: no logs of titles or notes (use `Logger` with `.private`). "Clear cache and sign out" in Account deletes the SwiftData store and the Keychain item.
- Distribution: `scripts/release.sh` — `xcodebuild archive` → export with Developer ID → `xcrun notarytool submit --wait` → `xcrun stapler staple` → zip/dmg. This needs your Apple Developer Team ID and a notarytool keychain profile.

**Check:** run the app every day for a few days in the background without problems (plan.md "Done when").

## Verification (all milestones)

- `mise run gen && mise run test` must pass (unit + integration + UI tests) before each `jj commit`.
- Bug fixes: first write a failing regression test, then fix.
- Use the manual E2E checks above for system behavior that XCUITest cannot automate well: the global hotkey from another app, outside-click dismiss, fullscreen, multiple displays, real Google account.
- To see the UI changes in the real app, use the `run` skill (build, launch with `-useMockData YES -openPanelOnLaunch YES`, screenshot).

## Out of scope

Everything in plan.md §10 and §11: Calendar write scopes, event editing, task rescheduling, assigned Docs/Chat tasks, multiple accounts, Calendar sync tokens.
