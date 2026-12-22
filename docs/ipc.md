# Commands

Everything the island does can be asked for from a key, a gesture or a script:

```sh
qs -c island-shell ipc call island <command> [argument]
```

If you run it from the clone instead of installing it, use `qs -p /path/to/island-shell` in place of `qs -c island-shell`. `ipc show` lists them all.

| Panels | |
|---|---|
| `controlCenter` | Open or close the control centre |
| `privacy` | Open what is using the microphone and the screen |
| `calendar` | … the calendar |
| `overview` | … the windows of each workspace |
| `lyrics` | … the whole lyrics |
| `expand` | Bring the island out; if it is out, open its panel |
| `expandFully` | Straight to the panel |
| `collapse` | Fold it. In the notch, on the music pill with synced lyrics, switch between the lyric line and the title |
| `show`, `hide` | Bring out the pill for a moment, or send it away. In the notch with `barMode`, on the music pill with synced lyrics and no notice, `hide` does what `collapse` does |

| Music and volume | |
|---|---|
| `togglePlayback`, `nextTrack`, `previousTrack` | |
| `volumeUp`, `volumeDown` | 5 % steps, up to 100 % |

| Timer | |
|---|---|
| `startTimer 25` | Minutes. A click on the countdown beside the island pauses it and starts it again; with the pointer on it, a wheel chooses how many to add, from 1 to 60, and a click adds them |
| `toggleTimer`, `cancelTimer` | Pause or resume, and cancel |

| Workspaces | |
|---|---|
| `focusWorkspace 3` | Go to it |
| `toggleSpecial name` | Show or hide a special workspace |

| The pill | |
|---|---|
| `view clock` | Keep a view: `music`, `clock`, `device`, `workspaces`, or `""` to let it choose. `timer` is accepted for compatibility and has no effect; the countdown appears in its own pill. |
| `view ?` | Say which one is on screen |
| `stepView 1` | Next view; `-1` for the previous one |

| Other | |
|---|---|
| `notice "Title" "Text"` | Show a notice of your own, in a card at the top right corner of the screen |
| `toggleCaffeine` | Keep the computer awake |
| `toggleShape`, `toggleBarMode`, `toggleIdleClock` | Until the next start ([options](configuration.md)) |
| `previewConnect`, `previewDisconnect` | Play the earbuds' arrival and the katana without touching them |

`swipeStart`, `swipeTo`, `swipeFinish`, `swipeCancel` and `viewSwipe` are for [touchpad gestures](hyprland.md#touchpad-gestures), and `clickOutside` is the island's own.

## Notices from a script

```sh
make && qs -c island-shell ipc call island notice "Build" "It compiles"
```

Up to three are on screen at once, and four more may wait for their turn. The same title again brings its card up to date. The island does not replace your notification daemon.
