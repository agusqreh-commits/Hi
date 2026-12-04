--!strict
-- Launch pad detection, hold-to-charge input (mouse, touch, gamepad, F key),
-- dotted trajectory preview, follow camera, and throw feedback juice.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local HUD = require(script.Parent:WaitForChild("HUD"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local charging = false
local chargeStart = 0
local currentCharge = 0
local currentPad: BasePart? = nil
local following = false
local ringCount = 0

-- Trajectory preview dots ------------------------------------------------------

local DOTS = 28
local dotFolder = Instance.new("Folder")
dotFolder.Name = "TrajectoryPreview"
dotFolder.Parent = camera
local dots: { Part } = {}
for i = 1, DOTS do
	local d = Instance.new("Part")
	d.Shape = Enum.PartType.Ball
	d.Size = Vector3.one * 0.9
	d.Material = Enum.Material.Neon
	d.Color = Color3.fromRGB(255, 255, 255)
	d.Anchored = true
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	d.CastShadow = false
	d.Transparency = 1
	d.Parent = dotFolder
	dots[i] = d
end

local function hideDots()
	for _, d in dots do
		d.Transparency = 1
	end
end

local function padForward(pad: BasePart): Vector3
	return pad.CFrame.LookVector
end

local function updatePreview(state: Formulas.State, pad: BasePart, charge: number)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		hideDots()
		return
	end
	local throwable = Config.GetThrowable(state.Equipped) or Config.Throwables[1]
	local perfect = Formulas.IsPerfect(state, charge)
	local speed = Formulas.LaunchSpeed(state, throwable.Id, charge, perfect)
	local zoneIndex = (pad:GetAttribute("Zone") :: number?) or 1
	local g = workspace.Gravity * Formulas.GravityScale(throwable, zoneIndex)
	local zone = Config.Zones[zoneIndex]
	local dir = Formulas.CapApex(Formulas.LaunchDirection(padForward(pad), camera.CFrame.LookVector), speed, g, zone and zone.MaxApex)
	local origin = hrp.Position + Vector3.new(0, 2.5, 0) + Vector3.new(dir.X, 0, dir.Z).Unit * 4
	local velocity = dir * speed
	local flight = math.max(0.5, 2 * velocity.Y / g)
	local step = flight * 1.15 / DOTS
	local color = if perfect then Color3.fromRGB(255, 220, 60) else Color3.fromRGB(255, 255, 255)
	for i, d in dots do
		local t = i * step
		local pos = origin + velocity * t + Vector3.new(0, -0.5 * g * t * t, 0)
		d.Position = pos
		d.Color = color
		d.Transparency = if charging then 0.1 + i / DOTS * 0.5 else 0.55 + i / DOTS * 0.35
		d.Size = Vector3.one * (if i % 2 == 0 then 0.9 else 0.6) * (1 + t * 0.1)
	end
end

-- Pad detection ----------------------------------------------------------------

local function findPad(): BasePart?
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	for _, pad in CollectionService:GetTagged("LaunchPad") do
		if pad:IsA("BasePart") then
			local p = pad.Position
			local flat = Vector3.new(p.X - hrp.Position.X, 0, p.Z - hrp.Position.Z).Magnitude
			if flat <= Config.LaunchPadRadius and math.abs(hrp.Position.Y - p.Y) < 10 then
				return pad
			end
		end
	end
	return nil
end

-- Input ------------------------------------------------------------------------

local function beginCharge()
	if not currentPad or charging then
		return
	end
	charging = true
	chargeStart = os.clock()
	ClientState.PlaySound("EggGrowSound", 1.4, 0.4)
end

local function releaseCharge()
	if not charging then
		return
	end
	charging = false
	Remotes.Event("RequestThrow"):FireServer(currentCharge, camera.CFrame.LookVector)
	VFX.SetCharge(false, 0, false)
	local state = ClientState.State
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and state then
		VFX.ReleaseBurst(hrp.Position, currentCharge, Formulas.IsPerfect(state, currentCharge))
	end
	ClientState.PlaySound("WooshSound", 0.9 + currentCharge * 0.4)
	-- Quick FOV punch on release.
	TweenService:Create(camera, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { FieldOfView = 78 }):Play()
end

local function cycleThrowable()
	local state = ClientState.State
	if not state then
		return
	end
	local owned = {}
	local index = 1
	for _, t in Config.Throwables do
		if state.Throwables[t.Id] then
			table.insert(owned, t.Id)
			if t.Id == state.Equipped then
				index = #owned
			end
		end
	end
	if #owned <= 1 then
		HUD.Toast("Unlock more throwables in the ITEMS shop!", Color3.fromRGB(255, 220, 120))
		return
	end
	local nextId = owned[(index % #owned) + 1]
	local ok, message = Remotes.Function("BuyThrowable"):InvokeServer(nextId)
	if ok then
		ClientState.PlaySound("EquipSound")
		HUD.Toast(message, Color3.fromRGB(255, 255, 255))
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2 then
		beginCharge()
	elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonY then
		cycleThrowable()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2 or input.UserInputType == Enum.UserInputType.Touch then
		releaseCharge()
	end
end)

HUD.ThrowButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		beginCharge()
	end
end)
HUD.ThrowButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		releaseCharge()
	end
end)

HUD.CamButton.Activated:Connect(function()
	local state = ClientState.State
	if state then
		local _, message = Remotes.Function("SetFollowCam"):InvokeServer(not state.FollowCam)
		HUD.Toast(message)
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		ClientState.OpenShop(1)
	elseif prompt.Name == "EggPrompt" then
		ClientState.OpenShop(3)
	elseif prompt.Name == "QuestPrompt" then
		ClientState.OpenQuests()
	end
end)

-- Per-frame update -------------------------------------------------------------

RunService.RenderStepped:Connect(function()
	local state = ClientState.State
	currentPad = findPad()
	if not state then
		return
	end
	if currentPad then
		HUD.SetOnPad(true, if charging then "" else "Hold Click / THROW! to charge, release in the gold Sweet Spot")
		if charging then
			currentCharge = Formulas.ChargeAt(os.clock() - chargeStart)
			HUD.SetCharge(currentCharge, true)
			local perfect = Formulas.IsPerfect(state, currentCharge)
			HUD.SetPerfectFlash(perfect)
			VFX.SetCharge(true, currentCharge, perfect)
			updatePreview(state, currentPad, currentCharge)
		else
			HUD.SetCharge(0, false)
			HUD.SetPerfectFlash(false)
			updatePreview(state, currentPad, 1)
		end
	else
		if charging then
			charging = false
			VFX.SetCharge(false, 0, false)
		end
		hideDots()
		HUD.SetOnPad(false, if following then "" else "Walk onto the glowing THROW pad to start yeeting!")
	end
end)

-- Throw feedback ------------------------------------------------------------------

local function restoreCamera()
	following = false
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	TweenService:Create(camera, TweenInfo.new(0.4), { FieldOfView = 70 }):Play()
end

local function worldToScreen(position: Vector3?): Vector2?
	if not position then
		return nil
	end
	local point, onScreen = camera:WorldToViewportPoint(position)
	if onScreen then
		return Vector2.new(point.X, point.Y)
	end
	return nil
end

local HIT_TEXT = {
	Chimney = "CHIMNEY DUNK!",
	Bullseye = "BULLSEYE!",
	Snowman = "SNOWMAN SMASH!",
	Chute = "SLEIGH CHUTE JACKPOT!",
	Iceberg = "ICEBERG LANDING!",
	Present = "PRESENT POP! +1 COMBO",
	Gumdrop = "GUMDROP BOING! +1 COMBO",
	Island = "SKY ISLAND LANDING! +1 COMBO",
	Balloon = "BALLOON POP! +1 COMBO",
	Star = "STAR CATCH! +1 COMBO",
	Planet = "PLANET SMASH! +2 COMBO",
	Yeti = "YETI HIT!",
}

Remotes.Event("ThrowFeedback").OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	local state = ClientState.State
	if kind == "Launch" then
		ringCount = 0
		HUD.SetDistance(0)
		HUD.SetCombo(1)
		if data.Perfect then
			HUD.Popup("PERFECT YEET! x1.5", Color3.fromRGB(255, 230, 80), nil, true)
			ClientState.PlaySound("SparkleSound")
		end
		local projectile = data.Projectile
		if typeof(projectile) == "Instance" and projectile:IsA("Model") then
			VFX.AttachTrail(projectile, projectile.Name, data.Perfect == true)
		end
		if state and state.FollowCam and typeof(projectile) == "Instance" and projectile:IsA("Model") and projectile.PrimaryPart then
			following = true
			camera.CameraSubject = projectile.PrimaryPart
			TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FieldOfView = 88 }):Play()
		end
	elseif kind == "Distance" then
		HUD.SetDistance(data.Distance)
	elseif kind == "Ring" then
		ringCount += 1
		HUD.SetCombo(data.Combo)
		HUD.Popup("RING x" .. data.Mult .. "!", Color3.fromRGB(120, 255, 160), worldToScreen(data.Position))
		ClientState.PlaySound("ArpSound", 1 + ringCount * 0.12)
		ClientState.Burst("Sparkles", data.Position, 3)
		VFX.Flash(data.Position, Color3.fromRGB(150, 255, 190), 22)
		VFX.Shake(0.6, 0.2)
	elseif kind == "Impact" then
		VFX.SnowSplash(data.Position, data.Scale or 1)
		VFX.Shake(0.8, 0.25)
		ClientState.PlaySound("SlapSound", 0.8, 0.5)
	elseif kind == "Hit" then
		HUD.SetCombo(data.Combo)
		local text = HIT_TEXT[data.Kind] or "HIT!"
		if data.Kind == "Yeti" then
			text = "YETI HIT! -" .. Formulas.FormatNumber(data.Damage or 0) .. " HP"
		elseif data.Bonus and data.Bonus > 0 then
			text ..= " +" .. Formulas.FormatNumber(data.Bonus)
		end
		HUD.Popup(text, Color3.fromRGB(255, 200, 80), worldToScreen(data.Position))
		ClientState.PlaySound(if data.Kind == "Chute" then "FireworksSound" else "ConfettiSound")
		ClientState.Burst(if data.Kind == "Yeti" or data.Kind == "Snowman" then "Explosion" else "Confetti", data.Position, 3)
		VFX.Flash(data.Position, Color3.fromRGB(255, 220, 90), if data.Kind == "Chute" or data.Kind == "Yeti" then 30 else 16)
		VFX.Shake(if data.Kind == "Yeti" or data.Kind == "Chute" then 2 else 1.2, 0.35)
	elseif kind == "Land" then
		HUD.SetDistance(data.Distance)
		HUD.Popup("+" .. Formulas.FormatNumber(data.Coins) .. " Coins!", Color3.fromRGB(255, 215, 60))
		task.delay(0.35, function()
			HUD.Popup("+" .. Formulas.FormatNumber(data.XP) .. " Cheer", Color3.fromRGB(140, 200, 255), nil)
		end)
		ClientState.PlaySound("CashSound")
		HUD.FlyCoins(math.clamp(math.floor(data.Coins / 25), 4, 18))
		if data.NewBest then
			task.delay(0.6, function()
				HUD.Popup("NEW BEST! " .. Formulas.FormatNumber(data.Distance) .. "m", Color3.fromRGB(255, 120, 200), nil, true)
				ClientState.PlaySound("LevelUpSound")
			end)
		end
		ClientState.Burst("Confetti", data.Position, 2)
		task.delay(1.2, restoreCamera)
	end
end)

player.CharacterAdded:Connect(function()
	charging = false
	restoreCamera()
end)
