--!strict
-- Player profiles with DataStoreService persistence and an in-memory fallback
-- when API access is unavailable (e.g. an unpublished Studio place).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)

type State = Formulas.State

local DataManager = {}

local STORE_NAME = "NorthPoleYeet_v1"
local AUTOSAVE_SECONDS = 120

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataManager] DataStore unavailable, running offline:", result)
	end
end

local profiles: { [Player]: State } = {}
local dirty: { [Player]: boolean } = {}
local loaded = Instance.new("BindableEvent")
DataManager.Loaded = loaded.Event

local function defaultState(): State
	return {
		Coins = 0,
		Cheer = 0,
		BestDistance = 0,
		Rebirths = 0,
		Levels = { Power = 0, Grip = 0, SweetSpot = 0, CoinMult = 0 },
		Throwables = { Snowball = true },
		Equipped = "Snowball",
		Pets = {},
		EquippedPets = {},
		PetSlots = Config.BasePetSlots,
		Zones = { Village = true },
		CurrentZone = 1,
		Quests = { Day = 0, Active = {} },
		FollowCam = true,
		Spins = 1,
		NextFreeSpin = 0,
		DailyStreak = 0,
		LastDailyDay = 0,
		Boosts = {},
		MilestonesClaimed = 0,
		SessionStart = 0,
		GiftsClaimed = {},
	}
end
DataManager.DefaultState = defaultState

-- Fill missing keys so old saves keep working after new fields are added.
local function reconcile(saved: any): State
	local state = defaultState()
	if type(saved) ~= "table" then
		return state
	end
	for key, value in saved do
		if (state :: any)[key] ~= nil and type(value) == type((state :: any)[key]) then
			(state :: any)[key] = value
		end
	end
	for id, _ in defaultState().Levels do
		if type(state.Levels[id]) ~= "number" then
			state.Levels[id] = 0
		end
	end
	state.Throwables.Snowball = true
	state.Zones.Village = true
	if not Config.GetThrowable(state.Equipped) or not state.Throwables[state.Equipped] then
		state.Equipped = "Snowball"
	end
	state.CurrentZone = 1
	-- Pets that no longer exist are dropped so they can't fill slots.
	for id in state.Pets do
		if not Config.GetPet(id) then
			state.Pets[id] = nil
		end
	end
	local equipped = {}
	for _, id in state.EquippedPets do
		if Config.GetPet(id) then
			table.insert(equipped, id)
		end
	end
	state.EquippedPets = equipped
	-- Playtime gifts count from this join.
	state.SessionStart = Formulas.Now()
	state.GiftsClaimed = {}
	return state
end

local function key(player: Player): string
	return "player_" .. player.UserId
end

local function withRetries<T>(fn: () -> T): (boolean, T | string)
	local lastErr: any = nil
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(attempt)
	end
	return false, tostring(lastErr)
end

function DataManager.Get(player: Player): State?
	return profiles[player]
end

function DataManager.Sync(player: Player)
	local state = profiles[player]
	if state then
		Remotes.Event("StateSync"):FireClient(player, state)
		player:SetAttribute("EquippedPets", table.concat(state.EquippedPets, ","))
		player:SetAttribute("Equipped", state.Equipped)
		local leaderstats = player:FindFirstChild("leaderstats")
		if leaderstats then
			local coins = leaderstats:FindFirstChild("Coins") :: IntValue
			local best = leaderstats:FindFirstChild("Best") :: IntValue
			coins.Value = math.floor(state.Coins)
			best.Value = math.floor(state.BestDistance)
		end
	end
end

-- Apply a change and push it to the client.
function DataManager.Update(player: Player, fn: (State) -> ())
	local state = profiles[player]
	if not state then
		return
	end
	fn(state)
	dirty[player] = true
	DataManager.Sync(player)
end

function DataManager.Save(player: Player)
	local state = profiles[player]
	if not state or not store or not dirty[player] then
		return
	end
	local ds = store :: DataStore
	local ok, err = withRetries(function()
		ds:SetAsync(key(player), state, { player.UserId })
		return true
	end)
	if ok then
		dirty[player] = false
	else
		warn("[DataManager] Save failed for", player.Name, err)
	end
end

local function makeLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = folder
	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Parent = folder
	folder.Parent = player
end

local function onPlayerAdded(player: Player)
	local saved: any = nil
	if store then
		local ds = store :: DataStore
		local ok, result = withRetries(function()
			return ds:GetAsync(key(player))
		end)
		if ok then
			saved = result
		else
			warn("[DataManager] Load failed for", player.Name, result)
		end
	end
	if not player.Parent then
		return
	end
	profiles[player] = reconcile(saved)
	dirty[player] = false
	makeLeaderstats(player)
	DataManager.Sync(player)
	loaded:Fire(player)
end

function DataManager.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		DataManager.Save(player)
		profiles[player] = nil
		dirty[player] = nil
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		for player in profiles do
			task.spawn(DataManager.Save, player)
		end
		task.wait(3)
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in profiles do
				task.spawn(DataManager.Save, player)
			end
		end
	end)
end

function DataManager.Players(): { [Player]: State }
	return profiles
end

return DataManager
