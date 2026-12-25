local Config = require("../shared/Config")
local RoundNet = require("../shared/RoundNet")
local Engine = require("../shared/Engine")


_G.RoundState = {
	Phase = "Waiting", Timer = 0, Survivors = 0, Total = 0, Kills = 0,
	Role = "None", KillerName = "", Winner = "",
}
_G.IsKiller = false
_G.KillerName = ""
_G.PlayerProfile = { Souls = 0, OwnedDan = "Default", OwnedJeff = "Default", EquippedDan = "Default", EquippedJeff = "Default" }
_G.TrackTarget, _G.TrackTime = "", 0
local previousPhase = "Waiting"
local previousRole = "None"

Net.On(RoundNet.Track, function(data)
	if _G.IsKiller then _G.TrackTarget, _G.TrackTime = data.Name, data.Duration or 1.5 end
end)

_G.Loadout = { "", "" }
Net.On(RoundNet.Loadout, function(data)
	_G.Loadout = { data.A1, data.A2 }
end)

Net.On(RoundNet.Profile, function(data)
	_G.PlayerProfile = data
	if _G.OnProfile then pcall(_G.OnProfile, data) end
end)

Net.On(RoundNet.State, function(data)
	local oldPhase, oldRole = previousPhase, previousRole
	previousPhase, previousRole = data.Phase, data.Role
	_G.RoundState = data
	_G.IsKiller = data.Role == "Killer"
	_G.KillerName = data.KillerName
	if _G.OnRoundState then
		pcall(_G.OnRoundState, data)
	end
	if oldPhase ~= "Countdown" and data.Phase == "Countdown" then
		_G.Combat = _G.Combat or {}
		_G.Combat[data.KillerName] = { anim = "KillerSlash" }
		_G.ScenePoseName, _G.ScenePoseTime = data.KillerName, 1.8
		if _G.PlayCutscene then _G.PlayCutscene("KillerIntro") end
	elseif oldPhase == "Playing" and data.Phase == "Ended" then
		_G.Combat = _G.Combat or {}
		_G.Combat[data.KillerName] = { anim = "KillerSlash" }
		_G.ScenePoseName, _G.ScenePoseTime = data.KillerName, 1.8
		if _G.PlayCutscene then _G.PlayCutscene("KillerOutro") end
	end
end)

_G.Combat = {}
_G.Cooldowns = { stab = 0, block = 0, lunge = 0 }

local function myName()
	local camera = World.Viewport.Camera
	local orbit = camera and camera.CameraOrbit
	return orbit and orbit.Subject and Engine.nameOf(orbit.Subject)
end

local jeffSlashCombo = 0
Net.On(RoundNet.Combat, function(data)
	if data.Anim ~= "keep" then
		if data.Anim ~= "" then
			local anim = data.Anim
			if anim == "KillerSlash" then
				jeffSlashCombo = (jeffSlashCombo % 3) + 1
				anim = "KillerSlash" .. (jeffSlashCombo == 1 and "" or tostring(jeffSlashCombo))
			end
			local action = { anim = anim }
			if data.HasOrigin then
				action.origin = Vector3.new(data.OriginX, data.OriginY, data.OriginZ)
				action.yaw = data.Yaw
			end
			_G.Combat[data.Name] = action
		else
			_G.Combat[data.Name] = nil
		end
	end
	if data.Slot ~= "" and data.Name == myName() then
		_G.Cooldowns[data.Slot] = data.Cooldown
	end
end)

local blocking = false
function Update(dt)
	_G.ScenePoseTime = math.max(0, (_G.ScenePoseTime or 0) - dt)
	if _G.ScenePoseTime <= 0 and _G.ScenePoseName and _G.Combat then
		_G.Combat[_G.ScenePoseName] = nil
		_G.ScenePoseName = nil
	end
	_G.TrackTime = math.max(0, (_G.TrackTime or 0) - dt)
	if _G.TrackTime <= 0 then _G.TrackTarget = "" end
	for slot, left in _G.Cooldowns do
		_G.Cooldowns[slot] = math.max(0, left - dt)
	end
	local role = _G.RoundState.Phase == "Playing" and _G.RoundState.Role
	if role ~= "Killer" and role ~= "Survivor" then
		blocking = false
		table.clear(_G.Combat)
		for slot in _G.Cooldowns do _G.Cooldowns[slot] = 0 end
		return
	end
	if role == "Killer" and Input.WasPressed(Config.KILLER.ATTACK_KEY) and Net.Budget() > 0 then
		Net.Send(RoundNet.Attack, { Pressed = true })
	end
	if role == "Killer" then
		if Input.WasPressed(Config.KILLER.LUNGE.KEY) and Net.Budget() > 0 then
			Net.Send(RoundNet.Lunge, { Pressed = true })
		end
		if Input.WasPressed(Config.KILLER.BOOMERANG.KEY) and Net.Budget() > 0 then
			Net.Send(RoundNet.Ability, { Name = "Boomerang" })
		end
	else
		for index, key in { "Q", "E" } do
			local name = _G.Loadout[index]
			if name ~= "" and Input.WasPressed(key) and Net.Budget() > 0 then
				if name == "Block" then
					Net.Send(RoundNet.Block, { Down = true })
				else
					Net.Send(RoundNet.Ability, { Name = name })
				end
			end
		end
	end
end
