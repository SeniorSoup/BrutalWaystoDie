return {
    Id = "Dan",
    DisplayName = "Dan",
    Role = "Survivor",
    MaxHealth = 110,
    Abilities = {
        Adrenaline = { Cooldown = 50, SpeedMultiplier = 1.2, Duration = 3.5 },
        Gum = { Charges = 2, Cooldown = 45, ArmTime = 1, RootDuration = 2, RevealDistance = 15 },
        Block = { Cooldown = 35, ActiveDuration = 1, Recovery = 1.5, SpeedBonus = 5, SpeedBonusDuration = 1, HealOnSuccess = 10, KillerAbilityLock = 1 },
        Sword = { Damage = 25, Stun = 1.2, Lifetime = 15, ChargesOnBlock = 1 },
    },
    Passive = { BlockStaminaRegenMultiplier = 1.25 },
    Skins = {
        { Id = "Default", DisplayName = "Dan", Price = 0 },
        { Id = "CoolDan", DisplayName = "CoolDan", Price = 400 },
    },
}
