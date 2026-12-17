pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import "config.js" as ConfigLogic
import "logic.js" as Logic

// Owns the island's colours: the theme choice ("tide" or "matugen"), the
// system palette (Tide's fixed one, or Matugen's read from Waybar's
// colors.css), the cover palette of the track on screen and its fade into
// the next one, the accents blended from them, Waybar's colours for the
// workspace pill, and the colour helpers the views use.
//
// The fade between cover palettes lives here as well (fadeToTrackPalette,
// trackGradientAnimation) because it only moves colours. What hangs on the
// swipe hand-off (which palette run and swipe a fade belongs to, when the new
// track's content may enter) stays in EarbudIsland, which listens to
// trackPaletteFinished().
Scope {
    id: controller

    // The EarbudIsland configuration (config.json plus overrides).
    required property var config

    // Matugen's output in GTK's format: `colorsCss` (config), or Waybar's.
    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string colorsPath: ConfigLogic.expandPath(config.colorsCss, home)
        || ConfigLogic.configPath(Quickshell.env("XDG_CONFIG_HOME"), home, "waybar/colors.css")
    // The same for the scripts that work out a cover's palette.
    readonly property var scriptEnvironment: ({
        ISLAND_COLORS_CSS: colorsPath,
        ISLAND_MATUGEN_CONFIG: ConfigLogic.expandPath(config.matugenConfig, home)
    })

    // Emitted after a `coverAccent` change has reset the palette, so the
    // owner of the cover palette can ask for one again.
    signal coverAccentApplied()
    // Emitted when a fade started by fadeToTrackPalette() has completed.
    signal trackPaletteFinished()

    // "tide": graphite glass with compositor blur, white content and violet
    // accents (after Tide Island). "matugen": wallpaper palette + cover tint.
    readonly property bool tideTheme: config.theme !== "matugen"
    readonly property bool coverAccent: !tideTheme || config.coverAccent !== false
    // Glossy black glass (darker than Tide Island's graphite).
    readonly property color tidePanel: "#08080a"
    readonly property color tideViolet: "#b56cff"
    readonly property color tideVioletPaused: "#5f4b72"

    // Last content of colors.css ("" until read).
    property string systemCss: ""

    property color themeSurface: "#141318"
    property color themeSurfaceLow: "#0f0d13"
    property color themeOnSurface: "#e6e1e9"
    property color themeOnSurfaceVariant: "#c9c4d0"
    property color themePrimary: "#cabeff"
    property color themeSecondary: "#c9c3dc"
    property color themeTertiary: "#edb8cc"
    property color themeError: "#ffb4ab"
    property color themeOutline: "#48454e"
    Behavior on themeSurface { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeSurfaceLow { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeOnSurface { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on themeOnSurfaceVariant { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on themePrimary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeSecondary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeTertiary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeError { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeOutline { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }

    // Cover palette of the track on screen, the one it fades into, and how
    // far that fade is (0 → 1).
    property color trackPrimary: "#cabeff"
    property color trackSecondary: "#c9c3dc"
    property color trackTertiary: "#edb8cc"
    property color nextTrackPrimary: "#cabeff"
    property color nextTrackSecondary: "#c9c3dc"
    property color nextTrackTertiary: "#edb8cc"
    property real trackGradientProgress: 0
    // The track colours come from a cover (not the theme's stand-ins).
    property bool hasTrackPalette: false
    readonly property color accentPrimary: interpolateColor(trackPrimary, nextTrackPrimary, trackGradientProgress)
    readonly property color accentSecondary: interpolateColor(trackSecondary, nextTrackSecondary, trackGradientProgress)
    readonly property color accentTertiary: interpolateColor(trackTertiary, nextTrackTertiary, trackGradientProgress)

    // While a special workspace is open the workspace underneath is drawn in
    // Matugen's tertiary tone (pink by default) instead of lavender, and the
    // island's rim takes the same tone, so it never looks like the plain
    // workspace.
    readonly property color specialAccent: Logic.colorFromCss(systemCss, "tertiary", "#efb8c8")
    readonly property color specialAccentText: Logic.colorFromCss(systemCss, "on_tertiary_fixed", "#31101d")
    // Waybar's colours (matugen colors.css, already loaded as systemCss).
    readonly property color waybarPrimary: Logic.colorFromCss(systemCss, "primary", "#cfbdfe")
    readonly property color waybarOutline: Logic.colorFromCss(systemCss, "outline", "#948f99")
    readonly property color waybarActive: {
        const c = Qt.color(Logic.colorFromCss(systemCss, "primary_fixed", "#e8ddff"))
        return Qt.rgba(c.r, c.g, c.b, 0.75)
    }
    readonly property color waybarActiveText: Logic.colorFromCss(systemCss, "background", "#141218")

    onCoverAccentChanged: {
        if (tideTheme && !coverAccent)
            hasTrackPalette = false
        applySystemPalette(systemCss)
        coverAccentApplied()
    }
    onTideThemeChanged: applySystemPalette(systemCss)
    Component.onCompleted: applySystemPalette(systemCss)

    // Semantic colour in the Tide theme, wallpaper accent in the Matugen one.
    function toneFor(tone) {
        return tideTheme ? tone : themePrimary
    }

    function applySystemPalette(css) {
        systemCss = css
        if (tideTheme) {
            themeSurface = "#141416"
            themeSurfaceLow = tidePanel
            themeOnSurface = "#f5f5f7"
            themeOnSurfaceVariant = "#8e8e93"
            themePrimary = tideViolet
            themeSecondary = "#c58cff"
            themeTertiary = "#d9a8ff"
            themeError = "#ff453a"
            themeOutline = Qt.rgba(1, 1, 1, 0.15)
            if (coverAccent && hasTrackPalette)
                return
            trackPrimary = "#9f5cff"
            trackSecondary = tideViolet
            trackTertiary = "#d08cff"
            nextTrackPrimary = trackPrimary
            nextTrackSecondary = trackSecondary
            nextTrackTertiary = trackTertiary
            return
        }
        themeSurface = Logic.colorFromCss(css, "surface", themeSurface)
        themeSurfaceLow = Logic.colorFromCss(css, "surface_container_lowest", themeSurfaceLow)
        themeOnSurface = Logic.colorFromCss(css, "on_surface", themeOnSurface)
        themeOnSurfaceVariant = Logic.colorFromCss(css, "on_surface_variant", themeOnSurfaceVariant)
        themePrimary = Logic.colorFromCss(css, "primary", themePrimary)
        themeSecondary = Logic.colorFromCss(css, "secondary", themeSecondary)
        themeTertiary = Logic.colorFromCss(css, "tertiary", themeTertiary)
        themeError = Logic.colorFromCss(css, "error", themeError)
        themeOutline = Logic.colorFromCss(css, "outline_variant", themeOutline)
        if (!hasTrackPalette) {
            trackPrimary = themePrimary
            trackSecondary = themeSecondary
            trackTertiary = themeTertiary
        }
    }

    function interpolateColor(start, end, amount) {
        const t = Math.max(0, Math.min(1, amount))
        return Qt.rgba(
            start.r * (1 - t) + end.r * t,
            start.g * (1 - t) + end.g * t,
            start.b * (1 - t) + end.b * t,
            start.a * (1 - t) + end.a * t
        )
    }

    function blendTint(base, accent, amount) {
        return Qt.tint(base, Qt.rgba(accent.r, accent.g, accent.b, amount))
    }

    // A calendar's own colour, kept readable on the island.
    function calendarTint(color) {
        const own = Qt.color(color)
        return Qt.hsla(Math.max(0, own.hslHue), own.hslSaturation,
            Logic.calendarLightness(own.hslLightness, themeOnSurface.hslLightness > 0.5), 1)
    }
    function batteryColorFor(level) {
        if (!Number.isFinite(level))
            return themeOnSurfaceVariant
        if (tideTheme) {
            // iOS-style system colours: red, amber, then green.
            const t = Math.max(0, Math.min(100, level)) / 100
            return t < 0.4
                ? interpolateColor(Qt.color("#ff453a"), Qt.color("#ffcc00"), t / 0.4)
                : interpolateColor(Qt.color("#ffcc00"), Qt.color("#34c759"), Math.min(1, (t - 0.4) / 0.3))
        }
        // Matugen has no success role. Keep full charge semantically green,
        // while deriving its brightness and saturation from the active theme.
        const saturation = Math.max(0.62, Math.min(0.82, themePrimary.hslSaturation))
        const lightness = Math.max(0.42, Math.min(0.56, themePrimary.hslLightness))
        const fullCharge = Qt.hsla(1 / 3, saturation, lightness, 1)
        return interpolateColor(themeError, fullCharge, Math.max(0, Math.min(100, level)) / 100)
    }

    // What fills the earbuds' drawing: plain while there is plenty, so a
    // colour always means something (charging, low, almost empty).
    function chargeColorFor(level, charging) {
        if (charging)
            return toneFor("#34c759")
        if (level < 15)
            return tideTheme ? "#ff453a" : themeError
        if (level < 35)
            return toneFor("#ff9f0a")
        return tideTheme ? "#f2f2f5" : themePrimary
    }

    // Starts the fade to the cover palette in `jsonText` (matugen-palette.sh
    // output). Returns false, changing nothing, if it is not JSON.
    function fadeToTrackPalette(jsonText) {
        let palette
        try {
            palette = JSON.parse(jsonText)
        } catch (error) {
            return false
        }
        const colors = palette.colors || {}
        function role(name, fallback) {
            return colors[name]?.default?.color || fallback
        }
        // Without `coverAccent` the Tide theme keeps its fixed violet accents;
        // the palette run still paces the swipe hand-off, so the transition
        // itself is kept.
        const primary = coverAccent ? role("primary", themePrimary) : trackPrimary
        const secondary = coverAccent ? role("secondary", themeSecondary) : trackSecondary
        const tertiary = coverAccent ? role("tertiary", themeTertiary) : trackTertiary
        if (trackGradientAnimation.running) {
            trackPrimary = interpolateColor(trackPrimary, nextTrackPrimary, trackGradientProgress)
            trackSecondary = interpolateColor(trackSecondary, nextTrackSecondary, trackGradientProgress)
            trackTertiary = interpolateColor(trackTertiary, nextTrackTertiary, trackGradientProgress)
            trackGradientAnimation.stop()
            trackGradientProgress = 0
        }
        nextTrackPrimary = primary
        nextTrackSecondary = secondary
        nextTrackTertiary = tertiary
        trackGradientProgress = 0
        trackGradientAnimation.restart()
        return true
    }

    function finishTrackPaletteFade() {
        trackPrimary = nextTrackPrimary
        trackSecondary = nextTrackSecondary
        trackTertiary = nextTrackTertiary
        hasTrackPalette = coverAccent
        trackGradientProgress = 0
        trackPaletteFinished()
    }

    FileView {
        id: matugenSystemPalette
        path: controller.colorsPath
        watchChanges: true
        printErrors: false
        onLoaded: controller.applySystemPalette(text())
        onFileChanged: reload()
    }

    NumberAnimation {
        id: trackGradientAnimation
        target: controller
        property: "trackGradientProgress"
        from: 0
        to: 1
        duration: 520
        easing.type: Easing.InOutCubic
        onFinished: controller.finishTrackPaletteFade()
    }
}
