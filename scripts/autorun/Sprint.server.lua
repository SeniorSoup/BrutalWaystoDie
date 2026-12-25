local Config = require("../shared/Config")
local SprintNet = require("../shared/SprintNet")
local Roles = require("../shared/Roles")

local states = {}
local characterOf = {}

Component.Character.Added:Connect(function(character: Entity)
	local body = character.Character
	if body then
		body:SetStateEnabled("Jumping", false)
	end

	local player = Players.Of(character)
	states[character] = {
		player = player,
		sprint = false,
		locked = false,
		stamina = Config.MAX_STAMINA,
		exhausted = false,
		idle = 0,
		speed = nil,
		sent = -1,
	}
	if player then
		characterOf[player] = character
	end
end)

Net.On(SprintNet.Input, function(player: Entity, data)
	local character = characterOf[player]
	local state = character and states[character]
	if state then
		state.sprint = data.Sprint == true
		state.locked = data.Locked == true
	end
end)

local function setSpeed(character, state, speed)
	if not character:Has(Component.Locomotion) then
		return
	end
	local multiplier = (_G.Slowed and _G.Slowed[character]) or 1
	local boost = _G.SpeedBoosted and _G.SpeedBoosted[character]
	if boost and boost.untilTime and World.Clock.SessionTime < boost.untilTime then multiplier *= boost.mult or 1 end
	local fatigue = _G.Fatigued and _G.Fatigued[character]
	if fatigue and fatigue.untilTime and World.Clock.SessionTime < fatigue.untilTime then multiplier *= fatigue.mult or 1 end
	local offset = (_G.SpeedOffset and _G.SpeedOffset[character]) or 0
	local actual = if _G.BlockLocked and _G.BlockLocked[character] then 0 else math.max(0, speed + offset) * multiplier
	state.speed = speed
	if state.actual == actual then
		return
	end
	local locomotion = character.Locomotion
	if locomotion then
		locomotion.WalkSpeed = actual
		state.actual = actual
	end
end

function Update(dt)
	for character, state in states do
		if not character:IsAlive() then
			states[character] = nil
			if state.player and characterOf[state.player] == character then
				characterOf[state.player] = nil
			end
			continue
		end

		local P = Roles.get(_G.AsymRoles and _G.AsymRoles[character])

		local moving = false
		if character:Has(Component.Velocity) then
			local v = character.Velocity
			moving = v ~= nil and Vector3.new(v.X, 0, v.Z).Magnitude > 1
		end

		if moving and state.locked then
			local v = character.Velocity
			local flat = Vector3.new(v.X, 0, v.Z)
			local yaw = math.rad(character.Rotation:ToEuler().Y)
			local toward = flat:Dot(Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))) / flat.Magnitude
			if toward < -0.35 then
				state.backward = true
			elseif toward > -0.2 then
				state.backward = false
			end
		else
			state.backward = false
		end

		local sprinting = state.sprint and P.CAN_SPRINT ~= false and not state.exhausted and not state.backward
		local multiplier = if state.backward then P.BACKWARD_MULTIPLIER else 1

		if sprinting and moving then
			state.idle = 0
			state.stamina -= P.DRAIN_PER_SECOND * dt
			if state.stamina <= 0 then
				state.stamina = 0
				state.exhausted = true
			end
		else
			state.idle += dt
			if state.idle >= P.REGEN_DELAY then
				local regen = P.REGEN_PER_SECOND
				local buff = _G.StaminaBoosted and _G.StaminaBoosted[character]
				if buff and World.Clock.SessionTime < (buff.untilTime or 0) then regen *= buff.mult or 1 end
				state.stamina = math.min(P.MAX_STAMINA, state.stamina + regen * dt)
			end
			if state.exhausted and state.stamina >= P.RECOVER_AT then
				state.exhausted = false
			end
		end

		if (_G.Stunned and _G.Stunned[character]) or (_G.BlockLocked and _G.BlockLocked[character]) then
			setSpeed(character, state, 0)
		elseif state.backward or not moving then
			setSpeed(character, state, P.WALK_SPEED * multiplier)
		else
			local range = P.SPRINT_SPEED - P.WALK_SPEED
			local speed = math.max(state.speed or P.WALK_SPEED, P.WALK_SPEED)
			if sprinting then
				speed = math.min(P.SPRINT_SPEED, speed + range / P.SPRINT_BUILD_TIME * dt)
			else
				speed = math.max(P.WALK_SPEED, speed - range / P.SPRINT_SLOW_TIME * dt)
			end
			setSpeed(character, state, speed)
		end

		local value = state.stamina / P.MAX_STAMINA
		if state.player and math.abs(value - state.sent) > 0.01 then
			state.sent = value
			Net.SendTo(state.player, SprintNet.Stamina, { Value = value, Exhausted = state.exhausted })
		end
	end
end
