# Dayblink

**The events and tasks of your day, one keystroke away on your Mac.**

<p align="center">
  <img src="docs/images/agenda.png" width="400" alt="The Dayblink panel: a month calendar with week numbers, the events of the day, the tasks of the day, and overdue tasks">
  <img src="docs/images/quick-add.png" width="400" alt="The Dayblink panel with the quick-add field open at the bottom">
</p>

Dayblink is a keyboard-first daily planner for macOS 14 and later. Push `⌥⌘D` in any app. A small panel opens with the events of the day from Google Calendar and the tasks from Google Tasks. Read your agenda, complete or add tasks, then push `Esc`. The app that you used before gets the focus again.

## Why Dayblink

I missed the old Fantastical: a small calendar in the menu bar that showed my day immediately. So I built Dayblink. It brings back that idea for Google Calendar and Google Tasks, and you control it with the keyboard.

- **Fast:** One shortcut opens the panel on the screen that has the mouse pointer. The panel shows cached data immediately, also when you are offline.
- **Keyboard-first:** Use the arrow keys to move, `Space` to complete a task, and `⌘N` to add a task. You do not have to use the mouse.
- **No interruption:** The panel does not take the focus from your current app.
- **Private:** There is no Dayblink server. The app connects directly to Google and keeps your tokens in the macOS Keychain. Calendar access is read-only.
- **Your account:** A personal Google account (Gmail) and a Google Workspace account both work.

Dayblink does not replace Google Calendar or Google Tasks. It is a fast view of your Google data.

## Get started

There are no binary downloads. You build Dayblink from source. You must have macOS 14 or later, Xcode 26 or later, and [mise](https://mise.jdx.dev).

```sh
git clone https://github.com/hniska/dayblink.git
cd dayblink
mise install && mise run gen && mise run build
```

Then do one of these:

- To try Dayblink with example data, see [Quick start with mock data](#quick-start-with-mock-data). You do not need a Google account.
- To see your own events and tasks, make your own Google OAuth client one time. See [Connect your Google account](#connect-your-google-account).

## Documentation

- [Features](#features)
- [Requirements](#requirements)
- [Quick start with mock data](#quick-start-with-mock-data)
- [Connect your Google account](#connect-your-google-account)
- [Use Dayblink](#use-dayblink)
- [Settings](#settings)
- [Privacy and security](#privacy-and-security)
- [Development](#development)
- [Signed build (optional)](#signed-build-optional)
- [Troubleshooting](#troubleshooting)
- [License](#license)

Design documents: [plan.md](plan.md) (product requirements and technical design), [IMPLEMENTATION.md](IMPLEMENTATION.md) (the build plan) and [docs/focus-spike.md](docs/focus-spike.md) (how the panel gets keyboard input without activating the app).

## Features

- A global keyboard shortcut (`⌥⌘D`) opens and closes the panel. You can change the shortcut.
- The panel does not take the focus from your current app. Esc or a click outside the panel closes it.
- A month calendar at the top of the panel. Click a day to show it. Week numbers are ISO 8601 weeks (as in Sweden): a week starts on Monday. Saturday and Sunday show in red. You can hide the calendar in Settings.
- Sections: **Schedule** (events), **Tasks** (tasks due on the selected day), **Overdue** and an optional **Inbox** (tasks with no date).
- Complete a task with `Space`. Add a task with `⌘N`. The change shows immediately and goes to Google in the background. If Google refuses the change, Dayblink reverses it and shows a message.
- A local cache: the panel shows data immediately, also offline. When you are offline, Dayblink shows the cached data, but you cannot change tasks.
- Automatic refresh at intervals, after the Mac wakes, and when the day or the time zone changes.
- A menu bar icon (optional) and launch at login (optional).

## Requirements

| Item | Version |
|---|---|
| macOS | 14 (Sonoma) or later |
| Xcode | 26 or later (Swift 6) |
| [mise](https://mise.jdx.dev) | Any recent version. It installs XcodeGen 2.45.4. |
| Google account | Google Workspace or a personal Google account |

Swift packages (Xcode gets them automatically):

- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) 3.1.0
- [AppAuth-iOS](https://github.com/openid/AppAuth-iOS) 2.1.0 (it also supports macOS)

## Quick start with mock data

You can run Dayblink without a Google account. The app then uses example data.

```sh
mise install          # installs XcodeGen
mise run gen          # makes Dayblink.xcodeproj from project.yml
mise run build
build/DerivedData/Build/Products/Debug/Dayblink.app/Contents/MacOS/Dayblink -useMockData YES -openPanelOnLaunch YES
```

Launch arguments:

| Argument | Effect |
|---|---|
| `-useMockData YES` | Use example data. Dayblink does not connect to Google. |
| `-openPanelOnLaunch YES` | Open the panel when the app starts. |
| `-mockScenario <name>` | Select the mock state: `normal`, `empty`, `signedOut`, `loading`, `offline` or `error`. |
| `-mockFailActions YES` | Make all task changes fail. Use this to see the rollback and the error message. |

## Connect your Google account

Dayblink does not include a Google OAuth client. You make your own client in Google Cloud one time. This is free. Your client is used only by you, so Google does not have to verify it.

### 1. Make a Google Cloud project

1. In the [Google Cloud console](https://console.cloud.google.com), create a project with the name "Dayblink". You must have permission to create projects.
2. Enable the **Google Calendar API** and the **Google Tasks API**.

### 2. Configure the consent screen (Google Auth Platform)

1. Set **Audience**:
   - **External**: for a personal Google account (Gmail). Also possible for Google Workspace.
   - **Internal**: only in a Google Workspace organization. Then only accounts of that organization can sign in. You do not have to do step 3 below.
2. Add these scopes:
   - `openid`
   - `email`
   - `https://www.googleapis.com/auth/calendar.calendarlist.readonly`
   - `https://www.googleapis.com/auth/calendar.events.readonly`
   - `https://www.googleapis.com/auth/tasks`
3. If the Audience is **External**, click **Publish app**. The status changes from **Testing** to **In production**. You do not have to send the app to Google for verification.

**Caution:** If you keep the app in **Testing**, you must add your Google account under **Test users**. Also, Google stops the refresh token after 7 days, and then you must sign in again each week.

### 3. Make an OAuth client

1. Create an OAuth client of type **Desktop app**.
2. Copy the example file and write your client ID and client secret in it:

   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

   **Caution:** Do not commit `Config/Secrets.xcconfig`. The file is in `.gitignore`.
3. Make the project again and build:

   ```sh
   mise run gen && mise run build
   ```

### 4. Sign in

1. Start Dayblink:

   ```sh
   open build/DerivedData/Build/Products/Debug/Dayblink.app
   ```

   Dayblink has no Dock icon. Use the menu bar icon or push `⌥⌘D`, then open **Settings › Account**.
2. Click **Connect Google Account**. Your default browser opens.
3. Sign in and give access.

**Note:** Google shows the screen "Google hasn't verified this app". This is expected, because the app is your own and Google did not verify it. Click **Advanced**, then **Go to Dayblink (unsafe)**. (Google uses the app name from your consent screen.)

**Note (only Google Workspace accounts with an External app):** Your administrator can block apps that are not verified. If Google shows "Access blocked", use an **Internal** app, or ask your administrator to trust your client ID in **Admin console › Security › Access and data control › API controls**.

### Why the client secret is in the app

Google gives a "client secret" to Desktop app clients, but a desktop app cannot keep a secret. Google knows this. The security of the sign-in comes from PKCE (S256) and a loopback redirect to `127.0.0.1`, not from the secret.

## Use Dayblink

### Keyboard

| Key | Action |
|---|---|
| `⌥⌘D` | Open or close the panel (you can change it in Settings) |
| `↑` / `↓` | Select the previous or next item |
| `←` / `→` | Show the previous or next day |
| `T` | Show today |
| `Return` | Open the selected event or task in Google |
| `Space` | Complete the selected task, or mark it as not complete |
| `⌘N` | Add a task to the selected day |
| `⌘R` | Refresh now |
| `⌘,` | Open Settings |
| `⌘Q` | Quit Dayblink |
| `Esc` | Close quick-add. Push again to close the panel. |

### Day and progress

- The panel opens on today. If you look at a different day and close the panel for more than 10 minutes, the panel shows today again.
- The progress text ("2 of 5 done") counts only the tasks that are due on the selected day. Overdue tasks and tasks with no date are not counted.
- A task that is due on a date with no time shows on that date in your local time zone.

### Mouse

Click the menu bar icon to open the panel ("Show Agenda"), open Settings, restart Dayblink, or quit Dayblink. The gear button in the panel has the same menu: **Settings…**, **Refresh**, **Restart Dayblink** and **Quit Dayblink**. A click outside the panel closes it.

## Settings

| Tab | Settings |
|---|---|
| **Account** | Connect your Google account, or **Disconnect and Clear Cache** |
| **Calendars & Lists** | The calendars and task lists that Dayblink shows. The default is your primary calendar and all task lists. |
| **General** | Keyboard shortcut, launch at login, menu bar icon, the startup view, show the month calendar, show tasks with no date |

If you hide the menu bar icon, use the keyboard shortcut to open the panel. Then use the gear button, or push `⌘,` (Settings) or `⌘Q` (Quit).

## Privacy and security

- **Tokens:** Dayblink keeps the Google tokens only in the macOS Keychain (service `se.niska.dayblink`).
- **Cache:** The cache of events and tasks is on your Mac, in `~/Library/Containers/se.niska.dayblink/Data/Library/Application Support/se.niska.dayblink/`. **Disconnect and Clear Cache** deletes the cache and the tokens, and revokes the access at Google.
- **Access to Google:** Calendar access is read-only. For Tasks, Dayblink only reads, adds and changes tasks. Dayblink never deletes a task.
- **Network:** The sign-in uses a temporary listener on `127.0.0.1` only. All other connections go to Google over HTTPS.
- **Logs:** Dayblink does not write event titles, task titles, tokens, or request bodies to the system log. For each Google request, it writes the endpoint with the IDs replaced by `*`, the names of the query parameters (not the values), the HTTP status and the time. For a failed request, it also writes Google's error reason and message. Calendar and task list IDs are written as private data, so macOS hides them.
- **Sandbox:** The app runs in the App Sandbox with network access only.

To see the logs:

```sh
log stream --predicate 'subsystem == "se.niska.dayblink"' --level debug
```

## Development

### Commands

| Command | Action |
|---|---|
| `mise run gen` | Make `Dayblink.xcodeproj` from `project.yml`. Do this after you add or remove a file. |
| `mise run build` | Build the Debug app into `build/DerivedData`. |
| `mise run unit` | Run the unit and integration tests. |
| `mise run test` | Run all tests, also the UI tests. |
| `mise run test-scripts` | Run the tests of the release scripts. |

Do not edit `Dayblink.xcodeproj` manually. XcodeGen makes it again from `project.yml`.

### Project layout

```
Config/             Build settings (Base.xcconfig, Secrets.example.xcconfig)
Sources/Dayblink/
  App/              App entry, app delegate, menu bar, shortcut, launch at login
  Panel/            The floating panel, show and hide, screen placement
  Agenda/           The agenda view model and SwiftUI views
  Domain/           Days, events, tasks, date rules, the agenda builder
  Data/             The repository protocol, the live and mock repositories
  Google/Auth/      OAuth with AppAuth, Keychain, token storage
  Google/API/       HTTP client, Calendar and Tasks services, DTOs
  Store/            SwiftData cache and pending task changes
  Sync/             Sync coordinator, backoff, refresh policy, connectivity
  Settings/         The Settings window and tabs
Tests/
  DayblinkTests/    Unit and integration tests (with JSON fixtures)
  DayblinkUITests/  UI tests of the panel with mock data
docs/               Design notes (focus-spike.md)
scripts/            release.sh, check-google-client.sh (and its tests)
```

### Tests

- The unit tests do not connect to Google. They use stub HTTP responses and JSON fixtures in `Tests/DayblinkTests/Fixtures`.
- When the app runs as the test host, it uses mock data. The tests do not touch your Keychain or your cache.
- The UI tests open the real panel. **The screen must be unlocked** while they run. If the screen is locked, the tests fail with "Panel did not open".

### Signing for development

Debug builds use ad-hoc signing. The Hardened Runtime is on only in Release builds, because the test bundle cannot load into a hardened app that is signed ad hoc.

With ad-hoc signing, the signature changes after each build. Then macOS can ask for access to the Keychain each time. To prevent this, set your `DEVELOPMENT_TEAM` for Debug in `project.yml`.

### Version control

This repository uses [Jujutsu](https://jj-vcs.github.io/jj/) (`jj`).

### Documents

- `plan.md`: product requirements and technical design.
- `IMPLEMENTATION.md`: the build plan in milestones.
- `docs/focus-spike.md`: how the panel gets keyboard input without activating the app.

## Signed build (optional)

The project does not publish binary releases. A build that other people can open without a warning must be signed with a Developer ID and notarized by Apple, and that needs a paid Apple Developer account.

If you have such an account, `scripts/release.sh` makes a signed and notarized build for your own use. It builds a Release archive, signs it with Developer ID, sends it to Apple for notarization, staples the ticket, and makes `build/release/Dayblink.zip`.

1. Create a notarytool profile one time:

   ```sh
   xcrun notarytool store-credentials <profile> --apple-id <apple-id> --team-id <team-id>
   ```

2. Run the script:

   ```sh
   TEAM_ID=<team-id> NOTARY_PROFILE=<profile> \
   DAYBLINK_GOOGLE_CLIENT_ID=<client-id> DAYBLINK_GOOGLE_CLIENT_SECRET=<client-secret> \
   scripts/release.sh
   ```

You must have a "Developer ID Application" certificate in your Keychain. The script puts the Google client values into the build. These values override `Config/Secrets.xcconfig`. If the built app has no client ID, or has the example value, the script stops before notarization.

## Troubleshooting

| Problem | Cause and solution |
|---|---|
| The shortcut does nothing. | A different app uses the same shortcut. Set a different shortcut in **Settings › General**. |
| "This build has no Google client ID." | You built from source and `Config/Secrets.xcconfig` is missing or empty. Do the steps in [Connect your Google account](#connect-your-google-account), then run `mise run gen && mise run build`. |
| "Google hasn't verified this app". | This is expected for your own OAuth app. Click **Advanced › Go to Dayblink (unsafe)**. See [4. Sign in](#4-sign-in). |
| "Access blocked" at sign-in. | Your OAuth app is in Testing and your account is not a test user, or your Workspace administrator blocks apps that are not verified. See [Connect your Google account](#connect-your-google-account). |
| Dayblink asks you to sign in again each week. | Your OAuth app is External and in Testing. Click **Publish app** to move it to **In production**. See [Connect your Google account](#connect-your-google-account). |
| "Offline – changes are disabled". | Dayblink has no network connection. You can read the cached data. Task changes are possible again when the connection comes back. |
| macOS asks for Keychain access after each build. | Debug builds are signed ad hoc. See [Signing for development](#signing-for-development). |
| UI tests fail with "Panel did not open". | The screen is locked. Unlock the screen and run the tests again. |

## License

MIT. See [LICENSE](LICENSE).
