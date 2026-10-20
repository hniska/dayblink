# Dayblink

Dayblink is a keyboard-first daily planner for macOS 14 and later. Push `⌥⌘D` in any app to open a panel with the events and tasks of today from Google Calendar and Google Tasks. Push `Esc` to close it.

See `plan.md` (product) and `IMPLEMENTATION.md` (build plan).

## Build and test

```sh
mise install          # installs xcodegen
mise run gen          # makes Dayblink.xcodeproj from project.yml
mise run build
mise run unit         # unit and integration tests
mise run test         # all tests, also UI tests (the screen must be unlocked)
```

Run with mock data (no Google account necessary):

```sh
build/DerivedData/Build/Products/Debug/Dayblink.app/Contents/MacOS/Dayblink -useMockData YES -openPanelOnLaunch YES
```

Mock options: `-mockScenario normal|empty|signedOut|loading|offline|error` and `-mockFailActions YES`.

## Google Cloud setup (one time)

1. Create a Google Cloud project with the name "Dayblink" in your Workspace organization.
2. Enable "Google Calendar API" and "Google Tasks API".
3. Configure the OAuth consent screen (Google Auth Platform). Set Audience to **Internal** if possible. Add these scopes:
   - `openid`
   - `email`
   - `https://www.googleapis.com/auth/calendar.calendarlist.readonly`
   - `https://www.googleapis.com/auth/calendar.events.readonly`
   - `https://www.googleapis.com/auth/tasks`
4. Create an OAuth client of type **Desktop app**.
5. Copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig`. Write the client ID and the client secret in it. Do not commit this file.
6. Run `mise run gen && mise run build`. Open Settings › Account and click "Connect Google Workspace".

**Caution:** If the app is **External** and in **Testing** mode, Google stops refresh tokens after 7 days. Then Dayblink asks you to sign in again each week. Use Internal, or publish the app.

## Keyboard

| Key | Action |
|---|---|
| `⌥⌘D` | Open or close the panel (change it in Settings) |
| `↑` / `↓` | Select an item |
| `Enter` | Open the item in Google |
| `Space` | Complete the selected task |
| `⌘N` | Add a task to the selected day |
| `⌘R` | Refresh |
| `←` / `→` | Previous or next day |
| `⌘,` | Settings |
| `Esc` | Close quick-add, then the panel |

## Release

`TEAM_ID=… NOTARY_PROFILE=… scripts/release.sh` makes a signed and notarized `build/release/Dayblink.zip`.
