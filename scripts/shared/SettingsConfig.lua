local Module = {}
Module.Categories = {
	"Preferences",
	"PVP",
	"Acessibility",
	"Experimental"
}
local v1 = {
	["Hitboxes"] = {
		["Name"] = "Hitboxes",
		["Title"] = "Show Hitboxes",
		["Bio"] = "Whether or not hitboxes will be displayed on your screen.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 1,
		["Category"] = "PVP"
	},
	["Hitmarkers"] = {
		["Name"] = "Hitmarkers",
		["Title"] = "Show Hitmarkers",
		["Bio"] = "Whether or not hitmarkers will be displayed on your screen.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 2,
		["Category"] = "PVP"
	},
	["ServerVisualizer"] = {
		["Name"] = "ServerVisualizer",
		["Title"] = "Server Position Visualizer",
		["Bio"] = "Upon being hit, will show the target\'s position on the server.",
		["OnByDefault"] = false,
		["LayoutOrder"] = 3,
		["Category"] = "PVP"
	},
	["AFK"] = {
		["Name"] = "AFK",
		["Title"] = "AFK Mode",
		["Bio"] = "Whether or not you will get into matches.",
		["OnByDefault"] = false,
		["LayoutOrder"] = 1,
		["Category"] = "Preferences"
	},
	["Debug"] = {
		["Name"] = "Debug",
		["Title"] = "Debug Information",
		["Bio"] = "Whether or not debugging information will be shown. (just dev stuff)",
		["OnByDefault"] = false,
		["LayoutOrder"] = 2,
		["Category"] = "Preferences"
	},
	["KindMode"] = {
		["Name"] = "KindMode",
		["Title"] = "Kind Mode",
		["Bio"] = "Disables being the killer and gaining evilness.",
		["OnByDefault"] = false,
		["LayoutOrder"] = 3,
		["Category"] = "Preferences"
	},
	["Tags"] = {
		["Name"] = "Tags",
		["Title"] = "Tags",
		["Bio"] = "Whether or not your tags will be shown incase you have any.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 4,
		["Category"] = "Preferences"
	},
	["GlobalChaseThemes"] = {
		["Name"] = "GlobalChaseThemes",
		["Title"] = "Global Chase Themes",
		["Bio"] = "Whether or not YOU will hear your chase theme even when not near a survivor.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 5,
		["Category"] = "Preferences"
	},
	["Epilepsy"] = {
		["Name"] = "Epilepsy",
		["Title"] = "Epilepsy Mode",
		["Bio"] = "While it does make some things better, playing this game with such condition is NOT recommended.",
		["OnByDefault"] = false,
		["LayoutOrder"] = 3,
		["Category"] = "Acessibility"
	},
	["Hitsound"] = {
		["Name"] = "Hitsound",
		["Title"] = "Hitsound",
		["Bio"] = "Sound ID that plays upon landing a hit.",
		["OnByDefault"] = false,
		["LayoutOrder"] = 4,
		["Category"] = "PVP"
	},
	["Points"] = {
		["Name"] = "Points",
		["Title"] = "Point Messages",
		["Bio"] = "Whether or not points gained will be displayed on your screen.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 5,
		["Category"] = "Preferences"
	},
	["CameraShake"] = {
		["Name"] = "CameraShake",
		["Title"] = "Camera Shake",
		["Bio"] = "Whether or not camera shaking effects will be applied.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 6,
		["Category"] = "Acessibility"
	},
	["Music"] = {
		["Name"] = "Music",
		["Title"] = "Music",
		["Bio"] = "Whether or not music will be played.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 7,
		["Category"] = "Preferences"
	},
	["LowHealthUI"] = {
		["Name"] = "LowHealthUI",
		["Title"] = "Low Health UI",
		["Bio"] = "Whether or not effects for low health will be displayed on your screen.",
		["OnByDefault"] = true,
		["LayoutOrder"] = 8,
		["Category"] = "Preferences"
	},
	["LMSUIWIP"] = {
		["Name"] = "LMSUIWIP",
		["Title"] = "LMS UI",
		["Bio"] = "Whether or not the LMS UI will appear on your screen. (HUGE WIP)",
		["OnByDefault"] = false,
		["LayoutOrder"] = 2,
		["Category"] = "Experimental"
	}
}
Module.Settings = v1
return Module
