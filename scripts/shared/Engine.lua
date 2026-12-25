
local Engine = {}
local warned = {}

local function warnOnce(key, message)
	if not warned[key] then
		warned[key] = true
		warn("Engine: " .. message)
	end
end

function Engine.isAlive(character)
	local ok, alive = pcall(function()
		return character:IsAlive()
	end)
	return ok and alive == true
end

function Engine.position(character)
	local ok, position = pcall(function()
		return character.Position
	end)
	if ok and position then
		return position
	end
	warnOnce("position", "could not read character.Position, fix Engine.position")
	return nil
end

function Engine.yaw(character)
	local ok, yaw = pcall(function()
		return math.rad(character.Rotation:ToEuler().Y)
	end)
	return if ok then yaw else 0
end

function Engine.nameOf(character)
	local ok, name = pcall(function()
		local player = Players.Of(character)
		return player and player.Name
	end)
	return if ok and type(name) == "string" then name else nil
end

function Engine.kill(character)
	local attempts = {
		function() character:Kill() end,
		function() character.Character:Kill() end,
		function() character.Health = 0 end,
		function() character.Character.Health = 0 end,
	}
	for _, attempt in attempts do
		if pcall(attempt) then
			return true
		end
	end
	warnOnce("kill", "no kill call worked, removing the character instead. Fix Engine.kill with the real call")
	return pcall(function() character:Destroy() end)
end

Engine.pushMode = nil
function Engine.push(character, direction, speed, dt, run)
	local position = Engine.position(character)
	if not position then
		return
	end
	if not run.start then
		run.start, run.t = position, 0
	end
	run.t += dt
	local mode = Engine.pushMode or "velocity"
	if mode == "velocity" and run.t >= 0.12 then
		local moved = (position - run.start):Dot(direction)
		if moved < speed * run.t * 0.35 then
			Engine.pushMode = "position"
			mode = "position"
			warnOnce("push", "velocity push had no effect, moving the position instead")
		end
	end
	if mode == "velocity" then
		pcall(function()
			local v = character.Velocity
			character.Velocity = Vector3.new(direction.X * speed, if v then v.Y else 0, direction.Z * speed)
		end)
	else
		pcall(function()
			character.Position = position + direction * speed * dt
		end)
	end
end

return Engine
