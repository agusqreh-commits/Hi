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

-- Distance multiplier from upgrades, pets and rebirths (capped).
function Formulas.PowerMultiplier(state: State): number
	local petPower = Formulas.PetBonuses(state)
	local mult = (1 + 0.12 * Formulas.Level(state, "Power")) * (1 + petPower) * Formulas.RebirthMultiplier(state)
	return math.min(mult, Config.MaxPowerMultiplier)
end

function Formulas.CoinMultiplier(state: State): number
	local _, petCoins = Formulas.PetBonuses(state)
	return (1 + 0.1 * Formulas.Level(state, "CoinMult")) * (1 + petCoins) * Formulas.RebirthMultiplier(state)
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
	return math.floor(Config.Egg.PetSlotBaseCost * Config.Egg.PetSlotGrowth ^ bought)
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

function Formulas.RollPet(random: Random): string
	local total = 0
	for _, pet in Config.Pets do
		total += pet.Chance
	end
	local roll = random:NextNumber() * total
	for _, pet in Config.Pets do
		roll -= pet.Chance
		if roll <= 0 then
			return pet.Id
		end
	end
	return Config.Pets[1].Id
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
