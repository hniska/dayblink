# Focus spike — results

Date: 2026-10-20. macOS 26, Xcode 26.6. Panel: `AgendaPanel` (`.nonactivatingPanel`), no `NSApp.activate` on show.

Test method: Safari frontmost. Keys and clicks sent with System Events (`osascript`) and a small CGEvent click tool. Window state read with System Events.

| # | Test | Result |
|---|------|--------|
| 1 | `↓`, `↓`, `Space` go to the list (`.onKeyPress`) while Safari stays frontmost | Pass (log shows `down · down · space`, frontmost = Safari) |
| 1 | Typing in the `TextField` (focus with Tab) | Pass (value changes, frontmost = Safari) |
| 1 | Click into the panel | Pass (panel stays open, frontmost = Safari) |
| 2 | Click outside the panel closes it (`windowDidResignKey`) | Pass (window count 0, frontmost = Safari) |
| 3 | After `Esc` (also with focus in the text field) the previous app has focus, same key window | Pass (Safari, window "Start Page" before and after) |
| 4 | `⌥⌘D` toggles: open → close → open | Pass |
| 1 | Over a fullscreen app | Not tested automatically. Do this manual check before Milestone 6. |

## Decision

**No activation.** A non-activating panel gets keyboard input while the other app stays active. Dayblink does not call `NSApp.activate` when the panel opens. `PanelController.hide()` activates the previous app only if Dayblink became active (fallback). Settings is the only case that activates Dayblink.
