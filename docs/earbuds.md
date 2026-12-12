# Earbuds and headphones

Anything that plays sound over Bluetooth gets its card as it connects. How much it says depends on what the device tells.

| | Charge | Worn, out or in the case | Noise modes |
|---|---|---|---|
| **realme** earbuds | each bud and the case | yes | yes |
| **OPPO** and **OnePlus** earbuds | each bud and the case | yes | no |
| **Other** earbuds | one level for both | no | no |
| **Headphones and speakers** | one level, with their own drawing | no | no |

Turn the detailed report off with `"earbudDetails": false`.

## What to expect

- It was written with a pair of realme earbuds. OPPO and OnePlus share the protocol, according to Gadgetbridge, but nobody has confirmed every model here: [tell us](https://github.com/DiegoProvencio/dynamic-island-quickshell/issues) how yours behave.
- **The case only speaks while its lid is open.** Closed, the island keeps its last reading and says how old it is. A closed case and one left at home look the same from here, so both are drawn closed.
- What happened while the island was not looking is shown as it is, without pretending to have seen it.
- The link to the earbuds is open only while they are on screen. Nothing is changed in them unless you pick a noise mode.
- **No level at all?** Some devices never send one, and some versions of BlueZ only pass it on with `Experimental = true` under `[General]` in `/etc/bluetooth/main.conf`.

## Adding a brand

`scripts/earbuds.py ADDRESS NAME` is the only part that knows a protocol. It opens the link, prints a line of JSON whenever something changes, and leaves with status 1 if it does not know the earbuds, in which case the island falls back to the single level.

```json
{"left":  {"level": 80, "charging": false, "place": "ear"},
 "right": {"level": 62, "charging": true,  "place": "case"},
 "case":  {"level": 70, "charging": false, "at": 1767225600, "open": true},
 "noise": "ambient"}
```

- `place` is `"ear"`, `"out"` or `"case"`; leave out what your earbuds do not say.
- `at` is when the case was last heard (Unix time) and `open` whether its lid is open now.
- `noise` is `"cancel"`, `"off"` or `"ambient"`, and arrives on its standard input as `noise cancel`.

Then:

1. Let the name of the brand through in `qml/EarbudsController.qml`.
2. Add recorded answers to `tests/test-earbuds.sh`, with a made-up address. It needs no hardware.
3. Run `make test`, then try it with your own.

[Gadgetbridge](https://gadgetbridge.org/gadgets/headphones/) documents many protocols. Write the code anew: its licence is not this one's.
