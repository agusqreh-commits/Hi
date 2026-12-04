--!strict
-- Pure math shared by the server (authoritative) and the client (preview/UI).

local Config = require(script.Parent.Config)

local Formulas = {}

export type Levels = { [string]: number }

export type State = {
	Coins: number,
	Cheer: number,
	BestDistance: number,
	Rebirths: number,
	Levels: Levels,
	Throwables: { [string]: boolean },
	Equipped: string,
	Pets: { [string]: number },
	EquippedPets: { string },
	PetSlots: number,
	Zones: { [string]: boolean },
	CurrentZone: number,
	Quests: { Day: number, Active: { { Id: string, Progress: number, Claimed: boolean } } },
	FollowCam: boolean,
	-- Rewards (see Config.DailyRewards / PlaytimeGifts / WheelPrizes / Milestones).
	Spins: number,
	NextFreeSpin: number, -- server time when the free wheel spin is ready
	DailyStreak: number, -- days claimed in the current streak
	LastDailyDay: number, -- UTC day number of the last daily claim
	Boosts: { [string]: number }, -- boost id -> server time it expires
	MilestonesClaimed: number, -- how many Config.Milestones have been paid
	SessionStart: number, -- server time the player joined (not meaningful across sessions)
	GiftsClaimed: { [string]: boolean }, -- playtime gift index (as a string) -> claimed this session
}

function Formulas.Level(state: State, id: string): number
	return state.Levels[id] or 0
end

function Formulas.UpgradeCost(id: string, level: number): number?
	local upgrade = Config.GetUpgrade(id)
	if not upgrade or level >= upgrade.MaxLevel then
		return nil
	end
	return math.floor(upgrade.BaseCost * upgrade.Growth ^ level)
end

function Formulas.RebirthMultiplier(state: State): number
	return 1 + Config.Rebirth.BonusPerRebirth * state.Rebirths
end

function Formulas.PetBonuses(state: State): (number, number)
	local power, coins = 0, 0
	for _, petId in state.EquippedPets do
		local pet = Config.GetPet(petId)
		if pet then
			power += pet.PowerBonus
			coins += pet.CoinBonus
		end
	end
	return power, coins
end

-- Server-synchronised clock on both server and client (os.time under Lune).
function Formulas.Now(): number
	local ws = (workspace :: any)
	if ws and ws.GetServerTimeNow then
		return ws:GetServerTimeNow()
	end
	return os.time()
end

function Formulas.BoostTimeLeft(state: State, id: string, now: number?): number
	local expires = state.Boosts and state.Boosts[id]
	if not expires then
		return 0
	end
	return math.max(0, expires - (now or Formulas.Now()))
end

-- Distance multiplier from upgrades, pets, rebirths and the 2x Power boost (capped).
function Formulas.PowerMultiplier(state: State): number
	local petPower = Formulas.PetBonuses(state)
	local mult = (1 + 0.12 * Formulas.Level(state, "Power")) * (1 + petPower) * Formulas.RebirthMultiplier(state)
	if Formulas.BoostTimeLeft(state, "Power2x") > 0 then
		mult *= 2
	end
	return math.min(mult, Config.MaxPowerMultiplier)
end

function Formulas.CoinMultiplier(state: State): number
	local _, petCoins = Formulas.PetBonuses(state)
	local mult = (1 + 0.1 * Formulas.Level(state, "CoinMult")) * (1 + petCoins) * Formulas.RebirthMultiplier(state)
	if Formulas.BoostTimeLeft(state, "Coins2x") > 0 then
		mult *= 2
	end
	return mult
end

function Formulas.SweetSpotWidth(state: State): number
	return 0.08 + 0.015 * Formulas.Level(state, "SweetSpot")
end

function Formulas.SweetSpotRange(state: State): (number, number)
	local half = Formulas.SweetSpotWidth(state) / 2
	local center = Config.SweetSpotCenter
	return math.max(0, center - half), math.min(1, center + half)
end

function Formulas.IsPerfect(state: State, charge: number): boolean
	local lo, hi = Formulas.SweetSpotRange(state)
	return charge >= lo and charge <= hi
end

-- Needle position for a charge that has been held for `t` seconds (ping-pong 0..1).
function Formulas.ChargeAt(t: number): number
	local phase = (t / Config.ChargeCycleSeconds) % 2
	return if phase <= 1 then phase else 2 - phase
end

function Formulas.LaunchSpeed(state: State, throwableId: string, charge: number, perfect: boolean): number
	local throwable = Config.GetThrowable(throwableId) or Config.Throwables[1]
	local chargeFactor = Config.MinChargeFactor + (1 - Config.MinChargeFactor) * math.clamp(charge, 0, 1)
	local distanceMult = Formulas.PowerMultiplier(state) * throwable.DistanceMult
	-- Range grows with v², so scale speed by sqrt to make multipliers act on distance.
	local speed = Config.BaseLaunchSpeed * chargeFactor * math.sqrt(distanceMult)
	if perfect then
		speed *= Config.PerfectSpeedBoost
	end
	-- Low-gravity throwables keep their range proportional rather than exploding.
	return speed * math.sqrt(throwable.GravityScale)
end

-- Gravity multiplier for a throwable thrown in a zone.
function Formulas.GravityScale(throwable: Config.Throwable, zoneIndex: number): number
	local zone = Config.Zones[zoneIndex]
	return throwable.GravityScale * (if zone then zone.Gravity else 1)
end

-- Converts the camera look vector into a launch direction that stays on the runway.
function Formulas.LaunchDirection(padForward: Vector3, look: Vector3): Vector3
	local forward = Vector3.new(padForward.X, 0, padForward.Z).Unit
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 1e-3 then
		flatLook = forward
	end
	flatLook = flatLook.Unit

	local maxYaw = math.rad(35)
	local yaw = math.atan2(forward:Cross(flatLook).Y, forward:Dot(flatLook))
	yaw = math.clamp(yaw, -maxYaw, maxYaw)
	local yawed = CFrame.fromAxisAngle(Vector3.yAxis, yaw):VectorToWorldSpace(forward)

	local lookPitch = math.deg(math.asin(math.clamp(look.Unit.Y, -1, 1)))
	local pitch = math.rad(math.clamp(42 + lookPitch, 15, 65))
	return (yawed * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
end

-- Lowers the launch pitch so the arc peaks at most maxApex studs above the
-- launch point. Without this, strong throws in the workshop hit the roof.
function Formulas.CapApex(direction: Vector3, speed: number, gravity: number, maxApex: number?): Vector3
	if not maxApex or speed <= 0 then
		return direction
	end
	local maxSin = math.sqrt(2 * gravity * maxApex) / speed
	if direction.Y <= maxSin then
		return direction
	end
	local flat = Vector3.new(direction.X, 0, direction.Z).Unit
	local pitch = math.asin(math.min(maxSin, 1))
	return (flat * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
end

function Formulas.RebirthCost(state: State): number
	return math.floor(Config.Rebirth.BaseCost * Config.Rebirth.CostGrowth ^ state.Rebirths)
end

function Formulas.PetSlotCost(state: State): number?
	if state.PetSlots >= Config.MaxPetSlots then
		return nil
	end
	local bought = state.PetSlots - Config.BasePetSlots
	return math.floor(Config.PetSlotBaseCost * Config.PetSlotGrowth ^ bought)
end

function Formulas.CanUnlockZone(state: State, zoneIndex: number): (boolean, boolean)
	-- Returns (free by distance, affordable by coins).
	local zone = Config.Zones[zoneIndex]
	if not zone then
		return false, false
	end
	return state.BestDistance >= zone.UnlockDistance, state.Coins >= zone.UnlockCost
end

-- Best pets first: highest power bonus, limited by owned counts and slots.
function Formulas.BestPets(state: State): { string }
	local ordered = table.clone(Config.Pets)
	table.sort(ordered, function(a, b)
		return a.PowerBonus > b.PowerBonus
	end)
	local result = {}
	for _, pet in ordered do
		local owned = state.Pets[pet.Id] or 0
		for _ = 1, owned do
			if #result >= state.PetSlots then
				return result
			end
			table.insert(result, pet.Id)
		end
	end
	return result
end

-- Rolls a pet from one egg. `lucky` multiplies the weight of Rare-and-better pets.
function Formulas.RollPet(random: Random, eggId: string, lucky: boolean?): string
	local pool = {}
	local total = 0
	for _, pet in Config.Pets do
		if pet.Egg == eggId then
			local weight = pet.Chance
			if lucky and Config.RarityRank(pet.Rarity) >= Config.RarityRank("Rare") then
				weight *= Config.LuckBoostMult
			end
			table.insert(pool, { Id = pet.Id, Weight = weight })
			total += weight
		end
	end
	local roll = random:NextNumber() * total
	for _, entry in pool do
		roll -= entry.Weight
		if roll <= 0 then
			return entry.Id
		end
	end
	return if #pool > 0 then pool[1].Id else Config.Pets[1].Id
end

-- Hatch chance of a pet inside its egg, as a percentage.
function Formulas.PetChance(petId: string): number
	local pet = Config.GetPet(petId)
	if not pet then
		return 0
	end
	local total = 0
	for _, p in Config.Pets do
		if p.Egg == pet.Egg then
			total += p.Chance
		end
	end
	return pet.Chance / total * 100
end

-- The most advanced egg the player can open (by unlocked zone).
function Formulas.BestEgg(state: State): Config.Egg
	local best = Config.Eggs[1]
	for _, egg in Config.Eggs do
		local zone = Config.Zones[egg.Zone]
		if zone and state.Zones[zone.Id] and egg.Zone >= best.Zone then
			best = egg
		end
	end
	return best
end

-- Reward helpers ---------------------------------------------------------------

function Formulas.Today(now: number?): number
	return math.floor((now or Formulas.Now()) / 86400)
end

function Formulas.DailyReady(state: State, now: number?): boolean
	return Formulas.Today(now) > state.LastDailyDay
end

-- 1..7: which Config.DailyRewards entry the next claim pays.
function Formulas.NextDailyIndex(state: State, now: number?): number
	local today = Formulas.Today(now)
	if today == state.LastDailyDay + 1 or today == state.LastDailyDay then
		return (state.DailyStreak % #Config.DailyRewards) + 1
	end
	return 1
end

function Formulas.GiftReady(state: State, index: number, now: number?): boolean
	local gift = Config.PlaytimeGifts[index]
	if not gift or state.GiftsClaimed[tostring(index)] then
		return false
	end
	return (now or Formulas.Now()) - state.SessionStart >= gift.Minutes * 60
end

function Formulas.FreeSpinReady(state: State, now: number?): boolean
	return (now or Formulas.Now()) >= state.NextFreeSpin
end

-- Coin rewards scale with the best unlocked zone so they stay worth claiming.
function Formulas.RewardCoins(state: State, amount: number): number
	local mult = 1
	for _, zone in Config.Zones do
		if state.Zones[zone.Id] then
			mult = math.max(mult, zone.CoinMult)
		end
	end
	return math.floor(amount * mult * (1 + 0.5 * state.Rebirths))
end

function Formulas.RewardText(state: State, reward: Config.Reward): string
	if reward.Kind == "Coins" then
		return Formulas.FormatNumber(Formulas.RewardCoins(state, reward.Amount)) .. " Coins"
	elseif reward.Kind == "Spins" then
		return reward.Amount .. (if reward.Amount == 1 then " Spin" else " Spins")
	elseif reward.Kind == "Egg" then
		return "Free " .. Formulas.BestEgg(state).Name
	elseif reward.Kind == "Boost" then
		local name = reward.Id or "Boost"
		for _, b in Config.Boosts do
			if b.Id == reward.Id then
				name = b.Name
			end
		end
		return math.floor(reward.Amount / 60) .. " min " .. name
	end
	return "?"
end

-- Index into Config.Milestones of the next unreached milestone (nil when all are done).
function Formulas.NextMilestone(state: State): number?
	local i = state.MilestonesClaimed + 1
	return if Config.Milestones[i] then i else nil
end

function Formulas.FormatNumber(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e5 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(n)
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

return Formulas
