local Settings = require("../settings/Settings")
local Tuning = require("./Tuning")
local Config = table.clone(Settings)
Config.TUNING = Tuning
return Config
