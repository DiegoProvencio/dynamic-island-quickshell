# How it is built

One window, one card, many views. Two things live apart from it, each in a window of its own that is on screen only while it is needed: a running timer, in a capsule to the left of the island (`TimerWindow.qml`, `TimerPill.qml`), and the notices, cards at the top right corner of the screen (`NoticeWindow.qml`, `NoticeCard.qml`). The timer follows the card's edge but never moves it, grows sideways under the pointer, never below the island, and leaves while a panel is open; a notice does not wait for one to close. `shell.qml` starts `qml/EarbudIsland.qml`, which decides what to show (`mode`), how big the card is (`viewSizes`) and moves it there with a spring. The views only draw.

## The map

| Where | What |
|---|---|
| `qml/EarbudIsland.qml` | What shows, the card and its motion, gestures, commands, the window |
| `qml/*Controller.qml` | State without pixels: theme, workspaces, media, system, OSD, timer, notices, earbuds, covers, Google Calendar and what the user highlights in it (`MarksController`) |
| `qml/Compact*View.qml` | The pill's views, on top of `ModeView` |
| `PlayerView`, `LyricsView`, `DeviceDetailsView`, `ControlCenter`, `CalendarView`, `WorkspaceOverview` | The panels, inside `PanelView`: they exist only while they are seen |
| `WifiPage`, `BluetoothPage`, `AudioPage`, `PowerPage`, `PrivacyPage` | Pages of the control centre, on top of `ControlPage` |
| `PageSlide` | How those pages, and the ones of the agenda, come in and leave |
| `BatteryTide`, `PowerModes`, `ModeBurst` | In the power page: the battery with its charge as water (`tide.frag`), and the power modes, whose icons (`ModeIcon`) move by gestures. A mode that has just been chosen crosses its pill once (`ModeBurst`) with leaves, rings or sparks; as the page opens nothing moves |
| `ModeDisc`, `ModeScene` | What fills the round button of the power mode: a plain colour and, only when a click there changes the mode, its scene for a moment: wind, calm water or fire (`wind.frag`, `calm.frag`, `fire.frag`), which leaves in a thin mist (`mist.frag`) |
| `AgendaPane`, `AgendaList`, `AgendaAccount`, `EventDetail` | Google Calendar agenda, account and event detail, in the calendar panel |
| `WorkspaceScreen`, `WorkspacePreview` | A workspace in small, in the overview: the wallpaper (`scripts/wallpaper.sh` finds it) and on it its windows, one capture each as it opens. Following them live kept the island drawing. `TravellingTile` carries the very same item while the tiles fly. A click on a window goes to it |
| `TimerWindow`, `TimerPill`, `TimerRow` | The countdown, in a capsule beside the island and in the control centre; both empty with `TimerDrain` |
| `NoticeWindow`, `NoticeCard` | The notices, cards stacked at the top right corner |
| `NotchSurface`, `BubbleSurface` | What the notch, and what floats apart from the island, are made of |
| `Traveller`, `Travelling*`, `SpringMorph`, `Rise` | Motion: what two views share, the card, the rows of a panel |
| `RollingText`, `SwapText`, `FadingText`, `FillDisc` | Small changes: figures that roll, a text that gives way to another, a button that fills with its colour |
| `DisconnectEffect`, `Glint`, `GlassRim`, `SpecialLight` | Light, with the shaders in `assets/shaders` |
| `qml/tokens.js` | Sizes, radii, times and springs. Add a value there before using a new one |
| `qml/logic.js`, `qml/config.js`, `qml/i18n.js` | Pure functions, options and languages: no state, all tested |
| `scripts/` | What QML cannot do: Bluetooth, the earbuds' protocol, lyrics, covers and their colours |
| `assets/sounds` | The sound of a finished timer and the script that makes it (`make sounds`) |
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
- Nothing animates for ever. At rest the island draws zero frames; keep it so. What moves slowly in the control centre follows one clock, with `SlowClock`: two timers would draw everything twice.
- A highlight never goes inside the edge of the pill: a line there eats the margins of what it holds. Light it from outside, as `SpecialLight`.
- Text that comes from outside is always `Text.PlainText`.
- An address that comes from outside never goes to an `Image`: a web page chooses its cover. `scripts/cover.py` brings it, with limits on where from, how long, how much and what, and `CoverController` gives the views its copy (`shell.albumArt`). `albumArtUrl` only tells one cover from another.
- The window is 640 × 440 on purpose: every frame repaints all of it.

## Shaders

The compiled `.qsb` files are in the repository, so running the island needs no compiler. After editing a `.frag` or `.vert`, run `make shaders` (it needs `qsb`, from `qt6-shadertools`); a test notices if you forget. Load them with `Shaders.url()`: Qt keeps a shader it has loaded for as long as the island runs, so a reload would go on with the old one if its address were the same.

## Tests

`make test` lints the QML, checks the scripts and runs every suite. `make doctor` only looks at your machine. Animations have no automatic test: look at them, and at `qs log`.
