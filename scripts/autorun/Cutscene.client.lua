local scenes = {
	KillerIntro = require("../cutscenes/scenes/KillerIntro"),
	KillerOutro = require("../cutscenes/scenes/KillerOutro"),
}

local active = nil
local warned = {}
local function warnOnce(key, message)
	if not warned[key] then
		warned[key] = true
		warn("Cutscene: " .. message)
	end
end

local function findPart(name)
	local ok, part = pcall(function() return World.FindDescendant(name) end)
	return if ok then part else nil
end

local function release()
	active = nil
	_G.CutsceneActive = false
	pcall(function()
		local camera = World.Viewport.Camera
		if camera and camera.CameraOrbit then camera.CameraOrbit.Active = true end
	end)
end

_G.CutsceneActive = false
_G.PlayCutscene = function(name)
	local scene = scenes[name]
	if not scene or type(scene.Shots) ~= "table" then return false end
	if _G.MenuOpen then return false end
	local shots = {}
	for _, spec in scene.Shots do
		local part = findPart(spec.Part)
		if part then
			local ok, pos, rot = pcall(function() return part.Position, part.Rotation end)
			if ok and pos and rot then
				table.insert(shots, { Position = pos, Rotation = rot, Duration = math.max(0.1, spec.Duration or 1) })
			end
		else
			warnOnce(spec.Part, "missing camera marker '" .. spec.Part .. "'; that shot is skipped")
		end
	end
	if #shots == 0 then return false end
	local ok, camera, orbit = pcall(function()
		local c = World.Viewport.Camera
		return c, c.CameraOrbit
	end)
	if not ok or not camera then
		warnOnce("camera", "camera could not be accessed; cutscene skipped")
		return false
	end
	local startPos = camera.Position
	local startRot = camera.Rotation
	active = { Camera = camera, Orbit = orbit, Shots = shots, Index = 1, T = 0, From = startPos, FromRotation = startRot }
	if orbit then orbit.Active = false end
	_G.CutsceneActive = true
	return true
end

function Update(dt)
	local run = active
	if not run then return end
	if _G.MenuOpen then release(); return end
	local shot = run.Shots[run.Index]
	if not shot then release(); return end
	run.T += dt
	local alpha = math.clamp(run.T / shot.Duration, 0, 1)
	local eased = alpha * alpha * (3 - 2 * alpha)
	local ok = pcall(function()
		run.Camera.Position = run.From:Lerp(shot.Position, eased)
		run.Camera.Rotation = shot.Rotation
	end)
	if not ok then
		warnOnce("move", "camera movement failed; check camera properties in this Luduvo runtime")
		release()
		return
	end
	if alpha >= 1 then
		run.Index += 1
		run.T = 0
		run.From = shot.Position
		run.FromRotation = shot.Rotation
		if run.Index > #run.Shots then release() end
	end
end
