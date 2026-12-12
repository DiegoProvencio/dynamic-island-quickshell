# Configuration

Your settings go in `~/.config/island-shell/config.json` (`$XDG_CONFIG_HOME` is honoured). Put there only what you want to change: the rest comes from the `config.json` of the repository, so `git pull` never touches yours. It applies as you save.

```json
{
    "language": "es",
    "barMode": true,
    "workspaceLabels": "kanji",
    "osd": { "workspace": false }
}
```

A value of the wrong type is ignored, a number out of range is brought into it, and unknown keys do nothing. If the file stops being valid JSON, the last good settings stay.

## What it shows

| Option | Default | Values | |
|---|---|---|---|
| `language` | `"auto"` | `"auto"`, `"en"`, `"es"` | `auto` follows your system; anything else falls back to English |
| `use24h` | `true` | `true`, `false` | 24 or 12 hour clock |
| `firstDayOfWeek` | `"auto"` | see below | First column of the calendar |
| `lyrics` | `true` | `true`, `false` | Synced lyrics in the pill and in the player |
| `osd` | all `true` | `volume`, `brightness`, `power`, `workspace` | Which changes are announced |
| `osdTimeoutMs` | `1400` | 300 to 10000 | How long they stay |
| `batteryWarnings` | `true` | `true`, `false` | Notices at 20 % and 10 %, of the laptop and of the earbuds |
| `earbudDetails` | `true` | `true`, `false` | Ask the earbuds for the charge of each one ([which brands](earbuds.md)) |
| `privacy` | `true` | `true`, `false` | Dots while the microphone or the screen is being used |
| `timerSound` | `true` | `true`, `false` | Sound when the timer ends |
| `nightTemperature` | `4500` | 1000 to 20000 | Kelvin of the night light |

## Where and how it rests

| Option | Default | Values | |
|---|---|---|---|
| `barMode` | `true` | `true`, `false` | `true`: always there, in the middle of the bar, showing the workspaces. `false`: it hides until there is something to say |
| `idleClock` | `false` | `true`, `false` | Without bar mode, rest as a small clock instead of hiding |
| `monitor` | `"auto"` | a name from `hyprctl monitors` | The screen it lives on |
| `barScale` | `1.15` | 0.8 to 1.6 | Size of the pill |
| `workspaceLabels` | `"numbers"` | `"numbers"`, `"kanji"`, `"dots"`, or a list such as `["web", "code"]` | How workspaces are named |
| `autoFold` | `true` | `true`, `false` | Fold a panel once the pointer leaves it |
| `foldDelayMs` | `1500` | 300 to 60000 | How long after the pointer leaves |
| `foldUntouchedMs` | `3000` | 300 to 60000 | The same when the pointer was never on it |

## How it looks

| Option | Default | Values | |
|---|---|---|---|
| `theme` | `"tide"` | `"tide"`, `"matugen"` | Dark glass, or the colours of your wallpaper |
| `blur` | `true` | `true`, `false` | Blur what is behind the glass (Hyprland 0.57 or later) |
| `glassOpacity` | `0.85` | 0.2 to 1 | How solid the glass is |
| `coverAccent` | `true` | `true`, `false` | Take the accent from the cover that is playing (needs Matugen) |
| `hoverEffects` | `true` | `true`, `false` | Grow a little, and say more, under the pointer |
| `colorsCss` | `"~/.config/waybar/colors.css"` | a path | Where the `matugen` theme reads its colours: a CSS file with `@define-color primary #rrggbb;` lines |
| `matugenConfig` | `"~/.config/matugen/config.toml"` | a path | Configuration given to Matugen, if it exists |

## For a while only

`toggleBarMode` and `toggleIdleClock` ([commands](ipc.md)) change their option until you restart the island or edit that same option in your file.
