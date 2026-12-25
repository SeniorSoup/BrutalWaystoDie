local Config = require("./Config")

local Roles = {}
local cache = {}

function Roles.get(role)
	role = if role == "Killer" then "Killer" else "Survivor"
	local profile = cache[role]
	if profile then
		return profile
	end

	profile = table.clone(Config)
	if role == "Killer" then
		for key, value in Config.KILLER do
			profile[key] = value
		end
	end

	local nominal = {}
	for name, speed in profile.STRIDE_SPEED do
		nominal[name] = speed * profile.STEP_SWING
	end
	profile.NOMINAL = nominal
	profile.ROLE = role

	cache[role] = profile
	return profile
end

return Roles
