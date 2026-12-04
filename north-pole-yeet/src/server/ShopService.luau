--!strict
-- Coin purchases: upgrades, throwables, Holiday Eggs, pet slots, zone unlocks,
-- rebirths and quest claims. Every remote returns (ok, message, extra?).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local DataManager = require(script.Parent.DataManager)
local QuestService = require(script.Parent.QuestService)
local ThrowService = require(script.Parent.ThrowService)
local WorldBuilder = require(script.Parent.WorldBuilder)

type State = Formulas.State

local ShopService = {}

local world: WorldBuilder.World
local lastCall: { [Player]: number } = {}
local rng = Random.new()

local function throttled(player: Player): boolean
	local now = os.clock()
	if now - (lastCall[player] or 0) < 0.12 then
		return true
	end
	lastCall[player] = now
	return false
end

local function bind(name: string, handler: (Player, State, ...any) -> (boolean, string, any?))
	Remotes.Function(name).OnServerInvoke = function(player: Player, ...: any)
		if throttled(player) then
			return false, "Slow down!"
		end
		local state = DataManager.Get(player)
		if not state then
			return false, "Loading your data..."
		end
		local ok, result, message, extra = pcall(handler, player, state, ...)
		if not ok then
			warn("[ShopService]", name, result)
			return false, "Something went wrong"
		end
		return result, message, extra
	end
end

local function teleport(player: Player, zoneIndex: number)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	for _, pad in world.Pads do
		if pad.Zone == zoneIndex and hrp then
			(character :: Model):PivotTo(pad.Spawn)
		end
	end
	DataManager.Update(player, function(s)
		s.CurrentZone = zoneIndex
	end)
end

local function tryZone(player: Player, state: State, zoneIndex: any): (boolean, string)
	if type(zoneIndex) ~= "number" then
		return false, "Bad zone"
	end
	local zone = Config.Zones[zoneIndex]
	if not zone then
		return false, "Bad zone"
	end
	if not state.Zones[zone.Id] then
		local free, affordable = Formulas.CanUnlockZone(state, zoneIndex)
		if not free and not affordable then
			return false, "Need " .. Formulas.FormatNumber(zone.UnlockCost) .. " Coins or a " .. zone.UnlockDistance .. "m throw"
		end
		DataManager.Update(player, function(s)
			if not free then
				s.Coins -= zone.UnlockCost
			end
			s.Zones[zone.Id] = true
		end)
		Remotes.Event("Notify"):FireClient(player, "Unlocked " .. zone.Name .. "!", Color3.fromRGB(120, 255, 140))
	end
	teleport(player, zoneIndex)
	return true, "Welcome to " .. zone.Name .. "!"
end

function ShopService.Init(w: WorldBuilder.World)
	world = w

	bind("BuyUpgrade", function(player, state, id)
		if type(id) ~= "string" then
			return false, "Bad upgrade"
		end
		local upgrade = Config.GetUpgrade(id)
		if not upgrade then
			return false, "Bad upgrade"
		end
		local level = Formulas.Level(state, id)
		local cost = Formulas.UpgradeCost(id, level)
		if not cost then
			return false, "Maxed out!"
		end
		if state.Coins < cost then
			return false, "Need " .. Formulas.FormatNumber(cost - state.Coins) .. " more Coins"
		end
		DataManager.Update(player, function(s)
			s.Coins -= cost
			s.Levels[id] = level + 1
		end)
		return true, upgrade.Name .. " Lv." .. (level + 1)
	end)

	bind("BuyThrowable", function(player, state, id)
		if type(id) ~= "string" then
			return false, "Bad item"
		end
		local throwable = Config.GetThrowable(id)
		if not throwable then
			return false, "Bad item"
		end
		if not state.Throwables[id] then
			if Formulas.Level(state, "Grip") < throwable.GripRequired then
				return false, "Needs Grip Strength Lv." .. throwable.GripRequired
			end
			if state.Coins < throwable.Cost then
				return false, "Need " .. Formulas.FormatNumber(throwable.Cost - state.Coins) .. " more Coins"
			end
			DataManager.Update(player, function(s)
				s.Coins -= throwable.Cost
				s.Throwables[id] = true
			end)
		end
		DataManager.Update(player, function(s)
			s.Equipped = id
		end)
		ThrowService.AttachHeldItem(player)
		return true, "Equipped " .. throwable.Name
	end)

	bind("HatchEgg", function(player, state, count)
		local n = if count == 3 then 3 else 1
		local cost = if n == 3 then Config.Egg.TripleCost else Config.Egg.Cost
		if state.Coins < cost then
			return false, "Need " .. Formulas.FormatNumber(cost - state.Coins) .. " more Coins"
		end
		local results = {}
		for _ = 1, n do
			table.insert(results, Formulas.RollPet(rng))
		end
		DataManager.Update(player, function(s)
			s.Coins -= cost
			for _, petId in results do
				s.Pets[petId] = (s.Pets[petId] or 0) + 1
			end
			s.EquippedPets = Formulas.BestPets(s)
		end)
		QuestService.Progress(player, "Hatch", n)
		return true, "Hatched!", results
	end)

	bind("EquipBestPets", function(player, state)
		DataManager.Update(player, function(s)
			s.EquippedPets = Formulas.BestPets(s)
		end)
		return true, "Equipped your best pets"
	end)

	bind("BuyPetSlot", function(player, state)
		local cost = Formulas.PetSlotCost(state)
		if not cost then
			return false, "All pet slots unlocked!"
		end
		if state.Coins < cost then
			return false, "Need " .. Formulas.FormatNumber(cost - state.Coins) .. " more Coins"
		end
		DataManager.Update(player, function(s)
			s.Coins -= cost
			s.PetSlots += 1
			s.EquippedPets = Formulas.BestPets(s)
		end)
		return true, "Pet slots: " .. state.PetSlots
	end)

	bind("TeleportZone", tryZone)

	bind("Rebirth", function(player, state)
		local cost = Formulas.RebirthCost(state)
		if state.Coins < cost then
			return false, "Need " .. Formulas.FormatNumber(cost) .. " Coins to Rebirth"
		end
		DataManager.Update(player, function(s)
			s.Coins = 0
			s.Rebirths += 1
			for id in s.Levels do
				s.Levels[id] = 0
			end
			s.Throwables = { Snowball = true }
			s.Equipped = "Snowball"
			s.Zones = { Village = true }
		end)
		ThrowService.AttachHeldItem(player)
		teleport(player, 1)
		Remotes.Event("Notify"):FireClient(player, "REBIRTH! Permanent golden aura x" .. Formulas.RebirthMultiplier(state), Color3.fromRGB(255, 215, 80))
		return true, "Rebirth " .. state.Rebirths
	end)

	bind("ClaimQuest", function(player, _state, questId)
		if type(questId) ~= "string" then
			return false, "Bad quest"
		end
		return QuestService.Claim(player, questId)
	end)

	bind("SetFollowCam", function(player, _state, enabled)
		DataManager.Update(player, function(s)
			s.FollowCam = enabled == true
		end)
		return true, if enabled == true then "Follow Cam ON" else "Follow Cam OFF"
	end)

	-- Portals in each zone use the same unlock/teleport rules.
	for _, d in world.Root:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "PortalPrompt" then
			d.Triggered:Connect(function(player)
				local state = DataManager.Get(player)
				if state then
					local ok, message = tryZone(player, state, d:GetAttribute("TargetZone"))
					if not ok then
						Remotes.Event("Notify"):FireClient(player, message, Color3.fromRGB(255, 120, 120))
					end
				end
			end)
		end
	end

	DataManager.Loaded:Connect(function(player: Player)
		local state = DataManager.Get(player)
		if state and QuestService.Ensure(state, player.UserId) then
			DataManager.Update(player, function() end)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

return ShopService
