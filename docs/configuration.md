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
| `use24h` | `"auto"` | `"auto"`, `true`, `false` | 24 or 12 hour clock; `auto` follows your system |
| `firstDayOfWeek` | `"auto"` | `"auto"`, `"monday"`, `"sunday"` | First column of the calendar; `auto` follows your system |
| `lyrics` | `true` | `true`, `false` | Synced lyrics in the pill and in the player |
| `osd` | all `true` | `volume`, `brightness`, `power`, `workspace` | Which changes are announced. `brightness` also takes `"keys"`: only the laptop's brightness keys, not what a script or an idle screen does (needs `hyprland.lua`) |
| `osdTimeoutMs` | `1400` | 300 to 10000 | How long they stay |
| `batteryWarnings` | `true` | `true`, `false` | Notices at 20 % and 10 %, of the laptop and of the earbuds |
| `earbudDetails` | `true` | `true`, `false` | Ask the earbuds for the charge of each one ([which brands](earbuds.md)) |
| `privacy` | `true` | `true`, `false` | Dots while the microphone or the screen is being used. With the screen shared, the notice of an event leaves out its title and place |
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
| `workspaceLabels` | `"numbers"` | `"numbers"`, `"kanji"`, `"dots"`, or a list such as `["A", "B", "C"]` | How workspaces are named: up to 20 labels of 3 characters. A workspace with a name instead of a number shows the start of it, last in the row and only while you are on it |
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
| `colorsCss` | `""` | a path | Where the `matugen` theme reads its colours: a CSS file with lines such as `@define-color primary #cfbdfe;`. Empty is `~/.config/waybar/colors.css` (`$XDG_CONFIG_HOME` is honoured); without Waybar, [make your own](#colours-without-waybar) |
| `matugenConfig` | `""` | a path | Configuration given to Matugen. Empty is Matugen's own, if you have one |

### Colours without Waybar

Matugen can write the file for `colorsCss`. Save this as `~/.config/matugen/templates/island.css`:

```css
@define-color background {{colors.background.default.hex}};
@define-color surface {{colors.surface.default.hex}};
@define-color surface_container_lowest {{colors.surface_container_lowest.default.hex}};
@define-color on_surface {{colors.on_surface.default.hex}};
@define-color on_surface_variant {{colors.on_surface_variant.default.hex}};
@define-color primary {{colors.primary.default.hex}};
@define-color secondary {{colors.secondary.default.hex}};
@define-color tertiary {{colors.tertiary.default.hex}};
@define-color error {{colors.error.default.hex}};
@define-color outline {{colors.outline.default.hex}};
@define-color outline_variant {{colors.outline_variant.default.hex}};
@define-color primary_fixed {{colors.primary_fixed.default.hex}};
@define-color on_tertiary_fixed {{colors.on_tertiary_fixed.default.hex}};
```

Add it to `~/.config/matugen/config.toml` (if the file is new, start it with a `[config]` line):

```toml
[templates.island]
input_path = "~/.config/matugen/templates/island.css"
output_path = "~/.config/island-shell/colors.css"
```

Run `matugen image your-wallpaper.jpg`, and point the island at the result:

```json
{ "theme": "matugen", "colorsCss": "~/.config/island-shell/colors.css" }
```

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
| `brightnessctl` | The brightness slider, for screens with their own backlight (not external monitors) |
| `secret-tool` (libsecret) | Secure Google Calendar credentials |
| SwayNC, dunst or mako | Do not disturb |
| `hyprsunset`, [running](hyprland.md#night-light) | Night light |
| `systemd-inhibit` | Keeping the computer awake |
| `busctl` | Lyrics in step with the player |
| A player with MPRIS | Everything about music: Spotify, browsers, mpv… |
| Inter, Noto Sans CJK | The intended font, and kanji for the workspaces |

## What goes on the network

| What | How to turn it off |
|---|---|
| Lyrics: [LRCLIB](https://lrclib.net) gets the artist, title, album and length of whatever plays, browser videos included, and nothing else. With [spotifast](https://github.com/crmne/spotifast), its cache is read first | `"lyrics": false` |
| Covers: fetched from the address the player gives, often on the web | There is no option |
| [Google Calendar](google-calendar.md), only if you connect it | **Disconnect**, on its account page |
