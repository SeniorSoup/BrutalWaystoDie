local Config = require("../shared/Config")
local SprintNet = require("../shared/SprintNet")

local stamina = 1
local held = { sprint = false, locked = false }
local sinceSent = 0

local function anyDown(keys)
	for _, key in keys do
		if Input.IsDown(key) then
			return true
		end
	end
	return false
end

Net.On(SprintNet.Stamina, function(data)
	stamina = data.Value
end)

local BAR_WIDTH = 0.6
local BAR_HEIGHT = 4
local shown = 1

local bar = nil
pcall(function()
	local screen = World.Spawn({ UIRoot = true })
	screen.Parent = World.Viewport.Screen
	bar = World.Spawn({
		UIRect = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UIVector.fromScale(0.5, 0.98),
			Size = UIVector.new(BAR_WIDTH, 0, 0, BAR_HEIGHT),
		},
		UIPanel = { Color = Color.fromHex("#FFFFFF"), Opacity = 1 },
	})
	bar.Parent = screen
end)

local function drawBar(dt)
	if not bar then
		return
	end
	shown += (stamina - shown) * (1 - math.exp(-15 * dt))
	pcall(function()
		bar.UIRect = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UIVector.fromScale(0.5, 0.98),
			Size = UIVector.new(BAR_WIDTH * shown, 0, 0, BAR_HEIGHT),
		}
		bar.UIHidden = shown <= 0.005
	end)
end

function Update(dt)
	local sprint = anyDown(Config.SPRINT_KEYS)
	local locked = _G.CameraLocked == true

	sinceSent += dt
	if sprint ~= held.sprint or locked ~= held.locked or sinceSent > 1 then
		if Net.Budget() > 0 and Net.Send(SprintNet.Input, { Sprint = sprint, Locked = locked }) then
			held.sprint = sprint
			held.locked = locked
			sinceSent = 0
		end
	end

	drawBar(dt)
end
