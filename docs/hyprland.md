# Hyprland and your bar

Nothing here is done for you: the island never edits your configuration. Each block comes first in Lua, for `hyprland.lua` (Hyprland 0.55 or later), and then for `hyprland.conf`, for Hyprland 0.56 or earlier. From 0.57 on `hyprland.conf` is no longer read.

## Start it with the session

```lua
-- hyprland.lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c island-shell")
end)
```

Hyprland 0.56 or earlier:

```ini
# hyprland.conf
exec-once = qs -c island-shell
```

Under [uwsm](https://github.com/Vladimir-csp/uwsm), or anything else that starts `graphical-session.target`, a user unit can do it instead (not both):

```ini
# ~/.config/systemd/user/island-shell.service
[Unit]
Description=island-shell
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart=/usr/bin/env qs -c island-shell
Restart=on-failure

[Install]
WantedBy=graphical-session.target
```

```sh
systemctl --user enable --now island-shell.service
```

## Night light

It talks to `hyprsunset`, which must be running. Start it with the session, leaving the colours as they are:

```lua
-- hyprland.lua
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprsunset --identity")
end)
```

Hyprland 0.56 or earlier:

```ini
# hyprland.conf
exec-once = hyprsunset --identity
```

## Several monitors

The island lives on one screen, chosen by the compositor. To pin it, give the `monitor` [option](configuration.md) a name from `hyprctl monitors`:

```json
{ "monitor": "DP-1" }
```

While that one is unplugged, the compositor chooses again.

## Keys

Any [command](ipc.md) can have one.

```lua
-- hyprland.lua
local island = "qs -c island-shell ipc call island "
hl.bind("SUPER + D", hl.dsp.exec_cmd(island .. "controlCenter"))
hl.bind("SUPER + C", hl.dsp.exec_cmd(island .. "calendar"))
hl.bind("SUPER + TAB", hl.dsp.exec_cmd(island .. "overview"))
```

Hyprland 0.56 or earlier:

```ini
# hyprland.conf
$island = qs -c island-shell ipc call island
bind = SUPER, D, exec, $island controlCenter
bind = SUPER, C, exec, $island calendar
bind = SUPER, TAB, exec, $island overview
```

The island announces volume and brightness whoever changes them (except a screen that dims, and comes back, because nobody is using it), so your usual keys need nothing. If your scripts also send a notification for that, you can drop it.

## Touchpad gestures

| Three fingers | |
|---|---|
| Sideways | Another view of the pill: music, clock, earbuds, workspaces; the timer has its own pill |
| `SUPER` + sideways | Another track, while the island shows the music |
| Down | Brings the island out; a long one opens its panel |
| Up | Folds it; a long one sends it away. In the notch, on the music pill with synced lyrics, any swipe up switches between the lyric line and the title |

With Lua, copy [`gestures.lua`](gestures.lua) next to your `hyprland.lua` and add `require("gestures")`. The pill follows your fingers as you change track.

With `hyprland.conf` (Hyprland 0.51 to 0.56) the island moves once the gesture ends:

```ini
gesture = 3, left, dispatcher, exec, qs -c island-shell ipc call island stepView 1
gesture = 3, right, dispatcher, exec, qs -c island-shell ipc call island stepView -1
gesture = 3, down, dispatcher, exec, qs -c island-shell ipc call island expand
gesture = 3, up, dispatcher, exec, qs -c island-shell ipc call island collapse
```

If three fingers already change your workspace, move that to four.

## Next to your bar

In bar mode the island looks for the bar at the top of the screen, Waybar or another, and sits in its middle, at its height. Leave that room free. In Waybar:

```jsonc
// ~/.config/waybar/config.jsonc
"modules-center": []
```

With no bar, it rests by the top edge. If you would rather have it come and go under your bar, set `"barMode": false` ([options](configuration.md)).

## Behind the glass

The blur comes from Hyprland 0.57 or later. Without it the glass is still dark enough to read; make it more solid with `glassOpacity`, or set `"blur": false`.

## Another compositor

The island is made for Hyprland. Without it there are no workspaces, gestures or screen-recording dot, and the pill rests as a clock. The rest only needs a compositor with layer-shell, but that has not been tried: tell us how it goes.

## Click outside to fold

While a panel is open, a click anywhere else folds it and still reaches the window underneath. That takes `hyprland.lua`. With `hyprland.conf` the player, the lyrics and the earbuds fold a moment after the pointer leaves them.

## Hyprland 0.56 or earlier

There is no blur. With `hyprland.conf`, the only form before 0.55, these are missing too:

- [Click outside to fold](#click-outside-to-fold).
- Gestures that follow your fingers: they act [once the gesture ends](#touchpad-gestures).
- `"osd": { "brightness": "keys" }`: it counts as `true`.
