local Dan = require("./survivors/Dan/Config")
local Jeff = require("./killers/Jeff/Config")

local Registry = { Dan = Dan, Jeff = Jeff }

function Registry.get(characterId)
    return Registry[characterId]
end

function Registry.getSkin(characterId, skinId)
    local character = Registry.get(characterId)
    if not character then return nil end
    for _, skin in character.Skins do
        if skin.Id == skinId then return skin end
    end
    return nil
end

return Registry
