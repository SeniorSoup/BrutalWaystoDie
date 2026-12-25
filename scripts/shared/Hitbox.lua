local Config = require("./Config")
local Engine = require("./Engine")

local Hitbox = {}

function Hitbox.forward(yaw)
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function boxCenter(attacker, box)
	local position = Engine.position(attacker)
	if not position then
		return nil
	end
	return position + Hitbox.forward(Engine.yaw(attacker)) * (box.Z / 2)
end

local function physicsTouches(attacker, target, box)
	local center = boxCenter(attacker, box)
	if not center then
		return false, nil
	end

	local yaw = Engine.yaw(attacker)
	local rotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0))

	local ok, overlaps = pcall(function()
		return Physics.OverlapBox(center, box, rotation, { Include = { target } })
	end)
	if not ok or type(overlaps) ~= "table" then
		return false, center, false
	end

	return #overlaps > 0, center, true
end

function Hitbox.touchesAt(origin, yaw, target, box)
    local targetPosition = Engine.position(target)
    if not origin or not targetPosition then
        return nil
    end
    local center = origin + Hitbox.forward(yaw) * (box.Z / 2)
    local rotation = Rotation.fromEuler(Vector3.new(0, math.deg(yaw), 0))
    local ok, overlaps = pcall(function()
        return Physics.OverlapBox(center, box, rotation, { Include = { target } })
    end)
    if ok and type(overlaps) == "table" then
        if #overlaps > 0 then
            return (targetPosition - origin).Magnitude
        end
        return nil
    end

    local offset = targetPosition - origin
    local ahead = offset:Dot(Hitbox.forward(yaw))
    local side = offset:Dot(Vector3.new(math.cos(yaw), 0, -math.sin(yaw)))
    local radius = Config.HITBOX.BODY.X / 2
    if ahead >= -radius and ahead <= box.Z + radius
        and math.abs(side) <= box.X / 2 + radius
        and math.abs(offset.Y) <= (box.Y + Config.HITBOX.BODY.Y) / 2 then
        return Vector3.new(offset.X, 0, offset.Z).Magnitude
    end
    return nil
end

function Hitbox.touches(attacker, target, box)
	local a, b = Engine.position(attacker), Engine.position(target)
	if not a or not b then
		return nil
	end

	local queried, _, queryAvailable = physicsTouches(attacker, target, box)
	if queryAvailable then
		if queried then
			return (b - a).Magnitude
		end
		return nil
	end

	local yaw = Engine.yaw(attacker)
	local offset = b - a
	local ahead = offset:Dot(Hitbox.forward(yaw))
	local side = offset:Dot(Vector3.new(math.cos(yaw), 0, -math.sin(yaw)))
	local radius = Config.HITBOX.BODY.X / 2
	if ahead >= -radius and ahead <= box.Z + radius
		and math.abs(side) <= box.X / 2 + radius
		and math.abs(offset.Y) <= (box.Y + Config.HITBOX.BODY.Y) / 2 then
		return Vector3.new(offset.X, 0, offset.Z).Magnitude
	end
	return nil
end

function Hitbox.measure(attacker, target)
	local a, b = Engine.position(attacker), Engine.position(target)
	if not a or not b then
		return nil
	end
	local yaw = Engine.yaw(attacker)
	local offset = b - a
	return {
		ahead = offset:Dot(Hitbox.forward(yaw)),
		side = offset:Dot(Vector3.new(math.cos(yaw), 0, -math.sin(yaw))),
		up = offset.Y,
	}
end

return Hitbox
