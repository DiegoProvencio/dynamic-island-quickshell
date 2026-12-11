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
        compare(values.use24h, true)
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
            { tag: "foldUntouchedMs", low: 300, high: 60000 }
        ]
    }

    function test_out_of_range(data) {
        const raw = {}
        raw[data.tag] = -1
        compare(ConfigLogic.sanitize(raw)[data.tag], data.low)
        raw[data.tag] = 1000000
        compare(ConfigLogic.sanitize(raw)[data.tag], data.high)
    }

    function test_night_temperature_is_an_integer() {
        compare(ConfigLogic.sanitize({ nightTemperature: 4500.6 }).nightTemperature, 4501)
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
        compare(ConfigLogic.merge(file, { barMode: "yes" }).barMode, false)
    }
}
