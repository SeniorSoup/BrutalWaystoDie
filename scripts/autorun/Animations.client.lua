local Animator = require("../shared/Animator")
local Engine = require("../shared/Engine")
local Config = require("../shared/Config")
local active = {}

function Update(dt)
	local current = {}

	local camera = World.Viewport.Camera
	local orbit = camera and camera.CameraOrbit
	local mine = orbit and orbit.Subject

	for _, character in World.Query(Component.Avatar) do
		if character:Has(Component.FloorInfo) and character:Find("Torso") then
			local locked = nil
			local role = "Survivor"
			if mine and character == mine then
				locked = _G.CameraLocked == true
				if _G.IsKiller then
					role = "Killer"
				end
			elseif _G.KillerName and _G.KillerName ~= "" and Engine.nameOf(character) == _G.KillerName then
				role = "Killer"
			end
			local name = Engine.nameOf(character) or ""
			local hurt = false
			local damage = role == "Survivor" and _G.DamageLevels and _G.DamageLevels[name]
			if damage then
				hurt = (1 - damage) * Config.DAMAGE.MAX_HEALTH < Config.HURT.BELOW_HP
			end
			Animator.update(character, dt, character.Velocity, character.FloorInfo.OnGround, nil, locked, role, _G.Combat and _G.Combat[name], hurt)
			current[character] = true
		end
	end

	for character in active do
		if not current[character] then
			Animator.remove(character)
		end
	end
	active = current
end
