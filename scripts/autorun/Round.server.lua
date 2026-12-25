local RoundNet = require("../shared/RoundNet")

do
	local loaded = false
	for _, path in { "@core/stdlib/health", "@luduvo/stdlib/health", "@std/health", "@luduvo/health", "@core/health", "@stdlib:health" } do
		local ok = pcall(require, path)
		if ok then
			print("[Round] Health declared via " .. path)
			loaded = true
			break
		end
	end
	if not loaded then
		warn("[Round] Could not declare Health: copy the require line from core://scripts/OverheadHealth.client.luau")
	end
end

local Config = require("../shared/Config")
local Engine = require("../shared/Engine")
local Teleport = require("../shared/Teleport")
local Hitbox = require("../shared/Hitbox")
local Weapons = require("../shared/Weapons")

local R = Config.ROUND
local K = Config.KILLER
local D = Config.DAMAGE

_G.AsymRoles = {}
_G.BlockLocked = {}
_G.SpeedOffset = {}
_G.SpeedOffsetUntil = {}

local known = {}
local roster = {}

local phase = "Waiting"
local timer = 0
local killTimer = 0
local kills = 0
local total = 0
local winner = ""
local killerPlayer = nil
local lastKiller = nil
local killerName = ""
local now = 0
local objectiveProgress = { 0, 0, 0 }
local objectiveHold = {}
local exitOpenAt = nil
local exitOpen = false
local escapedCount = 0
local traps = {}
local profileStore = Store.Open("BWD_PlayerProfiles")
local profiles = {}
local lastKey = ""
local countdown = 0
local dirty = true

local function count(set)
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function setPhase(name, seconds)
	phase = name
	timer = seconds or 0
	dirty = true
end

local function aliveSurvivors()
	local n = 0
	for _, entry in roster do
		if entry.role == "Survivor" and not entry.dead and not entry.escaped then
			n += 1
		end
	end
	return n
end


local function send(player)
	local entry = roster[player]
	local role = "None"
	if phase == "Playing" or phase == "Ended" or phase == "Countdown" then
		if not entry then
			role = "Spectator"
		elseif entry.dead then
			role = "Dead"
		elseif entry.escaped then
			role = "Escaped"
		else
			role = entry.role
		end
	end

	local seconds = 0
	if phase == "Playing" then
		seconds = math.max(0, math.ceil(killTimer))
	elseif phase == "Countdown" then
		seconds = math.max(0, math.ceil(countdown))
	elseif phase == "Intermission" or phase == "Ended" then
		seconds = math.max(0, math.ceil(timer))
	end

	pcall(function()
		Net.SendTo(player, RoundNet.State, {
			Phase = phase,
			Timer = seconds,
			Survivors = if phase == "Playing" or phase == "Ended" or phase == "Countdown" then aliveSurvivors() else 0,
			Total = total,
			Kills = kills,
			Role = role,
			KillerName = killerName,
			MaxHealth = if entry then math.floor(entry.maxHealth or 0) else 0,
			Winner = winner,
			Objective1 = objectiveProgress[1], Objective2 = objectiveProgress[2], Objective3 = objectiveProgress[3],
			ExitOpen = exitOpen, Escaped = escapedCount,
			Rage = if entry and entry.role == "Killer" then (entry.rage or 0) else 0,
		})
	end)
end

local function broadcast()
	local seconds = if phase == "Playing" then math.ceil(killTimer) else math.ceil(timer)
	local key = table.concat({ phase, seconds, aliveSurvivors(), kills, winner, killerName, count(known) }, "|")
	if key == lastKey and not dirty then
		return
	end
	lastKey = key
	dirty = false

	for player in known do
		send(player)
	end
	for player in roster do
		if not known[player] then
			send(player)
		end
	end
end

local function profileKey(player)
	local ok, id = pcall(function() return player.UserId end)
	return "player_" .. tostring(if ok and id then id else player.Name)
end

local function defaultProfile()
	return { Souls = 0, OwnedDan = { Default = true }, OwnedJeff = { Default = true }, EquippedDan = "Default", EquippedJeff = "Default", SurvivorWins = 0, KillerWins = 0, KillerChance = 0, AFK = false, KindMode = false }
end

local function loadProfile(player)
	if profiles[player] then return profiles[player] end
	local data = nil
	pcall(function() data = profileStore:Get(profileKey(player)) end)
	if type(data) ~= "table" then data = defaultProfile() end
	data.Souls = math.max(0, tonumber(data.Souls) or 0)
	if type(data.OwnedDan) ~= "table" then data.OwnedDan = { Default = true } end
	if type(data.OwnedJeff) ~= "table" then data.OwnedJeff = { Default = true } end
	data.SurvivorWins = tonumber(data.SurvivorWins) or 0
	data.KillerWins = tonumber(data.KillerWins) or 0
	data.KillerChance = tonumber(data.KillerChance) or 0
	data.AFK = data.AFK == true
	data.KindMode = data.KindMode == true
	data.EquippedDan = data.EquippedDan or "Default"
	data.EquippedJeff = data.EquippedJeff or "Default"
	data.OwnedDan.Default, data.OwnedJeff.Default = true, true
	profiles[player] = data
	return data
end

local function saveProfile(player)
	local data = profiles[player]
	if data then pcall(function() profileStore:Set(profileKey(player), data) end) end
end

local function sendProfile(player)
	local data = loadProfile(player)
	local function keys(t)
		local out = {}
		for key, value in t do if value then table.insert(out, key) end end
		table.sort(out)
		return table.concat(out, ",")
	end
	pcall(function() Net.SendTo(player, RoundNet.Stats, { Points = data.Souls, SurvivorWins = data.SurvivorWins, KillerWins = data.KillerWins, KillerChance = data.KillerChance, AFK = data.AFK, KindMode = data.KindMode, Skins = keys(data.OwnedJeff) }) end)
	pcall(function() Net.SendTo(player, RoundNet.Profile, { Souls = data.Souls, OwnedDan = keys(data.OwnedDan), OwnedJeff = keys(data.OwnedJeff), EquippedDan = data.EquippedDan, EquippedJeff = data.EquippedJeff }) end)
end

local function awardSouls(player, amount)
	local data = loadProfile(player)
	data.Souls += math.max(0, math.floor(amount))
	saveProfile(player)
	sendProfile(player)
end

local FIELDS = { "BodyHead", "BodyTorso", "BodyLeftArm", "BodyRightArm", "BodyLeftLeg", "BodyRightLeg", "Face", "Shirt", "Pants",
	"HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }
local PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local function readAppearance(entity)
	local ok, result = pcall(function()
		local look = entity.CharacterAppearance
		if not look then return nil end
		local copy = {}
		for _, field in FIELDS do copy[field] = look[field] end
		return copy
	end)
	return if ok then result else nil
end

local function writeAppearance(character, look)
	local ok, err = pcall(function() character.CharacterAppearance = look end)
	if not ok then warn("Morph: could not set appearance: " .. tostring(err)) end
end

local function blankAppearance()
	local look = { Face = "", Shirt = "", Pants = "" }
	for _, field in FIELDS do
		if field:sub(1, 4) == "Body" then look[field] = "" end
		if field:sub(-5) == "Color" then look[field] = Color.fromHex("#A3A2A5") end
	end
	return look
end

local function accessories(root, out)
	out = out or {}
	for _, child in root:Children() do
		if child:Has(Component.Attachment) or child:Has(Component.Worn) then
			table.insert(out, child)
		else
			accessories(child, out)
		end
	end
	return out
end

local function findModel(names)
	local ok, folder = pcall(function() return World.FindDescendant("chrs") end)
	if not ok or not folder then return nil end
	local group = folder:Find("lbd")
	for _, name in names do
		local model = folder:Find("lbd" .. name) or (group and group:Find(name))
		if model then return model end
	end
	return nil
end

local function removeMorphParts(entry)
	for _, part in entry.morphParts or {} do pcall(function() part:Destroy() end) end
	entry.morphParts = {}
end

local function applySkin(entry)
	local character = entry.character
	local data = entry.player and loadProfile(entry.player)
	local id = if entry.role == "Killer" then "Jeff" else "Dan"
	local skin = data and (if entry.role == "Killer" then data.EquippedJeff else data.EquippedDan) or "Default"

	if not entry.morphed then
		entry.morphed = true
		entry.originalLook = readAppearance(character)
		entry.originalColors, entry.hidden = {}, {}
		for _, name in PARTS do
			local part = character:Find(name)
			if part then pcall(function() entry.originalColors[name] = part.Color end) end
		end
		for _, accessory in accessories(character) do
			local pieces = accessory:Descendants()
			table.insert(pieces, accessory)
			for _, piece in pieces do
				pcall(function()
					local transparency = piece.Transparency
					if transparency ~= nil then
						entry.hidden[piece] = transparency
						piece.Transparency = 1
					end
				end)
			end
		end
	end

	removeMorphParts(entry)
	writeAppearance(character, blankAppearance())

	local names = if skin ~= "Default" then { skin, id } else { id }
	local model = findModel(names)
	if not model then
		warn("Morph: no model named lbd" .. table.concat(names, " or lbd") .. " in World > chrs")
		return
	end

	local source = model
	if not readAppearance(source) then
		for _, child in model:Descendants() do
			if readAppearance(child) then source = child; break end
		end
	end
	local look = readAppearance(source)
	if look then
		writeAppearance(character, look)
	else
		for _, name in PARTS do
			local from, to = model:FindDescendant(name), character:Find(name)
			if from and to then pcall(function() to.Color = from.Color end) end
		end
	end

	for _, accessory in accessories(source) do
		local ok, copy = pcall(function() return accessory:Clone({ Parent = character }) end)
		if ok and copy then
			table.insert(entry.morphParts, copy)
			local pieces = copy:Descendants()
			table.insert(pieces, copy)
			for _, piece in pieces do
				pcall(function() piece.Anchored = false end)
			end
		else
			warn("Morph: could not copy accessory: " .. tostring(copy))
		end
	end
end

local function restoreSkin(entry)
	if not entry.morphed then return end
	removeMorphParts(entry)
	if entry.originalLook then writeAppearance(entry.character, entry.originalLook) end
	for name, color in entry.originalColors do
		pcall(function()
			if not entry.originalLook then entry.character:Find(name).Color = color end
		end)
	end
	for piece, transparency in entry.hidden do pcall(function() piece.Transparency = transparency end) end
	entry.morphed = false
end

Net.On(RoundNet.ShopAction, function(player, data)
	local profile = loadProfile(player)
	local characterId, skinId = data.Character, data.Skin
	local catalog = { Dan = { CoolDan = 400 }, Jeff = { Noir = 400, Canvas = 1000 } }
	local owned = if characterId == "Dan" then profile.OwnedDan elseif characterId == "Jeff" then profile.OwnedJeff else nil
	local price = catalog[characterId] and catalog[characterId][skinId]
	if not owned then return end
	if data.Action == "Buy" then
		if not price or owned[skinId] or profile.Souls < price then sendProfile(player); return end
		profile.Souls -= price
		owned[skinId] = true
	elseif data.Action == "Equip" then
		if not owned[skinId] then return end
		if characterId == "Dan" then profile.EquippedDan = skinId else profile.EquippedJeff = skinId end
	else return end
	saveProfile(player)
	sendProfile(player)
	local entry = roster[player]
	if entry and not entry.dead and not entry.escaped and ((characterId == "Jeff" and entry.role == "Killer") or (characterId == "Dan" and entry.role == "Survivor")) then
		applySkin(entry)
	end
end)


local Gamemodes = require("../shared/Gamemodes")
local MapData = require("../shared/Maps")
local AbilityConfig = require("../shared/AbilityConfig")
local KillerData = require("../shared/Killers")

local tint
local useSurvivorAbility

local gamemode, gamemodeRound, gamemodeAnnouncing = "Default", 0, false
local lmsActive, lmsDone, roundStart = false, false, 0
local scary, scaryAt = nil, nil
local SCARY_SPEED, SCARY_DELAY = 13, 30
local mapName, mapIndex = "", 0
local statusText, lastStatusSent = "", nil
local PICK_SECONDS = 15
local beginUntil = 0
local DEATH_TIME_BONUS, DOUBLE_TROUBLE_BONUS, LMS_TIME = 30, 20, 75

local function toMS(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function killerEntries()
	local list = {}
	for _, entry in roster do
		if entry.role == "Killer" and not entry.dead then table.insert(list, entry) end
	end
	return list
end

local function nearestKiller(entry)
	local mine = Engine.position(entry.character)
	local best, bestDistance = nil, math.huge
	for _, killer in killerEntries() do
		local there = Engine.position(killer.character)
		local distance = if mine and there then (mine - there).Magnitude else math.huge
		if not best or distance < bestDistance then best, bestDistance = killer, distance end
	end
	return best
end

local function isTargetOf(killer, entry)
	if entry == killer or entry.dead then return false end
	return entry.role == "Survivor" or gamemode == "Dienation"
end

local function pushStatus(text)
	if text == lastStatusSent then
		return
	end
	lastStatusSent = text
	statusText = text
	pcall(function()
		Net.SendAll(RoundNet.Status, { Text = text, Gamemode = gamemode, Lms = lmsActive, Map = mapName, MapIndex = mapIndex })
	end)
end

local function message(player, text, colorHex)
	pcall(function()
		Net.SendTo(player, RoundNet.Message, { Text = text, Color = colorHex or "#FFFFFF" })
	end)
end

local function messageAll(text, colorHex)
	pcall(function()
		Net.SendAll(RoundNet.Message, { Text = text, Color = colorHex or "#FFFFFF" })
	end)
end

local function awardPoints(player, amount, text, entry)
	if not player or amount <= 0 then
		return
	end
	awardSouls(player, amount)
	entry = entry or roster[player]
	if entry then
		entry.points = (entry.points or 0) + amount
	end
	if text then
		pcall(function()
			Net.SendTo(player, RoundNet.Points, { Amount = amount, Text = text })
		end)
	end
end

local function queuedPlayers()
	local list = {}
	for player, character in known do
		if Engine.isAlive(character) and not loadProfile(player).AFK then
			table.insert(list, player)
		end
	end
	return list, true
end

local function sendTeam()
	local names, health, alive, killers = {}, {}, {}, {}
	for player, entry in roster do
		local name = Engine.nameOf(entry.character) or "?"
		if entry.role == "Killer" then
			table.insert(killers, name)
		else
			table.insert(names, name)
			table.insert(health, tostring(math.floor(entry.health or 0)))
			table.insert(alive, if entry.dead then "0" else "1")
		end
	end
	pcall(function()
		Net.SendAll(RoundNet.Team, { Names = table.concat(names, ","), Health = table.concat(health, ","), Alive = table.concat(alive, ","), Killer = table.concat(killers, " & ") })
	end)
end

local function clearRound()
	for _, entry in roster do
		tint(entry.character, "Clear")
		restoreSkin(entry)
		if entry.cloakParts then
			for part, transparency in entry.cloakParts do pcall(function() part.Transparency = transparency end) end
		end
	end
	for _, trap in traps do pcall(function() trap.part:Destroy() end) end
	table.clear(traps)
	table.clear(objectiveHold)
	objectiveProgress = { 0, 0, 0 }
	exitOpenAt, exitOpen, escapedCount = nil, false, 0
	table.clear(_G.AsymRoles)
	_G.SpeedBoosted = {}; _G.Fatigued = {}; _G.StaminaBoosted = {}
	table.clear(_G.BlockLocked); table.clear(_G.SpeedOffset); table.clear(_G.SpeedOffsetUntil)
	if _G.Stunned then table.clear(_G.Stunned) end
	if _G.Slowed then table.clear(_G.Slowed) end
	roster = {}
	killerPlayer = nil
	killerName = ""
	kills = 0
	total = 0
	winner = ""
	lmsActive, lmsDone = false, false
	if scary then pcall(function() scary.part:Destroy() end) end
	scary, scaryAt = nil, nil
end

local function survivorPool()
	local pool = {}
	for name, config in AbilityConfig do
		if type(config) == "table" and config.IsSurvivorAbility and not (config.OneBounceDisabled and gamemode == "One Bounce") then
			table.insert(pool, name)
		end
	end
	table.sort(pool)
	return pool
end

local function randomDeck()
	local pool = survivorPool()
	for i = #pool, 2, -1 do
		local j = math.random(i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	return { pool[1], pool[2] }
end

local function setLoadout(entry, a, b)
	entry.loadout = { [a] = true }
	if b then entry.loadout[b] = true end
	entry.deckPicked = true
	pcall(function()
		Net.SendTo(entry.player, RoundNet.Loadout, { Role = "Survivor", A1 = a or "", A2 = b or "" })
	end)
end

local function offerAbilities(entry)
	setLoadout(entry, "Drink", "Swing")
end

Net.On(RoundNet.Pick, function(player, data)
	local entry = roster[player]
	if not entry or entry.role ~= "Survivor" or entry.deckPicked or not entry.decks then return end
	local deck = entry.decks[math.clamp(math.floor(tonumber(data.Deck) or 1), 1, 3)]
	setLoadout(entry, deck[1], deck[2])
end)

Net.On(RoundNet.Setting, function(player, data)
	local profile = loadProfile(player)
	if data.Name == "AFK" then profile.AFK = data.Value == true
	elseif data.Name == "KindMode" then profile.KindMode = data.Value == true
	else return end
	saveProfile(player)
	sendProfile(player)
end)

local function addTime(seconds)
	if gamemode == "One Bounce" or gamemode == "Dienation" then return end
	killTimer += seconds
end

local function onSurvivorDeath(entry)
	entry.counted = true
	addTime(if gamemode == "Double Trouble" then DOUBLE_TROUBLE_BONUS else DEATH_TIME_BONUS)
	pcall(function() Net.SendTo(entry.player, RoundNet.Death, { ByKiller = true }) end)
	for player, other in roster do
		if other.role == "Survivor" and not other.dead then
			pcall(function() Net.SendTo(player, RoundNet.TeamDeath) end)
		end
	end
	entry.diedAt = now
	dirty = true
end

local function startLMS()
	lmsActive = true
	messageAll("LAST MAN STANDING", "#FF4043")
	lastStatusSent = nil
	dirty = true
end

local function pickGamemode()
	local enabled = {}
	for _, name in Gamemodes.Reel do
		if Gamemodes.Enabled[name] then table.insert(enabled, name) end
	end
	if #enabled == 0 then
		gamemodeRound = 0
		return false
	end
	gamemode = enabled[math.random(1, #enabled)]
	gamemodeRound = 0
	pcall(function() Net.SendAll(RoundNet.Gamemode, { Name = gamemode }) end)
	return true
end

local function pickKiller(eligible)
	local best, bestChance = nil, -math.huge
	local function consider(allowKind)
		for _, player in eligible do
			local profile = loadProfile(player)
			if (allowKind or not profile.KindMode) and (profile.KillerChance or 0) > bestChance then
				if not (R.AVOID_REPEAT_KILLER and player == lastKiller and #eligible > 1 and (profile.KillerChance or 0) <= 0) then
					best, bestChance = player, profile.KillerChance or 0
				end
			end
		end
	end
	consider(false)
	if not best then consider(true) end
	return best or eligible[math.random(1, #eligible)]
end

local function startRound()
	local eligible = queuedPlayers()
	if #eligible < R.MIN_PLAYERS then
		setPhase("Waiting")
		return
	end
	clearRound()

	local pool = table.clone(eligible)
	local function take(player)
		table.remove(pool, table.find(pool, player))
	end
	local killerList = {}
	local count = #eligible
	if gamemode == "Dienation" and count >= 2 then
		killerList = table.clone(eligible)
	elseif gamemode == "One Bounce" and count >= 3 then
		take(eligible[math.random(1, count)])
		killerList = table.clone(pool)
	elseif gamemode == "Double Trouble" and count >= 3 then
		local first = pickKiller(pool)
		take(first)
		local second = pickKiller(pool)
		killerList = { first, second }
	else
		if gamemode == "Double Trouble" or gamemode == "One Bounce" or gamemode == "Dienation" then
			messageAll("Not enough players for " .. gamemode .. ", playing a normal round.", "#FF4043")
			gamemode = "Default"
		end
		killerList = { pickKiller(eligible) }
	end
	local isKiller = {}
	for _, player in killerList do
		isKiller[player] = true
		if gamemode ~= "One Bounce" and gamemode ~= "Dienation" then loadProfile(player).KillerChance = 0 end
	end
	killerPlayer = killerList[1]
	lastKiller = killerPlayer

	for _, player in eligible do
		local character = known[player]
		local role = if isKiller[player] then "Killer" else "Survivor"
		local base = if role == "Killer" then K.MAX_HEALTH else D.MAX_HEALTH
		if gamemode == "Dienation" then base = 500 end
		if gamemode == "One Bounce" and role == "Survivor" then base = D.MAX_HEALTH + 50 * #killerList end
		local entry = { player = player, role = role, character = character, dead = false, escaped = false, hits = 0, health = base, maxHealth = base, nextAttack = 0, lungeReady = 0, gumCharges = 0, gumRecharge = {}, rage = 0, bleedUntil = 0, bleedNext = 0, cd = {}, loadout = {}, points = 0, damage = 0, kills = 0 }
		roster[player] = entry
		_G.AsymRoles[character] = role
		applySkin(entry)
		if role == "Survivor" then total += 1 end
	end

	local names = {}
	for _, player in killerList do table.insert(names, Engine.nameOf(known[player]) or "?") end
	killerName = if gamemode == "Dienation" then "EVERYONE" else table.concat(names, " & ")
	killTimer = R.KILL_TIMER
	if gamemode == "One Bounce" then killTimer = LMS_TIME end

	Teleport.selectMap()
	mapIndex = Teleport.chosenIndex or 1
	mapName = (MapData[mapIndex] or MapData[1]).Name
	pushStatus("> Chosen Map: " .. mapName)

	local killerSlot, survivorSlot = 0, 0
	for _, entry in roster do
		if gamemode == "Dienation" then
			survivorSlot += 1
			Teleport.toMap(entry.character, survivorSlot)
		elseif entry.role == "Killer" then
			Teleport.toMap(entry.character, -killerSlot)
			killerSlot += 1
		else
			survivorSlot += 1
			Teleport.toMap(entry.character, survivorSlot)
		end
		_G.Stunned[entry.character] = true
	end
	countdown = 5.99
	setPhase("Countdown", 0)
	pushStatus("> Chosen Map: " .. mapName)
end

local function beginPlaying()
	for _, entry in roster do
		_G.Stunned[entry.character] = nil
		if entry.role == "Survivor" then offerAbilities(entry) end
	end
	roundStart = now
	if gamemode == "Evil Scary" then scaryAt = now + SCARY_DELAY end
	setPhase("Playing")
	lastStatusSent = nil
	pushStatus("BEGIN!")
	beginUntil = now + 2
end

local function countdownTick(dt)
	for _, entry in roster do
		if not Engine.isAlive(entry.character) then
			clearRound()
			setPhase("Waiting")
			return
		end
	end
	local before = math.ceil(countdown)
	countdown -= dt
	if math.ceil(countdown) ~= before and countdown > 0 then
		pushStatus(tostring(math.ceil(countdown)))
	end
	if countdown <= 0 then
		beginPlaying()
	end
end

local function characterTitle(entry)
	if entry.role == "Killer" then
		for _, killer in KillerData do
			if killer.LuduvoCharacter then return (killer.Title:gsub("Pursuer", killer.LuduvoCharacter)) end
		end
		return "Jeff, the Persistent"
	end
	return "Dan, the Victim"
end

local function endRound(who)
	if phase == "Ended" then return end
	winner = who
	local resultsFor = {}
	for player, entry in roster do
		local won = (who == "Killer" and entry.role == "Killer") or (who == "Survivors" and entry.role == "Survivor" and not entry.dead) or (who == "Dienation" and not entry.dead)
		if won then
			local profile = loadProfile(player)
			if entry.role == "Killer" then
				profile.KillerWins = (profile.KillerWins or 0) + 1
				awardPoints(player, 45, " for winning as the Killer.", entry)
			else
				profile.SurvivorWins = (profile.SurvivorWins or 0) + 1
				awardPoints(player, 30, " for surviving a round.", entry)
			end
		end
		if entry.role == "Survivor" and not loadProfile(player).KindMode then
			loadProfile(player).KillerChance = (loadProfile(player).KillerChance or 0) + 1
		end
		_G.Stunned[entry.character] = nil
		resultsFor[player] = entry
	end
	for player, entry in resultsFor do
		saveProfile(player)
		sendProfile(player)
		pcall(function()
			Net.SendTo(player, RoundNet.Results, {
				Kills = entry.kills or 0,
				Damage = math.floor(entry.damage or 0),
				Time = math.floor((entry.diedAt or now) - roundStart),
				Points = entry.points or 0,
				Character = characterTitle(entry),
				Map = mapName,
				MapIndex = mapIndex,
				Winner = if who == "Survivors" then "Survivor" elseif who == "Dienation" then "Dienation" else "Killer",
				PlayerName = Engine.nameOf(entry.character) or "",
			})
		end)
	end
	if who == "Dienation" then
		local champion = killerEntries()[1]
		pushStatus(if champion then ("Last killer standing: " .. (Engine.nameOf(champion.character) or "?") .. "!") else "Nobody is left standing!")
	elseif who == "Killer" then
		pushStatus(if gamemode == "Double Trouble" then "All Survivors died! The Killers win!" else "All Survivors died! The Killer wins!")
	else
		pushStatus("Time's up! The Survivors win!")
	end
	setPhase("Ended", R.RESULT_TIME)
end

local lastTeamSend = 0
local function playing(dt)
	if lmsActive and not lmsDone then
		local step = 40 * dt
		if killTimer > LMS_TIME then killTimer = math.max(LMS_TIME, killTimer - step)
		elseif killTimer < LMS_TIME then killTimer = math.min(LMS_TIME, killTimer + step) end
		if killTimer == LMS_TIME then lmsDone = true end
	else
		killTimer -= dt
	end

	for _, killer in killerEntries() do
		if killer.rageActiveUntil and now >= killer.rageActiveUntil then
			killer.rageActiveUntil = nil
			dirty = true
			_G.Fatigued[killer.character] = { mult = Config.KILLER.RAGE.FATIGUE_SPEED, untilTime = World.Clock.SessionTime + Config.KILLER.RAGE.FATIGUE_TIME }
		end
		if killer.boomerang == nil then killer.slashLocked = false end
	end
	for player, entry in roster do
		while #entry.gumRecharge > 0 and entry.gumRecharge[1] <= now do table.remove(entry.gumRecharge, 1); entry.gumCharges = math.min(Config.DAN.GUM.CHARGES, entry.gumCharges + 1); dirty = true end
		if entry.swordUntil and now > entry.swordUntil then entry.swordUntil = nil end
		if entry.role == "Survivor" and not entry.dead and entry.bleedUntil and now < entry.bleedUntil and now >= (entry.bleedNext or 0) then
			entry.bleedNext = now + 1
			entry.health = math.max(0, entry.health - (entry.bleedDps or 1))
			tint(entry.character, "Damage", 1 - entry.health / (entry.maxHealth or D.MAX_HEALTH))
			if entry.health <= 0 and Engine.kill(entry.character) then entry.dead = true; dirty = true end
		end
		if entry.role == "Survivor" and entry.decks and not entry.deckPicked and now >= (entry.pickBy or math.huge) then
			setLoadout(entry, entry.decks[1][1], entry.decks[1][2])
		end
	end

	for _, entry in roster do
		local alive = Engine.isAlive(entry.character)
		if not entry.dead and not alive then
			entry.dead = true
			dirty = true
		end
		if entry.dead and not entry.counted then
			if entry.role == "Survivor" then
				onSurvivorDeath(entry)
			else
				entry.counted = true
				entry.diedAt = now
				dirty = true
				if gamemode == "Dienation" then
					pcall(function() Net.SendTo(entry.player, RoundNet.Death, { ByKiller = true }) end)
					messageAll((Engine.nameOf(entry.character) or "A killer") .. " was eliminated", "#FF4043")
				end
			end
		end
	end

	local killersLeft = #killerEntries()
	if gamemode == "Dienation" then
		if killersLeft <= 1 or killTimer <= 0 then
			killTimer = math.max(0, killTimer)
			endRound("Dienation")
			return
		end
	else
		if killersLeft == 0 then
			endRound("Survivors")
			return
		end
		local left = aliveSurvivors()
		if left <= 0 then
			endRound("Killer")
			return
		elseif left == 1 and not lmsActive and gamemode ~= "One Bounce" then
			startLMS()
		elseif killTimer <= 0 then
			killTimer = 0
			endRound("Survivors")
			return
		end
	end

	if now >= beginUntil then pushStatus(toMS(killTimer)) end
	if now - lastTeamSend >= 0.5 then lastTeamSend = now; sendTeam() end
end


local B, P = Config.BLOCK, Config.PUNCH
_G.Stunned = {}
_G.Slowed = {}

local function show(entry, anim, slot, cooldown, origin, yaw)
	local data = { Name = Engine.nameOf(entry.character) or "", Anim = anim, Slot = slot or "", Cooldown = cooldown or 0,
		HasOrigin = origin ~= nil, OriginX = origin and origin.X or 0, OriginY = origin and origin.Y or 0,
		OriginZ = origin and origin.Z or 0, Yaw = yaw or 0 }
	for player in known do
		pcall(function()
			Net.SendTo(player, RoundNet.Combat, data)
		end)
	end
end

function tint(character, kind, level)
	local data = { Name = Engine.nameOf(character) or "", Kind = kind, Level = level or 0 }
	for player in known do
		pcall(function()
			Net.SendTo(player, RoundNet.Tint, data)
		end)
	end
end

local function facing(source, target, range, cone)
	local a, b = Engine.position(source.character), Engine.position(target.character)
	if not a or not b then
		return nil
	end
	local offset = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local distance = offset.Magnitude
	local yaw = Engine.yaw(source.character)
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	if distance <= range and (distance < 0.01 or offset:Dot(forward) / distance >= cone) then
		return distance
	end
	return nil
end

local addRage
local function slow(entry, cfg)
    if now < (entry.softCCImmuneUntil or 0) then return end
    if entry.role == "Killer" and (entry.lungeUntil or entry.lungeWindupUntil) then return end
    local current = entry.slowMultiplier
    if current == nil or cfg.MULT < current then
        if entry.role == "Killer" and addRage then addRage(entry, 10) end
        entry.slowMultiplier = cfg.MULT
        entry.slowUntil = now + cfg.TIME
        _G.Slowed[entry.character] = cfg.MULT
    end
end

addRage = function(killer, amount)
	if not killer or killer.role ~= "Killer" or (killer.rageActiveUntil and now < killer.rageActiveUntil) then return end
	killer.rage = math.min(100, (killer.rage or 0) + amount)
	dirty = true
	if killer.rage >= 100 then
		killer.rage = 0
		killer.rageActiveUntil = now + Config.KILLER.RAGE.DURATION
		killer.rageFatigueUntil = killer.rageActiveUntil + Config.KILLER.RAGE.FATIGUE_TIME
		show(killer, "Rage", "rage", Config.KILLER.RAGE.DURATION)
	end
end

local function damageKiller(killer, amount)
	killer.health = math.max(0, killer.health - amount)
	killer.staggeredThresholds = killer.staggeredThresholds or {}
	for _, threshold in { 0.75, 0.5, 0.25 } do
		if not killer.staggeredThresholds[threshold] and killer.health / (killer.maxHealth or K.MAX_HEALTH) <= threshold then
			killer.staggeredThresholds[threshold] = true
			killer.nextAttack = math.max(killer.nextAttack, now + 0.25)
			tint(killer.character, "Stun")
		end
	end
	print("[Round] killer hurt, health " .. killer.health .. "/" .. (killer.maxHealth or K.MAX_HEALTH))
	tint(killer.character, "Damage", 1 - killer.health / (killer.maxHealth or K.MAX_HEALTH))
	if killer.health <= 0 and not killer.dead then
		killer.dead = true
		Engine.kill(killer.character)
		dirty = true
	end
end

local function canAct(entry)
	return phase == "Playing" and entry and not entry.dead and Engine.isAlive(entry.character)
end

local function stun(killer, seconds, force)
    if not force and (killer.lungeUntil or killer.lungeWindupUntil) then return end
    if now < (killer.hardCCImmuneUntil or 0) or (killer.stunUntil and now < killer.stunUntil) then return end
    if not killer.hardCCWindowStart or now - killer.hardCCWindowStart >= 60 then
        killer.hardCCWindowStart, killer.hardCCUsed = now, 0
    end
    local remainingBudget = math.max(0, 9 - (killer.hardCCUsed or 0))
    seconds = math.min(seconds, remainingBudget)
    if seconds <= 0 then return end
    killer.hardCCUsed = (killer.hardCCUsed or 0) + seconds
	killer.stunUntil = now + seconds
	killer.swing = nil
	killer.swingOrigin, killer.swingYaw = nil, nil
	killer.throwWindup = nil
	killer.nextAttack = math.max(killer.nextAttack, killer.stunUntil)
	killer.lungeUntil = nil
	killer.lungeWindupUntil = nil
	killer.lungeHit, killer.lungeHits = nil, nil
	_G.Stunned[killer.character] = true
	addRage(killer, 15)
	tint(killer.character, "Stun")
	show(killer, "KillerHit", "stab", seconds)
end

Net.On(RoundNet.Attack, function(player)
	local entry = roster[player]
	if not canAct(entry) or entry.role ~= "Killer" or now < entry.nextAttack or entry.lungeUntil or entry.lungeWindupUntil or entry.boomerang or entry.throwWindup then return end
	entry.swing = now
	entry.swingOrigin = Engine.position(entry.character)
	entry.swingYaw = Engine.yaw(entry.character)
	entry.nextAttack = now + K.MISS_COOLDOWN
	show(entry, "KillerSlash", "stab", K.MISS_COOLDOWN, entry.swingOrigin, entry.swingYaw)
end)

Net.On(RoundNet.Lunge, function(player)
	local entry = roster[player]
	local L = K.LUNGE
	if not canAct(entry) or entry.role ~= "Killer" or entry.stunUntil or now < (entry.abilityLockedUntil or 0) or entry.lungeUntil or entry.lungeWindupUntil or entry.swing or entry.boomerang or entry.throwWindup then
		return
	end
	if now < entry.lungeReady or now < entry.nextAttack then
		return
	end
	entry.lungeWindupUntil = now + (L.WINDUP or 0.18)
	entry.lungeDir = Hitbox.forward(Engine.yaw(entry.character))
	entry.lungeRun = {}
	entry.lungeHit = nil
	entry.lungeReady = now + L.COOLDOWN
	entry.nextAttack = math.max(entry.nextAttack, entry.lungeWindupUntil + L.DURATION)
	entry.lungeHits = {}
	_G.Stunned[entry.character] = true
	show(entry, "LungeWindup", "lunge", L.COOLDOWN)
end)

local function placeGum(entry)
	if entry.gumCharges <= 0 then return end
	local G = Config.DAN.GUM
	local pos = Engine.position(entry.character)
	if not pos then return end
	local yaw = Engine.yaw(entry.character)
	local forward = Hitbox.forward(yaw)
	local size = G.SIZE or 3
	local trapPosition = pos + forward * 2 + Vector3.new(0, -2.2, 0)
	local part = nil
	local ok, created = pcall(World.Spawn, { Name = "DanGumTrap", Size = Vector3.new(size, 0.25, size), Position = trapPosition,
		Rotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0)), Anchored = true, Collider = { Enabled = false },
		Trigger = true, Color = Color.fromHex("#E7D84A"), Transparency = 0.15 })
	if ok then part = created end
	if not part then return end
	entry.gumCharges -= 1
	dirty = true
	table.insert(entry.gumRecharge, now + G.COOLDOWN)
	table.insert(traps, { part = part, owner = entry, position = trapPosition, yaw = yaw, halfSize = size / 2, armedAt = now + G.ARM_TIME, expires = now + 35 })
	show(entry, "Gum", "gum", G.COOLDOWN)
end

local function useSword(entry)
	if not entry.swordUntil or now > entry.swordUntil or entry.swordWindup then entry.swordUntil = nil; return end
	entry.swordWindup = now + (Config.DAN.SWORD.WINDUP or 0.24)
	show(entry, "Sword", "sword", 0)
end

Net.On(RoundNet.Ability, function(player, data)
	local entry = roster[player]
	if not canAct(entry) then return end
	if entry.role == "Survivor" and entry.blockRecoveryUntil and now < entry.blockRecoveryUntil then return end
	local name = data.Name
	if entry.role == "Survivor" then
		if name ~= "Adrenaline" and name ~= "Gum" and name ~= "Sword" then
			useSurvivorAbility(entry, name)
			return
		end
		if name == "Adrenaline" and not entry.loadout.Adrenaline then return end
		if name == "Gum" then return end
		if name == "Adrenaline" and now >= (entry.adrenalineReady or 0) then
			entry.adrenalineReady = now + Config.DAN.ADRENALINE.COOLDOWN
			_G.SpeedBoosted = _G.SpeedBoosted or {}
			_G.SpeedBoosted[entry.character] = { mult = Config.DAN.ADRENALINE.SPEED_MULT, untilTime = World.Clock.SessionTime + Config.DAN.ADRENALINE.DURATION }
			show(entry, "Sprint", "adrenaline", Config.DAN.ADRENALINE.COOLDOWN)
		elseif name == "Gum" then
			placeGum(entry)
		elseif name == "Sword" then
			useSword(entry)
		end
	elseif entry.role == "Killer" then
		if name == "Boomerang" and not entry.stunUntil and now >= (entry.abilityLockedUntil or 0) and not entry.lungeUntil and not entry.lungeWindupUntil and not entry.swing and now >= entry.nextAttack and now >= (entry.boomerangReady or 0) and not entry.boomerang then
			local pos = Engine.position(entry.character)
			if not pos then return end
			entry.throwWindup = { started = now, origin = pos, direction = Hitbox.forward(Engine.yaw(entry.character)) }
			entry.boomerangReady = now + Config.KILLER.BOOMERANG.COOLDOWN
			entry.nextAttack = now + (Config.KILLER.BOOMERANG.RECOVER or 3.2)
			show(entry, "KnifeToss", "boomerang", Config.KILLER.BOOMERANG.COOLDOWN)
		end
	end
end)

local function endBlock(entry)
	entry.blockUntil = nil
	show(entry, "", "block", B.COOLDOWN)
end

Net.On(RoundNet.Block, function(player, data)
	local entry = roster[player]
	if not canAct(entry) or entry.role ~= "Survivor" or data.Down ~= true or not entry.loadout.Block then return end
	if entry.blockUntil or (entry.blockRecoveryUntil and now < entry.blockRecoveryUntil) or now < (entry.blockReady or 0) then return end
	entry.blockStarted = now
	entry.blockUntil = now + B.DURATION
	entry.blockRecoveryUntil = now + B.DURATION + B.RECOVERY
	entry.blockSucceeded = false
	entry.blockBonusPending = false
	entry.blockReady = now + B.COOLDOWN
	_G.BlockLocked[entry.character] = true
	show(entry, "BlockIdle", "block", B.COOLDOWN)
end)

local function resolveBlock(target, killer)
	local started = target.blockStarted or now
	target.blockUntil = nil
	target.blockSucceeded = true
	target.blockBonusPending = true
	target.blockRecoveryUntil = math.max(target.blockRecoveryUntil or 0, started + B.DURATION + B.RECOVERY)
	target.blockReady = started + B.COOLDOWN
	target.health = math.min(target.maxHealth or D.MAX_HEALTH, target.health + B.HEAL)
	tint(target.character, "Damage", 1 - target.health / (target.maxHealth or D.MAX_HEALTH))
	target.swordUntil = now + Config.DAN.SWORD.LIFETIME
	killer.abilityLockedUntil = now + B.ABILITY_LOCK
	show(target, "BlockedSlash", "block", B.COOLDOWN)
	tint(target.character, "Block")
end

local function slashHit(killer, target, damage)
	killer.swing = nil
	killer.swingOrigin, killer.swingYaw = nil, nil
	killer.nextAttack = now + K.ATTACK_COOLDOWN
	if target.blockUntil and facing(target, killer, K.ATTACK_RANGE + 2, B.CONE) then
		local wasLunging = killer.lungeUntil or killer.lungeWindupUntil
		resolveBlock(target, killer)
		killer.lungeUntil = nil
		killer.swing = nil
		killer.swingOrigin, killer.swingYaw = nil, nil
		killer.nextAttack = math.max(killer.nextAttack, now) + B.KILLER_STUN
		if wasLunging then
			stun(killer, K.LUNGE.BLOCK_STUN, true)
		end
		return
	end
	show(killer, "keep", "stab", K.ATTACK_COOLDOWN)
	target.hits += 1
	local appliedDamage = damage or D.SLASH
	if killer.rageActiveUntil and now < killer.rageActiveUntil then appliedDamage *= Config.KILLER.RAGE.DAMAGE_MULTIPLIER end
	if gamemode == "Double Trouble" then appliedDamage *= 0.5 end
    if now < (target.antiTunnelUntil or 0) then
        appliedDamage *= 0.85
    end
    target.antiTunnelUntil = now + 5
    target.health = math.max(0, target.health - appliedDamage)
	killer.damage = (killer.damage or 0) + appliedDamage
	if damage == D.LUNGE then
		slow(target, { MULT = 0.8, TIME = 2.5 })
		local wasBleeding = target.bleedUntil and now < target.bleedUntil
		target.bleedUntil = math.max(target.bleedUntil or 0, now + 2.5)
		target.bleedDps = 1
		if not wasBleeding then target.bleedNext = now + 1 end
	end
	addRage(killer, 20)
	print("[Round] slash hit " .. (Engine.nameOf(target.character) or "?") .. ", health " .. target.health .. "/" .. (target.maxHealth or D.MAX_HEALTH))
	tint(target.character, "Damage", 1 - target.health / (target.maxHealth or D.MAX_HEALTH))
	if target.health <= 0 and Engine.kill(target.character) then
		target.dead = true
		target.blockUntil = nil
		kills += 1
		killer.kills = (killer.kills or 0) + 1
		awardPoints(killer.player, Config.SOULS.KILL_REWARD, " for killing a Civilian", killer)
		dirty = true
	end
end

local function combatKiller(killer, dt)
	if killer.stunUntil and now >= killer.stunUntil then
        killer.hardCCImmuneUntil = now + 4
		killer.stunUntil = nil
		_G.Stunned[killer.character] = nil
	end
	for _, entry in roster do
		if entry.slowUntil and now >= entry.slowUntil then
            entry.softCCImmuneUntil = now + 2
			entry.slowUntil = nil
            entry.slowMultiplier = nil
			_G.Slowed[entry.character] = nil
		end
	end
	if killer.lungeWindupUntil and now >= killer.lungeWindupUntil then
		killer.lungeWindupUntil = nil
		killer.lungeUntil = now + K.LUNGE.DURATION
		killer.lungeDir = Hitbox.forward(Engine.yaw(killer.character))
		killer.lungeRun = {}
		if not killer.stunUntil then
			_G.Stunned[killer.character] = nil
		end
		show(killer, "Lunge", "lunge", K.LUNGE.COOLDOWN)
	end
	if killer.lungeUntil then
		if killer.stunUntil or not Engine.isAlive(killer.character) then
			killer.lungeUntil = nil
		elseif now >= killer.lungeUntil then
			killer.lungeUntil = nil
			killer.lungeHits = nil
			if not killer.lungeHit then
				slow(killer, K.LUNGE.MISS_SLOW)
			end
		else
			Engine.push(killer.character, killer.lungeDir, K.LUNGE.SPEED, dt, killer.lungeRun)
			for _, entry in roster do
				if isTargetOf(killer, entry) and Engine.isAlive(entry.character) and not (killer.lungeHits and killer.lungeHits[entry])
					and Hitbox.touches(killer.character, entry.character, Config.HITBOX.LUNGE) then
					killer.lungeHit = true
					killer.lungeHits = killer.lungeHits or {}
					killer.lungeHits[entry] = true
					slashHit(killer, entry, D.LUNGE)
					break
				end
			end
		end
	end
	for _, entry in roster do
		if entry.role ~= "Survivor" or entry.dead or not Engine.isAlive(entry.character) then
			continue
		end
		if entry.swordWindup and now >= entry.swordWindup then
			entry.swordWindup = nil
			entry.swordUntil = nil
			local swordTarget = nearestKiller(entry)
			if swordTarget and canAct(swordTarget) and Hitbox.touches(entry.character, swordTarget.character, Config.HITBOX.PUNCH) then
				damageKiller(swordTarget, Config.DAN.SWORD.DAMAGE)
				if not swordTarget.dead then stun(swordTarget, Config.DAN.SWORD.STUN) end
			end
		end
		if entry.blockUntil and now >= entry.blockUntil then
			endBlock(entry)
		end
		if entry.blockBonusPending and now >= (entry.blockStarted + B.DURATION) then
			entry.blockBonusPending = nil
			_G.SpeedOffset[entry.character] = B.SPEED_BONUS
			_G.SpeedOffsetUntil[entry.character] = World.Clock.SessionTime + B.SPEED_BONUS_TIME
		end
		if entry.blockRecoveryUntil and now >= entry.blockRecoveryUntil then
			entry.blockRecoveryUntil, entry.blockStarted, entry.blockSucceeded, entry.blockBonusPending = nil, nil, nil, nil
			_G.BlockLocked[entry.character] = nil
		end
	end
	if killer.swing and now - killer.swing >= K.SWING_START then
		local target, best
		for _, entry in roster do
			if isTargetOf(killer, entry) and Engine.isAlive(entry.character) then
				local distance = Hitbox.touchesAt(killer.swingOrigin, killer.swingYaw, entry.character, Config.HITBOX.SLASH)
				if distance and (not best or distance < best) then
					target, best = entry, distance
				end
			end
		end
		if target then
			slashHit(killer, target)
		elseif now - killer.swing > K.SWING_END then
			killer.swing = nil
			killer.swingOrigin, killer.swingYaw = nil, nil
			local nearest, nearestDistance = nil, 12
			for _, entry in roster do
				if isTargetOf(killer, entry) and not entry.escaped then
					local a, b = Engine.position(killer.character), Engine.position(entry.character)
					if a and b then
						local distance = (a - b).Magnitude
						if distance < nearestDistance then nearest, nearestDistance = entry, distance end
					end
				end
			end
			if nearest then pcall(function() Net.SendTo(killer.player, RoundNet.Track, { Name = Engine.nameOf(nearest.character) or "Survivor", Duration = 1.5 }) end) end
		end
	end
end

local function combat(dt)
	for _, killer in killerEntries() do
		combatKiller(killer, dt)
	end
end

Net.On(RoundNet.Interact, function(player, data)
	local entry = roster[player]
	if not entry or entry.role ~= "Survivor" or entry.dead or entry.escaped then return end
	objectiveHold[player] = data.Down == true
end)

local function findWorldPart(name)
	local ok, part = pcall(function() return World.FindDescendant(name) end)
	return if ok then part else nil
end

local function tickObjectives(dt)
	if phase ~= "Playing" then return end
	local dead = math.max(0, total - aliveSurvivors() - escapedCount)
	local progressRate = 1 - (dead / math.max(total, 1)) * (1 - Config.ROUND.DEAD_SURVIVOR_PROGRESS_MULTIPLIER)
	for i = 1, Config.OBJECTIVES.COUNT do
		if objectiveProgress[i] >= 100 then continue end
		local part = findWorldPart("Objective" .. i)
		if not part then continue end
		local targetPos
		pcall(function() targetPos = part.Position end)
		if not targetPos then continue end
		for player, held in objectiveHold do
			local entry = roster[player]
			if held and entry and entry.role == "Survivor" and not entry.dead and not entry.escaped then
				local pos = Engine.position(entry.character)
				if pos and (pos - targetPos).Magnitude <= Config.OBJECTIVES.INTERACT_RANGE then
					local before = math.floor(objectiveProgress[i])
					objectiveProgress[i] = math.min(100, objectiveProgress[i] + (100 / Config.OBJECTIVES.HOLD_TIME) * dt * progressRate)
					if math.floor(objectiveProgress[i]) ~= before then dirty = true end
					break
				end
			end
		end
	end
	local done = 0
	for i = 1, Config.OBJECTIVES.COUNT do if objectiveProgress[i] >= 100 then done += 1 end end
	if done == Config.OBJECTIVES.COUNT and not exitOpenAt and not exitOpen then exitOpenAt = now + Config.OBJECTIVES.EXIT_DELAY end
	if exitOpenAt and now >= exitOpenAt and not exitOpen then
		exitOpen = true
		local door = findWorldPart("ExitDoor") or findWorldPart(Config.ELEVATORS.MAP_EXIT_BLOCK)
		if door then pcall(function() door.CanCollide = false; door.Transparency = 0.45 end) end
		dirty = true
	end
	if exitOpen then
		local door = findWorldPart("ExitDoor") or findWorldPart(Config.ELEVATORS.MAP_EXIT_BLOCK)
		local doorPos
		if door then pcall(function() doorPos = door.Position end) end
		if doorPos then
			for player, entry in roster do
				if entry.role == "Survivor" and not entry.dead and not entry.escaped then
					local pos = Engine.position(entry.character)
					if pos and (pos - doorPos).Magnitude <= 7 then
						entry.escaped = true; escapedCount += 1; objectiveHold[player] = nil
						restoreSkin(entry)
						tint(entry.character, "Clear")
						awardSouls(player, Config.SOULS.ESCAPE_REWARD)
						Teleport.toLobby(entry.character)
						dirty = true
					end
				end
			end
		end
	end
end

local function tickTrapsAndProjectiles(dt)
	local killer = killerEntries()[1]
	for i = #traps, 1, -1 do
		local trap = traps[i]
		local pos; pcall(function() pos = trap.part.Position end)
		if now >= trap.expires or not pos then
			pcall(function() trap.part:Destroy() end); table.remove(traps, i)
		elseif killer and not killer.dead and now >= trap.armedAt then
			local kp = Engine.position(killer.character)
			if kp then
				local delta = kp - (trap.position or pos)
				local yaw = trap.yaw or 0
				local forward = Hitbox.forward(yaw)
				local side = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
				local half = trap.halfSize or 1.5
				local inside = math.abs(delta:Dot(forward)) <= half and math.abs(delta:Dot(side)) <= half and math.abs(delta.Y) <= 3
				if inside then
					slow(killer, { MULT = Config.DAN.GUM.SLOW_MULT or 0.65, TIME = Config.DAN.GUM.ROOT_TIME or 2.5 })
					pcall(function() trap.part:Destroy() end); table.remove(traps, i)
				end
			end
		end
	end
	for _, killer in killerEntries() do
	if killer and killer.throwWindup and now - killer.throwWindup.started >= (Config.KILLER.BOOMERANG.WINDUP or 0.38) then
		local windup = killer.throwWindup
		killer.throwWindup = nil
		local yaw = Engine.yaw(killer.character)
		local direction = Hitbox.forward(yaw)
		local origin = Engine.position(killer.character) or windup.origin
		local spawnPos = origin + direction * 1.5 + Vector3.new(0, 1.1, 0)
		local projectile = Weapons.spawnProjectile("Knife", spawnPos, yaw, Vector3.new(0.3, 0.3, 1.6))
		killer.boomerang = { part = projectile, started = now, origin = spawnPos, direction = direction, hit = false }
	end
	if killer and killer.boomerang then
		local b = killer.boomerang
		local kp = Engine.position(killer.character)
		local elapsed = now - b.started
		local projectilePos = nil
		if elapsed <= Config.KILLER.BOOMERANG.OUT_TIME then
			projectilePos = b.origin + b.direction * (elapsed * Config.KILLER.BOOMERANG.SPEED)
		elseif kp and Config.KILLER.BOOMERANG.RETURN_TIME > 0 then
			local alpha = math.clamp((elapsed - Config.KILLER.BOOMERANG.OUT_TIME) / Config.KILLER.BOOMERANG.RETURN_TIME, 0, 1)
			local start = b.origin + b.direction * (Config.KILLER.BOOMERANG.OUT_TIME * Config.KILLER.BOOMERANG.SPEED)
			projectilePos = start:Lerp(kp, alpha)
		end
		if projectilePos and b.part then pcall(function() b.part.Position = projectilePos end) end
		if not b.hit and projectilePos then
			for _, target in roster do
				if isTargetOf(killer, target) and not target.escaped then
					local tp = Engine.position(target.character)
					local delta = tp and (tp - projectilePos) or nil
					local projectileHitbox = Config.KILLER.BOOMERANG.HITBOX or Vector3.new(3.2, 3.2, 3.2)
					if delta and math.abs(delta.X) <= projectileHitbox.X / 2 + Config.HITBOX.BODY.X / 2
						and math.abs(delta.Y) <= projectileHitbox.Y / 2 + Config.HITBOX.BODY.Y / 2
						and math.abs(delta.Z) <= projectileHitbox.Z / 2 + Config.HITBOX.BODY.Z / 2 then
						b.hit = true
						if target.blockUntil and facing(target, killer, K.ATTACK_RANGE + 2, B.CONE) then
							resolveBlock(target, killer)
						else
						local amount = Config.KILLER.BOOMERANG.DAMAGE * (if killer.rageActiveUntil and now < killer.rageActiveUntil then Config.KILLER.RAGE.DAMAGE_MULTIPLIER else 1)
						if now < (target.antiTunnelUntil or 0) then amount *= 0.85 end
						if gamemode == "Double Trouble" then amount *= 0.5 end
						target.antiTunnelUntil = now + 5
						target.health = math.max(0, target.health - amount)
						local wasBleeding = target.bleedUntil and now < target.bleedUntil
						target.bleedUntil = math.max(target.bleedUntil or 0, now + Config.KILLER.BOOMERANG.BLEED_TIME)
						target.bleedDps = Config.KILLER.BOOMERANG.BLEED_DPS
						if not wasBleeding then target.bleedNext = now + 1 end
						addRage(killer, 20)
						tint(target.character, "Damage", 1 - target.health / (target.maxHealth or D.MAX_HEALTH))
						if target.health <= 0 and Engine.kill(target.character) then target.dead = true; kills += 1; awardSouls(killer.player, Config.SOULS.KILL_REWARD) end
						end
						break
					end
				end
			end
		end
		if elapsed >= Config.KILLER.BOOMERANG.OUT_TIME + Config.KILLER.BOOMERANG.RETURN_TIME then
			if b.part then pcall(function() b.part:Destroy() end) end
			killer.boomerang = nil
			killer.nextAttack = math.max(killer.nextAttack, now + 0.2)
		end
	end
	end
end


local peels, pads, dashes, regens, shots = {}, {}, {}, {}, {}


local function ready(entry, name)
	return now >= (entry.cd[name] or 0)
end

local function startCooldown(entry, name, anim)
	local cooldown = (AbilityConfig[name] and AbilityConfig[name].Cooldown) or 10
	entry.cd[name] = now + cooldown
	show(entry, anim or "", name, cooldown)
end

local function healSurvivor(entry, amount)
	entry.health = math.min(entry.maxHealth or D.MAX_HEALTH, entry.health + amount)
	tint(entry.character, "Damage", 1 - entry.health / (entry.maxHealth or D.MAX_HEALTH))
end

local function inFront(entry, target, range, cone)
	return facing(entry, target, range, cone)
end

local function spawnPart(name, size, position, colorHex, transparency)
	local ok, part = pcall(World.Spawn, { Name = name, Size = size, Position = position, Anchored = true,
		Collider = { Enabled = false }, Trigger = true, Color = Color.fromHex(colorHex), Transparency = transparency or 0.2 })
	return if ok then part else nil
end

local abilities = {}

abilities.Punch = function(entry)
	startCooldown(entry, "Punch", "Punch")
	entry.busyUntil = now + 0.9
	task.delay(0.75, function()
		local killer = nearestKiller(entry)
		if not canAct(entry) or not killer or killer.dead then return end
		local distance = inFront(entry, killer, 8, 0.2)
		if distance then
			damageKiller(killer, 25)
			stun(killer, 3, true)
			awardPoints(entry.player, 5, " for landing a punch on the Killer", entry)
		else
			slow(entry, { MULT = 0.6, TIME = 1.5 })
		end
	end)
end

abilities.Caretaker = function(entry)
	startCooldown(entry, "Caretaker", "DanEatingGum")
	task.delay(1, function()
		if not canAct(entry) then return end
		for _, other in roster do
			if other.role == "Survivor" and not other.dead and other ~= entry and (inFront(entry, other, 10, -0.2)) then
				healSurvivor(other, 10)
				table.insert(regens, { entry = other, left = 10, nextAt = now + 1 })
				awardPoints(entry.player, 10, " for healing " .. (Engine.nameOf(other.character) or "a survivor"), entry)
			end
		end
	end)
end

abilities.Hotdog = function(entry)
	startCooldown(entry, "Hotdog", "DanEatingGum")
	entry.busyUntil = now + 3
	task.delay(3, function()
		if canAct(entry) then healSurvivor(entry, 25) end
	end)
end

abilities.Banana = function(entry)
	startCooldown(entry, "Banana", "")
	local pos = Engine.position(entry.character)
	if not pos then return end
	local forward = Hitbox.forward(Engine.yaw(entry.character))
	task.delay(1.3, function()
		if not canAct(entry) then return end
		local at = (Engine.position(entry.character) or pos) + forward * 3 + Vector3.new(0, -2.3, 0)
		local part = spawnPart("BananaPeel", Vector3.new(1.6, 0.3, 1.6), at, "#E7D84A", 0.1)
		if part then table.insert(peels, { part = part, owner = entry, position = at, expires = now + 25 }) end
	end)
end

abilities.Dash = function(entry)
	startCooldown(entry, "Dash", "Sprint")
	table.insert(dashes, { entry = entry, direction = Hitbox.forward(Engine.yaw(entry.character)), untilTime = now + 0.3, run = {} })
end

abilities.Cloak = function(entry)
	startCooldown(entry, "Cloak", "")
	entry.cloakParts = {}
	for _, name in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local part = entry.character:Find(name)
		if part then
			pcall(function()
				entry.cloakParts[part] = part.Transparency
				part.Transparency = 0.92
			end)
		end
	end
	for _, accessory in entry.morphParts or {} do
		pcall(function()
			local pieces = accessory:Descendants()
			table.insert(pieces, accessory)
			for _, piece in pieces do
				pcall(function()
					entry.cloakParts[piece] = piece.Transparency
					piece.Transparency = 0.92
				end)
			end
		end)
	end
	entry.cloakUntil = now + 10
	entry.cloakHealth = entry.health
	message(entry.player, "You are cloaked", "#9AA0A6")
end

abilities.BonusPad = function(entry)
	startCooldown(entry, "BonusPad", "")
	local pos = Engine.position(entry.character)
	if not pos then return end
	for i = #pads, 1, -1 do
		if pads[i].owner == entry then pcall(function() pads[i].part:Destroy() end); table.remove(pads, i) end
	end
	local at = pos + Vector3.new(0, -2.4, 0)
	local part = spawnPart("BonusPad", Vector3.new(5, 0.3, 5), at, "#35C7D0", 0.25)
	if part then table.insert(pads, { part = part, owner = entry, position = at, expires = now + 50 }) end
end

abilities.Revolver = function(entry)
	startCooldown(entry, "Revolver", "")
	entry.busyUntil = now + 0.6
	task.delay(0.35, function()
		local killer = nearestKiller(entry)
		if not canAct(entry) or not killer or killer.dead then return end
		if inFront(entry, killer, 80, 0.97) then
			damageKiller(killer, 50)
			stun(killer, 2)
			awardPoints(entry.player, 10, " for shooting the Killer", entry)
		end
	end)
end

abilities.Taunt = function(entry)
	startCooldown(entry, "Taunt", "")
	local killer = nearestKiller(entry)
	local name = Engine.nameOf(entry.character) or "A survivor"
	if killer and inFront(entry, killer, 10, 0.3) then
		slow(killer, { MULT = 0.8, TIME = 3 })
		messageAll(name .. " taunted the Killer!", "#FF4043")
		awardPoints(entry.player, 5, " for taunting the Killer", entry)
	else
		messageAll(name .. " embarrassed themselves.", "#9AA0A6")
	end
end

abilities.Drink = function(entry)
	local cfg = Config.DAN.DRINK
	startCooldown(entry, "Drink", "Drink")
	entry.busyUntil = now + 6.4
	table.insert(regens, { entry = entry, left = cfg.DURATION, nextAt = now + 1, amount = cfg.HEAL_PER_SECOND })
end

abilities.Swing = function(entry)
	local cfg = Config.DAN.SWING
	startCooldown(entry, "Swing", "Swing")
	entry.busyUntil = now + 1.1
	entry.swingHitFrom = now + cfg.WINDUP
	entry.swingHitUntil = entry.swingHitFrom + cfg.ACTIVE
end

local function tickSwings()
	local cfg = Config.DAN.SWING
	for _, entry in roster do
		if not entry.swingHitFrom or now < entry.swingHitFrom then continue end
		if not canAct(entry) then
			entry.swingHitFrom = nil
			continue
		end
		for _, killer in killerEntries() do
			if Engine.isAlive(killer.character) and Hitbox.touches(entry.character, killer.character, Config.HITBOX.SWING) then
				entry.swingHitFrom = nil
				damageKiller(killer, cfg.DAMAGE)
				if not killer.dead then stun(killer, cfg.STUN, true) end
				awardPoints(entry.player, 5, " for striking the Killer", entry)
				break
			end
		end
		if entry.swingHitFrom and now >= entry.swingHitUntil then entry.swingHitFrom = nil end
	end
end

useSurvivorAbility = function(entry, name)
	if phase ~= "Playing" or entry.role ~= "Survivor" or entry.dead then return end
	if not entry.loadout[name] or not ready(entry, name) or (entry.busyUntil and now < entry.busyUntil) then return end
	local ability = abilities[name]
	if ability then ability(entry) end
end

local function endCloak(entry)
	for part, transparency in entry.cloakParts or {} do pcall(function() part.Transparency = transparency end) end
	entry.cloakParts, entry.cloakUntil = nil, nil
end

local function survivorTick(dt)
	tickSwings()
	for i = #dashes, 1, -1 do
		local d = dashes[i]
		if now >= d.untilTime or not Engine.isAlive(d.entry.character) then table.remove(dashes, i)
		else Engine.push(d.entry.character, d.direction, 80, dt, d.run) end
	end
	for i = #regens, 1, -1 do
		local r = regens[i]
		if r.left <= 0 or r.entry.dead or roster[r.entry.player] ~= r.entry then table.remove(regens, i)
		elseif now >= r.nextAt then r.nextAt = now + 1; r.left -= 1; healSurvivor(r.entry, r.amount or 1) end
	end
	for i = #peels, 1, -1 do
		local peel = peels[i]
		local hit = false
		if now >= peel.expires then hit = nil end
		if hit == false then
			for _, killer in killerEntries() do
				local pos = Engine.position(killer.character)
				local dx, dz = pos and (pos.X - peel.position.X) or 99, pos and (pos.Z - peel.position.Z) or 99
				if pos and math.sqrt(dx * dx + dz * dz) <= 2.2 and math.abs(pos.Y - peel.position.Y) <= 5 then
					stun(killer, 2); hit = true
					awardPoints(peel.owner.player, 15, " for slipping the Killer on a banana", peel.owner)
					break
				end
			end
		end
		if hit ~= false then pcall(function() peel.part:Destroy() end); table.remove(peels, i) end
	end
	for i = #pads, 1, -1 do
		local pad = pads[i]
		if now >= pad.expires then pcall(function() pad.part:Destroy() end); table.remove(pads, i)
		else
			for _, other in roster do
				if other.role == "Survivor" and not other.dead then
					local pos = Engine.position(other.character)
					if pos and Vector3.new(pos.X - pad.position.X, 0, pos.Z - pad.position.Z).Magnitude <= 3 then
						_G.SpeedBoosted[other.character] = { mult = 1.3, untilTime = World.Clock.SessionTime + 2 }
					end
				end
			end
		end
	end
	for _, entry in roster do
		if entry.cloakUntil and (now >= entry.cloakUntil or entry.health < (entry.cloakHealth or 0)) then endCloak(entry) end
	end
end

local function tickScary(dt)
	if gamemode ~= "Evil Scary" then return end
	if not scary then
		if scaryAt and now >= scaryAt then
			scaryAt = nil
			local position = Teleport.mapCenter()
			if not position then
				local first = killerEntries()[1]
				position = first and Engine.position(first.character)
			end
			if position then
				local ok, part = pcall(World.Spawn, { Name = "EvilScary", Size = Vector3.new(4, 7, 4), Position = position, Anchored = true,
					Collider = { Enabled = false }, Trigger = true, Color = Color.fromHex("#1A0000"), Transparency = 0 })
				if ok then
					scary = { part = part, position = position }
					messageAll("EVIL SCARY has awoken...", "#FF0000")
				end
			end
		end
		return
	end
	local target, best, targetPos = nil, math.huge, nil
	for _, entry in roster do
		if not entry.dead and Engine.isAlive(entry.character) then
			local p = Engine.position(entry.character)
			if p then
				local d = (p - scary.position).Magnitude
				if d < best then target, best, targetPos = entry, d, p end
			end
		end
	end
	if not target then return end
	local dx, dz = targetPos.X - scary.position.X, targetPos.Z - scary.position.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat > 0.1 then
		local step = math.min(SCARY_SPEED * dt, flat) / flat
		scary.position = Vector3.new(scary.position.X + dx * step, targetPos.Y, scary.position.Z + dz * step)
	end
	pcall(function() scary.part.Position = scary.position end)
	if best <= 4 then
		if target.role == "Survivor" then
			target.health = 0
			if Engine.kill(target.character) then
				target.dead = true
				dirty = true
			end
		elseif now >= (target.scaryHitAt or 0) then
			target.scaryHitAt = now + 1
			damageKiller(target, 150)
		end
	end
end


Component.Character.Added:Connect(function(character: Entity)
	local player = Players.Of(character)
	if player then
		known[player] = character
		lastStatusSent = nil
		loadProfile(player)
		sendProfile(player)
		if phase ~= "Playing" then
			Teleport.toLobby(character)
		end
		dirty = true
	end
end)

function Update(dt)
	now += dt
	_G.SpeedBoosted = _G.SpeedBoosted or {}
	_G.Fatigued = _G.Fatigued or {}
	_G.StaminaBoosted = _G.StaminaBoosted or {}
	_G.SpeedOffset = _G.SpeedOffset or {}
	_G.SpeedOffsetUntil = _G.SpeedOffsetUntil or {}
	for character, untilTime in _G.SpeedOffsetUntil do
		if World.Clock.SessionTime >= untilTime then _G.SpeedOffset[character] = nil; _G.SpeedOffsetUntil[character] = nil end
	end
	for character, buff in _G.StaminaBoosted do if World.Clock.SessionTime >= (buff.untilTime or 0) then _G.StaminaBoosted[character] = nil end end
	for character, boost in _G.SpeedBoosted do if World.Clock.SessionTime >= (boost.untilTime or 0) then _G.SpeedBoosted[character] = nil end end
	for character, fatigue in _G.Fatigued do if World.Clock.SessionTime >= (fatigue.untilTime or 0) then _G.Fatigued[character] = nil end end

	for player, character in known do
		if not Engine.isAlive(character) then
			known[player] = nil
			dirty = true
		end
	end

	local queued = queuedPlayers()
	local players = #queued
	if phase == "Waiting" then
		pushStatus("Waiting for more players...")
		if players >= R.MIN_PLAYERS then
			setPhase("Intermission", R.INTERMISSION)
			gamemodeAnnouncing = false
		end
	elseif phase == "Intermission" then
		if players < R.MIN_PLAYERS then
			setPhase("Waiting")
		else
			timer -= dt
			pushStatus(if gamemodeAnnouncing then "Choosing gamemode..." else "Intermission: " .. toMS(timer) .. "s")
			if timer <= 0 then
				if gamemodeRound >= Gamemodes.EveryNthRound and not gamemodeAnnouncing then
					gamemodeAnnouncing = pickGamemode()
					timer = if gamemodeAnnouncing then 10 else 0
				else
					gamemodeAnnouncing = false
					startRound()
				end
			end
		end
	elseif phase == "Countdown" then
		countdownTick(dt)
	elseif phase == "Playing" then
		combat(dt)
		tickTrapsAndProjectiles(dt)
		survivorTick(dt)
		tickScary(dt)
		playing(dt)
	elseif phase == "Ended" then
		timer -= dt
		if timer <= 0 then
			for _, character in known do
				Teleport.toLobby(character)
			end
			clearRound()
			gamemode = "Default"
			gamemodeRound += 1
			lastStatusSent = nil
			setPhase("Waiting")
		end
	end

	broadcast()
end
