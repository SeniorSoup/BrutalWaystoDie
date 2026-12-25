
local COLD = Color.fromHex("#303C42")
local FOG_START, FOG_END, DRIFT = 20, 150, 20
local AMBIENT_ENERGY = 0.3
local LIGHTNING = true

local warned = {}
local function set(system, prop, value)
	local key = system .. "." .. prop
	local ok, err = pcall(function()
		World[system][prop] = value
	end)
	if not ok and not warned[key] then
		warned[key] = true
		warn("Could not set " .. key .. ": " .. tostring(err))
	end
end

set("Fog", "Mode", "Linear")
set("Fog", "Color", COLD)
set("Fog", "Start", FOG_START)
set("Fog", "End", FOG_END)

set("Background", "Color", COLD)

set("Ambient", "Color", Color.fromHex("#5A6B85"))
set("Ambient", "SkyContribution", 0)
set("Ambient", "Energy", AMBIENT_ENERGY)

set("Exposure", "MaxEV", 8.5)
set("Exposure", "MinEV", 8)

set("Flare", "Intensity", 0)
set("Flare", "RaysIntensity", 0)

set("Sun", "Color", Color.fromHex("#8095C0"))
set("Sun", "Intensity", 0.2)

local elapsed = 0
local nextStrike = 15
local flash = 0

function Update(dt)
	elapsed += dt
	set("Fog", "End", FOG_END + math.sin(elapsed * 0.25) * DRIFT)

	if LIGHTNING and elapsed >= nextStrike then
		nextStrike = elapsed + math.random(15, 40)
		flash = 0.2
		set("Ambient", "Energy", 2)
	elseif flash > 0 then
		flash -= dt
		if flash <= 0 then
			set("Ambient", "Energy", AMBIENT_ENERGY)
		end
	end
end