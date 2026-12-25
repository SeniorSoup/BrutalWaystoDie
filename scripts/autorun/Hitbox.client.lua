local Config = require("../shared/Config")
local Engine = require("../shared/Engine")
local Hitbox = require("../shared/Hitbox")

local ATTACKS = {
	KillerSlash = { box = Config.HITBOX.SLASH, from = Config.KILLER.SWING_START, to = Config.KILLER.SWING_END },
	Lunge = { box = Config.HITBOX.LUNGE, from = Config.KILLER.LUNGE.WINDUP or 0.18, to = (Config.KILLER.LUNGE.WINDUP or 0.18) + Config.KILLER.LUNGE.DURATION },
	Punch = { box = Config.HITBOX.PUNCH, from = Config.PUNCH.HIT_TIME, to = Config.PUNCH.HIT_TIME + 0.2 },
	Swing = { box = Config.HITBOX.SWING, from = Config.DAN.SWING.WINDUP, to = Config.DAN.SWING.WINDUP + Config.DAN.SWING.ACTIVE },
	Sword = { box = Config.HITBOX.PUNCH, from = Config.DAN.SWORD.WINDUP or 0.24, to = (Config.DAN.SWORD.WINDUP or 0.24) + 0.18 },
	Reach = { box = Config.HITBOX.LUNGE, from = Config.KILLER.LUNGE.WINDUP or 0.18, to = (Config.KILLER.LUNGE.WINDUP or 0.18) + Config.KILLER.LUNGE.DURATION },
	Boomerang = { box = Config.KILLER.BOOMERANG.HITBOX or Vector3.new(3.2, 3.2, 3.2), from = 999, to = 1000 },
}
local GREEN, RED = Color.fromHex("#30E060"), Color.fromHex("#FF2020")
local PARK = Vector3.new(0, -500, 0)
local boxes = {}
local warned = {}

local function try(what, fn)
	local ok, err = pcall(fn)
	if not ok and not warned[what] then
		warned[what] = true
		warn("Hitbox debug: '" .. what .. "' failed: " .. tostring(err))
	end
	return ok
end

local function spawn(color, size, transparency)
	local ok, box = pcall(World.Spawn, {
		Name = "DebugHitbox",
		Position = PARK,
		Rotation = Rotation.fromEuler(Vector3.new(0, 0, 0)),
		Size = size,
		Shape = "Box",
		Anchored = true,
		Collider = { Enabled = false },
		Color = color,
		Transparency = { Transparency = transparency },
		ShadowOff = true,
	})
	if not ok or not box then
		try("spawn", function() error(box) end)
		return nil
	end
	try("parent", function() box.Parent = World end)
	return box
end

local function place(box, position, rotation, size)
	if not box then
		return
	end
	try("visible", function() box.Visible = true end)
	if size then
		try("size", function() box.Size = size end)
	end
	try("position", function() box.Position = position end)
	try("rotation", function() box.Rotation = rotation end)
end

local function hide(box)
	if not box then
		return
	end
	try("visible", function() box.Visible = false end)
	try("position", function() box.Position = PARK end)
end

local function remove(entry)
	pcall(function() entry.body:Destroy() end)
	pcall(function() entry.attack:Destroy() end)
	pcall(function() entry.projectile:Destroy() end)
end

function Update(dt)
	_G.GameSettings = _G.GameSettings or { FovOffset = 0, Blood = true, Hitboxes = false }
	if _G.GameSettings.FovOffset == nil then _G.GameSettings.FovOffset = 0 end
	if _G.GameSettings.Blood == nil then _G.GameSettings.Blood = true end
	if _G.GameSettings.Hitboxes == nil then _G.GameSettings.Hitboxes = false end
	if Input.WasPressed("H") then
		_G.GameSettings.Hitboxes = not _G.GameSettings.Hitboxes
	end
	local on = _G.GameSettings ~= nil and _G.GameSettings.Hitboxes == true
	local seen = {}
	if on then
		for _, character in World.Query(Component.Avatar) do
			local position = Engine.position(character)
			if not position then
				continue
			end
			local entry = boxes[character]
			if not entry then
				entry = {
					body = spawn(GREEN, Config.HITBOX.BODY, 0.6),
					attack = spawn(RED, Config.HITBOX.SLASH, 0.5),
					projectile = spawn(RED, Config.KILLER.BOOMERANG.HITBOX or Vector3.new(3.2, 3.2, 3.2), 0.48),
					time = 0,
				}
				boxes[character] = entry
			end
			seen[character] = true

			local yaw = Engine.yaw(character)
			local rotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0))
			place(entry.body, position, rotation, Config.HITBOX.BODY)

			local act = _G.Combat and _G.Combat[Engine.nameOf(character) or ""]
			local anim = act and act.anim
			if anim ~= entry.act then
				entry.act, entry.time = anim, 0
			end
			entry.time += dt
			local attack = anim and ATTACKS[anim]
			local live = attack ~= nil and anim ~= "Boomerang" and entry.time >= attack.from - 0.04 and entry.time <= attack.to + 0.08
			if live then
				local attackOrigin = if anim == "KillerSlash" and act and act.origin then act.origin else position
				local attackYaw = if anim == "KillerSlash" and act and act.yaw then act.yaw else yaw
				local attackRotation = Rotation.fromEuler(Vector3.new(0, math.deg(attackYaw), 0))
				place(entry.attack, attackOrigin + Hitbox.forward(attackYaw) * (attack.box.Z / 2), attackRotation, attack.box)
			else
				hide(entry.attack)
			end
			local isKiller = _G.RoundState and Engine.nameOf(character) == _G.RoundState.KillerName
			local projectile = nil
			if isKiller then
				try("projectile lookup", function() projectile = World.FindDescendant("JeffBoomerang") end)
			end
			local projectilePosition = nil
			if projectile then
				try("projectile position", function() projectilePosition = projectile.Position end)
			end
			if projectilePosition then
				local projectileRotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0))
				place(entry.projectile, projectilePosition, projectileRotation, Config.KILLER.BOOMERANG.HITBOX or Vector3.new(3.2, 3.2, 3.2))
			else
				hide(entry.projectile)
			end
		end
	end
	for character, entry in boxes do
		if not seen[character] then
			if on then
				remove(entry)
				boxes[character] = nil
			else
				hide(entry.body)
				hide(entry.attack)
				hide(entry.projectile)
			end
		end
	end
end
