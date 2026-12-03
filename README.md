<h1 align="center">Dayblink</h1>

<p align="center"><strong>Your day, one keystroke away.</strong></p>

<p align="center">
  A keyboard-first daily planner for macOS.<br>
  Your events from Google Calendar and your tasks from Google Tasks, in one small panel.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-555555?logo=apple" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green" alt="MIT License"></a>
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#get-started">Get started</a> ·
  <a href="#keyboard-shortcuts">Keyboard shortcuts</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#documentation">Documentation</a>
</p>

<p align="center">
  <img src="docs/images/agenda.png" width="440" alt="The Dayblink panel: a month calendar with week numbers, the events of the day, the tasks of the day, and overdue tasks">
</p>

Push `⌥⌘D` in any app. Read your agenda, complete or add tasks, then push `Esc`. The app that you used before gets the focus again.

## Why I made Dayblink

I missed the old Fantastical: a small calendar in the menu bar that showed my day immediately. So I made Dayblink. It brings back that idea for Google Calendar and Google Tasks, and you control it with the keyboard.

Dayblink does not replace Google Calendar or Google Tasks. It is a fast view of your Google data.

## Features

- **Keyboard-first:** Open the panel, move through your day, and complete or add tasks without the mouse.
- **Immediate:** The panel opens on the screen that has the mouse pointer and shows cached data immediately, also offline.
- **No interruption:** The panel does not take the focus from your current app.
- **Month calendar:** ISO week numbers, and a click on a day shows that day.
- **Safe changes:** A task change shows immediately and goes to Google in the background. If Google refuses it, Dayblink reverses it.
- **Private:** No Dayblink server. The app connects directly to Google with your own OAuth client.

A personal Google account (Gmail) and a Google Workspace account both work.

## Get started

You must have macOS 14 or later, Xcode 26 or later, and [mise](https://mise.jdx.dev). There are no binary downloads: you build Dayblink from source.

```sh
git clone https://github.com/hniska/dayblink.git
cd dayblink
mise install
mise run gen
mise run build
```

**Try it with example data.** You do not need a Google account:

```sh
build/DerivedData/Build/Products/Debug/Dayblink.app/Contents/MacOS/Dayblink \
  -useMockData YES -openPanelOnLaunch YES
```

**Use your own calendar and tasks.** Make your own Google OAuth client one time. It is free, and Google does not have to verify it. Then put the client ID and secret in `Config/Secrets.xcconfig`, build again, and connect your account in **Settings › Account**. The full steps are in [Set up Dayblink](docs/setup.md).

## Keyboard shortcuts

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

## Privacy

- Dayblink keeps your Google tokens only in the macOS Keychain, and the cache only on your Mac.
- Calendar access is read-only. Dayblink reads, adds and changes tasks, but never deletes a task.
- The system log does not get event titles, task titles or tokens.

More information: [Privacy and security](docs/privacy.md).

## Documentation

- [Set up Dayblink](docs/setup.md): build the app, make your Google OAuth client, and sign in.
- [Use Dayblink](docs/usage.md): the panel, the mouse, and the settings.
- [Privacy and security](docs/privacy.md): tokens, cache, network and logs.
- [Development](docs/development.md): commands, mock data, project layout, tests and signing.
- [Troubleshooting](docs/troubleshooting.md): common problems and their solutions.

## Development

```sh
mise run unit    # unit and integration tests
mise run test    # all tests, also the UI tests (the screen must be unlocked)
```

More information: [Development](docs/development.md).

## License

MIT. See [LICENSE](LICENSE).
