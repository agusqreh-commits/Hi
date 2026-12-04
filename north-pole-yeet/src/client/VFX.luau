--!strict
-- Client-only visual effects: shockwaves, snow splashes, camera shake, charge
-- aura, projectile particle trails and coins flying into the HUD.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFX = {}

local camera = workspace.CurrentCamera
local player = Players.LocalPlayer

-- Built-in engine particle textures (always available, no uploads needed).
local TEX = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}
VFX.Textures = TEX

local folder = Instance.new("Folder")
folder.Name = "VFX"
folder.Parent = camera

local function anchoredPart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	p.Parent = folder
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end
VFX.Emitter = emitter

-- Expanding flat ring (cylinder) that fades out. `cf` orients the ring: its UpVector is the ring axis.
function VFX.Shockwave(cf: CFrame, color: Color3, maxDiameter: number, duration: number?)
	local t = duration or 0.5
	local ring = anchoredPart(Vector3.new(0.3, 2, 2), cf * CFrame.Angles(0, 0, math.rad(90)), color)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.15
	TweenService:Create(ring, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, maxDiameter, maxDiameter),
		Transparency = 1,
	}):Play()
	task.delay(t + 0.05, function()
		ring:Destroy()
	end)
end

-- Bright flash sphere that pops and fades.
function VFX.Flash(position: Vector3, color: Color3, size: number)
	local ball = anchoredPart(Vector3.one * size * 0.3, CFrame.new(position), color)
	ball.Shape = Enum.PartType.Ball
	ball.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = size * 3
	light.Brightness = 4
	light.Parent = ball
	TweenService:Create(ball, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * size,
		Transparency = 1,
	}):Play()
	TweenService:Create(light, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	task.delay(0.4, function()
		ball:Destroy()
	end)
end

-- Puff of snow plus a ground shockwave.
function VFX.SnowSplash(position: Vector3, scale: number?)
	local s = scale or 1
	local holder = anchoredPart(Vector3.one, CFrame.new(position), Color3.new(1, 1, 1))
	holder.Transparency = 1
	local puff = emitter(holder, {
		Texture = TEX.Smoke,
		Color = ColorSequence.new(Color3.fromRGB(245, 250, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 * s), NumberSequenceKeypoint.new(1, 6 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(10 * s, 22 * s),
		SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -12, 0),
		Drag = 3,
		EmissionDirection = Enum.NormalId.Top,
		RotSpeed = NumberRange.new(-90, 90),
	})
	local chunks = emitter(holder, {
		Texture = TEX.Sparkle,
		Color = ColorSequence.new(Color3.fromRGB(210, 240, 255)),
		LightEmission = 0.6,
		Size = NumberSequence.new(0.6 * s, 0),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(20 * s, 40 * s),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -60, 0),
		EmissionDirection = Enum.NormalId.Top,
	})
	puff:Emit(math.floor(18 * s))
	chunks:Emit(math.floor(24 * s))
	VFX.Shockwave(CFrame.new(position + Vector3.new(0, 0.3, 0)), Color3.fromRGB(220, 240, 255), 22 * s, 0.6)
	task.delay(2, function()
		holder:Destroy()
	end)
end

-- Camera shake (decaying random offset).
local shakeUntil, shakeStrength = 0, 0
function VFX.Shake(strength: number, duration: number)
	shakeStrength = math.max(shakeStrength, strength)
	shakeUntil = math.max(shakeUntil, os.clock() + duration)
end
RunService:BindToRenderStep("YeetShake", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	if now < shakeUntil then
		local k = (shakeUntil - now)
		local amp = shakeStrength * math.min(1, k * 3)
		local t = now * 40
		camera.CFrame = camera.CFrame * CFrame.Angles(math.noise(t, 0) * amp * 0.03, math.noise(0, t) * amp * 0.03, 0)
	else
		shakeStrength = 0
	end
end)

-- Charging aura around the local character: swirling sparkles that intensify.
local auraAttachment: Attachment? = nil
local auraSparkles: ParticleEmitter? = nil
local auraGlow: ParticleEmitter? = nil

local function ensureAura(): boolean
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	if auraAttachment and auraAttachment.Parent == hrp then
		return true
	end
	local a = Instance.new("Attachment")
	a.Name = "ChargeAura"
	a.Position = Vector3.new(0, -1, 0)
	a.Parent = hrp
	auraAttachment = a
	auraSparkles = emitter(a, {
		Texture = TEX.Sparkle,
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1.0),
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 10, 0),
		Shape = Enum.ParticleEmitterShape.Cylinder,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		RotSpeed = NumberRange.new(-200, 200),
	})
	auraGlow = emitter(a, {
		Texture = TEX.Fire,
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(2, 4),
		Acceleration = Vector3.new(0, 14, 0),
		EmissionDirection = Enum.NormalId.Top,
	})
	return true
end

local function chargeColor(charge: number, perfect: boolean): Color3
	if perfect then
		return Color3.fromRGB(255, 225, 70)
	end
	return Color3.fromRGB(235, 50, 40):Lerp(Color3.fromRGB(255, 210, 40), math.min(1, charge * 2))
		:Lerp(Color3.fromRGB(80, 230, 90), math.max(0, charge * 2 - 1))
end

function VFX.SetCharge(charging: boolean, charge: number, perfect: boolean)
	if not ensureAura() then
		return
	end
	local sparkles = auraSparkles :: ParticleEmitter
	local glow = auraGlow :: ParticleEmitter
	sparkles.Enabled = charging
	glow.Enabled = charging
	if charging then
		local color = ColorSequence.new(chargeColor(charge, perfect))
		sparkles.Color = color
		glow.Color = color
		sparkles.Rate = 20 + charge * 90
		glow.Rate = 10 + charge * 30
		sparkles.Speed = NumberRange.new(4 + charge * 6, 8 + charge * 10)
	end
end

function VFX.ReleaseBurst(position: Vector3, charge: number, perfect: boolean)
	local color = chargeColor(charge, perfect)
	VFX.Shockwave(CFrame.new(position - Vector3.new(0, 2.6, 0)), color, 14 + charge * 16, 0.45)
	VFX.Flash(position + Vector3.new(0, 1, 0), color, 6 + charge * 6)
	if perfect then
		VFX.Shockwave(CFrame.new(position - Vector3.new(0, 2.4, 0)), Color3.fromRGB(255, 255, 255), 40, 0.7)
		VFX.Shake(1.2, 0.25)
	end
end

-- Particle trails that match each throwable.
local TRAILS: { [string]: { [string]: any } } = {
	Snowball = { Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(240, 248, 255)), Size = NumberSequence.new(1.2, 3), Transparency = NumberSequence.new(0.4, 1), Lifetime = NumberRange.new(0.5, 0.8), Rate = 40 },
	Present = { Texture = TEX.Sparkle, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 220, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 220, 100)) }), Size = NumberSequence.new(0.9, 0), LightEmission = 0.8, Lifetime = NumberRange.new(0.6, 1), Rate = 50, SpreadAngle = Vector2.new(30, 30), Speed = NumberRange.new(2, 6), RotSpeed = NumberRange.new(-300, 300) },
	CandyCane = { Texture = TEX.Sparkle, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)) }), Size = NumberSequence.new(1, 0), LightEmission = 1, Lifetime = NumberRange.new(0.4, 0.7), Rate = 60 },
	Bauble = { Texture = TEX.Sparkle, Color = ColorSequence.new(Color3.fromRGB(140, 210, 255), Color3.fromRGB(200, 140, 255)), Size = NumberSequence.new(1.2, 0), LightEmission = 1, Lifetime = NumberRange.new(0.8, 1.2), Rate = 70, Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180) },
	Gingerbread = { Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(230, 170, 110)), Size = NumberSequence.new(0.8, 2.2), Transparency = NumberSequence.new(0.5, 1), Lifetime = NumberRange.new(0.4, 0.7), Rate = 35 },
	Sleigh = { Texture = TEX.Sparkle, Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 170, 30)), Size = NumberSequence.new(1.6, 0), LightEmission = 1, Lifetime = NumberRange.new(1, 1.6), Rate = 90, Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-200, 200) },
}

function VFX.AttachTrail(projectile: Model, throwableId: string, perfect: boolean)
	local root = projectile.PrimaryPart
	if not root then
		return
	end
	local props = table.clone(TRAILS[throwableId] or TRAILS.Snowball)
	local e = emitter(root, props)
	e.Enabled = true
	if perfect then
		local rainbow = emitter(root, {
			Texture = TEX.Sparkle,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 60)),
				ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 255, 140)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 110, 255)),
			}),
			LightEmission = 1,
			Size = NumberSequence.new(1.4, 0),
			Lifetime = NumberRange.new(0.8, 1.3),
			Rate = 80,
			SpreadAngle = Vector2.new(180, 180),
			Speed = NumberRange.new(2, 5),
		})
		rainbow.Enabled = true
	end
	local glow = Instance.new("PointLight")
	glow.Color = if perfect then Color3.fromRGB(255, 230, 100) else Color3.fromRGB(200, 230, 255)
	glow.Range = 14
	glow.Brightness = 1.5
	glow.Parent = root
end

-- Little gold coins that fly from a screen point into the coin counter.
function VFX.FlyCoins(screen: ScreenGui, from: Vector2, to: Vector2, count: number)
	for i = 1, count do
		task.delay(i * 0.04, function()
			local coin = Instance.new("TextLabel")
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			coin.Size = UDim2.fromOffset(30, 30)
			coin.BackgroundColor3 = Color3.fromRGB(255, 205, 50)
			coin.Text = "★"
			coin.TextColor3 = Color3.fromRGB(255, 245, 190)
			coin.TextScaled = true
			coin.Font = Enum.Font.FredokaOne
			coin.ZIndex = 20
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = coin
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 2
			stroke.Color = Color3.fromRGB(170, 100, 10)
			stroke.Parent = coin
			local jitter = Vector2.new(math.random(-90, 90), math.random(-60, 60))
			local start = from + jitter
			coin.Position = UDim2.fromOffset(start.X, start.Y)
			coin.Parent = screen
			local t1 = TweenService:Create(coin, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(to.X, to.Y),
				Size = UDim2.fromOffset(18, 18),
			})
			t1:Play()
			t1.Completed:Once(function()
				coin:Destroy()
			end)
		end)
	end
end

return VFX
