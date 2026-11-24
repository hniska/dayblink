# Dayblink

Dayblink is a keyboard-first daily planner for macOS 14 and later. It shows the events of the day from Google Calendar and the tasks from Google Tasks in one small panel.

Push `⌥⌘D` in any app. The panel opens on the screen that has the mouse pointer. Read your agenda, complete or add tasks, then push `Esc`. The app that you used before gets the focus again.

Dayblink does not replace Google Calendar or Google Tasks. It is a fast view of your Google data. A personal Google account (Gmail) and a Google Workspace account both work. There is no Dayblink server: the app connects directly to Google.

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Quick start with mock data](#quick-start-with-mock-data)
- [Connect your Google account](#connect-your-google-account)
- [Use Dayblink](#use-dayblink)
- [Settings](#settings)
- [Privacy and security](#privacy-and-security)
- [Development](#development)
- [Release](#release)
- [Troubleshooting](#troubleshooting)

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

You do not need a Google Cloud project. The release build of Dayblink has its own Google OAuth client.

1. Start Dayblink. Open **Settings › Account**.
2. Click **Connect Google Account**. You can use a personal Google account (Gmail) or a Google Workspace account. Your default browser opens.
3. Sign in and give access.

**Note:** Google must verify Dayblink before it is a "verified app". Until then, Google shows the screen "Google hasn't verified this app". To continue, click **Advanced**, then **Go to Dayblink**.

**Note (only Google Workspace accounts):** Your administrator can block apps that are not verified. If Google shows "Access blocked", ask your administrator to trust the Dayblink client ID in **Admin console › Security › Access and data control › API controls**.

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
| **General** | Keyboard shortcut, launch at login, menu bar icon, the startup view, show the month calendar, show tasks with no date |
| **Sources** | The calendars and task lists that Dayblink shows. The default is your primary calendar and all task lists. |
| **Account** | Connect your Google account, or **Disconnect and Clear Cache** |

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

### Use your own OAuth client

Do these steps only if you build Dayblink from source. A build from source has no Google client ID. You must have permission to create projects in Google Cloud.

1. In the [Google Cloud console](https://console.cloud.google.com), create a project with the name "Dayblink".
2. Enable the **Google Calendar API** and the **Google Tasks API**.
3. Configure the OAuth consent screen (Google Auth Platform):
   - Set **Audience**. **Internal** is possible only in a Google Workspace organization, and then only accounts of that organization can sign in. For a personal Google account (Gmail), you must use **External**.
   - Add these scopes:
     - `openid`
     - `email`
     - `https://www.googleapis.com/auth/calendar.calendarlist.readonly`
     - `https://www.googleapis.com/auth/calendar.events.readonly`
     - `https://www.googleapis.com/auth/tasks`
4. Create an OAuth client of type **Desktop app**.
5. Copy the example file and write your client ID and client secret in it:

   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

   **Caution:** Do not commit `Config/Secrets.xcconfig`. The file is in `.gitignore`.
6. Make the project again and build:

   ```sh
   mise run gen && mise run build
   ```

7. Start Dayblink. Open **Settings › Account** and click **Connect Google Account**. Your default browser opens. Sign in and give access.

**Caution:** If the Audience is **External** and the app is in **Testing** mode, Google stops the refresh token after 7 days. Then you must sign in again each week. Use **Internal**, or publish the app.

#### Why the client secret is in the app

Google gives a "client secret" to Desktop app clients, but a desktop app cannot keep a secret. Google knows this. The security of the sign-in comes from PKCE (S256) and a loopback redirect to `127.0.0.1`, not from the secret.

### Signing for development

Debug builds use ad-hoc signing. The Hardened Runtime is on only in Release builds, because the test bundle cannot load into a hardened app that is signed ad hoc.

With ad-hoc signing, the signature changes after each build. Then macOS can ask for access to the Keychain each time. To prevent this, set your `DEVELOPMENT_TEAM` for Debug in `project.yml`.

### Version control

This repository uses [Jujutsu](https://jj-vcs.github.io/jj/) (`jj`).

### Documents

- `plan.md`: product requirements and technical design.
- `IMPLEMENTATION.md`: the build plan in milestones.
- `docs/focus-spike.md`: how the panel gets keyboard input without activating the app.

## Release

`scripts/release.sh` builds a Release archive, signs it with Developer ID, sends it to Apple for notarization, staples the ticket, and makes `build/release/Dayblink.zip`.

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

You must have a "Developer ID Application" certificate in your Keychain. The script puts the Google client values into the release build. These values override `Config/Secrets.xcconfig`. If the built app has no client ID, or has the example value, the script stops before notarization.

### Publish the Google OAuth app (maintainer, one time)

All users of a release sign in with the same OAuth client. Only the maintainer creates the Google Cloud project. Do the steps in [Use your own OAuth client](#use-your-own-oauth-client), then:

1. Set **Audience** to **External**.
2. Click **Publish app** to move the app from **Testing** to **In production**. In Testing mode, Google stops the refresh tokens after 7 days.
3. Brand verification. You must have:
   - A home page on a domain that you own. The page must describe Dayblink.
   - A privacy policy. Link to it from the home page and from the OAuth consent screen.
   - The domain verified in [Google Search Console](https://search.google.com/search-console).
4. Sensitive scope verification. The Calendar and Tasks scopes are "sensitive" (not "restricted"), so a security assessment is not necessary. You must give:
   - A video that shows the full sign-in and the consent screen with all scopes.
   - A reason for each scope. Tell why a narrower scope is not sufficient.

**Caution:** Until Google verifies the app, users see a warning screen, and the project can have a maximum of 100 users. This limit applies to the full life of the project. You cannot reset it.

Do not use the release client for development. Use a different client in `Config/Secrets.xcconfig`, so that development sign-ins do not count against the limit.

## Troubleshooting

| Problem | Cause and solution |
|---|---|
| The shortcut does nothing. | A different app uses the same shortcut. Set a different shortcut in **Settings › General**. |
| "This build has no Google client ID." | You built from source and `Config/Secrets.xcconfig` is missing or empty. Do the steps in [Use your own OAuth client](#use-your-own-oauth-client), then run `mise run gen && mise run build`. |
| "Google hasn't verified this app". | Google did not verify Dayblink yet. Click **Advanced › Go to Dayblink**. See [Connect your Google account](#connect-your-google-account). |
| "Access blocked" at sign-in. | Your Workspace administrator blocks apps that are not verified. Ask the administrator to trust the Dayblink client ID. |
| Dayblink asks you to sign in again each week. | Your own OAuth app is External and in Testing mode. See the caution in [Use your own OAuth client](#use-your-own-oauth-client). |
| "Offline – changes are disabled". | Dayblink has no network connection. You can read the cached data. Task changes are possible again when the connection comes back. |
| macOS asks for Keychain access after each build. | Debug builds are signed ad hoc. See [Signing for development](#signing-for-development). |
| UI tests fail with "Panel did not open". | The screen is locked. Unlock the screen and run the tests again. |
