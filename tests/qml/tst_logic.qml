import QtQuick
import QtTest
import "../../qml"
import "../../qml/logic.js" as Logic
import "../../qml/i18n.js" as I18n

TestCase {
    name: "Logic"

    function english(text, ...args) { return I18n.translate("en", text, args) }
    function spanish(text, ...args) { return I18n.translate("es", text, args) }

    function same(actual, expected) {
        compare(JSON.stringify(actual), JSON.stringify(expected))
    }

    function test_short_place() {
        compare(Logic.shortPlace("Dentist, 5 High Street"), "Dentist")
        compare(Logic.shortPlace("Room 3"), "Room 3")
        compare(Logic.shortPlace(undefined), "")
    }

    function test_dial() {
        compare(Logic.wrap(-1, 10), 9)
        compare(Logic.wrap(20, 10), 0)
        compare(Logic.dialOffset(3, 3, 10), 0)
        compare(Logic.dialOffset(0, 9, 10), 1)
        compare(Logic.dialOffset(9, 0, 10), -1)
        compare(Logic.dialOffset(9, -1.5, 10), 0.5)
        compare(Logic.dialOffset(4, 23.5, 10), 0.5)
    }

    function test_calendar_notice_offline() {
        const tr = text => text
        const account = { state: "offline", configured: true }
        // What is kept stays with no strip over it; with nothing kept, it says why.
        compare(Logic.calendarNotice(account, false, true, [], tr), null)
        compare(Logic.calendarNotice(account, false, false, [], tr).action, "sync")
    }

    function test_calendar_lightness() {
        compare(Logic.calendarLightness(0.28, true), 0.5)
        compare(Logic.calendarLightness(0.6, true), 0.6)
        compare(Logic.calendarLightness(0.6, false), 0.45)
    }

    function test_brightness_change() {
        // The first reading and the same level say nothing; a key does.
        same(Logic.brightnessChange(0.6, -1, -1, false), { announce: false, undimmed: -1 })
        same(Logic.brightnessChange(0.6, 0.6, -1, false), { announce: false, undimmed: -1 })
        same(Logic.brightnessChange(0.7, 0.6, -1, false), { announce: true, undimmed: -1 })
        // Dims alone, in one step or two, and comes back with the user.
        same(Logic.brightnessChange(0.3, 0.6, -1, true), { announce: false, undimmed: 0.6 })
        same(Logic.brightnessChange(0.02, 0.3, 0.6, true), { announce: false, undimmed: 0.6 })
        same(Logic.brightnessChange(0.6, 0.02, 0.6, false), { announce: false, undimmed: -1 })
        // After that, or instead of it, the keys are announced again.
        same(Logic.brightnessChange(0.7, 0.6, -1, false), { announce: true, undimmed: -1 })
        same(Logic.brightnessChange(0.1, 0.02, 0.6, false), { announce: true, undimmed: -1 })
    }

    function test_workspace_label() {
        compare(Logic.workspaceLabel(3, "numbers"), "3")
        compare(Logic.workspaceLabel(3, "kanji"), "三")
        compare(Logic.workspaceLabel(11, "kanji"), "11")
        compare(Logic.workspaceLabel(3, "dots"), "•")
        compare(Logic.workspaceLabel(1, ["web"]), "web")
        compare(Logic.workspaceLabel(2, ["web"]), "2")
        // Without a number, its name: never "-1337".
        compare(Logic.workspaceLabel(-1337, "numbers", "music"), "mus")
        compare(Logic.workspaceLabel(-1337, ["web"], "🎵 x"), "🎵 x")
        compare(Logic.workspaceLabel(-1337, "dots", "music"), "•")
        compare(Logic.workspaceLabel(-1337, "kanji", undefined), "•")
    }

    function test_named_workspace() {
        compare(Logic.isNamedWorkspace({ id: -1337, name: "music" }), true)
        for (const other of [null, undefined, { id: 3, name: "3" }, { id: -98, name: "special:magic" }, { id: -99, name: "special" }, { id: -98 }])
            compare(Logic.isNamedWorkspace(other), false)
        // The one in use is in the row, after the numbers.
        same(Logic.workspaceIdsFor([1, -1337, 7], -1337, true), [1, 2, 3, 4, 5, 7, -1337])
        same(Logic.workspaceIdsFor([1, -1337, 7], 7, false), [1, 2, 3, 4, 5, 7])
        const many = Logic.workspaceIdsFor([6, 7, 8, 9, 10, 11, 12, 13], -1337, true)
        compare(many.length, 12)
        compare(many[11], -1337)
        const client = { workspace: { id: -1337, name: "music" }, "class": "kitty", address: "0xa", monitor: 0, at: [0, 0], size: [9, 9] }
        compare(Logic.groupWorkspaceApps(JSON.stringify([client]))[-1337][0].name, "Kitty")
        compare(Logic.workspaceWindows(JSON.stringify([client]), [{ id: 0, x: 0, y: 0, width: 9, height: 9, scale: 1, transform: 0 }])[-1337].length, 1)
    }

    function test_pick_font() {
        compare(Logic.pickFont(["", "Inter", "Roboto"], ["Arial", "Roboto"]), "Roboto")
        compare(Logic.pickFont(["Mine", "Inter"], ["Inter", "Mine"]), "Mine")
        compare(Logic.pickFont(["", "Inter"], []), "Inter")
    }

    function test_any_top_bar() {
        const other = { "DP-1": { levels: {
            "2": [{ namespace: "earbud-island", x: 640, y: 0, w: 640, h: 50 },
                { namespace: "wallpaper", x: 0, y: 0, w: 1920, h: 1080 },
                { namespace: "ags-bar", x: 0, y: 4, w: 1900, h: 40 }]
        } } }
        compare(Logic.barCenterFromLayers(JSON.stringify(other), "DP-1"), 24)
        other["DP-1"].levels["2"].pop()
        compare(Logic.barCenterFromLayers(JSON.stringify(other), "DP-1"), null)
    }

    function test_month_grid_week_start() {
        // January 2027 begins on a Friday.
        compare(Logic.monthGrid(2027, 0).leading, 4)
        compare(Logic.monthGrid(2027, 0, 1).leading, 4)
        compare(Logic.monthGrid(2027, 0, 0).leading, 5)
        compare(Logic.monthGrid(2027, 0, 0).rows, 6)
    }

    function test_parse_lyrics() {
        const result = Logic.parseLyricsText(
            "SYNCED\r\n[ar:Someone]\n[01:02.50]second\r\n\n[00:05]first\n[00:10.00][02:00.00]chorus\n[00:20:50]colon\n[00:30.00]\n")
        compare(result.synced, true)
        same(result.lines, [
            { time: 5, text: "first" },
            { time: 10, text: "chorus" },
            { time: 20.5, text: "colon" },
            { time: 30, text: "" },
            { time: 62.5, text: "second" },
            { time: 120, text: "chorus" }
        ])
    }

    function test_spotify_track_id() {
        const id = "0123456789ABCDEFGHIJKL"
        compare(Logic.spotifyTrackId("spotify:track:" + id), id)
        compare(Logic.spotifyTrackId("https://open.spotify.com/track/" + id + "?si=x"), id)
        compare(Logic.spotifyTrackId("https://open.spotify.com/intl-es/track/" + id), id)
        compare(Logic.spotifyTrackId("spotify:album:" + id), "")
        compare(Logic.spotifyTrackId("spotify:track:short"), "")
    }

    function test_parse_lyrics_without_synced() {
        for (const text of ["", "PLAIN\n[00:01.00]x", "[00:01.00]x", "NONE\n", "SYNCED\n\nno tags\n"])
            same(Logic.parseLyricsText(text), { lines: [], synced: false })
    }

    function test_parse_lyrics_limits() {
        const hostile = "SYNCED\n[" + "[".repeat(80000) + "\n" + "[00:01.00]" + "x".repeat(2000)
        const result = Logic.parseLyricsText(hostile)
        compare(result.lines.length, 1)
        const many = "SYNCED\n" + "[00:01.00]x\n".repeat(5001)
        compare(Logic.parseLyricsText(many).lines.length, 5000)
    }

    function test_lyric_index() {
        const lines = [{ time: 5 }, { time: 10 }, { time: 10 }, { time: 20 }]
        compare(Logic.lyricIndexAt([], 3), -1)
        compare(Logic.lyricIndexAt(lines, 4.9), -1)
        compare(Logic.lyricIndexAt(lines, 5), 0)
        compare(Logic.lyricIndexAt(lines, 10), 2)
        compare(Logic.lyricIndexAt(lines, 19.9), 2)
        compare(Logic.lyricIndexAt(lines, 999), 3)
    }

    function test_format_time() {
        compare(Logic.formatTime(0), "0:00")
        compare(Logic.formatTime(9.9), "0:09")
        compare(Logic.formatTime("75"), "1:15")
        compare(Logic.formatTime(3600), "60:00")
        compare(Logic.formatTime(-5), "0:00")
        compare(Logic.formatTime(NaN), "0:00")
        compare(Logic.formatTime(undefined), "0:00")
    }

    function test_workspace_ids() {
        same(Logic.workspaceIdsFor([], -1), [1, 2, 3, 4, 5])
        same(Logic.workspaceIdsFor([9, -98, 2, 7], 7), [1, 2, 3, 4, 5, 7, 9])
        const many = []
        for (let id = 1; id <= 20; id++)
            many.push(id)
        same(Logic.workspaceIdsFor(many, 20), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 20])
        same(Logic.workspaceIdsFor(many, -1), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
        same(Logic.workspaceIdsFor(many, 3), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
    }

    function test_app_name() {
        compare(Logic.appName("org.gnome.Nautilus"), "Nautilus")
        compare(Logic.appName("com.example.my-app_beta"), "My")
        compare(Logic.appName("brave-browser"), "Brave")
        compare(Logic.appName("Visual Studio"), "Visual")
        compare(Logic.appName("kitty"), "Kitty")
        for (const empty of ["", undefined, null, "trailing.", "-x"])
            compare(Logic.appName(empty), "")
    }

    function test_group_workspace_apps() {
        const apps = Logic.groupWorkspaceApps(JSON.stringify([
            { workspace: { id: 1 }, "class": "kitty" },
            { workspace: { id: 1 }, "class": "constructor" },
            { workspace: { id: 1 }, "class": "kitty" },
            { workspace: { id: 1 }, "class": "", initialClass: "firefox" },
            { workspace: { id: 2 }, title: "mpv" },
            { workspace: { id: -98 }, "class": "special" },
            { workspace: { id: 3 }, "class": "a", mapped: false },
            { workspace: { id: 3 }, "class": "b", hidden: true },
            { workspace: { id: 3 } },
            { "class": "nowhere" },
            null
        ]))
        same(apps, {
            1: [{ name: "Kitty", count: 2, appId: "kitty" }, { name: "Constructor", count: 1, appId: "constructor" },
                { name: "Firefox", count: 1, appId: "firefox" }],
            2: [{ name: "Mpv", count: 1, appId: "" }]
        })
        for (const bad of ["", "{", "{}", "null"])
            compare(Logic.groupWorkspaceApps(bad), null)
        same(Logic.groupWorkspaceApps("[]"), {})
    }

    function test_bar_center() {
        const layers = JSON.stringify({
            "HDMI-A-1": { levels: { "2": [{ namespace: "waybar", y: 0, h: 30 }] } },
            "eDP-1": { levels: {
                "0": [{ namespace: "wallpaper", y: 0, h: 100 }],
                "2": [{ namespace: "waybar", y: 900, h: 45 }, { namespace: "waybar", y: 3, h: 45 }]
            } }
        })
        compare(Logic.barCenterFromLayers(layers, "eDP-1"), 25.5)
        compare(Logic.barCenterFromLayers(layers, "HDMI-A-1"), 15)
        compare(Logic.barCenterFromLayers(layers, ""), 15)
        for (const bad of ["", "{", "{}", "null", '{"a":{}}',
                '{"a":{"levels":{"2":[{"namespace":"waybar","y":0,"h":0}]}}}'])
            compare(Logic.barCenterFromLayers(bad, "a"), null)
        for (const bad of ["[]", "[null]", "[[],null]", "[null,{}]"])
            compare(Logic.barCenterFromLayers(bad, "a"), null)
    }

    function test_bar_of_a_monitor() {
        const bar = (y, more) => ({ levels: { "2": [Object.assign({ namespace: "waybar", y: y, w: 1920, h: 30 }, more)] } })
        const read = (monitors, layers, own) => Logic.barCenterFromLayers(JSON.stringify([monitors, layers]), own)
        // One above the other, also with the island's above the corner.
        const stacked = [{ name: "top", y: -1080 }, { name: "low", y: 0 }]
        const bars = { top: bar(-1080), low: bar(6) }
        compare(read(stacked, bars, "top"), 15)
        compare(read(stacked, bars, "low"), 21)
        compare(read([{ name: "top", y: 0 }, { name: "low", y: 1440 }], { top: bar(0), low: bar(1446, { namespace: "ags" }) }, "low"), 21)
        // A bar at the bottom is not the one at the top, wherever its monitor is.
        compare(read(stacked, { top: bar(-30), low: bar(1050) }, "top"), null)
        compare(read(stacked, { top: bar(-30), low: bar(1050) }, "low"), null)
        // That of another monitor only counts while this one is not there.
        compare(read(stacked, { top: bar(-1080), low: { levels: {} } }, "low"), null)
        compare(read(stacked, { top: bar(-1076) }, "low"), 19)
        // Where this one is cannot be told: no bar rather than one out of sight.
        compare(read([], { top: bar(-1080) }, "top"), null)
    }

    // In "sh" a word between quotes is itself, and '\'' a quote between two.
    function test_shell_quote() {
        compare(Logic.shellQuote("/home/me/island-shell"), "'/home/me/island-shell'")
        compare(Logic.shellQuote("/a b/$(id)`id`"), "'/a b/$(id)`id`'")
        compare(Logic.shellQuote("it's"), "'it'\\''s'")
    }

    function test_lua_string() {
        compare(Logic.luaString("qs -p '/a b/$(id)'"), "\"qs -p '/a b/$(id)'\"")
        compare(Logic.luaString("a\"b\\c\nd"), '"a\\"b\\\\c\\nd"')
        compare(Logic.luaString("\u001b"), '"\\u{001b}"')
        // A backslash of the path before a "u" is not an escape.
        compare(Logic.luaString("\\u0041"), '"\\\\u0041"')
        compare(Logic.luaString(Logic.shellQuote("it's")), "\"'it'\\\\''s'\"")
    }

    function test_on_bus() {
        const names = ["net.hadess.PowerProfiles", "org.freedesktop.UPower.PowerProfiles"]
        compare(Logic.onBus('as 2 "org.freedesktop.DBus" "net.hadess.PowerProfiles"\nas 0\n', names), true)
        compare(Logic.onBus('as 1 "org.freedesktop.DBus"\nas 1 "org.freedesktop.UPower.PowerProfiles"\n', names), true)
        compare(Logic.onBus('   array [\n      string "net.hadess.PowerProfiles"\n   ]\n', names), true)
        compare(Logic.onBus('as 2 "org.freedesktop.UPower" "net.hadess.PowerProfilesX"\nas 0\n', names), false)
        // The bus was not asked: as if it were there.
        for (const none of ["", "\n", undefined])
            compare(Logic.onBus(none, names), true)
    }

    function test_wifi_state() {
        compare(Logic.wifiState(true, true, false, true), "on")
        compare(Logic.wifiState(true, true, false, false), "off")
        compare(Logic.wifiState(true, true, true, true), "blocked")
        compare(Logic.wifiState(true, false, false, true), "missing")
        // Quickshell says "blocked" when there is no one to ask.
        compare(Logic.wifiState(false, false, true, false), "unmanaged")
    }

    function test_twelve_hours() {
        for (const format of ["h:mm AP", "h:mm ap", "h:mm Ap", "APh:mm", "h:mm a"])
            compare(Logic.twelveHours("auto", format), true, format)
        for (const format of ["HH:mm", "H:mm", "HH 'h' mm", "HH:mm 'Uhr a'", "", undefined])
            compare(Logic.twelveHours("auto", format), false, format)
        compare(Logic.twelveHours(true, "h:mm AP"), false)
        compare(Logic.twelveHours(false, "HH:mm"), true)
    }

    function test_special_name() {
        compare(Logic.specialName("special:magic"), "magic")
        compare(Logic.specialName("magic"), "magic")
        compare(Logic.specialName(""), "")
        compare(Logic.specialName(undefined), "")
    }

    function test_special_event() {
        compare(Logic.parseSpecialEvent("special:magic,eDP-1", "eDP-1"), "magic")
        compare(Logic.parseSpecialEvent(",eDP-1", "eDP-1"), "")
        compare(Logic.parseSpecialEvent("special:magic,HDMI-A-1", "eDP-1"), null)
        compare(Logic.parseSpecialEvent("special:magic,HDMI-A-1", ""), "magic")
        compare(Logic.parseSpecialEvent("special:magic", "eDP-1"), "magic")
    }

    function test_special_from_monitors() {
        const monitors = JSON.stringify([
            { name: "HDMI-A-1", focused: false, specialWorkspace: { name: "special:one" } },
            { name: "eDP-1", focused: true, specialWorkspace: { name: "special:two" } }
        ])
        compare(Logic.specialFromMonitors(monitors, "HDMI-A-1"), "one")
        compare(Logic.specialFromMonitors(monitors, "other"), "two")
        compare(Logic.specialFromMonitors('[{"name":"a","specialWorkspace":{"name":""}}]', "a"), "")
        compare(Logic.specialFromMonitors('[{"name":"a"}]', "z"), "")
        compare(Logic.specialFromMonitors("[]", "a"), "")
        for (const bad of ["", "{", "{}", "null"])
            compare(Logic.specialFromMonitors(bad, "a"), null)
    }

    function test_color_from_css() {
        const css = "@define-color on_surface #e6e1e9;\n@define-color  surface\t#14131A;\n@define-color bad #123;"
        compare(Logic.colorFromCss(css, "surface", "x"), "#14131A")
        compare(Logic.colorFromCss(css, "on_surface", "x"), "#e6e1e9")
        compare(Logic.colorFromCss(css, "primary", "x"), "x")
        compare(Logic.colorFromCss(css, "bad", "x"), "x")
        compare(Logic.colorFromCss("", "surface", "x"), "x")
    }

    function test_next_loop_mode() {
        compare(Logic.nextLoopMode("None"), "Playlist")
        compare(Logic.nextLoopMode("Playlist"), "Track")
        compare(Logic.nextLoopMode("Track"), "None")
        compare(Logic.nextLoopMode(""), "None")
    }

    function test_neighbour_view() {
        const views = ["music", "clock", "device"]
        compare(Logic.neighbourView(views, "music", 1), "clock")
        compare(Logic.neighbourView(views, "device", 1), "music")
        compare(Logic.neighbourView(views, "music", -1), "device")
        compare(Logic.neighbourView(views, "timer", 1), "")
        compare(Logic.neighbourView(["clock"], "clock", 1), "")
        compare(Logic.neighbourView([], "clock", 1), "")
    }

    readonly property var limits: ({ glitch: 300, pause: 5000, gone: 1200 })

    function test_fresh_start_view() {
        const views = ["music", "clock", "workspaces"]
        const shown = defaultView => Logic.collapsedView(views, "default", defaultView,
            Logic.automaticView(views, defaultView, false, false))
        compare(shown("auto"), "music")
        compare(shown("clock"), "clock")
        compare(shown("workspaces"), "workspaces")
        compare(Logic.automaticView(["clock", "workspaces"], "clock", false, false), "clock")
        compare(Logic.automaticView(["clock"], "workspaces", false, false), "clock")
    }

    function test_reload_waits_for_the_view() {
        const early = ["clock", "workspaces"]
        verify(Logic.awaitingView(early, "device"))
        // Music that is already there is not shown on the way.
        compare(Logic.automaticView(["music", "clock"], "auto", true, false), "clock")
        compare(Logic.collapsedView(early, "device", "auto", "workspaces"), "workspaces")
        compare(Logic.collapsedView(["clock", "device"], "device", "auto", "clock"), "device")
        verify(!Logic.awaitingView(early, ""))
        verify(!Logic.awaitingView(early, "default"))
    }

    function test_reload_on_automatic() {
        const views = ["music", "clock"]
        compare(Logic.collapsedView(views, "", "clock",
            Logic.automaticView(views, "clock", false, false)), "music")
    }

    function test_view_picked() {
        // Back on the clock by hand: the next song does not take it away.
        compare(Logic.viewPicked("clock", "clock", "clock"), "default")
        compare(Logic.viewPicked("music", "clock", "music"), "")
        compare(Logic.viewPicked("workspaces", "clock", "clock"), "workspaces")
        compare(Logic.viewPicked("clock", "auto", "music"), "clock")
    }

    function test_unknown_default_view() {
        const views = ["music", "clock", "workspaces"]
        compare(Logic.collapsedView(views, "default", "weather", "music"), "music")
        compare(Logic.automaticView(["clock", "workspaces"], "weather", false, false), "workspaces")
    }

    function test_pick_player() {
        const a = { id: "a", playing: false, paused: true }
        const b = { id: "b", playing: true, paused: false }
        const c = { id: "c", playing: false, paused: false }
        compare(Logic.pickPlayer([], "a", false), "")
        compare(Logic.pickPlayer([c], "c", false), "")
        compare(Logic.pickPlayer([c, a], "", false), "a")
        compare(Logic.pickPlayer([a, b], "a", false), "b")
        // A seek in "a" while "b" also plays does not jump to "b".
        compare(Logic.pickPlayer([a, b], "a", true), "a")
        compare(Logic.pickPlayer([a, { id: "d", playing: false, paused: true }], "d", false), "d")
        compare(Logic.pickPlayer([b, { id: "e", playing: true, paused: false }], "e", false), "e")
        compare(Logic.pickPlayer([a, c], "c", true), "a")
    }

    // Replays [time, raw] events like MediaController does and returns the
    // phases it goes through, with the time of each.
    function phases(events, until) {
        const seen = []
        let phase = "idle", raw = "gone", since = 0, time = 0
        const set = () => {
            const next = Logic.mediaPhase(phase, raw, time - since, limits)
            if (next !== phase) {
                phase = next
                seen.push(time + " " + phase)
            }
        }
        const queue = events.slice()
        while (time <= until) {
            const delay = Logic.mediaPhaseDelay(phase, raw, time - since, limits)
            const wake = delay < 0 ? Infinity : time + delay
            const event = queue.length > 0 ? queue[0][0] : Infinity
            if (Math.min(wake, event) > until)
                break
            time = Math.min(wake, event)
            if (event <= wake) {
                const incoming = queue.shift()[1]
                if (raw === "playing" && incoming !== "playing")
                    since = time
                raw = incoming
            }
            set()
        }
        return seen
    }

    function test_media_phase_data() {
        return [
            { tag: "click on the seek bar", events: [[0, "playing"], [1000, "paused"], [1040, "playing"]], seen: ["0 playing"] },
            { tag: "dragging the seek bar", events: [[0, "playing"], [1000, "paused"], [3000, "playing"]], seen: ["0 playing", "1300 paused", "3000 playing"] },
            { tag: "real pause", events: [[0, "playing"], [1000, "paused"]], seen: ["0 playing", "1300 paused", "6000 idle"] },
            { tag: "resume after a pause", events: [[0, "playing"], [1000, "paused"], [9000, "playing"]], seen: ["0 playing", "1300 paused", "6000 idle", "9000 playing"] },
            { tag: "gap between tracks", events: [[0, "playing"], [1000, "gone"], [1200, "playing"]], seen: ["0 playing"] },
            { tag: "end of playback", events: [[0, "playing"], [1000, "gone"]], seen: ["0 playing", "1300 paused", "2200 idle"] },
            { tag: "closed while paused", events: [[0, "playing"], [1000, "paused"], [4000, "gone"]], seen: ["0 playing", "1300 paused", "4000 idle"] },
            { tag: "paused at start-up", events: [[0, "paused"]], seen: [] }
        ]
    }

    function test_media_phase(data) {
        same(phases(data.events, 20000), data.seen)
    }

    function test_expansion_panel() {
        compare(Logic.expansionPanelFor("clock", true), "control")
        compare(Logic.expansionPanelFor("clock", false), "control")
        compare(Logic.expansionPanelFor("workspaces", true), "overview")
        compare(Logic.expansionPanelFor("workspaces", false), "control")
        compare(Logic.expansionPanelFor("device", false), "details")
        compare(Logic.expansionPanelFor("music", true), "")
    }

    function test_spring() {
        function run(dt, damping) {
            let state = { offset: 100, velocity: 0 }, lowest = 100
            for (let time = 0; time < 1.2; time += dt) {
                state = Logic.springStep(state.offset, state.velocity, dt, 0.4, damping)
                lowest = Math.min(lowest, state.offset)
            }
            return { end: state.offset, lowest: lowest }
        }
        verify(Math.abs(run(1 / 60, 0.8).end) < 0.1)
        verify(Math.abs(run(1 / 144, 1).end) < 0.1)
        verify(run(1 / 144, 1).lowest > -0.01)          // no overshoot
        const bounce = run(1 / 144, 0.8).lowest
        verify(bounce < -1 && bounce > -2)              // about 1.5 %
        // One long step lands where many short ones do.
        const once = Logic.springStep(100, 0, 0.1, 0.4, 0.8)
        let many = { offset: 100, velocity: 0 }
        for (let i = 0; i < 10; i++)
            many = Logic.springStep(many.offset, many.velocity, 0.01, 0.4, 0.8)
        fuzzyCompare(once.offset, many.offset, 0.001)
    }

    function test_format_duration() {
        compare(Logic.formatDuration(0), "")
        compare(Logic.formatDuration(20), "")
        compare(Logic.formatDuration(2520), "42 min")
        compare(Logic.formatDuration(11400), "3 h 10 min")
        compare(Logic.formatDuration(7200), "2 h")
    }

    function test_app_names() {
        compare(Logic.appNames([], english).length, 0)
        compare(Logic.appNames(["Discord", "Discord", "Brave input"], english).join("|"), "Discord|Brave")
        compare(Logic.appNames(["", undefined], english).join("|"), "An app")
        compare(Logic.appNames(["", undefined], spanish).join("|"), "Una aplicación")
    }

    function test_count_captures() {
        compare(Logic.countCaptures(0, "1,0"), 1)
        compare(Logic.countCaptures(1, "1,1"), 2)
        compare(Logic.countCaptures(2, "0,1"), 1)
        compare(Logic.countCaptures(0, "0,0"), 0)
        compare(Logic.countCaptures(1, ""), 1)
        compare(Logic.countCaptures(1, undefined), 1)
    }

    function test_sort_captures() {
        const replay = events => events.reduce((count, [data, previewing]) => Logic.sortCaptures(count, data, previewing), { others: 0, own: 0 })
        // The overview's own start and stop, the stop once it has closed.
        same(replay([["1,1", true]]), { others: 0, own: 1 })
        same(replay([["1,1", true], ["0,1", false]]), { others: 0, own: 0 })
        // Somebody else's goes on through it, and ends by itself.
        same(replay([["1,1", false], ["1,1", true], ["0,1", false]]), { others: 1, own: 0 })
        same(replay([["1,1", false], ["1,1", true], ["0,1", false], ["0,1", false]]), { others: 0, own: 0 })
        // A whole monitor is never the overview's.
        same(replay([["1,0", true]]), { others: 1, own: 0 })
        same(replay([["0,1", false], ["", true], [undefined, true]]), { others: 0, own: 0 })
    }

    function test_output_name() {
        compare(Logic.outputName("alsa_output.pci-0000_00_1f.3.HiFi__HDMI3__sink", "Raptor Lake-P/U/H cAVS HDMI / DisplayPort 3 Output", spanish), "Pantalla 3")
        compare(Logic.outputName("alsa_output.pci-0000_00_1f.3.HiFi__HDMI3__sink", "HDMI Output", english), "Display")
        compare(Logic.outputName("alsa_output.pci-0000_00_1f.3.HiFi__Speaker__sink", "Raptor Lake-P/U/H cAVS Speaker", spanish), "Altavoces")
        compare(Logic.outputName("alsa_output.pci-0000_00_1f.3.HiFi__Headphones__sink", "cAVS Headphones", english), "Wired headphones")
        compare(Logic.outputName("alsa_output.usb-X", "Scarlett Solo", english), "Scarlett Solo")
        compare(Logic.outputName("bluez_output.AA", "Buds Speaker", english), "Buds Speaker")
    }

    function test_sort_networks() {
        const net = (name, connected, known, signal) => ({ name: name, connected: connected, known: known, signal: signal })
        const sorted = Logic.sortNetworks([net("Bar", false, false, 0.9), net("", false, false, 1), net("Casa", false, true, 0.3),
            net("Uni", true, true, 0.5), net("Uni", false, true, 0.8), net("Aula", false, false, 0.9)])
        same(sorted.map(network => network.name), ["Uni", "Casa", "Aula", "Bar"])
        compare(sorted[0].connected, true)
        same(Logic.sortNetworks([net("constructor", false, false, 1), net("__proto__", true, false, 0.2)])
            .map(network => network.name), ["__proto__", "constructor"])
    }

    function test_month_grid() {
        same(Logic.monthGrid(2026, 11), { leading: 1, rows: 5 })   // December 2026 starts on a Tuesday
        same(Logic.monthGrid(2027, 1), { leading: 0, rows: 4 })
        same(Logic.monthGrid(2026, 7), { leading: 5, rows: 6 })
    }

    function test_turn_page() {
        const still = { upper: 0, lower: 0, lift: 0, to: 0 }
        const forward = Logic.turnPage(still, 1)
        same(forward, { upper: 0, lower: 1, lift: 0, to: 1 })
        same(Logic.turnPage(still, -1), { upper: -1, lower: 0, lift: 1, to: 0 })
        same(Logic.turnPage(still, 0), still)
        // At rest after a turn, the next one starts from the page in sight.
        same(Logic.turnPage({ upper: 0, lower: 1, lift: 1, to: 1 }, 2), { upper: 1, lower: 2, lift: 0, to: 1 })
        same(Logic.turnPage({ upper: 0, lower: 1, lift: 1, to: 1 }, 0), { upper: 0, lower: 1, lift: 1, to: 0 })
        // Again before half way: the month still covered is replaced.
        same(Logic.turnPage({ upper: 0, lower: 1, lift: 0.3, to: 1 }, 2), { upper: 0, lower: 2, lift: 0.3, to: 1 })
        // Past half way the next page starts to turn.
        same(Logic.turnPage({ upper: 0, lower: 1, lift: 0.7, to: 1 }, 2), { upper: 1, lower: 2, lift: 0, to: 1 })
        // Changing one's mind brings the same page back, without a jump.
        same(Logic.turnPage({ upper: 0, lower: 1, lift: 0.3, to: 1 }, 0), { upper: 0, lower: 1, lift: 0.3, to: 0 })
        same(Logic.turnPage({ upper: -1, lower: 0, lift: 0.6, to: 0 }, -2), { upper: -2, lower: 0, lift: 0.6, to: 0 })
        // Whatever the presses, it heads to the month asked for and the
        // earlier month stays on top.
        let pages = still
        for (const [target, lift] of [[1, 0.2], [2, 0.8], [3, 0.4], [1, 0.1], [0, 0.6], [-4, 0.5], [0, 0.9], [2, 0.3]]) {
            pages = Logic.turnPage(pages, target)
            compare(pages.to === 1 ? pages.lower : pages.upper, target)
            verify(pages.upper < pages.lower)
            pages = Object.assign({}, pages, { lift: lift })
        }
    }

    function test_page_edge() {
        compare(Logic.pageEdge(240, 0), 240)
        fuzzyCompare(Logic.pageEdge(240, 90), 0, 0.001)
        verify(Logic.pageEdge(240, 30) < 240)
    }

    function test_parse_earbuds() {
        const report = Logic.parseEarbuds('{"left":{"level":80,"charging":false,"place":"ear"},"right":{"level":140},"case":{"level":60,"charging":true,"at":1700000000},"noise":"ambient"}')
        same(report.left, { level: 80, charging: false, place: "ear", at: 0, open: false })
        same(report.right, { level: 100, charging: false, place: "", at: 0, open: false })
        same(report["case"], { level: 60, charging: true, place: "", at: 1700000000, open: false })
        compare(Logic.parseEarbuds('{"left":{"level":5},"case":{"level":60,"open":true}}')["case"].open, true)
        compare(report.noise, "ambient")
        compare(Logic.parseEarbuds('{"left":{"level":5},"noise":"x"}')["case"].level, -1)
        for (const bad of ["", "null", "[]", "{}", "{\"left\":", '{"noise":"off"}'])
            compare(Logic.parseEarbuds(bad), null, bad)
    }

    // The texts as written, with their arguments in place.
    function tr(text, ...args) {
        return args.reduce((result, value, index) => result.replace("%" + (index + 1), value), text)
    }

    function test_earbuds_status() {
        const at = (place, charging) => ({ place: place, charging: charging === true })
        compare(Logic.earbudsStatus(at("ear"), at("ear"), tr), "In your ears")
        compare(Logic.earbudsStatus(at("ear"), at("case"), tr), "Only the left one on")
        compare(Logic.earbudsStatus(at("out"), at("ear"), tr), "Only the right one on")
        compare(Logic.earbudsStatus(at("case", true), at("case"), tr), "Charging in the case")
        compare(Logic.earbudsStatus(at("case"), at("case"), tr), "In the case")
        compare(Logic.earbudsStatus(at("out"), at("case"), tr), "Not worn")
        compare(Logic.earbudsStatus(at(""), at(""), tr), "Connected")
    }

    function test_earbud_brand() {
        compare(Logic.earbudBrand("realme Buds Air6 Pro").noise, true)
        compare(Logic.earbudBrand("OPPO Enco X2").noise, false)
        compare(Logic.earbudBrand("AirPods Pro"), null)
        compare(Logic.earbudBrand(""), null)
    }

    function test_audio_kind_data() {
        return [
            { icon: "audio-headset", name: "realme Buds Air6 Pro", kind: "earbuds" },
            { icon: "audio-headphones", name: "AirPods Pro", kind: "earbuds" },
            { icon: "audio-headset", name: "Galaxy Buds2 Pro (A1B2)", kind: "earbuds" },
            { icon: "audio-headset", name: "WF-1000XM5", kind: "earbuds" },
            { icon: "audio-headset", name: "WH-1000XM4", kind: "headphones" },
            { icon: "audio-headphones", name: "Bose QC45", kind: "headphones" },
            { icon: "audio-card", name: "Salon", kind: "speaker" },
            { icon: "audio-headset", name: "JBL Flip 6", kind: "speaker" },
            { icon: "", name: "", kind: "headphones" }
        ]
    }
    function test_audio_kind(data) {
        compare(Logic.audioKind(data.icon, data.name), data.kind)
    }

    function test_earbud_stage() {
        const apart = Logic.earbudStage(0, 0)
        same(apart.box, { x: 0, size: 94 })
        same(apart.readings, { left: -125, "case": 0, right: 125 })
        // One in: the case moves to its side and the other bud stays on its own.
        const one = Logic.earbudStage(1, 0), other = Logic.earbudStage(0, 1)
        verify(one.box.x < 0 && one.right.x > 0)
        compare(other.box.x, -one.box.x)
        compare(other.left.x, -one.right.x)
        // Both in: the case alone, in the middle.
        compare(Logic.earbudStage(1, 1).box.x, 0)
        // Readings never cross or touch, whatever the trip.
        for (let left = 0; left <= 1; left += 0.1) {
            for (let right = 0; right <= 1; right += 0.1) {
                const at = Logic.earbudStage(left, right).readings
                verify(at["case"] - at.left >= 75 && at.right - at["case"] >= 75, left + " " + right)
            }
        }
    }

    function test_dock_path() {
        same(Logic.dockPath(0), { raised: 0, across: 0, down: 0 })
        same(Logic.dockPath(1), { raised: 1, across: 1, down: 1 })
        // It only goes down once it is right over its well.
        for (let progress = 0; progress <= 1; progress += 0.05) {
            const path = Logic.dockPath(progress)
            verify(path.down === 0 || path.across === 1 && path.raised === 1, progress)
        }
    }

    function test_format_ago() {
        compare(Logic.formatAgo(30, tr), "")
        compare(Logic.formatAgo(300, tr), "5 min ago")
        compare(Logic.formatAgo(7300, tr), "2 h ago")
        compare(Logic.formatAgo(200000, tr), "2 d ago")
        compare(Logic.formatAgo(NaN, tr), "")
    }

    function test_lyric_index_from() {
        const lines = [{ time: 1, text: "a" }, { time: 5, text: "b" }, { time: 9, text: "c" }]
        compare(Logic.lyricIndexFrom(lines, 5.1, 0), 1)
        // A correction back keeps the line, a seek back does not.
        compare(Logic.lyricIndexFrom(lines, 4.6, 1), 1)
        compare(Logic.lyricIndexFrom(lines, 2, 1), 0)
        compare(Logic.lyricIndexFrom(lines, 0, 2), -1)
        compare(Logic.lyricIndexFrom([], 3, 4), -1)
    }

    function test_player_clock() {
        // One step a second: the moment is halfway between the two readings.
        const clock = Logic.playerClock("1000000 5000000\n1100000 5000000\n1200000 6000000\n1300000 6000000\n")
        compare(clock.position, 6)
        compare(clock.at, 1150)
        compare(Logic.playerClock("1000000 5000000\n1100000 5000000"), null)
        compare(Logic.playerClock(""), null)
        compare(Logic.playerClock("x\n1 2\nError"), null)
    }

    function test_notice_duration() {
        compare(Logic.noticeDuration("", false), 4000)
        verify(Logic.noticeDuration("Batería baja. Queda un 20 %", false) > 5000)
        compare(Logic.noticeDuration("x".repeat(500), false), 9000)
        verify(Logic.noticeDuration("Tiempo cumplido", true) > 9000)
    }

    function test_file_url() {
        compare(Logic.fileUrl("/home/me/Imágenes/a #1?.png"), "file:///home/me/Im%C3%A1genes/a%20%231%3F.png")
    }

    function test_notices_queue() {
        let list = []
        for (let id = 1; id <= 9; id++)
            list = Logic.withNotice(list, { id: id, title: "Notice " + id, event: null })
        // Those on screen stay; of those that wait, the oldest go.
        compare(list.map(notice => notice.id).join(), "1,2,3,6,7,8,9")
        // The first ones fill what is free before any waits.
        compare(Logic.withNotice([], { id: 1, title: "One" }).length, 1)
    }

    function test_notices_same_again() {
        let list = Logic.withNotice([], { id: 1, title: "Low battery", detail: "20%", event: null })
        list = Logic.withNotice(list, { id: 2, title: "Class", event: { id: "a" } })
        list = Logic.withNotice(list, { id: 3, title: "Class", event: { id: "b" } })
        compare(list.length, 3)
        list = Logic.withNotice(list, { id: 4, title: "Low battery", detail: "10%", event: null })
        compare(list.map(notice => notice.id).join(), "1,2,3")
        compare(list[0].detail, "10%")
    }

    function test_low_battery_step() {
        compare(Logic.lowBatteryStep(50, 100), 0)
        compare(Logic.lowBatteryStep(20, 100), 20)
        compare(Logic.lowBatteryStep(15, 20), 0)
        compare(Logic.lowBatteryStep(9, 20), 10)
        compare(Logic.lowBatteryStep(5, 10), 0)
        compare(Logic.lowBatteryStep(-1, 100), 0)
    }

    function test_keep_order() {
        compare(Logic.keepOrder(["a", "b", "c"], ["c", "d", "a"]), ["a", "c", "d"])
        compare(Logic.keepOrder([], ["b", "a"]), ["b", "a"])
        compare(Logic.keepOrder(["a"], []), [])
    }

    // ── Agenda ──────────────────────────────────────────────────────────────
    // Moments are built in local time, so this holds in any time zone.

    function moment(day, hour, minute) { return new Date(2026, 11, day, hour, minute ?? 0) }
    function timed(title, start, end, calendar) {
        return { id: title, calendar: calendar ?? "a", title: title, start: start.toISOString(),
            end: end.toISOString(), allDay: false, place: "", meet: "", link: "" }
    }
    function days(title, start, end, calendar) {
        return { id: title, calendar: calendar ?? "a", title: title, start: start, end: end, allDay: true }
    }
    function calendarOf(events, covers) {
        const cache = Logic.parseCalendar(JSON.stringify({ version: 1, syncedAt: 5,
            covers: covers ?? { from: "2026-01-01", to: "2028-01-01" },
            calendars: [{ id: "a", name: "A", color: "#111111", loaded: true }, { id: "b", name: "B", color: "#222222", loaded: true },
                { id: "c", name: "C", color: "#111111", loaded: true }, { id: "d", name: "D", color: "#444444", loaded: true },
                { id: "e", name: "E", color: "#555555", loaded: true }],
            events: events }))
        cache.index = Logic.eventsByDay(cache.events, cache.covers)
        return cache
    }
    function daysOf(event) { return Object.keys(calendarOf([event]).index).sort() }
    function clock(date) { return date.getHours() + ":" + String(date.getMinutes()).padStart(2, "0") }

    function test_days() {
        compare(Logic.dayKey(new Date(2026, 0, 5, 23, 59)), "2026-01-05")
        compare(Logic.addDays("2026-12-31", 1), "2027-01-01")
        compare(Logic.addDays("2028-03-01", -1), "2028-02-29")
        compare(Logic.dayStart("2026-12-14").getTime(), new Date(2026, 11, 14).getTime())
        compare(Logic.isDay("2026-02-30"), false)
        compare(Logic.isDay("2026-2-3"), false)
        compare(Logic.isDay(undefined), false)
    }

    function test_days_of_an_event() {
        compare(daysOf(days("one", "2026-12-14", "2026-12-15")), ["2026-12-14"])
        compare(daysOf(days("three", "2026-12-30", "2027-01-02")), ["2026-12-30", "2026-12-31", "2027-01-01"])
        compare(daysOf(days("empty", "2026-12-14", "2026-12-14")), ["2026-12-14"])
        compare(daysOf(timed("night", moment(14, 22), moment(15, 2))), ["2026-12-14", "2026-12-15"])
        compare(daysOf(timed("to midnight", moment(14, 22), moment(15, 0))), ["2026-12-14"])
        compare(daysOf(timed("no time", moment(14, 9), moment(14, 9))), ["2026-12-14"])
        compare(daysOf(timed("no time, midnight", moment(15, 0), moment(15, 0))), ["2026-12-15"])
        // Only what was loaded.
        const index = calendarOf([days("long", "2026-11-01", "2027-03-01")], { from: "2026-12-14", to: "2026-12-16" }).index
        compare(Object.keys(index).sort(), ["2026-12-14", "2026-12-15"])
        compare(Object.keys(Logic.eventsByDay([], null)).length, 0)
    }

    function test_offset_of_an_event() {
        const event = calendarOf([{ id: "x", calendar: "a", title: "x", allDay: false,
            start: "2026-12-14T09:30:00+01:00", end: "2026-12-14T09:00:00Z" }]).events[0]
        compare(event.start, Date.UTC(2026, 11, 14, 8, 30))
        compare(event.end, Date.UTC(2026, 11, 14, 9))
    }

    // Every day with a change of hour here, if the time zone has any.
    function test_days_of_other_lengths() {
        for (let key = "2026-01-01"; key < "2027-01-01"; key = Logic.addDays(key, 1)) {
            const start = Logic.dayStart(key), end = Logic.dayStart(Logic.addDays(key, 1))
            if (end - start === 24 * 3600000)
                continue
            const calendar = calendarOf([timed("day", start, end), timed("last hour", new Date(end - 3600000), end)])
            compare(Object.keys(calendar.index), [key])
            compare(Logic.dayAgenda(calendar.index, key).map(entry => entry.part), ["all", "whole"])
            const around = days("around", Logic.addDays(key, -1), Logic.addDays(key, 2))
            compare(daysOf(around), [Logic.addDays(key, -1), key, Logic.addDays(key, 1)])
        }
    }

    function test_invalid_calendar() {
        for (const text of ["", "null", "[]", "{}", '{"version": 2}', '{"version": 1, "covers": {"from": "x", "to": "y"}}'])
            compare(Logic.parseCalendar(text), null, text)
        const good = timed("good", moment(14, 9), moment(14, 10))
        const calendar = calendarOf([null, 3, {}, good,
            timed("backwards", moment(14, 10), moment(14, 9)),
            timed("stranger", moment(14, 9), moment(14, 10), "z"),
            days("backwards", "2026-12-15", "2026-12-14"),
            days("no such day", "2026-02-30", "2026-03-02"),
            Object.assign({}, good, { start: "soon" }),
            Object.assign({}, good, { start: "2026-12-14" }),
            Object.assign({}, good, { allDay: true })])
        compare(calendar.events.map(event => event.title), ["good"])
        const odd = calendarOf([Object.assign({}, good, { title: 3, link: "file:///etc/passwd", meet: "https://meet.google.com/x" })]).events[0]
        compare([odd.title, odd.link, odd.meet], ["", "", "https://meet.google.com/x"])
    }

    function test_day_agenda() {
        const index = calendarOf([
            timed("late", moment(14, 22), moment(15, 2)),
            timed("early", moment(14, 9, 30), moment(14, 10)),
            timed("same, longer", moment(14, 9, 30), moment(14, 11)),
            timed("long", moment(13, 20), moment(16, 0)),
            timed("from before", moment(13, 23), moment(14, 1)),
            days("trip", "2026-12-14", "2026-12-16")]).index
        compare(Logic.dayAgenda(index, "2026-12-14").map(entry => entry.event.title + " " + entry.part),
            ["trip all", "long all", "from before end", "early whole", "same, longer whole", "late start"])
        compare(Logic.dayAgenda(index, "2026-12-15").map(entry => entry.event.title + " " + entry.part),
            ["trip all", "long all", "late end"])
        compare(Logic.dayAgenda(index, "2026-12-16").length, 0)
        compare(Logic.dayAgenda(index, "2026-12-14")[0].key, "2026-12-14")
    }

    function test_agenda_rows_and_safe_links() {
        const data = calendarOf([days("one", "2026-12-14", "2026-12-15")])
        const rows = Logic.agendaRows(data.index, data.covers, data.calendars, "2026-12-14", 20)
        compare(rows.map(row => row.kind), ["day", "event"])
        compare(Logic.calendarLink("https://meet.google.com/abc"), "https://meet.google.com/abc")
        compare(Logic.calendarLink("https://evil.example/"), "")
    }

    function test_upcoming() {
        const events = calendarOf([
            timed("over", moment(14, 8), moment(14, 9)),
            timed("on", moment(14, 9), moment(14, 13)),
            timed("now", moment(14, 12), moment(14, 12)),
            timed("just over", moment(14, 11), moment(14, 12)),
            days("trip", "2026-12-12", "2026-12-17"),
            days("ended yesterday", "2026-12-12", "2026-12-14"),
            timed("tomorrow", moment(15, 9), moment(15, 10)),
            days("tomorrow's day", "2026-12-15", "2026-12-16"),
            timed("sixth day", moment(20, 23), moment(21, 1)),
            timed("seventh day", moment(21, 0), moment(21, 1))]).events
        const titles = (max, days) => Logic.upcoming(events, moment(14, 12), days ?? 7, max)
            .map(entry => entry.key.slice(8) + " " + entry.event.title)
        compare(titles(20), ["14 trip", "14 on", "14 now", "15 tomorrow's day", "15 tomorrow", "20 sixth day"])
        compare(titles(2), ["14 trip", "14 on"])
        compare(titles(20, 1), ["14 trip", "14 on", "14 now"])
    }

    function test_day_marks() {
        const calendar = calendarOf([
            days("e", "2026-12-14", "2026-12-15", "e"), days("d", "2026-12-14", "2026-12-15", "d"),
            days("c", "2026-12-14", "2026-12-16", "c"), days("b", "2026-12-14", "2026-12-15", "b"),
            days("a", "2026-12-14", "2026-12-16", "a"), days("a again", "2026-12-14", "2026-12-15", "a")])
        compare(Logic.dayMarks(calendar.index, "2026-12-14", calendar.calendars), ["#111111", "#222222", "#444444"])
        // Two calendars of one colour are one mark.
        compare(Logic.dayMarks(calendar.index, "2026-12-15", calendar.calendars), ["#111111"])
        compare(Logic.dayMarks(calendar.index, "2026-12-16", calendar.calendars), [])
    }

    function test_marks() {
        same(Logic.parseMarks(""), { calendars: [], days: {} })
        same(Logic.parseMarks("[1]"), { calendars: [], days: {} })
        same(Logic.parseMarks('{"calendars": "x", "days": 3}'), { calendars: [], days: {} })
        same(Logic.parseMarks('{"calendars": ["A", "", 4], "days": {"2026-12-21": "#16A765", "2026-12-22": "red", "x": "#16a765"}}'),
            { calendars: ["A", ""], days: { "2026-12-21": "#16A765" } })
    }

    function test_mark_colors() {
        const spare = ["#000001", "#000002"]
        same(Logic.markColors([], spare), spare)
        const colors = Logic.markColors([{ color: "#111111" }, { color: "#222222" }, { color: "#111111" }], spare)
        same(colors, ["#111111", "#222222"])
        compare(Logic.nextMark(undefined, colors), "#111111")
        compare(Logic.nextMark("#111111", colors), "#222222")
        compare(Logic.nextMark("#222222", colors), "")
        // Of a calendar that is no longer there: from the start.
        compare(Logic.nextMark("#333333", colors), "#111111")
    }

    function test_day_coverage() {
        const covers = { from: "2026-12-01", to: "2027-01-01" }
        const yes = { loaded: true }, no = { loaded: false }
        compare(Logic.dayCoverage(covers, [yes, yes], "2026-12-01"), "full")
        compare(Logic.dayCoverage(covers, [yes, yes], "2026-11-30"), "none")
        compare(Logic.dayCoverage(covers, [yes, yes], "2027-01-01"), "none")
        compare(Logic.dayCoverage(covers, [yes, no], "2026-12-31"), "partial")
        compare(Logic.dayCoverage(covers, [no], "2026-12-31"), "none")
        compare(Logic.dayCoverage(covers, [], "2026-12-31"), "full")
        compare(Logic.dayCoverage(null, [], "2026-12-31"), "none")
    }

    function test_event_when() {
        const index = calendarOf([timed("short", moment(14, 9, 30), moment(14, 10)),
            timed("late", moment(14, 22), moment(15, 2)), timed("no time", moment(14, 23), moment(14, 23)),
            days("trip", "2026-12-14", "2026-12-15")]).index
        const when = (key, tr) => Logic.dayAgenda(index, key).map(entry => Logic.eventWhen(entry, tr, clock))
        compare(when("2026-12-14", spanish), ["Todo el día", "9:30–10:00", "Desde 22:00", "23:00"])
        compare(when("2026-12-15", spanish), ["Hasta 2:00"])
        compare(when("2026-12-15", english), ["Until 2:00"])
        const twelve = date => Qt.formatTime(date, "h:mm ap").toLowerCase()
        compare(Logic.eventWhen(Logic.dayAgenda(index, "2026-12-15")[0], english, twelve), "Until 2:00 am")
    }

    function test_event_duration() {
        const events = calendarOf([timed("a", moment(14, 9, 30), moment(14, 11)), timed("b", moment(14, 9), moment(14, 9)),
            days("c", "2026-12-14", "2026-12-16")]).events
        compare(events.map(event => Logic.eventDuration(event)), ["1 h 30 min", "", ""])
    }

    function test_calendar_answer() {
        compare(Logic.parseCalendarAnswer('{"state": "ok", "reason": "", "syncedAt": 7}'), { state: "ok", reason: "", syncedAt: 7 })
        compare(Logic.parseCalendarAnswer('{"state": "unset", "syncedAt": null}'), { state: "unset", reason: "", syncedAt: 0 })
        for (const line of ["", "null", "Traceback", '{"state": "other"}'])
            compare(Logic.parseCalendarAnswer(line), null, line)
    }

    function test_calendar_after() {
        const none = { state: "", reason: "", syncedAt: 0, configured: false, connected: false }
        const after = (known, command, state, syncedAt) => {
            const now = Logic.calendarAfter(known, command, { state: state, reason: "", syncedAt: syncedAt })
            return [now.state, now.configured, now.connected]
        }
        compare(after(none, "status", "unset", 0), ["unset", false, false])
        compare(after(none, "status", "signedout", 0), ["signedout", true, false])
        compare(after(none, "status", "ok", 0), ["ok", true, true])
        // Nothing is known of the session, but a cache tells there was one.
        compare(after(none, "status", "nokeyring", 0), ["nokeyring", false, false])
        compare(after(none, "status", "nokeyring", 9), ["nokeyring", true, true])
        compare(after(none, "status", "locked", 0), ["locked", true, false])
        const signedOut = { state: "signedout", reason: "", syncedAt: 0, configured: true, connected: false }
        compare(after(signedOut, "login", "offline", 0), ["offline", true, false])
        compare(after(signedOut, "login", "error", 0), ["error", true, false])
        const expired = { state: "expired", reason: "", syncedAt: 9, configured: true, connected: false }
        compare(after(expired, "status", "ok", 9), ["expired", true, false])
        compare(after(expired, "status", "ok", 10), ["ok", true, true])
        compare(after(expired, "login", "ok", 9), ["ok", true, true])
    }

    function test_calendar_due() {
        const minute = 60000, now = 1e12
        const due = (age, failed, opening) => Logic.calendarDue(now - age * minute, failed < 0 ? 0 : now - failed * minute, now, opening)
        compare(due(4, -1, true), false)
        compare(due(6, -1, true), true)
        compare(due(6, 1, true), true)
        compare(due(6, -1, false), false)
        compare(due(361, -1, false), true)
        compare(due(361, 29, false), false)
        compare(due(361, 31, false), true)
        // Never synced, or a clock set back.
        compare(Logic.calendarDue(0, 0, now, false), true)
        compare(Logic.calendarDue(now + minute, 0, now, false), true)
    }

    function test_calendar_notices() {
        const now = Date.UTC(2026, 2, 1, 10, 0)
        const at = minutes => now + minutes * 60000
        const events = [
            { id: "soon", calendar: "a", start: at(6), allDay: false, remind: [] },
            { id: "late", calendar: "a", start: at(4), allDay: false, remind: [] },
            { id: "far", calendar: "a", start: at(11), allDay: false, remind: [] },
            { id: "begun", calendar: "a", start: at(-1), allDay: false, remind: [] },
            { id: "day", calendar: "a", first: "2026-03-01", start: at(5), allDay: true, remind: [] }
        ]
        const found = Logic.calendarNotices(events, now, [], "all", 10)
        same(found.map(entry => [entry.event.id, entry.minutes]), [["late", 4], ["soon", 6]])
        const told = [].concat(...found.map(entry => entry.keys))
        compare(Logic.calendarNotices(events, now, told, "all", 10).length, 0)
        // Moved to another time, it is news.
        events[0].start = at(8)
        same(Logic.calendarNotices(events, now, told, "all", 10).map(entry => entry.event.id), ["soon"])
        compare(Logic.calendarNotices(events, now, [], "all", 0).length, 0)
    }

    function test_calendar_reminders() {
        const start = new Date(2026, 2, 1, 18, 0).getTime()
        const event = { id: "e", calendar: "a", start: start, first: "2026-03-01", allDay: false, remind: [10, 30, 1440] }
        const at = (minutes, told, more) => Logic.calendarNotices([Object.assign({}, event, more)],
            start - minutes * 60000, told ?? [], "reminders", 10)
        // Each at its time, with what is left.
        compare(at(1441).length, 0)
        compare(at(1440)[0].minutes, 1440)
        const first = at(30, at(1440)[0].keys)
        compare(first[0].minutes, 30)
        compare(at(29, first[0].keys.concat(at(1440)[0].keys)).length, 0)
        // Several due at once are one notice.
        compare(at(5).length, 1)
        compare(at(5)[0].keys.length, 3)
        compare(at(5, at(5)[0].keys).length, 0)
        // Over an hour late it is left out, unless the event is that near.
        compare(at(1380).length, 1)
        compare(at(1379).length, 0)
        compare(at(60).length, 1)
        // Moved, it is news.
        compare(at(5, at(5)[0].keys, { start: start + 60000 }).length, 1)
        // At the time of the event.
        compare(at(1, [], { remind: [0] }).length, 0)
        compare(at(0, [], { remind: [0] })[0].minutes, 0)
        compare(at(-4, [], { remind: [0] }).length, 1)
        compare(at(-5, [], { remind: [0] }).length, 0)
        // Without notifications, and with them turned off.
        compare(at(5, [], { remind: [] }).length, 0)
        compare(Logic.calendarNotices([event], start - 300000, [], "never", 10).length, 0)
        // Those of a whole day count from its midnight.
        const eve = new Date(2026, 1, 28, 9, 0).getTime()
        const day = Object.assign({}, event, { allDay: true, start: 0, remind: [900] })
        compare(Logic.calendarNotices([day], eve - 60000, [], "reminders", 10).length, 0)
        compare(Logic.calendarNotices([day], eve, [], "reminders", 10).length, 1)
    }

    function test_calendar_notice_time() {
        const now = new Date(2026, 2, 1, 10, 0).getTime()
        const tr = (text, value) => text.replace("%1", value)
        const read = event => Logic.calendarNoticeTime(event, now, tr, () => "18:00", () => "5 mar")
        const at = minutes => read({ allDay: false, start: now + minutes * 60000 })
        compare(at(0), "Now")
        compare(at(10), "In 10 min")
        compare(at(90), "In 1 h 30 min")
        compare(at(32 * 60), "Tomorrow 18:00")
        compare(at(80 * 60), "5 mar 18:00")
        compare(read({ allDay: true, first: "2026-03-01" }), "Today")
        compare(read({ allDay: true, first: "2026-03-02" }), "Tomorrow")
        compare(read({ allDay: true, first: "2026-03-05" }), "5 mar")
    }

    function test_event_notice() {
        const event = { title: "Dentist", place: "Clinic, 5 High Street" }
        same(Logic.eventNotice(event, "In 10 min", false, english), { title: "Dentist", detail: "In 10 min · Clinic" })
        same(Logic.eventNotice({ title: "", place: "" }, "Now", false, english), { title: "Untitled", detail: "Now" })
        // With the screen shared, only when it is.
        same(Logic.eventNotice(event, "In 10 min", true, english), { title: "Upcoming event", detail: "In 10 min" })
        compare(Logic.eventNotice(event, "", true, spanish).title, "Evento próximo")
    }

    function test_workspace_windows() {
        const screens = [{ id: 0, x: 0, y: 0, width: 1920, height: 1080, scale: 1, transform: 0 },
            { id: 1, x: 1920, y: 0, width: 2160, height: 3840, scale: 2, transform: 1 }]
        const client = (address, workspace, monitor, at, size, more) => Object.assign({ address: address, "class": "app",
            workspace: { id: workspace }, monitor: monitor, at: at, size: size, mapped: true, hidden: false,
            floating: false, fullscreen: 0, focusHistoryID: 0 }, more)
        const read = rows => Logic.workspaceWindows(JSON.stringify(rows), screens)
        same(read([client("0xa1", 2, 0, [480, 270], [960, 540])]),
            { "2": [{ address: "a1", appId: "app", x: 0.25, y: 0.25, width: 0.5, height: 0.5 }] })
        // Turned and scaled: 1920 x 1080 of the layout, next to the other one.
        same(read([client("0xb", 3, 1, [1920, 0], [960, 1080])])["3"], [{ address: "b", appId: "app", x: 0, y: 0, width: 0.5, height: 1 }])
        // Half out of its screen it is cut there; all of it out, nothing.
        same(read([client("0xc", 1, 0, [-960, 0], [1920, 1080])])["1"], [{ address: "c", appId: "app", x: 0, y: 0, width: 0.5, height: 1 }])
        same(read([client("0xd", 1, 0, [4000, 0], [100, 100])]), {})
        // The last used on top of its kind, the floating ones over the rest.
        same(read([client("0x1", 1, 0, [0, 0], [9, 9], { floating: true, focusHistoryID: 5 }), client("0x2", 1, 0, [0, 0], [9, 9]),
            client("0x3", 1, 0, [0, 0], [9, 9], { focusHistoryID: 3 })])["1"].map(entry => entry.address), ["3", "2", "1"])
        same(read([client("0x1", -98, 0, [0, 0], [9, 9]), client("0x2", 1, 7, [0, 0], [9, 9]), client("0x3", 1, 0, [0, 0], [9, 9], { hidden: true })]), {})
        same(Logic.workspaceWindows("no", screens), {})
    }

    function test_charge_limit() {
        compare(Logic.upowerBattery('ao 3 "/org/freedesktop/UPower/devices/line_power_AC" "/org/freedesktop/UPower/devices/mouse_dev_1" "/org/freedesktop/UPower/devices/battery_BAT1"'),
            "/org/freedesktop/UPower/devices/battery_BAT1")
        compare(Logic.upowerBattery("ao 0"), "")
        same(Logic.parseChargeLimit("b true\nb false\nu 80\n"), { supported: true, enabled: false, end: 80 })
        same(Logic.parseChargeLimit("b false\nb false\nu 0\n"), { supported: false, enabled: false, end: 0 })
        compare(Logic.parseChargeLimit("").supported, false)
    }

    function test_year_of_events() {
        const events = []
        for (let count = 0; count < 4000; count++) {
            const start = new Date(2026, 0, 1 + count % 365, 8 + count % 12)
            events.push(timed("event " + count, start, new Date(start.getTime() + 1800000)))
        }
        const calendar = calendarOf(events)
        compare(Object.keys(calendar.index).length, 365)
        compare(calendar.index["2026-01-01"].length, 11)
    }

    function test_is_browser_data() {
        return [
            { tag: "firefox", bus: "firefox.instance_1_42", entry: "", browser: true },
            { tag: "firefox esr", bus: "firefox-esr.instance1", entry: "firefox-esr", browser: true },
            { tag: "zen", bus: "unknown", entry: "app.zen_browser.zen", browser: true },
            { tag: "chromium", bus: "chromium.instance123", entry: "", browser: true },
            { tag: "chrome", bus: "x", entry: "google-chrome", browser: true },
            { tag: "brave", bus: "brave.instance7", entry: "brave-browser", browser: true },
            { tag: "edge", bus: "edge.instance7", entry: "", browser: true },
            { tag: "msedge", bus: "x", entry: "msedge", browser: true },
            { tag: "opera", bus: "opera.instance1", entry: "", browser: true },
            { tag: "vivaldi", bus: "vivaldi-stable", entry: "", browser: true },
            { tag: "librewolf", bus: "librewolf", entry: "", browser: true },
            { tag: "floorp", bus: "floorp", entry: "", browser: true },
            { tag: "waterfox", bus: "waterfox", entry: "", browser: true },
            { tag: "thorium", bus: "thorium", entry: "", browser: true },
            { tag: "helium", bus: "helium", entry: "", browser: true },
            { tag: "plasma", bus: "plasma-browser-integration", entry: "", browser: true },
            { tag: "capitals", bus: "Firefox", entry: "", browser: true },
            { tag: "spotify", bus: "spotify", entry: "spotify", browser: false },
            { tag: "mpv", bus: "mpv", entry: "mpv", browser: false },
            { tag: "feishin", bus: "Feishin", entry: "org.jeffvli.feishin", browser: false },
            { tag: "part of a word", bus: "zenith", entry: "knowledge.editor", browser: false },
            { tag: "unknown", bus: undefined, entry: undefined, browser: false }
        ]
    }
    function test_is_browser(data) {
        compare(Logic.isBrowser(data.bus && "org.mpris.MediaPlayer2." + data.bus, data.entry), data.browser)
    }

    // CoverController, with the stand-ins in mocks/: nothing is run.
    Component {
        id: coverController
        CoverController {
            url: ""
            fromBrowser: false
            previousUrl: ""
            nextUrl: ""
        }
    }
    function coverScript(covers) { return covers.children[1] }
    // The arguments of the script running, "" for none.
    function bringing(covers) {
        const script = coverScript(covers)
        return script.running ? script.command.slice(3).join(" ") : ""
    }
    function bring(covers, path) {
        coverScript(covers).end(path)
        wait(0)
    }
    function showCover(covers, url) {
        covers.url = url
        wait(0)
    }

    function test_cover_addresses() {
        const covers = createTemporaryObject(coverController, this)
        showCover(covers, "file:///tmp/a.png")
        compare(covers.art, "file:///tmp/a.png")
        showCover(covers, "/tmp/a b#.png")
        compare(covers.art, "file:///tmp/a%20b%23.png")
        for (const url of ["data:image/png;base64,AAAA", "ftp://a/b.png", "image://icon/x", "qrc:/x.png", "a.png", ""]) {
            showCover(covers, url)
            compare(covers.art, "", url)
        }
        compare(coverScript(covers).starts, 0)
    }

    function test_cover_from_the_web() {
        const covers = createTemporaryObject(coverController, this)
        showCover(covers, "https://a/1")
        compare(coverScript(covers).command.slice(0, 3).join(" "), "python3 -I /shell/scripts/cover.py")
        compare(bringing(covers), "https://a/1")
        compare(covers.art, "")
        bring(covers, "/run/1")
        compare(covers.art, "file:///run/1")
        // The last one stays until the next one comes, or turns out not to.
        covers.fromBrowser = true
        showCover(covers, "https://a/2")
        compare(bringing(covers), "--public https://a/2")
        compare(covers.art, "file:///run/1")
        bring(covers, "")
        compare(covers.art, "")
        // It is not asked for again, and a known one needs no script.
        compare(bringing(covers), "")
        showCover(covers, "https://a/1")
        compare(covers.art, "file:///run/1")
        compare(coverScript(covers).starts, 2)
    }

    function test_cover_that_takes_long() {
        const covers = createTemporaryObject(coverController, this)
        showCover(covers, "file:///tmp/a.png")
        showCover(covers, "https://a/1")
        compare(covers.art, "file:///tmp/a.png")
        tryCompare(covers, "art", "", 3000)
        bring(covers, "/run/1")
        compare(covers.art, "file:///run/1")
    }

    function test_cover_queue() {
        const covers = createTemporaryObject(coverController, this)
        showCover(covers, "https://a/1")
        covers.nextUrl = "https://a/2"
        wait(0)
        compare(bringing(covers), "https://a/1")
        // A track skipped at once: its cover gives way, and comes later.
        covers.previousUrl = "https://a/1"
        covers.nextUrl = ""
        showCover(covers, "https://a/3")
        compare(bringing(covers), "https://a/3")
        bring(covers, "/run/3")
        compare(covers.art, "file:///run/3")
        compare(bringing(covers), "https://a/1")
        bring(covers, "/run/1")
        compare(covers.art, "file:///run/3")
        compare(covers.fileFor("https://a/1"), "file:///run/1")
        // The second one was the next track's, which is no longer the next.
        compare(bringing(covers), "")
        covers.nextUrl = "https://a/4"
        wait(0)
        compare(bringing(covers), "--public https://a/4")
        bring(covers, "/run/4")
        showCover(covers, "https://a/4")
        compare(covers.art, "file:///run/4")
    }

    function test_cover_back_and_forth() {
        const covers = createTemporaryObject(coverController, this)
        showCover(covers, "https://a/1")
        covers.url = "https://a/2"
        covers.url = "https://a/1"
        wait(0)
        compare(bringing(covers), "https://a/1")
        bring(covers, "/run/1")
        compare(covers.art, "file:///run/1")
    }

    function test_cover_memory() {
        const covers = createTemporaryObject(coverController, this)
        for (let count = 0; count < 30; count++) {
            showCover(covers, "https://a/" + count)
            bring(covers, "/run/" + count)
        }
        compare(Object.keys(covers.files).length, covers.remembered)
        compare(covers.fileFor("https://a/9"), "")
        compare(covers.fileFor("https://a/29"), "file:///run/29")
    }

    function test_scanDelay() {
        compare(Logic.scanDelay(false, 0), 60000)
        compare(Logic.scanDelay(false, 3), 60000)
        compare([0, 1, 2, 3, 4, 5, 50].map(failures => Logic.scanDelay(true, failures)),
            [2500, 5000, 10000, 20000, 40000, 60000, 60000])
    }
}
