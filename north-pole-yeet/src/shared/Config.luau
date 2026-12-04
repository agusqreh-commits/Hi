--!strict
-- All balancing data for North Pole Yeet!. The server is authoritative; the
-- client reads the same tables to render prices and the trajectory preview.

local Config = {}

-- 1 stud is shown as 1 metre in the HUD.
Config.BaseLaunchSpeed = 100 -- studs/s at full charge with no upgrades (~50m flat, ~60m Perfect)
Config.MinChargeFactor = 0.35 -- speed factor at an empty meter
Config.MaxPowerMultiplier = 60 -- hard cap on the combined distance multiplier
Config.PerfectSpeedBoost = math.sqrt(1.5) -- 1.5x distance on a Perfect Yeet
Config.PerfectCoinBoost = 1.5
Config.SweetSpotCenter = 0.88
Config.ChargeCycleSeconds = 1.25 -- needle travel time from empty to full
Config.ThrowCooldown = 1.0
Config.ProjectileLifetime = 14
Config.LaunchPadRadius = 16
Config.MaxCombo = 50
Config.CoinsPerMetre = 1
Config.CheerPerMetre = 0.5
Config.MaxPetSlots = 6
Config.BasePetSlots = 3

export type Upgrade = {
	Id: string,
	Name: string,
	Desc: string,
	IconType: string,
	BaseCost: number,
	Growth: number,
	MaxLevel: number,
}

Config.Upgrades = {
	{
		Id = "Power",
		Name = "THROW POWER",
		Desc = "+12% throw distance",
		IconType = "Bolt",
		BaseCost = 40,
		Growth = 1.32,
		MaxLevel = 60,
	},
	{
		Id = "Grip",
		Name = "GRIP STRENGTH",
		Desc = "Lift heavier throwables",
		IconType = "Shield",
		BaseCost = 200,
		Growth = 4.2,
		MaxLevel = 8,
	},
	{
		Id = "SweetSpot",
		Name = "SWEET SPOT",
		Desc = "Wider Perfect Yeet zone",
		IconType = "Gem",
		BaseCost = 120,
		Growth = 1.75,
		MaxLevel = 10,
	},
	{
		Id = "CoinMult",
		Name = "COIN MULTIPLIER",
		Desc = "+10% Jingle Coins",
		IconType = "CoinStack",
		BaseCost = 150,
		Growth = 1.38,
		MaxLevel = 50,
	},
} :: { Upgrade }

export type Throwable = {
	Id: string,
	Name: string,
	Short: string,
	Tier: number,
	Cost: number,
	GripRequired: number,
	DistanceMult: number,
	CoinMult: number,
	XPMult: number,
	GravityScale: number,
	Elasticity: number,
	RingHitboxMult: number,
	RingComboBonus: number,
	BullseyeCoinBonus: number,
	BossDamage: number,
	Perk: string,
	TrailColor: Color3,
}

Config.Throwables = {
	{
		Id = "Snowball",
		Name = "Packed Shiny Snowball",
		Short = "SNOWBALL",
		Tier = 1,
		Cost = 0,
		GripRequired = 0,
		DistanceMult = 1.0,
		CoinMult = 1.0,
		XPMult = 1.0,
		GravityScale = 1.0,
		Elasticity = 0.7,
		RingHitboxMult = 1.0,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 1.0,
		BossDamage = 10,
		Perk = "Bouncy on ice",
		TrailColor = Color3.fromRGB(200, 235, 255),
	},
	{
		Id = "Present",
		Name = "Red & Gold Present Box",
		Short = "PRESENT",
		Tier = 2,
		Cost = 250,
		GripRequired = 1,
		DistanceMult = 1.06,
		CoinMult = 1.6,
		XPMult = 1.0,
		GravityScale = 1.0,
		Elasticity = 0.25,
		RingHitboxMult = 1.0,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 1.25,
		BossDamage = 20,
		Perk = "+25% coins on bullseye",
		TrailColor = Color3.fromRGB(255, 70, 70),
	},
	{
		Id = "CandyCane",
		Name = "Giant Candy Cane",
		Short = "CANDY CANE",
		Tier = 3,
		Cost = 1200,
		GripRequired = 2,
		DistanceMult = 1.12,
		CoinMult = 2.5,
		XPMult = 1.0,
		GravityScale = 1.0,
		Elasticity = 0.3,
		RingHitboxMult = 1.6,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 1.0,
		BossDamage = 35,
		Perk = "Boomerang spin, wide ring hitbox",
		TrailColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Id = "Bauble",
		Name = "Glowing Glass Bauble",
		Short = "BAUBLE",
		Tier = 4,
		Cost = 5000,
		GripRequired = 3,
		DistanceMult = 1.1,
		CoinMult = 4.0,
		XPMult = 1.0,
		GravityScale = 0.65,
		Elasticity = 0.2,
		RingHitboxMult = 1.2,
		RingComboBonus = 1.5,
		BullseyeCoinBonus = 1.0,
		BossDamage = 60,
		Perk = "Floaty arc, +50% ring combo",
		TrailColor = Color3.fromRGB(120, 220, 255),
	},
	{
		Id = "Gingerbread",
		Name = "Smiling Gingerbread Man",
		Short = "GINGERBREAD",
		Tier = 5,
		Cost = 18000,
		GripRequired = 4,
		DistanceMult = 1.2,
		CoinMult = 6.5,
		XPMult = 2.0,
		GravityScale = 1.0,
		Elasticity = 0.85,
		RingHitboxMult = 1.1,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 1.0,
		BossDamage = 100,
		Perk = "Wild bounces, +100% Cheer XP",
		TrailColor = Color3.fromRGB(205, 133, 63),
	},
	{
		Id = "Sleigh",
		Name = "Miniature Golden Sleigh",
		Short = "GOLDEN SLEIGH",
		Tier = 6,
		Cost = 75000,
		GripRequired = 5,
		DistanceMult = 1.3,
		CoinMult = 10.0,
		XPMult = 1.5,
		GravityScale = 1.0,
		Elasticity = 0.15,
		RingHitboxMult = 1.2,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 1.0,
		BossDamage = 180,
		Perk = "Yeti hit: 2x Server Cheer Burst",
		TrailColor = Color3.fromRGB(255, 205, 60),
	},
	{
		Id = "Lollipop",
		Name = "Swirly Giant Lollipop",
		Short = "LOLLIPOP",
		Tier = 7,
		Cost = 300000,
		GripRequired = 6,
		DistanceMult = 1.4,
		CoinMult = 15.0,
		XPMult = 2.5,
		GravityScale = 1.0,
		Elasticity = 0.45,
		RingHitboxMult = 1.3,
		RingComboBonus = 1.0,
		BullseyeCoinBonus = 2.0,
		BossDamage = 260,
		Perk = "Sugar rush: 2x bullseye coins",
		TrailColor = Color3.fromRGB(255, 110, 200),
	},
	{
		Id = "SnowGlobe",
		Name = "Magic Snow Globe",
		Short = "SNOW GLOBE",
		Tier = 8,
		Cost = 1500000,
		GripRequired = 7,
		DistanceMult = 1.5,
		CoinMult = 24.0,
		XPMult = 3.0,
		GravityScale = 0.85,
		Elasticity = 0.6,
		RingHitboxMult = 1.3,
		RingComboBonus = 1.5,
		BullseyeCoinBonus = 1.0,
		BossDamage = 340,
		Perk = "Floaty, +50% ring combo",
		TrailColor = Color3.fromRGB(170, 230, 255),
	},
	{
		Id = "StarComet",
		Name = "Shooting Star Comet",
		Short = "STAR COMET",
		Tier = 9,
		Cost = 6000000,
		GripRequired = 8,
		DistanceMult = 1.65,
		CoinMult = 40.0,
		XPMult = 4.0,
		GravityScale = 0.8,
		Elasticity = 0.1,
		RingHitboxMult = 1.8,
		RingComboBonus = 1.25,
		BullseyeCoinBonus = 1.5,
		BossDamage = 480,
		Perk = "Huge ring hitbox, blazing trail",
		TrailColor = Color3.fromRGB(255, 240, 120),
	},
} :: { Throwable }

export type Pet = {
	Id: string,
	Name: string,
	Egg: string,
	Rarity: string,
	Chance: number, -- relative weight inside its egg
	PowerBonus: number,
	CoinBonus: number,
}

-- Every zone sells its own egg; later eggs cost more and hold stronger pets.
Config.Pets = {
	-- Holiday Egg (Cozy Toy Village)
	{ Id = "Reindeer", Name = "Baby Reindeer", Egg = "Holiday", Rarity = "Common", Chance = 60, PowerBonus = 0.15, CoinBonus = 0.10 },
	{ Id = "Puppy", Name = "Gingerbread Puppy", Egg = "Holiday", Rarity = "Uncommon", Chance = 25, PowerBonus = 0.30, CoinBonus = 0.25 },
	{ Id = "Penguin", Name = "Festive Penguin", Egg = "Holiday", Rarity = "Rare", Chance = 12, PowerBonus = 0.60, CoinBonus = 0.50 },
	{ Id = "IceDragon", Name = "Frosty Ice Dragon", Egg = "Holiday", Rarity = "Legendary", Chance = 3, PowerBonus = 1.50, CoinBonus = 1.20 },
	-- Toy Egg (Santa's Toy Workshop)
	{ Id = "ToySoldier", Name = "Tin Toy Soldier", Egg = "Toy", Rarity = "Common", Chance = 55, PowerBonus = 0.40, CoinBonus = 0.35 },
	{ Id = "TeddyBear", Name = "Cuddly Teddy Bear", Egg = "Toy", Rarity = "Uncommon", Chance = 28, PowerBonus = 0.60, CoinBonus = 0.55 },
	{ Id = "RoboElf", Name = "Wind-Up Robo Elf", Egg = "Toy", Rarity = "Rare", Chance = 13, PowerBonus = 1.00, CoinBonus = 0.90 },
	{ Id = "JackInBox", Name = "Jack-in-the-Box", Egg = "Toy", Rarity = "Epic", Chance = 3.5, PowerBonus = 1.80, CoinBonus = 1.60 },
	{ Id = "Nutcracker", Name = "Royal Nutcracker", Egg = "Toy", Rarity = "Legendary", Chance = 0.5, PowerBonus = 2.60, CoinBonus = 2.40 },
	-- Frost Egg (Aurora Glacier Peak)
	{ Id = "ArcticFox", Name = "Arctic Fox", Egg = "Frost", Rarity = "Common", Chance = 55, PowerBonus = 0.70, CoinBonus = 0.60 },
	{ Id = "SnowOwl", Name = "Snowy Owl", Egg = "Frost", Rarity = "Uncommon", Chance = 28, PowerBonus = 1.00, CoinBonus = 0.90 },
	{ Id = "PolarCub", Name = "Polar Bear Cub", Egg = "Frost", Rarity = "Rare", Chance = 13, PowerBonus = 1.50, CoinBonus = 1.40 },
	{ Id = "FrostWolf", Name = "Frost Wolf", Egg = "Frost", Rarity = "Epic", Chance = 3.5, PowerBonus = 2.40, CoinBonus = 2.20 },
	{ Id = "IcePhoenix", Name = "Ice Phoenix", Egg = "Frost", Rarity = "Legendary", Chance = 0.5, PowerBonus = 3.40, CoinBonus = 3.20 },
	-- Candy Egg (Candy Cane Forest)
	{ Id = "GummyBear", Name = "Gummy Bear", Egg = "Candy", Rarity = "Common", Chance = 55, PowerBonus = 1.00, CoinBonus = 0.90 },
	{ Id = "MintBunny", Name = "Peppermint Bunny", Egg = "Candy", Rarity = "Uncommon", Chance = 28, PowerBonus = 1.40, CoinBonus = 1.30 },
	{ Id = "CupcakeCat", Name = "Cupcake Cat", Egg = "Candy", Rarity = "Rare", Chance = 13, PowerBonus = 2.00, CoinBonus = 1.90 },
	{ Id = "CandyUnicorn", Name = "Lollipop Unicorn", Egg = "Candy", Rarity = "Epic", Chance = 3.5, PowerBonus = 3.00, CoinBonus = 2.90 },
	{ Id = "ChocoDragon", Name = "Chocolate Dragon", Egg = "Candy", Rarity = "Legendary", Chance = 0.5, PowerBonus = 4.20, CoinBonus = 4.00 },
	-- Cloud Egg (Snowglobe Sky Islands)
	{ Id = "CloudSheep", Name = "Cloud Sheep", Egg = "Cloud", Rarity = "Common", Chance = 55, PowerBonus = 1.40, CoinBonus = 1.30 },
	{ Id = "BalloonPig", Name = "Balloon Piglet", Egg = "Cloud", Rarity = "Uncommon", Chance = 28, PowerBonus = 1.90, CoinBonus = 1.80 },
	{ Id = "SkyWhale", Name = "Baby Sky Whale", Egg = "Cloud", Rarity = "Rare", Chance = 13, PowerBonus = 2.60, CoinBonus = 2.50 },
	{ Id = "AngelCorgi", Name = "Angel Corgi", Egg = "Cloud", Rarity = "Epic", Chance = 3.5, PowerBonus = 3.80, CoinBonus = 3.60 },
	{ Id = "ThunderGriffin", Name = "Thunder Griffin", Egg = "Cloud", Rarity = "Legendary", Chance = 0.5, PowerBonus = 5.20, CoinBonus = 5.00 },
	-- Cosmic Egg (Starlight Galaxy)
	{ Id = "AstroPup", Name = "Astro Pup", Egg = "Cosmic", Rarity = "Common", Chance = 55, PowerBonus = 1.80, CoinBonus = 1.70 },
	{ Id = "MoonBunny", Name = "Moon Bunny", Egg = "Cosmic", Rarity = "Uncommon", Chance = 28, PowerBonus = 2.40, CoinBonus = 2.30 },
	{ Id = "AlienBlob", Name = "Jelly Alien", Egg = "Cosmic", Rarity = "Rare", Chance = 13, PowerBonus = 3.30, CoinBonus = 3.20 },
	{ Id = "CometCat", Name = "Comet Cat", Egg = "Cosmic", Rarity = "Epic", Chance = 3.45, PowerBonus = 4.60, CoinBonus = 4.50 },
	{ Id = "NebulaDragon", Name = "Nebula Dragon", Egg = "Cosmic", Rarity = "Legendary", Chance = 0.5, PowerBonus = 6.50, CoinBonus = 6.30 },
	{ Id = "StarReindeer", Name = "Starlight Reindeer", Egg = "Cosmic", Rarity = "Mythic", Chance = 0.05, PowerBonus = 10.0, CoinBonus = 10.0 },
} :: { Pet }

export type Egg = {
	Id: string,
	Name: string,
	Zone: number,
	Cost: number,
	TripleCost: number,
	Shell: Color3,
	Band: Color3,
	Accent: Color3,
}

Config.Eggs = {
	{ Id = "Holiday", Name = "HOLIDAY EGG", Zone = 1, Cost = 600, TripleCost = 1650, Shell = Color3.fromRGB(220, 38, 50), Band = Color3.fromRGB(40, 160, 70), Accent = Color3.fromRGB(255, 205, 60) },
	{ Id = "Toy", Name = "TOY EGG", Zone = 2, Cost = 6000, TripleCost = 16500, Shell = Color3.fromRGB(60, 110, 230), Band = Color3.fromRGB(255, 205, 60), Accent = Color3.fromRGB(220, 38, 50) },
	{ Id = "Frost", Name = "FROST EGG", Zone = 3, Cost = 40000, TripleCost = 110000, Shell = Color3.fromRGB(150, 225, 255), Band = Color3.fromRGB(255, 255, 255), Accent = Color3.fromRGB(80, 255, 220) },
	{ Id = "Candy", Name = "CANDY EGG", Zone = 4, Cost = 200000, TripleCost = 550000, Shell = Color3.fromRGB(255, 140, 200), Band = Color3.fromRGB(255, 255, 255), Accent = Color3.fromRGB(120, 230, 140) },
	{ Id = "Cloud", Name = "CLOUD EGG", Zone = 5, Cost = 900000, TripleCost = 2475000, Shell = Color3.fromRGB(245, 248, 255), Band = Color3.fromRGB(140, 200, 255), Accent = Color3.fromRGB(255, 220, 120) },
	{ Id = "Cosmic", Name = "COSMIC EGG", Zone = 6, Cost = 4000000, TripleCost = 11000000, Shell = Color3.fromRGB(60, 30, 120), Band = Color3.fromRGB(170, 100, 255), Accent = Color3.fromRGB(255, 240, 140) },
} :: { Egg }

Config.PetSlotBaseCost = 8000
Config.PetSlotGrowth = 3

Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
Config.RarityColors = {
	Common = Color3.fromRGB(159, 238, 0),
	Uncommon = Color3.fromRGB(255, 255, 0),
	Rare = Color3.fromRGB(82, 137, 255),
	Epic = Color3.fromRGB(190, 90, 255),
	Legendary = Color3.fromRGB(255, 70, 70),
	Mythic = Color3.fromRGB(255, 110, 220),
} :: { [string]: Color3 }

-- Hatches at or above this rarity are announced to the whole server.
Config.AnnounceRarity = "Epic"

export type Zone = {
	Index: number,
	Id: string,
	Name: string,
	Short: string,
	UnlockCost: number,
	UnlockDistance: number,
	CoinMult: number,
	Origin: Vector3,
	-- Height of the landing ground relative to Origin.
	GroundY: number,
	-- Multiplies gravity for every throw in the zone (lower = floatier, longer throws).
	Gravity: number,
	Egg: string,
	Indoor: boolean,
	-- Highest a throw may rise above the pad (indoor zones have a roof).
	MaxApex: number?,
	-- Distance from the pad to the far wall of an indoor zone.
	RunwayEnd: number?,
}

-- Zones sit 4,000 studs apart on the X axis; every runway points along +Z.
Config.Zones = {
	{
		Index = 1,
		Id = "Village",
		Name = "Cozy Toy Village",
		Short = "TOY VILLAGE",
		UnlockCost = 0,
		UnlockDistance = 0,
		CoinMult = 1,
		Origin = Vector3.new(0, 0, 0),
		GroundY = 0,
		Gravity = 1,
		Egg = "Holiday",
		Indoor = false,
	},
	{
		Index = 2,
		Id = "Workshop",
		Name = "Santa's Toy Workshop",
		Short = "TOY WORKSHOP",
		UnlockCost = 5000,
		UnlockDistance = 200,
		CoinMult = 2,
		Origin = Vector3.new(4000, 0, 0),
		GroundY = 0,
		Gravity = 1,
		Egg = "Toy",
		Indoor = true,
		-- The rafters sit 262 studs up and the far wall is 1,440 studs from the pad.
		MaxApex = 225,
		RunwayEnd = 1440,
	},
	{
		Index = 3,
		Id = "Glacier",
		Name = "Aurora Glacier Peak",
		Short = "AURORA GLACIER",
		UnlockCost = 35000,
		UnlockDistance = 500,
		CoinMult = 4,
		Origin = Vector3.new(8000, 0, 0),
		GroundY = -30,
		Gravity = 1,
		Egg = "Frost",
		Indoor = false,
	},
	{
		Index = 4,
		Id = "Candy",
		Name = "Candy Cane Forest",
		Short = "CANDY FOREST",
		UnlockCost = 150000,
		UnlockDistance = 800,
		CoinMult = 7,
		Origin = Vector3.new(12000, 0, 0),
		GroundY = 0,
		Gravity = 1,
		Egg = "Candy",
		Indoor = false,
	},
	{
		Index = 5,
		Id = "Sky",
		Name = "Snowglobe Sky Islands",
		Short = "SKY ISLANDS",
		UnlockCost = 600000,
		UnlockDistance = 1100,
		CoinMult = 12,
		Origin = Vector3.new(16000, 0, 0),
		GroundY = -80,
		Gravity = 0.8,
		Egg = "Cloud",
		Indoor = false,
	},
	{
		Index = 6,
		Id = "Galaxy",
		Name = "Starlight Galaxy",
		Short = "STAR GALAXY",
		UnlockCost = 2500000,
		UnlockDistance = 1500,
		CoinMult = 20,
		Origin = Vector3.new(20000, 0, 0),
		GroundY = 0,
		Gravity = 0.6,
		Egg = "Cosmic",
		Indoor = false,
	},
} :: { Zone }
Config.ZoneSpacing = 4000

Config.Rebirth = {
	BaseCost = 150000,
	CostGrowth = 2.5,
	BonusPerRebirth = 0.5,
}

Config.Boss = {
	MaxHealth = 6000,
	RespawnSeconds = 45,
	PinataCoins = 4000,
	CheerBurstSeconds = 60,
	CheerBurstMult = 2,
}

export type Quest = {
	Id: string,
	Text: string,
	Stat: string,
	Goal: number,
	Reward: number,
	-- Only offered once this zone is unlocked.
	Zone: number?,
}

-- Santa Coach rotates three of these per player per UTC day.
Config.Quests = {
	{ Id = "Chimney3", Text = "Score 3 Chimney Dunks", Stat = "Chimney", Goal = 3, Reward = 400 },
	{ Id = "Reach200", Text = "Reach 200m in one throw", Stat = "MaxDistance", Goal = 200, Reward = 750 },
	{ Id = "Rings10", Text = "Fly through 10 rings", Stat = "Ring", Goal = 10, Reward = 500 },
	{ Id = "Perfect5", Text = "Land 5 Perfect Yeets", Stat = "Perfect", Goal = 5, Reward = 450 },
	{ Id = "Snowman3", Text = "Knock over 3 Snowmen", Stat = "Snowman", Goal = 3, Reward = 500 },
	{ Id = "Throws25", Text = "Yeet 25 throwables", Stat = "Throws", Goal = 25, Reward = 300 },
	{ Id = "Bullseye2", Text = "Hit 2 Bullseyes", Stat = "Bullseye", Goal = 2, Reward = 600 },
	{ Id = "Hatch3", Text = "Hatch 3 eggs", Stat = "Hatch", Goal = 3, Reward = 800 },
	{ Id = "Gumdrop4", Text = "Bounce off 4 Gumdrops", Stat = "Gumdrop", Goal = 4, Reward = 2500, Zone = 4 },
	{ Id = "Island3", Text = "Land on 3 Sky Islands", Stat = "Island", Goal = 3, Reward = 4000, Zone = 5 },
	{ Id = "Planet2", Text = "Hit 2 Planets", Stat = "Planet", Goal = 2, Reward = 6000, Zone = 6 },
	{ Id = "Spin1", Text = "Spin the Lucky Wheel", Stat = "Spin", Goal = 1, Reward = 500 },
	{ Id = "Reach1000", Text = "Reach 1,000m in one throw", Stat = "MaxDistance", Goal = 1000, Reward = 5000 },
} :: { Quest }
Config.QuestsPerDay = 3

-- Rewards -------------------------------------------------------------------

export type Reward = { Kind: string, Amount: number, Id: string? }
-- Kind: "Coins" (Amount is scaled by the player's best zone), "Spins", "Egg"
-- (free hatch of egg Id), "Boost" (Id = boost, Amount = seconds).

-- Day 1..7 of the login streak; the streak resets after a missed day.
Config.DailyRewards = {
	{ Kind = "Coins", Amount = 500 },
	{ Kind = "Spins", Amount = 1 },
	{ Kind = "Coins", Amount = 1500 },
	{ Kind = "Boost", Id = "Coins2x", Amount = 600 },
	{ Kind = "Coins", Amount = 4000 },
	{ Kind = "Spins", Amount = 3 },
	{ Kind = "Egg", Id = "Best", Amount = 1 },
} :: { Reward }

-- Session playtime gifts (minutes since joining).
Config.PlaytimeGifts = {
	{ Minutes = 2, Reward = { Kind = "Coins", Amount = 300 } },
	{ Minutes = 5, Reward = { Kind = "Spins", Amount = 1 } },
	{ Minutes = 10, Reward = { Kind = "Coins", Amount = 1500 } },
	{ Minutes = 15, Reward = { Kind = "Boost", Id = "Power2x", Amount = 300 } },
	{ Minutes = 25, Reward = { Kind = "Coins", Amount = 5000 } },
	{ Minutes = 40, Reward = { Kind = "Spins", Amount = 2 } },
	{ Minutes = 60, Reward = { Kind = "Egg", Id = "Best", Amount = 1 } },
} :: { { Minutes: number, Reward: Reward } }

-- Lucky Wheel: one free spin every FreeSpinMinutes, plus spins from rewards.
Config.FreeSpinMinutes = 15
Config.WheelPrizes = {
	{ Label = "COINS", Weight = 30, Reward = { Kind = "Coins", Amount = 800 }, Color = Color3.fromRGB(255, 205, 60) },
	{ Label = "2X COINS", Weight = 16, Reward = { Kind = "Boost", Id = "Coins2x", Amount = 300 }, Color = Color3.fromRGB(80, 200, 90) },
	{ Label = "BIG COINS", Weight = 14, Reward = { Kind = "Coins", Amount = 3000 }, Color = Color3.fromRGB(255, 150, 40) },
	{ Label = "2X POWER", Weight = 14, Reward = { Kind = "Boost", Id = "Power2x", Amount = 300 }, Color = Color3.fromRGB(80, 160, 255) },
	{ Label = "LUCKY", Weight = 10, Reward = { Kind = "Boost", Id = "Luck", Amount = 600 }, Color = Color3.fromRGB(190, 90, 255) },
	{ Label = "+1 SPIN", Weight = 8, Reward = { Kind = "Spins", Amount = 1 }, Color = Color3.fromRGB(255, 255, 255) },
	{ Label = "FREE EGG", Weight = 6, Reward = { Kind = "Egg", Id = "Best", Amount = 1 }, Color = Color3.fromRGB(255, 110, 220) },
	{ Label = "JACKPOT", Weight = 2, Reward = { Kind = "Coins", Amount = 25000 }, Color = Color3.fromRGB(220, 38, 50) },
}

export type Boost = { Id: string, Name: string, Icon: string, Color: Color3 }
Config.Boosts = {
	{ Id = "Coins2x", Name = "2x Coins", Icon = "💰", Color = Color3.fromRGB(255, 205, 60) },
	{ Id = "Power2x", Name = "2x Power", Icon = "💪", Color = Color3.fromRGB(80, 160, 255) },
	{ Id = "Luck", Name = "Lucky Hatch", Icon = "🍀", Color = Color3.fromRGB(80, 220, 120) },
} :: { Boost }
-- Lucky Hatch multiplies the weight of Rare-and-better pets.
Config.LuckBoostMult = 2.5

-- One-time rewards for a new best distance.
Config.Milestones = {
	{ Distance = 100, Coins = 250 },
	{ Distance = 250, Coins = 1000 },
	{ Distance = 500, Coins = 4000 },
	{ Distance = 800, Coins = 15000 },
	{ Distance = 1100, Coins = 50000 },
	{ Distance = 1500, Coins = 150000 },
	{ Distance = 2000, Coins = 400000 },
	{ Distance = 3000, Coins = 1200000 },
	{ Distance = 4500, Coins = 4000000 },
	{ Distance = 6000, Coins = 12000000 },
}

-- Lookup helpers -------------------------------------------------------------

function Config.GetUpgrade(id: string): Upgrade?
	for _, u in Config.Upgrades do
		if u.Id == id then
			return u
		end
	end
	return nil
end

function Config.GetThrowable(id: string): Throwable?
	for _, t in Config.Throwables do
		if t.Id == id then
			return t
		end
	end
	return nil
end

function Config.GetPet(id: string): Pet?
	for _, p in Config.Pets do
		if p.Id == id then
			return p
		end
	end
	return nil
end

function Config.GetEgg(id: string): Egg?
	for _, e in Config.Eggs do
		if e.Id == id then
			return e
		end
	end
	return nil
end

function Config.ZoneEgg(zoneIndex: number): Egg
	local zone = Config.Zones[zoneIndex] or Config.Zones[1]
	return Config.GetEgg(zone.Egg) or Config.Eggs[1]
end

function Config.RarityRank(rarity: string): number
	return table.find(Config.RarityOrder, rarity) or 1
end

function Config.GetQuest(id: string): Quest?
	for _, q in Config.Quests do
		if q.Id == id then
			return q
		end
	end
	return nil
end

function Config.ZoneFromPosition(pos: Vector3): number
	local index = math.floor((pos.X + Config.ZoneSpacing / 2) / Config.ZoneSpacing) + 1
	return math.clamp(index, 1, #Config.Zones)
end

return Config
