# Dynamic Island for Hyprland

<!-- VIDEO: drag the demo video here in GitHub's web editor. A video file kept in the repository does not play inside a README. -->

Your music, your earbuds and your quick settings in one pill at the top of the screen, which grows when you need it, with its notices as cards in the top right corner. Built with [Quickshell](https://quickshell.org).

**English** · [Español](README.es.md)

![The pill, showing a line of lyrics, opens into the player, and the song changes along with its cover and colours](docs/images/hero.webp)

## What it does

- **Music.** Cover, title and synced lyrics in the pill; controls, spectrum and the whole lyrics when you open it. Any MPRIS player works.
- **Earbuds.** A card as they connect, the charge of each one, and a katana that cuts the island in two when they leave.
- **Control centre.** Wi-Fi, Bluetooth, sound output, power, volume, brightness (built-in screens), night light, do not disturb and a timer. The countdown runs in a capsule beside the island that empties as the time goes: click it to pause, or point at it to add minutes or cancel it.
- **Calendar.** A month at a glance, with pages that turn. Connect [Google Calendar](docs/google-calendar.md) to see your agenda beside it, and choose the calendars and days that stand out.
- **Power modes.** Choose one in the control centre. When a click on the round button changes the mode, a short animated scene crosses it: wind, calm water or fire.
- **On-screen display.** Volume, brightness, charger and workspace, without a second program. Plug in the charger and the pill says "Charging", with a light that runs along it once.
- **Scroll for volume.** Turn the wheel over the pill or the player.
- **Gestures.** Three fingers on the touchpad change the view, open and fold the island and, with Super, change the track ([below](#gestures)).
- **Workspaces.** It can live in the middle of your bar and show them, and open into an overview with each screen in small. While a special workspace is open, a light glows around the island.
- **Two shapes.** A floating pill, or a black notch that hangs from the top edge of the screen.
- **Privacy.** An orange dot while something listens to the microphone, a violet one while something records the screen. Click them to see which apps listen, and to mute the microphone.
- **Next event.** With Google Calendar connected, a notice when the event's own notification is due, with a button to join its video call.
- **Manners.** It leaves while a window fills the screen, and rests at 0 % CPU when nothing happens.

<p align="center">
  <img src="docs/images/player.webp" width="32%" alt="The player, with the cover, the spectrum, the controls and a line of the lyrics">
  <img src="docs/images/control.webp" width="32%" alt="The control centre, with the fire of the Performance power mode in its button">
  <img src="docs/images/calendar.webp" width="32%" alt="The calendar, with the month and the agenda beside it">
  <img src="docs/images/earbuds.webp" width="97%" alt="The earbuds in three states: both in your ears, one in the case, both in the case">
  <img src="docs/images/pills.webp" width="97%" alt="Four pills: the workspaces, a timer beside the clock, the charger, and the privacy dots">
</p>

## Install

You need **Hyprland**, **Quickshell 0.3** or later (with Qt 6 and Qt5Compat) and **Python 3**.
Everything works from Hyprland 0.57; 0.56 and earlier [go without a few things](docs/hyprland.md#hyprland-056-or-earlier).
Everything else is optional: what you do not have is dimmed or left out, and the rest works.

```sh
git clone https://github.com/DiegoProvencio/dynamic-island-quickshell island-shell
cd island-shell
./install.sh            # checks what you have and links the island in ~/.config/quickshell
qs -c island-shell      # try it
```

To start it with the session, add to `~/.config/hypr/hyprland.lua` ([Hyprland 0.56 or earlier](docs/hyprland.md#start-it-with-the-session)):

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c island-shell")
end)
```

You need no bar. If you have Waybar, leave its `"modules-center"` empty, so the island can sit there ([how](docs/hyprland.md#next-to-your-bar)).

<details>
<summary>Arch Linux: every package, optional ones included</summary>

```sh
sudo pacman -S --needed quickshell hyprland qt6-5compat qt6-svg qt6-imageformats python \
  bluez bluez-utils pipewire wireplumber cava imagemagick matugen networkmanager upower \
  power-profiles-daemon brightnessctl hyprsunset libsecret inter-font noto-fonts-cjk
```

Enable the `bluetooth`, `NetworkManager` and `power-profiles-daemon` services. Do not disturb uses SwayNC, dunst or mako: add `swaync` only if you have none.
</details>

**Update:** `git pull` in that folder; the island reloads by itself.

**Remove:** `scripts/gcal.py disconnect --forget` (if you connected Google), `qs kill -c island-shell`, `./install.sh --uninstall`, then delete your Hyprland line and the folder; settings stay in `~/.config/island-shell`.

## What goes on the network

Lyrics ([LRCLIB](https://lrclib.net) learns what you play, browser videos included; `"lyrics": false` stops it), covers, and Google Calendar if you connect it. [Details](docs/configuration.md#what-goes-on-the-network).

## First steps

| Do this | And it |
|---|---|
| Click the pill | opens the panel that goes with what it shows |
| Right click it | opens the control centre, or closes the panel that is open |
| Move away | folds back |
| Scroll over it | changes the volume |
| Middle click it | plays or pauses |
| Rest the pointer on it | says a little more |

Give your favourite panel a key, in `hyprland.lua` ([Hyprland 0.56 or earlier](docs/hyprland.md#keys)):

```lua
local island = "qs -c island-shell ipc call island "
hl.bind("SUPER + D", hl.dsp.exec_cmd(island .. "controlCenter"))
hl.bind("SUPER + C", hl.dsp.exec_cmd(island .. "calendar"))
```

There are [many more commands](docs/ipc.md).

Connect a personal Google Calendar client with the [calendar setup guide](docs/google-calendar.md).

## Gestures

| Three fingers | And it |
|---|---|
| Sideways | shows another view of the pill |
| `SUPER` + sideways | changes the track, while the island shows the music |
| Down | comes out; a long swipe opens its panel |
| Up | folds; a long swipe sends it away |

They are not on until you add them: copy [`docs/gestures.lua`](docs/gestures.lua) next to your `hyprland.lua` and add `require("gestures")` (Hyprland 0.55 or later). With `hyprland.conf` there are [fewer, without `SUPER`](docs/hyprland.md#touchpad-gestures).

## Make it yours

Put only what you want to change in `~/.config/island-shell/config.json`. It applies as you save.

```json
{ "theme": "tide", "barMode": true, "workspaceLabels": "dots" }
```

| Option | What it does |
|---|---|
| `barMode` | `true`: always there, top centre, with or without a bar. `false`: it comes out when there is something to say |
| `idleClock` | Without bar mode, rest as a small clock instead of hiding |
| `shape` | `"pill"`, floating in the bar, or `"notch"`, hanging from the top edge |
| `theme` | `"tide"`, dark glass, or `"matugen"`, your wallpaper's colours |
| `workspaceLabels` | `"numbers"`, `"kanji"`, `"dots"` or your own list |
| `barScale` | Size of the pill, 0.8 to 1.6 |
| `language` | `"auto"`, `"en"` or `"es"` |
| `monitor` | Its screen, such as `"DP-1"` from `hyprctl monitors`; empty, Hyprland chooses |

[Every option](docs/configuration.md) has its own line.

## If something is wrong

- `make doctor` (or `./tests/doctor.sh`) says what is missing and what it is for. It changes nothing.
- `qs log -c island-shell` shows what the island complains about.
- **It covers my bar.** Leave the middle of the bar empty ([how](docs/hyprland.md#next-to-your-bar)), or set `"barMode": false`.
- **Only one battery level for my earbuds.** That is all most brands tell. [Which ones tell more](docs/earbuds.md).

Still stuck? Open an issue with the output of both commands.

## Learn more

[Configuration](docs/configuration.md) · [Hyprland and your bar](docs/hyprland.md) · [Commands](docs/ipc.md) · [Earbuds](docs/earbuds.md) · [How it is built](docs/architecture.md) · [Contributing](CONTRIBUTING.md)

## Thanks

To [Tide Island](https://github.com/enhaoswen/Tide-Island-New), which inspired the look and several ideas; [Gadgetbridge](https://gadgetbridge.org/gadgets/headphones/oppo/), which documented the earbuds' protocol; [LRCLIB](https://lrclib.net) and [spotifast](https://github.com/crmne/spotifast) for the lyrics; and [Quickshell](https://quickshell.org), which makes it possible.

[MIT licence](LICENSE).
