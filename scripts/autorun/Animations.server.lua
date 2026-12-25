
local function setup(character)
	if character:Has(Component.CharacterAnimation) then
		character:Remove(Component.CharacterAnimation)
	end
end

local elapsed = 0

function Update(dt)
	elapsed += dt
	if elapsed < 0.25 then
		return
	end
	elapsed = 0
	for _, character in World.Query(Component.Avatar) do
		setup(character)
	end
end
