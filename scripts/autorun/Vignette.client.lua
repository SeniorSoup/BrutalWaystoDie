local Config = require("../shared/Config")
local Engine = require("../shared/Engine")

local V = Config.VIGNETTE
local LAYERS = V.LAYERS
local SIDE, VERT = 0.22, 0.36

local screen
pcall(function()
	screen = World.Spawn({ UIRoot = true })
	screen.Parent = World.Viewport.Screen
end)

local strips = {}
local function spawnStrip(edge, layer)
	local f = (LAYERS - layer + 1) / LAYERS
	local size, pos, anchor
	if edge == "top" then
		size, pos, anchor = UIVector.fromScale(1, VERT * f), UIVector.fromScale(0.5, 0), Vector2.new(0.5, 0)
	elseif edge == "bottom" then
		size, pos, anchor = UIVector.fromScale(1, VERT * f), UIVector.fromScale(0.5, 1), Vector2.new(0.5, 1)
	elseif edge == "left" then
		size, pos, anchor = UIVector.fromScale(SIDE * f, 1), UIVector.fromScale(0, 0.5), Vector2.new(0, 0.5)
	else
		size, pos, anchor = UIVector.fromScale(SIDE * f, 1), UIVector.fromScale(1, 0.5), Vector2.new(1, 0.5)
	end
	local ok, e = pcall(World.Spawn, {
		Parent = screen,
		UIRect = { AnchorPoint = anchor, Position = pos, Size = size },
		UIPanel = { Color = Color.fromHex("#000000"), Opacity = 0 },
		UIOrder = { ZIndex = 1 },
		UIHidden = true,
	})
	return ok and e or nil
end
if screen then
	for layer = 1, LAYERS do
		strips[layer] = {}
		for _, edge in { "top", "bottom", "left", "right" } do
			table.insert(strips[layer], spawnStrip(edge, layer))
		end
	end
end

local lastAmount, lastRed, sinceWrite = -1, -1, 1
local function write(amount, red)
	local colour = Color.fromHex(string.format("#%02X%02X%02X", math.floor(0xA8 * red), math.floor(0x06 * red), math.floor(0x10 * red)))
	local hidden = amount <= 0.01
	local previous = 0
	for layer = 1, LAYERS do
		local wanted = amount * ((layer - 0.5) / LAYERS) ^ 2
		local own = 1 - (1 - wanted) / (1 - previous)
		previous = wanted
		for _, e in strips[layer] do
			pcall(function()
				e.UIPanel = { Color = colour, Opacity = own }
				e.UIHidden = hidden
			end)
		end
	end
end

local function myCharacter()
	local camera = World.Viewport.Camera
	local orbit = camera and camera.CameraOrbit
	return orbit and orbit.Subject
end

local function killerDistance(me)
	local name = _G.KillerName
	if not name or name == "" then
		return nil
	end
	local mine = Engine.position(me)
	if not mine then
		return nil
	end
	for _, character in World.Query(Component.Avatar) do
		if character ~= me and Engine.nameOf(character) == name then
			local theirs = Engine.position(character)
			if theirs then
				return (theirs - mine).Magnitude
			end
		end
	end
	return nil
end

local phase, bpm, low, near = 0, 60, 0, 0
local function bump(p, center, width)
	local d = (p - center) / width
	return math.exp(-d * d)
end

function Update(dt)
	local state = _G.RoundState or {}
	local live = state.Phase == "Playing" and (state.Role == "Killer" or state.Role == "Survivor")
	if not live then
		_G.HeartFov, _G.HeartRoll = 0, 0
		bpm, low, near = 60, 0, 0
		if lastAmount ~= 0 then
			lastAmount, lastRed = 0, 0
			write(0, 0)
		end
		return
	end

	local damage = _G.MyDamage or 0
	local targetBpm, targetLow, targetNear = 60, 0, 0

	if damage >= V.LOW_HP_AT then
		local t = math.clamp((damage - V.LOW_HP_AT) / math.max(0.01, 1 - V.LOW_HP_AT), 0, 1)
		targetBpm = V.LOW_BPM + (V.DEAD_BPM - V.LOW_BPM) * t
		targetLow = 0.5 + 0.5 * t
	end
	if state.Role == "Survivor" then
		local me = myCharacter()
		local distance = me and killerDistance(me)
		if distance and distance < V.NEAR_RANGE then
			local t = 1 - distance / V.NEAR_RANGE
			targetBpm = math.max(targetBpm, V.NEAR_BPM + (V.CLOSE_BPM - V.NEAR_BPM) * t)
			targetNear = 0.3 + 0.7 * t
		end
	end

	local ease = 1 - math.exp(-3 * dt)
	bpm += (targetBpm - bpm) * ease
	low += (targetLow - low) * ease
	near += (targetNear - near) * ease

	phase = (phase + bpm / 60 * dt) % 1
	local beat = math.clamp(bump(phase, 0.05, 0.05) + 0.65 * bump(phase, 0.27, 0.06), 0, 1)

	local amount = math.clamp(V.BASE + 0.3 * damage + 0.4 * low * beat + 0.3 * near * beat, 0, 0.85)
	local red = math.clamp(V.RED * low * beat + 0.25 * near * beat, 0, 1)

	sinceWrite += dt
	if sinceWrite >= 0.033 and (math.abs(amount - lastAmount) > 0.015 or math.abs(red - lastRed) > 0.04) then
		sinceWrite, lastAmount, lastRed = 0, amount, red
		write(amount, red)
	end

	local strength = math.max(low, near)
	_G.HeartFov = -V.FOV_PULSE * strength * beat
	_G.HeartRoll = V.ROLL * strength * beat * (if phase < 0.15 then 1 else -0.6)
end
