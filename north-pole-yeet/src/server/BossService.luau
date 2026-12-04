--!strict
-- Holiday Yeti raid boss with a shared server HP bar and a coin piñata on defeat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local DataManager = require(script.Parent.DataManager)

local BossService = {}

local health = Config.Boss.MaxHealth
local alive = true
local yeti: Model? = nil
local homePivot: CFrame? = nil
local fill: Frame? = nil
local damageBy: { [Player]: number } = {}
local cheerBurstEnds = 0

local function broadcast()
	Remotes.Event("BossUpdate"):FireAllClients(health, Config.Boss.MaxHealth, alive)
	if fill then
		TweenService:Create(fill, TweenInfo.new(0.2), {
			Size = UDim2.fromScale(math.clamp(health / Config.Boss.MaxHealth, 0, 1), 1),
		}):Play()
	end
end

local function animateFall(down: boolean)
	local model = yeti
	local home = homePivot
	if not model or not home then
		return
	end
	local from = model:GetPivot()
	local to = if down then home * CFrame.new(0, -6, 10) * CFrame.Angles(math.rad(-70), 0, 0) else home
	task.spawn(function()
		local steps = 20
		for i = 1, steps do
			local alpha = TweenService:GetValue(i / steps, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			model:PivotTo(from:Lerp(to, alpha))
			task.wait(0.03)
		end
	end)
end

local function defeat()
	alive = false
	broadcast()
	animateFall(true)
	local top: Player? = nil
	local topDamage = 0
	for player, dmg in damageBy do
		if dmg > topDamage and player.Parent then
			top, topDamage = player, dmg
		end
	end
	for _, player in Players:GetPlayers() do
		local state = DataManager.Get(player)
		if state then
			local share = if damageBy[player] then 1.5 else 1
			local coins = math.floor(Config.Boss.PinataCoins * share * Formulas.CoinMultiplier(state))
			DataManager.Update(player, function(s)
				s.Coins += coins
			end)
			Remotes.Event("Notify"):FireClient(player, "YETI DEFEATED! Piñata +" .. Formulas.FormatNumber(coins) .. " Coins", Color3.fromRGB(120, 230, 255))
		end
	end
	if top then
		Remotes.Event("Notify"):FireAllClients((top :: Player).DisplayName .. " dealt the most damage!", Color3.fromRGB(255, 220, 80))
	end
	damageBy = {}
	task.delay(Config.Boss.RespawnSeconds, function()
		health = Config.Boss.MaxHealth
		alive = true
		animateFall(false)
		broadcast()
		Remotes.Event("Notify"):FireAllClients("The Holiday Yeti has returned!", Color3.fromRGB(150, 220, 255))
	end)
end

function BossService.Init(model: Model?)
	yeti = model
	if model then
		homePivot = model:GetPivot()
		local anchor = model.Parent and model.Parent:FindFirstChild("YetiHPAnchor")
		local bb = anchor and anchor:FindFirstChild("YetiHP")
		local back = bb and bb:FindFirstChild("Back")
		fill = back and back:FindFirstChild("Fill") :: Frame?
	end
	Players.PlayerAdded:Connect(function(player)
		task.wait(2)
		Remotes.Event("BossUpdate"):FireClient(player, health, Config.Boss.MaxHealth, alive)
		if cheerBurstEnds > workspace:GetServerTimeNow() then
			Remotes.Event("CheerBurst"):FireClient(player, cheerBurstEnds)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		damageBy[player] = nil
	end)
end

function BossService.IsAlive(): boolean
	return alive
end

-- Returns the damage actually dealt (0 if the boss is down).
function BossService.Damage(player: Player, amount: number): number
	if not alive then
		return 0
	end
	local dealt = math.min(health, math.floor(amount))
	health -= dealt
	damageBy[player] = (damageBy[player] or 0) + dealt
	broadcast()
	if health <= 0 then
		defeat()
	end
	return dealt
end

function BossService.StartCheerBurst()
	cheerBurstEnds = workspace:GetServerTimeNow() + Config.Boss.CheerBurstSeconds
	Remotes.Event("CheerBurst"):FireAllClients(cheerBurstEnds)
	Remotes.Event("Notify"):FireAllClients("SERVER CHEER BURST! 2x Coins for 60s", Color3.fromRGB(255, 210, 60))
end

function BossService.CheerMultiplier(): number
	return if workspace:GetServerTimeNow() < cheerBurstEnds then Config.Boss.CheerBurstMult else 1
end

return BossService
