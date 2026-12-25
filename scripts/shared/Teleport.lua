local Config = require("./Config")

local Teleport = {}
local warned = {}
local S = Config.SPAWNS
local HEIGHT_OFFSET = 3
local activeMapSpawn = nil
local activeKillerSpawn = nil
local lastMapMarker = nil
local find

function Teleport.selectMap()
	local available = {}
	for index, name in Config.MAPS.SPAWN_MARKERS do
		local part = find(name, true)
		if part then table.insert(available, { index = index, name = name, part = part }) end
	end
	if #available == 0 then
		activeMapSpawn = find(S.MAP, true) or find(S.MAP_OLD, true)
		activeKillerSpawn = find(S.KILLER, true)
		return activeMapSpawn ~= nil
	end
	local pool = {}
	for _, candidate in available do if candidate.name ~= lastMapMarker or #available == 1 then table.insert(pool, candidate) end end
	local chosen = pool[math.random(1, #pool)]
	lastMapMarker = chosen.name
	Teleport.chosenIndex = chosen.index
	activeMapSpawn = chosen.part
	local killerName = Config.MAPS.KILLER_MARKERS[chosen.index] or S.KILLER
	activeKillerSpawn = find(killerName, true) or find(S.KILLER, true)
	return true
end

find = function(name, silent)
	if not name or name == "" then return nil end
	local ok, entity = pcall(function()
		return World.FindDescendant(name)
	end)
	if ok and entity then return entity end
	if not silent and not warned[name] then
		warned[name] = true
		warn("Teleport: missing named Part '" .. name .. "'. Create it in the world.")
	end
	return nil
end
Teleport.find = find

local function positionOf(part)
	if not part then return nil end
	local ok, position = pcall(function() return part.Position end)
	if ok then return position end
	return nil
end

local function putAt(character, part, label)
	if not character then return false end
	local position = positionOf(part)
	if not position then
		if label and not warned[label .. "_position"] then
			warned[label .. "_position"] = true
			warn("Teleport: '" .. label .. "' exists but has no readable Position")
		end
		return false
	end
	local ok = pcall(function()
		character.Position = position + Vector3.new(0, HEIGHT_OFFSET, 0)
	end)
	return ok
end

local function firstPart(primaryName, fallbackName)
	return find(primaryName, true) or find(fallbackName, true)
end

function Teleport.toLobby(character)
	local part = firstPart(S.LOBBY, S.LOBBY_OLD)
	if not part then
		find(S.LOBBY, false)
		return false
	end
	return putAt(character, part, S.LOBBY)
end

Teleport.toMenu = Teleport.toLobby

function Teleport.toMap(character, index)
	index = index or 1
	if not activeMapSpawn then Teleport.selectMap() end
	if index <= 0 then
		local killerPart = activeKillerSpawn or find(S.KILLER, true)
		if killerPart then
			if index == 0 then return putAt(character, killerPart, killerPart.Name or S.KILLER) end
			local origin = positionOf(killerPart)
			if origin then
				local angle = -index * 2.1
				local ok = pcall(function()
					character.Position = origin + Vector3.new(math.cos(angle) * 6, HEIGHT_OFFSET, math.sin(angle) * 6)
				end)
				return ok
			end
		end
		find(S.KILLER, false)
		if index < 0 then index = 1 end
	end

	local mapPart = activeMapSpawn or firstPart(S.MAP, S.MAP_OLD)
	if not mapPart then
		find(S.MAP, false)
		return false
	end
	local origin = positionOf(mapPart)
	if not origin then return false end
	local angle = index * 2.4
	local radius = if index == 0 then 0 else 4 + (index % 3) * 2
	local destination = origin + Vector3.new(math.cos(angle) * radius, HEIGHT_OFFSET, math.sin(angle) * radius)
	local ok = pcall(function() character.Position = destination end)
	return ok
end

function Teleport.killerSpawnPosition()
	return positionOf(activeKillerSpawn or find(S.KILLER, true))
end

function Teleport.mapCenter()
	local mapPosition = positionOf(activeMapSpawn or firstPart(S.MAP, S.MAP_OLD))
	local killerPosition = positionOf(activeKillerSpawn or find(S.KILLER, true))
	if mapPosition and killerPosition then return (mapPosition + killerPosition) * 0.5 end
	return mapPosition or killerPosition
end

return Teleport
