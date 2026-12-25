local Config = require("../shared/Config")
local RoundNet = require("../shared/RoundNet")
local Engine = require("../shared/Engine")

local T = Config.TINT
local PARTS = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local DEFAULT_SIZE = {
	Torso = Vector3.new(2, 2, 1), Head = Vector3.new(1.2, 1.2, 1.2),
	["Left Arm"] = Vector3.new(1, 2, 1), ["Right Arm"] = Vector3.new(1, 2, 1),
	["Left Leg"] = Vector3.new(1, 2, 1), ["Right Leg"] = Vector3.new(1, 2, 1),
}
local SHELL_GROW = 1.045
local state = {}
local applied = {}
local warned = false

local function damageColor(level)
	local d = T.DAMAGE
	local function mix(i)
		return math.floor(d[i] + (d[i + 3] - d[i]) * level + 0.5)
	end
	return Color.fromHex(string.format("#%02X%02X%02X", mix(1), mix(2), mix(3)))
end

local function myName()
	local camera = World.Viewport.Camera
	local orbit = camera and camera.CameraOrbit
	return orbit and orbit.Subject and Engine.nameOf(orbit.Subject)
end
_G.MyDamage = 0
_G.DamageLevels = {}

Net.On(RoundNet.Tint, function(data)
	if data.Name == "" then
		return
	end
	if data.Name == myName() then
		if data.Kind == "Damage" then
			_G.MyDamage = data.Level
		elseif data.Kind == "Clear" then
			_G.MyDamage = 0
		end
	end
	if data.Kind == "Damage" then
		_G.DamageLevels[data.Name] = data.Level
	elseif data.Kind == "Clear" then
		_G.DamageLevels[data.Name] = nil
	end
	if data.Kind == "Clear" then
		state[data.Name] = nil
		return
	end
	local s = state[data.Name] or { damage = 0 }
	state[data.Name] = s
	if data.Kind == "Damage" then
		s.damage = data.Level
	else
		s.flash, s.left = data.Kind, T.FLASH_TIME
	end
end)

local function makeShell(color, size, transparency)
	local ok, box = pcall(World.Spawn, { Name = "TintLayer", Size = size, Anchored = true })
	if not ok or not box then
		return nil
	end
	pcall(function() box.Parent = World end)
	pcall(function() box.Color = color end)
	pcall(function() box.CanCollide = false end)
	pcall(function() box.Trigger = true end)
	pcall(function() box.ShadowOff = true end)
	pcall(function() box.Transparency = transparency end)
	return box
end

local function release(character)
	local entry = applied[character]
	if not entry then
		return
	end
	for _, box in entry.shells do
		pcall(function() box:Destroy() end)
	end
	applied[character] = nil
end

local function paint(character, key, color, transparency)
	local entry = applied[character]
	if not entry then
		entry = { key = "", shells = {} }
		for _, name in PARTS do
			local part = character:Find(name)
			if part then
				local size = DEFAULT_SIZE[name]
				pcall(function()
					local s = part.Size
					if s then
						size = s
					end
				end)
				local box = makeShell(color, size * SHELL_GROW, transparency)
				if box then
					entry.shells[part] = box
				end
			end
		end
		applied[character] = entry
	end
	if entry.key ~= key then
		entry.key = key
		for _, box in entry.shells do
			pcall(function() box.Color = color end)
			pcall(function() box.Transparency = transparency end)
		end
	end
	local hideShells = _G.FirstPersonCharacter == character
	for part, box in entry.shells do
		pcall(function()
			if hideShells then
				box.Visible = false
			else
				box.Visible = true
				box.Position = part.Position
				box.Rotation = part.Rotation
			end
		end)
	end
end

function Update(dt)
	local present = {}
	for _, character in World.Query(Component.Avatar) do
		local name = Engine.nameOf(character)
		local s = name and state[name]
		if s then
			present[character] = true
			if s.flash then
				s.left -= dt
				if s.left <= 0 then
					s.flash = nil
				end
			end
			if s.flash == "Block" then
				paint(character, "Block", Color.fromHex(T.BLOCK), 0.4)
			elseif s.flash == "Stun" then
				paint(character, "Stun", Color.fromHex(T.STUN), 0.35)
			elseif s.damage > 0 then
				local level = math.floor(s.damage * 20 + 0.5) / 20
				paint(character, "Damage" .. level, damageColor(level), 0.78 - 0.12 * level)
			else
				release(character)
			end
		end
	end
	for character in applied do
		if not present[character] then
			release(character)
		end
	end
end
