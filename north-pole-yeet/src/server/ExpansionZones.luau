--!strict
-- Zones 4-6: Candy Cane Forest, Snowglobe Sky Islands and Starlight Galaxy.
-- Built with the same helpers as zones 1-3 (WorldBuilder hands them over as `Kit`).
-- Layout rules shared by all three: the pad sits 4 studs into a 64x52 deck (deck
-- origin 12 studs behind the pad), the runway runs down +Z, and inside |x| < 60
-- only the floor and deliberate landing surfaces (gumdrops, islands) are solid.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)
local WorldTypes = require(script.Parent.WorldTypes)

type World = WorldTypes.World
type Kit = WorldTypes.Kit

local ExpansionZones = {}

local C = ModelFactory.Colors
local part = ModelFactory.Part
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis X -> Y
local FACE_Z = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis X -> Z
local FLIP = CFrame.Angles(0, math.pi, 0)
local NC = { CanCollide = false }

--------------------------------------------------------------------------------
-- Small part helpers.
--------------------------------------------------------------------------------

-- Non-colliding block.
local function deco(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = part(parent, size, cf, color, { Material = material or SMOOTH, CanCollide = false, Transparency = transparency })
	p.CanTouch = false
	return p
end

local function solid(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return part(parent, size, cf, color, { Material = material or SMOOTH })
end

-- Non-colliding ball.
local function ball(parent: Instance, d: number, pos: Vector3, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = part(parent, V(d, d, d), CFrame.new(pos), color, { Shape = BALL, Material = material or SMOOTH, CanCollide = false, Transparency = transparency })
	p.CanTouch = false
	return p
end

-- Vertical cylinder, non-colliding unless `collide`.
local function cyl(parent: Instance, h: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = part(parent, V(h, d, d), cf * UP, color, { Shape = CYL, Material = material or SMOOTH, CanCollide = collide == true })
	if not collide then
		p.CanTouch = false
	end
	return p
end

-- Non-colliding disc whose flat faces point along cf's Z axis.
local function disc(parent: Instance, thick: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = part(parent, V(thick, d, d), cf * FACE_Z, color, { Shape = CYL, Material = material or SMOOTH, CanCollide = false, Transparency = transparency })
	p.CanTouch = false
	return p
end

-- Non-colliding mesh ellipsoid.
local function ellip(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = deco(parent, size, cf, color, material, transparency)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function glow(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

-- Distant decoration: no shadows and invisible to queries.
local function far(p: BasePart): BasePart
	p.CastShadow = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function noCollide(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
		end
	end
end

local function newFolder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function newModel(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Slowly rotating decor (spun by the client around the primary part's own axes).
local function spin(m: Model, primary: BasePart, axis: string, speed: number)
	m.PrimaryPart = primary
	CollectionService:AddTag(m, "SpinGear")
	m:SetAttribute("SpinAxis", axis)
	m:SetAttribute("SpinSpeed", speed)
end

local function side(rng: Random): number
	return if rng:NextNumber() < 0.5 then -1 else 1
end

-- Standard 64x52 launch deck footprint: centre 10 studs behind the pad's z (-4).
local DECK_Z = -10
local PAD_Z = -4

local function addLaunch(world: World, kit: Kit, folder: Folder, o: Vector3, deckY: number, zone: number)
	local padCf = CFrame.new(o + V(0, deckY, PAD_Z)) * FLIP
	kit.AddPad(world, folder, zone, padCf)
	local deckOrigin = CFrame.new(o + V(0, deckY, PAD_Z - 12)) * FLIP
	kit.AddNPCs(folder, deckOrigin, 1.25, zone)
	kit.AddPortals(folder, deckOrigin, zone, 1.25)
end

local function addArches(kit: Kit, folder: Folder, o: Vector3, y: number)
	for _, d in { 100, 250, 500, 1000, 1500 } do
		kit.Place(ModelFactory.DistanceArch(d .. "m", 100), CFrame.new(o + V(0, y, PAD_Z + d)), folder)
	end
end

local function addRings(world: World, kit: Kit, folder: Folder, o: Vector3, deckY: number, zone: number, palette: { Color3 })
	for _, spec in {
		{ z = 60, y = 30, x = 0, r = 10, m = 2 },
		{ z = 140, y = 45, x = -8, r = 9, m = 3 },
		{ z = 240, y = 62, x = 8, r = 9, m = 5 },
		{ z = 380, y = 72, x = 0, r = 8, m = 5 },
	} do
		kit.AddRing(world, folder, zone, CFrame.new(o + V(spec.x, deckY + spec.y, PAD_Z + spec.z)), spec.r, spec.m, palette)
	end
end

-- Steps down from the back edge of the deck (behind the spawn, out of the camera view).
local function backStairs(folder: Folder, o: Vector3, deckY: number, color: Color3, material: Enum.Material)
	local steps = math.floor(deckY)
	for i = 0, steps - 1 do
		solid(folder, V(14, 1, 2.2), CFrame.new(o + V(0, deckY - 0.5 - i, DECK_Z - 27.1 - i * 2)), color, material)
	end
end

-- Simple low-poly pine (the ModelFactory pine is ~50 parts; this is 8).
local function simplePine(parent: Instance, base: Vector3, h: number, snowy: boolean)
	cyl(parent, h * 0.25, h * 0.09, CFrame.new(base + V(0, h * 0.125, 0)), C.DarkBrown, Enum.Material.Wood)
	for i = 0, 2 do
		local y = h * (0.2 + i * 0.24)
		local d = h * (0.62 - i * 0.17)
		cyl(parent, h * 0.16, d, CFrame.new(base + V(0, y + h * 0.08, 0)), C.DarkGreen)
		cyl(parent, h * 0.12, d * 0.68, CFrame.new(base + V(0, y + h * 0.22, 0)), if snowy and i == 2 then C.Snow else rgb(34, 130, 62), if snowy and i == 2 then Enum.Material.Snow else SMOOTH)
	end
	ball(parent, h * 0.12, base + V(0, h * 0.95, 0), if snowy then C.Snow else C.Gold, if snowy then Enum.Material.Snow else NEON)
end

--------------------------------------------------------------------------------
-- Zone 4: Candy Cane Forest
--------------------------------------------------------------------------------

local PINK = rgb(255, 105, 180)
local MINT = rgb(110, 235, 200)
local LEMON = rgb(255, 225, 80)
local GRAPE = rgb(160, 90, 230)
local TANGERINE = rgb(255, 150, 50)
local CHOC = rgb(105, 60, 35)
local CREAM = rgb(255, 246, 228)
local GUM_COLORS = { rgb(235, 50, 70), rgb(60, 200, 90), TANGERINE, GRAPE, LEMON, PINK, rgb(80, 170, 255) }

-- Giant candy cane: a striped post with a hook curling toward local +X.
local function candyCane(parent: Instance, base: CFrame, height: number, d: number, a: Color3, b: Color3)
	local n = math.max(3, math.floor(height / (d * 1.25)))
	local h = height / n
	for i = 0, n - 1 do
		cyl(parent, h, d, base * CFrame.new(0, h * (i + 0.5), 0), if i % 2 == 0 then a else b)
	end
	local r = d * 1.9
	local pts: { Vector3 } = {}
	for i = 0, 7 do
		local ang = math.pi - i / 7 * (math.pi + 0.45)
		table.insert(pts, (base * CFrame.new(r + math.cos(ang) * r, height + math.sin(ang) * r, 0)).Position)
	end
	ModelFactory.Tube(parent, pts, d, function(i: number): Color3
		return if i % 2 == 0 then b else a
	end, NC)
	ball(parent, d, pts[#pts], a)
end

-- Lollipop tree: striped stick and a pinwheel head facing X (or Z), optionally spinning.
local function lollipop(parent: Instance, base: Vector3, h: number, a: Color3, b: Color3, faceZ: boolean, spinSpeed: number?)
	local D = h * 0.6
	cyl(parent, h, math.max(0.8, D * 0.07), CFrame.new(base + V(0, h / 2, 0)), C.White)
	local m = newModel("Lollipop", parent)
	local center = base + V(0, h + D * 0.42, 0)
	local orient = if faceZ then CFrame.new(center) * FACE_Z else CFrame.new(center)
	local t = math.max(0.8, D * 0.14)
	local head = part(m, V(t, D, D), orient, a, { Shape = CYL, CanCollide = false })
	head.CanTouch = false
	for k = 0, 2 do
		deco(m, V(t * 1.1, D * 0.94, D * 0.12), orient * CFrame.Angles(k * math.pi / 3, 0, 0), b)
	end
	local cap = part(m, V(t * 1.2, D * 0.2, D * 0.2), orient, C.White, { Shape = CYL, CanCollide = false })
	cap.CanTouch = false
	-- Cellophane bow under the head.
	for _, s in { -1, 1 } do
		ellip(parent, V(D * 0.22, D * 0.12, D * 0.12), CFrame.new(center + V(0, -D * 0.52, 0)) * CFrame.Angles(0, if faceZ then 0 else math.rad(90), s * 0.4) * CFrame.new(s * D * 0.1, 0, 0), b)
	end
	if spinSpeed then
		spin(m, head, "X", spinSpeed)
	end
end

local function gumdropHill(parent: Instance, pos: Vector3, w: number, color: Color3)
	ellip(parent, V(w, w * 1.3, w), CFrame.new(pos), color, Enum.Material.Sand)
	ellip(parent, V(w * 0.35, w * 0.12, w * 0.3), CFrame.new(pos + V(-w * 0.12, w * 0.5, -w * 0.15)), color:Lerp(C.White, 0.55), Enum.Material.Sand)
end

local function cottonCandyTree(parent: Instance, base: Vector3, h: number, color: Color3, rng: Random)
	cyl(parent, h, h * 0.06, CFrame.new(base + V(0, h / 2, 0)), CREAM)
	for k = 0, 2 do
		local s = h * (0.62 - k * 0.12)
		ellip(parent, V(s, s * 0.8, s), CFrame.new(base + V(rng:NextNumber(-1, 1) * h * 0.1, h + k * h * 0.22, rng:NextNumber(-1, 1) * h * 0.1)), color:Lerp(C.White, k * 0.15), Enum.Material.Sand)
	end
end

-- Cupcake cottage; its door faces local -Z.
local function cupcake(parent: Instance, base: CFrame, s: number, wrap: Color3, icing: Color3, rng: Random)
	cyl(parent, s * 0.6, s, base * CFrame.new(0, s * 0.3, 0), wrap, SMOOTH, true)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		deco(parent, V(s * 0.07, s * 0.6, s * 0.07), base * CFrame.Angles(0, a, 0) * CFrame.new(0, s * 0.3, -s * 0.49), wrap:Lerp(C.White, 0.45))
	end
	ellip(parent, V(s * 1.22, s * 0.5, s * 1.22), base * CFrame.new(0, s * 0.64, 0), icing)
	ellip(parent, V(s * 0.95, s * 0.46, s * 0.95), base * CFrame.new(0, s * 0.86, 0), icing:Lerp(C.White, 0.12))
	ellip(parent, V(s * 0.6, s * 0.42, s * 0.6), base * CFrame.new(0, s * 1.08, 0), icing:Lerp(C.White, 0.25))
	ball(parent, s * 0.24, (base * CFrame.new(0, s * 1.34, 0)).Position, rgb(230, 20, 40)).Reflectance = 0.2
	deco(parent, V(s * 0.03, s * 0.16, s * 0.03), base * CFrame.new(s * 0.03, s * 1.48, 0) * CFrame.Angles(0, 0, -0.4), C.DarkGreen)
	deco(parent, V(s * 0.22, s * 0.34, 0.5), base * CFrame.new(0, s * 0.17, -s * 0.5), CHOC)
	for _, a in { -0.55, 0.55 } do
		local win = deco(parent, V(s * 0.14, s * 0.14, 0.5), base * CFrame.Angles(0, a, 0) * CFrame.new(0, s * 0.38, -s * 0.5), rgb(255, 220, 120), NEON)
		if a > 0 then
			glow(win, rgb(255, 200, 120), 18, 1)
		end
	end
	for _ = 1, 8 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0.2, 0.45) * s
		deco(parent, V(s * 0.08, s * 0.025, s * 0.025), base * CFrame.new(math.cos(a) * r, s * 0.84 + rng:NextNumber(0, 0.1) * s, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), GUM_COLORS[rng:NextInteger(1, #GUM_COLORS)], NEON)
	end
end

-- Flat peppermint candy lying on the ground.
local function peppermint(parent: Instance, pos: Vector3, d: number)
	cyl(parent, 0.5, d, CFrame.new(pos + V(0, 0.25, 0)), C.White)
	for k = 0, 2 do
		deco(parent, V(d * 0.95, 0.56, d * 0.13), CFrame.new(pos + V(0, 0.25, 0)) * CFrame.Angles(0, k * math.pi / 3, 0), C.Red)
	end
end

-- Gumdrop target: a solid sugar dome you can land on, sensor over the top.
local function gumdropTarget(world: World, kit: Kit, parent: Instance, pos: Vector3, D: number, color: Color3, rng: Random)
	local baseH = D * 0.35
	part(parent, V(baseH, D, D), CFrame.new(pos + V(0, baseH / 2, 0)) * UP, color, { Shape = CYL, Material = Enum.Material.Sand, Name = "Gumdrop" })
	part(parent, V(D, D, D), CFrame.new(pos + V(0, baseH, 0)), color, { Shape = BALL, Material = Enum.Material.Sand, Name = "Gumdrop" })
	cyl(parent, 1.2, D * 1.08, CFrame.new(pos + V(0, 0.6, 0)), color:Lerp(C.White, 0.3), Enum.Material.Sand)
	local core = pos + V(0, baseH, 0)
	for k = 1, 6 do
		local a = k * 3.6
		local el = rng:NextNumber(0.15, 1.3)
		local dir = V(math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
		ball(parent, rng:NextNumber(0.7, 1.3), core + dir * D * 0.5, C.White, NEON)
	end
	local top = core + V(0, D / 2, 0)
	ModelFactory.Ring(parent, CFrame.new(top + V(0, 6, 0)) * CFrame.Angles(math.rad(90), 0, 0), D * 0.3, 0.7, 14, function(i: number): Color3
		return if i % 2 == 0 then C.Gold else C.White
	end, { Material = NEON, CanCollide = false })
	glow(ball(parent, 1.6, top + V(0, 6, 0), C.Gold, NEON), color, D, 1.5)
	local box = kit.SensorBox(parent, V(D + 2, D * 0.5 + 6, D + 2), CFrame.new(core + V(0, D * 0.3, 0)))
	kit.Sensor(world, box, "Gumdrop", 800, 4)
end

-- Big lollipop bullseye facing the pad (-Z) with a striped stick down to the ground.
local function lollipopBullseye(world: World, kit: Kit, parent: Instance, center: Vector3, D: number, bonus: number)
	local stickH = center.Y - D * 0.45
	local n = 8
	for i = 0, n - 1 do
		cyl(parent, stickH / n, D * 0.08, CFrame.new(V(center.X, (i + 0.5) * stickH / n, center.Z + 1)), if i % 2 == 0 then C.White else PINK)
	end
	local m = newModel("LollipopBullseye", parent)
	local cf = CFrame.new(center)
	local colors = { PINK, C.White, MINT, C.White, PINK, C.Gold }
	local first: Part? = nil
	for i, color in colors do
		local p = disc(m, D * 0.08 + i * 0.06, D * (1 - (i - 1) / #colors), cf, color, if i == #colors then NEON else SMOOTH)
		first = first or p
	end
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		ball(m, D * 0.07, (cf * CFrame.new(math.cos(a) * D * 0.44, math.sin(a) * D * 0.44, -D * 0.05)).Position, if k % 2 == 0 then LEMON else C.White, NEON)
	end
	spin(m, first :: Part, "X", 0.08)
	for _, s in { -1, 1 } do
		ellip(parent, V(D * 0.2, D * 0.1, D * 0.1), cf * CFrame.new(s * D * 0.09, -D * 0.52, 0) * CFrame.Angles(0, 0, s * 0.4), MINT)
	end
	glow(ball(parent, 2, center + V(0, 0, -D * 0.12), C.Gold, NEON, 1), PINK, D * 1.2, 2)
	local box = kit.SensorBox(parent, V(D + 4, D + 4, 10), cf)
	kit.Sensor(world, box, "Bullseye", bonus, 4)
end

local function buildCandy(world: World, root: Folder, rng: Random, kit: Kit)
	local zone = Config.Zones[4]
	local o = zone.Origin
	local folder = newFolder(zone.Id, root)
	local Z = 4

	kit.Ground(folder, o, 0, 2000, -400, 9000, rgb(255, 190, 218), Enum.Material.Sand)

	-- Layer-cake launch deck: chocolate sponge, cream, strawberry sponge, frosting.
	local deckY = 14
	local dz = DECK_Z
	solid(folder, V(64, 6, 52), CFrame.new(o + V(0, 3, dz)), CHOC)
	deco(folder, V(64.8, 1.4, 52.8), CFrame.new(o + V(0, 6.7, dz)), CREAM)
	solid(folder, V(64, 4.6, 52), CFrame.new(o + V(0, 9.7, dz)), rgb(255, 150, 175))
	solid(folder, V(65.5, 2, 53.5), CFrame.new(o + V(0, 13, dz)), rgb(255, 228, 240), Enum.Material.Sand)
	for x = -30, 30, 5 do
		for _, zEdge in { dz + 26.75, dz - 26.75 } do
			local h = rng:NextNumber(3, 6.5)
			ellip(folder, V(rng:NextNumber(3.5, 5.5), h, 2.4), CFrame.new(o + V(x + rng:NextNumber(-1, 1), 12.4 - h * 0.2, zEdge)), rgb(255, 228, 240), Enum.Material.Sand)
		end
	end
	for zz = dz - 24, dz + 24, 5 do
		for _, xEdge in { -32.75, 32.75 } do
			local h = rng:NextNumber(3, 6.5)
			ellip(folder, V(2.4, h, rng:NextNumber(3.5, 5.5)), CFrame.new(o + V(xEdge, 12.4 - h * 0.2, zz + rng:NextNumber(-1, 1))), rgb(255, 228, 240), Enum.Material.Sand)
		end
	end
	for _ = 1, 30 do
		local p = o + V(rng:NextNumber(-31, 31), deckY + 0.12, dz + rng:NextNumber(-25, 25))
		deco(folder, V(1.3, 0.25, 0.4), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), GUM_COLORS[rng:NextInteger(1, #GUM_COLORS)], NEON)
	end
	for _, x in { -29, 29 } do
		local cherry = ball(folder, 5, o + V(x, deckY + 2.4, dz + 23.5), rgb(220, 20, 40))
		cherry.Reflectance = 0.25
		deco(folder, V(0.4, 4, 0.4), CFrame.new(o + V(x + 0.6, deckY + 6, dz + 23.5)) * CFrame.Angles(0, 0, -0.35), C.DarkGreen)
		kit.Place(ModelFactory.PeppermintTorch(), CFrame.new(o + V(x, deckY, dz - 23.5)), folder)
		kit.Place(ModelFactory.CandyFence(48), CFrame.new(o + V(x * 31.5 / 29, deckY, dz)) * CFrame.Angles(0, math.rad(90), 0), folder)
		kit.Place(ModelFactory.CandyFence(16), CFrame.new(o + V(x * 19 / 29, deckY, dz + 25.5)), folder)
	end
	backStairs(folder, o, deckY, CHOC, SMOOTH)
	addLaunch(world, kit, folder, o, deckY, Z)
	addRings(world, kit, folder, o, deckY, Z, { PINK, MINT, C.White })
	addArches(kit, folder, o, 0)

	-- Peppermint path down the runway and peppermint candies along its edges.
	for i = 0, 69 do
		local z = 24 + i * 20
		deco(folder, V(20, 0.2, 20.2), CFrame.new(o + V(math.sin(i * 0.3) * 8, 0.1, z)), if i % 2 == 0 then MINT else C.White, Enum.Material.Sand)
	end
	for i = 0, 13 do
		for _, s in { -1, 1 } do
			peppermint(folder, o + V(s * 52, 0, 30 + i * 90 + (if s > 0 then 32 else 0)), 9)
		end
	end

	-- Giant candy canes framing the runway, hooks curling over it.
	for i = 0, 12 do
		for _, s in { -1, 1 } do
			local h = rng:NextNumber(38, 56)
			local base = CFrame.new(o + V(s * rng:NextNumber(70, 86), 0, 30 + i * 105 + (if s > 0 then 52 else 0))) * (if s > 0 then FLIP else CFrame.new())
			local mint = (i + (if s > 0 then 1 else 0)) % 2 == 0
			candyCane(folder, base, h, h * 0.085, if mint then rgb(40, 190, 120) else C.Red, C.White)
		end
	end

	-- Lollipop trees, cotton candy trees and gumdrop hills in the meadows.
	local lolliColors = { { PINK, C.White }, { MINT, C.White }, { TANGERINE, LEMON }, { GRAPE, PINK }, { C.Red, C.White }, { rgb(80, 170, 255), C.White } }
	for i = 1, 28 do
		local s = side(rng)
		local cols = lolliColors[(i % #lolliColors) + 1]
		lollipop(folder, o + V(s * rng:NextNumber(95, 300), 0, rng:NextNumber(-150, 1700)), rng:NextNumber(26, 46), cols[1], cols[2], false, if i <= 20 then rng:NextNumber(0.08, 0.2) else nil)
	end
	for _ = 1, 18 do
		local s = side(rng)
		local col = if rng:NextNumber() < 0.5 then rgb(255, 160, 210) else rgb(150, 210, 255)
		cottonCandyTree(folder, o + V(s * rng:NextNumber(95, 280), 0, rng:NextNumber(-120, 1600)), rng:NextNumber(14, 24), col, rng)
	end
	for _ = 1, 32 do
		local s = side(rng)
		gumdropHill(folder, o + V(s * rng:NextNumber(150, 650), 0, rng:NextNumber(-250, 2400)), rng:NextNumber(50, 140), GUM_COLORS[rng:NextInteger(1, #GUM_COLORS)])
	end

	-- Cupcake cottages near the start.
	local wraps = { { rgb(120, 200, 255), rgb(255, 170, 210) }, { rgb(255, 170, 200), rgb(255, 250, 240) }, { rgb(180, 140, 255), rgb(140, 90, 50) } }
	for i = 0, 5 do
		local s = if i % 2 == 0 then -1 else 1
		local w = wraps[(i % #wraps) + 1]
		cupcake(folder, CFrame.new(o + V(s * rng:NextNumber(96, 110), 0, 30 + i * 60)) * CFrame.Angles(0, math.rad(s * 90), 0), rng:NextNumber(20, 26), w[1], w[2], rng)
	end

	-- Chocolate river crossing the whole meadow, with a wafer bridge over the runway.
	local riverZ = 790
	local prev: Vector3? = nil
	for i = -13, 13 do
		local p = o + V(i * 80, 0, riverZ + math.sin(i * 0.6) * 40)
		if prev then
			local mid = (prev + p) / 2
			local len = (p - prev).Magnitude + 6
			local cf = CFrame.lookAt(mid, p)
			deco(folder, V(84, 0.25, len), cf * CFrame.new(0, 0.12, 0), CREAM, Enum.Material.Sand)
			deco(folder, V(70, 0.3, len), cf * CFrame.new(0, 0.2, 0), CHOC, SMOOTH).Reflectance = 0.12
			deco(folder, V(6, 0.32, len), cf * CFrame.new(rng:NextNumber(-12, 12), 0.22, 0), rgb(140, 85, 50), SMOOTH)
		end
		prev = p
	end
	local bridgeZ = riverZ
	for i = 0, 10 do
		local t = i / 10
		local z = bridgeZ - 44 + t * 88
		local y = 1 + math.sin(t * math.pi) * 9
		deco(folder, V(18, 1.6, 8.6), CFrame.new(o + V(0, y, z)) * CFrame.Angles(math.cos(t * math.pi) * -0.36, 0, 0), rgb(225, 170, 95), Enum.Material.WoodPlanks)
	end
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local z = bridgeZ - 34 + i * 17
			local y = 1 + math.sin((z - bridgeZ + 44) / 88 * math.pi) * 9
			candyCane(folder, CFrame.new(o + V(s * 9.5, y, z)) * (if s > 0 then FLIP else CFrame.new()), 6, 0.7, C.Red, C.White)
		end
	end

	-- Gumdrop targets along the runway (beyond starter range, alternating sides).
	local gumdrops = {
		{ x = -26, z = 150, d = 26 },
		{ x = 28, z = 235, d = 28 },
		{ x = 0, z = 330, d = 30 },
		{ x = -34, z = 440, d = 30 },
		{ x = 32, z = 560, d = 32 },
		{ x = -8, z = 680, d = 32 },
		{ x = 30, z = 920, d = 34 },
		{ x = -28, z = 1080, d = 34 },
		{ x = 6, z = 1230, d = 36 },
	}
	for i, g in gumdrops do
		gumdropTarget(world, kit, folder, o + V(g.x, 0, g.z), g.d, GUM_COLORS[((i - 1) % #GUM_COLORS) + 1], rng)
	end

	-- Bullseye lollipops: two on the way, a giant one at the far end over a candy disc.
	lollipopBullseye(world, kit, folder, o + V(-46, 34, 610), 26, 900)
	lollipopBullseye(world, kit, folder, o + V(46, 38, 1010), 28, 900)
	local endZ = 1420
	lollipopBullseye(world, kit, folder, o + V(0, 52, endZ + 30), 72, 1500)
	local padCenter = o + V(0, 0, endZ - 30)
	local ringColors = { PINK, C.White, MINT, C.White, PINK, C.Gold }
	for i, color in ringColors do
		local d = 84 * (1 - (i - 1) / #ringColors)
		cyl(folder, 0.3 + i * 0.04, d, CFrame.new(padCenter + V(0, 0.15 + i * 0.02, 0)), color, if i == #ringColors then NEON else Enum.Material.Sand)
	end
	local flat = kit.SensorBox(folder, V(64, 6, 64), CFrame.new(padCenter + V(0, 3, 0)))
	kit.Sensor(world, flat, "Bullseye", 700, Z)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		candyCane(folder, CFrame.new(padCenter + V(math.cos(a) * 48, 0, math.sin(a) * 48)) * CFrame.Angles(0, -a + math.pi, 0), 14, 1.4, if k % 2 == 0 then C.Red else rgb(40, 190, 120), C.White)
	end

	-- Cotton candy clouds.
	for _ = 1, 12 do
		local c = o + V(side(rng) * rng:NextNumber(80, 900), rng:NextNumber(160, 320), rng:NextNumber(-200, 2200))
		local tint = if rng:NextNumber() < 0.5 then rgb(255, 200, 230) else rgb(200, 225, 255)
		for k = 0, 3 do
			local w = rng:NextNumber(40, 90)
			far(ellip(folder, V(w, w * 0.5, w * 0.7), CFrame.new(c + V(k * 30 - 45, rng:NextNumber(-8, 8), rng:NextNumber(-15, 15))), tint, Enum.Material.Sand))
		end
	end

	kit.AddScenery(folder, o, 0, rng, rgb(255, 238, 246), rgb(150, 88, 58), 1700)
end

--------------------------------------------------------------------------------
-- Zone 5: Snowglobe Sky Islands
--------------------------------------------------------------------------------

local GRASS = rgb(120, 200, 95)
local DIRT = rgb(140, 95, 60)
local ROCK = rgb(130, 115, 120)
local SUNSET = { rgb(255, 150, 90), rgb(255, 110, 160), rgb(255, 220, 140), rgb(200, 150, 255) }

-- Floating island with its top surface at `top`: grassy cap with snow, stepped
-- rocky underside. `collide` makes the whole island solid (targets/landing pads).
local function island(parent: Instance, top: Vector3, d: number, rng: Random, collide: boolean)
	local function tier(h: number, dd: number, y: number, color: Color3, material: Enum.Material)
		local p = cyl(parent, h, dd, CFrame.new(top + V(0, y, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), color, material, collide)
		if not collide then
			far(p)
		end
	end
	tier(6, d, -3, GRASS, Enum.Material.Grass)
	tier(5, d * 0.96, -8, DIRT, Enum.Material.Ground)
	tier(d * 0.16, d * 0.78, -10.5 - d * 0.08, ROCK, Enum.Material.Rock)
	tier(d * 0.16, d * 0.52, -10.5 - d * 0.24, ROCK:Lerp(rgb(90, 80, 95), 0.4), Enum.Material.Rock)
	tier(d * 0.14, d * 0.28, -10.5 - d * 0.39, rgb(90, 80, 95), Enum.Material.Rock)
	local tip = ellip(parent, V(d * 0.2, d * 0.3, d * 0.2), CFrame.new(top + V(0, -10.5 - d * 0.5, 0)), rgb(90, 80, 95), Enum.Material.Rock)
	far(tip)
	-- Snow lip and drifts on the grass.
	far(cyl(parent, 1, d * 1.03, CFrame.new(top + V(0, -0.9, 0)), C.Snow, Enum.Material.Snow))
	for _ = 1, 3 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(0.1, 0.32) * d
		local w = rng:NextNumber(0.2, 0.35) * d
		ellip(parent, V(w, 1.6, w * 0.7), CFrame.new(top + V(math.cos(a) * r, 0.1, math.sin(a) * r)) * CFrame.Angles(0, a, 0), C.Snow, Enum.Material.Snow)
	end
end

-- Waterfall pouring off an island rim along horizontal direction `out`.
local function waterfall(parent: Instance, rim: Vector3, out: Vector3, height: number, width: number)
	local cf = CFrame.lookAt(rim, rim + out)
	deco(parent, V(width, 0.3, 14), cf * CFrame.new(0, 0.2, 6), rgb(120, 200, 255), Enum.Material.Glass, 0.3)
	far(deco(parent, V(width, height, 1.4), cf * CFrame.new(0, -height / 2 + 0.5, -1.2), rgb(150, 215, 255), Enum.Material.Glass, 0.3))
	for _, x in { -0.25, 0.2 } do
		far(deco(parent, V(width * 0.12, height, 0.4), cf * CFrame.new(x * width, -height / 2 + 0.5, -2), rgb(235, 250, 255), NEON, 0.35))
	end
	far(ellip(parent, V(width * 1.4, 3, 4), cf * CFrame.new(0, 0.5, -1.4), C.White, SMOOTH))
	far(ellip(parent, V(width * 2.4, 10, width * 2), cf * CFrame.new(0, -height, -2), C.White, SMOOTH, 0.45))
end

local function cloudPuff(parent: Instance, c: Vector3, scale: number, tint: Color3, rng: Random, puffs: number)
	for k = 0, puffs - 1 do
		local w = scale * rng:NextNumber(0.7, 1.2)
		far(ellip(parent, V(w, w * rng:NextNumber(0.35, 0.55), w * 0.75), CFrame.new(c + V((k - (puffs - 1) / 2) * scale * 0.55, rng:NextNumber(-0.1, 0.12) * scale, rng:NextNumber(-0.2, 0.2) * scale)), tint:Lerp(C.White, rng:NextNumber(0, 0.5)), SMOOTH))
	end
end

-- Hot-air balloon; `c` is the envelope centre. Returns the basket position.
local function hotAirBalloon(parent: Instance, c: Vector3, D: number, a: Color3, b: Color3): Vector3
	local m = newModel("Balloon", parent)
	ball(m, D * 0.92, c, a)
	for k = 0, 5 do
		ellip(m, V(D, D * 1.12, D * 0.34), CFrame.new(c) * CFrame.Angles(0, k * math.pi / 6, 0), if k % 2 == 0 then a else b)
	end
	ball(m, D * 0.3, c + V(0, D * 0.52, 0), C.Gold).Reflectance = 0.2
	cyl(m, D * 0.18, D * 0.42, CFrame.new(c + V(0, -D * 0.55, 0)), b)
	local basketY = -D * 0.55 - D * 0.45
	local basket = c + V(0, basketY, 0)
	for _, dx in { -1, 1 } do
		for _, dzz in { -1, 1 } do
			local from = c + V(dx * D * 0.18, -D * 0.6, dzz * D * 0.18)
			local to = basket + V(dx * D * 0.13, D * 0.1, dzz * D * 0.13)
			deco(m, V(0.3, 0.3, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), C.DarkBrown)
		end
	end
	deco(m, V(D * 0.3, D * 0.2, D * 0.3), CFrame.new(basket), rgb(170, 110, 60), Enum.Material.WoodPlanks)
	deco(m, V(D * 0.34, D * 0.04, D * 0.34), CFrame.new(basket + V(0, D * 0.1, 0)), C.DarkBrown, Enum.Material.Wood)
	local flame = ball(m, D * 0.12, c + V(0, -D * 0.68, 0), rgb(255, 170, 60), NEON)
	glow(flame, rgb(255, 160, 80), D * 1.6, 2)
	return basket
end

-- Giant snowglobe on a floating island, with a tiny village inside.
local function snowglobe(parent: Instance, base: Vector3, d: number, rng: Random)
	cyl(parent, d * 0.12, d * 0.8, CFrame.new(base + V(0, d * 0.06, 0)), rgb(130, 70, 40), Enum.Material.Wood)
	cyl(parent, d * 0.03, d * 0.84, CFrame.new(base + V(0, d * 0.12, 0)), C.Gold, Enum.Material.Foil)
	local c = base + V(0, d * 0.12 + d * 0.44, 0)
	cyl(parent, 0.6, d * 0.78, CFrame.new(base + V(0, d * 0.14, 0)), C.Snow, Enum.Material.Snow)
	local cottage = ModelFactory.Cottage(d * 0.2, d * 0.17, C.Ginger, C.Red)
	cottage:PivotTo(CFrame.new(base + V(0, d * 0.14, 0)) * FLIP)
	cottage.Parent = parent
	noCollide(cottage)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.4
		simplePine(parent, base + V(math.cos(a) * d * 0.26, d * 0.14, math.sin(a) * d * 0.26), d * 0.22, true)
	end
	for _ = 1, 24 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 1), rng:NextNumber(-1, 1))
		if dir.Magnitude > 0.01 then
			ball(parent, rng:NextNumber(0.6, 1.4), c + dir.Unit * rng:NextNumber(0.1, 0.42) * d, C.White, NEON)
		end
	end
	local glass = ball(parent, d * 0.9, c, rgb(220, 240, 255), Enum.Material.Glass, 0.75)
	glass.Reflectance = 0.15
	far(glass)
end

local function buildSky(world: World, root: Folder, rng: Random, kit: Kit)
	local zone = Config.Zones[5]
	local o = zone.Origin
	local folder = newFolder(zone.Id, root)
	local Z = 5
	local floorY = zone.GroundY

	-- Soft cloud sea: a solid floor with puffy (non-colliding) billows on it.
	kit.Ground(folder, o, floorY, 2000, -400, 9000, rgb(250, 244, 252), Enum.Material.SmoothPlastic)
	for _ = 1, 130 do
		local x = rng:NextNumber(-1000, 1000)
		local z = rng:NextNumber(-350, 2600)
		if math.abs(x) < 65 and z < 1700 then
			x += if x < 0 then -70 else 70
		end
		local w = rng:NextNumber(40, 130)
		far(ellip(folder, V(w, w * rng:NextNumber(0.3, 0.5), w * rng:NextNumber(0.6, 1)), CFrame.new(o + V(x, floorY, z)), rgb(255, 236, 240):Lerp(rgb(255, 255, 255), rng:NextNumber(0, 1)), SMOOTH))
	end

	-- Launch island (top at y = 40) with a wooden deck.
	local topY = 40
	local deckY = 41
	island(folder, o + V(0, topY, DECK_Z - 6), 132, rng, true)
	solid(folder, V(64, 1, 52), CFrame.new(o + V(0, deckY - 0.5, DECK_Z)), rgb(175, 120, 75), Enum.Material.WoodPlanks)
	for _, x in { -32.5, 32.5 } do
		deco(folder, V(1.2, 1.4, 52), CFrame.new(o + V(x, deckY - 0.3, DECK_Z)), rgb(120, 75, 45), Enum.Material.Wood)
		kit.Place(ModelFactory.CandyFence(46), CFrame.new(o + V(x, deckY, DECK_Z)) * CFrame.Angles(0, math.rad(90), 0), folder)
		kit.Place(ModelFactory.PeppermintTorch(), CFrame.new(o + V(x * 0.9, deckY, DECK_Z - 23.5)), folder)
		kit.Place(ModelFactory.PeppermintTorch(), CFrame.new(o + V(x * 0.9, deckY, DECK_Z + 24)), folder)
	end
	for k = 0, 9 do
		local a = math.rad(200 + k * 14) -- back half of the rim only
		simplePine(folder, o + V(math.cos(a) * 58, topY, DECK_Z - 6 + math.sin(a) * 58), rng:NextNumber(16, 26), true)
	end
	for _, s in { -1, 1 } do
		waterfall(folder, o + V(s * 66, topY, DECK_Z + 10), V(s, 0, 0), 110, 12)
	end
	local cabin = ModelFactory.Cottage(22, 16, rgb(200, 140, 90), C.Red)
	kit.Place(cabin, CFrame.new(o + V(0, topY, DECK_Z - 50)) * FLIP, folder)
	addLaunch(world, kit, folder, o, deckY, Z)
	addRings(world, kit, folder, o, deckY, Z, { SUNSET[1], SUNSET[2], SUNSET[3] })
	addArches(kit, folder, o, floorY)

	-- Island targets: solid, so throws can land on them.
	local islands = {
		{ x = -38, y = 22, z = 170, d = 44 },
		{ x = 42, y = 4, z = 300, d = 50 },
		{ x = -18, y = -18, z = 450, d = 56 },
		{ x = 34, y = 8, z = 620, d = 50 },
		{ x = -40, y = -30, z = 800, d = 60 },
		{ x = 22, y = 18, z = 1000, d = 50 },
		{ x = -26, y = -6, z = 1250, d = 56 },
		{ x = 30, y = -40, z = 1550, d = 64 },
	}
	for i, spec in islands do
		local top = o + V(spec.x, spec.y, spec.z)
		island(folder, top, spec.d, rng, true)
		local out = if spec.x < 0 then -1 else 1
		waterfall(folder, top + V(out * spec.d * 0.5, 0, rng:NextNumber(-6, 6)), V(out, 0, 0), spec.y - floorY + 4, rng:NextNumber(6, 10))
		for k = 1, 2 do
			local a = rng:NextNumber(0, 6.28)
			simplePine(folder, top + V(math.cos(a) * spec.d * 0.34, 0, math.sin(a) * spec.d * 0.34), rng:NextNumber(10, 16), k == 1)
		end
		local colorA = SUNSET[(i % #SUNSET) + 1]
		ModelFactory.Ring(folder, CFrame.new(top + V(0, 0.6, 0)) * CFrame.Angles(math.rad(90), 0, 0), spec.d * 0.42, 0.6, 18, function(k: number): Color3
			return if k % 2 == 0 then colorA else C.White
		end, { Material = NEON, CanCollide = false })
		local flag = cyl(folder, 12, 0.6, CFrame.new(top + V(0, 6, 0)), C.White)
		glow(flag, colorA, spec.d, 1.2)
		deco(folder, V(0.2, 3, 5), CFrame.new(top + V(0, 10.5, 2.6)), colorA, NEON)
		local box = kit.SensorBox(folder, V(spec.d, 8, spec.d), CFrame.new(top + V(0, 3, 0)))
		kit.Sensor(world, box, "Island", 1500, Z)
	end

	-- Hot-air balloon targets.
	local balloons = {
		{ x = 30, y = 82, z = 200, d = 22 },
		{ x = -34, y = 100, z = 330, d = 22 },
		{ x = 26, y = 125, z = 520, d = 24 },
		{ x = -22, y = 150, z = 760, d = 24 },
		{ x = 34, y = 125, z = 1000, d = 26 },
		{ x = -12, y = 160, z = 1260, d = 26 },
	}
	for i, spec in balloons do
		local a = SUNSET[(i % #SUNSET) + 1]
		local b = if i % 2 == 0 then C.White else LEMON
		local c = o + V(spec.x, spec.y, spec.z)
		hotAirBalloon(folder, c, spec.d, a, b)
		local box = kit.SensorBox(folder, V(spec.d + 4, spec.d * 2.1, spec.d + 4), CFrame.new(c + V(0, -spec.d * 0.42, 0)))
		kit.Sensor(world, box, "Balloon", 1000, Z)
	end
	for _ = 1, 10 do
		local c = o + V(side(rng) * rng:NextNumber(120, 700), rng:NextNumber(60, 320), rng:NextNumber(-100, 2200))
		hotAirBalloon(folder, c, rng:NextNumber(24, 40), SUNSET[rng:NextInteger(1, #SUNSET)], C.White)
	end

	-- Scenic islands off the runway, one carrying a giant snowglobe.
	for _ = 1, 14 do
		local s = side(rng)
		local d = rng:NextNumber(60, 160)
		local top = o + V(s * rng:NextNumber(170, 820), rng:NextNumber(-30, 180), rng:NextNumber(-250, 2300))
		island(folder, top, d, rng, false)
		waterfall(folder, top + V(-s * d * 0.5, 0, 0), V(-s, 0, 0), top.Y - (o.Y + floorY) + 4, rng:NextNumber(10, 18))
		for _ = 1, rng:NextInteger(2, 4) do
			local a = rng:NextNumber(0, 6.28)
			local r = rng:NextNumber(0.1, 0.38) * d
			simplePine(folder, top + V(math.cos(a) * r, 0, math.sin(a) * r), rng:NextNumber(14, 28), true)
		end
	end
	local globeTop = o + V(-250, 70, 420)
	island(folder, globeTop, 150, rng, false)
	waterfall(folder, globeTop + V(75, 0, 0), V(1, 0, 0), 154, 16)
	snowglobe(folder, globeTop, 110, rng)

	-- Clouds drifting at every height in sunset tints.
	for _ = 1, 42 do
		local x = side(rng) * rng:NextNumber(80, 950)
		local c = o + V(x, rng:NextNumber(-50, 280), rng:NextNumber(-300, 2500))
		cloudPuff(folder, c, rng:NextNumber(30, 80), SUNSET[rng:NextInteger(1, #SUNSET)]:Lerp(C.White, 0.45), rng, rng:NextInteger(3, 4))
	end

	-- A rainbow over the far runway.
	local rainbow = { rgb(255, 70, 80), rgb(255, 150, 60), rgb(255, 225, 70), rgb(90, 220, 110), rgb(80, 170, 255), rgb(150, 100, 255) }
	local rc = o + V(0, floorY, 1900)
	for band, color in rainbow do
		local r = 520 - band * 15
		local segs = 30
		for k = 0, segs - 1 do
			local a0 = k / segs * math.pi
			local a1 = (k + 1) / segs * math.pi
			local p0 = rc + V(math.cos(a0) * r, math.sin(a0) * r, 0)
			local p1 = rc + V(math.cos(a1) * r, math.sin(a1) * r, 0)
			far(deco(folder, V(15, 3, (p1 - p0).Magnitude + 1), CFrame.lookAt((p0 + p1) / 2, p1), color, NEON, 0.35))
		end
	end

	-- Sky lanterns rising in the sunset.
	for i = 1, 30 do
		local p = o + V(side(rng) * rng:NextNumber(60, 500), rng:NextNumber(40, 260), rng:NextNumber(-100, 1800))
		local l = far(deco(folder, V(2.4, 3, 2.4), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rgb(255, 180, 90), NEON, 0.1))
		if i % 5 == 0 then
			glow(l, rgb(255, 170, 90), 30, 1.2)
		end
	end
end

--------------------------------------------------------------------------------
-- Zone 6: Starlight Galaxy
--------------------------------------------------------------------------------

local MOON = rgb(165, 165, 176)
local MOON_LIGHT = rgb(195, 195, 205)
local MOON_DARK = rgb(115, 115, 128)
local CYAN = rgb(80, 220, 255)
local VIOLET = rgb(170, 100, 255)

local function crater(parent: Instance, pos: Vector3, w: number, rng: Random)
	far(cyl(parent, 0.2, w, CFrame.new(pos + V(0, 0.1, 0)), MOON_DARK, Enum.Material.Slate))
	local lumps = if w > 60 then 10 else 8
	for k = 0, lumps - 1 do
		local a = k / lumps * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local seg = math.pi * w / lumps * 1.25
		far(ellip(parent, V(seg, w * 0.14, w * 0.16), CFrame.new(pos + V(math.cos(a) * w / 2, 0, math.sin(a) * w / 2)) * CFrame.Angles(0, -a + math.pi / 2, 0), MOON_LIGHT, Enum.Material.Slate))
	end
end

local function crystalSpire(parent: Instance, pos: Vector3, scale: number, color: Color3, rng: Random)
	for k = 1, 5 do
		local h = rng:NextNumber(6, 18) * scale
		local w = h * 0.26
		local tilt = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
		local p = deco(parent, V(w, h, w), CFrame.new(pos) * tilt * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), color:Lerp(C.White, rng:NextNumber(0, 0.3)), Enum.Material.Glass, 0.1)
		p.CastShadow = false
		if k == 1 then
			glow(p, color, 24 * scale, 1.6)
		end
	end
end

-- Banded planet built at `cf` (its Y axis is the spin axis); optional flat ring.
local function planet(parent: Instance, name: string, cf: CFrame, d: number, base: Color3, bands: { Color3 }, ringColor: Color3?, ringScale: number?, spinSpeed: number?): Model
	local m = newModel(name, parent)
	local core = part(m, V(d, d, d), cf, base, { Shape = BALL, CanCollide = false, Name = "Planet" })
	far(core)
	for i, color in bands do
		local h = (i / (#bands + 1) - 0.5) * d * 0.9
		local r = math.sqrt(math.max(0, (d / 2) ^ 2 - h * h))
		far(ellip(m, V(r * 2 * 1.012, d * 0.07, r * 2 * 1.012), cf * CFrame.new(0, h, 0), color))
	end
	if ringColor then
		local rs = ringScale or 1
		for layer = 0, 1 do
			local radius = d * (0.78 + layer * 0.2) * rs
			local width = d * 0.17 * rs
			local segs = if d > 200 then 40 else 22
			local segLen = 2 * math.pi * (radius + width / 2) / segs * 1.04
			for k = 0, segs - 1 do
				local a = k / segs * math.pi * 2
				far(deco(m, V(segLen, 0.6 + d * 0.004, width), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius), if layer == 0 then ringColor else ringColor:Lerp(C.White, 0.35), SMOOTH, 0.15 + layer * 0.15))
			end
		end
	end
	if spinSpeed then
		spin(m, core, "Y", spinSpeed)
	else
		m.PrimaryPart = core
	end
	return m
end

-- Five-pointed glowing star in the XY plane; `c` is its centre.
local function glowingStar(parent: Instance, c: Vector3, s: number, color: Color3): Model
	local m = newModel("Star", parent)
	local core = ball(m, s * 0.5, c, color, NEON)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		local rot = CFrame.new(c) * CFrame.Angles(0, 0, a)
		deco(m, V(s * 0.34, s * 0.55, s * 0.22), rot * CFrame.new(0, s * 0.3, 0), color, NEON)
		deco(m, V(s * 0.18, s * 0.4, s * 0.16), rot * CFrame.new(0, s * 0.68, 0), color:Lerp(C.White, 0.4), NEON)
	end
	far(ball(m, s * 1.9, c, color, NEON, 0.88))
	glow(core, color, s * 4, 2.5)
	spin(m, core, "Y", 0.35)
	return m
end

local function satellite(parent: Instance, c: Vector3, s: number, rng: Random)
	local m = newModel("Satellite", parent)
	local body = deco(m, V(s, s, s * 1.4), CFrame.new(c) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), C.Gold, Enum.Material.Foil)
	local cf = body.CFrame
	deco(m, V(s * 4.6, s * 0.12, s * 0.12), cf, rgb(200, 200, 210), Enum.Material.Metal)
	for _, x in { -1, 1 } do
		deco(m, V(s * 1.6, s * 0.06, s * 1.1), cf * CFrame.new(x * s * 1.6, 0, 0), rgb(40, 70, 170), Enum.Material.Glass)
		deco(m, V(s * 1.62, s * 0.07, s * 0.06), cf * CFrame.new(x * s * 1.6, 0, 0), rgb(200, 200, 220), Enum.Material.Metal)
	end
	disc(m, s * 0.1, s * 0.9, cf * CFrame.new(0, 0, s * 0.85), C.White)
	deco(m, V(s * 0.08, s * 0.08, s * 0.6), cf * CFrame.new(0, 0, s * 1.15), C.White)
	local blink = ball(m, s * 0.18, (cf * CFrame.new(0, s * 0.6, 0)).Position, rgb(255, 60, 60), NEON)
	glow(blink, rgb(255, 80, 80), s * 3, 1)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			far(p)
		end
	end
	spin(m, body, "Y", rng:NextNumber(0.03, 0.08))
end

-- Candy-striped Christmas rocket on a launch tower; `base` is the ground point.
local function rocket(parent: Instance, base: Vector3)
	deco(parent, V(26, 4, 26), CFrame.new(base + V(0, 2, 0)), rgb(90, 95, 110), Enum.Material.DiamondPlate)
	local bodyBase = base + V(0, 10, 0)
	for i = 0, 6 do
		cyl(parent, 7, 14, CFrame.new(bodyBase + V(0, 3.5 + i * 7, 0)), if i % 2 == 0 then C.Red else C.White)
	end
	for i = 0, 4 do
		cyl(parent, 3.2, 14 - i * 2.6, CFrame.new(bodyBase + V(0, 50.6 + i * 3.2, 0)), if i % 2 == 0 then C.White else C.Red)
	end
	ball(parent, 3.2, bodyBase + V(0, 66.5, 0), C.Gold, NEON)
	local star = deco(parent, V(4, 4, 1), CFrame.new(bodyBase + V(0, 70, 0)) * CFrame.Angles(0, 0, math.rad(45)), C.Gold, NEON)
	glow(star, C.Gold, 40, 2)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		deco(parent, V(1.2, 16, 9), CFrame.new(bodyBase + V(0, 6, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 9) * CFrame.Angles(math.rad(-12), math.rad(90), 0), C.DarkGreen)
	end
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		cyl(parent, 5, 4.4, CFrame.new(bodyBase + V(math.cos(a) * 3.6, -2.5, math.sin(a) * 3.6)), rgb(60, 60, 70), Enum.Material.Metal)
	end
	glow(ball(parent, 9, bodyBase + V(0, -5, 0), rgb(255, 150, 60), NEON, 0.2), rgb(255, 150, 60), 40, 2.5)
	for _, y in { 22, 34 } do
		local port = disc(parent, 0.6, 4.4, CFrame.new(bodyBase + V(7, y, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(120, 220, 255), NEON)
		glow(port, CYAN, 12, 1)
	end
	-- Lattice tower beside it.
	local tower = base + V(-17, 0, 0)
	for _, dx in { -5, 5 } do
		for _, dzz in { -5, 5 } do
			deco(parent, V(1.4, 84, 1.4), CFrame.new(tower + V(dx, 42, dzz)), rgb(200, 60, 50), Enum.Material.Metal)
		end
	end
	for y = 8, 80, 12 do
		for _, dzz in { -5, 5 } do
			deco(parent, V(10, 0.8, 0.8), CFrame.new(tower + V(0, y, dzz)), rgb(200, 60, 50), Enum.Material.Metal)
			deco(parent, V(0.6, 15.6, 0.6), CFrame.new(tower + V(0, y + 6, dzz)) * CFrame.Angles(0, 0, math.rad(40)), rgb(220, 220, 230), Enum.Material.Metal)
		end
	end
	for _, y in { 30, 56 } do
		deco(parent, V(12, 1.2, 2), CFrame.new(tower + V(9, y, 0)), rgb(220, 220, 230), Enum.Material.Metal)
	end
	glow(deco(parent, V(2, 2, 2), CFrame.new(tower + V(0, 85, 0)), rgb(255, 60, 60), NEON), rgb(255, 60, 60), 30, 1.5)
end

local function buildGalaxy(world: World, root: Folder, rng: Random, kit: Kit)
	local zone = Config.Zones[6]
	local o = zone.Origin
	local folder = newFolder(zone.Id, root)
	local Z = 6

	kit.Ground(folder, o, 0, 2000, -400, 9000, MOON, Enum.Material.Slate)

	-- Launch platform on a steel gantry, 20 studs up.
	local deckY = 20
	local steel = rgb(105, 112, 132)
	solid(folder, V(64, 2, 52), CFrame.new(o + V(0, deckY - 1, DECK_Z)), steel, Enum.Material.DiamondPlate)
	for _, x in { -28, 0, 28 } do
		for _, zz in { -32, -10, 12 } do
			solid(folder, V(3, deckY - 2, 3), CFrame.new(o + V(x, (deckY - 2) / 2, zz)), rgb(110, 115, 130), Enum.Material.Metal)
		end
	end
	for _, zz in { -32, 12 } do
		deco(folder, V(56, 1, 1), CFrame.new(o + V(0, 9, zz)), rgb(110, 115, 130), Enum.Material.Metal)
	end
	-- Neon edge trim and hazard stripes along the front.
	for _, zEdge in { DECK_Z - 26, DECK_Z + 26 } do
		glow(deco(folder, V(64, 0.4, 0.6), CFrame.new(o + V(0, deckY - 0.4, zEdge)), CYAN, NEON), CYAN, 24, 1)
	end
	for _, xEdge in { -32, 32 } do
		glow(deco(folder, V(0.6, 0.4, 52), CFrame.new(o + V(xEdge, deckY - 0.4, DECK_Z)), CYAN, NEON), CYAN, 24, 1)
		-- Railings.
		for zz = DECK_Z - 24, DECK_Z + 24, 8 do
			deco(folder, V(0.5, 4, 0.5), CFrame.new(o + V(xEdge * 0.97, deckY + 2, zz)), rgb(200, 200, 215), Enum.Material.Metal)
		end
		deco(folder, V(0.5, 0.5, 50), CFrame.new(o + V(xEdge * 0.97, deckY + 4, DECK_Z)), rgb(200, 200, 215), Enum.Material.Metal)
	end
	for i = 0, 15 do
		deco(folder, V(4, 0.1, 2), CFrame.new(o + V(-30 + i * 4, deckY + 0.05, DECK_Z + 25)), if i % 2 == 0 then rgb(255, 200, 40) else rgb(30, 30, 36))
	end
	backStairs(folder, o, deckY, steel, Enum.Material.DiamondPlate)
	addLaunch(world, kit, folder, o, deckY, Z)
	addRings(world, kit, folder, o, deckY, Z, { CYAN, VIOLET, C.White })
	addArches(kit, folder, o, 0)
	rocket(folder, o + V(-80, 0, -6))

	-- Moon base: glass domes and a lit Christmas tree.
	for _, spec in { { -110, 30, 36 }, { 120, 60, 30 }, { 100, -20, 26 } } do
		local c = o + V(spec[1], 0, spec[2])
		local dome = ball(folder, spec[3], c, rgb(160, 220, 255), Enum.Material.Glass, 0.45)
		glow(dome, rgb(150, 220, 255), spec[3], 1.5)
		cyl(folder, 1.2, spec[3] * 1.05, CFrame.new(c + V(0, 0.6, 0)), rgb(200, 200, 210), Enum.Material.Metal)
		ball(folder, spec[3] * 0.25, c + V(0, spec[3] * 0.12, 0), rgb(255, 200, 120), NEON)
	end
	for _, s in { -1, 1 } do
		local tree = kit.Place(ModelFactory.PineTree(30), CFrame.new(o + V(s * 50, 0, 40)), folder)
		noCollide(tree)
	end

	-- Runway edge lights.
	for i = 0, 39 do
		for _, s in { -1, 1 } do
			local l = deco(folder, V(1.6, 0.8, 1.6), CFrame.new(o + V(s * 42, 0.4, 20 + i * 25)), if i % 2 == 0 then CYAN else VIOLET, NEON)
			if i % 5 == 0 then
				glow(l, CYAN, 22, 1)
			end
		end
	end

	-- Craters, boulders and crystal spires.
	for _ = 1, 42 do
		local w = rng:NextNumber(20, 90)
		crater(folder, o + V(rng:NextNumber(-900, 900), 0, rng:NextNumber(-250, 2600)), w, rng)
	end
	for _ = 1, 50 do
		local s = side(rng)
		local w = rng:NextNumber(4, 18)
		far(ellip(folder, V(w, w * 0.7, w * 0.85), CFrame.new(o + V(s * rng:NextNumber(55, 900), w * 0.15, rng:NextNumber(-250, 2600))) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), MOON_DARK:Lerp(MOON_LIGHT, rng:NextNumber(0, 1)), Enum.Material.Slate))
	end
	local crystalColors = { VIOLET, CYAN, rgb(255, 110, 210) }
	for _ = 1, 22 do
		crystalSpire(folder, o + V(side(rng) * rng:NextNumber(55, 420), 0, rng:NextNumber(-100, 1800)), rng:NextNumber(1, 2.4), crystalColors[rng:NextInteger(1, #crystalColors)], rng)
	end

	-- Planet targets above the runway (non-colliding, sensor box around each).
	local planets = {
		{ x = -24, y = 90, z = 320, d = 34, base = rgb(150, 90, 230), bands = { rgb(190, 140, 255), rgb(110, 60, 190) }, ring = rgb(255, 150, 220) },
		{ x = 30, y = 130, z = 620, d = 42, base = rgb(60, 200, 190), bands = { rgb(150, 245, 230), rgb(30, 140, 150) }, ring = C.Gold },
		{ x = 0, y = 170, z = 1000, d = 54, base = rgb(240, 130, 60), bands = { rgb(255, 200, 120), rgb(200, 80, 40), rgb(255, 170, 90) }, ring = rgb(255, 230, 180) },
		{ x = -20, y = 210, z = 1450, d = 60, base = rgb(70, 120, 240), bands = { rgb(140, 190, 255), rgb(40, 70, 180) }, ring = CYAN },
	}
	for i, spec in planets do
		local c = o + V(spec.x, spec.y, spec.z)
		planet(folder, "PlanetTarget", CFrame.new(c) * CFrame.Angles(0.35, i, 0.3), spec.d, spec.base, spec.bands, spec.ring, 1, 0.12)
		glow(ball(folder, 1, c, spec.base, NEON, 1), spec.base, spec.d * 1.6, 1.5)
		local box = kit.SensorBox(folder, V(spec.d * 1.5, spec.d * 1.5, spec.d * 1.5), CFrame.new(c))
		kit.Sensor(world, box, "Planet", 3000, Z)
	end

	-- Star targets.
	local stars = {
		{ x = 20, y = 55, z = 180 },
		{ x = -30, y = 72, z = 430 },
		{ x = 26, y = 95, z = 760 },
		{ x = -22, y = 120, z = 880 },
		{ x = 34, y = 100, z = 1220 },
		{ x = 4, y = 150, z = 1650 },
	}
	local starColors = { C.Gold, rgb(255, 240, 150), rgb(255, 170, 230) }
	for i, spec in stars do
		local c = o + V(spec.x, spec.y, spec.z)
		glowingStar(folder, c, 9, starColors[(i % #starColors) + 1])
		local box = kit.SensorBox(folder, V(16, 16, 16), CFrame.new(c))
		kit.Sensor(world, box, "Star", 1200, Z)
	end

	for _ = 1, 7 do
		satellite(folder, o + V(side(rng) * rng:NextNumber(70, 260), rng:NextNumber(70, 260), rng:NextNumber(60, 1700)), rng:NextNumber(3, 5), rng)
	end

	-- Giant planets in the sky.
	planet(folder, "RingedGiant", CFrame.new(o + V(-1250, 600, 1500)) * CFrame.Angles(0.4, 0, 0.3), 540, rgb(220, 170, 110), { rgb(245, 215, 160), rgb(190, 120, 70), rgb(240, 200, 140), rgb(170, 100, 60), rgb(230, 190, 130) }, rgb(230, 200, 150), 1.1, 0.01)
	local earthC = o + V(1000, 430, 1750)
	local earth = planet(folder, "Earth", CFrame.new(earthC) * CFrame.Angles(0.3, 0, -0.2), 520, rgb(40, 110, 220), {}, nil, nil, 0.008)
	for _ = 1, 12 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.7, 0.7), rng:NextNumber(-1, 1)).Unit
		local w = rng:NextNumber(90, 200)
		far(ellip(earth, V(w, w * rng:NextNumber(0.5, 0.9), 40), CFrame.lookAt(earthC + dir * 248, earthC), if rng:NextNumber() < 0.75 then rgb(70, 170, 80) else rgb(200, 180, 120)))
	end
	for _ = 1, 8 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 1)).Unit
		local w = rng:NextNumber(80, 160)
		far(ellip(earth, V(w, w * 0.3, 30), CFrame.lookAt(earthC + dir * 258, earthC), C.White, SMOOTH, 0.25))
	end
	for _, y in { -1, 1 } do
		far(ellip(earth, V(200, 60, 200), CFrame.new(earthC + V(0, y * 238, 0)), C.Snow, Enum.Material.Snow))
	end
	far(ball(folder, 560, earthC, rgb(120, 190, 255), NEON, 0.88))
	-- Ornament planet: a giant red bauble with a gold cap and hook.
	local bauble = o + V(500, 760, 1300)
	local baubleModel = planet(folder, "OrnamentPlanet", CFrame.new(bauble), 220, rgb(210, 30, 50), { rgb(255, 210, 80) }, nil, nil, 0.02)
	cyl(baubleModel, 30, 56, CFrame.new(bauble + V(0, 112, 0)), C.Gold, Enum.Material.Foil)
	ModelFactory.Ring(baubleModel, CFrame.new(bauble + V(0, 138, 0)), 14, 3, 16, function(): Color3
		return C.Gold
	end, { Material = Enum.Material.Foil, CanCollide = false })
	for _, d in baubleModel:GetDescendants() do
		if d:IsA("BasePart") then
			far(d)
			if d.Name == "Planet" then
				d.Reflectance = 0.25
			end
		end
	end
	local moonC = o + V(-150, 950, 2150)
	local moon = planet(folder, "BigMoon", CFrame.new(moonC), 300, rgb(225, 225, 215), {}, nil, nil, 0.01)
	for _ = 1, 8 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 0.2)).Unit
		local w = rng:NextNumber(30, 80)
		far(ellip(moon, V(w, w, 14), CFrame.lookAt(moonC + dir * 146, moonC), rgb(175, 175, 170)))
	end
	planet(folder, "IcePlanet", CFrame.new(o + V(720, 260, 500)) * CFrame.Angles(-0.5, 0, 0.4), 120, rgb(170, 220, 255), { rgb(220, 245, 255) }, VIOLET, 1, 0.03)

	-- Starfield: a dome of tiny glowing stars, a milky-way band and soft nebulae.
	local center = o + V(0, 0, 600)
	local starTints = { C.White, C.White, C.White, rgb(200, 220, 255), rgb(255, 240, 190), rgb(255, 200, 230) }
	for _ = 1, 620 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.1, 1), rng:NextNumber(-1, 1))
		if dir.Magnitude > 0.05 then
			local s = rng:NextNumber(2.5, 8)
			far(deco(folder, V(s, s, s), CFrame.new(center + dir.Unit * 2000) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), starTints[rng:NextInteger(1, #starTints)], NEON))
		end
	end
	local bandCf = CFrame.Angles(0, 0.5, 0) * CFrame.Angles(0, 0, 1.05)
	for _ = 1, 220 do
		local a = rng:NextNumber(0, math.pi * 2)
		local local3 = V(math.cos(a), rng:NextNumber(-0.08, 0.08), math.sin(a))
		local dir = bandCf:VectorToWorldSpace(local3)
		if dir.Y > -0.05 then
			local s = rng:NextNumber(2, 5)
			far(deco(folder, V(s, s, s), CFrame.new(center + dir.Unit * 1950), if rng:NextNumber() < 0.5 then rgb(210, 200, 255) else C.White, NEON))
		end
	end
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		local dir = bandCf:VectorToWorldSpace(V(math.cos(a), 0, math.sin(a)))
		if dir.Y > 0 then
			far(ellip(folder, V(700, 220, 260), CFrame.lookAt(center + dir * 1850, center) * CFrame.Angles(0, 0, rng:NextNumber(0, 3)), if k % 2 == 0 then VIOLET else rgb(80, 120, 255), NEON, 0.86))
		end
	end
	-- A few big twinkling stars with cross spikes.
	for _ = 1, 10 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(0.15, 1), rng:NextNumber(-0.6, 1)).Unit
		local p = center + dir * 1900
		local cf = CFrame.lookAt(p, center)
		far(deco(folder, V(4, 36, 1), cf, C.White, NEON))
		far(deco(folder, V(36, 4, 1), cf, C.White, NEON))
		far(deco(folder, V(12, 12, 1), cf * CFrame.Angles(0, 0, math.rad(45)), rgb(200, 230, 255), NEON))
	end
end

function ExpansionZones.Build(world: World, root: Folder, rng: Random, kit: Kit)
	buildCandy(world, root, rng, kit)
	buildSky(world, root, rng, kit)
	buildGalaxy(world, root, rng, kit)
end

return ExpansionZones
