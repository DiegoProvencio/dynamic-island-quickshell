import QtQuick
import QtTest
import "../../qml/config.js" as ConfigLogic

TestCase {
    name: "Config"

    function test_empty_input_gives_defaults() {
        for (const raw of [undefined, null, 3, "x", [], {}])
            compare(JSON.stringify(ConfigLogic.sanitize(raw)),
                JSON.stringify(ConfigLogic.sanitize(ConfigLogic.defaults)))
        const values = ConfigLogic.sanitize({})
        for (const key in ConfigLogic.defaults)
            compare(JSON.stringify(values[key]), JSON.stringify(ConfigLogic.defaults[key]), key)
    }

    function test_invalid_types() {
        const values = ConfigLogic.sanitize({
            idleClock: "true", use24h: 0, blur: null,
            osdTimeoutMs: "2000", glassOpacity: NaN, barScale: Infinity, osd: false
        })
        compare(values.idleClock, false)
        compare(values.use24h, "auto")
        compare(values.blur, true)
        compare(values.osdTimeoutMs, 1400)
        compare(values.glassOpacity, 0.85)
        compare(values.barScale, 1.15)
        compare(values.osd.volume, true)
    }

    function test_out_of_range_data() {
        return [
            { tag: "osdTimeoutMs", low: 300, high: 10000 },
            { tag: "glassOpacity", low: 0.2, high: 1 },
            { tag: "nightTemperature", low: 1000, high: 20000 },
            { tag: "barScale", low: 0.8, high: 1.6 },
            { tag: "foldDelayMs", low: 300, high: 60000 },
            { tag: "foldUntouchedMs", low: 300, high: 60000 },
            { tag: "eventNotice", low: 0, high: 60 }
        ]
    }

    function test_out_of_range(data) {
        const raw = {}
        raw[data.tag] = -1
        compare(ConfigLogic.sanitize(raw)[data.tag], data.low)
        raw[data.tag] = 1000000
        compare(ConfigLogic.sanitize(raw)[data.tag], data.high)
    }

    function test_event_notices() {
        compare(ConfigLogic.sanitize({}).eventNotices, "reminders")
        compare(ConfigLogic.sanitize({ eventNotices: "all" }).eventNotices, "all")
        compare(ConfigLogic.sanitize({ eventNotices: "bad" }).eventNotices, "reminders")
        compare(ConfigLogic.sanitize({ eventNotice: 0 }).eventNotices, "never")
    }

    function test_use_24h() {
        for (const value of ["auto", true, false])
            compare(ConfigLogic.sanitize({ use24h: value }).use24h, value)
        for (const value of [undefined, "true", "24", 1])
            compare(ConfigLogic.sanitize({ use24h: value }).use24h, "auto")
        compare(ConfigLogic.merge(ConfigLogic.sanitize({ use24h: false }), {}).use24h, false)
    }

    function test_config_path() {
        compare(ConfigLogic.configPath("/x/conf", "/home/x", "waybar/colors.css"), "/x/conf/waybar/colors.css")
        for (const unset of [undefined, null, ""])
            compare(ConfigLogic.configPath(unset, "/home/x", "waybar/colors.css"), "/home/x/.config/waybar/colors.css")
    }

    function test_default_view() {
        compare(ConfigLogic.sanitize({}).defaultView, "auto")
        compare(ConfigLogic.sanitize({ defaultView: "clock" }).defaultView, "clock")
        compare(ConfigLogic.sanitize({ defaultView: "music" }).defaultView, "auto")
    }

    function test_night_temperature_is_an_integer() {
        compare(ConfigLogic.sanitize({ nightTemperature: 4500.6 }).nightTemperature, 4501)
    }

    function test_osd_brightness_keys() {
        compare(ConfigLogic.sanitize({ osd: { brightness: "keys" } }).osd.brightness, "keys")
        compare(ConfigLogic.sanitize({ osd: { brightness: "other" } }).osd.brightness, true)
        compare(ConfigLogic.sanitize({ osd: { volume: "keys" } }).osd.volume, true)
    }

    function test_unknown_keys_and_theme() {
        const values = ConfigLogic.sanitize({ extra: 1, theme: "neon", osd: { extra: true } })
        compare(values.extra, undefined)
        compare(values.osd.extra, undefined)
        compare(values.theme, "tide")
        compare(ConfigLogic.sanitize({ theme: "matugen" }).theme, "matugen")
    }

    function test_partial_osd() {
        const osd = ConfigLogic.sanitize({ osd: { volume: false, power: "no" } }).osd
        compare(osd.volume, false)
        compare(osd.brightness, true)
        compare(osd.power, true)
        compare(osd.workspace, true)
    }

    function test_merge_overrides() {
        const file = ConfigLogic.sanitize({ barMode: true, osd: { volume: false } })
        const values = ConfigLogic.merge(file, { barMode: false, idleClock: true })
        compare(values.barMode, false)
        compare(values.idleClock, true)
        compare(values.osd.volume, false)
        compare(file.barMode, true)
        compare(ConfigLogic.merge(file, {}).barMode, true)
        compare(ConfigLogic.merge(file, { barMode: "yes" }).barMode, ConfigLogic.defaults.barMode)
    }

    function test_choices() {
        const values = ConfigLogic.sanitize({ language: "es", firstDayOfWeek: "sunday", monitor: " DP-1 ", font: 4 })
        compare(values.language, "es")
        compare(values.firstDayOfWeek, "sunday")
        compare(values.monitor, "DP-1")
        compare(values.font, "")
        compare(ConfigLogic.sanitize({ language: "xx", firstDayOfWeek: 1 }).language, "auto")
        compare(ConfigLogic.sanitize({ firstDayOfWeek: 1 }).firstDayOfWeek, "auto")
    }

    function test_shape() {
        compare(ConfigLogic.sanitize({}).shape, "pill")
        compare(ConfigLogic.sanitize({ shape: "notch" }).shape, "notch")
        compare(ConfigLogic.sanitize({ shape: "round" }).shape, "pill")
    }

    function test_workspace_labels() {
        compare(ConfigLogic.sanitize({ workspaceLabels: "kanji" }).workspaceLabels, "kanji")
        compare(ConfigLogic.sanitize({ workspaceLabels: "roman" }).workspaceLabels, "numbers")
        compare(ConfigLogic.sanitize({ workspaceLabels: [] }).workspaceLabels, "numbers")
        compare(JSON.stringify(ConfigLogic.sanitize({ workspaceLabels: ["web", 2, "mail!"] }).workspaceLabels),
            JSON.stringify(["web", "2", "mai"]))
    }

    function test_layer() {
        const file = ConfigLogic.layer({ barMode: true, barScale: 1.2, osd: { volume: true, power: false } },
            { barMode: false, osd: { volume: false } })
        compare(file.barMode, false)
        compare(file.barScale, 1.2)
        compare(JSON.stringify(file.osd), JSON.stringify({ volume: false, power: false }))
        compare(JSON.stringify(ConfigLogic.layer(null, [1])), "{}")
        compare(ConfigLogic.layer({ theme: "tide" }, undefined).theme, "tide")
        compare(ConfigLogic.merge(ConfigLogic.layer({ eventNotices: "reminders" }, { eventNotice: 0 }), {}).eventNotices, "never")
        compare(ConfigLogic.merge(ConfigLogic.layer({ eventNotices: "reminders" }, { eventNotice: 0, eventNotices: "all" }), {}).eventNotices, "all")
    }

    function test_expand_path() {
        compare(ConfigLogic.expandPath("~/a.css", "/home/x"), "/home/x/a.css")
        compare(ConfigLogic.expandPath("$HOME/a.css", "/home/x"), "/home/x/a.css")
        compare(ConfigLogic.expandPath("/a/~b", "/home/x"), "/a/~b")
        compare(ConfigLogic.expandPath("", "/home/x"), "")
    }
}
