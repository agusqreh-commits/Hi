--!strict
-- Client-only ambience: per-zone lighting, falling snow, spinning gears and the
-- presents riding the workshop conveyors (same formula the server uses for hits).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)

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
	Haze: number,
	Tint: Color3,
	Saturation: number,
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
		Haze = 1.2,
		Tint = Color3.fromRGB(255, 255, 255),
		Saturation = 0.15,
		Snow = true,
	},
	[2] = {
		-- Indoors: sunlight never reaches the floor, so Ambient does the work. Keep the
		-- haze low or the far end of the 1,500-stud hall glows like an open door.
		ClockTime = 16.5,
		Brightness = 1.2,
		Ambient = Color3.fromRGB(205, 165, 130),
		OutdoorAmbient = Color3.fromRGB(190, 150, 120),
		AtmosphereColor = Color3.fromRGB(255, 205, 160),
		AtmosphereDecay = Color3.fromRGB(150, 90, 60),
		Density = 0.12,
		Haze = 0,
		Tint = Color3.fromRGB(255, 244, 230),
		Saturation = 0.1,
		Snow = false,
	},
	[3] = {
		-- Moonlit night, but bright enough that snow still reads white instead of
		-- everything collapsing into one shade of blue.
		ClockTime = 21.2,
		Brightness = 3,
		Ambient = Color3.fromRGB(125, 135, 170),
		OutdoorAmbient = Color3.fromRGB(165, 175, 215),
		AtmosphereColor = Color3.fromRGB(150, 170, 230),
		AtmosphereDecay = Color3.fromRGB(110, 90, 190),
		Density = 0.22,
		Haze = 0.6,
		Tint = Color3.fromRGB(240, 244, 255),
		Saturation = 0.05,
		Snow = true,
	},
	[4] = {
		-- Sugary afternoon: warm sun, pink haze.
		ClockTime = 14.5,
		Brightness = 2.8,
		Ambient = Color3.fromRGB(150, 120, 140),
		OutdoorAmbient = Color3.fromRGB(190, 160, 180),
		AtmosphereColor = Color3.fromRGB(255, 205, 230),
		AtmosphereDecay = Color3.fromRGB(255, 150, 200),
		Density = 0.28,
		Haze = 1.0,
		Tint = Color3.fromRGB(255, 245, 250),
		Saturation = 0.25,
		Snow = false,
	},
	[5] = {
		-- Golden-hour sunset above the clouds.
		ClockTime = 17.6,
		Brightness = 2.6,
		Ambient = Color3.fromRGB(150, 125, 120),
		OutdoorAmbient = Color3.fromRGB(200, 170, 160),
		AtmosphereColor = Color3.fromRGB(255, 200, 160),
		AtmosphereDecay = Color3.fromRGB(240, 130, 110),
		Density = 0.25,
		Haze = 1.4,
		Tint = Color3.fromRGB(255, 240, 225),
		Saturation = 0.2,
		Snow = false,
	},
	[6] = {
		-- Deep space: a dark sky so the stars and planets pop, but enough ambient
		-- that the moon surface and deck still read.
		ClockTime = 0,
		Brightness = 1.5,
		Ambient = Color3.fromRGB(110, 110, 150),
		OutdoorAmbient = Color3.fromRGB(130, 130, 175),
		AtmosphereColor = Color3.fromRGB(40, 30, 90),
		AtmosphereDecay = Color3.fromRGB(60, 40, 140),
		Density = 0.08,
		Haze = 0,
		Tint = Color3.fromRGB(235, 235, 255),
		Saturation = 0.15,
		Snow = false,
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

-- Glittering "diamond dust" that hangs in the air near the player.
local dust = Instance.new("ParticleEmitter")
dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
dust.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255), Color3.fromRGB(255, 250, 220))
dust.LightEmission = 1
dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) })
dust.Lifetime = NumberRange.new(2, 4)
dust.Rate = 45
dust.Speed = NumberRange.new(0.5, 1.5)
dust.SpreadAngle = Vector2.new(180, 180)
dust.RotSpeed = NumberRange.new(-120, 120)
local dustPart = snowPart:Clone()
dustPart.Name = "DiamondDust"
dustPart:ClearAllChildren()
dustPart.Size = Vector3.new(80, 30, 80)
dustPart.Parent = camera
dust.Parent = dustPart

local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
local terrainClouds: Clouds? = nil
task.spawn(function()
	local terrain = workspace:WaitForChild("Terrain", 10)
	local c = terrain and terrain:WaitForChild("Clouds", 30)
	if c and c:IsA("Clouds") then
		terrainClouds = c
	end
end)
local CLOUD_COVER = { 0.55, 0.2, 0.35, 0.45, 0.6, 0 }
local CLOUD_COLOR = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(120, 110, 200),
	Color3.fromRGB(255, 200, 230),
	Color3.fromRGB(255, 190, 160),
	Color3.fromRGB(40, 30, 90),
}
local DUST_COLORS = {
	ColorSequence.new(Color3.fromRGB(220, 240, 255), Color3.fromRGB(255, 250, 220)),
	ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 170, 90)),
	ColorSequence.new(Color3.fromRGB(120, 255, 210), Color3.fromRGB(190, 140, 255)),
	ColorSequence.new(Color3.fromRGB(255, 150, 210), Color3.fromRGB(150, 255, 200)),
	ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 180, 200)),
	ColorSequence.new(Color3.fromRGB(200, 180, 255), Color3.fromRGB(255, 250, 200)),
}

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
			Haze = preset.Haze,
		}):Play()
	end
	if colorCorrection then
		TweenService:Create(colorCorrection, info, { TintColor = preset.Tint, Saturation = preset.Saturation }):Play()
	end
	snow.Enabled = preset.Snow
	dust.Color = DUST_COLORS[index] or DUST_COLORS[1]
	if terrainClouds then
		TweenService:Create(terrainClouds, info, { Cover = CLOUD_COVER[index], Color = CLOUD_COLOR[index] }):Play()
	end
	if sunRays then
		sunRays.Enabled = index == 1 or index == 4 or index == 5
	end
end

-- Spinning gears / decorative eggs ------------------------------------------------

type Spinner = { Model: Model, Home: CFrame, Axis: string, Speed: number }
local spinners: { Spinner } = {}
local function addSpinner(instance: Instance)
	if instance:IsA("Model") and instance.Name == "HolidayEgg" and instance.PrimaryPart then
		-- Egg pedestal: golden sparkles and a soft glow to draw players over.
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 120, 120))
		e.LightEmission = 1
		e.Size = NumberSequence.new(0.7, 0)
		e.Lifetime = NumberRange.new(1, 1.8)
		e.Rate = 20
		e.Speed = NumberRange.new(1, 3)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = instance.PrimaryPart
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 200, 120)
		l.Range = 16
		l.Brightness = 1.5
		l.Parent = instance.PrimaryPart
	end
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

-- Launch pads: rising sparkle column and a pulsing glow ring.
type PadFx = { Parts: { BasePart } }
local padFx: { PadFx } = {}
local function addPad(pad: Instance)
	if not pad:IsA("BasePart") then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 255, 255))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Rate = 25
	e.Speed = NumberRange.new(3, 6)
	-- Pad cylinders lie along their local X, so the Right face is the top of the pad.
	e.EmissionDirection = Enum.NormalId.Right
	e.SpreadAngle = Vector2.new(8, 8)
	e.Parent = pad
	-- Thin glowing outline around the rim (a full disk would wash the pad out).
	local ring = Instance.new("Model")
	ring.Name = "PadPulse"
	local radius = pad.Size.Z / 2 + 0.4
	-- Pad cylinders lie along their local X; turn the ring's axis onto it.
	local cf = pad.CFrame * CFrame.new(pad.Size.X / 2 + 0.15, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	ModelFactory.Ring(ring, cf, radius, 0.5, 40, function()
		return Color3.fromRGB(255, 220, 90)
	end, { Material = Enum.Material.Neon, CanCollide = false })
	local parts: { BasePart } = {}
	for _, d in ring:GetChildren() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			table.insert(parts, d)
		end
	end
	ring.Parent = camera
	table.insert(padFx, { Parts = parts })
end
for _, pad in CollectionService:GetTagged("LaunchPad") do
	addPad(pad)
end
CollectionService:GetInstanceAddedSignal("LaunchPad"):Connect(addPad)

-- Target rings slowly roll around their axis (the plane the server tests is unchanged).
type RingFx = { Model: Model, Home: CFrame, Speed: number, Parts: { BasePart } }
local ringFx: { RingFx } = {}
local function addRing(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(parts, d)
		end
	end
	table.insert(ringFx, { Model = m, Home = m:GetPivot(), Speed = 0.4 + (#ringFx % 3) * 0.15, Parts = parts })
	local center = m.PrimaryPart
	if center then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(parts[1] and parts[1].Color or Color3.new(1, 1, 1))
		e.LightEmission = 1
		e.Size = NumberSequence.new(0.8, 0)
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Rate = 18
		e.Speed = NumberRange.new(0.5, 2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.Parent = center
		center.Size = Vector3.new(m:GetExtentsSize().X * 0.9, m:GetExtentsSize().X * 0.9, 1)
	end
end
for _, m in CollectionService:GetTagged("TargetRing") do
	addRing(m)
end
CollectionService:GetInstanceAddedSignal("TargetRing"):Connect(addRing)

-- Chimney smoke.
local function addChimney(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local cf, size = m:GetBoundingBox()
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(6, 1, 6)
	holder.CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y / 2, 0))
	holder.Parent = camera
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 240, 250), Color3.fromRGB(180, 190, 205))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 12) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(4, 6)
	e.Rate = 4
	e.Speed = NumberRange.new(4, 7)
	e.Acceleration = Vector3.new(3, 1, 1)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = holder
end
for _, m in CollectionService:GetTagged("ChimneySmoke") do
	addChimney(m)
end
CollectionService:GetInstanceAddedSignal("ChimneySmoke"):Connect(addChimney)

-- Aurora curtains gently wave and shimmer.
type AuroraFx = { Beam: Beam, Phase: number }
local auroraFx: { AuroraFx } = {}
task.spawn(function()
	local world = workspace:WaitForChild("World", 30)
	local glacier = world and world:WaitForChild("Glacier", 30)
	local holder = glacier and glacier:WaitForChild("AuroraHolder", 30)
	if holder then
		for _, d in holder:GetChildren() do
			if d:IsA("Beam") then
				local phase = d:GetAttribute("Phase")
				table.insert(auroraFx, { Beam = d, Phase = if type(phase) == "number" then phase else 0 })
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i, p in padFx do
		local pulse = (math.sin(t * 3 + i) + 1) / 2
		for _, part in p.Parts do
			part.Transparency = 0.1 + pulse * 0.6
		end
	end
	for _, r in ringFx do
		r.Model:PivotTo(r.Home * CFrame.Angles(0, 0, t * r.Speed))
	end
	if currentZone == 3 then
		for _, a in auroraFx do
			a.Beam.CurveSize0 = math.sin(t * 0.35 + a.Phase) * 60
			a.Beam.CurveSize1 = math.sin(t * 0.35 + a.Phase + 1.3) * -60
			a.Beam.Brightness = 1.1 + math.sin(t * 0.9 + a.Phase) * 0.4
		end
	end
	dustPart.CFrame = CFrame.new(camera.CFrame.Position)
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local serverTime = workspace:GetServerTimeNow()

	-- Follow the camera so follow-cam and the QA tour get the right zone lighting.
	applyZone(Config.ZoneFromPosition(camera.CFrame.Position))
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
