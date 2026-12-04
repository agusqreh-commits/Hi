--!strict
-- Builds every zone procedurally at server start and returns a registry of
-- launch pads, rings, target sensors and moving presents for ThrowService.
-- Zones 1-3 are built here; zones 4-6 live in ExpansionZones and use the same
-- helpers through `Kit`.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)
local ExpansionZones = require(script.Parent.ExpansionZones)

local C = ModelFactory.Colors
local part = ModelFactory.Part

local WorldTypes = require(script.Parent.WorldTypes)
export type Pad = WorldTypes.Pad
export type Ring = WorldTypes.Ring
export type Belt = WorldTypes.Belt
export type Snowman = WorldTypes.Snowman
export type World = WorldTypes.World
export type Kit = WorldTypes.Kit

local WorldBuilder = {}

local function place(model: Model, cf: CFrame, parent: Instance): Model
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

local function sensor(world: World, p: BasePart, kind: string, bonus: number, zone: number)
	p:SetAttribute("TargetKind", kind)
	p:SetAttribute("Bonus", bonus)
	p:SetAttribute("Zone", zone)
	p.CanQuery = true
	p.CanTouch = false
	p.CanCollide = false
	table.insert(world.Sensors, p)
end

local function makeSensorBox(parent: Instance, size: Vector3, cf: CFrame): Part
	return part(parent, size, cf, Color3.new(1, 1, 1), { Transparency = 1, CanCollide = false, Name = "Sensor" })
end

local function addRing(world: World, parent: Instance, zone: number, cf: CFrame, radius: number, mult: number, palette: { Color3 }?)
	local ring = place(ModelFactory.TargetRing(radius, mult, palette), cf, parent)
	CollectionService:AddTag(ring, "TargetRing")
	table.insert(world.Rings, {
		Zone = zone,
		Center = ring.PrimaryPart :: BasePart,
		Radius = radius,
		Mult = mult,
	})
end

local function addPad(world: World, parent: Instance, zone: number, cf: CFrame)
	local pad = place(ModelFactory.LaunchPad(10), cf, parent)
	local padPart = pad.PrimaryPart :: BasePart
	CollectionService:AddTag(padPart, "LaunchPad")
	padPart:SetAttribute("Zone", zone)
	table.insert(world.Pads, {
		Zone = zone,
		Part = padPart,
		Forward = cf.LookVector, -- pads are rotated 180° so LookVector points down the +Z runway
		Spawn = cf * CFrame.new(0, 4, 14),
	})
end

local function snowGround(parent: Instance, origin: Vector3, y: number, width: number, startZ: number, length: number, color: Color3?, material: Enum.Material?)
	local remaining = length
	local z = startZ
	while remaining > 0 do
		local seg = math.min(2000, remaining)
		local p = part(parent, Vector3.new(width, 4, seg), CFrame.new(origin + Vector3.new(0, y - 2, z + seg / 2)), color or C.Snow, {
			Material = material or Enum.Material.Snow,
			Name = "Ground",
		})
		CollectionService:AddTag(p, "Ground")
		remaining -= seg
		z += seg
	end
end

local function addPrompt(parent: BasePart, action: string, object: string, name: string, distance: number?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = distance or 14
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = parent
	return prompt
end

-- Launch-area layout in the origin's frame (origins are rotated 180°, so local +X is
-- world -X and local +Z points back toward the spawn). `spread` widens the layout
-- where the floor allows it (the workshop dais is larger than the village deck).
local function addNPCs(parent: Instance, origin: CFrame, spread: number, zoneIndex: number)
	local s = spread
	local santa = place(ModelFactory.SantaCoach(), origin * CFrame.new(18 * s, 0, -6) * CFrame.Angles(0, math.rad(60), 0), parent)
	addPrompt(santa.PrimaryPart :: BasePart, "Daily Quests", "Santa Coach", "QuestPrompt")
	local elf = place(ModelFactory.WorkshopElf(), origin * CFrame.new(-18 * s, 0, -6) * CFrame.Angles(0, math.rad(-60), 0), parent)
	addPrompt(elf.PrimaryPart :: BasePart, "Open Shop", "Workshop Elf", "ShopPrompt")

	-- Shop stall beside the elf, long side running along the deck edge.
	local stallCf = origin * CFrame.new(-19.5 * s, 0, -19) * CFrame.Angles(0, math.rad(90), 0)
	part(parent, Vector3.new(10, 4, 4), stallCf * CFrame.new(0, 2, 0), C.Brown, { Material = Enum.Material.WoodPlanks })
	part(parent, Vector3.new(10.4, 0.5, 4.4), stallCf * CFrame.new(0, 4.25, 0), C.Gold, { Reflectance = 0.15 })
	ModelFactory.StripedPost(parent, stallCf * CFrame.new(-4.5, 0, 0), 10, 0.8)
	ModelFactory.StripedPost(parent, stallCf * CFrame.new(4.5, 0, 0), 10, 0.8)
	for i = 0, 5 do
		part(parent, Vector3.new(1.8, 0.6, 5), stallCf * CFrame.new(-4.5 + i * 1.8, 10.2, 0), if i % 2 == 0 then C.Red else C.White)
	end
	for i = 0, 2 do
		place(ModelFactory.Gift(1.6, if i == 1 then C.Green else C.Red, C.Gold), stallCf * CFrame.new(-2.5 + i * 2.5, 4.5, 0), parent)
	end

	-- Egg dispenser pedestal, front-left of the pad.
	local eggCf = origin * CFrame.new(18 * s, 0, -22)
	local pedestal = ModelFactory.Part(parent, Vector3.new(1.5, 6, 6), eggCf * CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)), C.Gold, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Foil,
	})
	ModelFactory.Part(parent, Vector3.new(0.4, 6.6, 6.6), eggCf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 220, 90), {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local eggDef = Config.ZoneEgg(zoneIndex)
	local egg = place(ModelFactory.Egg(eggDef), eggCf * CFrame.new(0, 4, 0), parent)
	egg:ScaleTo(1.4)
	CollectionService:AddTag(egg, "SpinGear")
	egg:SetAttribute("SpinAxis", "Y")
	egg:SetAttribute("SpinSpeed", 0.8)
	local prompt = addPrompt(pedestal, "Hatch (" .. eggDef.Cost .. " Coins)", eggDef.Name, "EggPrompt")
	prompt:SetAttribute("Egg", eggDef.Id)
end

-- Two portals stand in the back corners facing inward, off the spawn camera's line
-- of sight: one to the previous zone and one to the next (wrapping around). The
-- Zones tab of the shop reaches every zone.
local PORTAL_COLORS = {
	C.Green,
	C.Gold,
	Color3.fromRGB(150, 110, 255),
	Color3.fromRGB(255, 120, 200),
	Color3.fromRGB(120, 210, 255),
	Color3.fromRGB(90, 60, 200),
}
local function addPortals(parent: Instance, origin: CFrame, current: number, spread: number)
	local count = #Config.Zones
	local targets = { ((current - 2) % count) + 1, (current % count) + 1 }
	for slot, index in targets do
		local zone = Config.Zones[index]
		local side = if slot == 1 then -1 else 1
		local cf = origin * CFrame.new(side * 17 * spread, 0, 5) * CFrame.Angles(0, math.rad(-side * 90), 0)
		local portal = place(ModelFactory.Portal(zone.Short, PORTAL_COLORS[index] or C.Gold), cf, parent)
		local prompt = addPrompt(portal.PrimaryPart :: BasePart, "Travel", zone.Name, "PortalPrompt", 12)
		prompt:SetAttribute("TargetZone", zone.Index)
	end
end

local function scatterTrees(parent: Instance, origin: Vector3, y: number, xMin: number, xMax: number, zMin: number, zMax: number, count: number, rng: Random)
	for _ = 1, count do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(xMin, xMax)
		local z = rng:NextNumber(zMin, zMax)
		local h = rng:NextNumber(18, 34)
		place(ModelFactory.PineTree(h), CFrame.new(origin + Vector3.new(x, y, z)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), parent)
	end
end

local function scatterGifts(parent: Instance, origin: Vector3, y: number, around: Vector3, count: number, rng: Random)
	local palette = { { C.Red, C.Gold }, { C.Green, C.Red }, { Color3.fromRGB(60, 110, 230), C.White }, { C.Gold, C.Red } }
	for _ = 1, count do
		local colors = palette[rng:NextInteger(1, #palette)]
		local size = rng:NextNumber(2, 4.5)
		local offset = Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))
		place(ModelFactory.Gift(size, colors[1], colors[2]), CFrame.new(origin + around + offset + Vector3.new(0, y, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), parent)
	end
end

-- Soft snow drifts beside the runway (visual only: mesh ellipsoids would collide as boxes) and a ring of low-poly mountains on the horizon
-- so the snowfield never reads as an endless flat plane.
local function ellipsoid(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean): Part
	local p = part(parent, size, cf, color, { Material = material, CanCollide = collide, Name = "Scenery" })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function addScenery(parent: Instance, origin: Vector3, y: number, rng: Random, snow: Color3, rock: Color3, zMax: number)
	-- Drifts (kept off the centre of the runway).
	for _ = 1, 40 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(38, 230)
		local z = rng:NextNumber(-60, zMax)
		local w = rng:NextNumber(16, 46)
		ellipsoid(parent, Vector3.new(w, rng:NextNumber(4, 9), w * rng:NextNumber(0.5, 0.9)), CFrame.new(origin + Vector3.new(x, y, z)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), snow, Enum.Material.Snow, false)
	end
	-- Mountains: a rocky base with a snow cap, both flanks and the far end.
	local function mountain(pos: Vector3, w: number, h: number)
		ellipsoid(parent, Vector3.new(w, h * 2, w * 0.8), CFrame.new(pos), rock, Enum.Material.Rock, false)
		-- The cap is wider than the rock from ~70% height up, so every peak reads snowy.
		ellipsoid(parent, Vector3.new(w * 0.72, h * 1.0, w * 0.6), CFrame.new(pos + Vector3.new(0, h * 0.7, 0)), snow, Enum.Material.Snow, false)
	end
	for i = 0, 7 do
		for _, side in { -1, 1 } do
			local z = -200 + i * (zMax + 400) / 7 + rng:NextNumber(-60, 60)
			mountain(origin + Vector3.new(side * rng:NextNumber(700, 950), y, z), rng:NextNumber(380, 620), rng:NextNumber(170, 300))
		end
	end
	for i = 0, 3 do
		mountain(origin + Vector3.new(-900 + i * 600 + rng:NextNumber(-80, 80), y, zMax + 700), rng:NextNumber(450, 650), rng:NextNumber(220, 330))
	end
end

-- Clusters of glowing ice crystals (glacier zone).
local function crystalCluster(parent: Instance, pos: Vector3, scale: number, rng: Random)
	for k = 1, 5 do
		local h = rng:NextNumber(6, 16) * scale
		local w = h * 0.28
		local tilt = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
		local p = part(parent, Vector3.new(w, h, w), CFrame.new(pos) * tilt * CFrame.new(0, h / 2, 0), Color3.fromRGB(120, 230, 255), {
			Material = Enum.Material.Glass,
			Transparency = 0.15,
			CanCollide = false,
		})
		p.CastShadow = false
		if k == 1 then
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(110, 230, 255)
			l.Range = 22 * scale
			l.Brightness = 1.6
			l.Parent = p
		end
	end
end

--------------------------------------------------------------------------------
-- Zone 1: Cozy Toy Village
--------------------------------------------------------------------------------

local function buildVillage(world: World, root: Folder, rng: Random)
	local zone = Config.Zones[1]
	local o = zone.Origin
	local folder = Instance.new("Folder")
	folder.Name = zone.Id
	folder.Parent = root

	snowGround(folder, o, 0, 2000, -300, 6500)

	-- Raised wooden launch deck with candy cane railings and stairs.
	local deckY = 12
	part(folder, Vector3.new(46, 2, 40), CFrame.new(o + Vector3.new(0, deckY - 1, -8)), C.Brown, { Material = Enum.Material.WoodPlanks, Name = "Deck" })
	for _, x in { -21, 21 } do
		for _, z in { -26, -8, 10 } do
			part(folder, Vector3.new(2.5, deckY - 2, 2.5), CFrame.new(o + Vector3.new(x, (deckY - 2) / 2, z)), C.DarkBrown, { Material = Enum.Material.WoodPlanks })
		end
	end
	place(ModelFactory.CandyFence(40), CFrame.new(o + Vector3.new(-23, deckY, -8)) * CFrame.Angles(0, math.rad(90), 0), folder)
	place(ModelFactory.CandyFence(40), CFrame.new(o + Vector3.new(23, deckY, -8)) * CFrame.Angles(0, math.rad(90), 0), folder)
	place(ModelFactory.CandyFence(16), CFrame.new(o + Vector3.new(-15, deckY, 12)), folder)
	place(ModelFactory.CandyFence(16), CFrame.new(o + Vector3.new(15, deckY, 12)), folder)
	-- Stairs down to the runway (front centre).
	for i = 0, 11 do
		part(folder, Vector3.new(12, 1, 2.2), CFrame.new(o + Vector3.new(0, deckY - 1.5 - i, 13 + i * 2)), C.Brown, { Material = Enum.Material.WoodPlanks })
	end

	local padCf = CFrame.new(o + Vector3.new(0, deckY, -4)) * CFrame.Angles(0, math.rad(180), 0)
	addPad(world, folder, 1, padCf)
	local deckOrigin = CFrame.new(o + Vector3.new(0, deckY, -16)) * CFrame.Angles(0, math.rad(180), 0)
	addNPCs(folder, deckOrigin, 1, 1)
	addPortals(folder, deckOrigin, 1, 1)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "VillageSpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(o + Vector3.new(0, deckY + 0.5, -20))
	spawn.Anchored = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = folder
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	local padZ = -4
	-- Distance arches.
	for _, d in { 50, 100, 200, 350, 500 } do
		place(ModelFactory.DistanceArch(d .. "m", 80), CFrame.new(o + Vector3.new(0, 0, padZ + d)), folder)
	end

	-- Winding path stripes for readability.
	for i = 0, 30 do
		part(folder, Vector3.new(18, 0.2, 20), CFrame.new(o + Vector3.new(math.sin(i * 0.45) * 14, 0.1, 20 + i * 20)), Color3.fromRGB(120, 85, 55), {
			Material = Enum.Material.Ground,
			CanCollide = false,
		})
	end

	-- Gingerbread cottages lining both sides.
	local wallColors = { C.Ginger, Color3.fromRGB(255, 170, 190), Color3.fromRGB(120, 170, 210), C.Ginger }
	for i = 0, 7 do
		for _, side in { -1, 1 } do
			local z = 40 + i * 70 + (if side > 0 then 30 else 0)
			local cottage = ModelFactory.Cottage(rng:NextNumber(20, 28), rng:NextNumber(16, 22), wallColors[(i % #wallColors) + 1], C.Red)
			place(cottage, CFrame.new(o + Vector3.new(side * 95, 0, z)) * CFrame.Angles(0, math.rad(side * 90), 0), folder)
		end
	end

	-- Candy cane fences framing the runway.
	for i = 0, 9 do
		for _, side in { -1, 1 } do
			place(ModelFactory.CandyFence(36), CFrame.new(o + Vector3.new(side * 60, 0, 30 + i * 55)) * CFrame.Angles(0, math.rad(90), 0), folder)
		end
	end

	scatterTrees(folder, o, 0, 120, 240, -100, 700, 46, rng)
	for i = 0, 6 do
		local side = if i % 2 == 0 then -1 else 1
		scatterGifts(folder, o, 0, Vector3.new(side * 48, 0, 60 + i * 70), 3, rng)
	end

	-- Chimney targets.
	for _, pos in { Vector3.new(-26, 0, 85), Vector3.new(24, 0, 150), Vector3.new(-6, 0, 230), Vector3.new(30, 0, 320), Vector3.new(-28, 0, 410), Vector3.new(4, 0, 470) } do
		local chimney = place(ModelFactory.Chimney(), CFrame.new(o + pos), folder)
		CollectionService:AddTag(chimney, "ChimneySmoke")
		sensor(world, chimney:FindFirstChild("Sensor") :: BasePart, "Chimney", 150, 1)
	end

	-- Grumpy snowmen.
	for _, pos in { Vector3.new(14, 0, 120), Vector3.new(-22, 0, 190), Vector3.new(18, 0, 280), Vector3.new(-12, 0, 380) } do
		-- ModelFactory models face -Z, toward the launch pad.
		local cf = CFrame.new(o + pos)
		local snowman = place(ModelFactory.Snowman(), cf, folder)
		local box = makeSensorBox(snowman, Vector3.new(12, 24, 12), cf * CFrame.new(0, 12, 0))
		sensor(world, box, "Snowman", 200, 1)
		world.Snowmen[snowman] = { Model = snowman, Home = cf, Down = false }
	end

	-- Aerial bullseye rings (heights relative to the deck).
	local ringSpecs = {
		{ z = 60, y = 30, r = 10, m = 2 },
		{ z = 140, y = 45, r = 9, m = 3 },
		{ z = 240, y = 62, r = 9, m = 5 },
		{ z = 380, y = 72, r = 8, m = 5 },
	}
	for _, spec in ringSpecs do
		addRing(world, folder, 1, CFrame.new(o + Vector3.new(0, deckY + spec.y, padZ + spec.z)), spec.r, spec.m)
	end

	-- Frozen pond with a giant bullseye at the far end.
	local pondCenter = o + Vector3.new(0, 0.2, 590)
	part(folder, Vector3.new(0.4, 150, 150), CFrame.new(pondCenter) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(170, 220, 255), {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Ice,
		Name = "Pond",
	})
	local targetCf = CFrame.new(o + Vector3.new(0, 30, 640))
	ModelFactory.BullseyeDisc(folder, targetCf, 52, 2, 6)
	part(folder, Vector3.new(4, 30, 4), CFrame.new(o + Vector3.new(0, 15, 642)), C.DarkBrown)
	local bullseye = makeSensorBox(folder, Vector3.new(54, 54, 10), targetCf)
	sensor(world, bullseye, "Bullseye", 400, 1)
	local flat = makeSensorBox(folder, Vector3.new(60, 6, 60), CFrame.new(pondCenter + Vector3.new(0, 3, 0)))
	sensor(world, flat, "Bullseye", 250, 1)
	ModelFactory.BullseyeDisc(folder, CFrame.new(pondCenter + Vector3.new(0, 0.3, 0)) * CFrame.Angles(math.rad(90), 0, 0), 56, 0.1, 6)

	scatterTrees(folder, o, 0, 90, 220, 700, 1400, 18, rng)
	addScenery(folder, o, 0, rng, C.Snow, Color3.fromRGB(140, 150, 170), 1500)
end

--------------------------------------------------------------------------------
-- Zone 2: Santa's Toy Workshop (indoor factory)
--------------------------------------------------------------------------------

local function buildWorkshop(world: World, root: Folder, rng: Random)
	local zone = Config.Zones[2]
	local o = zone.Origin
	local folder = Instance.new("Folder")
	folder.Name = zone.Id
	folder.Parent = root

	local hallLength, hallWidth, hallHeight = 1500, 260, 280
	local wood = { Material = Enum.Material.WoodPlanks }
	snowGround(folder, o, 0, hallWidth, -60, hallLength, Color3.fromRGB(150, 95, 55), Enum.Material.WoodPlanks)
	-- Walls, roof and end walls.
	for _, side in { -1, 1 } do
		part(folder, Vector3.new(6, hallHeight, hallLength), CFrame.new(o + Vector3.new(side * (hallWidth / 2 + 3), hallHeight / 2, -60 + hallLength / 2)), Color3.fromRGB(175, 110, 70), wood)
	end
	part(folder, Vector3.new(hallWidth + 12, 6, hallLength), CFrame.new(o + Vector3.new(0, hallHeight + 3, -60 + hallLength / 2)), Color3.fromRGB(150, 98, 60), wood)
	part(folder, Vector3.new(hallWidth, hallHeight, 6), CFrame.new(o + Vector3.new(0, hallHeight / 2, -63)), Color3.fromRGB(175, 110, 70), wood)
	local farWall = part(folder, Vector3.new(hallWidth, hallHeight, 6), CFrame.new(o + Vector3.new(0, hallHeight / 2, -60 + hallLength + 3)), Color3.fromRGB(175, 110, 70), wood)
	CollectionService:AddTag(farWall, "Ground")

	-- Rafters with warm string lights.
	for i = 0, 14 do
		local z = -20 + i * 100
		part(folder, Vector3.new(hallWidth, 6, 6), CFrame.new(o + Vector3.new(0, hallHeight - 12, z)), C.DarkBrown, wood)
		for b = 0, 12 do
			local x = -hallWidth / 2 + 10 + b * ((hallWidth - 20) / 12)
			part(folder, Vector3.new(1.4, 1.4, 1.4), CFrame.new(o + Vector3.new(x, hallHeight - 16 - math.sin(b / 12 * math.pi) * 6, z)), ModelFactory.BulbColors[((b + i) % 5) + 1], {
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
		-- Lanterns hang low on long chains: the rafters are too high for their light
		-- to reach the floor.
		for _, x in { -95, 95 } do
			local lanternY = 58
			local top = hallHeight - 12
			part(folder, Vector3.new(0.4, top - lanternY, 0.4), CFrame.new(o + Vector3.new(x, (top + lanternY) / 2, z)), Color3.fromRGB(90, 80, 70), {
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
			local core = part(folder, Vector3.new(3.2, 4.4, 3.2), CFrame.new(o + Vector3.new(x, lanternY - 3, z)), Color3.fromRGB(255, 205, 120), {
				Material = Enum.Material.Neon,
				CanCollide = false,
				Name = "Lantern",
			})
			for _, dy in { -2.6, 2.6 } do
				part(folder, Vector3.new(4.4, 0.8, 4.4), core.CFrame * CFrame.new(0, dy, 0), C.Gold, { Reflectance = 0.2, CanCollide = false })
			end
			part(folder, Vector3.new(1.6, 1.2, 1.6), core.CFrame * CFrame.new(0, 3.6, 0), C.Gold, { CanCollide = false })
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 190, 120)
			l.Range = 60
			l.Brightness = 2.2
			l.Shadows = false
			l.Parent = core
		end
	end

	-- Fireplaces along the walls: brick surround, dark firebox, logs, real flames,
	-- a mantel and stockings.
	for i = 0, 6 do
		for _, side in { -1, 1 } do
			local z = 40 + i * 200
			local inner = hallWidth / 2 - 5 -- room-facing side of the surround
			local function at(x: number, y: number, dz: number): CFrame
				return CFrame.new(o + Vector3.new(side * x, y, z + dz))
			end
			part(folder, Vector3.new(5, 20, 30), at(hallWidth / 2 - 2.5, 10, 0), C.Brick, { Material = Enum.Material.Brick })
			part(folder, Vector3.new(0.6, 11, 18), at(inner - 0.2, 6, 0), Color3.fromRGB(35, 20, 15), { CanCollide = false })
			part(folder, Vector3.new(4, 1, 22), at(inner - 2, 0.5, 0), Color3.fromRGB(120, 60, 45), { Material = Enum.Material.Brick })
			part(folder, Vector3.new(8, 2, 34), at(inner - 1.5, 21, 0), C.DarkBrown, { Material = Enum.Material.WoodPlanks })
			for _, dz in { -3, 3 } do
				part(folder, Vector3.new(12, 1.6, 1.6), at(inner - 2, 1.8, dz) * CFrame.Angles(0, math.rad(90 + dz * 4), 0), Color3.fromRGB(110, 70, 40), {
					Shape = Enum.PartType.Cylinder,
					Material = Enum.Material.Wood,
					CanCollide = false,
				})
			end
			local embers = part(folder, Vector3.new(3, 0.5, 13), at(inner - 2, 1.2, 0), Color3.fromRGB(255, 120, 30), {
				Material = Enum.Material.Neon,
				CanCollide = false,
				Name = "Hearth",
			})
			local flames = Instance.new("ParticleEmitter")
			flames.Texture = "rbxasset://textures/particles/fire_main.dds"
			flames.Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 80, 30))
			flames.LightEmission = 1
			flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 0.4) })
			flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			flames.Lifetime = NumberRange.new(0.5, 0.9)
			flames.Rate = 28
			flames.Speed = NumberRange.new(3, 6)
			flames.SpreadAngle = Vector2.new(10, 10)
			flames.EmissionDirection = Enum.NormalId.Top
			flames.Parent = embers
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 150, 60)
			l.Range = 40
			l.Brightness = 3
			l.Shadows = true
			l.Parent = embers
			for k, dz in { -10, 0, 10 } do
				local color = if k == 2 then C.Green else C.Red
				part(folder, Vector3.new(1, 4, 2.4), at(inner - 4.6, 17.6, dz), color, { Material = Enum.Material.Fabric, CanCollide = false })
				part(folder, Vector3.new(1, 1.4, 3.2), at(inner - 4.6, 15.4, dz + 0.5), color, { Material = Enum.Material.Fabric, CanCollide = false })
				part(folder, Vector3.new(1.3, 1.2, 2.8), at(inner - 4.6, 19.8, dz), C.White, { Material = Enum.Material.Fabric, CanCollide = false })
			end
		end
	end

	-- Wainscoting, garlands, wreaths and frosty windows along both walls.
	local zStart, zLen = -60, hallLength
	for _, side in { -1, 1 } do
		local wx = side * (hallWidth / 2 - 0.4)
		part(folder, Vector3.new(1, 22, zLen), CFrame.new(o + Vector3.new(wx, 11, zStart + zLen / 2)), Color3.fromRGB(150, 30, 40), { Material = Enum.Material.Fabric, CanCollide = false })
		part(folder, Vector3.new(1.3, 1.5, zLen), CFrame.new(o + Vector3.new(wx, 22.5, zStart + zLen / 2)), C.Gold, { Reflectance = 0.2, CanCollide = false })
		-- Pine garland swag with bulbs.
		part(folder, Vector3.new(zLen, 3, 3), CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 2), 48, zStart + zLen / 2)) * CFrame.Angles(0, math.rad(90), 0), C.DarkGreen, {
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
		})
		for b = 0, 55 do
			part(folder, Vector3.new(1.8, 1.8, 1.8), CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 3.6), 47, zStart + 10 + b * 26)), ModelFactory.BulbColors[(b % 5) + 1], {
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
		for k = 0, 8 do
			local z = 30 + k * 160
			-- Wreath with a red bow.
			local wreathCf = CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 1.5), 34, z)) * CFrame.Angles(0, math.rad(side * 90), 0)
			ModelFactory.Ring(folder, wreathCf, 5, 2.4, 14, function(n)
				return if n % 2 == 0 then C.DarkGreen else C.Green
			end, { CanCollide = false })
			for n = 0, 4 do
				local a = n / 5 * math.pi * 2
				part(folder, Vector3.new(0.9, 0.9, 0.9), wreathCf * CFrame.new(math.cos(a) * 5, math.sin(a) * 5, -1), C.Red, {
					Shape = Enum.PartType.Ball,
					Material = Enum.Material.Neon,
					CanCollide = false,
				})
			end
			part(folder, Vector3.new(3, 2, 1), wreathCf * CFrame.new(0, -5.5, -1), C.Red, { CanCollide = false })
			-- Frosty night window above.
			local winCf = CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 0.6), 110, z + 80)) * CFrame.Angles(0, math.rad(side * 90), 0)
			part(folder, Vector3.new(26, 40, 0.6), winCf, Color3.fromRGB(90, 140, 230), { Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false })
			for _, off in { Vector3.new(0, 21, 0), Vector3.new(0, -21, 0) } do
				part(folder, Vector3.new(30, 2.5, 1.4), winCf * CFrame.new(off), C.White, { CanCollide = false })
			end
			for _, x in { -14, 0, 14 } do
				part(folder, Vector3.new(if x == 0 then 1.2 else 2.5, 44, 1.4), winCf * CFrame.new(x, 0, 0), C.White, { CanCollide = false })
			end
			part(folder, Vector3.new(30, 1.2, 1.4), winCf, C.White, { CanCollide = false })
		end
	end
	-- Red carpet runner with gold edging down the hall.
	part(folder, Vector3.new(36, 0.2, zLen - 40), CFrame.new(o + Vector3.new(0, 0.1, zStart + 20 + (zLen - 40) / 2)), Color3.fromRGB(170, 30, 40), { Material = Enum.Material.Fabric, CanCollide = false })
	for _, x in { -18.5, 18.5 } do
		part(folder, Vector3.new(1.5, 0.25, zLen - 40), CFrame.new(o + Vector3.new(x, 0.12, zStart + 20 + (zLen - 40) / 2)), C.Gold, { CanCollide = false })
	end
	-- Hanging candy-stripe banners between rafters.
	for i = 0, 6 do
		for _, x in { -80, 80 } do
			local cf = CFrame.new(o + Vector3.new(x, hallHeight - 40, 40 + i * 200))
			for k = 0, 4 do
				part(folder, Vector3.new(12, 6, 0.3), cf * CFrame.new(0, -k * 6, 0), if k % 2 == 0 then C.Red else C.White, { CanCollide = false })
			end
			part(folder, Vector3.new(14, 1.2, 1.2), cf * CFrame.new(0, 3.5, 0), C.Gold, { CanCollide = false })
		end
	end

	-- Giant wooden gears (spun on the client).
	for i = 0, 5 do
		for _, side in { -1, 1 } do
			local gear = ModelFactory.Gear(rng:NextNumber(16, 26), 4, Color3.fromRGB(170, 110, 60))
			place(gear, CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 4), 70 + (i % 2) * 60, 80 + i * 220)), folder)
			CollectionService:AddTag(gear, "SpinGear")
			gear:SetAttribute("SpinAxis", "X")
			gear:SetAttribute("SpinSpeed", (if i % 2 == 0 then 0.4 else -0.5))
		end
	end

	-- Circular glowing THROW platform.
	part(folder, Vector3.new(6, 34, 34), CFrame.new(o + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(110, 60, 35), {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.WoodPlanks,
	})
	local padCf = CFrame.new(o + Vector3.new(0, 6, 0)) * CFrame.Angles(0, math.rad(180), 0)
	addPad(world, folder, 2, padCf)
	local floorOrigin = CFrame.new(o + Vector3.new(0, 0, -18)) * CFrame.Angles(0, math.rad(180), 0)
	addNPCs(folder, floorOrigin, 1.3, 2)
	addPortals(folder, floorOrigin, 2, 1.3)

	-- Conveyor belts carrying presents across the hall.
	for i, z in { 160, 330, 520, 760 } do
		local beltLength = hallWidth - 40
		place(ModelFactory.Conveyor(beltLength, 10), CFrame.new(o + Vector3.new(0, 0, z)) * CFrame.Angles(0, math.rad(90), 0), folder)
		local dir = if i % 2 == 0 then Vector3.xAxis else -Vector3.xAxis
		local start = o + Vector3.new(-dir.X * beltLength / 2, 5.5, z)
		local phases = {}
		for p = 0, 6 do
			table.insert(phases, p * (beltLength / 7))
		end
		table.insert(world.Belts, { Start = start, Direction = dir, Length = beltLength, Speed = 18 + i * 4, Phases = phases })
	end

	-- Hanging neon target rings.
	local ringSpecs = {
		{ z = 90, y = 40, x = 0, r = 10, m = 2 },
		{ z = 200, y = 72, x = -30, r = 9, m = 3 },
		{ z = 260, y = 70, x = 30, r = 9, m = 3 },
		{ z = 400, y = 100, x = 0, r = 9, m = 5 },
		{ z = 600, y = 125, x = -20, r = 8, m = 5 },
		{ z = 850, y = 140, x = 20, r = 8, m = 5 },
	}
	local neon = { Color3.fromRGB(255, 80, 200), Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 220, 60) }
	for _, spec in ringSpecs do
		local cf = CFrame.new(o + Vector3.new(spec.x, 6 + spec.y, spec.z))
		addRing(world, folder, 2, cf, spec.r, spec.m, neon)
		local top = cf.Position + Vector3.new(0, spec.r + 1, 0)
		local chainLen = (hallHeight - 12) - top.Y
		part(folder, Vector3.new(0.5, chainLen, 0.5), CFrame.new(top + Vector3.new(0, chainLen / 2, 0)), Color3.fromRGB(120, 120, 130), {
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
	end

	-- Toy piles along the floor.
	for i = 0, 10 do
		local side = if i % 2 == 0 then -1 else 1
		scatterGifts(folder, o, 0, Vector3.new(side * 95, 0, 80 + i * 110), 4, rng)
	end

	-- Golden Sleigh Loading Chute jackpot at the far end.
	local chuteCf = CFrame.new(o + Vector3.new(0, 0, 1250))
	local chuteW, chuteH = 40, 36
	local gold = { Material = Enum.Material.Foil }
	part(folder, Vector3.new(chuteW, chuteH, 3), chuteCf * CFrame.new(0, chuteH / 2, -chuteW / 2), C.Gold, gold)
	part(folder, Vector3.new(chuteW, chuteH + 10, 3), chuteCf * CFrame.new(0, (chuteH + 10) / 2, chuteW / 2), C.Gold, gold)
	part(folder, Vector3.new(3, chuteH, chuteW), chuteCf * CFrame.new(-chuteW / 2, chuteH / 2, 0), C.Gold, gold)
	part(folder, Vector3.new(3, chuteH, chuteW), chuteCf * CFrame.new(chuteW / 2, chuteH / 2, 0), C.Gold, gold)
	ModelFactory.Ring(folder, chuteCf * CFrame.new(0, chuteH + 1, 0) * CFrame.Angles(math.rad(90), 0, 0), chuteW / 2 - 2, 1.2, 24, function(i)
		return if i % 2 == 0 then C.Gold else C.Red
	end, { Material = Enum.Material.Neon, CanCollide = false })
	-- Candy-stripe corner posts, red trim bands, a glowing floor and a jackpot sign.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ModelFactory.StripedPost(folder, chuteCf * CFrame.new(x * (chuteW / 2 + 1), 0, z * (chuteW / 2 + 1)), chuteH + 14, 4)
			part(folder, Vector3.new(5, 5, 5), chuteCf * CFrame.new(x * (chuteW / 2 + 1), chuteH + 16, z * (chuteW / 2 + 1)), C.Gold, {
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
	end
	for _, y in { 8, chuteH - 6 } do
		part(folder, Vector3.new(chuteW + 0.4, 2.5, 3.4), chuteCf * CFrame.new(0, y, -chuteW / 2), C.Red, { CanCollide = false })
	end
	local chuteFloor = part(folder, Vector3.new(chuteW - 4, 0.4, chuteW - 4), chuteCf * CFrame.new(0, 0.3, 0), Color3.fromRGB(255, 210, 80), {
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 210, 110)
	glow.Range = 60
	glow.Brightness = 2
	glow.Shadows = false
	glow.Parent = chuteFloor
	local coinsUp = Instance.new("ParticleEmitter")
	coinsUp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	coinsUp.Color = ColorSequence.new(Color3.fromRGB(255, 235, 130), Color3.fromRGB(255, 170, 40))
	coinsUp.LightEmission = 1
	coinsUp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
	coinsUp.Lifetime = NumberRange.new(1.5, 2.5)
	coinsUp.Rate = 40
	coinsUp.Speed = NumberRange.new(10, 18)
	coinsUp.SpreadAngle = Vector2.new(12, 12)
	coinsUp.EmissionDirection = Enum.NormalId.Top
	coinsUp.Parent = chuteFloor
	local sign = part(folder, Vector3.new(chuteW + 4, 9, 1.2), chuteCf * CFrame.new(0, chuteH + 6, -chuteW / 2 - 1), C.Red, { CanCollide = false, Name = "ChuteSign" })
	part(folder, Vector3.new(chuteW + 6, 10.5, 0.8), sign.CFrame * CFrame.new(0, 0, 0.4), C.Gold, { CanCollide = false })
	ModelFactory.SurfaceText(sign, Enum.NormalId.Front, "SLEIGH CHUTE JACKPOT", C.White, Color3.fromRGB(120, 20, 30))
	local chuteSensor = makeSensorBox(folder, Vector3.new(chuteW - 4, chuteH - 4, chuteW - 4), chuteCf * CFrame.new(0, chuteH / 2, 0))
	sensor(world, chuteSensor, "Chute", 2500, 2)
	local sleigh = place(ModelFactory.Throwable("Sleigh"), chuteCf * CFrame.new(0, chuteH + 20, 10), folder)
	sleigh:ScaleTo(5)
	for _, d in sleigh:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
end

--------------------------------------------------------------------------------
-- Zone 3: Aurora Glacier Peak
--------------------------------------------------------------------------------

local function buildGlacier(world: World, root: Folder, rng: Random)
	local zone = Config.Zones[3]
	local o = zone.Origin
	local folder = Instance.new("Folder")
	folder.Name = zone.Id
	folder.Parent = root

	local ice = Color3.fromRGB(170, 215, 245)
	local deepIce = Color3.fromRGB(90, 150, 210)
	snowGround(folder, o, -30, 2000, -400, 6900, ice, Enum.Material.Glacier)

	-- Icy mountain with the launch ramp on top.
	local peakY = 120
	part(folder, Vector3.new(90, peakY + 30, 140), CFrame.new(o + Vector3.new(0, (peakY + 30) / 2 - 30, -70)), Color3.fromRGB(220, 235, 250), {
		Material = Enum.Material.Glacier,
		Name = "Mountain",
	})
	-- Ramp starts past the pad and slopes down over the canyon edge.
	part(folder, Vector3.new(50, 3, 36), CFrame.new(o + Vector3.new(0, peakY - 3, 14)) * CFrame.Angles(math.rad(14), 0, 0), C.Snow, { Material = Enum.Material.Snow, Name = "Ramp" })
	for i = 0, 4 do
		for _, side in { -1, 1 } do
			place(ModelFactory.PeppermintTorch(), CFrame.new(o + Vector3.new(side * 40, peakY, -60 + i * 14)), folder)
		end
	end
	local padCf = CFrame.new(o + Vector3.new(0, peakY, -24)) * CFrame.Angles(0, math.rad(180), 0)
	addPad(world, folder, 3, padCf)
	local peakOrigin = CFrame.new(o + Vector3.new(0, peakY, -60)) * CFrame.Angles(0, math.rad(180), 0)
	addNPCs(folder, peakOrigin, 1.25, 3)
	addPortals(folder, peakOrigin, 3, 1.25)

	-- Canyon walls: stacked, rounded ice cliffs with snow caps and icicles.
	for i = 0, 11 do
		for _, side in { -1, 1 } do
			local h = rng:NextNumber(110, 190)
			local x = side * rng:NextNumber(200, 235)
			local z = -40 + i * 175 + rng:NextNumber(-20, 20)
			local base = o + Vector3.new(x, -30, z)
			local tint = Color3.fromRGB(150, 195, 235):Lerp(Color3.fromRGB(210, 232, 252), rng:NextNumber(0, 0.6))
			ellipsoid(folder, Vector3.new(110, h * 2, 230), CFrame.new(base) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), tint, Enum.Material.Glacier, false)
			ellipsoid(folder, Vector3.new(80, h * 1.2, 170), CFrame.new(base + Vector3.new(-side * 18, h * 0.35, rng:NextNumber(-30, 30))), tint:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Glacier, false)
			ellipsoid(folder, Vector3.new(70, h * 0.35, 150), CFrame.new(base + Vector3.new(-side * 10, h * 0.92, 0)), Color3.fromRGB(235, 245, 255), Enum.Material.Snow, false)
			for k = 0, 4 do
				local len = rng:NextNumber(6, 16)
				local icicle = part(folder, Vector3.new(1.6, len, 1.6), CFrame.new(base + Vector3.new(-side * 44, h * 0.55 - len / 2, -60 + k * 30)), Color3.fromRGB(200, 240, 255), {
					Material = Enum.Material.Glass,
					Transparency = 0.2,
					CanCollide = false,
				})
				icicle.CastShadow = false
			end
		end
	end

	-- Floating iceberg islands (land on top for a bonus).
	local bergs = {
		Vector3.new(-45, 95, 190),
		Vector3.new(50, 75, 340),
		Vector3.new(0, 55, 520),
		Vector3.new(-60, 40, 700),
		Vector3.new(55, 30, 860),
	}
	for _, pos in bergs do
		local cf = CFrame.new(o + pos)
		part(folder, Vector3.new(34, 8, 34), cf, Color3.fromRGB(200, 235, 255), { Material = Enum.Material.Ice })
		part(folder, Vector3.new(22, 14, 22), cf * CFrame.new(0, -10, 0) * CFrame.Angles(0, math.rad(45), 0), deepIce, { Material = Enum.Material.Ice })
		ModelFactory.Ring(folder, cf * CFrame.new(0, 4.4, 0) * CFrame.Angles(math.rad(90), 0, 0), 15, 0.6, 24, function()
			return Color3.fromRGB(80, 255, 240)
		end, { Material = Enum.Material.Neon, CanCollide = false })
		local s = makeSensorBox(folder, Vector3.new(34, 8, 34), cf * CFrame.new(0, 7, 0))
		sensor(world, s, "Iceberg", 600, 3)
	end

	-- Aurora target rings.
	local aurora = { Color3.fromRGB(80, 255, 160), Color3.fromRGB(170, 100, 255), Color3.fromRGB(80, 220, 255) }
	for _, spec in {
		{ z = 120, y = 150, x = 0, r = 11, m = 2 },
		{ z = 260, y = 165, x = -25, r = 10, m = 3 },
		{ z = 420, y = 165, x = 25, r = 9, m = 5 },
		{ z = 640, y = 150, x = 0, r = 9, m = 5 },
	} do
		addRing(world, folder, 3, CFrame.new(o + Vector3.new(spec.x, spec.y, spec.z)), spec.r, spec.m, aurora)
	end

	-- Crystalline ice bridge leading to the Frosted Yeti Fortress.
	for i = 0, 19 do
		local z = 900 + i * 10
		part(folder, Vector3.new(24, 3, 10.5), CFrame.new(o + Vector3.new(0, 10 + math.sin(i / 19 * math.pi) * 12, z)), Color3.fromRGB(190, 240, 255), {
			Material = Enum.Material.Glass,
			Transparency = 0.2,
		})
	end
	local fortZ = 1180
	part(folder, Vector3.new(160, 50, 120), CFrame.new(o + Vector3.new(0, -5, fortZ)), Color3.fromRGB(150, 195, 235), { Material = Enum.Material.Glacier })
	for _, x in { -70, 70 } do
		part(folder, Vector3.new(24, 90, 24), CFrame.new(o + Vector3.new(x, 25, fortZ - 50)), Color3.fromRGB(200, 230, 255), { Material = Enum.Material.Ice })
		part(folder, Vector3.new(30, 6, 30), CFrame.new(o + Vector3.new(x, 73, fortZ - 50)), C.Snow, { Material = Enum.Material.Snow })
	end
	part(folder, Vector3.new(116, 40, 8), CFrame.new(o + Vector3.new(0, 40, fortZ - 56)), Color3.fromRGB(200, 230, 255), { Material = Enum.Material.Ice })
	-- Battlements, ice-brick courses, glowing trim and a gate so the fortress reads as
	-- a castle rather than a flat slab.
	local wallFront = fortZ - 60
	local brick = Color3.fromRGB(165, 205, 240)
	for _, y in { 27, 34, 51, 58 } do
		part(folder, Vector3.new(116, 0.6, 0.4), CFrame.new(o + Vector3.new(0, y, wallFront - 0.1)), brick, { CanCollide = false })
	end
	for x = -54, 54, 12 do
		part(folder, Vector3.new(7, 7, 9), CFrame.new(o + Vector3.new(x, 63.5, fortZ - 56)), Color3.fromRGB(205, 232, 255), { Material = Enum.Material.Ice })
		part(folder, Vector3.new(7.6, 1.2, 9.6), CFrame.new(o + Vector3.new(x, 67.6, fortZ - 56)), C.Snow, { Material = Enum.Material.Snow, CanCollide = false })
	end
	for _, y in { 20.6, 59.4 } do
		part(folder, Vector3.new(116, 1.2, 0.6), CFrame.new(o + Vector3.new(0, y, wallFront - 0.3)), Color3.fromRGB(90, 230, 255), {
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	part(folder, Vector3.new(16, 10, 0.6), CFrame.new(o + Vector3.new(0, 26, wallFront - 0.2)), Color3.fromRGB(30, 45, 80), { CanCollide = false, Name = "Gate" })
	for _, x in { -8.8, 8.8 } do
		ModelFactory.StripedPost(folder, CFrame.new(o + Vector3.new(x, 21, wallFront - 0.8)), 11, 1.6, { CanCollide = false })
	end
	part(folder, Vector3.new(20, 1.6, 1.6), CFrame.new(o + Vector3.new(0, 32, wallFront - 0.8)), C.Gold, { CanCollide = false })
	for _, x in { -70, 70 } do
		for _, dx in { -10, 10 } do
			for _, dz in { -10, 10 } do
				part(folder, Vector3.new(6, 6, 6), CFrame.new(o + Vector3.new(x + dx, 79, fortZ - 50 + dz)), Color3.fromRGB(205, 232, 255), { Material = Enum.Material.Ice })
			end
		end
		crystalCluster(folder, o + Vector3.new(x, 76, fortZ - 50), 1.3, rng)
		place(ModelFactory.PeppermintTorch(), CFrame.new(o + Vector3.new(math.sign(x) * 36, 60, fortZ - 56)), folder) -- between merlons
	end
	for _, x in { -36, 0, 36 } do
		local cf = CFrame.new(o + Vector3.new(x, 42, fortZ - 61))
		ModelFactory.BullseyeDisc(folder, cf, 16, 1, 4)
		sensor(world, makeSensorBox(folder, Vector3.new(16, 16, 6), cf), "Bullseye", 900, 3)
	end

	local yeti = place(ModelFactory.YetiBoss(), CFrame.new(o + Vector3.new(0, 20, fortZ)), folder)
	world.Yeti = yeti
	local yetiSensor = makeSensorBox(folder, Vector3.new(46, 52, 26), CFrame.new(o + Vector3.new(0, 46, fortZ)))
	sensor(world, yetiSensor, "Yeti", 0, 3)
	world.YetiSensor = yetiSensor

	local hpAnchor = part(folder, Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(0, 82, fortZ)), C.White, { Transparency = 1, CanCollide = false, Name = "YetiHPAnchor" })
	local bb = Instance.new("BillboardGui")
	bb.Name = "YetiHP"
	bb.Size = UDim2.fromScale(56, 11) -- studs, so it shrinks with distance
	bb.LightInfluence = 0
	bb.MaxDistance = 1600
	bb.Parent = hpAnchor
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.45, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = "HOLIDAY YETI"
	title.Parent = bb
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.new(1, 0, 0.45, 0)
	back.Position = UDim2.fromScale(0, 0.52)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
	back.Parent = bb
	Instance.new("UICorner").Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 230, 255)
	fill.Parent = back
	Instance.new("UICorner").Parent = fill

	-- Aurora curtains high in the sky: soft camera-facing beams (layered widths fake a
	-- vertical fade) instead of solid slabs. The client waves their curves.
	local auroraHolder = part(folder, Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(0, 500, 0)), C.White, {
		Transparency = 1,
		CanCollide = false,
		Name = "AuroraHolder",
	})
	auroraHolder.CanQuery = false
	auroraHolder.CanTouch = false
	for r = 0, 2 do
		local colorA, colorB = aurora[r + 1], aurora[((r + 1) % #aurora) + 1]
		local points: { Attachment } = {}
		for i = 0, 10 do
			local a = Instance.new("Attachment")
			a.Name = "Aurora" .. r .. "_" .. i
			a.Parent = auroraHolder
			-- Holder sits unrotated at (0, 500, 0) above the zone origin.
			a.Position = Vector3.new(math.sin(i * 0.7 + r * 2) * 220 + (r - 1) * 160, -30 + r * 60 + math.sin(i * 0.9 + r) * 30, -300 + i * 200)
			table.insert(points, a)
		end
		for i = 1, #points - 1 do
			for layer, spec in { { 170, 0.86 }, { 100, 0.72 }, { 40, 0.55 } } do
				local beam = Instance.new("Beam")
				beam.Name = "AuroraBeam"
				beam.Attachment0 = points[i]
				beam.Attachment1 = points[i + 1]
				beam.Width0 = spec[1]
				beam.Width1 = spec[1]
				beam.FaceCamera = true
				beam.Segments = 12
				beam.LightEmission = 1
				beam.LightInfluence = 0
				beam.Color = ColorSequence.new(colorA, colorB)
				beam.Transparency = NumberSequence.new(spec[2])
				beam:SetAttribute("Phase", i * 0.6 + r * 1.7 + layer * 0.15)
				beam.Parent = auroraHolder
			end
		end
	end

	for _, d in { 200, 500, 800 } do
		place(ModelFactory.DistanceArch(d .. "m", 120), CFrame.new(o + Vector3.new(0, -30, -24 + d)), folder)
	end
	scatterTrees(folder, o, -30, 120, 170, 0, 1400, 24, rng)
	addScenery(folder, o, -30, rng, Color3.fromRGB(225, 238, 255), Color3.fromRGB(120, 140, 180), 1500)
	for _ = 1, 22 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		crystalCluster(folder, o + Vector3.new(side * rng:NextNumber(40, 170), -30, rng:NextNumber(40, 1100)), rng:NextNumber(1, 2.2), rng)
	end
	for _, pos in { Vector3.new(-38, 120, -110), Vector3.new(38, 120, -100), Vector3.new(-30, 120, -8), Vector3.new(30, 120, -12) } do
		crystalCluster(folder, o + pos, 0.8, rng)
	end
end

-- Shared building helpers for ExpansionZones.
local kit: Kit = {
	Place = place,
	Sensor = sensor,
	SensorBox = makeSensorBox,
	AddRing = addRing,
	AddPad = addPad,
	Ground = snowGround,
	AddPrompt = addPrompt,
	AddNPCs = addNPCs,
	AddPortals = addPortals,
	ScatterTrees = scatterTrees,
	ScatterGifts = scatterGifts,
	Ellipsoid = ellipsoid,
	AddScenery = addScenery,
	CrystalCluster = crystalCluster,
}
WorldBuilder.Kit = kit

function WorldBuilder.Build(): World
	local existing = workspace:FindFirstChild("World")
	if existing then
		existing:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "World"

	local world: World = {
		Root = root,
		Pads = {},
		Rings = {},
		Sensors = {},
		Belts = {},
		Snowmen = {},
		Yeti = nil,
		YetiSensor = nil,
	}

	local rng = Random.new(2512)
	buildVillage(world, root, rng)
	buildWorkshop(world, root, rng)
	buildGlacier(world, root, rng)
	ExpansionZones.Build(world, root, rng, WorldBuilder.Kit)

	-- Every decorative part is anchored; projectiles should not snag on lights.
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if d.Transparency >= 1 and d.Name ~= "Sensor" then
				d.CanQuery = false
			end
		end
	end

	-- Belt metadata for client-side present animation.
	local beltFolder = Instance.new("Folder")
	beltFolder.Name = "Belts"
	for i, belt in world.Belts do
		local cfg = Instance.new("Configuration")
		cfg.Name = "Belt" .. i
		cfg:SetAttribute("Start", belt.Start)
		cfg:SetAttribute("Direction", belt.Direction)
		cfg:SetAttribute("Length", belt.Length)
		cfg:SetAttribute("Speed", belt.Speed)
		cfg:SetAttribute("Count", #belt.Phases)
		cfg.Parent = beltFolder
	end
	beltFolder.Parent = root

	root.Parent = workspace

	-- Volumetric clouds (the client adjusts cover per zone).
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = Color3.fromRGB(255, 255, 255)
		clouds.Parent = terrain
	end
	return world
end

-- Present position on a belt at server time `t` (shared formula with the client).
function WorldBuilder.PresentPosition(belt: Belt, phase: number, t: number): Vector3
	local d = (t * belt.Speed + phase) % belt.Length
	return belt.Start + belt.Direction * d
end

return WorldBuilder
