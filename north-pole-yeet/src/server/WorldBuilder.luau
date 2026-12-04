--!strict
-- Builds all three zones procedurally at server start and returns a registry of
-- launch pads, rings, target sensors and moving presents for ThrowService.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ModelFactory = require(Shared.ModelFactory)

local C = ModelFactory.Colors
local part = ModelFactory.Part

export type Pad = { Zone: number, Part: BasePart, Forward: Vector3, Spawn: CFrame }
export type Ring = { Zone: number, Center: BasePart, Radius: number, Mult: number }
export type Belt = { Start: Vector3, Direction: Vector3, Length: number, Speed: number, Phases: { number } }
export type Snowman = { Model: Model, Home: CFrame, Down: boolean }
export type World = {
	Root: Folder,
	Pads: { Pad },
	Rings: { Ring },
	Sensors: { BasePart },
	Belts: { Belt },
	Snowmen: { [Model]: Snowman },
	Yeti: Model?,
	YetiSensor: BasePart?,
}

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

local function addNPCs(parent: Instance, origin: CFrame)
	local santa = place(ModelFactory.SantaCoach(), origin * CFrame.new(18, 0, -4) * CFrame.Angles(0, math.rad(60), 0), parent)
	addPrompt(santa.PrimaryPart :: BasePart, "Daily Quests", "Santa Coach", "QuestPrompt")
	local elf = place(ModelFactory.WorkshopElf(), origin * CFrame.new(-18, 0, -4) * CFrame.Angles(0, math.rad(-60), 0), parent)
	addPrompt(elf.PrimaryPart :: BasePart, "Open Shop", "Workshop Elf", "ShopPrompt")

	-- Stall behind the elf.
	local stallCf = origin * CFrame.new(-17, 0, 6)
	part(parent, Vector3.new(10, 4, 4), stallCf * CFrame.new(0, 2, 0), C.Brown, { Material = Enum.Material.WoodPlanks })
	ModelFactory.StripedPost(parent, stallCf * CFrame.new(-4.5, 0, 0), 10, 0.8)
	ModelFactory.StripedPost(parent, stallCf * CFrame.new(4.5, 0, 0), 10, 0.8)
	for i = 0, 5 do
		part(parent, Vector3.new(1.8, 0.6, 5), stallCf * CFrame.new(-4.5 + i * 1.8, 10.2, 0), if i % 2 == 0 then C.Red else C.White)
	end

	-- Egg dispenser pedestal.
	-- Kept clear of the launch pad (radius 10) and the workshop dais (radius 17).
	local eggCf = origin * CFrame.new(-19, 0, -19)
	local pedestal = ModelFactory.Part(parent, Vector3.new(1.5, 6, 6), eggCf * CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)), C.Gold, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Foil,
	})
	local egg = place(ModelFactory.Egg(), eggCf * CFrame.new(0, 4, 0), parent)
	egg:ScaleTo(1.4)
	CollectionService:AddTag(egg, "SpinGear")
	egg:SetAttribute("SpinAxis", "Y")
	egg:SetAttribute("SpinSpeed", 0.8)
	addPrompt(pedestal, "Hatch (" .. Config.Egg.Cost .. " Coins)", Config.Egg.Name, "EggPrompt")
end

local function addPortals(parent: Instance, origin: CFrame, current: number)
	local slot = 0
	for _, zone in Config.Zones do
		if zone.Index ~= current then
			local color = if zone.Index == 1 then C.Green elseif zone.Index == 2 then C.Gold else Color3.fromRGB(150, 110, 255)
			local portal = place(ModelFactory.Portal(zone.Short, color), origin * CFrame.new(-8 + slot * 16, 0, 10), parent)
			local prompt = addPrompt(portal.PrimaryPart :: BasePart, "Travel", zone.Name, "PortalPrompt", 12)
			prompt:SetAttribute("TargetZone", zone.Index)
			slot += 1
		end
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

--------------------------------------------------------------------------------
-- Zone 1: Cozy Toy Village
--------------------------------------------------------------------------------

local function buildVillage(world: World, root: Folder, rng: Random)
	local zone = Config.Zones[1]
	local o = zone.Origin
	local folder = Instance.new("Folder")
	folder.Name = zone.Id
	folder.Parent = root

	snowGround(folder, o, 0, 520, -120, 4000)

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
	addNPCs(folder, deckOrigin)
	addPortals(folder, deckOrigin, 1)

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
		part(folder, Vector3.new(6, hallHeight, hallLength), CFrame.new(o + Vector3.new(side * (hallWidth / 2 + 3), hallHeight / 2, -60 + hallLength / 2)), Color3.fromRGB(120, 70, 40), wood)
	end
	part(folder, Vector3.new(hallWidth + 12, 6, hallLength), CFrame.new(o + Vector3.new(0, hallHeight + 3, -60 + hallLength / 2)), Color3.fromRGB(90, 52, 30), wood)
	part(folder, Vector3.new(hallWidth, hallHeight, 6), CFrame.new(o + Vector3.new(0, hallHeight / 2, -63)), Color3.fromRGB(120, 70, 40), wood)
	local farWall = part(folder, Vector3.new(hallWidth, hallHeight, 6), CFrame.new(o + Vector3.new(0, hallHeight / 2, -60 + hallLength + 3)), Color3.fromRGB(120, 70, 40), wood)
	CollectionService:AddTag(farWall, "Ground")

	-- Rafters with warm string lights.
	for i = 0, 14 do
		local z = -20 + i * 100
		part(folder, Vector3.new(hallWidth, 6, 6), CFrame.new(o + Vector3.new(0, hallHeight - 12, z)), C.DarkBrown, wood)
		for b = 0, 12 do
			local x = -hallWidth / 2 + 10 + b * ((hallWidth - 20) / 12)
			local bulb = part(folder, Vector3.new(1.4, 1.4, 1.4), CFrame.new(o + Vector3.new(x, hallHeight - 16 - math.sin(b / 12 * math.pi) * 6, z)), ModelFactory.BulbColors[((b + i) % 5) + 1], {
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			if b % 4 == 0 then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(255, 200, 130)
				l.Range = 50
				l.Brightness = 1.5
				l.Parent = bulb
			end
		end
	end

	-- Hearth glow along the walls.
	for i = 0, 6 do
		for _, side in { -1, 1 } do
			local z = 40 + i * 200
			part(folder, Vector3.new(4, 14, 24), CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 2), 7, z)), C.Brick, { Material = Enum.Material.Brick })
			local fire = part(folder, Vector3.new(1, 8, 16), CFrame.new(o + Vector3.new(side * (hallWidth / 2 - 4.2), 5, z)), Color3.fromRGB(255, 150, 40), {
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 150, 60)
			l.Range = 40
			l.Brightness = 2
			l.Parent = fire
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
	addNPCs(folder, floorOrigin)
	addPortals(folder, floorOrigin, 2)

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
	snowGround(folder, o, -30, 600, -200, 4200, ice, Enum.Material.Glacier)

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
	addNPCs(folder, peakOrigin)
	addPortals(folder, peakOrigin, 3)

	-- Canyon walls.
	for i = 0, 9 do
		for _, side in { -1, 1 } do
			local h = rng:NextNumber(110, 190)
			part(folder, Vector3.new(80, h, 220), CFrame.new(o + Vector3.new(side * rng:NextNumber(190, 230), h / 2 - 30, i * 210)) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0), deepIce, {
				Material = Enum.Material.Glacier,
			})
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
	part(folder, Vector3.new(160, 50, 120), CFrame.new(o + Vector3.new(0, -5, fortZ)), deepIce, { Material = Enum.Material.Glacier })
	for _, x in { -70, 70 } do
		part(folder, Vector3.new(24, 90, 24), CFrame.new(o + Vector3.new(x, 25, fortZ - 50)), Color3.fromRGB(200, 230, 255), { Material = Enum.Material.Ice })
		part(folder, Vector3.new(30, 6, 30), CFrame.new(o + Vector3.new(x, 73, fortZ - 50)), C.Snow, { Material = Enum.Material.Snow })
	end
	part(folder, Vector3.new(116, 40, 8), CFrame.new(o + Vector3.new(0, 40, fortZ - 56)), Color3.fromRGB(200, 230, 255), { Material = Enum.Material.Ice })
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

	-- Aurora ribbons high in the sky.
	for r = 0, 2 do
		local color = aurora[r + 1]
		for i = 0, 15 do
			local z = -200 + i * 140
			local x = math.sin(i * 0.6 + r) * 180 + (r - 1) * 140
			part(folder, Vector3.new(30, 160, 150), CFrame.new(o + Vector3.new(x, 520 + r * 40 + math.sin(i * 0.8) * 30, z)) * CFrame.Angles(0, math.rad(15 * math.sin(i + r)), 0), color, {
				Material = Enum.Material.Neon,
				Transparency = 0.72,
				CanCollide = false,
				Name = "Aurora",
			}).CastShadow = false
		end
	end

	for _, d in { 200, 500, 800 } do
		place(ModelFactory.DistanceArch(d .. "m", 120), CFrame.new(o + Vector3.new(0, -30, -24 + d)), folder)
	end
	scatterTrees(folder, o, -30, 120, 170, 0, 1400, 24, rng)
end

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
	return world
end

-- Present position on a belt at server time `t` (shared formula with the client).
function WorldBuilder.PresentPosition(belt: Belt, phase: number, t: number): Vector3
	local d = (t * belt.Speed + phase) % belt.Length
	return belt.Start + belt.Direction * d
end

return WorldBuilder
