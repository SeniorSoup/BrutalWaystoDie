local Config = require("../shared/Config")

local freeType = Config.FREE_ROTATION_TYPE or Input.RotationType
local freeMouse = Input.MouseBehavior
local shiftLock = Config.SHIFT_LOCK
local mouseLocked = false
local warned = false

function Update(dt)
	if Config.SHIFT_LOCK_KEY and Input.WasPressed(Config.SHIFT_LOCK_KEY) then
		shiftLock = not shiftLock
	end

	local firstPerson = _G.FirstPersonCharacter ~= nil
	local wantLock = (shiftLock and not firstPerson) or (Config.FP_FACE_CAMERA and firstPerson)
	_G.CameraLocked = wantLock

	local target = if wantLock then "CameraRelative" else freeType
	if target == "CameraRelative" and not wantLock and not warned then
		warned = true
		warn("ShiftLock: engine default is CameraRelative, set Config.FREE_ROTATION_TYPE to turn shift lock off")
	end
	if target ~= nil and Input.RotationType ~= target then
		Input.RotationType = target
	end

	if Config.LOCK_MOUSE then
		local wantMouse = shiftLock and not firstPerson
		if wantMouse and Input.MouseBehavior ~= "LockCenter" then
			Input.MouseBehavior = "LockCenter"
			mouseLocked = true
		elseif not wantMouse and mouseLocked then
			mouseLocked = false
			if freeMouse ~= nil then
				Input.MouseBehavior = freeMouse
			end
		end
	end
end
