local Config = require("../shared/Config")
local Roles = require("../shared/Roles")

local firstPerson = false
local applied = nil 
local original = nil
local hidden = {}

local HEAD_REST = Vector3.new(0, 1.51, 0)
local step, bob, tilt, dip, fallSpeed = 0, 0, 0, 0, 0
local smoothed = Vector3.Zero

local function hide(entity)
	pcall(function()
		if hidden[entity] == nil then
			hidden[entity] = entity.Transparency
		end
		entity.Transparency = 1
	end)
end

local function showAll()
	for entity, transparency in hidden do
		pcall(function()
			entity.Transparency = transparency
		end)
	end
	hidden = {}
end

local BODY = { Torso = true, Head = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true }

local function hideExtras(entity)
	pcall(function()
		for _, child in entity:GetChildren() do
			if not BODY[child.Name] and not string.find(child.Name, "^Prop") then
				hide(child)
			end
			hideExtras(child)
		end
	end)
end

local function hideHead(character)
	hideExtras(character)
	local head = character:Find("Head")
	if head then
		hide(head)
		pcall(function()
			for _, child in head:GetChildren() do
				hide(child)
			end
		end)
	end
	pcall(function()
		for _, accessory in World.Query(Component.Worn) do
			local parent = accessory.Parent
			while parent and parent ~= character do
				parent = parent.Parent
			end
			if parent == character then
				hide(accessory)
				for _, child in accessory:GetChildren() do
					hide(child)
				end
			end
		end
	end)
end

local lens, fovName, baseFov, fovScale
local extraFov = 0

local function updateFov(camera, character, dt)
	if lens == nil then
		for _, name in { "FieldOfView", "FovY" } do
			for _, target in { function() return camera.CameraLens end, function() return camera end } do
				local ok, object, value = pcall(function()
					local object = target()
					return object, object[name]
				end)
				if ok and type(value) == "number" and not lens then
					lens, fovName, baseFov = object, name, value
					fovScale = if value < 4 then math.pi / 180 else 1
				end
			end
		end
		if not lens then
			lens = false
			warn("Camera: no field of view property found, FOV effects are off")
		end
	end
	if not lens then
		return
	end

	local v = character.Velocity
	local speed = if v then Vector3.new(v.X, 0, v.Z).Magnitude else 0
	local P = Roles.get(if _G.IsKiller then "Killer" else "Survivor")
	local sprint = math.clamp((speed - P.WALK_SPEED) / (P.SPRINT_SPEED - P.WALK_SPEED), 0, 1)
	local target = sprint * Config.SPRINT_FOV + (if firstPerson then Config.FIRST_PERSON_FOV else 0)
	extraFov += (target - extraFov) * (1 - math.exp(-6 * dt))
	pcall(function()
		lens[fovName] = baseFov + (extraFov + (_G.HeartFov or 0) + ((_G.GameSettings and _G.GameSettings.FovOffset) or 0)) * fovScale
	end)
end

function Update(dt)
	if _G.MenuCamActive or _G.CutsceneActive then
		return
	end
	if Input.WasPressed(Config.CAMERA_KEY) then
		firstPerson = not firstPerson
	end

	local camera = World.Viewport.Camera
	local orbit = camera and camera.CameraOrbit
	local character = orbit and orbit.Subject
	if not character then
		return
	end

	original = original or {
		EyeHeight = orbit.EyeHeight,
		FadeEnabled = orbit.FadeEnabled,
		MaxDistance = orbit.MaxDistance,
	}

	local key = tostring(firstPerson) .. tostring(character)
	if applied ~= key then
		applied = key
		showAll()
		if not firstPerson then
			orbit.MaxDistance = math.max(original.MaxDistance, Config.TP_DISTANCE)
			orbit.MinDistance = 4
			orbit.Distance = Config.TP_DISTANCE
			orbit.SideOffset = Config.TP_SIDE_OFFSET
			orbit.EyeHeight = original.EyeHeight
			orbit.FadeEnabled = original.FadeEnabled
			orbit.PunchOffset = Vector3.Zero
		end
	end

	updateFov(camera, character, dt)

	local head = character:Find("Head")
	local move = if head then head.LocalPosition - HEAD_REST else Vector3.Zero
	local rate = if firstPerson then Config.FP_HEAD_SMOOTH else Config.TP_HEAD_SMOOTH
	smoothed = smoothed:Lerp(move, 1 - math.exp(-rate * dt))

	local v = character.Velocity or Vector3.Zero
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local grounded = math.abs(v.Y) < 2
	step += speed * dt * 0.55
	local ease = 1 - math.exp(-8 * dt)
	bob += ((if grounded then math.min(speed / Config.WALK_SPEED, 1.4) else 0) - bob) * ease
	tilt += (v:Dot(camera.Rotation.Right) / Config.WALK_SPEED - tilt) * ease
	if grounded and fallSpeed < -15 then
		dip = math.min(0.5, -fallSpeed / 100)
	end
	fallSpeed = v.Y
	dip *= math.exp(-6 * dt)

	local headMove = smoothed * Config.CAM_HEAD_SCALE
	local sway = math.sin(step) * bob * Config.CAM_SWAY
	local rise = (math.abs(math.cos(step)) - 0.5) * bob * Config.CAM_BOB - dip
	local roll = -math.rad(Config.FP_TILT) * math.clamp(tilt, -1.5, 1.5)
		- math.rad(Config.CAM_ROLL) * math.sin(step) * bob + (_G.HeartRoll or 0)

	if not firstPerson then
		orbit.Active = true
		orbit.MaxDistance = Config.TP_MAX_DISTANCE
		orbit.MinDistance = Config.TP_MIN_DISTANCE
		orbit.SideOffset = Config.TP_SIDE_OFFSET
		orbit.PunchOffset = Vector3.new(headMove.X + sway, rise, 0)
		orbit.EyeHeight = original.EyeHeight + (if Config.TP_HEAD_FOLLOW then headMove.Y else 0)
		_G.FirstPersonCharacter = nil
		orbit.Punch = Vector3.new(0, 0, roll)
		return
	end
	_G.FirstPersonCharacter = character
	_G.FirstPersonPitch = math.asin(math.clamp(camera.Rotation.Forward.Y, -1, 1))

	orbit.MinDistance = 0
	orbit.MaxDistance = 0.01
	orbit.Distance = 0
	orbit.SideOffset = 0
	orbit.EyeHeight = Config.FP_EYE_HEIGHT
	orbit.FadeEnabled = false
	hideHead(character)

	local forward = Config.FP_FORWARD - smoothed.Z
	local side = headMove.X + sway
	local up = headMove.Y + rise
	local sin = math.clamp(camera.Rotation.Forward.Y, -1, 1)
	local cos = math.sqrt(1 - sin * sin)
	orbit.PunchOffset = Vector3.new(side, up * cos - forward * sin, -forward * cos - up * sin)
	orbit.Punch = Vector3.new(0, 0, roll)
end
