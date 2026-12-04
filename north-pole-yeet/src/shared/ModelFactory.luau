--!strict
-- Procedural low-poly builders for every model in the game. Everything is made
-- from Parts so the place needs no uploaded meshes. Each builder returns a Model
-- centred on the origin with a PrimaryPart; callers position it with PivotTo.

local ModelFactory = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

local C = {
	Red = Color3.fromRGB(220, 38, 50),
	DarkRed = Color3.fromRGB(150, 20, 30),
	White = Color3.fromRGB(248, 250, 255),
	Snow = Color3.fromRGB(235, 244, 255),
	Gold = Color3.fromRGB(255, 196, 40),
	Green = Color3.fromRGB(40, 160, 70),
	DarkGreen = Color3.fromRGB(26, 102, 52),
	Brown = Color3.fromRGB(140, 84, 44),
	DarkBrown = Color3.fromRGB(80, 46, 26),
	Ginger = Color3.fromRGB(196, 120, 60),
	Skin = Color3.fromRGB(255, 205, 165),
	Black = Color3.fromRGB(30, 30, 36),
	Orange = Color3.fromRGB(255, 140, 30),
	Ice = Color3.fromRGB(150, 220, 255),
	Brick = Color3.fromRGB(160, 70, 50),
}
ModelFactory.Colors = C

local BULB_COLORS = {
	Color3.fromRGB(255, 60, 60),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(255, 210, 50),
	Color3.fromRGB(70, 150, 255),
	Color3.fromRGB(255, 110, 220),
}
ModelFactory.BulbColors = BULB_COLORS

type PartOpts = {
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	Reflectance: number?,
	CanCollide: boolean?,
	Name: string?,
}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, opts: PartOpts?): Part
	local o: PartOpts = opts or {}
	local p = Instance.new("Part")
	p.Shape = o.Shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.Material or SMOOTH
	p.Transparency = o.Transparency or 0
	p.Reflectance = o.Reflectance or 0
	p.Anchored = true
	p.CanCollide = if o.CanCollide == nil then true else o.CanCollide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Name = o.Name or "Part"
	p.Parent = parent
	return p
end
ModelFactory.Part = part

local function ball(parent: Instance, d: number, pos: Vector3, color: Color3, opts: PartOpts?): Part
	local o: PartOpts = table.clone(opts or {})
	o.Shape = Enum.PartType.Ball
	return part(parent, Vector3.new(d, d, d), CFrame.new(pos), color, o)
end

-- Vertical cylinder (Roblox cylinders run along X, so rotate onto Y).
local function vcyl(parent: Instance, height: number, d: number, cf: CFrame, color: Color3, opts: PartOpts?): Part
	local o: PartOpts = table.clone(opts or {})
	o.Shape = Enum.PartType.Cylinder
	return part(parent, Vector3.new(height, d, d), cf * CFrame.Angles(0, 0, math.rad(90)), color, o)
end

-- Ellipsoid via a SpecialMesh sphere on a block.
local function ellipsoid(parent: Instance, size: Vector3, cf: CFrame, color: Color3, opts: PartOpts?): Part
	local p = part(parent, size, cf, color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function finish(model: Model, primary: BasePart): Model
	model.PrimaryPart = primary
	-- Pivot at the build origin (not the primary part's own, possibly rotated, CFrame)
	-- so PivotTo/ScaleTo place every model upright with its base at the target.
	primary.PivotOffset = primary.CFrame:Inverse()
	return model
end

-- Candy-cane striped vertical post made of alternating cylinder slices.
local function stripedPost(parent: Instance, base: CFrame, height: number, d: number, opts: PartOpts?)
	local slices = math.max(2, math.floor(height / (d * 0.9)))
	local h = height / slices
	for i = 0, slices - 1 do
		local color = if i % 2 == 0 then C.Red else C.White
		vcyl(parent, h, d, base * CFrame.new(0, h * (i + 0.5), 0), color, opts)
	end
end
ModelFactory.StripedPost = stripedPost

-- Ring of segments centred at `cf`, lying in cf's XY plane (axis = cf.LookVector).
local function ring(parent: Instance, cf: CFrame, radius: number, thickness: number, segments: number, colorFn: (number) -> Color3, opts: PartOpts?)
	local segLen = 2 * math.pi * radius / segments * 1.08
	for i = 0, segments - 1 do
		local a = (i / segments) * math.pi * 2
		local pos = cf * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0)
		local segCf = pos * CFrame.Angles(0, 0, a + math.pi / 2)
		part(parent, Vector3.new(segLen, thickness, thickness), segCf, colorFn(i), opts)
	end
end
ModelFactory.Ring = ring

--------------------------------------------------------------------------------
-- Throwables. The PrimaryPart ("Root") is the physical collider; decoration is
-- welded, massless and non-colliding.
--------------------------------------------------------------------------------

local function rootPart(model: Model, size: Vector3, shape: Enum.PartType, visible: boolean, color: Color3?): Part
	local r = part(model, size, CFrame.new(), color or C.White, {
		Shape = shape,
		Transparency = if visible then 0 else 1,
		Name = "Root",
	})
	return r
end

local function decor(model: Model): Folder
	local f = Instance.new("Folder")
	f.Name = "Decor"
	f.Parent = model
	return f
end

local throwableBuilders: { [string]: () -> Model } = {}

throwableBuilders.Snowball = function()
	local m = newModel("Snowball")
	local root = rootPart(m, Vector3.new(3, 3, 3), Enum.PartType.Ball, true, C.Snow)
	root.Material = Enum.Material.Sand
	root.Reflectance = 0.05
	local d = decor(m)
	for i = 1, 6 do
		local a = i * 1.7
		ball(d, 0.35, Vector3.new(math.cos(a) * 1.35, math.sin(a * 1.3) * 1.0, math.sin(a) * 1.0), C.Ice, { Material = NEON, CanCollide = false })
	end
	return finish(m, root)
end

throwableBuilders.Present = function()
	local m = newModel("Present")
	local root = rootPart(m, Vector3.new(3, 3, 3), Enum.PartType.Block, true, C.Red)
	local d = decor(m)
	local opts = { CanCollide = false }
	part(d, Vector3.new(3.06, 3.06, 0.55), CFrame.new(), C.Gold, opts)
	part(d, Vector3.new(0.55, 3.06, 3.06), CFrame.new(), C.Gold, opts)
	part(d, Vector3.new(1.1, 0.7, 0.4), CFrame.new(-0.55, 1.8, 0) * CFrame.Angles(0, 0, math.rad(25)), C.Gold, opts)
	part(d, Vector3.new(1.1, 0.7, 0.4), CFrame.new(0.55, 1.8, 0) * CFrame.Angles(0, 0, math.rad(-25)), C.Gold, opts)
	ball(d, 0.6, Vector3.new(0, 1.75, 0), C.Gold, opts)
	return finish(m, root)
end

throwableBuilders.CandyCane = function()
	local m = newModel("CandyCane")
	local root = rootPart(m, Vector3.new(2.6, 6, 2.6), Enum.PartType.Block, false)
	local d = decor(m)
	local opts = { CanCollide = false }
	stripedPost(d, CFrame.new(0, -3, 0), 4.2, 0.9, opts)
	-- Hook: arc of slices bending over the top.
	local radius = 0.9
	local center = Vector3.new(radius, 1.2, 0)
	for i = 0, 6 do
		local a = math.pi - (i / 6) * math.pi
		local pos = center + Vector3.new(math.cos(a) * radius, math.sin(a) * radius, 0)
		local color = if i % 2 == 0 then C.White else C.Red
		part(d, Vector3.new(0.85, 0.85, 0.85), CFrame.new(pos) * CFrame.Angles(0, 0, a), color, opts)
	end
	return finish(m, root)
end

throwableBuilders.Bauble = function()
	local m = newModel("Bauble")
	local root = rootPart(m, Vector3.new(3.2, 3.2, 3.2), Enum.PartType.Ball, true, Color3.fromRGB(80, 170, 255))
	root.Material = Enum.Material.Glass
	root.Transparency = 0.25
	root.Reflectance = 0.2
	local d = decor(m)
	local opts = { CanCollide = false }
	ball(d, 2.0, Vector3.zero, Color3.fromRGB(170, 120, 255), { Material = NEON, CanCollide = false })
	vcyl(d, 0.6, 0.9, CFrame.new(0, 1.75, 0), C.Gold, { Material = Enum.Material.Metal, CanCollide = false })
	ring(d, CFrame.new(0, 2.3, 0) * CFrame.Angles(0, math.rad(90), 0), 0.35, 0.15, 8, function()
		return C.Gold
	end, opts)
	light(root, Color3.fromRGB(140, 200, 255), 14, 2)
	return finish(m, root)
end

throwableBuilders.Gingerbread = function()
	local m = newModel("Gingerbread")
	local root = rootPart(m, Vector3.new(3.4, 4.4, 1.2), Enum.PartType.Block, false)
	local d = decor(m)
	local opts = { CanCollide = false }
	part(d, Vector3.new(1.8, 1.8, 0.9), CFrame.new(0, 0.1, 0), C.Ginger, opts)
	vcyl(d, 0.9, 1.7, CFrame.new(0, 1.65, 0) * CFrame.Angles(math.rad(90), 0, 0), C.Ginger, opts)
	part(d, Vector3.new(1.0, 0.7, 0.85), CFrame.new(-1.3, 0.5, 0) * CFrame.Angles(0, 0, math.rad(20)), C.Ginger, opts)
	part(d, Vector3.new(1.0, 0.7, 0.85), CFrame.new(1.3, 0.5, 0) * CFrame.Angles(0, 0, math.rad(-20)), C.Ginger, opts)
	part(d, Vector3.new(0.75, 1.3, 0.85), CFrame.new(-0.5, -1.4, 0), C.Ginger, opts)
	part(d, Vector3.new(0.75, 1.3, 0.85), CFrame.new(0.5, -1.4, 0), C.Ginger, opts)
	-- Icing, buttons and face on the front (-Z) side.
	local front = -0.47
	part(d, Vector3.new(0.2, 0.7, 0.05), CFrame.new(-1.6, 0.6, front) * CFrame.Angles(0, 0, math.rad(20)), C.White, opts)
	part(d, Vector3.new(0.2, 0.7, 0.05), CFrame.new(1.6, 0.6, front) * CFrame.Angles(0, 0, math.rad(-20)), C.White, opts)
	for i, color in { C.Red, C.Green, C.Gold } do
		ball(d, 0.3, Vector3.new(0, 0.7 - i * 0.45, front), color, opts)
	end
	ball(d, 0.25, Vector3.new(-0.35, 1.85, front), C.Black, opts)
	ball(d, 0.25, Vector3.new(0.35, 1.85, front), C.Black, opts)
	part(d, Vector3.new(0.7, 0.12, 0.05), CFrame.new(0, 1.4, front), C.White, opts)
	return finish(m, root)
end

throwableBuilders.Sleigh = function()
	local m = newModel("Sleigh")
	local root = rootPart(m, Vector3.new(3, 2.6, 5), Enum.PartType.Block, false)
	local d = decor(m)
	local gold = { Material = Enum.Material.Foil, CanCollide = false }
	part(d, Vector3.new(2.6, 1.1, 4.0), CFrame.new(0, 0, 0), C.Gold, gold)
	part(d, Vector3.new(2.6, 1.4, 0.35), CFrame.new(0, 0.9, 1.85), C.Gold, gold)
	part(d, Vector3.new(2.2, 0.3, 2.6), CFrame.new(0, 0.6, 0.3), C.Red, { CanCollide = false })
	part(d, Vector3.new(2.6, 0.9, 0.35), CFrame.new(0, 0.6, -1.9) * CFrame.Angles(math.rad(-20), 0, 0), C.Gold, gold)
	for _, x in { -1.2, 1.2 } do
		part(d, Vector3.new(0.2, 0.2, 4.8), CFrame.new(x, -1.15, 0), C.Gold, gold)
		part(d, Vector3.new(0.2, 1.0, 0.2), CFrame.new(x, -0.7, 1.2), C.Gold, gold)
		part(d, Vector3.new(0.2, 1.0, 0.2), CFrame.new(x, -0.7, -1.2), C.Gold, gold)
		part(d, Vector3.new(0.2, 0.9, 0.2), CFrame.new(x, -0.75, -2.55) * CFrame.Angles(math.rad(-35), 0, 0), C.Gold, gold)
	end
	ball(d, 0.5, Vector3.new(0, 1.8, 1.85), C.Gold, { Material = NEON, CanCollide = false })
	light(root, C.Gold, 16, 2)
	return finish(m, root)
end

function ModelFactory.Throwable(id: string): Model
	local builder = throwableBuilders[id] or throwableBuilders.Snowball
	return builder()
end

-- Welds decoration to the root and makes it physical (for projectiles / held items).
function ModelFactory.MakePhysical(model: Model, massless: boolean?)
	local root = model.PrimaryPart :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			if d ~= root then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0 = root
				w.Part1 = d
				w.Parent = d
			elseif massless then
				d.Massless = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Pets (cube simulator style, ~2.2 studs). Anchored cosmetics animated client-side.
--------------------------------------------------------------------------------

local NC = { CanCollide = false }

local function petBody(m: Model, color: Color3, material: Enum.Material?, transparency: number?): Part
	local body = part(m, Vector3.new(2.2, 2.0, 2.2), CFrame.new(0, 0.3, 0), color, {
		Material = material,
		Transparency = transparency,
		CanCollide = false,
		Name = "Body",
	})
	for _, x in { -0.65, 0.65 } do
		for _, z in { -0.65, 0.65 } do
			part(m, Vector3.new(0.5, 0.5, 0.5), CFrame.new(x, -0.92, z), color, {
				Material = material,
				Transparency = transparency,
				CanCollide = false,
			})
		end
	end
	return body
end

local function petEyes(m: Model, y: number, color: Color3?)
	for _, x in { -0.45, 0.45 } do
		ball(m, 0.35, Vector3.new(x, y, -1.1), color or C.Black, NC)
		ball(m, 0.12, Vector3.new(x + 0.08, y + 0.08, -1.24), C.White, NC)
	end
end

local petBuilders: { [string]: () -> Model } = {}

petBuilders.Reindeer = function()
	local m = newModel("Reindeer")
	local body = petBody(m, C.Brown)
	petEyes(m, 0.6)
	part(m, Vector3.new(1.0, 0.7, 0.2), CFrame.new(0, 0.0, -1.1), Color3.fromRGB(200, 150, 100), NC)
	local nose = ball(m, 0.55, Vector3.new(0, 0.1, -1.28), Color3.fromRGB(255, 30, 30), { Material = NEON, CanCollide = false })
	light(nose, Color3.fromRGB(255, 40, 40), 8, 2)
	for _, x in { -0.6, 0.6 } do
		part(m, Vector3.new(0.2, 1.0, 0.2), CFrame.new(x, 1.8, 0), C.DarkBrown, NC)
		part(m, Vector3.new(0.7, 0.18, 0.18), CFrame.new(x, 1.95, 0), C.DarkBrown, NC)
		part(m, Vector3.new(0.5, 0.25, 0.15), CFrame.new(x * 1.9, 1.0, 0), C.Brown, NC)
	end
	return finish(m, body)
end

petBuilders.Puppy = function()
	local m = newModel("Puppy")
	local body = petBody(m, C.Ginger)
	petEyes(m, 0.6)
	ball(m, 0.4, Vector3.new(0, 0.15, -1.15), C.DarkBrown, NC)
	for _, x in { -1.2, 1.2 } do
		part(m, Vector3.new(0.3, 1.0, 0.8), CFrame.new(x, 0.9, -0.2) * CFrame.Angles(0, 0, math.rad(x > 0 and -15 or 15)), Color3.fromRGB(170, 100, 50), NC)
	end
	-- Icing zig-zag across the top and the front.
	for i = 0, 4 do
		local x = -0.8 + i * 0.4
		part(m, Vector3.new(0.45, 0.08, 0.12), CFrame.new(x, 1.32, -0.6 + (i % 2) * 0.15) * CFrame.Angles(0, math.rad(i % 2 == 0 and 30 or -30), 0), C.White, NC)
	end
	for i, color in { C.Red, C.Green, C.Gold } do
		ball(m, 0.18, Vector3.new(-0.3 + (i - 1) * 0.3, -0.4, -1.12), color, NC)
	end
	return finish(m, body)
end

petBuilders.Penguin = function()
	local m = newModel("Penguin")
	local body = petBody(m, C.Black)
	part(m, Vector3.new(1.6, 1.5, 0.1), CFrame.new(0, 0.2, -1.1), C.White, NC)
	petEyes(m, 0.7)
	part(m, Vector3.new(0.5, 0.25, 0.45), CFrame.new(0, 0.35, -1.3), C.Orange, NC)
	for _, x in { -0.65, 0.65 } do
		part(m, Vector3.new(0.55, 0.15, 0.8), CFrame.new(x, -1.15, -0.2), C.Orange, NC)
	end
	-- Santa hat built from tapering slices with a pom-pom.
	vcyl(m, 0.35, 2.4, CFrame.new(0, 1.45, 0), C.White, NC)
	for i = 0, 4 do
		vcyl(m, 0.35, 2.0 - i * 0.38, CFrame.new(0.1 * i, 1.75 + i * 0.3, 0), C.Red, NC)
	end
	ball(m, 0.55, Vector3.new(0.6, 3.25, 0), C.White, NC)
	-- Scarf stripes.
	for i = 0, 5 do
		local color = if i % 2 == 0 then C.Red else C.Green
		part(m, Vector3.new(0.38, 0.35, 2.35), CFrame.new(-0.95 + i * 0.38, -0.15, 0), color, NC)
	end
	return finish(m, body)
end

petBuilders.IceDragon = function()
	local m = newModel("IceDragon")
	local body = petBody(m, C.Ice, Enum.Material.Glass, 0.15)
	petEyes(m, 0.65, Color3.fromRGB(30, 80, 180))
	part(m, Vector3.new(1.0, 0.6, 0.4), CFrame.new(0, 0.05, -1.2), Color3.fromRGB(170, 230, 255), NC)
	for _, x in { -0.6, 0.6 } do
		stripedPost(m, CFrame.new(x, 1.3, 0.1), 1.0, 0.35, NC)
	end
	for i = 0, 2 do
		part(m, Vector3.new(0.3, 0.5, 0.3), CFrame.new(0, 1.4 - i * 0.2, 0.6 + i * 0.45) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(190, 240, 255), {
			Material = Enum.Material.Ice,
			CanCollide = false,
		})
	end
	for _, side in { -1, 1 } do
		part(m, Vector3.new(1.6, 0.12, 1.0), CFrame.new(side * 1.7, 0.8, 0.3) * CFrame.Angles(0, 0, math.rad(side * 25)), Color3.fromRGB(120, 200, 255), {
			Material = Enum.Material.Glass,
			Transparency = 0.3,
			CanCollide = false,
		})
	end
	part(m, Vector3.new(0.5, 0.5, 1.4), CFrame.new(0, -0.4, 1.6) * CFrame.Angles(math.rad(-20), 0, 0), C.Ice, {
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = false,
	})
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = Color3.fromRGB(180, 240, 255)
	sparkle.Parent = body
	light(body, Color3.fromRGB(120, 210, 255), 8, 1.5)
	return finish(m, body)
end

function ModelFactory.Pet(id: string): Model
	local builder = petBuilders[id] or petBuilders.Reindeer
	return builder()
end

--------------------------------------------------------------------------------
-- Holiday Egg (hatch animation + shop icon).
--------------------------------------------------------------------------------

function ModelFactory.Egg(): Model
	local m = newModel("HolidayEgg")
	local shell = ellipsoid(m, Vector3.new(3, 4, 3), CFrame.new(), C.Red, { Name = "Shell", CanCollide = false })
	local function band(y: number, color: Color3, h: number)
		local r = 1.5 * math.sqrt(math.max(0, 1 - (y / 2) ^ 2))
		vcyl(m, h, r * 2 + 0.06, CFrame.new(0, y, 0), color, NC)
	end
	band(0, C.Green, 0.5)
	band(0.32, C.Gold, 0.12)
	band(-0.32, C.Gold, 0.12)
	band(1.1, C.White, 0.18)
	band(-1.1, C.White, 0.18)
	-- Tiny trees around the green band.
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local pos = Vector3.new(math.cos(a) * 1.55, 0.65, math.sin(a) * 1.55)
		part(m, Vector3.new(0.3, 0.35, 0.08), CFrame.lookAt(pos, Vector3.new(0, 0.65, 0)), C.DarkGreen, NC)
	end
	return finish(m, shell)
end

--------------------------------------------------------------------------------
-- NPCs and targets.
--------------------------------------------------------------------------------

local function blockyCharacter(m: Model, shirt: Color3, pants: Color3, scale: number): Part
	local s = scale
	local torso = part(m, Vector3.new(2, 2, 1) * s, CFrame.new(0, 3 * s, 0), shirt, { Name = "Torso" })
	part(m, Vector3.new(1, 2, 1) * s, CFrame.new(-0.5 * s, 1 * s, 0), pants)
	part(m, Vector3.new(1, 2, 1) * s, CFrame.new(0.5 * s, 1 * s, 0), pants)
	part(m, Vector3.new(1, 2, 1) * s, CFrame.new(-1.5 * s, 3 * s, 0), shirt)
	part(m, Vector3.new(1, 2, 1) * s, CFrame.new(1.5 * s, 3 * s, 0), shirt)
	part(m, Vector3.new(1.2, 1.2, 1.2) * s, CFrame.new(0, 4.6 * s, 0), C.Skin, { Name = "Head" })
	for _, x in { -0.25, 0.25 } do
		ball(m, 0.18 * s, Vector3.new(x * s, 4.75 * s, -0.6 * s), C.Black, NC)
	end
	return torso
end

function ModelFactory.SantaCoach(): Model
	local m = newModel("SantaCoach")
	local s = 1.6
	local torso = blockyCharacter(m, C.Red, C.Red, s)
	part(m, Vector3.new(2.05, 0.35, 1.05) * s, CFrame.new(0, 2.2 * s, 0), C.Black)
	part(m, Vector3.new(0.5, 0.3, 1.08) * s, CFrame.new(0, 2.2 * s, 0), C.Gold, { Material = NEON })
	part(m, Vector3.new(0.12, 2, 1.04) * s, CFrame.new(0, 3 * s, 0), C.White)
	part(m, Vector3.new(1.3, 0.9, 0.5) * s, CFrame.new(0, 4.2 * s, -0.5 * s), C.White, { Name = "Beard" })
	vcyl(m, 0.3 * s, 1.5 * s, CFrame.new(0, 5.3 * s, 0), C.White)
	for i = 0, 3 do
		vcyl(m, 0.3 * s, (1.25 - i * 0.28) * s, CFrame.new(0.08 * i * s, (5.55 + i * 0.25) * s, 0), C.Red)
	end
	ball(m, 0.45 * s, Vector3.new(0.4 * s, 6.6 * s, 0), C.White)
	part(m, Vector3.new(0.35, 0.25, 0.25) * s, CFrame.new(0.3 * s, 3.6 * s, -0.55 * s), C.Gold, { Material = Enum.Material.Metal, Name = "Whistle" })
	return finish(m, torso)
end

function ModelFactory.WorkshopElf(): Model
	local m = newModel("WorkshopElf")
	local s = 1.2
	local torso = blockyCharacter(m, C.Green, C.DarkRed, s)
	part(m, Vector3.new(2.05, 0.3, 1.05) * s, CFrame.new(0, 2.2 * s, 0), C.Gold)
	for i = 0, 4 do
		vcyl(m, 0.35 * s, (1.3 - i * 0.25) * s, CFrame.new(0, (5.3 + i * 0.32) * s, 0), C.Green)
	end
	ball(m, 0.35 * s, Vector3.new(0, 7.0 * s, 0), C.Gold, { Material = NEON })
	for _, x in { -0.75, 0.75 } do
		part(m, Vector3.new(0.5, 0.25, 0.2) * s, CFrame.new(x * s, 4.7 * s, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and 30 or -30)), C.Skin)
	end
	return finish(m, torso)
end

local function bullseyeDisc(parent: Instance, cf: CFrame, d: number, depth: number, rings: number)
	for i = 0, rings - 1 do
		local color = if i % 2 == 0 then C.Red else C.White
		local dd = d * (1 - i / rings)
		part(parent, Vector3.new(depth + i * 0.02, dd, dd), cf * CFrame.Angles(0, math.rad(90), 0), color, {
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
		})
	end
end
ModelFactory.BullseyeDisc = bullseyeDisc

function ModelFactory.Snowman(): Model
	local m = newModel("Snowman")
	local base = ball(m, 10, Vector3.new(0, 5, 0), C.Snow, { Material = Enum.Material.Sand, Name = "Base" })
	ball(m, 7.5, Vector3.new(0, 12.5, 0), C.Snow, { Material = Enum.Material.Sand })
	ball(m, 5.5, Vector3.new(0, 18.2, 0), C.Snow, { Material = Enum.Material.Sand })
	bullseyeDisc(m, CFrame.new(0, 12.5, -3.6), 5, 0.2, 4)
	for _, x in { -0.9, 0.9 } do
		ball(m, 0.7, Vector3.new(x, 19, -2.5), C.Black, NC)
		-- Grumpy brows.
		part(m, Vector3.new(1.0, 0.25, 0.2), CFrame.new(x, 19.7, -2.55) * CFrame.Angles(0, 0, math.rad(x > 0 and 20 or -20)), C.Black, NC)
	end
	part(m, Vector3.new(0.6, 0.6, 2.2), CFrame.new(0, 18.2, -3.4), C.Orange, NC)
	vcyl(m, 0.4, 6, CFrame.new(0, 20.8, 0), C.Black)
	vcyl(m, 3, 3.8, CFrame.new(0, 22.4, 0), C.Black)
	vcyl(m, 0.6, 3.9, CFrame.new(0, 21.3, 0), C.Red)
	for i = 0, 7 do
		local color = if i % 2 == 0 then C.Red else C.Green
		local a = i / 8 * math.pi * 2
		part(m, Vector3.new(1.8, 1, 0.6), CFrame.new(math.cos(a) * 2.7, 15.4, math.sin(a) * 2.7) * CFrame.Angles(0, -a + math.pi / 2, 0), color, NC)
	end
	for _, side in { -1, 1 } do
		part(m, Vector3.new(5, 0.5, 0.5), CFrame.new(side * 5.5, 13.5, 0) * CFrame.Angles(0, 0, math.rad(side * 25)), C.DarkBrown, NC)
	end
	return finish(m, base)
end

function ModelFactory.YetiBoss(): Model
	local m = newModel("YetiBoss")
	local fur = { Material = Enum.Material.Sand }
	local body = part(m, Vector3.new(22, 24, 16), CFrame.new(0, 16, 0), C.White, { Material = Enum.Material.Sand, Name = "Body" })
	part(m, Vector3.new(8, 12, 8), CFrame.new(-6, 2, 0), C.White, fur)
	part(m, Vector3.new(8, 12, 8), CFrame.new(6, 2, 0), C.White, fur)
	part(m, Vector3.new(16, 14, 1), CFrame.new(0, 17, -8.2), Color3.fromRGB(120, 180, 230), fur)
	local head = part(m, Vector3.new(16, 14, 14), CFrame.new(0, 34, 0), C.White, { Material = Enum.Material.Sand, Name = "Head" })
	part(m, Vector3.new(12, 9, 1), CFrame.new(0, 33, -7.2), Color3.fromRGB(110, 170, 225), fur)
	for _, x in { -3, 3 } do
		part(m, Vector3.new(2.5, 2.5, 0.5), CFrame.new(x, 35, -7.8), Color3.fromRGB(255, 240, 80), { Material = NEON })
		part(m, Vector3.new(4, 0.9, 0.6), CFrame.new(x, 37.4, -7.9) * CFrame.Angles(0, 0, math.rad(x > 0 and 18 or -18)), C.Black)
		part(m, Vector3.new(2.5, 6, 2.5), CFrame.new(x * 2.3, 42, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and -25 or 25)), Color3.fromRGB(220, 230, 240), { Material = Enum.Material.Ice })
	end
	part(m, Vector3.new(8, 1.5, 0.6), CFrame.new(0, 30, -7.8), C.Black)
	for _, x in { -2.5, 2.5 } do
		part(m, Vector3.new(1.2, 1.6, 0.4), CFrame.new(x, 29.6, -8.1), C.White)
	end
	for _, side in { -1, 1 } do
		part(m, Vector3.new(7, 22, 7), CFrame.new(side * 14.5, 17, 0) * CFrame.Angles(0, 0, math.rad(side * 12)), C.White, fur)
		part(m, Vector3.new(8, 5, 8), CFrame.new(side * 16.5, 5.5, 0), Color3.fromRGB(110, 170, 225), fur)
	end
	-- Glowing string of Christmas lights wrapped around the body.
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		local y = 10 + (i / 28) * 14
		local pos = Vector3.new(math.cos(a) * 11.4, y, math.sin(a) * 8.4)
		local bulb = ball(m, 1.1, pos, BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
		if i % 7 == 0 then
			light(bulb, bulb.Color, 16, 2)
		end
	end
	head:SetAttribute("IsHead", true)
	return finish(m, body)
end

--------------------------------------------------------------------------------
-- Environment props.
--------------------------------------------------------------------------------

function ModelFactory.PineTree(height: number): Model
	local m = newModel("PineTree")
	local h = height
	local trunk = vcyl(m, h * 0.18, h * 0.09, CFrame.new(0, h * 0.09, 0), C.DarkBrown, { Name = "Trunk" })
	local tiers = 4
	for i = 0, tiers - 1 do
		local t = i / tiers
		local d = h * (0.62 - t * 0.42)
		local y = h * (0.2 + t * 0.19)
		local th = h * 0.17
		vcyl(m, th, d, CFrame.new(0, y + th / 2, 0), if i % 2 == 0 then C.DarkGreen else C.Green, { CanCollide = i == 0 })
		vcyl(m, th * 0.2, d * 0.82, CFrame.new(0, y + th + th * 0.1, 0), C.Snow, NC)
		local bulbs = 6 - i
		for b = 0, bulbs - 1 do
			local a = (b / bulbs) * math.pi * 2 + i
			ball(m, h * 0.035, Vector3.new(math.cos(a) * d / 2, y + th * 0.4, math.sin(a) * d / 2), BULB_COLORS[((b + i) % #BULB_COLORS) + 1], {
				Material = NEON,
				CanCollide = false,
			})
		end
	end
	local star = part(m, Vector3.new(h * 0.07, h * 0.07, h * 0.07), CFrame.new(0, h * 1.0, 0) * CFrame.Angles(0, 0, math.rad(45)), C.Gold, { Material = NEON, CanCollide = false })
	light(star, C.Gold, h * 0.6, 1)
	return finish(m, trunk)
end

function ModelFactory.Gift(size: number, color: Color3, ribbon: Color3): Model
	local m = newModel("Gift")
	local box = part(m, Vector3.new(size, size, size), CFrame.new(0, size / 2, 0), color, { Name = "Box" })
	part(m, Vector3.new(size * 1.02, size * 1.02, size * 0.2), CFrame.new(0, size / 2, 0), ribbon, NC)
	part(m, Vector3.new(size * 0.2, size * 1.02, size * 1.02), CFrame.new(0, size / 2, 0), ribbon, NC)
	ball(m, size * 0.3, Vector3.new(0, size * 1.05, 0), ribbon, NC)
	return finish(m, box)
end

function ModelFactory.CandyFence(length: number): Model
	local m = newModel("CandyFence")
	local posts = math.max(2, math.floor(length / 6) + 1)
	local first: Part? = nil
	for i = 0, posts - 1 do
		local x = -length / 2 + (i / (posts - 1)) * length
		stripedPost(m, CFrame.new(x, 0, 0), 4.5, 0.8)
		local cap = ball(m, 0.9, Vector3.new(x, 4.6, 0), C.Red)
		if not first then
			first = cap
		end
	end
	part(m, Vector3.new(length, 0.5, 0.4), CFrame.new(0, 3.2, 0), C.Brown)
	part(m, Vector3.new(length, 0.5, 0.4), CFrame.new(0, 1.6, 0), C.Brown)
	return finish(m, first :: Part)
end

function ModelFactory.Chimney(): Model
	local m = newModel("Chimney")
	local w, h, wall = 14, 18, 2.5
	local opts = { Material = Enum.Material.Brick }
	local base = part(m, Vector3.new(w, h, wall), CFrame.new(0, h / 2, -w / 2 + wall / 2), C.Brick, { Material = Enum.Material.Brick, Name = "Base" })
	part(m, Vector3.new(w, h, wall), CFrame.new(0, h / 2, w / 2 - wall / 2), C.Brick, opts)
	part(m, Vector3.new(wall, h, w - wall * 2), CFrame.new(-w / 2 + wall / 2, h / 2, 0), C.Brick, opts)
	part(m, Vector3.new(wall, h, w - wall * 2), CFrame.new(w / 2 - wall / 2, h / 2, 0), C.Brick, opts)
	part(m, Vector3.new(w - wall * 2, 1, w - wall * 2), CFrame.new(0, 0.5, 0), C.DarkBrown)
	-- Snow cap and neon green scoring rim.
	local capOpts = { Material = Enum.Material.Sand }
	for _, side in { -1, 1 } do
		part(m, Vector3.new(w + 1.5, 1.4, wall + 0.8), CFrame.new(0, h + 0.7, side * (w / 2 - wall / 2)), C.Snow, capOpts)
		part(m, Vector3.new(wall + 0.8, 1.4, w - wall * 2), CFrame.new(side * (w / 2 - wall / 2), h + 0.7, 0), C.Snow, capOpts)
	end
	local inner = w - wall * 2
	ring(m, CFrame.new(0, h + 1.5, 0) * CFrame.Angles(math.rad(90), 0, 0), inner / 2, 0.6, 16, function()
		return Color3.fromRGB(60, 255, 110)
	end, { Material = NEON, CanCollide = false })
	local sensor = part(m, Vector3.new(inner - 0.5, h - 2, inner - 0.5), CFrame.new(0, h / 2 + 1, 0), Color3.fromRGB(60, 255, 110), {
		Transparency = 1,
		CanCollide = false,
		Name = "Sensor",
	})
	sensor:SetAttribute("TargetKind", "Chimney")
	local glow = part(m, Vector3.new(inner - 0.6, 0.2, inner - 0.6), CFrame.new(0, h - 3, 0), Color3.fromRGB(60, 255, 110), {
		Material = NEON,
		Transparency = 0.6,
		CanCollide = false,
	})
	light(glow, Color3.fromRGB(60, 255, 110), 20, 2)
	return finish(m, base)
end

function ModelFactory.Cottage(width: number, depth: number, wallColor: Color3, roofTrim: Color3): Model
	local m = newModel("Cottage")
	local hgt = width * 0.6
	local walls = part(m, Vector3.new(width, hgt, depth), CFrame.new(0, hgt / 2, 0), wallColor, { Name = "Walls" })
	local roofAngle = math.rad(32)
	local slab = (width / 2) / math.cos(roofAngle) + 1.5
	for _, side in { -1, 1 } do
		local cf = CFrame.new(side * width / 4, hgt + math.tan(roofAngle) * width / 4, 0) * CFrame.Angles(0, 0, -side * roofAngle)
		part(m, Vector3.new(slab, 1.2, depth + 2), cf, C.Snow, { Material = Enum.Material.Sand })
		part(m, Vector3.new(slab, 0.4, 0.5), cf * CFrame.new(0, -0.7, -(depth + 2) / 2), roofTrim, NC)
	end
	-- Gable fill (front and back) as stacked blocks.
	local steps = 5
	for i = 0, steps - 1 do
		local t = (i + 0.5) / steps
		local y = hgt + t * math.tan(roofAngle) * width / 2
		local wdt = width * (1 - t)
		part(m, Vector3.new(wdt, math.tan(roofAngle) * width / 2 / steps, depth - 0.2), CFrame.new(0, y, 0), wallColor, NC)
	end
	local front = -depth / 2 - 0.05
	part(m, Vector3.new(width * 0.22, hgt * 0.5, 0.3), CFrame.new(0, hgt * 0.25, front), C.DarkBrown, NC)
	for _, x in { -width * 0.3, width * 0.3 } do
		local win = part(m, Vector3.new(width * 0.18, width * 0.18, 0.3), CFrame.new(x, hgt * 0.55, front), Color3.fromRGB(255, 220, 120), {
			Material = NEON,
			CanCollide = false,
		})
		if x > 0 then
			light(win, Color3.fromRGB(255, 200, 120), 14, 1)
		end
	end
	stripedPost(m, CFrame.new(-width / 2 - 0.3, 0, front - 0.2), hgt, 0.7, NC)
	stripedPost(m, CFrame.new(width / 2 + 0.3, 0, front - 0.2), hgt, 0.7, NC)
	for i = 0, 9 do
		local x = -width / 2 + (i + 0.5) * width / 10
		ball(m, 0.6, Vector3.new(x, hgt + 0.2, front - 0.3), BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
	end
	part(m, Vector3.new(2.4, 5, 2.4), CFrame.new(width * 0.25, hgt + width * 0.32, depth * 0.15), C.Brick, { Material = Enum.Material.Brick })
	return finish(m, walls)
end

function ModelFactory.DistanceArch(label: string, span: number): Model
	local m = newModel("Arch_" .. label)
	local height = 22
	stripedPost(m, CFrame.new(-span / 2, 0, 0), height, 2.2, NC)
	stripedPost(m, CFrame.new(span / 2, 0, 0), height, 2.2, NC)
	local beam = part(m, Vector3.new(span + 2, 2, 2), CFrame.new(0, height, 0), C.White, { Name = "Beam", CanCollide = false })
	for i = 0, 15 do
		local x = -span / 2 + (i / 15) * span
		ball(m, 0.9, Vector3.new(x, height - 1.3, -1.1), BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
	end
	local sign = part(m, Vector3.new(18, 7, 1), CFrame.new(0, height + 4.5, 0), C.Red, { Name = "Sign", CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.Text = label
	text.TextScaled = true
	text.TextColor3 = C.White
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 6
	stroke.Color = C.DarkRed
	stroke.Parent = text
	light(beam, Color3.fromRGB(255, 230, 180), 30, 1)
	return finish(m, beam)
end

function ModelFactory.LaunchPad(radius: number): Model
	local m = newModel("LaunchPad")
	local pad = vcyl(m, 1, radius * 2, CFrame.new(0, 0.5, 0), C.Red, { Name = "Pad" })
	vcyl(m, 1.1, radius * 1.4, CFrame.new(0, 0.55, 0), C.DarkGreen, NC)
	ring(m, CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(90), 0, 0), radius - 0.4, 0.5, 24, function(i)
		return if i % 2 == 0 then C.Gold else C.White
	end, { Material = NEON, CanCollide = false })
	local top = part(m, Vector3.new(radius * 1.3, 0.1, radius * 1.3), CFrame.new(0, 1.12, 0), C.White, { Transparency = 1, CanCollide = false, Name = "Label" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = top
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 0.5)
	text.Position = UDim2.fromScale(0, 0.25)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.Text = "THROW"
	text.TextScaled = true
	text.TextColor3 = C.Gold
	text.Rotation = 180
	text.Parent = gui
	light(pad, Color3.fromRGB(255, 220, 120), 18, 1.5)
	return finish(m, pad)
end

-- Aerial scoring ring. Axis = model LookVector; projectile flies through it.
function ModelFactory.TargetRing(radius: number, mult: number, palette: { Color3 }?): Model
	local m = newModel("TargetRing")
	local colors = palette or { C.Red, C.White }
	local center = part(m, Vector3.new(1, 1, 1), CFrame.new(), C.White, { Transparency = 1, CanCollide = false, Name = "Center" })
	center.CanQuery = false
	ring(m, CFrame.new(), radius, 1.6, 28, function(i)
		return colors[(i % #colors) + 1]
	end, { Material = NEON, CanCollide = false })
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local pos = Vector3.new(math.cos(a) * (radius + 1.4), math.sin(a) * (radius + 1.4), 0)
		part(m, Vector3.new(2, 0.9, 0.3), CFrame.new(pos) * CFrame.Angles(0, 0, a + 0.6), C.Green, NC)
		ball(m, 0.8, pos, C.Red, NC)
	end
	local label = part(m, Vector3.new(6, 3, 0.3), CFrame.new(0, radius + 4, 0), C.Gold, { Transparency = 1, CanCollide = false, Name = "Label" })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(8, 4)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.MaxDistance = 600
	bb.Parent = label
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "x" .. tostring(mult)
	text.TextColor3 = C.Gold
	text.Parent = bb
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = C.DarkRed
	stroke.Parent = text
	light(center, colors[1], radius * 2, 1)
	center:SetAttribute("RingRadius", radius)
	center:SetAttribute("RingMult", mult)
	return finish(m, center)
end

function ModelFactory.Conveyor(length: number, width: number): Model
	local m = newModel("Conveyor")
	local belt = part(m, Vector3.new(width, 1, length), CFrame.new(0, 3, 0), Color3.fromRGB(60, 60, 70), { Name = "Belt" })
	for i = 0, math.floor(length / 4) do
		part(m, Vector3.new(width - 0.4, 0.1, 0.4), CFrame.new(0, 3.55, -length / 2 + i * 4), Color3.fromRGB(90, 90, 100), NC)
	end
	for _, x in { -width / 2 - 0.5, width / 2 + 0.5 } do
		part(m, Vector3.new(1, 2, length), CFrame.new(x, 3.5, 0), C.Gold)
		for i = 0, math.floor(length / 10) do
			part(m, Vector3.new(1, 2.5, 1), CFrame.new(x, 1.25, -length / 2 + i * 10), C.Brown)
		end
	end
	return finish(m, belt)
end

function ModelFactory.Gear(radius: number, thickness: number, color: Color3): Model
	local m = newModel("Gear")
	local hub = part(m, Vector3.new(thickness, radius * 1.7, radius * 1.7), CFrame.new(), color, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.WoodPlanks,
		Name = "Hub",
		CanCollide = false,
	})
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		part(m, Vector3.new(thickness, radius * 0.35, radius * 0.35), CFrame.new(0, math.cos(a) * radius, math.sin(a) * radius) * CFrame.Angles(a, 0, 0), color, {
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
	end
	part(m, Vector3.new(thickness + 0.4, radius * 0.4, radius * 0.4), CFrame.new(), C.Gold, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	return finish(m, hub)
end

function ModelFactory.PeppermintTorch(): Model
	local m = newModel("PeppermintTorch")
	local base = vcyl(m, 1, 3, CFrame.new(0, 0.5, 0), C.White, { Name = "Base" })
	stripedPost(m, CFrame.new(0, 1, 0), 9, 1.2)
	local flame = ball(m, 2.2, Vector3.new(0, 11, 0), Color3.fromRGB(120, 255, 230), { Material = NEON, CanCollide = false })
	light(flame, Color3.fromRGB(120, 255, 230), 28, 2)
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(120, 255, 230)
	fire.SecondaryColor = Color3.fromRGB(255, 255, 255)
	fire.Size = 4
	fire.Heat = 6
	fire.Parent = flame
	return finish(m, base)
end

function ModelFactory.Portal(label: string, color: Color3): Model
	local m = newModel("Portal_" .. label)
	stripedPost(m, CFrame.new(-6, 0, 0), 14, 1.6)
	stripedPost(m, CFrame.new(6, 0, 0), 14, 1.6)
	local field = part(m, Vector3.new(10.5, 13, 0.4), CFrame.new(0, 7, 0), color, {
		Material = NEON,
		Transparency = 0.45,
		CanCollide = false,
		Name = "Field",
	})
	part(m, Vector3.new(14, 1.6, 1.6), CFrame.new(0, 14.4, 0), C.Gold, { Material = NEON })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 50)
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.LightInfluence = 0
	bb.Parent = field
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = label
	text.TextColor3 = C.White
	text.Parent = bb
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = C.DarkGreen
	stroke.Parent = text
	return finish(m, field)
end

return ModelFactory
