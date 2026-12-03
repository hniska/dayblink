# Use Dayblink

[← README](../README.md)

- [The panel](#the-panel)
- [Keyboard](#keyboard)
- [Day and progress](#day-and-progress)
- [Mouse](#mouse)
- [Settings](#settings)

## The panel

- A global keyboard shortcut (`⌥⌘D`) opens and closes the panel. You can change the shortcut.
- The panel opens on the screen that has the mouse pointer. You can move the panel. Dayblink keeps the position for each screen.
- The panel does not take the focus from your current app. `Esc` or a click outside the panel closes it.
- A month calendar at the top of the panel. Click a day to show it. Week numbers are ISO 8601 weeks (as in Sweden): a week starts on Monday. Saturday and Sunday show in red. You can hide the calendar in Settings.
- Sections: **Schedule** (events), **Tasks** (tasks due on the selected day), **Overdue** and an optional **Inbox** (tasks with no date).
- Complete a task with `Space`. Add a task with `⌘N`. The change shows immediately and goes to Google in the background. If Google refuses the change, Dayblink reverses it and shows a message.
- A local cache: the panel shows data immediately, also offline. When you are offline, Dayblink shows the cached data, but you cannot change tasks.
- Automatic refresh at intervals, after the Mac wakes, and when the day or the time zone changes.
- A menu bar icon (optional) and launch at login (optional).

Push `⌘N` to add a task. Type the title, select the task list, and push `Return`:

<img src="images/quick-add.png" width="400" alt="The Dayblink panel with the quick-add field open at the bottom">

## Keyboard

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

## Day and progress

- The panel opens on today. If you look at a different day and close the panel for more than 10 minutes, the panel shows today again.
- The progress text ("2 of 5 done") counts only the tasks that are due on the selected day. Overdue tasks and tasks with no date are not counted.
- A task that is due on a date with no time shows on that date in your local time zone.

## Mouse

Click the menu bar icon to open the panel ("Show Agenda"), open Settings, restart Dayblink, or quit Dayblink. The gear button in the panel has the same menu: **Settings…**, **Refresh**, **Restart Dayblink** and **Quit Dayblink**. A click outside the panel closes it.

## Settings

| Tab | Settings |
|---|---|
| **Account** | Connect your Google account, or **Disconnect and Clear Cache** |
| **Calendars & Lists** | The calendars and task lists that Dayblink shows. The default is your primary calendar and all task lists. |
| **General** | Keyboard shortcut, launch at login, menu bar icon, the startup view, show the month calendar, show tasks with no date |

If you hide the menu bar icon, use the keyboard shortcut to open the panel. Then use the gear button, or push `⌘,` (Settings) or `⌘Q` (Quit).
