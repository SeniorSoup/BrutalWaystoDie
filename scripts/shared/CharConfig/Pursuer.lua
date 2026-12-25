local v1 = {}
local v2 = {
	["Name"] = "Pursuer",
	["Health"] = 1000,
	["WalkSpeed"] = 10,
	["SprintSpeed"] = 27,
	["MaxStamina"] = 110,
	["StunImmunityTime"] = 4,
	["Abilities"] = {
		"Swing",
		"Cleave",
		"Howl",
		"Stalk"
	},
	["Icon"] = "rbxassetid://98433292682892",
	["Quote"] = "\"All of its prey shall be pursued.\"",
	["IsKiller"] = true,
	["Cost"] = 0,
	["MasterySkin"] = "Bling Pursuer",
	["Playstyle"] = "Rushdown"
}
local v3 = {
	{
		["Name"] = "Description",
		["Text"] = "\"A dangerous Apex Predator of unknown origin, its speed and hunting abilities are unmatched. With its unique ability to turn completely invisible, it is able to sneak up on unsuspecting prey before quickly dispatching of them without a trace. By the time you hear its howl far off in the distance, <font color=\'rgb(255, 64, 67)\'>it\'s already too late.</font>\""
	},
	{
		["Name"] = "Passive",
		["Text"] = "No passives..."
	}
}
local v4 = {
	{
		["Name"] = "Swing",
		["Quote"] = "\"Its claws were like razors, it tore through <font color=\'rgb(255, 64, 67)\'>[REDACTED]</font> like he was paper...\"",
		["Icon"] = "rbxassetid://86297288069487",
		["Text"] = "Pursuer quickly slashes forwards with one of his claws, dealing 20 damage."
	},
	{
		["Name"] = "Cleave",
		["Quote"] = "\"As soon as it got it\'s hands on that sword, it seemed like it was second nature...\"",
		["Icon"] = "rbxassetid://92447235780730",
		["Text"] = "Pursuer quickly pulls out a sword and lunges it forwards, moving forwards at a quick rate.\n\nUpon hitting a Civilian, they take 20 damage, and then take an additional 10 in <font color=\'rgb(255, 64, 67)\'>bleed</font> damage over time.\n\nWhile a Civilian is Bleeding, they are Indicated to Pursuer."
	},
	{
		["Name"] = "Howl",
		["Quote"] = "\"That piercing wail... nothing dare make any sound to contest it\'s call.",
		["Icon"] = "rbxassetid://121485044324107",
		["Text"] = "Pursuer reels back and releases a guttural howl into the air.\n\nAnyone in a 100 stud range around Pursuer when he uses Howl will be greatly slowed for 6 seconds."
	},
	{
		["Name"] = "Stalk",
		["Quote"] = "\"I still remember it vividly... the feeling of it breathing down my neck... <i>yet I couldn\'t see it.<i>\"",
		["Icon"] = "rbxassetid://93106430986611",
		["Text"] = "Pursuer rends back, readjusting its skeletal structure into an odd pattern, granting Pursuer invisibility, increased move speed, and the ability to see all Civilians Globally, but is unable to use other abilities or attack for a mild duration.\n\nWhen the duration is up, Pursuer has a short animation of fading back into visibility, and then continuing as normal.\n\nPursuer is able to Recast this ability to end it early, at the cost of it having more endlag."
	}
}
v3[3] = v4
v2.CharacterInformation = v3
v1.Pursuer = v2
return v1
