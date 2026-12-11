import QtQuick
import QtTest
import "../../qml/logic.js" as Logic

TestCase {
    name: "Logic"

    function same(actual, expected) {
        compare(JSON.stringify(actual), JSON.stringify(expected))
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

    function test_parse_lyrics_without_synced() {
        for (const text of ["", "PLAIN\n[00:01.00]x", "[00:01.00]x", "NONE\n", "SYNCED\n\nno tags\n"])
            same(Logic.parseLyricsText(text), { lines: [], synced: false })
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
            1: [{ name: "Kitty", count: 2 }, { name: "Firefox", count: 1 }],
            2: [{ name: "Mpv", count: 1 }]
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
}
