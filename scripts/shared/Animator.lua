local ClipPlayer = require("./ClipPlayer")
local Roles = require("./Roles")
local Weapons = require("./Weapons")
local Props = require("./Props")

local Animator = {}
local bodies = {}

local FADE = { Idle = 0.16, Walk = 0.16, Sprint = 0.12, Jump = 0.08, Falling = 0.22 }

local PHASE = { Walk = 0, Sprint = 0 }

local function gait(character, P)
	local walkSpeed = P.WALK_SPEED
	if character:Has(Component.Locomotion) then
		local locomotion = character.Locomotion
		if locomotion then
			walkSpeed = locomotion.WalkSpeed
		end
	end
	if walkSpeed >= P.WALK_SPEED + (P.SPRINT_SPEED - P.WALK_SPEED) * 0.3 then
		return "Sprint"
	end
	return "Walk"
end

function Animator.update(character, dt, velocity, grounded, heading, locked, role, act, hurt)
	if dt <= 0 then
		return
	end

	role = if role == "Killer" then "Killer" else "Survivor"
	local P = Roles.get(role)
	local set = if role == "Survivor" and hurt then "Hurt" else role
	local clips = ClipPlayer.clipsFor(set)
	local NOMINAL = P.NOMINAL

	local body = bodies[character]
	if body and body.role ~= role then
		if body.hadKnife then
			Weapons.release(character)
		end
		body = nil
	end
	if not body then
		body = { role = role, set = set, clip = "Idle", time = 0, fade = 1, shown = ClipPlayer.sample("Idle", 0, set), air = 0, idle = true, yawOff = 0 }
		bodies[character] = body
	end
	if body.set ~= set then
		body.set = set
		body.from = body.shown
		body.fade = 0
	end

	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	body.air = if grounded then 0 else body.air + dt

	local yaw = heading or math.rad(character.Rotation:ToEuler().Y)
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local toward = velocity:Dot(forward)
	local aside = velocity:Dot(right)
	if locked == false then
		toward, aside = speed, 0
	end

	local smooth = P.TP_TURN_SMOOTH
	if locked ~= true and smooth > 0 then
		if body.yaw then
			local delta = (yaw - body.yaw + math.pi) % (2 * math.pi) - math.pi
			body.yawOff = math.clamp(body.yawOff - delta, -math.pi, math.pi)
		end
		body.yawOff *= math.exp(-smooth * dt)
	else
		body.yawOff *= math.exp(-30 * dt)
	end
	body.yaw = yaw

	if body.idle then
		if speed > P.IDLE_EXIT_SPEED then
			body.idle = false
		end
	elseif speed < P.IDLE_ENTER_SPEED then
		body.idle = true
	end

	local mode = gait(character, P)
	local clip
	if not grounded then
		clip = if body.air < 0.36 and velocity.Y > 0 then "Jump" else "Falling"
	elseif body.idle then
		clip = "Idle"
	else
		clip = mode
	end

	if clip ~= body.clip then
		local carried = 0
		if PHASE[clip] and PHASE[body.clip] then
			local phase = (body.time / clips[body.clip].length + PHASE[body.clip]) % 1
			carried = ((phase - PHASE[clip]) % 1) * clips[clip].length
		end
		body.from = body.shown
		body.fade = 0
		body.time = carried
		body.clip = clip
		body.rate = nil
		body.theta = nil
	end

	local rate = if clip == "Jump" then 1.4 else 1
	local nominal = NOMINAL[clip]
	local theta = 0
	if nominal then
		local backing = toward < -0.25 * speed
		if locked == nil then
			body.back = if backing then (body.back or 0) + dt else 0
			backing = body.back > 0.3
		end
		body.sign = if backing then -1 else 1
		local sign = body.sign

		local target = if speed < 1 then 0 else math.atan2(-aside * sign, toward * sign)
		target = math.clamp(target, -math.pi / 4, math.pi / 4)
		body.theta = body.theta or target
		local diff = (target - body.theta + math.pi) % (2 * math.pi) - math.pi
		body.theta += diff * (1 - math.exp(-14 * dt))
		theta = body.theta

		local speedRate = if speed < 1 then 0 else math.clamp(speed / nominal, P.MIN_RATE, P.MAX_RATE) * sign
		body.rate = body.rate or speedRate
		body.rate += (speedRate - body.rate) * (1 - math.exp(-24 * dt))
		rate = body.rate

		local side = if speed < 1 then 0 else math.abs(aside) / speed
		local weight = math.clamp((math.min(side, math.sqrt(0.5)) - 0.5) / 0.45, 0, 1)
		body.side = (body.side or 0) + (weight - (body.side or 0)) * (1 - math.exp(-10 * dt))
	else
		body.theta = nil
		body.back = 0
	end

	body.time += dt * rate
	local pose = ClipPlayer.sample(clip, body.time, set)
	if nominal then
		local phase = body.time / clips[clip].length * 2 * math.pi
		pose = ClipPlayer.strafe(pose, theta, body.side or 0, phase)
	end

	body.fade = math.min(1, body.fade + dt / FADE[clip])
	if body.from and body.fade < 1 then
		local u = body.fade
		pose = ClipPlayer.mix(body.from, pose, u * u * (3 - 2 * u))
	else
		body.from = nil
	end

	body.shown = pose

	local pitch = if grounded then -math.rad(P.LEAN_FORWARD) * math.clamp(toward / P.SPRINT_SPEED, -0.4, 1) else 0
	local roll = if grounded then -math.rad(P.LEAN_SIDE) * math.clamp(aside / P.WALK_SPEED, -1, 1) else 0
	local ease = 1 - math.exp(-6 * dt)
	body.pitch = (body.pitch or 0) + (pitch - (body.pitch or 0)) * ease
	body.roll = (body.roll or 0) + (roll - (body.roll or 0)) * ease

	local lean = ClipPlayer.qmul({ math.sin(body.pitch / 2), 0, 0, math.cos(body.pitch / 2) },
		{ 0, 0, math.sin(body.roll / 2), math.cos(body.roll / 2) })
	local turnTarget = 0
	if NOMINAL[clip] and speed >= 1 then
		local dir = if aside > 0 then 1 else -1
		turnTarget = -math.rad(P.STRAFE_TURN) * dir * (body.sign or 1) * (body.side or 0)
	end
	body.turn = (body.turn or 0) + (turnTarget - (body.turn or 0)) * (1 - math.exp(-10 * dt))
	local totalTurn = body.turn + body.yawOff
	local yawQ = { 0, math.sin(totalTurn / 2), 0, math.cos(totalTurn / 2) }

	if act ~= body.act then
		body.act, body.actTime = act, 0
	end
	local posed, acting = pose, false
	if act then
		body.actTime += dt
		posed, acting = ClipPlayer.overlay(pose, act.anim, body.actTime)
	end

	local leaned = table.clone(posed)
	leaned.Torso = { p = posed.Torso.p, q = ClipPlayer.qmul(yawQ, ClipPlayer.qmul(lean, posed.Torso.q)) }
	if _G.FirstPersonCharacter == character and not acting then
		leaned = ClipPlayer.viewArms(leaned)
	end
	ClipPlayer.apply(character, leaned)

	Props.update(character, act and act.anim, if act then body.actTime else 0, leaned.Torso)

	if role == "Killer" then
		local actName = act and act.anim
		local kp, kq, away = ClipPlayer.knifePose(clip, body.time, actName, if act then body.actTime else 0)
		if away then
			Weapons.hide(character, "Knife")
		else
			local torso = leaned.Torso
			Weapons.place(character, "Knife", torso.p + ClipPlayer.rotate(torso.q, kp),
				ClipPlayer.euler(ClipPlayer.qmul(torso.q, kq)))
		end
	elseif body.hadKnife then
		Weapons.release(character)
	end
	body.hadKnife = role == "Killer"
end

function Animator.remove(character)
	Props.remove(character)
	Weapons.release(character)
	bodies[character] = nil
end

return Animator
