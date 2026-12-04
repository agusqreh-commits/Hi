--!strict
-- Santa Coach's daily quests: three per player, rotated every UTC day.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local DataManager = require(script.Parent.DataManager)

type State = Formulas.State

local QuestService = {}

local function today(): number
	return math.floor(os.time() / 86400)
end

-- Rerolls the active quests when the day changes. Returns true if it changed state.
function QuestService.Ensure(state: State, userId: number): boolean
	local day = today()
	if state.Quests.Day == day and #state.Quests.Active == Config.QuestsPerDay then
		return false
	end
	local pool = {}
	for _, quest in Config.Quests do
		local zone = quest.Zone and Config.Zones[quest.Zone]
		if not zone or state.Zones[zone.Id] then
			table.insert(pool, quest)
		end
	end
	local rng = Random.new(day * 7919 + userId)
	local active = {}
	for _ = 1, math.min(Config.QuestsPerDay, #pool) do
		local index = rng:NextInteger(1, #pool)
		local quest = table.remove(pool, index) :: Config.Quest
		table.insert(active, { Id = quest.Id, Progress = 0, Claimed = false })
	end
	state.Quests = { Day = day, Active = active }
	return true
end

-- Adds progress for a stat. "MaxDistance" keeps the best single value instead of summing.
function QuestService.Progress(player: Player, stat: string, amount: number)
	local state = DataManager.Get(player)
	if not state then
		return
	end
	local changed = QuestService.Ensure(state, player.UserId)
	for _, entry in state.Quests.Active do
		local quest = Config.GetQuest(entry.Id)
		if quest and quest.Stat == stat and not entry.Claimed and entry.Progress < quest.Goal then
			if stat == "MaxDistance" then
				entry.Progress = math.min(quest.Goal, math.max(entry.Progress, math.floor(amount)))
			else
				entry.Progress = math.min(quest.Goal, entry.Progress + amount)
			end
			changed = true
		end
	end
	if changed then
		DataManager.Update(player, function() end)
	end
end

function QuestService.Claim(player: Player, questId: string): (boolean, string)
	local state = DataManager.Get(player)
	if not state then
		return false, "Loading..."
	end
	QuestService.Ensure(state, player.UserId)
	for _, entry in state.Quests.Active do
		if entry.Id == questId then
			local quest = Config.GetQuest(questId)
			if not quest then
				return false, "Unknown quest"
			end
			if entry.Claimed then
				return false, "Already claimed"
			end
			if entry.Progress < quest.Goal then
				return false, "Not finished yet"
			end
			local reward = math.floor(quest.Reward * Formulas.RebirthMultiplier(state))
			DataManager.Update(player, function(s)
				entry.Claimed = true
				s.Coins += reward
			end)
			return true, "+" .. Formulas.FormatNumber(reward) .. " Coins!"
		end
	end
	return false, "Quest not active"
end

return QuestService
