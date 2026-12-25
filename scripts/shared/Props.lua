local ClipPlayer = require("./ClipPlayer")
local Weapons = require("./Weapons")

local Props = {}

local ANCHORED = false

local function piece(size, offset, color, shape)
	return { size = size, offset = offset, color = color, shape = shape }
end

local DEFS = {
	Swing = {
		model = "Sword",
		track = require("./animations/actions/SwingSword"),
		pieces = {
			piece(Vector3.new(0.3, 0.4, 0.2), Vector3.new(0, 0, -1.95), "#8A6D3B"),
			piece(Vector3.new(0.22, 0.3, 0.8), Vector3.new(0, 0, -1.45), "#4A2E1B"),
			piece(Vector3.new(0.3, 1.2, 0.2), Vector3.new(0, 0, -0.95), "#8A6D3B"),
			piece(Vector3.new(0.14, 0.5, 2.7), Vector3.new(0, 0, 0.5), "#C9CED6"),
			piece(Vector3.new(0.14, 0.25, 0.2), Vector3.new(0, 0, 1.95), "#C9CED6"),
		},
	},
	Drink = {
		model = "Cola",
		track = require("./animations/actions/DrinkCan"),
		pieces = { piece(Vector3.new(0.78, 1.2, 0.78), Vector3.new(0, 0, 0), "#C8202A", "Cylinder") },
	},
}

local held = {}

function Props.remove(character)
	local current = held[character]
	if not current then
		return
	end
	for _, part in current.parts do
		pcall(function() part:Destroy() end)
	end
	Weapons.hide(character, DEFS[current.name].model)
	held[character] = nil
end

local function create(character, name)
	local current = { name = name, parts = {}, custom = Weapons.template(DEFS[name].model) ~= nil }
	if not current.custom then
		for index, def in DEFS[name].pieces do
			local ok, part = pcall(World.Spawn, { Name = "Prop" .. name .. index, Parent = character, Size = def.size,
				Shape = def.shape, Color = Color.fromHex(def.color), Anchored = ANCHORED, Collider = { Enabled = false } })
			if ok and part then
				current.parts[index] = part
			else
				warn("[Props] could not spawn " .. name .. ": " .. tostring(part))
			end
		end
	end
	held[character] = current
	return current
end

function Props.update(character, action, time, torso)
	local def = action and DEFS[action]
	if not def or time > def.track.length then
		Props.remove(character)
		return
	end
	local current = held[character]
	if current and current.name ~= action then
		Props.remove(character)
		current = nil
	end
	current = current or create(character, action)

	local frames = def.track.frames
	local f = frames[math.floor(math.clamp(time / def.track.length, 0, 1) * (#frames - 1) + 0.5) + 1]
	local p = torso.p + ClipPlayer.rotate(torso.q, Vector3.new(f[1], f[2], f[3]))
	local q = ClipPlayer.qmul(torso.q, { f[4], f[5], f[6], f[7] })
	local rotation = ClipPlayer.euler(q)

	if current.custom then
		Weapons.place(character, def.model, p, rotation)
		return
	end
	for index, part in current.parts do
		pcall(function()
			part.LocalPosition = p + ClipPlayer.rotate(q, def.pieces[index].offset)
			part.LocalRotation = rotation
		end)
	end
end

return Props
