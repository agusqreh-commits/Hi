--!strict
-- Holiday Egg hatch cut-scene: the egg grows, trembles through accelerating
-- cracks, flashes white, then reveals each pet with its rarity. Uses the Fake an
-- Egg kit's crack/open/chime sounds, rarity prize sounds, gradients and bursts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local CRACKS = 4
local FIRST_GAP = 0.7
local GAP_DECAY = 0.82

local screen = Instance.new("ScreenGui")
screen.Name = "EggHatch"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 30
screen.Enabled = false
screen.Parent = player:WaitForChild("PlayerGui")

local dim = Instance.new("Frame")
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.fromRGB(10, 20, 40)
dim.BackgroundTransparency = 0.35
dim.Parent = screen

local rays = Instance.new("Frame")
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Size = UDim2.fromOffset(700, 700)
rays.Position = UDim2.fromScale(0.5, 0.36)
rays.BackgroundTransparency = 1
rays.Parent = screen
for i = 0, 11 do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Size = UDim2.new(0, 40, 1, 0)
	ray.Position = UDim2.fromScale(0.5, 0.5)
	ray.Rotation = i * 15
	ray.BackgroundColor3 = Color3.fromRGB(255, 240, 180)
	ray.BackgroundTransparency = 0.85
	ray.BorderSizePixel = 0
	ray.Parent = rays
end

local viewport = Instance.new("ViewportFrame")
viewport.AnchorPoint = Vector2.new(0.5, 0.5)
-- Sized from screen height so the labels below always fit (e.g. 768px laptops).
viewport.Size = UDim2.fromScale(0.55, 0.55)
viewport.Position = UDim2.fromScale(0.5, 0.36)
viewport.BackgroundTransparency = 1
viewport.Ambient = Color3.fromRGB(200, 200, 210)
viewport.LightColor = Color3.fromRGB(255, 255, 255)
viewport.LightDirection = Vector3.new(-0.3, -1, -0.5)
viewport.Parent = screen
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.DominantAxis = Enum.DominantAxis.Height
aspect.Parent = viewport
local vpCamera = Instance.new("Camera")
vpCamera.FieldOfView = 40
vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 1.5, -11), Vector3.new(0, 0.3, 0))
vpCamera.Parent = viewport
viewport.CurrentCamera = vpCamera

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.ZIndex = 5
flash.Parent = screen

local nameLabel = Instance.new("TextLabel")
nameLabel.AnchorPoint = Vector2.new(0.5, 1)
nameLabel.Size = UDim2.fromOffset(600, 54)
nameLabel.Position = UDim2.new(0.5, 0, 1, -120)
nameLabel.BackgroundTransparency = 1
nameLabel.Font = FONT
nameLabel.TextScaled = true
nameLabel.TextColor3 = Color3.new(1, 1, 1)
nameLabel.ZIndex = 6
nameLabel.Parent = screen
local nameStroke = Instance.new("UIStroke")
nameStroke.Thickness = 3
nameStroke.Parent = nameLabel

local rarityLabel = nameLabel:Clone()
rarityLabel.Size = UDim2.fromOffset(400, 40)
rarityLabel.Position = UDim2.new(0.5, 0, 1, -74)
rarityLabel.Parent = screen

local bonusLabel = nameLabel:Clone()
bonusLabel.Size = UDim2.fromOffset(560, 28)
bonusLabel.Position = UDim2.new(0.5, 0, 1, -36)
bonusLabel.TextColor3 = Color3.fromRGB(220, 240, 255)
bonusLabel.Parent = screen

local function clearViewport()
	for _, c in viewport:GetChildren() do
		if c:IsA("Model") then
			c:Destroy()
		end
	end
end

local function setRarityText(rarity: string)
	for _, c in rarityLabel:GetChildren() do
		if c:IsA("UIGradient") then
			c:Destroy()
		end
	end
	rarityLabel.Text = string.upper(rarity)
	rarityLabel.TextColor3 = Color3.new(1, 1, 1)
	local grad = ClientState.Gradient(rarity, true)
	if grad then
		grad.Parent = rarityLabel
	else
		rarityLabel.TextColor3 = Config.RarityColors[rarity] or Color3.new(1, 1, 1)
	end
end

local function burstInFront(name: string)
	local cam = workspace.CurrentCamera
	ClientState.Burst(name, (cam.CFrame * CFrame.new(0, 0, -8)).Position, 0.6)
end

local playing = false
local spin = 0
local spinTarget: Model? = nil
RunService.RenderStepped:Connect(function(dt: number)
	rays.Rotation += dt * 20
	if spinTarget then
		spin += dt * 1.6
		spinTarget:PivotTo(CFrame.new(0, 0.3 + math.sin(spin * 2) * 0.15, 0) * CFrame.Angles(0, spin, 0))
	end
end)

local function hatchOne(petId: string)
	local pet = Config.GetPet(petId)
	if not pet then
		return
	end
	nameLabel.Text = ""
	rarityLabel.Text = ""
	bonusLabel.Text = ""
	rays.Visible = false
	clearViewport()

	local egg = ModelFactory.Egg(Config.GetEgg(pet.Egg) or Config.Eggs[1])
	egg:PivotTo(CFrame.new(0, 0, 0))
	egg:ScaleTo(0.2)
	egg.Parent = viewport
	spinTarget = nil

	-- Grow in.
	ClientState.PlaySound("EggGrowSound")
	local steps = 14
	for i = 1, steps do
		egg:ScaleTo(0.2 + 0.8 * TweenService:GetValue(i / steps, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
		task.wait(0.02)
	end

	-- Accelerating cracks with rising pitch and a growing tremble.
	local gap = FIRST_GAP
	for crack = 1, CRACKS do
		local wobble = 0.08 + crack * 0.06
		local t0 = os.clock()
		while os.clock() - t0 < gap do
			local k = (os.clock() - t0) / gap
			egg:PivotTo(CFrame.Angles(0, 0, math.sin(k * math.pi * 6) * wobble * k))
			task.wait()
		end
		egg:PivotTo(CFrame.Angles(0, 0, crack % 2 == 0 and wobble or -wobble))
		ClientState.PlaySound(if crack % 2 == 0 then "CrackSound2" else "CrackSound", 1 + (crack - 1) * 0.25)
		burstInFront(if crack == CRACKS then "EggCrack" else "EggCrack2")
		gap *= GAP_DECAY
	end

	-- White flash and reveal.
	ClientState.PlaySound("EggOpenSound")
	flash.BackgroundTransparency = 0
	clearViewport()
	local petModel = ModelFactory.Pet(petId)
	petModel:ScaleTo(1.5)
	petModel.Parent = viewport
	spinTarget = petModel
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	rays.Visible = true
	ClientState.PlaySound("EggChimesSound")
	ClientState.PlaySound(pet.Rarity)
	nameLabel.Text = string.upper(pet.Name)
	setRarityText(pet.Rarity)
	bonusLabel.Text = "+" .. math.floor(pet.PowerBonus * 100) .. "% Throw Power   +" .. math.floor(pet.CoinBonus * 100) .. "% Coins"
	local rank = Config.RarityRank(pet.Rarity)
	if rank >= Config.RarityRank("Legendary") then
		burstInFront("Mythic")
		ClientState.PlaySound("Confetti")
		if pet.Rarity == "Mythic" then
			ClientState.PlaySound("FireworksSound")
		end
	elseif rank >= Config.RarityRank("Rare") then
		burstInFront("Epic")
	else
		burstInFront("Sparkles")
	end
	task.wait(2.2)
end

ClientState.HatchRequested:Connect(function(results: { string })
	if playing then
		return
	end
	playing = true
	screen.Enabled = true
	for _, petId in results do
		hatchOne(petId)
	end
	spinTarget = nil
	clearViewport()
	screen.Enabled = false
	playing = false
	ClientState.Toast("Pets auto-equipped! Check the PETS tab.", Color3.fromRGB(150, 255, 170))
end)
