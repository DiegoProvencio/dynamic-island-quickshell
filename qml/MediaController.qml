pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import "logic.js" as Logic

// Follows one MPRIS player: which one, whether its music should be on the
// island, its track and the commands to it. Everything (metadata, position,
// buttons) goes to that same player.
//
// `phase` is not the player's state but what to show of it (Logic.mediaPhase):
// browsers report a pause for as long as the seek bar is held, and players may
// leave for a moment between tracks. Neither should make the island drop the
// music and bring it back.
Scope {
    id: controller

    // True during the katana cut: what the players do is applied after it.
    required property bool suspended

    // The followed player's track changed, or got a field it was missing.
    signal trackUpdated()
    // `position()` is worth reading again: a tick asked for it, or a seek.
    signal positionSampled()

    readonly property int glitch: 300
    property double pauseExpectedUntil: 0

    // playerctld mirrors whichever player it controls: following it too would
    // count that player twice.
    readonly property var players: Mpris.players.values.filter(candidate =>
        !candidate.dbusName.endsWith(".playerctld"))
    // Keyed by D-Bus name: MprisPlayer.uniqueId identifies a track, and two
    // players can share it.
    readonly property var states: players.map(candidate => ({
        id: candidate.dbusName,
        playing: candidate.playbackState === MprisPlaybackState.Playing,
        paused: candidate.playbackState === MprisPlaybackState.Paused
    }))

    property string playerId: ""
    readonly property MprisPlayer player: players.find(candidate => candidate.dbusName === playerId) ?? null
    // "playing", "paused" or "gone" (stopped, or off the bus).
    property string raw: "gone"
    property double stoppedAt: 0

    property string phase: "idle"
    readonly property bool playing: phase === "playing"
    // The music holds the island: playing, or paused a moment ago.
    readonly property bool engaged: phase !== "idle"
    // There is a track to show, even if it was paused long ago.
    readonly property bool available: engaged || raw !== "gone"

    function rawOf(id) {
        const state = states.find(candidate => candidate.id === id)
        return !state ? "gone" : state.playing ? "playing" : state.paused ? "paused" : "gone"
    }

    function update() {
        phaseTimer.stop()
        if (suspended)
            return
        const now = Date.now()
        const followed = rawOf(playerId)
        if (raw === "playing" && followed !== "playing")
            stoppedAt = now
        raw = followed
        // While its music is still on the island, a player that stopped is
        // only left for one that plays.
        const limits = { glitch: stoppedAt < pauseExpectedUntil ? 0 : glitch, pause: 5000, gone: 1200 }
        if (!engaged || raw === "playing" || states.some(state => state.playing)) {
            playerId = Logic.pickPlayer(states, playerId, engaged && now - stoppedAt < limits.glitch)
            raw = rawOf(playerId)
        }
        phase = Logic.mediaPhase(phase, raw, now - stoppedAt, limits)
        if (!engaged) {
            playerId = Logic.pickPlayer(states, playerId, false)
            raw = rawOf(playerId)
        }
        const delay = Logic.mediaPhaseDelay(phase, raw, now - stoppedAt, limits)
        if (delay > 0) {
            phaseTimer.interval = delay
            phaseTimer.start()
        }
    }

    onStatesChanged: update()
    onSuspendedChanged: update()
    Component.onCompleted: update()

    Timer {
        id: phaseTimer
        onTriggered: controller.update()
    }

    // ── Track ───────────────────────────────────────────────────────────────
    readonly property string trackKey: player && raw !== "gone"
        ? [player.dbusName, player.trackTitle, player.trackArtist, player.trackArtUrl, player.length,
            String((player.metadata || {})["xesam:url"] || "")].join("\u001f") : ""
    // Fields arrive one by one; wait for them to settle. Nothing is announced
    // when the player leaves: its last track stays until `available` ends.
    onTrackKeyChanged: if (trackKey !== "") trackTimer.restart()
    Timer {
        id: trackTimer
        interval: 60
        onTriggered: controller.trackUpdated()
    }

    // { title, artist, artUrl, length (s), url }, or null without a player.
    function track() {
        if (trackKey === "")
            return null
        return {
            title: player.trackTitle || "",
            artist: player.trackArtist || "",
            artUrl: player.trackArtUrl || "",
            length: player.lengthSupported ? Math.max(0, Number(player.length) || 0) : 0,
            url: String((player.metadata || {})["xesam:url"] || "")
        }
    }

    // ── Position ────────────────────────────────────────────────────────────
    // Quickshell does not push the position: emitting positionChanged() makes
    // it extrapolate again. Seeks made in the player emit it by themselves.
    function samplePosition() {
        if (player && player.positionSupported)
            player.positionChanged()
    }
    // Seconds, or -1 when unknown.
    function position() {
        const value = player && player.positionSupported ? Number(player.position) : NaN
        return Number.isFinite(value) ? Math.max(0, value) : -1
    }
    Connections {
        target: controller.player
        function onPositionChanged() { controller.positionSampled() }
    }

    // ── Commands ────────────────────────────────────────────────────────────
    readonly property bool canGoNext: player !== null && player.canGoNext
    readonly property bool canGoPrevious: player !== null && player.canGoPrevious
    readonly property bool canSeek: player !== null && player.canSeek && player.positionSupported
    readonly property string playerName: player ? player.identity : ""
    readonly property bool canToggle: player !== null && player.canTogglePlaying
    // "On" / "Off", or "" when the player has no such mode.
    readonly property string shuffleMode: !player || !player.shuffleSupported ? "" : player.shuffle ? "On" : "Off"
    // "None", "Playlist", "Track" or "".
    readonly property string loopMode: !player || !player.loopSupported ? ""
        : player.loopState === MprisLoopState.Track ? "Track"
        : player.loopState === MprisLoopState.Playlist ? "Playlist" : "None"

    function step(direction) {
        if (direction > 0 && canGoNext)
            player.next()
        else if (direction < 0 && canGoPrevious)
            player.previous()
    }
    function toggle() {
        if (!canToggle)
            return
        // Asked for here: no need to wait and see whether it is a seek.
        pauseExpectedUntil = raw === "playing" ? Date.now() + 1500 : 0
        player.togglePlaying()
    }
    function seek(seconds) {
        if (canSeek)
            player.position = seconds
    }
    function toggleShuffle() {
        if (shuffleMode !== "")
            player.shuffle = !player.shuffle
    }
    function cycleLoop() {
        if (loopMode === "")
            return
        const modes = { None: MprisLoopState.None, Playlist: MprisLoopState.Playlist, Track: MprisLoopState.Track }
        player.loopState = modes[Logic.nextLoopMode(loopMode)]
    }
}
