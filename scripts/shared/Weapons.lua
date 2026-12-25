local Weapons = {}
Weapons.FOLDER_NAMES = { "Weapons", "weapons", "WEAPONS", "Weapon" }

local templates = {}
local held = {}
local warned = {}

local function warnOnce(key, text)
	if not warned[key] then
		warned[key] = true
		warn("[Weapons] " .. text)
	end
end

local function alive(entity)
	if not entity then
		return false
	end
	local ok, result = pcall(function()
		return entity:IsAlive()
	end)
	return ok and result
end

local function findFolder()
	for _, name in Weapons.FOLDER_NAMES do
		local ok, folder = pcall(function()
			return World.FindDescendant(name)
		end)
		if ok and folder then
			return folder
		end
	end
	return nil
end

function Weapons.template(name: string)
	local cached = templates[name]
	if alive(cached) then
		return cached
	end
	templates[name] = nil

	local folder = findFolder()
	if not folder then
		warnOnce("folder", "no 'Weapons' folder/model found in the world")
		return nil
	end
	local found = nil
	pcall(function()
		found = folder:Find(name)
	end)
	if not found then
		local wanted = string.lower(name)
		for _, child in folder:Descendants() do
			local ok, childName = pcall(function()
				return child.Name
			end)
			if ok and type(childName) == "string" and string.find(string.lower(childName), wanted, 1, true) then
				found = child
				break
			end
		end
	end
	if not found then
		warnOnce(name, "no model called '" .. name .. "' inside the Weapons folder")
		return nil
	end
	templates[name] = found
	return found
end


function Weapons.hold(character, name: string)
	local mine = held[character]
	if not mine then
		mine = {}
		held[character] = mine
	end
	if alive(mine[name]) then
		return mine[name]
	end
	local template = Weapons.template(name)
	if not template then
		return nil
	end
	local ok, copy = pcall(function()
		return template:Clone({ Parent = character })
	end)
	if not ok or not copy then
		warnOnce("clone" .. name, "could not clone the " .. name .. " model onto the character")
		return nil
	end
	pcall(function()
		copy:Set({ Anchored = true, Collider = { Enabled = false } })
	end)
	mine[name] = copy
	return copy
end

function Weapons.place(character, name: string, p: Vector3, rotation)
	local weapon = Weapons.hold(character, name)
	if not weapon then
		return
	end
	if p.X ~= p.X or p.Magnitude > 20 then
		return
	end
	pcall(function()
		weapon.LocalPosition = p
		weapon.LocalRotation = rotation
	end)
end

function Weapons.hide(character, name: string)
	local mine = held[character]
	local weapon = mine and mine[name]
	if weapon then
		pcall(function()
			weapon:Destroy()
		end)
		mine[name] = nil
	end
end

function Weapons.release(character)
	local mine = held[character]
	if mine then
		for _, weapon in mine do
			pcall(function()
				weapon:Destroy()
			end)
		end
	end
	held[character] = nil
end


function Weapons.spawnProjectile(name: string, position: Vector3, yaw: number, fallbackSize: Vector3?)
	local rotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0))
	local template = Weapons.template(name)
	if template then
		local ok, copy = pcall(function()
			return template:Clone({ Position = position, Rotation = rotation })
		end)
		if ok and copy then
			pcall(function()
				copy:Set({ Anchored = true, Collider = { Enabled = false } })
			end)
			return copy
		end
	end
	local ok, part = pcall(World.Spawn, { Name = "Thrown" .. name, Size = fallbackSize or Vector3.new(0.3, 0.3, 1.6),
		Position = position, Rotation = rotation, Anchored = true, Collider = { Enabled = false },
		Color = Color.fromHex("#BFC4C9") })
	return if ok then part else nil
end

return Weapons
