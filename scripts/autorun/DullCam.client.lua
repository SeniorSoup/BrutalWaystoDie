local Config = require("../shared/Config")

local H = Config.HURT
local overlay
pcall(function()
	local screen = World.Spawn({ UIRoot = true })
	screen.Parent = World.Viewport.Screen
	overlay = World.Spawn({
		Parent = screen,
		UIRect = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UIVector.fromScale(0.5, 0.5), Size = UIVector.fromScale(1, 1) },
		UIPanel = { Color = Color.fromHex(H.DULL_COLOR), Opacity = 0 },
		UIOrder = { ZIndex = 0 },
		UIHidden = true,
	})
end)

local shown = 0
local lastWritten = -1

function Update(dt)
	if not overlay then
		return
	end
	local state = _G.RoundState or {}
	local target = 0
	if state.Phase == "Playing" and state.Role == "Survivor" then
		local health = (1 - (_G.MyDamage or 0)) * Config.DAMAGE.MAX_HEALTH
		target = math.clamp((H.BELOW_HP - health) / H.BELOW_HP, 0, 1)
	end
	shown += (target - shown) * (1 - math.exp(-H.DULL_EASE * dt))
	if math.abs(shown - lastWritten) < 0.004 and not (shown == 0 and lastWritten ~= 0) then
		return
	end
	lastWritten = if shown < 0.004 then 0 else shown
	local opacity = if lastWritten == 0 then 0 else H.DULL_MAX * lastWritten
	pcall(function()
		overlay.UIPanel = { Color = Color.fromHex(H.DULL_COLOR), Opacity = opacity }
		overlay.UIHidden = opacity <= 0.005
	end)
end
