# Configuration

Your settings go in `~/.config/island-shell/config.json` (`$XDG_CONFIG_HOME` is honoured). Put there only what you want to change: the rest comes from the `config.json` of the repository, so `git pull` never touches yours. It applies as you save.

```json
{
    "language": "es",
    "barMode": true,
    "defaultView": "clock",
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
| `firstDayOfWeek` | `"auto"` | `"auto"`, `"monday"`, `"sunday"` | First column of the calendar; `auto` follows your system |
| `lyrics` | `true` | `true`, `false` | Synced lyrics in the pill and in the player |
| `osd` | all `true` | `volume`, `brightness`, `power`, `workspace` | Which changes are announced. `brightness` also takes `"keys"`: only the laptop's brightness keys, not what a script or an idle screen does (needs Hyprland's Lua configuration) |
| `osdTimeoutMs` | `1400` | 300 to 10000 | How long they stay |
| `batteryWarnings` | `true` | `true`, `false` | Notices at 20 % and 10 %, of the laptop and of the earbuds |
| `earbudDetails` | `true` | `true`, `false` | Ask the earbuds for the charge of each one ([which brands](earbuds.md)) |
| `privacy` | `true` | `true`, `false` | Dots while the microphone or the screen is being used |
| `timerSound` | `true` | `true`, `false` | A soft sound when the timer reaches its end; never when you cancel it |
| `eventNotices` | `"reminders"` | `"reminders"`, `"all"`, `"never"` | Which events of Google Calendar to tell of: those with a notification, when it is due; all of them; or none |
| `eventNotice` | `10` | 0 to 60 | With `"all"`, the minutes before each event; 0 for never |
| `overviewPreviews` | `true` | `true`, `false` | The windows of each workspace in small in the overview |
| `wallpaper` | `"auto"` | `"auto"`, `"none"`, a path | The picture behind them. Found by itself with awww, swww, hyprpaper, wpaperd, swaybg or Waypaper |
| `nightTemperature` | `4500` | 1000 to 20000 | Kelvin of the night light |

## Where and how it rests

| Option | Default | Values | |
|---|---|---|---|
| `barMode` | `true` | `true`, `false` | `true`: always there, in the middle of the bar, showing the workspaces. `false`: it hides until there is something to say |
| `idleClock` | `false` | `true`, `false` | Without bar mode, rest as a small clock instead of hiding |
| `defaultView` | `"auto"` | `"auto"`, `"clock"`, `"workspaces"` | The view it starts on and keeps, music playing or not, until you pick another. It is also where it rests without music (`workspaces` needs bar mode; else the clock). `auto`: music while it plays |
| `monitor` | `""` | a name from `hyprctl monitors`, such as `"DP-1"` | The screen it lives on. Empty, or while that one is unplugged, the compositor chooses |
| `barScale` | `1.15` | 0.8 to 1.6 | Size of the pill |
| `workspaceLabels` | `"numbers"` | `"numbers"`, `"kanji"`, `"dots"`, or a list such as `["A", "B", "C"]` | How workspaces are named: up to 20 labels of 3 characters |
| `autoFold` | `true` | `true`, `false` | Fold a panel once the pointer leaves it |
| `foldDelayMs` | `1500` | 300 to 60000 | How long after the pointer leaves |
| `foldUntouchedMs` | `3000` | 300 to 60000 | The same when the pointer was never on it |

## How it looks

| Option | Default | Values | |
|---|---|---|---|
| `shape` | `"pill"` | `"pill"`, `"notch"` | A pill that floats in the bar, or a notch that hangs from the top edge of the screen. The notch is solid: black, or the surface of your wallpaper's colours. A panel comes off the edge and is a card: with the pill, of glass; with the notch, of the same black that clears into glass towards the bottom |
| `theme` | `"tide"` | `"tide"`, `"matugen"` | Dark glass, or the colours of your wallpaper |
| `blur` | `true` | `true`, `false` | Blur what is behind the glass (Hyprland 0.57 or later). With the notch, only in the panels |
| `glassOpacity` | `0.85` | 0.2 to 1 | How solid the glass is. With the notch, at the bottom of the panels |
| `coverAccent` | `true` | `true`, `false` | Take the accent from the cover that is playing (needs Matugen) |
| `hoverEffects` | `true` | `true`, `false` | Grow a little, and say more, under the pointer |
| `font` | `""` | a font family | Empty takes Inter, or the first good one you have |
| `colorsCss` | `""` | a path | Where the `matugen` theme reads its colours: a CSS file with lines such as `@define-color primary #cfbdfe;`. Empty is `~/.config/waybar/colors.css` |
| `matugenConfig` | `""` | a path | Configuration given to Matugen. Empty is Matugen's own, if you have one |

## For a while only

`toggleBarMode` and `toggleIdleClock` ([commands](ipc.md)) change their option until you restart the island or edit that same option in your file.

## Optional programs

Nothing breaks without them; `make doctor` tells which ones you have.

| With | You get |
|---|---|
| `bluetoothctl` (BlueZ) | Earbuds and headphones |
| `cava` | The spectrum in the player |
| ImageMagick and `curl` | Colours from the cover, also when it comes from the web |
| [Matugen](https://github.com/InioX/matugen) | Richer colours, from the cover and from the wallpaper |
| NetworkManager | Wi-Fi |
| UPower, power-profiles-daemon | Battery and power modes |
| `brightnessctl` | The brightness slider |
| `secret-tool` (libsecret) | Secure Google Calendar credentials |
| SwayNC, dunst or mako | Do not disturb |
| `hyprsunset` | Night light |
| `systemd-inhibit` | Keeping the computer awake |
| `busctl` | Lyrics in step with the player |
| A player with MPRIS | Everything about music: Spotify, browsers, mpv… |
| Inter, Noto Sans CJK | The intended font, and kanji for the workspaces |

Lyrics come from [LRCLIB](https://lrclib.net), which receives the artist, the title, the album and the length of the song and nothing else; with [spotifast](https://github.com/crmne/spotifast), from its own cache first. `"lyrics": false` turns them off.
