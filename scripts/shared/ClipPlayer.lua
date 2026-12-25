local Config = require("./Config")

local ClipPlayer = {}

ClipPlayer.PARTS = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local PARTS = ClipPlayer.PARTS

local clips = {
	Idle = require("./animations/survivor/SurvivorIdle2Anim"),
	Walk = require("./animations/survivor/SurvivorWalkAnim"),
	Jump = require("./animations/Jump"),
	Falling = require("./animations/Falling"),
	Sprint = require("./animations/survivor/SurvivorRunAnim"),
}
ClipPlayer.clips = clips

local hurtClips = table.clone(clips)
hurtClips.Idle = require("./animations/survivor/SurvivorHurtIdleAnim")
hurtClips.Walk = require("./animations/survivor/SurvivorHurtWalkAnim")
hurtClips.Sprint = require("./animations/survivor/SurvivorHurtRunAnim")
ClipPlayer.hurtClips = hurtClips

local killerClips = {
	Idle = require("./animations/jeff/IdleAnim"),
	Walk = require("./animations/jeff/WalkAnim"),
	Jump = require("./animations/killer/Jump"),
	Falling = require("./animations/killer/Falling"),
	Sprint = require("./animations/jeff/RunAnim"),
}
ClipPlayer.killerClips = killerClips

local actions = {
	KillerSlash = require("./animations/jeff/SlashAnim"),
	KillerSlash2 = require("./animations/jeff/SlashAnim"),
	KillerSlash3 = require("./animations/jeff/SlashAnim"),
	KillerHit = require("./animations/actions/KillerHit"),
	KillerStunnedAlt = require("./animations/actions/JeffStunnedAlt"),
	LungeWindup = require("./animations/jeff/LungeWindupAnim"),
	Lunge = require("./animations/jeff/LungeAnim"),
	Reach = require("./animations/jeff/LungeAnim"),
	KnifeToss = require("./animations/jeff/KnifeTossAnim"),
	Boomerang = require("./animations/jeff/KnifeTossAnim"),
	Rage = require("./animations/jeff/DeafeningRoarAnim"),
	Execution = require("./animations/jeff/ExecutionAnim"),
	ExecutionVictim = require("./animations/jeff/ExecutionVictimAnim"),
	Sword = require("./animations/actions/DanSword"),
	BlockIdle = require("./animations/actions/DanBlock"),
	BlockedSlash = require("./animations/actions/DanBlock"),
	Gum = require("./animations/actions/DanEatingGum"),
	Drink = require("./animations/actions/DanDrinkCan"),
	Swing = require("./animations/actions/DanSwing"),
}

local HOLD = { KillerHit = 2.05, KillerStunnedAlt = 1.5, Lunge = 0.5, Reach = 0.5, LungeWindup = 0, KnifeToss = 0, Boomerang = 0,
	Rage = 0.2, Sword = 0.2, Gum = 0.2, Drink = 0.2, BlockIdle = 0.2, BlockedSlash = 0.1 }

function ClipPlayer.overlay(pose, name: string, time: number)
	local clip = actions[name]
	if not clip or (not clip.loop and time > clip.length + (HOLD[name] or 0) + 0.12) then
		return pose, false
	end
	local weight = math.min(1, time / 0.08)
	if not clip.loop then
		weight = math.min(weight, (clip.length + (HOLD[name] or 0) + 0.12 - time) / 0.12)
	end
	local last = #clip.frames - 1
	local at = if clip.length > 0 then math.clamp(time / clip.length, 0, 1) * last else 0
	local frame = clip.frames[math.floor(at + 0.5) + 1]
	local out = table.clone(pose)
	for _, part in clip.parts do
		local o = (table.find(PARTS, part) - 1) * 7
		out[part] = {
			p = pose[part].p:Lerp(Vector3.new(frame[o + 1], frame[o + 2], frame[o + 3]), weight),
			q = ClipPlayer.slerp(pose[part].q, { frame[o + 4], frame[o + 5], frame[o + 6], frame[o + 7] }, weight),
		}
	end
	return out, true
end

function ClipPlayer.clipsFor(role)
	if role == "Killer" then
		return killerClips
	elseif role == "Hurt" then
		return hurtClips
	end
	return clips
end

function ClipPlayer.qmul(a, b)
	return { a[4] * b[1] + a[1] * b[4] + a[2] * b[3] - a[3] * b[2],
		a[4] * b[2] - a[1] * b[3] + a[2] * b[4] + a[3] * b[1],
		a[4] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[4],
		a[4] * b[4] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3] }
end
local qmul = ClipPlayer.qmul

function ClipPlayer.rotate(q, v)
	local x, y, z, w = q[1], q[2], q[3], q[4]
	local u = Vector3.new(x, y, z)
	local t = u:Cross(v) * 2
	return v + t * w + u:Cross(t)
end
local rotate = ClipPlayer.rotate

function ClipPlayer.euler(q)
	local x, y, z, w = q[1], q[2], q[3], q[4]
	local sin = math.clamp(2 * (w * x - y * z), -1, 1)
    if math.abs(sin) > 0.9999 then
		return Rotation.fromEuler(Vector3.new(math.deg(math.asin(sin)), math.deg(2 * math.atan2(y, w)), 0))
    end
	return Rotation.fromEuler(Vector3.new(math.deg(math.asin(sin)),
		math.deg(math.atan2(2 * (x * z + w * y), 1 - 2 * (x * x + y * y))),
		math.deg(math.atan2(2 * (x * y + w * z), 1 - 2 * (x * x + z * z)))))
end

local slerp
function ClipPlayer.slerp(a, b, u: number)
	return slerp(a, b, u)
end

slerp = function(a, b, u: number)
	local d = a[1] * b[1] + a[2] * b[2] + a[3] * b[3] + a[4] * b[4]
	local s = if d < 0 then -1 else 1
	d = math.abs(d)
	local ka, kb = 1 - u, u
	if d < 0.999 then
		local t = math.acos(d)
		local n = math.sin(t)
		ka, kb = math.sin(ka * t) / n, math.sin(kb * t) / n
	end
	kb *= s
	local x, y, z, w = a[1] * ka + b[1] * kb, a[2] * ka + b[2] * kb, a[3] * ka + b[3] * kb, a[4] * ka + b[4] * kb
	local n = math.sqrt(x * x + y * y + z * z + w * w)
	return { x / n, y / n, z / n, w / n }
end

function ClipPlayer.mix(a, b, u: number)
	if u <= 0 then
		return a
	elseif u >= 1 then
		return b
	end
	local out = {}
	for _, name in PARTS do
		out[name] = { p = a[name].p:Lerp(b[name].p, u), q = slerp(a[name].q, b[name].q, u) }
	end
	return out
end

local HIPS = { ["Left Leg"] = Vector3.new(-0.5, -1, 0), ["Right Leg"] = Vector3.new(0.5, -1, 0) }

function ClipPlayer.steer(pose, theta: number)
	if math.abs(theta) < 0.01 then
		return pose
	end
	local h = theta / 2
	local q = { 0, math.sin(h), 0, math.cos(h) }
	local qInverse = { 0, -math.sin(h), 0, math.cos(h) }
	local out = {}
	for name, part in pose do
		out[name] = part
	end
	for name, hip in HIPS do
		local part = pose[name]
		out[name] = { p = hip + rotate(q, part.p - hip), q = qmul(qmul(q, part.q), qInverse) }
	end
	return out
end

function ClipPlayer.strafe(pose, theta: number, weight: number, phase: number)
	local limit = math.rad(30)
	local out = table.clone(ClipPlayer.steer(pose, math.clamp(theta, -limit, limit)))
	if weight < 0.01 then
		return out
	end
	local spread = math.rad(10)
	local legs = {
		["Left Leg"] = { -0.5, -spread * (1 + math.sin(phase)), math.max(0, math.cos(phase)) },
		["Right Leg"] = { 0.5, spread * (1 + math.cos(phase)), math.max(0, -math.sin(phase)) },
	}
	for name, leg in legs do
		local q = { 0, 0, math.sin(leg[2] / 2), math.cos(leg[2] / 2) }
		local p = Vector3.new(leg[1], -1 + leg[3] * 0.2, 0) + rotate(q, Vector3.new(0, -1, 0))
		out[name] = { p = out[name].p:Lerp(p, weight), q = slerp(out[name].q, q, weight) }
	end
	return out
end

function ClipPlayer.viewArms(pose)
	local out = table.clone(pose)
	for name, x in { ["Left Arm"] = -1.5, ["Right Arm"] = 1.5 } do
		local swing = math.clamp(pose[name].p.Z, -0.8, 0.8)
		local a = math.rad(Config.FP_ARM_RAISE) - swing * 0.4
		local q = { math.sin(a / 2), 0, 0, math.cos(a / 2) }
		out[name] = { p = Vector3.new(x, 0.5, 0) + rotate(q, Vector3.new(0, -0.5, 0)), q = q }
	end
	return out
end

function ClipPlayer.sample(name: string, time: number, role)
	local clip = ClipPlayer.clipsFor(role)[name]
	local last = #clip.frames - 1
	local t = if clip.loop then time % clip.length else math.clamp(time, 0, clip.length)
	local at = if clip.length > 0 then t / clip.length * last else 0
	local i = math.min(math.floor(at), math.max(last - 1, 0))
	local u = at - i
	local a, b = clip.frames[i + 1], clip.frames[math.min(i + 2, last + 1)]
	local out = {}
	for k, part in PARTS do
		local o = (k - 1) * 7
		out[part] = {
			p = Vector3.new(a[o + 1] + (b[o + 1] - a[o + 1]) * u, a[o + 2] + (b[o + 2] - a[o + 2]) * u,
				a[o + 3] + (b[o + 3] - a[o + 3]) * u),
			q = slerp({ a[o + 4], a[o + 5], a[o + 6], a[o + 7] }, { b[o + 4], b[o + 5], b[o + 6], b[o + 7] }, u),
		}
	end
	if name == "Walk" or name == "Sprint" then
		for leg, x in { ["Left Leg"] = -0.5, ["Right Leg"] = 0.5 } do
			local part = out[leg]
			local d = part.p - Vector3.new(x, -2, 0)
			local y = if d.Y > 0 then d.Y * Config.STEP_HEIGHT else d.Y
			part.p = Vector3.new(x + d.X, -2 + y, d.Z * Config.STEP_SWING)
			part.q = slerp({ 0, 0, 0, 1 }, part.q, Config.STEP_SWING)
		end
	end
	return out
end

local knifeMove = {
	Idle = require("./animations/jeff/KnifeIdleAnim"),
	Walk = require("./animations/jeff/KnifeWalkAnim"),
	Sprint = require("./animations/jeff/KnifeRunAnim"),
}
local knifeActions = {
	KillerSlash = require("./animations/jeff/KnifeSlashAnim"),
	KillerSlash2 = require("./animations/jeff/KnifeSlashAnim"),
	KillerSlash3 = require("./animations/jeff/KnifeSlashAnim"),
	LungeWindup = require("./animations/jeff/KnifeLungeWindupAnim"),
	Lunge = require("./animations/jeff/KnifeLungeAnim"),
	Reach = require("./animations/jeff/KnifeLungeAnim"),
	KnifeToss = require("./animations/jeff/KnifeKnifeTossAnim"),
	Boomerang = require("./animations/jeff/KnifeKnifeTossAnim"),
	Rage = require("./animations/jeff/KnifeDeafeningRoarAnim"),
	Execution = require("./animations/jeff/KnifeExecutionAnim"),
}

ClipPlayer.KNIFE_TOSS_RELEASE, ClipPlayer.KNIFE_TOSS_CATCH = 0.7, 3.2

local function sampleKnife(clip, time: number)
	local last = #clip.frames - 1
	local t = if clip.loop then time % clip.length else math.clamp(time, 0, clip.length)
	local at = if clip.length > 0 then t / clip.length * last else 0
	local i = math.min(math.floor(at), math.max(last - 1, 0))
	local u = at - i
	local a, b = clip.frames[i + 1], clip.frames[math.min(i + 2, last + 1)]
	return Vector3.new(a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u),
		ClipPlayer.slerp({ a[4], a[5], a[6], a[7] }, { b[4], b[5], b[6], b[7] }, u)
end

function ClipPlayer.knifePose(movementClip: string, moveTime: number, act, actTime: number)
	local base = knifeMove[movementClip] or knifeMove.Idle
	local p, q = sampleKnife(base, if knifeMove[movementClip] then moveTime else 0)
	local away = false
	local clip = act and knifeActions[act]
	if clip then
		local hold = HOLD[act] or 0
		local total = clip.length + hold + 0.12
		if clip.loop or actTime <= total then
			local weight = math.min(1, actTime / 0.08)
			if not clip.loop then
				weight = math.min(weight, (total - actTime) / 0.12)
			end
			local ap, aq = sampleKnife(clip, actTime)
			p, q = p:Lerp(ap, weight), ClipPlayer.slerp(q, aq, weight)
			if (act == "KnifeToss" or act == "Boomerang") and actTime >= ClipPlayer.KNIFE_TOSS_RELEASE
				and actTime < ClipPlayer.KNIFE_TOSS_CATCH then
				away = true
			end
		end
	end
	return p, q, away
end

function ClipPlayer.apply(character, pose)
	local torso = pose.Torso
	for _, name in PARTS do
		local limb = character:Find(name)
		if limb then
			local part = pose[name]
			local p, q = torso.p, torso.q
			if name ~= "Torso" then
				p = torso.p + rotate(torso.q, part.p)
				q = qmul(torso.q, part.q)
			end
			if p.X ~= p.X or p.Magnitude > 20 or q[4] ~= q[4] then
				p, q = Vector3.zero, { 0, 0, 0, 1 }
			end
			limb.LocalPosition = p
			limb.LocalRotation = ClipPlayer.euler(q)
		end
	end
end

return ClipPlayer
