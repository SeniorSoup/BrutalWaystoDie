return {
    Id = "Jeff",
    DisplayName = "Jeff",
    SourceCharacter = "Pursuer",
    Role = "Killer",
    MaxHealth = 900,
    ChaseTheme = {
        AssetId = "144115188075858400",
        StartDistance = 32,
        StopDistance = 40,
        Volume = 0.65,
        FadeSeconds = 0.8,
    },
    Abilities = {
        Slash = { Cooldown = 2.3, Damage = 20 },
        Boomerang = { Cooldown = 22, Damage = 22, BleedDamagePerSecond = 1, BleedDuration = 4, SlashDisabledUntilReturn = true },
        Reach = { Cooldown = 26, Damage = 25, SlowMultiplier = 0.8, BleedDuration = 2.5, CancelledBySuccessfulBlock = true },
        Breakdown = { Duration = 8, DamageMultiplier = 1.35, FatigueDuration = 3, FatigueSpeedMultiplier = 0.9 },
    },
    Passive = { BriefTrackAfterAttackRangeEscape = true },
    Skins = {
        { Id = "Default", DisplayName = "Jeff", Price = 0 },
        { Id = "Noir", DisplayName = "Noir", Price = 400 },
        { Id = "Canvas", DisplayName = "Canvas", Price = 1000 },
    },
}
