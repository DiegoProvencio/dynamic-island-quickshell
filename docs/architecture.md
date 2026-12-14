# How it is built

One window, one card, many views. Two small pills float beside it, in a window of their own (`SatelliteWindow.qml`) that is on screen only while there is one of them: a running timer to its left (`TimerPill.qml`) and the notices to its right (`NoticeBubble.qml`). They follow the card's edges but never move it. Both are a `Satellite`: a drop with an icon that unrolls away from the island and rolls up before it goes. The timer leaves while a panel is open; a notice does not wait for one to close. `shell.qml` starts `qml/EarbudIsland.qml`, which decides what to show (`mode`), how big the card is (`viewSizes`) and moves it there with a spring. The views only draw.

## The map

| Where | What |
|---|---|
| `qml/EarbudIsland.qml` | What shows, the card and its motion, gestures, commands, the window |
| `qml/*Controller.qml` | State without pixels: theme, workspaces, media, system, OSD, timer, earbuds, Google Calendar and what the user highlights in it (`MarksController`) |
| `qml/Compact*View.qml` | The pill's views, on top of `ModeView` |
| `PlayerView`, `LyricsView`, `DeviceDetailsView`, `ControlCenter`, `CalendarView`, `WorkspaceOverview` | The panels, inside `PanelView`: they exist only while they are seen |
| `WifiPage`, `BluetoothPage`, `AudioPage`, `PowerPage`, `PrivacyPage` | Pages of the control centre, on top of `ControlPage` |
| `PageSlide` | How those pages, and the ones of the agenda, come in and leave |
| `BatteryTide`, `PowerModes` | In the power page: the battery with its charge as water (`tide.frag`), and the power modes |
| `AgendaPane`, `AgendaList`, `AgendaAccount`, `EventDetail` | Google Calendar agenda, account and event detail, in the calendar panel |
| `WorkspacePreview` | The windows of a workspace in small, one capture each, in the overview |
| `SatelliteWindow`, `Satellite`, `TimerPill`, `NoticeBubble` | The pills that float beside the island: the timer and the notices |
| `NotchSurface`, `BubbleSurface` | What the notch, and the small pills beside the island, are made of |
| `Traveller`, `Travelling*`, `SpringMorph`, `Rise` | Motion: what two views share, the card, the rows of a panel |
| `DisconnectEffect`, `Glint`, `GlassRim` | Light, with the shaders in `assets/shaders` |
| `qml/tokens.js` | Sizes, radii, times and springs. Add a value there before using a new one |
| `qml/logic.js`, `qml/config.js`, `qml/i18n.js` | Pure functions, options and languages: no state, all tested |
| `scripts/` | What QML cannot do: Bluetooth, the earbuds' protocol, lyrics, cover colours |
| `tests/` | No hardware, no network, no sound |

Every view receives the root as `shell`, and reads from it the state, the colours and the actions: `shell.trackTitle`, `shell.themePrimary`, `shell.togglePlayback()`.

## What shows

The first that applies wins:

1. the earbuds connecting or disconnecting;
2. an open panel;
3. the volume, brightness, charger or workspace;
4. the view you picked, or else music and the workspaces or the clock. The timer floats beside the card while that is compact.

## Adding a view

1. Give it its own file. A pill is a `ModeView { modeName: "weather" }`; a panel is a plain `Item` that a `PanelView` loads.
2. Give it a size in `viewSizes`. Views are laid out at their final size, so nothing reflows while the card grows.
3. Let `mode` reach it: `compactViews` for a pill, `togglePanel("weather")` for a panel.
4. If it shows something another view also shows (a cover, the time), say where it rests in `slotFor`, and it will travel between the two.

## Rules that save you an afternoon

- Quickshell reloads when the **content** of a file changes. Test the reload as well as the start: a component declared inline can load once and fail the second time, so new ones get a file.
- What must survive a reload goes in `PersistentProperties` as plain values or JSON text: an array belongs to the engine that goes.
- The JavaScript engine is Qt's, not a browser's: `flatMap`, for one, is missing.
- Inside `onSomethingChanged`, bindings that depend on `something` may still hold the old value.
- Nothing animates for ever. At rest the island draws zero frames; keep it so.
- Text that comes from outside is always `Text.PlainText`.
- The window is 640 × 440 on purpose: every frame repaints all of it.

## Shaders

The compiled `.qsb` files are in the repository, so running the island needs no compiler. After editing a `.frag` or `.vert`, run `make shaders` (it needs `qsb`, from `qt6-shadertools`); a test notices if you forget. Load them with `Shaders.url()`: Qt keeps a shader it has loaded for as long as the island runs, so a reload would go on with the old one if its address were the same.

## Tests

`make test` lints the QML, checks the scripts and runs every suite. `make doctor` only looks at your machine. Animations have no automatic test: look at them, and at `qs log`.
