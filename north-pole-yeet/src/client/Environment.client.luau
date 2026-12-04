--!strict
-- Client-only ambience: per-zone lighting, falling snow, spinning gears and the
-- presents riding the workshop conveyors (same formula the server uses for hits).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Lighting presets -------------------------------------------------------------

type Preset = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	Density: number,
	Tint: Color3,
	Snow: boolean,
}

local PRESETS: { [number]: Preset } = {
	[1] = {
		ClockTime = 13.5,
		Brightness = 2.5,
		Ambient = Color3.fromRGB(115, 128, 153),
		OutdoorAmbient = Color3.fromRGB(153, 166, 191),
		AtmosphereColor = Color3.fromRGB(199, 219, 255),
		AtmosphereDecay = Color3.fromRGB(140, 178, 230),
		Density = 0.3,
		Tint = Color3.fromRGB(255, 255, 255),
		Snow = true,
	},
	[2] = {
		ClockTime = 17.8,
		Brightness = 1.2,
		Ambient = Color3.fromRGB(150, 105, 70),
		OutdoorAmbient = Color3.fromRGB(150, 110, 80),
		AtmosphereColor = Color3.fromRGB(255, 200, 150),
		AtmosphereDecay = Color3.fromRGB(200, 120, 70),
		Density = 0.25,
		Tint = Color3.fromRGB(255, 236, 210),
		Snow = false,
	},
	[3] = {
		ClockTime = 22.5,
		Brightness = 1.5,
		Ambient = Color3.fromRGB(60, 80, 130),
		OutdoorAmbient = Color3.fromRGB(80, 110, 170),
		AtmosphereColor = Color3.fromRGB(120, 160, 255),
		AtmosphereDecay = Color3.fromRGB(80, 60, 160),
		Density = 0.28,
		Tint = Color3.fromRGB(220, 235, 255),
		Snow = true,
	},
}

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")

-- Snowfall around the camera.
local snowPart = Instance.new("Part")
snowPart.Name = "SnowEmitter"
snowPart.Anchored = true
snowPart.CanCollide = false
snowPart.CanQuery = false
snowPart.CanTouch = false
snowPart.Transparency = 1
snowPart.Size = Vector3.new(140, 1, 140)
snowPart.Parent = camera
local snow = Instance.new("ParticleEmitter")
snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
snow.LightEmission = 0.3
snow.Size = NumberSequence.new(0.35, 0.25)
snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(1, 1) })
snow.Lifetime = NumberRange.new(6, 9)
snow.Rate = 160
snow.Speed = NumberRange.new(4, 8)
snow.SpreadAngle = Vector2.new(25, 25)
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Acceleration = Vector3.new(1.5, -1, 0.5)
snow.RotSpeed = NumberRange.new(-60, 60)
snow.Parent = snowPart

local currentZone = 0
local function applyZone(index: number)
	if index == currentZone then
		return
	end
	currentZone = index
	local preset = PRESETS[index]
	local info = TweenInfo.new(1.2)
	TweenService:Create(Lighting, info, {
		ClockTime = preset.ClockTime,
		Brightness = preset.Brightness,
		Ambient = preset.Ambient,
		OutdoorAmbient = preset.OutdoorAmbient,
	}):Play()
	if atmosphere then
		TweenService:Create(atmosphere, info, {
			Color = preset.AtmosphereColor,
			Decay = preset.AtmosphereDecay,
			Density = preset.Density,
		}):Play()
	end
	if colorCorrection then
		TweenService:Create(colorCorrection, info, { TintColor = preset.Tint }):Play()
	end
	snow.Enabled = preset.Snow
end

-- Spinning gears / decorative eggs ------------------------------------------------

type Spinner = { Model: Model, Home: CFrame, Axis: string, Speed: number }
local spinners: { Spinner } = {}
local function addSpinner(instance: Instance)
	if instance:IsA("Model") then
		local axis = instance:GetAttribute("SpinAxis")
		local speed = instance:GetAttribute("SpinSpeed")
		table.insert(spinners, {
			Model = instance,
			Home = instance:GetPivot(),
			Axis = if type(axis) == "string" then axis else "X",
			Speed = if type(speed) == "number" then speed else 0.5,
		})
	end
end
for _, m in CollectionService:GetTagged("SpinGear") do
	addSpinner(m)
end
CollectionService:GetInstanceAddedSignal("SpinGear"):Connect(addSpinner)

-- Conveyor presents --------------------------------------------------------------

type BeltPresent = { Model: Model, Start: Vector3, Direction: Vector3, Length: number, Speed: number, Phase: number }
local presents: { BeltPresent } = {}
local presentFolder = Instance.new("Folder")
presentFolder.Name = "BeltPresents"
presentFolder.Parent = workspace

local function buildBelts()
	local world = workspace:WaitForChild("World", 30)
	local belts = world and world:WaitForChild("Belts", 30)
	if not belts then
		return
	end
	local palette = {
		{ Color3.fromRGB(220, 38, 50), Color3.fromRGB(255, 196, 40) },
		{ Color3.fromRGB(40, 160, 70), Color3.fromRGB(220, 38, 50) },
		{ Color3.fromRGB(60, 110, 230), Color3.fromRGB(255, 255, 255) },
		{ Color3.fromRGB(255, 196, 40), Color3.fromRGB(220, 38, 50) },
	}
	for _, cfg in belts:GetChildren() do
		local start = cfg:GetAttribute("Start")
		local direction = cfg:GetAttribute("Direction")
		local length = cfg:GetAttribute("Length")
		local speed = cfg:GetAttribute("Speed")
		local count = cfg:GetAttribute("Count")
		if typeof(start) == "Vector3" and typeof(direction) == "Vector3" and type(length) == "number" and type(speed) == "number" and type(count) == "number" then
			for i = 0, count - 1 do
				local colors = palette[(i % #palette) + 1]
				local gift = ModelFactory.Gift(5, colors[1], colors[2])
				for _, d in gift:GetDescendants() do
					if d:IsA("BasePart") then
						d.CanCollide = false
						d.CanQuery = false
					end
				end
				gift.Parent = presentFolder
				table.insert(presents, {
					Model = gift,
					Start = start,
					Direction = direction,
					Length = length,
					Speed = speed,
					Phase = i * (length / count),
				})
			end
		end
	end
end
task.spawn(buildBelts)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local serverTime = workspace:GetServerTimeNow()

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local focus = if hrp then hrp.Position else camera.CFrame.Position
	applyZone(Config.ZoneFromPosition(focus))
	snowPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 45, 0))

	for _, s in spinners do
		local angle = now * s.Speed
		local rot = if s.Axis == "Y" then CFrame.Angles(0, angle, 0) elseif s.Axis == "Z" then CFrame.Angles(0, 0, angle) else CFrame.Angles(angle, 0, 0)
		s.Model:PivotTo(s.Home * rot)
	end

	for _, p in presents do
		local d = (serverTime * p.Speed + p.Phase) % p.Length
		-- Gifts pivot at their base; Start sits 2 studs above the belt surface.
		local pos = p.Start + p.Direction * d - Vector3.new(0, 2, 0)
		p.Model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, d * 0.05, 0))
	end
end)
