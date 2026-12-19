-- Touchpad gestures for the island (hyprland.lua, Hyprland 0.55 or later).
-- Copy this file next to your hyprland.lua and add: require("gestures")
--
--   three fingers sideways           another view of the pill
--   SUPER + three fingers sideways   another track, and the pill follows your fingers
--   three fingers down               bring the island out; a long one opens its panel
--   three fingers up                 fold it; a long one sends it away

local island = "qs -c island-shell ipc call island "
local fingers = 3
local long = 140     -- from here on, a vertical gesture is a long one
local every = 25     -- milliseconds between two steps while a track is dragged

local function call(command) hl.exec_cmd(island .. command) end

-- Runs `done(distance)` once, when the fingers leave the touchpad.
local function on_finish(direction, axis, sign, done)
	local distance = 0
	hl.gesture({
		fingers = fingers,
		direction = direction,
		action = {
			start = function() distance = 0 end,
			update = function(event) distance = distance + sign * event.delta[axis] end,
			finish = function(event)
				if not event.cancelled then done(math.floor(distance)) end
				distance = 0
			end,
		},
	})
end

on_finish("horizontal", "x", 1, function(distance) call("viewSwipe " .. distance) end)
on_finish("down", "y", 1, function(distance) call(distance >= long and "expandFully" or "expand") end)
on_finish("up", "y", -1, function(distance) call(distance >= long and "hide" or "collapse") end)

local track = { distance = 0, sent = 0 }
hl.gesture({
	fingers = fingers,
	direction = "horizontal",
	mods = "SUPER",
	action = {
		start = function(event)
			track.distance, track.sent = 0, event.time_ms
			call("swipeStart")
		end,
		update = function(event)
			track.distance = track.distance + event.delta.x
			if event.time_ms - track.sent >= every then
				track.sent = event.time_ms
				call("swipeTo " .. math.floor(track.distance))
			end
		end,
		finish = function(event)
			call(event.cancelled and "swipeCancel" or "swipeFinish " .. math.floor(track.distance))
			track.distance = 0
		end,
	},
})
