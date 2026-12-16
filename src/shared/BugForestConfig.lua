-- BugForestConfig.lua
-- Shared configuration for the Bug Morphing Forest Game

local BugForestConfig = {}

-- ============================================================
-- HELPER
-- ============================================================

local function rc(color, rOff, gOff, bOff)
	return Color3.fromRGB(
		math.clamp(math.floor(color.R * 255 + (rOff or 0)), 0, 255),
		math.clamp(math.floor(color.G * 255 + (gOff or 0)), 0, 255),
		math.clamp(math.floor(color.B * 255 + (bOff or 0)), 0, 255)
	)
end
BugForestConfig.rc = rc

-- ============================================================
-- MORPH DEFINITIONS
-- ============================================================
-- Higher Order = later in progression. Scale affects physical size AND stats scaling.
-- Every morph has at least one Ability. WebSpider has two (the grappling hook is Ability2).

BugForestConfig.Morphs = {
	Ladybug = {
		Name        = "Ladybug",
		DisplayName = "Ladybug",
		Order       = 1,
		HP          = 100,
		Damage      = 5,
		Speed       = 16,
		JumpPower   = 50,
		Scale       = 1.0,
		Color       = Color3.fromRGB(220, 45, 45),
		AltColor    = Color3.fromRGB(8, 8, 8),
		SpotCount   = 7,
		LegCount    = 6,
		HasAntennae = true,
		Ability = {
			Name        = "Shell Shield",
			Key         = "Q",
			Description = "Harden your shell, reducing all incoming damage by 40% for 6 seconds.",
			Cooldown    = 30,
			Duration    = 6,
			Effect      = "ShellShield",
			Color       = Color3.fromRGB(255, 100, 100),
		},
		UnlockRequirement = nil,
		Description = "Your starting form. Small but tough.",
	},

	Beetle = {
		Name        = "Beetle",
		DisplayName = "Horned Beetle",
		Order       = 2,
		HP          = 250,
		Damage      = 15,
		Speed       = 14,
		JumpPower   = 45,
		Scale       = 1.6,
		Color       = Color3.fromRGB(55, 32, 12),
		AltColor    = Color3.fromRGB(110, 75, 25),
		LegCount    = 6,
		HasAntennae = true,
		HasHorn     = true,
		Ability = {
			Name        = "Horn Charge",
			Key         = "Q",
			Description = "Charge forward at blinding speed, dealing 3× damage on impact.",
			Cooldown    = 20,
			Duration    = 0.8,
			Effect      = "HornCharge",
			Color       = Color3.fromRGB(180, 120, 30),
		},
		UnlockRequirement = { Beetles = 1 },
		Description = "Reinforced exoskeleton and a devastating horn.",
	},

	Centipede = {
		Name         = "Centipede",
		DisplayName  = "Giant Centipede",
		Order        = 3,
		HP           = 450,
		Damage       = 28,
		Speed        = 22,
		JumpPower    = 40,
		Scale        = 2.2,
		Color        = Color3.fromRGB(185, 92, 20),
		AltColor     = Color3.fromRGB(230, 135, 45),
		LegCount     = 40,
		SegmentCount = 12,
		HasAntennae  = true,
		Ability = {
			Name        = "Venom Bite",
			Key         = "Q",
			Description = "Inject venom into an enemy, poisoning them for 8 damage/sec over 12 seconds.",
			Cooldown    = 18,
			Duration    = 12,
			Effect      = "VenomBite",
			Color       = Color3.fromRGB(75, 225, 40),
			DotDps      = 8,
		},
		UnlockRequirement = { Beetles = 20 },
		Description = "Multi-legged nightmare with paralysing venom.",
	},

	Spider = {
		Name        = "Spider",
		DisplayName = "Forest Spider",
		Order       = 4,
		HP          = 650,
		Damage      = 42,
		Speed       = 20,
		JumpPower   = 65,
		Scale       = 2.8,
		Color       = Color3.fromRGB(48, 28, 58),
		AltColor    = Color3.fromRGB(95, 55, 115),
		LegCount    = 8,
		EyeCount    = 8,
		HasFangs    = true,
		Ability = {
			Name        = "Web Trap",
			Key         = "Q",
			Description = "Launch a web ball that roots the target for 8 seconds.",
			Cooldown    = 16,
			Duration    = 8,
			Effect      = "WebTrap",
			Color       = Color3.fromRGB(225, 225, 200),
			Range       = 30,
		},
		UnlockRequirement = { Beetles = 150 },
		Description = "Eight-eyed ambush predator that traps prey in silk.",
	},

	Bee = {
		Name        = "Bee",
		DisplayName = "Giant Bee",
		Order       = 5,
		HP          = 850,
		Damage      = 55,
		Speed       = 26,
		JumpPower   = 70,
		Scale       = 2.4,
		Color       = Color3.fromRGB(255, 200, 0),
		AltColor    = Color3.fromRGB(22, 16, 3),
		LegCount    = 6,
		WingCount   = 4,
		HasAntennae = true,
		HasStinger  = true,
		Ability = {
			Name        = "Swarm Call",
			Key         = "Q",
			Description = "Summon 6 mini-bees that swarm all nearby enemies for 15 seconds.",
			Cooldown    = 40,
			Duration    = 15,
			Effect      = "SwarmCall",
			Color       = Color3.fromRGB(255, 230, 60),
			SwarmCount  = 6,
		},
		UnlockRequirement = { Beetles = 250, MegaBeetles = 5 },
		Description = "Commands the hive. Fear the swarm.",
	},

	Butterfly = {
		Name        = "Butterfly",
		DisplayName = "Monarch Butterfly",
		Order       = 6,
		HP          = 950,
		Damage      = 60,
		Speed       = 28,
		JumpPower   = 80,
		Scale       = 2.6,
		Color       = Color3.fromRGB(255, 125, 0),
		AltColor    = Color3.fromRGB(8, 8, 8),
		WingColor   = Color3.fromRGB(255, 160, 30),
		LegCount    = 6,
		WingCount   = 4,
		HasAntennae = true,
		Ability = {
			Name        = "Pollen Storm",
			Key         = "Q",
			Description = "Release a toxic pollen cloud (radius 20) that slows and damages all enemies.",
			Cooldown    = 25,
			Duration    = 5,
			Effect      = "PollenStorm",
			Color       = Color3.fromRGB(190, 255, 90),
			Radius      = 20,
			SlowFactor  = 0.4,
		},
		UnlockRequirement = { Beetles = 300, MegaSpiders = 1 },
		Description = "Weaponises beauty and nature against all foes.",
	},

	Wasp = {
		Name          = "Wasp",
		DisplayName   = "Titan Wasp",
		Order         = 7,
		HP            = 1200,
		Damage        = 80,
		Speed         = 27,
		JumpPower     = 72,
		Scale         = 3.2,
		Color         = Color3.fromRGB(220, 175, 0),
		AltColor      = Color3.fromRGB(18, 14, 2),
		LegCount      = 6,
		WingCount     = 4,
		HasAntennae   = true,
		HasStinger    = true,
		StingerLength = 3,
		Ability = {
			Name        = "Venom Sting",
			Key         = "Q",
			Description = "Lunge-strike with the giant stinger: 5× damage + 15 dps poison for 15 seconds.",
			Cooldown    = 22,
			Duration    = 15,
			Effect      = "VenomSting",
			Color       = Color3.fromRGB(200, 45, 200),
			DotDps      = 15,
		},
		-- Must have Butterfly unlocked AND kill a spider
		UnlockRequirement = { HaveButterfly = true, Spiders = 1 },
		Description = "Apex aerial predator. Its sting is never forgotten.",
	},

	WebSpider = {
		Name        = "WebSpider",
		DisplayName = "Void Web Spider",
		Order       = 8,
		HP          = 2000,
		Damage      = 130,
		Speed       = 22,
		JumpPower   = 90,
		Scale       = 4.5,
		Color       = Color3.fromRGB(18, 0, 38),
		AltColor    = Color3.fromRGB(95, 0, 195),
		GlowColor   = Color3.fromRGB(150, 0, 255),
		LegCount    = 8,
		EyeCount    = 8,
		HasFangs    = true,
		Ability = {
			Name        = "Web Shot",
			Key         = "Q",
			Description = "Fire a precision web projectile that completely immobilises a target for 12 seconds.",
			Cooldown    = 12,
			Duration    = 12,
			Effect      = "WebShot",
			Color       = Color3.fromRGB(180, 175, 230),
			Range       = 60,
		},
		Ability2 = {
			Name        = "Grappling Hook",
			Key         = "E",
			Description = "Fire a silk hook that launches you to any surface up to 80 studs away.",
			Cooldown    = 5,
			Effect      = "GrapplingHook",
			Color       = Color3.fromRGB(140, 90, 210),
			Range       = 80,
		},
		UnlockRequirement = {
			Beetles      = 1000,
			Spiders      = 100,
			MegaSpiders  = 10,
			UltimateFrog = 1,
		},
		Description = "The undisputed apex predator of the forest. Master of shadow and silk.",
	},
}

-- ============================================================
-- ENEMY DEFINITIONS
-- ============================================================

BugForestConfig.Enemies = {
	Beetle = {
		Name           = "Beetle",
		DisplayName    = "Forest Beetle",
		HP             = 80,
		Damage         = 10,
		Speed          = 10,
		AttackRange    = 5,
		DetectionRange = 25,
		Scale          = 1.2,
		Color          = Color3.fromRGB(75, 48, 18),
		AltColor       = Color3.fromRGB(55, 32, 10),
		RespawnTime    = 15,
		KillRewards    = { BeetleKills = 1 },
	},

	MegaBeetle = {
		Name           = "MegaBeetle",
		DisplayName    = "Mega Boss Beetle",
		HP             = 3000,
		Damage         = 70,
		Speed          = 8,
		AttackRange    = 8,
		DetectionRange = 40,
		Scale          = 4.0,
		Color          = Color3.fromRGB(18, 10, 4),
		AltColor       = Color3.fromRGB(195, 155, 0),
		RespawnTime    = 300,
		KillRewards    = { BeetleKills = 5, MegaBeetleKills = 1 },
		IsBoss         = true,
		BossAbility    = "GroundSlam",
		AbilityCooldown = 8,
	},

	SpiderNPC = {
		Name           = "SpiderNPC",
		DisplayName    = "Forest Spider",
		HP             = 250,
		Damage         = 25,
		Speed          = 14,
		AttackRange    = 6,
		DetectionRange = 30,
		Scale          = 2.0,
		Color          = Color3.fromRGB(58, 38, 78),
		AltColor       = Color3.fromRGB(38, 18, 58),
		RespawnTime    = 30,
		KillRewards    = { SpiderKills = 1 },
	},

	MegaSpider = {
		Name           = "MegaSpider",
		DisplayName    = "Mega Boss Spider",
		HP             = 8000,
		Damage         = 120,
		Speed          = 10,
		AttackRange    = 10,
		DetectionRange = 50,
		Scale          = 6.0,
		Color          = Color3.fromRGB(8, 4, 18),
		AltColor       = Color3.fromRGB(115, 0, 195),
		RespawnTime    = 600,
		KillRewards    = { SpiderKills = 10, MegaSpiderKills = 1 },
		IsBoss         = true,
		BossAbility    = "WebCocoon",
		AbilityCooldown = 10,
	},

	UltimateFrog = {
		Name           = "UltimateFrog",
		DisplayName    = "Ultimate Yellow Spotted Frog",
		HP             = 75000,
		Damage         = 250,
		Speed          = 6,
		AttackRange    = 15,
		DetectionRange = 65,
		Scale          = 10.0,
		Color          = Color3.fromRGB(220, 220, 0),
		SpotColor      = Color3.fromRGB(8, 8, 8),
		BellyColor     = Color3.fromRGB(255, 240, 100),
		EyeColor       = Color3.fromRGB(255, 80, 0),
		RespawnTime    = 1800,
		KillRewards    = { UltimateFrogKills = 1 },
		IsBoss         = true,
		IsWorldBoss    = true,
		BossAbility    = "TongueSlap",
		Ability2       = "ToxicLeap",
		AbilityCooldown = 6,
		SpawnPosition  = Vector3.new(-220, 2, -220),
	},
}

-- ============================================================
-- FOREST GENERATION PARAMETERS
-- ============================================================

BugForestConfig.Forest = {
	Size            = 600,
	TreeCount       = 85,
	MushroomCount   = 65,
	RockCount       = 42,
	FlowerCount     = 130,
	FallenLogCount  = 18,
	GrassPatchCount = 110,
	FireflyCount    = 45,
	PuddleCount     = 9,

	TreeTypes = {
		{ Name = "Oak",     Weight = 40 },
		{ Name = "Pine",    Weight = 28 },
		{ Name = "Birch",   Weight = 22 },
		{ Name = "Ancient", Weight = 10 },
	},

	MushroomTypes = {
		{ CapColor = Color3.fromRGB(215, 55, 55),  StemColor = Color3.fromRGB(230, 215, 190), Glowing = false, GlowColor = nil,                           MinScale = 0.5, MaxScale = 2.0, Weight = 38 },
		{ CapColor = Color3.fromRGB(185, 158, 118), StemColor = Color3.fromRGB(215, 200, 175), Glowing = false, GlowColor = nil,                           MinScale = 0.5, MaxScale = 3.0, Weight = 30 },
		{ CapColor = Color3.fromRGB(55, 195, 78),  StemColor = Color3.fromRGB(200, 215, 180), Glowing = true,  GlowColor = Color3.fromRGB(0, 255, 100),   MinScale = 0.8, MaxScale = 2.5, Weight = 20 },
		{ CapColor = Color3.fromRGB(95, 25, 155),  StemColor = Color3.fromRGB(185, 175, 195), Glowing = true,  GlowColor = Color3.fromRGB(145, 0, 255),   MinScale = 1.0, MaxScale = 4.0, Weight = 12 },
	},
}

-- ============================================================
-- MINIGAME
-- ============================================================

BugForestConfig.Minigame = {
	Interval      = 600,   -- seconds between minigames
	WarnBefore    = 30,    -- seconds warning before start
	Duration      = 120,   -- seconds players have to complete obby
	MaxAbilities  = 10,    -- max bonus abilities per morph
	ObbyCenter    = Vector3.new(500, 100, 0),
}

-- ============================================================
-- BONUS ABILITIES (won from minigame)
-- ============================================================

BugForestConfig.BonusAbilities = {
	{ Name = "Sprint Burst",  Cooldown = 45, Effect = "SprintBurst",  Desc = "Speed +50% for 5 seconds." },
	{ Name = "Regen Aura",    Cooldown = 60, Effect = "RegenAura",    Desc = "Heal 5% HP/sec for 8 seconds." },
	{ Name = "Miniaturize",   Cooldown = 50, Effect = "SizeShrink",   Desc = "Shrink 50%, harder to hit, for 6 seconds." },
	{ Name = "Thorns",        Cooldown = 55, Effect = "Thorns",       Desc = "Reflect 30% damage for 8 seconds." },
	{ Name = "Super Leap",    Cooldown = 20, Effect = "Leap",         Desc = "Triple-height jump." },
	{ Name = "Earthquake",    Cooldown = 35, Effect = "Earthquake",   Desc = "Slam ground, knockback enemies in 15 studs." },
	{ Name = "Invisibility",  Cooldown = 60, Effect = "Invisibility", Desc = "Become invisible for 6 seconds." },
	{ Name = "Frenzy",        Cooldown = 50, Effect = "Frenzy",       Desc = "+75% attack speed & damage for 8 seconds." },
	{ Name = "Armor Pierce",  Cooldown = 40, Effect = "ArmorPierce",  Desc = "Next 5 attacks ignore all defence." },
	{ Name = "Life Steal",    Cooldown = 45, Effect = "LifeSteal",    Desc = "Heal 25% of damage dealt for 10 seconds." },
}

-- ============================================================
-- DATA
-- ============================================================

BugForestConfig.DataStoreKey = "BugForest_PlayerData_v2"

function BugForestConfig.GetDefaultPlayerData()
	return {
		CurrentMorph      = "Ladybug",
		UnlockedMorphs    = { Ladybug = true },
		TotalBeetleKills  = 0,
		MegaBeetleKills   = 0,
		TotalSpiderKills  = 0,
		MegaSpiderKills   = 0,
		UltimateFrogKills = 0,
		TotalKills        = 0,
		MorphAbilities    = {},   -- [morphName] = {abilityName, ...}
		MinigameWins      = 0,
	}
end

-- ============================================================
-- HELPERS
-- ============================================================

function BugForestConfig.GetSortedMorphs()
	local list = {}
	for name, data in pairs(BugForestConfig.Morphs) do
		table.insert(list, { name = name, order = data.Order })
	end
	table.sort(list, function(a, b) return a.order < b.order end)
	return list
end

function BugForestConfig.CanUnlock(playerData, morphName)
	local morph = BugForestConfig.Morphs[morphName]
	if not morph then return false end
	if not morph.UnlockRequirement then return true end
	local req = morph.UnlockRequirement
	local pd  = playerData

	if req.Beetles      and (pd.TotalBeetleKills  or 0) < req.Beetles      then return false end
	if req.MegaBeetles  and (pd.MegaBeetleKills   or 0) < req.MegaBeetles  then return false end
	if req.Spiders      and (pd.TotalSpiderKills  or 0) < req.Spiders      then return false end
	if req.MegaSpiders  and (pd.MegaSpiderKills   or 0) < req.MegaSpiders  then return false end
	if req.UltimateFrog and (pd.UltimateFrogKills or 0) < req.UltimateFrog then return false end
	if req.HaveButterfly and not pd.UnlockedMorphs["Butterfly"]             then return false end
	return true
end

function BugForestConfig.GetUnmetRequirements(playerData, morphName)
	local morph = BugForestConfig.Morphs[morphName]
	if not morph or not morph.UnlockRequirement then return {} end
	local req  = morph.UnlockRequirement
	local pd   = playerData
	local msgs = {}

	if req.Beetles      then table.insert(msgs, string.format("Beetles %d/%d",      pd.TotalBeetleKills  or 0, req.Beetles))      end
	if req.MegaBeetles  then table.insert(msgs, string.format("Mega Beetles %d/%d", pd.MegaBeetleKills   or 0, req.MegaBeetles))  end
	if req.Spiders      then table.insert(msgs, string.format("Spiders %d/%d",      pd.TotalSpiderKills  or 0, req.Spiders))      end
	if req.MegaSpiders  then table.insert(msgs, string.format("Mega Spiders %d/%d", pd.MegaSpiderKills   or 0, req.MegaSpiders))  end
	if req.UltimateFrog then table.insert(msgs, string.format("Ult. Frogs %d/%d",   pd.UltimateFrogKills or 0, req.UltimateFrog)) end
	if req.HaveButterfly and not pd.UnlockedMorphs["Butterfly"] then
		table.insert(msgs, "Unlock Butterfly first")
	end
	return msgs
end

return BugForestConfig
