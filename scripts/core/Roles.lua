local Registry = require("../characters/Registry")
local Roles = {}
function Roles.getCharacter(characterId)
    return Registry.get(characterId)
end
function Roles.getSkin(characterId, skinId)
    return Registry.getSkin(characterId, skinId)
end
return Roles
