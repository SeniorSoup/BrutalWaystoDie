local Jeff = require("../characters/killers/Jeff/Config")
local Engine = require("../shared/Engine")
local Theme = Jeff.ChaseTheme
local soundEntity = nil
local volume = 0
local wanted = 0
local warned = false

local function stopSound()
	if soundEntity then
		pcall(function() soundEntity.Sound:Stop() end)
		pcall(function() soundEntity:Destroy() end)
	end
	soundEntity = nil
	volume, wanted = 0, 0
end

local function startSound()
	if soundEntity then return end
	local ok, entity = pcall(World.Spawn, {
		Name = "JeffChaseTheme",
		Sound = { SoundId = Theme.AssetId, Volume = 0, Looped = true },
	})
	if ok and entity then
		soundEntity = entity
		pcall(function() soundEntity.Sound:Play() end)
	elseif not warned then
		warned = true
		warn("ChaseMusic: could not create the local chase sound; check the audio asset and Sound component")
	end
end

function Update(dt)
	local state = _G.RoundState or {}
	if state.Phase ~= "Playing" or state.Role ~= "Survivor" or _G.CutsceneActive then
		wanted = 0
	else
		local camera = World.Viewport.Camera
		local orbit = camera and camera.CameraOrbit
		local mine = orbit and orbit.Subject
		local myPos = mine and Engine.position(mine)
		local killerPos = nil
		if myPos then
			for _, character in World.Query(Component.Avatar) do
				if Engine.nameOf(character) == state.KillerName then
					killerPos = Engine.position(character)
					break
				end
			end
		end
		if myPos and killerPos then
			local distance = (myPos - killerPos).Magnitude
			if distance <= Theme.StartDistance then
				wanted = Theme.Volume * (1 - math.clamp(distance / Theme.StartDistance, 0, 1) * 0.45)
			elseif distance >= Theme.StopDistance then
				wanted = 0
			else
				wanted = volume
			end
		else
			wanted = 0
		end
	end
	if wanted > 0.001 then startSound() end
	local rate = 1 - math.exp(-dt / math.max(Theme.FadeSeconds, 0.05))
	volume += (wanted - volume) * rate
	if soundEntity then
		pcall(function() soundEntity.Sound.Volume = volume end)
		if wanted <= 0.001 and volume <= 0.01 then stopSound() end
	end
end
