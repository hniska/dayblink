# Development

[← README](../README.md)

- [Requirements](#requirements)
- [Commands](#commands)
- [Mock data](#mock-data)
- [Project layout](#project-layout)
- [Tests](#tests)
- [Signing for development](#signing-for-development)
- [Signed build (optional)](#signed-build-optional)
- [Version control](#version-control)
- [Design documents](#design-documents)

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

## Commands

| Command | Action |
|---|---|
| `mise run gen` | Make `Dayblink.xcodeproj` from `project.yml`. Do this after you add or remove a file. |
| `mise run build` | Build the Debug app into `build/DerivedData`. |
| `mise run unit` | Run the unit and integration tests. |
| `mise run test` | Run all tests, also the UI tests. |
| `mise run test-scripts` | Run the tests of the release scripts. |

Do not edit `Dayblink.xcodeproj` manually. XcodeGen makes it again from `project.yml`.

## Mock data

You can run Dayblink without a Google account. The app then uses example data.

```sh
build/DerivedData/Build/Products/Debug/Dayblink.app/Contents/MacOS/Dayblink \
  -useMockData YES -openPanelOnLaunch YES
```

Launch arguments:

| Argument | Effect |
|---|---|
| `-useMockData YES` | Use example data. Dayblink does not connect to Google. |
| `-openPanelOnLaunch YES` | Open the panel when the app starts. |
| `-mockScenario <name>` | Select the mock state: `normal`, `empty`, `signedOut`, `loading`, `offline` or `error`. |
| `-mockFailActions YES` | Make all task changes fail. Use this to see the rollback and the error message. |

With mock data, Dayblink keeps the panel position in a different setting, so it does not move your real panel.

## Project layout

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
docs/               Documentation, design notes and screenshots
scripts/            release.sh, check-google-client.sh (and its tests)
```

## Tests

- The unit tests do not connect to Google. They use stub HTTP responses and JSON fixtures in `Tests/DayblinkTests/Fixtures`.
- When the app runs as the test host, it uses mock data. The tests do not touch your Keychain or your cache.
- The UI tests open the real panel. **The screen must be unlocked** while they run. If the screen is locked, the tests fail with "Panel did not open".

## Signing for development

Debug builds use ad-hoc signing. The Hardened Runtime is on only in Release builds, because the test bundle cannot load into a hardened app that is signed ad hoc.

With ad-hoc signing, the signature changes after each build. Then macOS can ask for access to the Keychain each time. To prevent this, set your `DEVELOPMENT_TEAM` for Debug in `project.yml`.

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

## Version control

This repository uses [Jujutsu](https://jj-vcs.github.io/jj/) (`jj`).

## Design documents

- [plan.md](../plan.md): product requirements and technical design.
- [IMPLEMENTATION.md](../IMPLEMENTATION.md): the build plan in milestones.
- [focus-spike.md](focus-spike.md): how the panel gets keyboard input without activating the app.
