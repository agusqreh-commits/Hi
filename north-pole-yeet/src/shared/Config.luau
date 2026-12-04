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
		MaxLevel = 5,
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
} :: { Throwable }

export type Pet = {
	Id: string,
	Name: string,
	Rarity: string,
	Chance: number,
	PowerBonus: number,
	CoinBonus: number,
}

Config.Pets = {
	{ Id = "Reindeer", Name = "Baby Reindeer", Rarity = "Common", Chance = 60, PowerBonus = 0.15, CoinBonus = 0.10 },
	{ Id = "Puppy", Name = "Gingerbread Puppy", Rarity = "Uncommon", Chance = 25, PowerBonus = 0.30, CoinBonus = 0.25 },
	{ Id = "Penguin", Name = "Festive Penguin", Rarity = "Rare", Chance = 12, PowerBonus = 0.60, CoinBonus = 0.50 },
	{ Id = "IceDragon", Name = "Frosty Ice Dragon", Rarity = "Legendary", Chance = 3, PowerBonus = 1.50, CoinBonus = 1.20 },
} :: { Pet }

Config.Egg = {
	Name = "HOLIDAY EGG",
	Cost = 600,
	TripleCost = 1650,
	PetSlotBaseCost = 8000,
	PetSlotGrowth = 3,
}

Config.RarityColors = {
	Common = Color3.fromRGB(159, 238, 0),
	Uncommon = Color3.fromRGB(255, 255, 0),
	Rare = Color3.fromRGB(82, 137, 255),
	Legendary = Color3.fromRGB(255, 70, 70),
} :: { [string]: Color3 }

export type Zone = {
	Index: number,
	Id: string,
	Name: string,
	Short: string,
	UnlockCost: number,
	UnlockDistance: number,
	CoinMult: number,
	Origin: Vector3,
	-- Highest a throw may rise above the pad (indoor zones have a roof).
	MaxApex: number?,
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
		-- The rafters sit 262 studs up.
		MaxApex = 225,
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
	{ Id = "Hatch3", Text = "Hatch 3 Holiday Eggs", Stat = "Hatch", Goal = 3, Reward = 800 },
} :: { Quest }
Config.QuestsPerDay = 3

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
