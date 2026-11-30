# Dynamic Island for Quickshell

A Hyprland/Quickshell popup for Bluetooth earbuds and media playback.

## Run

```sh
qs -p /path/to/island-shell
```

Replace `/path/to/island-shell` with this repository's location. Bluetooth state uses `bluetoothctl` plus Bash and standard core utilities (`timeout` caps each query when installed); media uses `playerctl`/MPRIS; the spectrum uses CAVA with PipeWire. Matugen, ImageMagick, Python 3 and `curl` create a per-track palette from local or remote cover art. The Matugen command uses `--dry-run`, and remote artwork is limited to HTTP(S), bounded by a timeout and size limit, and processed with ImageMagick resource limits.

The island briefly expands when an audio device connects, then collapses and hides. On Bluetooth link loss (for example, when the earbuds go into their case), it enters, expands slightly, is struck by a diagonal katana cut with a brief flash, and splits into two halves that slide apart along the cut and fade. The watcher asks BlueZ for connected devices only and checks every 2.5 seconds; a temporary query failure preserves the last known state instead of fabricating a disconnect. The centered connection view shows the device name and a compact battery meter with its percentage. Battery, surface, text, borders, and accents use Matugen's generated `~/.config/waybar/colors.css`; that file is watched for theme updates. Battery fill interpolates from Matugen's error tone to a green derived from the active primary tone.

While music is playing, the compact island shows the track title (or the current synced lyric line) and the CAVA spectrum. A restrained Matugen gradient takes its tint from the track cover without displaying it as a background image. During horizontal swipes, the background stays fixed while the content moves inside a clipped viewport and fades at its edge. The next track's Matugen gradient fades in over the previous one before its content enters from the opposite side. Three-finger down expands the island into a slim horizontal media panel with cover art, artist, a seek bar, playback controls, volume steps, and CAVA. A short upward gesture folds the panel, then hides the compact island; a long upward gesture hides it immediately.

Track controls stay hidden in the compact pill. Three-finger horizontal swipes change tracks and slide the contents inside the island. A short downward gesture reveals the compact pill, while a downward gesture of at least 140 units expands it. These gestures are in the clearly marked `ISLAND DINÁMICA — GESTOS DEL TOUCHPAD` block in `~/.config/hypr/modules/input.lua`. Change the finger count or thresholds there. Four-finger horizontal swipes still switch workspaces.

## Features inspired by Tide Island

Several behaviours follow [Tide Island](https://github.com/enhaoswen/Tide-Island-New), adapted to QML:

- **Synced lyrics.** `lyrics.py` looks up the playing track on [LRCLIB](https://lrclib.net) and caches the result (including misses, for three days) under `~/.cache/island-shell/lyrics`. Only artist, title and duration are sent. The compact pill shows the current line instead of the title, and the expanded player adds a lyric strip below the controls. Lines cross-fade as the song advances.
- **System OSD.** Volume (PipeWire default sink), screen brightness (`/sys/class/backlight`, watched through inotify) and plugging/unplugging the charger (UPower) briefly turn the island into a slim indicator with an icon, a level bar and the percentage. It never interrupts the expanded panel. If your volume/brightness scripts also send notifications, you can drop those `notify-send` calls to avoid duplicates.
- **Idle clock (optional).** With `"idleClock": true` the island never fully hides: it rests as a small clock pill that shows the date on hover. `hide` still dismisses it until the next event. A manual `show` with no earbuds connected also shows the clock instead of an empty device card.
- **Pointer interaction.** Hovering grows the island slightly and keeps a summoned island open. Left click expands it, right click folds it, middle click toggles playback, and the scroll wheel changes the volume.
- **Optimistic play/pause.** The play button flips immediately and reconciles with `playerctl` once the player confirms.

## Configuration

`config.json` is read at start-up and reloaded whenever it changes:

```json
{
    "idleClock": false,
    "use24h": true,
    "hoverEffects": true,
    "lyrics": true,
    "osd": { "volume": true, "brightness": true, "power": true },
    "osdTimeoutMs": 1400,
    "theme": "tide",
    "blur": true,
    "glassOpacity": 0.6
}
```

Missing keys fall back to these defaults.

### Themes

- `"tide"` (default) follows Tide Island's material: translucent graphite glass (`#202125`) blurred by the compositor through `ext-background-effect-v1` (Hyprland 0.57+), a faint white top sheen, a 15 % white hairline, white text and controls with `#8e8e93` secondary text, violet spectrum bars (`#b56cff`, dimmed to `#5f4b72` when paused), and iOS system colours for battery levels. `glassOpacity` sets how much of the panel colour covers the blur; with `"blur": false` the panel becomes almost opaque.
- `"matugen"` restores the wallpaper palette from `~/.config/waybar/colors.css` and the per-track cover gradient.

Manual IPC commands:

```sh
qs -n -p ~/island-shell ipc call island show
qs -n -p ~/island-shell ipc call island expand
qs -n -p ~/island-shell ipc call island expandFully
qs -n -p ~/island-shell ipc call island collapse
qs -n -p ~/island-shell ipc call island hide
qs -n -p ~/island-shell ipc call island previousTrack
qs -n -p ~/island-shell ipc call island nextTrack
qs -n -p ~/island-shell ipc call island togglePlayback
qs -n -p ~/island-shell ipc call island volumeUp
qs -n -p ~/island-shell ipc call island volumeDown
qs -n -p ~/island-shell ipc call island toggleIdleClock
qs -n -p ~/island-shell ipc call island previewConnect     # replay the connection notice
qs -n -p ~/island-shell ipc call island previewDisconnect  # replay the katana cut
```

Hyprland gesture integration is documented in [mejoras_externas.md](mejoras_externas.md). The gesture block is kept separate in `~/.config/hypr/modules/input.lua`; edit the marked block there. This project does not install that configuration file.

## Tests

The hardware-independent watcher, artwork safety and lyrics cache tests use mocks or a temporary cache, so they do not change Bluetooth state or contact any server. Run them with `make test`:

```sh
make test
```

The QML config can be started and hot-reloaded with `qs -n -p ~/island-shell`; inspect runtime messages with `qs log -p ~/island-shell`.

## Project map

- `shell.qml` starts the QuickShell scope.
- `EarbudIsland.qml` owns Bluetooth/media state, IPC, and the island layout.
- `DisconnectEffect.qml` contains the one-shot katana cut: a swell, a diagonal blade stroke with a flash, then two halves sliding apart along the cut.
- `KatanaShard.qml` is one textured half of the island, clipped along the cut line.
- `SpectrumBars.qml` renders the shared compact/expanded CAVA visualizer.
- `TrackBackdrop.qml` draws the layered Matugen tint behind the island.
- `IslandIcon.qml` and `IslandButton.qml` provide vector icons and hover/press-aware round buttons.
- `BatteryGlyph.qml` draws the compact battery indicator.
- `FadingText.qml` cross-fades single-line text (lyrics, clock).
- `lyrics.py` fetches and caches synced lyrics from LRCLIB.
- `config.json` holds the user options.
- `earbud-island-watch.sh` reports BlueZ connection transitions.
- `album-color.sh` samples bounded local/remote artwork; `matugen-palette.sh` turns that source color into Matugen roles.
- `tests/` contains mock-based watcher and artwork tests.

## Next ideas

- Show separate left/right earbud battery levels when BlueZ provides them.
