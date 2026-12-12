# Dynamic Island for Quickshell

A Hyprland/Quickshell popup for Bluetooth earbuds and media playback.

## Run

```sh
qs -p /path/to/island-shell
```

Replace `/path/to/island-shell` with this repository's location. Bluetooth state uses `bluetoothctl` plus Bash and standard core utilities (`timeout` caps each query when installed); media uses Quickshell's MPRIS service, both to follow the player and to command it; the spectrum uses CAVA with PipeWire. Matugen, ImageMagick, Python 3 and `curl` create a per-track palette from local or remote cover art. The Matugen command uses `--dry-run`, and remote artwork is limited to HTTP(S), bounded by a timeout and size limit, and processed with ImageMagick resource limits.

The island turns into the device's card when an audio device connects, then goes back to what it was showing (with a panel open, the card waits until the panel folds). On Bluetooth link loss (for example, when the earbuds go into their case) the katana falls: see *The katana cut*. The watcher asks BlueZ for connected devices only. It runs as soon as Quickshell's Bluetooth service reports a connection change, a few more times every 2.5 seconds while profiles settle, and otherwise once a minute as a safety net (every 2.5 seconds if no adapter is available); a temporary query failure preserves the last known state instead of fabricating a disconnect. The connection view draws the earbuds themselves, each one filled to its own charge, next to the device name (see *Earbuds*). Surface, text, borders, and accents use Matugen's generated `~/.config/waybar/colors.css`; that file is watched for theme updates.

### Earbuds

The left bud, the right bud and their case are three pieces of glass that hold their charge like a liquid. Colour appears only when it means something: green while charging, amber under 35 %, red under 15 %. A bud out of the ear dims and tilts. Collapsed, the pill is as tall as the others: the buds, their name and the lower charge; it widens under the pointer, and as they connect, to tell each one's charge or what they are doing. Expanded, the case stands between the two buds to scale, over a selector for noise cancelling, normal and ambient sound.

What happens to the case is drawn as it happens, from what the earbuds report: which place each bud is in, and the case's charge, which it gives only while its lid is open (closed it says 0). So the lid opens and closes with the real one while the panel is up, and a bud that is put away rises, crosses over and goes down into its well, or the other way round. Two limits: a closed case and one out of reach look the same to the protocol, so both are drawn closed, dimmed, with the last reading and its age; and what changed while nobody was looking is shown as it is, without a trip that was not seen.

BlueZ gives a single level for the pair. The rest comes from `scripts/earbuds.py`, which speaks the protocol that realme, OPPO and OnePlus earbuds share over RFCOMM (the facts of it are documented by [Gadgetbridge](https://gadgetbridge.org/gadgets/headphones/oppo/); the code here is its own). It finds the channel through SDP, reads on start, then listens for the changes the earbuds announce. The link is open only while the earbuds are on the screen, plus two seconds. It changes nothing on the earbuds unless you pick a noise mode, which only realme ones offer. With any other brand, or if they do not answer, both buds show BlueZ's level; `"earbudDetails": false` turns the link off.

### The katana cut

When the earbuds disconnect, the two step aside and the island holds its breath: it draws in, dims, and the edge of the blade gleams where it will come in. The stroke falls between the buds, lights the glass on both sides and throws sparks. For a moment nothing moves and light shows through the cut; then the upper half slides down the blade, the halves come apart with their edges still hot, each with its earbud, and turn to dust from the far ends as they fall. In bar mode the island grows back meanwhile out of the light in the gap.

It is one picture of the island and two shaders in `assets/shaders` (`katana`, and `sparks`, a mesh with a quad per spark), all driven by one clock in `DisconnectEffect.qml`, so any instant can be drawn on its own. They are compiled ahead with `make shaders` (needs `qsb`, from `qt6-shadertools`); the compiled files are in the repository, so running the island does not need it. The cut lasts 1.1 s and takes about 1.6 ms of an integrated Intel GPU per frame. `previewDisconnect` over IPC replays it.

### Music

While music is playing, the compact island is minimal and sized to its content: only the current synced lyric line, or a small cover, the title and the artist (if there is room) when there is no line to show (no synced lyrics, or an instrumental gap), plus the timer ring while a timer runs. The island morphs to fit each line. The cover and the CAVA spectrum live in the expanded player, and CAVA only runs while it is open.

A seek does not interrupt the music view. Browsers report a pause for as long as the seek bar is held, and players can leave the bus for a moment between tracks, so `MediaController` tells those apart from a real stop: a pause under 0.3 s does not show at all; a longer one dims the pill and puts a pause sign on the cover, and the island lets the music go 5 s later (1.2 s if the player stopped or closed). With several players the island follows one, shows its metadata and sends the buttons to it: it keeps the current one while it plays, and moves to another that plays when it stops.

A restrained Matugen gradient takes its tint from the track cover without displaying it as a background image. During horizontal swipes, the background stays fixed while the content moves inside a clipped viewport and fades at its edge. The next track's Matugen gradient fades in over the previous one before its content enters from the opposite side. Swipes are prepared ahead: the palettes of recent covers are kept, the previous cover stays decoded, and with [spotifast](https://github.com/crmne/spotifast) the next track in its queue (read from `~/.local/state/spotifast/session.json`) has its cover and palette ready before you swipe, so its content enters at once while the gradient fades in. Three-finger down expands the island into the media panel: cover art, title and artist, CAVA, a draggable seek bar, playback controls with shuffle and repeat (when the player supports them), and a bottom row with the current lyric line (or the player's name), the volume and the control centre. A short upward gesture folds the panel, then hides the compact island; a long upward gesture hides it immediately.

Track controls stay hidden in the compact pill. A three-finger horizontal swipe changes the collapsed island's view (see *Collapsed views*). Super + a three-finger horizontal swipe changes track and slides the contents inside the island, only while the island shows the music: the collapsed music view or the expanded player. Elsewhere that gesture does nothing. A short downward gesture reveals the compact pill, while a downward gesture of at least 140 units expands it. Expanding opens the panel that goes with the view on screen: the music view opens the player, the clock and the timer the control centre, the earbuds their details, and the workspace pill the workspace overview, a tile per workspace with the icons of the apps open on it (click a tile to go there). A click does the same, except on the workspace pill, where it goes to the kanji under the pointer and opens the control centre elsewhere. These gestures are in the clearly marked `ISLAND DINÁMICA — GESTOS DEL TOUCHPAD` block in `~/.config/hypr/modules/input.lua`. Change the finger count or thresholds there. Four-finger horizontal swipes still switch workspaces.

## Dependencies

Check this machine from the repository with `make doctor`, which runs a read-only check. It prints one line per item: `OK`, `FALTA` (missing and required) or `OPCIONAL` (missing and optional). It exits 1 when a required item is missing. It installs nothing and changes no state.

### Commands

| Command | Kind | Used for | Arch package |
|---|---|---|---|
| `qs` | required | Quickshell: runs the shell and IPC | `quickshell` |
| `bluetoothctl` | required | Bluetooth connection state and battery (BlueZ) | `bluez-utils` |
| `cava` | required | Spectrum in the expanded player | `cava` |
| `matugen` | required | Palettes from the wallpaper and cover art | AUR: `matugen-bin` (or `matugen`) |
| `magick` or `convert` | required | Decoding cover art (ImageMagick) | `imagemagick` |
| `python3` | required | `lyrics.py`, `earbuds.py` and the URL check in `album-color.sh` | `python` |
| `curl` | required | Remote cover art | `curl` |
| `hyprctl` | required | Monitors, layers, clients, workspace dispatch | `hyprland` |
| `bash`, `env`, `sh`, `sed`, `grep`, `head`, `tr`, `od`, `mktemp`, `mkdir`, `mv`, `rm`, `printf`, `find`, `dirname`, `id`, `cat`, `ls` | required | Helper scripts and the `sh -c` commands in QML | `bash`, `sed`, `grep`, `coreutils`, `findutils` |
| `swaync-client` | optional | Do-not-disturb toggle (SwayNC) | `swaync` |
| `hyprsunset` | optional | Night light | `hyprsunset` |
| `brightnessctl` | optional | Brightness changes | `brightnessctl` |
| `pw-play` | optional | Timer sound | `pipewire-audio` |
| `systemd-inhibit` | optional | Caffeine (idle inhibitor) | `systemd` |
| `busctl` | optional | Keeps the lyrics in step with the player | `systemd` |
| `timeout` | optional | Caps BlueZ and quick-toggle queries | `coreutils` |

### Services, libraries and files

| Item | Kind | Used for | Arch package |
|---|---|---|---|
| PipeWire with WirePlumber | required | Volume OSD, CAVA and the microphone dot | `pipewire`, `wireplumber` |
| BlueZ daemon | required | Bluetooth connections | `bluez` |
| Hyprland | required | Workspaces, gestures, window list | `hyprland` |
| Quickshell and Qt5Compat GraphicalEffects QML modules (`/usr/lib/qt6/qml`) | required | QML imports | `quickshell`, `qt6-5compat` |
| Qt SVG | required | SVG icons | `qt6-svg` |
| power-profiles-daemon | optional | Power profile tile | `power-profiles-daemon` |
| NetworkManager | optional | Wi-Fi tile | `networkmanager` |
| UPower | optional | Laptop battery and charger OSD | `upower` |
| spotifast | optional | Spotify lyrics cache and next track | upstream: [spotifast](https://github.com/crmne/spotifast) |
| Inter font | optional | UI font | `inter-font` |
| Noto Sans CJK JP font | optional | Kanji in the workspace pill | `noto-fonts-cjk` |
| `/usr/share/sounds/freedesktop/stereo/complete.oga` | optional | Timer sound | `sound-theme-freedesktop` |
| `~/.config/waybar/colors.css` | optional | Matugen colours | written by Matugen (see *Fixed paths*) |

Install the official packages in one step (Matugen comes from the AUR, spotifast from its upstream repository):

```sh
sudo pacman -S --needed quickshell bluez bluez-utils cava imagemagick python curl hyprland pipewire wireplumber qt6-5compat qt6-svg power-profiles-daemon networkmanager upower brightnessctl hyprsunset swaync pipewire-audio noto-fonts-cjk inter-font sound-theme-freedesktop
```

## Features inspired by Tide Island

Several behaviours follow [Tide Island](https://github.com/enhaoswen/Tide-Island-New), adapted to QML:

- **Synced lyrics.** For Spotify tracks played in [spotifast](https://github.com/crmne/spotifast), `lyrics.py` first reads Spotify's own lyrics from spotifast's local cache (`~/.cache/spotifast/lyrics`), so the island shows the same synced text as the client; nothing is sent anywhere for that. When Spotify has no synced lyrics, it looks the track up on [LRCLIB](https://lrclib.net) and caches the result (including misses, for three days) under `~/.cache/island-shell/lyrics`. Only artist, title and duration are sent there; with several artists ("A, B") the main one is tried too. A lookup still running when the track changes is stopped. The compact pill shows the current line instead of the title, and the expanded player shows it in its bottom row. One line is gone before the next one can be read. While lyrics are on screen the player is asked for its position every 20 seconds and after each change of track or state (`player-position.sh`), because Quickshell only extrapolates it and a song that loads slowly would run ahead for good. Lines come a quarter of a second early, except on a Bluetooth output, which plays that much later.
- **Lyrics panel.** The lyric line in the player (or `lyrics` over IPC) opens the whole synced text, centred on the current line. Click a line to seek to it. Without synced lyrics the panel shrinks to a note.
- **Control centre.** Click the clock, the timer or the workspace pill, or the sliders button in the player. The main page has the time and date (they open the calendar), the battery with the time left, Wi-Fi, Bluetooth, do-not-disturb (SwayNC), night light (hyprsunset), caffeine (a systemd idle inhibitor), microphone mute, power profile, volume, brightness and a timer. Unavailable services are dimmed. Four pages slide in over it, each headed by a card with what is in use and as tall as what it holds: Wi-Fi (networks in range; a new one asks for its password in its row, enterprise ones have to be set up elsewhere first), Bluetooth (paired devices, connect and disconnect; the earbuds in use show both levels and open their panel), sound output with its volume (the round button by the volume) and power (the battery, as a card filled to its level, and the three profiles). On the Wi-Fi and Bluetooth tiles the round icon switches the service and the rest opens its page. Escape goes back a page, then closes; so does a click elsewhere.
- **Calendar.** Month view, Monday first, as tall as the weeks the month has; scroll or use the arrows to change month, and *Hoy* to come back. The months are pages hung from their top edge: going on lifts the page off the next one, going back lays it down again. Pressing again midway redirects the page that is turning, so quick presses never queue up.
- **Timer.** Runs as a pill with a progress ring, or as a small ring in the music pill while music plays. With the pointer on it the pill widens to pause it, cancel it or add five minutes, as the control centre does. Paused, it dims and the ring carries a pause sign; the last ten seconds beat. It survives a config reload, not a restart.
- **Notices.** Timer completion (with a button for five more minutes), low battery of the laptop and of the earbuds (20 % and 10 %; the earbuds' while the island follows them) and your own scripts through `notice "<title>" "<detail>"`. One that arrives while another is up waits for its turn, up to four; each stays as long as it takes to read, and the pointer holds it. SwayNC stays the notification daemon.
- **Privacy dots.** A dot at the end of the pill: orange while an app listens to the microphone (PipeWire; not when the microphone is muted), violet while something captures the screen (Hyprland's `screencast` event, so a capture that began before the island did is not seen). The microphone button of the control centre then carries the name of the app, and a click mutes it. The camera is not covered: most programs open it without PipeWire. `"privacy": false` turns the dots off.
- **Auto fold.** An expanded island folds back when you click anywhere outside it, or once the pointer has stayed away from it for 1.5 s (`"foldDelayMs"`); opened by gesture or shortcut without the pointer ever on it, it waits 3 s (`"foldUntouchedMs"`). The player, lyrics and earbud panels never take keyboard focus, like the collapsed island, so you can keep working while they are open; for them the click outside comes from a temporary non-consuming left-click bind that the island adds to Hyprland (Lua config) only while a panel is open, so the click still reaches the window underneath. The control centre and calendar take the keyboard, close on a click elsewhere through a focus grab, and on Escape. Set `"autoFold": false` to turn the timed fold off.
- **Collapsed views.** A three-finger horizontal swipe steps through the views available right now: music (lyrics), timer, clock, earbuds (name and battery) and, in bar mode, workspaces. Left shows the next one, right the previous one; the command is sent once, when the gesture ends, and swipes shorter than 60 units are ignored, as is any swipe while a panel is open or the island is hidden. Over a volume or workspace OSD the swipe ends the OSD so the new view shows at once. The chosen view stays even while music plays; it returns to the automatic choice when it is no longer available (music stops, earbuds disconnect) or when you swipe back to the automatic one. Over IPC: `view clock` (or `music`, `timer`, `device`, `workspaces`, `""` for automatic; an unknown name such as `?` only reports the current view), `stepView 1` / `stepView -1` and `viewSwipe <offset>`.
- **Workspace indicator.** Switching workspace briefly shows the same pill as Waybar's `hyprland/workspaces#kanji` module: workspaces 1–5 always (plus any other open one) as kanji, the active one on a `primary_fixed` pill, sized from Waybar's pill (41 px tall, converted through `QT_SCALE_FACTOR`) times `barScale`, which also sets the height of the collapsed island (1 = Waybar's size, default 1.15, range 0.8–1.6). The focused one sits on a single highlight that flows between kanji like a drop: it stretches towards the new one and its tail catches up. Click a kanji to switch to that workspace (also `ipc call island focusWorkspace <n>`; it uses the Lua or classic dispatcher depending on the Hyprland config). A special workspace (`togglespecialworkspace`, e.g. Super+A for `special:magic`) is not shown as a slot of its own: the highlight stays on the workspace underneath, the one Super+A returns to, but it turns Matugen's `tertiary` tone (pink by default) with a halo that breathes three times, the other kanji dim, and the island's rim takes the same tone in every compact view, so it never looks like the plain workspace. Opening or closing it does not interrupt what the island is showing. Clicking that workspace while the special one is open closes it, as does `ipc call island toggleSpecial ""` (`toggleSpecial magic` toggles a named one). Set `"workspace": false` under `osd` to turn it off.
- **Cover accent.** The spectrum, active buttons and a soft glow take their colour from the cover's Matugen palette; `"coverAccent": false` restores the fixed violet.
- **System OSD.** Volume (PipeWire default sink), screen brightness (`/sys/class/backlight`, watched through inotify) and plugging/unplugging the charger (UPower) briefly turn the island into a slim indicator: a bar and its percentage for the levels (amber above 100 %), the battery for the charger. It never interrupts the expanded panel. If your volume/brightness scripts also send notifications, you can drop those `notify-send` calls to avoid duplicates.
- **Idle clock (optional).** With `"idleClock": true` the island never fully hides: it rests as a small clock pill that widens to show the date on hover. `hide` still dismisses it until the next event. A manual `show` with no earbuds connected also shows the clock instead of an empty device card.
- **Full screen.** While a window fills the island's monitor (a video, a game) the island leaves, in bar mode too, and comes back when that ends or you switch workspace. Notices, the volume and brightness OSD and the earbuds connecting still come out over it and leave when done, and a shortcut or gesture still opens it. A maximised window does not count.
- **Pointer interaction.** Hovering grows the island slightly and keeps a summoned island open. Left click expands it, right click folds it, middle click toggles playback, and the scroll wheel changes the volume.
- **Optimistic play/pause.** The play button flips immediately and reconciles once the player confirms.

## Configuration

`config.json` is read at start-up and reloaded whenever it changes:

```json
{
    "idleClock": false,
    "use24h": true,
    "hoverEffects": true,
    "lyrics": true,
    "osd": { "volume": true, "brightness": true, "power": true, "workspace": true },
    "osdTimeoutMs": 1400,
    "theme": "tide",
    "blur": true,
    "glassOpacity": 0.85,
    "coverAccent": true,
    "batteryWarnings": true,
    "privacy": true,
    "earbudDetails": true,
    "timerSound": true,
    "nightTemperature": 4500,
    "barScale": 1.15,
    "barMode": false,
    "autoFold": true,
    "foldDelayMs": 1500,
    "foldUntouchedMs": 3000
}
```

Missing keys fall back to these defaults, which live in `config.js`. The `config.json` in the repository differs in one key: it sets `"barMode": true`, so it starts in bar mode, while the built-in default is `false`.

Every value is validated: a switch must be `true` or `false` and a number must be a JSON number (not a string), otherwise the default is used; `theme` must be `"tide"` or `"matugen"`; unknown keys are ignored. Numbers are clamped: `osdTimeoutMs` 300–10000, `glassOpacity` 0.2–1, `nightTemperature` 1000–20000 K, `barScale` 0.8–1.6, `foldDelayMs` and `foldUntouchedMs` 300–60000. If the file is not valid JSON, the last valid settings stay.

`toggleBarMode` and `toggleIdleClock` over IPC override the file in memory: the override survives saving `config.json` and reloading the shell, until you edit that same key in the file (your edit wins) or restart Quickshell.

### Bar mode

With `"barMode": true` the island becomes the centre of the top bar instead of a popup under it:

- It sits on Waybar's bar (it ignores Waybar's reserved space and centres itself vertically on the bar, measured from `hyprctl layers -j` and re-measured whenever Waybar opens or closes).
- When idle it rests as the workspace pill (Waybar's `hyprland/workspaces#kanji` look, with a highlight that slides between workspaces) and morphs from there into the music pill, the OSD, notices, the timer and the panels, then folds back to the workspaces.
- Switching workspace while it rests on the pill animates the pill itself; while it shows something else the change appears as the workspace OSD.
- `hide` (and the long upward gesture) fold it back to the workspace pill instead of hiding it.
- Only a full-screen window makes it leave the bar.
- Left click on a kanji switches workspace; on the rest of the pill it opens the control centre.

Leave Waybar's workspaces module out of `modules-center` (`"modules-center": []`), otherwise it is drawn twice. `ipc call island toggleBarMode` switches the mode at runtime (see the overrides note above).

### Design scale and motion

`qml/tokens.js` holds the text sizes, radii, margins, times and springs the views share; add a value there before using a new one. The card moves with a spring (`SpringMorph`), which keeps its speed when it is sent elsewhere midway: opening overshoots by under 2 %, folding not at all. Every view is laid out at its own final size (`viewSizes` in `EarbudIsland.qml`), so nothing re-flows during a morph, and the old view leaves before the new one enters. What two views share is the same object in both and travels between them (`Traveller`): the cover, the title and the lyric line (pill, player, lyrics), the clock (pill, control centre), each earbud (pill, panel) and each workspace, whose kanji grows into its tile of the overview. The panels grow with the card as one surface, and their rows settle one after the other (`Rise`).

### Themes

- `"tide"` (default) follows Tide Island's material: glossy near-black glass (`#08080a`) blurred by the compositor through `ext-background-effect-v1` (Hyprland 0.57+), a white top sheen, an edge lit from above, white text and controls with `#8e8e93` secondary text, spectrum bars in the cover accent (violet `#b56cff` without one, dimmed to `#5f4b72` when paused), and iOS system colours for battery levels. `glassOpacity` sets how much of the panel colour covers the blur; with `"blur": false` the panel becomes almost opaque.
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
qs -n -p ~/island-shell ipc call island controlCenter      # toggles the panel
qs -n -p ~/island-shell ipc call island calendar
qs -n -p ~/island-shell ipc call island overview          # workspace overview
qs -n -p ~/island-shell ipc call island focusWorkspace 3
qs -n -p ~/island-shell ipc call island toggleSpecial magic
qs -n -p ~/island-shell ipc call island view clock
qs -n -p ~/island-shell ipc call island stepView 1
qs -n -p ~/island-shell ipc call island clickOutside
qs -n -p ~/island-shell ipc call island toggleBarMode
qs -n -p ~/island-shell ipc call island lyrics
qs -n -p ~/island-shell ipc call island startTimer 25      # minutes
qs -n -p ~/island-shell ipc call island toggleTimer        # pause / resume
qs -n -p ~/island-shell ipc call island cancelTimer
qs -n -p ~/island-shell ipc call island toggleCaffeine
qs -n -p ~/island-shell ipc call island notice "Title" "Detail"
qs -n -p ~/island-shell ipc call island previewConnect     # replay the connection notice
qs -n -p ~/island-shell ipc call island previewDisconnect  # replay the katana cut
```

Hyprland gesture integration is documented in [mejoras_externas.md](docs/mejoras_externas.md). The gesture block is kept separate in `~/.config/hypr/modules/input.lua`; edit the marked block there. This project does not install that configuration file.

## Tests

The hardware-independent watcher, earbuds protocol, artwork safety, quick toggles and lyrics cache tests use mocks, recorded answers or a temporary cache, so they do not change Bluetooth state or contact any server. Run them with `make test`:

```sh
make test
```

The QML config can be started and hot-reloaded with `qs -n -p ~/island-shell`; inspect runtime messages with `qs log -p ~/island-shell`.

## Fixed paths

These paths are hard-coded. If your layout differs, change them in the files named here:

- `~/.config/waybar/colors.css` is Matugen's output. `ThemeController.qml` reads it and watches it for theme updates, and `album-color.sh` takes its fallback primary colour from it.
- `~/.config/matugen/config.toml` is passed to `matugen` by `matugen-palette.sh` (`--config`).
- `~/island-shell` appears in every `qs -n -p ~/island-shell ipc call island …` command of the `ISLAND DINÁMICA — GESTOS DEL TOUCHPAD` block in `~/.config/hypr/modules/input.lua`. Replace it there if the repository lives elsewhere.

## Project map

Layout: `shell.qml` and `config.json` stay at the root; the QML and JavaScript live in `qml/`, helper scripts in `scripts/`, the shaders, cava and ImageMagick configuration in `assets/`, notes in `docs/` and the tests in `tests/`.

- `shell.qml` starts the QuickShell scope.
- `EarbudIsland.qml` owns Bluetooth/media state, IPC, the choice of what the island shows (`mode`) and the card that morphs between views.
- `ModeView.qml` is the base of every view: it fades in while `mode` names it. The collapsed views are `CompactWorkspacesView.qml`, `CompactClockView.qml`, `CompactOsdView.qml`, `CompactTimerView.qml`, `CompactNoticeView.qml`, `CompactDeviceView.qml` and `CompactMusicView.qml`; the expanded ones are `PlayerView.qml` and `DeviceDetailsView.qml`.
- `EarbudsController.qml` runs `earbuds.py` while the earbuds are on screen and holds what they report; `EarbudArt.qml` draws a bud and `CaseArt.qml` the case with its lid, filled to their level; `DockingBud.qml` moves a bud in and out of the case.
- `ThemeController.qml` (Tide/Matugen colours, `colors.css`, the cover palette fade), `WorkspaceController.qml` (workspaces, the special workspace, Waybar's position, the apps per workspace), `OsdController.qml` (volume, brightness and power changes, low-battery warnings) and `TimerController.qml` (the countdown, kept across reloads) hold the non-visual state; `EarbudIsland.qml` reads them and keeps the same property names for the views.
- `logic.js` holds pure helpers (lyrics, workspaces, Hyprland and CSS parsing) tested in `tests/qml`.
- `PrivacyDots.qml` draws the microphone and screen dots from `SystemController`.
- `Glint.qml` is a band of light at the blade's angle (`assets/shaders/glint.frag`): it runs along the glass when the earbuds connect, and the island is born out of it after the cut.
- `GlassRim.qml` draws the lit edge of the card (`assets/shaders/rim.frag`): bright along the top, fading down the sides, with a little light back from below.
- `DisconnectEffect.qml` plays the katana cut: it freezes the island into a picture and runs the clock its shaders follow.
- `SpectrumBars.qml` renders the shared compact/expanded CAVA visualizer.
- `TrackBackdrop.qml` draws the layered Matugen tint behind the island.
- `IslandIcon.qml` and `IslandButton.qml` provide vector icons and hover/press-aware round buttons.
- `BatteryGlyph.qml` draws the compact battery indicator.
- `FadingText.qml` swaps single-line text (lyrics).
- `imagemagick/policy.xml` restricts ImageMagick to plain raster decoders for cover art (used by `album-color.sh`).
- `WorkspaceRow.qml` is the Waybar-style kanji workspace row with the sliding highlight (resting pill in bar mode and workspace OSD).
- `PanelView.qml` hosts the large panels: `ControlCenter.qml`, `CalendarView.qml`, `LyricsView.qml` and `WorkspaceOverview.qml` (the apps open on each workspace, read from `hyprctl clients -j` while it is open).
- `ControlTile.qml`, `RoundToggle.qml`, `LevelSlider.qml`, `LevelRing.qml` and `SegmentedControl.qml` are the shared controls.
- `Traveller.qml` (with `TravellingText.qml` and `TravellingTile.qml`) carries an element from one view to another; `Rise.qml` brings in the rows of a panel.
- `player-position.sh` samples a player's MPRIS position; `MediaController.qml` corrects its own with it.
- `quick-toggles.sh` reads and sets do-not-disturb and night light.
- `lyrics.py` reads Spotify's lyrics from spotifast's cache, or fetches and caches synced lyrics from LRCLIB.
- `config.json` holds the user options; `Config.qml` loads it and `config.js` holds the defaults and validation.
- `earbud-island-watch.sh` reports BlueZ connection transitions.
- `earbuds.py` reads the charge of each earbud and of the case, where they are and the noise mode, and sets the last.
- `album-color.sh` samples bounded local/remote artwork; `matugen-palette.sh` turns that source color into Matugen roles, and exits 3 when it had to use the theme colour instead (such palettes are not cached).
- `tests/` contains mock-based watcher and artwork tests, plus `doctor.sh`, the read-only dependency check behind `make doctor`.
