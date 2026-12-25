local Config = require("../shared/Config")
local Teleport = require("../shared/Teleport")

local warned = false
local held = false

local function release()
	if held then
		held = false
		_G.MenuCamActive = false
		pcall(function()
			local orbit = World.Viewport.Camera.CameraOrbit
			if orbit then
				orbit.Active = true
			end
		end)
	end
end

_G.MenuCamActive = false

function Update(dt)
	if _G.CutsceneActive then
		release()
		return
	end
	if not _G.MenuOpen then
		release()
		return
	end
	local block = Teleport.find(Config.SPAWNS.MENU_CAM, true)
	if not block then
		if not warned then
			warned = true
			warn("MenuCam: no part named '" .. Config.SPAWNS.MENU_CAM .. "' in the world, the menu uses the normal camera")
		end
		release()
		return
	end
	local ok = pcall(function()
		local camera = World.Viewport.Camera
		local orbit = camera.CameraOrbit
		if orbit then
			orbit.Active = false
		end
		camera.Position = block.Position
		camera.Rotation = block.Rotation
	end)
	if ok then
		held = true
		_G.MenuCamActive = true
	else
		release()
		if not warned then
			warned = true
			warn("MenuCam: could not move the camera, fix MenuCam.client")
		end
	end
end
