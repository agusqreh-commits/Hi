--!strict
-- Reward loops: the 7-day login streak, session playtime gifts, the Lucky Wheel
-- (free spin every Config.FreeSpinMinutes plus earned spins), timed boosts and
-- one-time distance milestones.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local DataManager = require(script.Parent.DataManager)
local QuestService = require(script.Parent.QuestService)
local ShopService = require(script.Parent.ShopService)
local ThrowService = require(script.Parent.ThrowService)

type State = Formulas.State

-- What a claim paid out; sent to the client for its reward popup.
export type RewardResult = { Kind: string, Amount: number, Id: string?, Text: string, Pets: { string }? }

local RewardsService = {}

local rng = Random.new()
local lastCall: { [Player]: number } = {}

local function grant(player: Player, reward: Config.Reward): RewardResult
	local state = DataManager.Get(player) :: State
	local result: RewardResult = { Kind = reward.Kind, Amount = reward.Amount, Id = reward.Id, Text = Formulas.RewardText(state, reward) }
	if reward.Kind == "Coins" then
		local coins = Formulas.RewardCoins(state, reward.Amount)
		result.Amount = coins
		DataManager.Update(player, function(s)
			s.Coins += coins
		end)
	elseif reward.Kind == "Spins" then
		DataManager.Update(player, function(s)
			s.Spins += reward.Amount
		end)
	elseif reward.Kind == "Boost" and reward.Id then
		local id = reward.Id :: string
		DataManager.Update(player, function(s)
			local now = Formulas.Now()
			s.Boosts[id] = math.max(now, s.Boosts[id] or 0) + reward.Amount
		end)
	elseif reward.Kind == "Egg" then
		local egg = Formulas.BestEgg(state)
		result.Id = egg.Id
		result.Pets = ShopService.GrantHatch(player, egg.Id, math.max(1, reward.Amount))
	end
	return result
end

local function bind(name: string, handler: (Player, State, ...any) -> (boolean, string, any?))
	Remotes.Function(name).OnServerInvoke = function(player: Player, ...)
		local now = os.clock()
		if now - (lastCall[player] or 0) < 0.3 then
			return false, "Slow down!"
		end
		lastCall[player] = now
		local state = DataManager.Get(player)
		if not state then
			return false, "Loading..."
		end
		return handler(player, state, ...)
	end
end

local function weightedPrize(): number
	local total = 0
	for _, prize in Config.WheelPrizes do
		total += prize.Weight
	end
	local roll = rng:NextNumber() * total
	for i, prize in Config.WheelPrizes do
		roll -= prize.Weight
		if roll <= 0 then
			return i
		end
	end
	return 1
end

-- Pays every milestone the player's best distance has passed.
local function checkMilestones(player: Player)
	local state = DataManager.Get(player)
	while state do
		local index = Formulas.NextMilestone(state)
		local milestone = index and Config.Milestones[index]
		if not milestone or state.BestDistance < milestone.Distance then
			return
		end
		local coins = Formulas.RewardCoins(state, milestone.Coins)
		DataManager.Update(player, function(s)
			s.MilestonesClaimed += 1
			s.Coins += coins
		end)
		Remotes.Event("Milestone"):FireClient(player, milestone.Distance, coins)
	end
end

function RewardsService.Init()
	bind("ClaimDaily", function(player, state)
		local now = Formulas.Now()
		if not Formulas.DailyReady(state, now) then
			return false, "Come back tomorrow!"
		end
		local index = Formulas.NextDailyIndex(state, now)
		DataManager.Update(player, function(s)
			s.DailyStreak = index
			s.LastDailyDay = Formulas.Today(now)
		end)
		local result = grant(player, Config.DailyRewards[index])
		return true, "Day " .. index .. " reward: " .. result.Text, result
	end)

	bind("ClaimGift", function(player, state, index)
		if type(index) ~= "number" or not Config.PlaytimeGifts[index] then
			return false, "Bad gift"
		end
		if state.GiftsClaimed[tostring(index)] then
			return false, "Already opened"
		end
		if not Formulas.GiftReady(state, index) then
			return false, "Not ready yet"
		end
		DataManager.Update(player, function(s)
			s.GiftsClaimed[tostring(index)] = true
		end)
		local result = grant(player, Config.PlaytimeGifts[index].Reward)
		return true, "Gift: " .. result.Text, result
	end)

	bind("SpinWheel", function(player, state)
		local now = Formulas.Now()
		local free = Formulas.FreeSpinReady(state, now)
		if not free and state.Spins <= 0 then
			return false, "No spins left"
		end
		DataManager.Update(player, function(s)
			if free then
				s.NextFreeSpin = now + Config.FreeSpinMinutes * 60
			else
				s.Spins -= 1
			end
		end)
		local prize = weightedPrize()
		local result = grant(player, Config.WheelPrizes[prize].Reward)
		QuestService.Progress(player, "Spin", 1)
		return true, "You won " .. result.Text .. "!", { Prize = prize, Reward = result }
	end)

	ThrowService.Landed:Connect(checkMilestones)
	DataManager.Loaded:Connect(checkMilestones)

	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

return RewardsService
