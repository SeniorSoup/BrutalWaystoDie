
local Config = require("../shared/Config")
local RoundNet = require("../shared/RoundNet")
local Gui = require("../ui/Gui")
local AbilityConfig = require("../shared/AbilityConfig")
local Gamemodes = require("../shared/Gamemodes")
local Killers = require("../shared/Killers")
local SettingsConfig = require("../shared/SettingsConfig")
local Credits = require("../shared/Credits")
local Maps = require("../shared/Maps")
local JeffConfig = require("../characters/killers/Jeff/Config")
local DanConfig = require("../characters/survivors/Dan/Config")

_G.GameSettings = _G.GameSettings or { FovOffset = 0, Blood = true, Hitboxes = false }
_G.Spectating = false
_G.MenuOpen = true
_G.Loadout = _G.Loadout or { "", "" }

local root = Gui.Mount()
local function n(path: string)
	return root:Need(path)
end

for _, name in { "DebugInfo", "Commands", "EmoteSelection", "Hallucination", "Paranoy", "Mobile", "Achievements", "RobuxEffect", "Console", "EvilScary", "BloodVignette" } do
	local node = root:Find(name)
	if node then node:Hide() end
end

local function fill(bar, ratio: number)
	ratio = math.clamp(ratio, 0, 1)
	local s = bar.spec.s or { 1, 0, 1, 0 }
	bar:SetSize(s[1] * ratio, s[3], s[2] * ratio, s[4])
end

local function plain(text: string?): string
	return Gui.stripRich(text or "")
end

local function localName(): string
	local ok, name = pcall(function()
		return Players.Local.Name
	end)
	return if ok and type(name) == "string" then name else ""
end

local state = _G.RoundState
local profile = _G.PlayerProfile
local stats = { Points = 0, SurvivorWins = 0, KillerWins = 0, KillerChance = 0, AFK = false, KindMode = false }
local team = { Names = {}, Health = {}, Alive = {}, Killer = "" }
local resultsOpen = false
local lastPhase, lastRole = "Waiting", "None"
local settingValues = {}

local statusNode = n("Status")
local roundUI = n("RoundUI")
local sideTab = n("SideTab")
local abilitiesFolder = n("Abilities.Folder")
local abilityTip = n("Abilities.Tip")

Net.On(RoundNet.Status, function(data)
	statusNode:SetText(data.Text)
	statusNode:SetTextColor(if data.Lms then "#FF0000" else "#FFFFFF")
end)

local function createMessage(text: string, colorHex: string?, seconds: number?)
	local template = n("Messages.Template")
	local node = template:Clone(n("Messages"))
	node:SetText(plain(text))
	node:SetTextColor(colorHex or "#FFFFFF")
	task.delay(seconds or 7.5, function()
		node:Destroy()
	end)
end

Net.On(RoundNet.Message, function(data)
	createMessage(data.Text, data.Color)
end)

Net.On(RoundNet.Points, function(data)
	local popup = Gui.Spawn("UI.PlayerPoints", n("PlayerPoints"))
	popup:Need("Frame.Title"):SetText(string.format("+%dP Awarded%s", data.Amount, plain(data.Text)))
	task.delay(8, function()
		popup:Destroy()
	end)
end)

local abilityNodes = {}

local function clearAbilities()
	for _, entry in abilityNodes do
		entry.node:Destroy()
	end
	abilityNodes = {}
	abilityTip:Hide()
end

local function press(name: string)
	if not Net.Budget or Net.Budget() <= 0 then return end
	if _G.IsKiller then
		if name == "Slash" then Net.Send(RoundNet.Attack, { Pressed = true })
		elseif name == "Reach" then Net.Send(RoundNet.Lunge, { Pressed = true })
		else Net.Send(RoundNet.Ability, { Name = name }) end
	elseif name == "Block" then
		Net.Send(RoundNet.Block, { Down = true })
	else
		Net.Send(RoundNet.Ability, { Name = name })
	end
end

local function addAbility(name: string, display: string, key: string, slot: string, iconId: string?, tip: string?)
	local node = Gui.Spawn("Ability.AbilityTemplate", abilitiesFolder)
	node:Need("Input"):SetText(key)
	node:Need("Title"):SetText(display)
	node:Need("Cooldown"):Hide()
	node:Need("CooldownLabel"):Hide()
	node:Need("Icon"):SetImage(iconId)
	node:OnClick(function()
		press(name)
	end)
	table.insert(abilityNodes, { node = node, slot = slot, name = name, shown = false, text = "", tip = tip })
end

local SLOT = { Adrenaline = "adrenaline", Block = "block" }

local function buildKillerAbilities()
	clearAbilities()
	local K = Config.KILLER
	addAbility("Slash", "Slash", "M1", "stab", AbilityConfig.Swing and AbilityConfig.Swing.PursuerIcon, "Slash forwards.")
	addAbility("Reach", "Reach", K.LUNGE.KEY, "lunge", AbilityConfig.Cleave and AbilityConfig.Cleave.Icon, "Lunge forwards.")
	addAbility("Boomerang", "Boomerang", K.BOOMERANG.KEY, "boomerang", nil, "Throw a boomerang.")
end

local function buildSurvivorAbilities(a1: string, a2: string)
	clearAbilities()
	for index, name in { a1, a2 } do
		local config = AbilityConfig[name]
		if name ~= "" and config then
			addAbility(name, config.DisplayName or name, if index == 1 then "Q" else "E", SLOT[name] or name, config.Icon, config.Tip)
		end
	end
end

Net.On(RoundNet.Loadout, function(data)
	_G.Loadout = { data.A1, data.A2 }
	buildSurvivorAbilities(data.A1, data.A2)
end)

local selection = n("AbilitySelection")
local deckNodes = {}
local selectionToken = 0

local function closeSelection()
	selectionToken += 1
	selection:Hide()
	for _, deck in deckNodes do deck:Destroy() end
	deckNodes = {}
end

Net.On(RoundNet.Offer, function(data)
	closeSelection()
	local token = selectionToken
	selection:Show()
	local letters = n("AbilitySelection.Letters")
	letters:DestroyChildren()
	local template = n("AbilitySelection.LetterTemplate")
	task.spawn(function()
		local line = "May one of these blessings prolong your fate?"
		for i = 1, #line do
			if token ~= selectionToken then return end
			local letter = template:Clone(letters)
			letter:Need("Label"):SetText(string.sub(line, i, i))
			task.wait(0.01)
		end
	end)

	local frame = n("AbilitySelection.Frame")
	local decks = { data.D1, data.D2, data.D3 }
	for index, csv in decks do
		local first, second = string.match(csv, "([^,]+),([^,]+)")
		local deck = Gui.Spawn("UI.DeckTemplate", frame)
		deck:Need("Frame.Title"):SetText("DECK " .. index)
		local label = deck:Need("Frame.Label")
		label:SetText(string.format("(%s and %s)", first or "?", second or "?"))
		label:Show()
		deck:Need("Frame.Ability1"):SetImage(AbilityConfig[first or ""] and AbilityConfig[first].Icon)
		deck:Need("Frame.Ability2"):SetImage(AbilityConfig[second or ""] and AbilityConfig[second].Icon)
		deck:Need("Frame.Action"):OnClick(function()
			if token ~= selectionToken then return end
			Net.Send(RoundNet.Pick, { Deck = index })
			createMessage("Chose <font color='#FF4043'>Deck " .. index .. "</font>", "#C3C3C3")
			closeSelection()
		end)
		table.insert(deckNodes, deck)
	end
	task.spawn(function()
		local timer = n("AbilitySelection.Timer")
		for left = 15, 0, -1 do
			if token ~= selectionToken then return end
			timer:SetText(left .. "s")
			task.wait(1)
		end
	end)
end)

local results = n("Results")
local function countUp(label, target: number, suffix: string?, asTime: boolean?)
	local value = 0
	label:SetTextColor("#99FFF0")
	while value < target do
		value = math.min(target, value + math.max(1, math.floor(target / 25)))
		label:SetText(if asTime then string.format("%d:%02d", value // 60, value % 60) else value .. (suffix or ""))
		task.wait(0.03)
	end
	if asTime and target == 0 then label:SetText("0:00") end
	label:SetTextColor(if suffix == "P" then "#FF3A2C" else "#FFFFFF")
end

Net.On(RoundNet.Results, function(data)
	resultsOpen = true
	_G.MenuOpen = true
	roundUI:Hide()
	sideTab:Hide()
	closeSelection()
	results:Show()
	local stat = n("Results.Frame.Stats")
	for _, key in { "Kills", "Damage", "Points", "Time", "Map" } do
		stat:Need(key .. ".Value"):SetText("...")
	end
	local info = n("Results.Frame.GenInfo")
	info:Need("PlayerName"):SetText(data.PlayerName)
	info:Need("Character"):SetText(data.Character)
	local mapData = Maps[data.MapIndex]
	info:Need("MapIcon"):SetImage(mapData and mapData.Icon)
	local title = info:Need("Title")
	if data.Winner == "Survivor" then
		title:SetText("SURVIVORS WON!!!")
		title:SetTextColor("#FFFF00")
	elseif data.Winner == "Dienation" then
		title:SetText("LAST KILLER STANDING!")
		title:SetTextColor("#FFFF00")
	else
		title:SetText("THE KILLER WON...")
		title:SetTextColor("#FF0000")
	end
	local action = n("Results.Frame.Buttons.Action")
	action:Hide()
	local closed = false
	local function close()
		if closed then return end
		closed = true
		results:Hide()
		resultsOpen = false
		_G.MenuOpen = false
		if not (state.Phase == "Countdown" or state.Phase == "Playing") then sideTab:Show() end
	end
	action:OnClick(close)
	task.spawn(function()
		task.wait(1.25)
		stat:Need("Map.Value"):SetText(data.Map ~= "" and data.Map or "???")
		countUp(stat:Need("Kills.Value"), data.Kills)
		countUp(stat:Need("Damage.Value"), data.Damage)
		countUp(stat:Need("Points.Value"), data.Points, "P")
		countUp(stat:Need("Time.Value"), data.Time, nil, true)
		action:Show()
		task.wait(Config.ROUND.RESULT_TIME)
		close()
	end)
end)

local DEATH_LINES = {
	"Died of Death.", "Sadly passed away of Death.", "Was diagnosed with Death.",
	"Is no longer with us, the cause is \"Death\".", "Rest in Peace, Dying of Death is unfortunate.",
	"Death wanted them to Die.", "They were a good civilian, sadly Died of Death.", "Contracted a severe case of death.", "Met Death.",
}
local deathScreen = n("DeathScreen")
Net.On(RoundNet.Death, function(data)
	deathScreen:Need("Title"):SetText("IN MEMORY OF " .. string.upper(localName()))
	deathScreen:Need("Label"):SetText(if data.ByKiller then "\"AHHH FRESH MEAT!\"" else DEATH_LINES[math.random(1, #DEATH_LINES)])
	deathScreen:Show()
	task.delay(6, function()
		deathScreen:Hide()
	end)
end)

Net.On(RoundNet.TeamDeath, function()
	local fade = n("Fade")
	fade:SetBackground("#FF3434", 0.35)
	fade:Show()
	task.delay(0.6, function()
		fade:Hide()
	end)
end)

local gamemodeBanner = n("Gamemode")
Net.On(RoundNet.Gamemode, function(data)
	local title, bio = gamemodeBanner:Need("Gamemode"), gamemodeBanner:Need("Bio")
	gamemodeBanner:Show()
	bio:SetText("Choosing gamemode\n\n...")
	title:SetText("???")
	task.spawn(function()
		task.wait(1)
		local wait, index = 0.05, 0
		for step = 0, 25 do
			index = index % #Gamemodes.Reel + 1
			title:SetText(string.upper(Gamemodes.Reel[index]))
			if step >= 20 then wait += 0.05 elseif step >= 10 then wait += 0.02 end
			task.wait(wait)
		end
		title:SetText(string.upper(data.Name))
		bio:SetText(Gamemodes.Info[data.Name] or "No information for this gamemode!")
		task.wait(8)
		gamemodeBanner:Hide()
	end)
end)

local intro = n("KillerIntro")
local function playKillerIntro(killerName: string)
	local display = intro:Need("Display")
	display:Need("Title"):SetText(killerName)
	display:Need("Killer"):SetText(string.upper(JeffConfig.DisplayName))
	intro:Show()
	task.delay(5, function()
		intro:Hide()
	end)
end

local panels = { Spectate = n("SideTab.Spectate"), Settings = n("SideTab.Settings"), Credits = n("SideTab.Credits") }
local function openPanel(name: string?)
	for key, panel in panels do
		panel:SetVisible(key == name and not panel:IsVisible())
	end
	_G.Spectating = panels.Spectate:IsVisible()
end

local spectateIndex = 1
local function refreshSpectate()
	local count = #team.Names
	local frame = n("SideTab.Spectate.Frame")
	if count == 0 then
		frame:Need("Title"):SetText("Nobody to spectate")
		frame:Need("Health"):SetText("")
		return
	end
	spectateIndex = ((spectateIndex - 1) % count) + 1
	frame:Need("Title"):SetText(team.Names[spectateIndex])
	frame:Need("Health"):SetText((team.Health[spectateIndex] or "0") .. " HP")
	frame:Need("Label"):SetText(if team.Killer ~= "" then ("Killer: " .. team.Killer) else "")
end
n("SideTab.Spectate.Frame.Buttons.Next"):OnClick(function() spectateIndex += 1; refreshSpectate() end)
n("SideTab.Spectate.Frame.Buttons.Prev"):OnClick(function() spectateIndex -= 1; refreshSpectate() end)
n("SideTab.Spectate.Frame.Buttons.Ghost"):Hide()

Net.On(RoundNet.Team, function(data)
	local function split(text: string)
		local out = {}
		for part in string.gmatch(text, "[^,]+") do table.insert(out, part) end
		return out
	end
	team = { Names = split(data.Names), Health = split(data.Health), Alive = split(data.Alive), Killer = data.Killer }
	if panels.Spectate:IsVisible() then refreshSpectate() end
end)

local creditsList = n("SideTab.Credits.Frame.ScrollingFrame")
for _, entry in Credits do
	local row = Gui.Spawn("UI.Credits.Template", creditsList)
	row:Need("Title"):SetText(entry.Name)
	row:Need("Bio"):SetText(plain(entry.Bio))
	row:Need("Icon"):SetImage(entry.Icon)
	if entry.Background then row:Need("Background"):Show() end
end

local settingsList = n("SideTab.Settings.Frame.ScrollingFrame")
local settingsTitle = n("SideTab.Settings.Frame.Title")
local settingRows = {}
local currentCategory = "Preferences"

local function applySetting(name: string, value: boolean)
	settingValues[name] = value
	_G.GameSettings[name] = value
	if name == "AFK" or name == "KindMode" then
		Net.Send(RoundNet.Setting, { Name = name, Value = value })
	end
	n("SideTab.Buttons.Folder.AFK"):SetVisible(settingValues.AFK == true)
end

local function showCategory(category: string)
	currentCategory = category
	settingsTitle:SetText(category)
	for _, row in settingRows do
		row.node:SetVisible(row.category == category)
	end
end

for name, setting in SettingsConfig.Settings do
	settingValues[name] = setting.OnByDefault == true and name ~= "Hitboxes"
	_G.GameSettings[name] = settingValues[name]
	local row = Gui.Spawn("UI.Settings.Template", settingsList)
	row:Need("Title"):SetText(setting.Title)
	row:Need("Bio"):SetText(setting.Bio)
	local action = row:Need("Action")
	local function paint()
		action:SetBackground(if settingValues[name] then "#2E7D32" else "#8B1A1A", 1)
	end
	paint()
	action:OnClick(function()
		applySetting(name, not settingValues[name])
		paint()
	end)
	table.insert(settingRows, { node = row, category = setting.Category, order = setting.LayoutOrder })
end
local categoryHolder = n("SideTab.Settings.Frame.Buttons")
for _, category in SettingsConfig.Categories do
	local button = Gui.Spawn("UI.Settings.Button", categoryHolder)
	button:Need("Title"):SetText(category)
	button:OnClick(function() showCategory(category) end)
end
showCategory(currentCategory)
n("SideTab.Buttons.Folder.AFK"):Hide()

local shop = n("Shop")
local shopKillers, shopSkins, shopInfo = n("Shop.Killers"), n("Shop.Skins"), n("Shop.InfoFrame")
local selectedKiller = Killers[1]
local selectedSkin = nil
local killerCards, skinCards = {}, {}

local function ownedSet(csv: string?)
	local set = {}
	for key in string.gmatch(csv or "", "[^,]+") do set[key] = true end
	return set
end

local function cash(): number
	return (profile and profile.Souls) or stats.Points or 0
end

local function refreshShopCash()
	n("Shop.Killers.Frame.TitleFrame.Cash"):SetText(tostring(cash()) .. "P")
	n("Shop.Skins.Frame.TitleFrame.Cash"):SetText(tostring(cash()) .. "P")
end

local function selectKiller(entry)
	selectedKiller = entry
	local info = n("Shop.Killers.Info")
	info:Need("Title"):SetText(entry.Data.Name or entry.Id)
	info:Need("Bio"):SetText(plain(entry.Data.Quote) .. (if entry.Playable then "" else "\n\n(No Luduvo character yet)"))
end

local function buildKillerCards()
	local list = n("Shop.Killers.Frame.ScrollingFrame")
	for _, card in killerCards do card:Destroy() end
	killerCards = {}
	for _, entry in Killers do
		local card = Gui.Spawn("Shop.Template", list)
		card:Need("Frame.Title"):SetText(if entry.LuduvoCharacter then entry.LuduvoCharacter else entry.Id)
		card:Need("Frame.Cost"):SetText(if entry.Playable then "FREE!" else "LOCKED")
		card:Need("Frame.Cost"):Show()
		card:Need("Frame.Icon"):SetImage(entry.Data.Icon)
		if entry.Playable then card:Need("Frame.Equipped"):Show() end
		card:OnClick(function() selectKiller(entry) end)
		table.insert(killerCards, card)
	end
end

local function skinList()
	local list = {}
	local ownedJeff, ownedDan = ownedSet(profile and profile.OwnedJeff), ownedSet(profile and profile.OwnedDan)
	for _, skin in JeffConfig.Skins do
		table.insert(list, { character = "Jeff", skin = skin, owned = ownedJeff[skin.Id] == true, equipped = profile and profile.EquippedJeff == skin.Id })
	end
	for _, skin in DanConfig.Skins do
		table.insert(list, { character = "Dan", skin = skin, owned = ownedDan[skin.Id] == true, equipped = profile and profile.EquippedDan == skin.Id })
	end
	return list
end

local function describeSkin(item)
	local info = n("Shop.Skins.Info")
	info:Need("Title"):SetText(item.character .. ": " .. item.skin.DisplayName)
	local state_ = if item.equipped then "EQUIPPED" elseif item.owned then "Press the button to equip" else ("Costs " .. item.skin.Price .. "P - press the button to buy")
	info:Need("Bio"):SetText(state_)
end

local function buildSkinCards()
	local list = n("Shop.Skins.Frame.ScrollingFrame")
	for _, card in skinCards do card:Destroy() end
	skinCards = {}
	for _, item in skinList() do
		local card = Gui.Spawn("Shop.Template", list)
		card:Need("Frame.Title"):SetText(item.character .. " - " .. item.skin.DisplayName)
		card:Need("Frame.Cost"):SetText(if item.owned then "OWNED" else (item.skin.Price .. "P"))
		card:Need("Frame.Cost"):Show()
		if item.equipped then card:Need("Frame.Equipped"):Show() end
		card:OnClick(function()
			selectedSkin = item
			describeSkin(item)
		end)
		table.insert(skinCards, card)
	end
end

n("Shop.Skins.Info.Buttons.Action"):OnClick(function()
	local item = selectedSkin
	if not item then return end
	Net.Send(RoundNet.ShopAction, { Action = if item.owned then "Equip" else "Buy", Character = item.character, Skin = item.skin.Id })
end)

local function showShopView(view)
	shopKillers:SetVisible(view == "Killers")
	shopSkins:SetVisible(view == "Skins")
	shopInfo:SetVisible(view == "Info")
	n("Shop.Confirm"):Hide()
	refreshShopCash()
end

local function openShop()
	shop:Show()
	_G.MenuOpen = true
	buildKillerCards()
	selectKiller(selectedKiller)
	showShopView("Killers")
end
local function closeShop()
	shop:Hide()
	if not resultsOpen then _G.MenuOpen = false end
end

n("Shop.Killers.Frame.Buttons.Robux"):Hide()
n("Shop.Killers.Frame.Buttons.Back"):OnClick(closeShop)
n("Shop.Skins.Frame.Buttons.Back"):OnClick(function() showShopView("Killers") end)
n("Shop.InfoFrame.Frame.Buttons.Back"):OnClick(function() showShopView("Killers") end)
n("Shop.Killers.Info.Buttons.Skins"):OnClick(function()
	buildSkinCards()
	showShopView("Skins")
end)
n("Shop.Killers.Info.Buttons.Info"):OnClick(function()
	local entry, scroll = selectedKiller, n("Shop.InfoFrame.Frame.ScrollingFrame")
	scroll:Need("KillerName"):SetText(entry.Data.Name or entry.Id)
	local lines = {}
	for _, ability in entry.Data.Abilities or {} do table.insert(lines, ability) end
	scroll:Need("Stats"):SetText(string.format("Health: %s\nWalk: %s  Sprint: %s", tostring(entry.Data.Health), tostring(entry.Data.WalkSpeed), tostring(entry.Data.SprintSpeed)))
	local info = entry.Data.CharacterInformation
	scroll:Need("Description"):SetText(plain(info and info[1] and info[1].Text))
	scroll:Need("Passive"):SetText(plain(info and info[2] and info[2].Text))
	showShopView("Info")
end)
n("Shop.Killers.Info.Buttons.Action"):OnClick(function()
	if selectedKiller.Playable then
		createMessage("Jeff is already your killer.", "#C3C3C3", 3)
	else
		createMessage(selectedKiller.Id .. " has no Luduvo character yet.", "#FF4043", 3)
	end
end)

shop:Hide()
shopSkins:Hide()
shopInfo:Hide()
n("Shop.Confirm"):Hide()

local sideButtons = n("SideTab.Buttons")
sideButtons:Need("Shop"):OnClick(function() openShop() end)
sideButtons:Need("Spectate"):OnClick(function() openPanel("Spectate"); refreshSpectate() end)
sideButtons:Need("Settings"):OnClick(function() openPanel("Settings") end)
sideButtons:Need("Credits"):OnClick(function() openPanel("Credits") end)

_G.OnProfile = function(data)
	profile = data
	refreshShopCash()
	if shop:IsVisible() and shopSkins:IsVisible() then buildSkinCards() end
end
if profile then _G.OnProfile(profile) end

Net.On(RoundNet.Stats, function(data)
	stats = data
	settingValues.AFK = data.AFK
	settingValues.KindMode = data.KindMode
	n("SideTab.Buttons.Folder.AFK"):SetVisible(data.AFK == true)
	refreshShopCash()
end)

local loading = n("Loading")
loading:Show()
n("Loading.Proceed"):OnClick(function()
	loading:Hide()
	_G.MenuOpen = false
end)

local function applyState(s)
	state = s
	local inRound = s.Phase == "Countdown" or s.Phase == "Playing"
	local active = inRound and (s.Role == "Killer" or s.Role == "Survivor")
	roundUI:SetVisible(active)
	if not resultsOpen then sideTab:SetVisible(not active) end
	if active then
		panels.Spectate:Hide(); panels.Settings:Hide(); panels.Credits:Hide()
		_G.Spectating = false
		closeShop()
	end
	if (s.Phase == "Countdown") and lastPhase ~= "Countdown" and (s.Role == "Killer" or s.Role == "Survivor") then
		results:Hide(); resultsOpen = false
		playKillerIntro(s.KillerName)
		if s.Role == "Killer" then buildKillerAbilities() else clearAbilities() end
	end
	if not inRound and lastPhase ~= s.Phase and (s.Phase == "Waiting" or s.Phase == "Intermission") then
		clearAbilities()
		closeSelection()
	end
	lastPhase, lastRole = s.Phase, s.Role
end
_G.OnRoundState = applyState
applyState(state)

local hpBar, hpLabel = n("RoundUI.PlayerUI.HealthBar.Bar"), n("RoundUI.PlayerUI.HealthBar.Label")
n("RoundUI.PlayerUI.StaminaBar"):Hide()
local boardTimer = 0
local lastHp = -1

local function refreshLeaderstats()
	local list = n("Leaderstats.List.ScrollingFrame")
	for _, name in { "LobbyTeam", "SurvivorsTeam", "KillerTeam" } do
		local header = list:Find(name)
		if header then header:Hide() end
	end
	for index = #list.kids, 1, -1 do
		local kid = list.kids[index]
		if kid.name == "ListTemplate" then kid:Destroy() end
	end
	local me = localName()
	local ok, players = pcall(function() return Players.All() end)
	if not ok then return end
	for _, player in players do
		local okName, name = pcall(function() return player.Name end)
		if okName then
			local row = Gui.Spawn("UI.ListTemplate", list)
			row:Need("Title"):SetText(name)
			row:Need("Points"):SetText(if name == me then tostring(cash()) else "")
			row:Need("KillerChance"):SetText(if name == me then tostring(stats.KillerChance or 0) else "")
		end
	end
end
n("Leaderstats"):Show()
n("Leaderstats.Close"):OnClick(function()
	local list = n("Leaderstats.List")
	list:SetVisible(not list:IsVisible())
end)

function Update(dt)
	local isKiller = _G.IsKiller == true
	local maxHp = if (state.MaxHealth or 0) > 0 then state.MaxHealth elseif isKiller then Config.KILLER.MAX_HEALTH else Config.DAMAGE.MAX_HEALTH
	local hp = math.floor((1 - (_G.MyDamage or 0)) * maxHp + 0.5)
	if hp ~= lastHp then
		lastHp = hp
		fill(hpBar, hp / maxHp)
		hpLabel:SetText(hp .. "/" .. maxHp)
	end

	local cooldowns = _G.Cooldowns or {}
	for _, entry in abilityNodes do
		local left = cooldowns[entry.slot] or 0
		local text = if left > 0.05 then (math.ceil(left) .. "s") else ""
		if text ~= entry.text then
			entry.text = text
			local label, cover = entry.node:Need("CooldownLabel"), entry.node:Need("Cooldown")
			label:SetText(text)
			label:SetVisible(text ~= "")
			cover:SetVisible(text ~= "")
		end
	end

	boardTimer -= dt
	if boardTimer <= 0 then
		boardTimer = 2
		refreshLeaderstats()
	end
end
