# Dynamic Island for Hyprland

Your music, your earbuds and your quick settings in one pill at the top of the screen, which grows when you need it, with your notices beside it. Built with [Quickshell](https://quickshell.org).

**English** · [Español](README.es.md)

![The island turning from a pill into the player, the control centre and the calendar](docs/images/hero.webp)

## What it does

- **Music.** Cover, title and synced lyrics in the pill; controls, spectrum and the whole lyrics when you open it. Any MPRIS player works.
- **Earbuds.** A card as they connect, the charge of each one, and a katana that cuts the island in two when they leave.
- **Control centre.** Wi-Fi, Bluetooth, sound output, power, volume, brightness, night light, do not disturb and a timer. The active countdown is a ring beside the island that empties as the time goes: point at it to see the time, click to pause it, or scroll to choose how many minutes to add.
- **Calendar.** A month at a glance, with pages that turn. Connect [Google Calendar](docs/google-calendar.md) to see your agenda beside it, and choose the calendars and days that stand out.
- **On-screen display.** Volume, brightness, charger and workspace, without a second program.
- **Workspaces.** It can live in the middle of your bar and show them, and open into an overview with each screen in small.
- **Privacy.** An orange dot while something listens to the microphone, a violet one while something records the screen. Click them to see which apps listen, and to mute the microphone.
- **Next event.** With Google Calendar connected, a notice when the event's own notification is due, with a button to join its video call.
- **Manners.** It leaves while a window fills the screen, and rests at 0 % CPU when nothing happens.

<p align="center">
  <img src="docs/images/player.webp" width="32%" alt="The player">
  <img src="docs/images/control.webp" width="32%" alt="The control centre">
  <img src="docs/images/calendar.webp" width="32%" alt="The calendar">
  <img src="docs/images/earbuds.webp" width="97%" alt="The earbuds: both worn, one in its case, both in it">
  <img src="docs/images/pills.webp" width="97%" alt="The pill: workspaces, clock, earbuds, music, lyrics and timer">
</p>

## Install

You need **Hyprland**, **Quickshell 0.3** or later (with Qt 6 and Qt5Compat) and **Python 3**.
Everything else is optional: what you do not have is dimmed or left out, and the rest works.

```sh
git clone https://github.com/DiegoProvencio/dynamic-island-quickshell island-shell
cd island-shell
./install.sh            # checks what you have and links the island in ~/.config/quickshell
qs -c island-shell      # try it
```

To start it with the session, add one line to `~/.config/hypr/hyprland.conf` ([Lua config](docs/hyprland.md#start-it-with-the-session)):

```ini
exec-once = qs -c island-shell
```

<details>
<summary>Arch Linux: every package, optional ones included</summary>

```sh
sudo pacman -S --needed quickshell hyprland qt6-5compat qt6-svg python \
  bluez bluez-utils pipewire wireplumber cava imagemagick curl networkmanager upower \
  power-profiles-daemon brightnessctl hyprsunset swaync inter-font noto-fonts-cjk sound-theme-freedesktop
```

Cover colours also use [Matugen](https://github.com/InioX/matugen) (`matugen-bin` in the AUR).
</details>

## First steps

| Do this | And it |
|---|---|
| Click the pill | opens the panel that goes with what it shows |
| Right click it | opens the control centre, or closes the panel that is open |
| Move away | folds back |
| Scroll over it | changes the volume |
| Middle click it | plays or pauses |
| Rest the pointer on it | says a little more |

Give your favourite panel a key, in `hyprland.conf`:

```ini
bind = SUPER, D, exec, qs -c island-shell ipc call island controlCenter
bind = SUPER, C, exec, qs -c island-shell ipc call island calendar
```

There are [many more commands](docs/ipc.md), and [touchpad gestures](docs/hyprland.md#touchpad-gestures) too.

Connect a personal Google Calendar client with the [calendar setup guide](docs/google-calendar.md).

## Make it yours

Put only what you want to change in `~/.config/island-shell/config.json`. It applies as you save.

```json
{ "theme": "tide", "barMode": true, "workspaceLabels": "dots" }
```

| Option | What it does |
|---|---|
| `barMode` | `true`: always there, in the middle of your bar. `false`: it comes out when there is something to say |
| `idleClock` | Without bar mode, rest as a small clock instead of hiding |
| `shape` | `"pill"`, floating in the bar, or `"notch"`, hanging from the top edge |
| `theme` | `"tide"`, dark glass, or `"matugen"`, your wallpaper's colours |
| `workspaceLabels` | `"numbers"`, `"kanji"`, `"dots"` or your own list |
| `barScale` | Size of the pill, 0.8 to 1.6 |
| `language` | `"auto"`, `"en"` or `"es"` |
| `monitor` | Which screen it lives on |

[Every option](docs/configuration.md) has its own line.

## If something is wrong

- `make doctor` says what is missing and what it is for. It changes nothing.
- `qs log -c island-shell` shows what the island complains about.
- **It covers my bar.** Leave the middle of the bar empty ([how](docs/hyprland.md#next-to-your-bar)), or set `"barMode": false`.
- **Only one battery level for my earbuds.** That is all most brands tell. [Which ones tell more](docs/earbuds.md).

Still stuck? Open an issue with the output of both commands.

## Learn more

[Configuration](docs/configuration.md) · [Hyprland and your bar](docs/hyprland.md) · [Commands](docs/ipc.md) · [Earbuds](docs/earbuds.md) · [How it is built](docs/architecture.md) · [Contributing](CONTRIBUTING.md)

## Thanks

To [Tide Island](https://github.com/enhaoswen/Tide-Island-New), which inspired the look and several ideas; [Gadgetbridge](https://gadgetbridge.org/gadgets/headphones/oppo/), which documented the earbuds' protocol; [LRCLIB](https://lrclib.net) and [spotifast](https://github.com/crmne/spotifast) for the lyrics; and [Quickshell](https://quickshell.org), which makes it possible.

[MIT licence](LICENSE).
