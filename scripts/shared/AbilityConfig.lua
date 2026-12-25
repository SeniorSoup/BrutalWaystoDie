local v1 = {
	["Swing"] = {
		["Name"] = "Swing",
		["Cooldown"] = 25,
		["InputShown"] = "M1",
		["DisplayName"] = "Swing",
		["Icon"] = "rbxassetid://13754070639",
		["PursuerIcon"] = "rbxassetid://86297288069487",
		["ArtfulIcon"] = "rbxassetid://95828395635772",
		["HarkenIcon"] = "rbxassetid://79789896606805",
		["BadwareIcon"] = "rbxassetid://91900292604311",
		["Tip"] = "Strike down with a sword: 40 damage and a 2.3s stun."
	},
	["Drink"] = {
		["Name"] = "Drink",
		["Cooldown"] = 30,
		["DisplayName"] = "Drink",
		["Icon"] = "rbxassetid://134322360499381",
		["Tip"] = "Drink to heal 2 HP per second for 7 seconds."
	},
	["Cleave"] = {
		["Name"] = "Cleave",
		["Cooldown"] = 25,
		["InputShown"] = "Q",
		["DisplayName"] = "Cleave",
		["Icon"] = "rbxassetid://92447235780730",
		["Tip"] = "Pause before lunging forwards, dealing 20 damage directly and 10 damage in bleed, bleeding targets are indicated to you."
	},
	["Howl"] = {
		["Name"] = "Howl",
		["Cooldown"] = 35,
		["InputShown"] = "E",
		["DisplayName"] = "Howl",
		["Icon"] = "rbxassetid://121485044324107",
		["Tip"] = "Howl into the air, greatly slowing anyone around you for 6 seconds."
	},
	["Stalk"] = {
		["Name"] = "Stalk",
		["Cooldown"] = 15,
		["InputShown"] = "R",
		["DisplayName"] = "Stalk",
		["Icon"] = "rbxassetid://92577246919936",
		["Tip"] = "Turn completely invisible and gain a large speed boost, but are unable to use attacks or abilities. Recast to cancel early.",
		["MultiUse"] = 2.5,
		["MultiUseDisplayName"] = "Unshroud",
		["MultiUseIcon"] = "rbxassetid://93106430986611"
	},
	["FirewallBypass"] = {
		["Name"] = "FirewallBypass",
		["Cooldown"] = 15,
		["InputShown"] = "Q",
		["DisplayName"] = "Firewall Bypass",
		["Icon"] = "rbxassetid://128815994656979",
		["Tip"] = "Place down a PC that gives you a speed buff when you are near it. Required in order to use Rift."
	},
	["Bolt"] = {
		["Name"] = "Bolt",
		["Cooldown"] = 20,
		["InputShown"] = "E",
		["DisplayName"] = "Bolt",
		["Icon"] = "rbxassetid://72545932076875",
		["Tip"] = "Pause before rushing forwards as a moving hitbox, dealing 10 damage, and an additional 5 for each PC you have."
	},
	["Rift"] = {
		["Name"] = "Rift",
		["Cooldown"] = 25,
		["InputShown"] = "R",
		["DisplayName"] = "Rift",
		["Icon"] = "rbxassetid://127133544413220",
		["Tip"] = "Stop in place and select a PC to teleport to it along with gaining a speed boost, but destroying the chosen PC."
	},
	["Implement"] = {
		["Name"] = "Implement",
		["Cooldown"] = 15,
		["InputShown"] = "Q",
		["DisplayName"] = "Implement",
		["Icon"] = "rbxassetid://136267634030688",
		["Tip"] = "Quickly create a wall that rises from the ground where you stand, slowly gets destroyed over time, but has more health the more civilians there are."
	},
	["Copywrite"] = {
		["Name"] = "Copywrite",
		["Cooldown"] = 35,
		["InputShown"] = "E",
		["DisplayName"] = "Copywrite",
		["Icon"] = "rbxassetid://135215798929697",
		["Tip"] = "Creates a Music Box at your current location that will greatly slow and indicate any civilian that enters its radius."
	},
	["Repurpose"] = {
		["Name"] = "Repurpose",
		["Cooldown"] = 5,
		["InputShown"] = "R",
		["DisplayName"] = "Repurpose",
		["Icon"] = "rbxassetid://109187183475737",
		["Tip"] = "Reach in front of you and \"Pocket\" whatever you hit, this move changes functionality upon hitting a Wall, Music Box, or Civilian."
	},
	["Eject"] = {
		["Name"] = "Eject",
		["Cooldown"] = 2.5,
		["InputShown"] = "M1",
		["DisplayName"] = "Eject",
		["Icon"] = "rbxassetid://104399918505448",
		["Tip"] = "Slow to a crawl, before firing a Missile forwards that deals 25 damage in a splash radius."
	},
	["Flight"] = {
		["Name"] = "Flight",
		["Cooldown"] = 20,
		["InputShown"] = "Q",
		["DisplayName"] = "Flight",
		["Icon"] = "rbxassetid://119091263099069",
		["Tip"] = "Pause in place before flying up into the air, Eject gains aimbot while you are not grounded, slowly lower to the ground over time."
	},
	["Deploy"] = {
		["Name"] = "Deploy",
		["Cooldown"] = 15,
		["InputShown"] = "E",
		["DisplayName"] = "Deploy",
		["Icon"] = "rbxassetid://96669704702337",
		["Tip"] = "Call in a Killbot at your current location that will indicate and damage Civilians if activated too many times."
	},
	["Detonate"] = {
		["Name"] = "Detonate",
		["Cooldown"] = 35,
		["InputShown"] = "R",
		["DisplayName"] = "Detonate",
		["Icon"] = "rbxassetid://132441884278500",
		["Tip"] = "Stop in place and begin a count down, gain a massive speed boost, but lose the ability to regain stamina for its duration, upon the countdown finishing, explode dealing 25 damage in a large radius, deals self damage."
	},
	["Yield"] = {
		["Name"] = "Yield",
		["Cooldown"] = 20,
		["InputShown"] = "Q",
		["DisplayName"] = "Yield",
		["Icon"] = "rbxassetid://82116081649912",
		["Tip"] = "?"
	},
	["Repress"] = {
		["Name"] = "Repress",
		["Cooldown"] = 60,
		["InputShown"] = "Q",
		["DisplayName"] = "Repress",
		["Icon"] = "rbxassetid://119980024420991",
		["Tip"] = "Force all survivors to play a minigame, failing to play along with the minigame blurs their screen, and awards you a chunk of your Noise Meter, Costs 15 Noise to use."
	},
	["Agitation"] = {
		["Name"] = "Agitation",
		["Cooldown"] = 20,
		["InputShown"] = "Q",
		["DisplayName"] = "Agitation",
		["Icon"] = "rbxassetid://119980024420991",
		["Tip"] = "Slam your arms together and shoot out 25 shockwaves forward, dealing 15 damage."
	},
	["Tangle"] = {
		["Name"] = "Tangle",
		["Cooldown"] = 25,
		["InputShown"] = "E",
		["DisplayName"] = "Tangle",
		["Icon"] = "rbxassetid://136216951578398",
		["Tip"] = "Toss a javelin forwards that will tether and drag the hit civilian to you, healing both of you, any damage delt to the tethered civilian will be boosted, generates Noise on use."
	},
	["Immolate"] = {
		["Name"] = "Immolate",
		["Cooldown"] = 35,
		["InputShown"] = "R",
		["DisplayName"] = "Immolate",
		["Icon"] = "rbxassetid://86152452436996",
		["Tip"] = "Consume 100 damage over time to fill a large majority of your Noise Meter, and grant yourself a speed boost."
	},
	["Slam"] = {
		["Name"] = "Slam",
		["Cooldown"] = 15,
		["InputShown"] = "Q",
		["DisplayName"] = "Slam",
		["Icon"] = "rbxassetid://82116081649912",
		["Tip"] = "?"
	},
	["Thunderstorm"] = {
		["Name"] = "Thunderstorm",
		["Cooldown"] = 15,
		["InputShown"] = "E",
		["DisplayName"] = "Thunderbolt",
		["Icon"] = "rbxassetid://82116081649912",
		["Tip"] = "?"
	},
	["SwordSwitch"] = {
		["Name"] = "SwordSwitch",
		["Cooldown"] = 10,
		["InputShown"] = "R",
		["DisplayName"] = "Sword Switch",
		["Icon"] = "rbxassetid://82116081649912",
		["Tip"] = "?"
	},
	["Morphisis"] = {
		["Name"] = "Morphisis",
		["Cooldown"] = 1000,
		["InputShown"] = "Q",
		["DisplayName"] = "Morphisis",
		["Icon"] = "rbxassetid://95837691575391",
		["Tip"] = "WHO WE USED TO BE."
	},
	["Eminent"] = {
		["Name"] = "Eminent",
		["Cooldown"] = 20,
		["InputShown"] = "E",
		["DisplayName"] = "Eminent",
		["Icon"] = "rbxassetid://131095142742504",
		["Tip"] = "THE DAY OF TOMORROW."
	},
	["Murmring"] = {
		["Name"] = "Murmring",
		["Cooldown"] = 0.5,
		["InputShown"] = "R",
		["DisplayName"] = "Murmring",
		["Icon"] = "rbxassetid://98903840529717",
		["Tip"] = "HEAR THE CALL."
	},
	["Adrenaline"] = {
		["Name"] = "Adrenaline",
		["Cooldown"] = 35,
		["DisplayName"] = "Adrenaline",
		["Icon"] = "rbxassetid://116399911657417",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Get a massive speed boost for 6 seconds, once the 6 seconds are over you will be given Exhaust and stunned briefly while also revealing your location to teammates for the duration."
	},
	["Punch"] = {
		["Name"] = "Punch",
		["Cooldown"] = 40,
		["DisplayName"] = "Punch",
		["Icon"] = "rbxassetid://97428323453639",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Take a moment to swing forward and stun the killer for 3 seconds if landed, dealing 25 damage. Missing will result with heavy end-lag."
	},
	["Caretaker"] = {
		["Name"] = "Caretaker",
		["Cooldown"] = 30,
		["DisplayName"] = "Caretaker",
		["Icon"] = "rbxassetid://90712805517714",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Splash a potion in front of you and heal anyone for 10 HP instantly, and another 10 overtime. This ability lowers Max HP by 25.",
		["HealthModifier"] = -25,
		["OneBounceDisabled"] = true
	},
	["Cloak"] = {
		["Name"] = "Cloak",
		["Cooldown"] = 50,
		["DisplayName"] = "Cloak",
		["Icon"] = "rbxassetid://90476367580326",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Go invisible over the span of 1.5 seconds and stay invisible for 10 seconds, being given Exhaust for its duration. At the end of the invisibility, take another second to fully turn visible again. Being hit while invisible forces you to turn visible again."
	},
	["Block"] = {
		["Name"] = "Block",
		["Cooldown"] = 40,
		["DisplayName"] = "Block",
		["Icon"] = "rbxassetid://120929805037270",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Raise your arm up and get in a blocking stance for 2 seconds, getting hit by (mostly) anything will grant a speed boost and regen 10 HP, also locking killer abilities for a second."
	},
	["Dash"] = {
		["Name"] = "Dash",
		["Cooldown"] = 20,
		["DisplayName"] = "Dash",
		["Icon"] = "rbxassetid://73777691791017",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Dash a great distance forward and drain 35 SP. Can be used even below 35 SP."
	},
	["BonusPad"] = {
		["Name"] = "BonusPad",
		["Cooldown"] = 60,
		["DisplayName"] = "BonusPad",
		["Icon"] = "rbxassetid://86775625332300",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Build a pad on the floor over the span of 5 seconds, stepping on the pad will grant a speed boost for 2 seconds. After 50 seconds, the pad will disappear. This ability lowers your Max HP by 10.",
		["HealthModifier"] = -10
	},
	["Hotdog"] = {
		["Name"] = "Hotdog",
		["Cooldown"] = 25,
		["DisplayName"] = "Hotdog",
		["Icon"] = "rbxassetid://134322360499381",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Take out a delicious hotdog and eat it over the span of 3 seconds and be given an additional 5 max HP and 15 HP, at the cost of -5 SP. The max HP bonus caps at 125."
	},
	["Revolver"] = {
		["Name"] = "Revolver",
		["Cooldown"] = 15,
		["DisplayName"] = "Revolver",
		["Icon"] = "rbxassetid://107624957891469",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Stand still and fire your revolver forwards, shoot out a projectile with an explosive AOE, stunning for 2 seconds and dealing 50 damage. After firing you need to reload your revolver in order to shoot it again. This ability lowers SP by 10.",
		["StaminaModifier"] = -10
	},
	["Taunt"] = {
		["Name"] = "Taunt",
		["Cooldown"] = 25,
		["DisplayName"] = "Taunt",
		["Icon"] = "rbxassetid://85436299122876",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Taunt the killer at close range with a hitbox that slowly gets larger. Successfully taunting the killer will highlight them to everyone and cover their screen, and also give you damage immunity for a bit. Missing embarrasses you to everyone."
	},
	["Banana"] = {
		["Name"] = "Banana",
		["Cooldown"] = 20,
		["DisplayName"] = "Banana Peel",
		["Icon"] = "rbxassetid://96202444819611",
		["IsSurvivorAbility"] = true,
		["Tip"] = "Shoot a banana peel onto the floor, if the civilian who placed it or the killer steps on it, they\'ll be ragdolled for 2 seconds. The banana will decay over the span of 25 seconds."
	}
}
return v1
