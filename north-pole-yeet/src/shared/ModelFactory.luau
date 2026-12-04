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

-- World-space text on one face of a part. Scales with distance, unlike BillboardGuis.
local function surfaceText(target: BasePart, face: Enum.NormalId, text: string, color: Color3, strokeColor: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.Position = UDim2.fromScale(0.04, 0.08)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = strokeColor
	stroke.Parent = label
	return label
end
ModelFactory.SurfaceText = surfaceText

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
	-- Size segments on the outer edge so neighbours overlap without gaps.
	local segLen = 2 * math.pi * (radius + thickness / 2) / segments * 1.04
	for i = 0, segments - 1 do
		local a = (i / segments) * math.pi * 2
		local pos = cf * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0)
		local segCf = pos * CFrame.Angles(0, 0, a + math.pi / 2)
		part(parent, Vector3.new(segLen, thickness, thickness), segCf, colorFn(i), opts)
	end
end
ModelFactory.Ring = ring

-- Smooth tube through `points`: cylinder segments with ball joints.
local function tube(parent: Instance, points: { Vector3 }, d: number, colorFn: (number) -> Color3, opts: PartOpts?)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		if len > 1e-3 then
			local o: PartOpts = table.clone(opts or {})
			o.Shape = Enum.PartType.Cylinder
			local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
			part(parent, Vector3.new(len, d, d), cf, colorFn(i), o)
		end
		if i > 1 then
			ball(parent, d, a, colorFn(i), opts)
		end
	end
end
ModelFactory.Tube = tube

-- Points along a circular arc in the XY plane.
local function arc(center: Vector3, radius: number, from: number, to: number, steps: number): { Vector3 }
	local pts = {}
	for i = 0, steps do
		local a = from + (to - from) * (i / steps)
		table.insert(pts, center + Vector3.new(math.cos(a) * radius, math.sin(a) * radius, 0))
	end
	return pts
end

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
	local d = decor(m)
	local opts = { Material = Enum.Material.Sand, CanCollide = false }
	-- Packed lumps break up the perfect sphere.
	local lumps = {
		Vector3.new(0.9, 0.7, -0.6), Vector3.new(-0.8, 0.9, -0.4), Vector3.new(0.2, -0.9, -0.9),
		Vector3.new(-1.0, -0.4, 0.5), Vector3.new(0.6, 0.2, 1.0), Vector3.new(-0.1, 1.1, 0.6),
	}
	for i, dir in lumps do
		ball(d, 0.9 + (i % 3) * 0.12, dir.Unit * 1.12, if i % 2 == 0 then C.Snow else C.White, opts)
	end
	for i = 1, 5 do
		local a = i * 1.7
		local dir = Vector3.new(math.cos(a), math.sin(a * 1.3) * 0.8, math.sin(a)).Unit
		ball(d, 0.25, dir * 1.55, C.Ice, { Material = NEON, CanCollide = false })
	end
	return finish(m, root)
end

throwableBuilders.Present = function()
	local m = newModel("Present")
	local root = rootPart(m, Vector3.new(3, 3, 3), Enum.PartType.Block, true, C.Red)
	local d = decor(m)
	local opts = { CanCollide = false }
	part(d, Vector3.new(3.2, 0.5, 3.2), CFrame.new(0, 1.3, 0), C.DarkRed, opts) -- lid
	part(d, Vector3.new(3.24, 3.24, 0.55), CFrame.new(), C.Gold, opts)
	part(d, Vector3.new(0.55, 3.24, 3.24), CFrame.new(), C.Gold, opts)
	-- Bow: two looped tubes and two tails.
	for _, side in { -1, 1 } do
		tube(d, arc(Vector3.new(side * 0.6, 1.95, 0), 0.45, side > 0 and math.pi or 0, side > 0 and -0.3 or math.pi + 0.3, 6), 0.32, function()
			return C.Gold
		end, opts)
		part(d, Vector3.new(0.35, 0.9, 0.12), CFrame.new(side * 0.35, 1.25, -1.66) * CFrame.Angles(0, 0, math.rad(side * 20)), C.Gold, opts)
	end
	ball(d, 0.6, Vector3.new(0, 1.75, 0), C.Gold, opts)
	return finish(m, root)
end

throwableBuilders.CandyCane = function()
	local m = newModel("CandyCane")
	local root = rootPart(m, Vector3.new(2.6, 6, 2.6), Enum.PartType.Block, false)
	local d = decor(m)
	local pts = {}
	for i = 0, 7 do
		table.insert(pts, Vector3.new(-0.4, -2.6 + i * 0.55, 0))
	end
	for _, p in arc(Vector3.new(0.45, 1.25, 0), 0.85, math.pi, 0, 7) do
		table.insert(pts, p)
	end
	table.insert(pts, Vector3.new(1.3, 0.75, 0))
	tube(d, pts, 0.85, function(i)
		return if i % 2 == 0 then C.Red else C.White
	end, { CanCollide = false })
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
	local ginger = Color3.fromRGB(190, 112, 52)
	part(d, Vector3.new(1.9, 1.9, 0.9), CFrame.new(0, 0.1, 0), ginger, opts)
	vcyl(d, 0.9, 1.8, CFrame.new(0, 1.7, 0) * CFrame.Angles(math.rad(90), 0, 0), ginger, opts)
	-- Rounded limbs: tubes from the shoulders/hips.
	local function limb(a: Vector3, b: Vector3)
		tube(d, { a, b }, 0.85, function()
			return ginger
		end, opts)
		ball(d, 0.85, b, ginger, opts)
	end
	limb(Vector3.new(-0.8, 0.7, 0), Vector3.new(-1.55, 0.35, 0))
	limb(Vector3.new(0.8, 0.7, 0), Vector3.new(1.55, 0.35, 0))
	limb(Vector3.new(-0.5, -0.6, 0), Vector3.new(-0.7, -1.75, 0))
	limb(Vector3.new(0.5, -0.6, 0), Vector3.new(0.7, -1.75, 0))
	-- White icing: cuffs, head scallop, smile; candy buttons.
	local front = -0.47
	for _, x in { -1.35, 1.35 } do
		part(d, Vector3.new(0.12, 0.75, 0.9), CFrame.new(x, 0.42, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and 28 or -28)), C.White, opts)
	end
	for _, x in { -0.65, 0.65 } do
		part(d, Vector3.new(0.75, 0.12, 0.9), CFrame.new(x, -1.5, 0), C.White, opts)
	end
	for i = 0, 8 do
		local a = math.pi * 0.15 + i / 8 * math.pi * 0.7
		ball(d, 0.16, Vector3.new(math.cos(a) * 0.78, 1.7 + math.sin(a) * 0.78, front - 0.02), C.White, opts)
	end
	for i, color in { C.Red, C.Green, C.Gold } do
		ball(d, 0.32, Vector3.new(0, 0.75 - i * 0.45, front), color, opts)
	end
	ball(d, 0.26, Vector3.new(-0.3, 1.85, front), C.Black, opts)
	ball(d, 0.26, Vector3.new(0.3, 1.85, front), C.Black, opts)
	ball(d, 0.22, Vector3.new(-0.55, 1.5, front), Color3.fromRGB(255, 130, 150), opts)
	ball(d, 0.22, Vector3.new(0.55, 1.5, front), Color3.fromRGB(255, 130, 150), opts)
	for _, p in arc(Vector3.new(0, 1.6, front - 0.02), 0.3, math.rad(205), math.rad(335), 4) do
		ball(d, 0.11, p, C.White, opts)
	end
	return finish(m, root)
end

throwableBuilders.Sleigh = function()
	local m = newModel("Sleigh")
	local root = rootPart(m, Vector3.new(3, 2.6, 5), Enum.PartType.Block, false)
	local d = decor(m)
	local gold = { Reflectance = 0.25, CanCollide = false }
	local GOLD = Color3.fromRGB(255, 190, 45)
	local DEEP = Color3.fromRGB(210, 140, 20)
	local NC = { CanCollide = false }
	part(d, Vector3.new(2.6, 0.9, 3.8), CFrame.new(0, -0.1, 0.1), GOLD, gold)
	part(d, Vector3.new(2.7, 0.2, 3.9), CFrame.new(0, 0.38, 0.1), DEEP, gold)
	part(d, Vector3.new(2.6, 1.6, 0.4), CFrame.new(0, 0.95, 1.85), GOLD, gold)
	part(d, Vector3.new(2.7, 0.22, 0.5), CFrame.new(0, 1.78, 1.85), DEEP, gold)
	-- Curled front.
	for _, x in { -1.1, 1.1 } do
		-- Arc in the YZ plane so the curl rolls forward over the nose.
		local curl = {}
		for _, p in arc(Vector3.zero, 0.55, math.rad(-90), math.rad(160), 6) do
			table.insert(curl, Vector3.new(x, 0.55 + p.Y, -1.75 - p.X))
		end
		tube(d, curl, 0.32, function()
			return GOLD
		end, gold)
	end
	part(d, Vector3.new(2.0, 0.5, 0.25), CFrame.new(0, 0.6, -1.95), GOLD, gold)
	-- Red velvet seat and a little gift pile.
	part(d, Vector3.new(2.2, 0.35, 1.6), CFrame.new(0, 0.55, 0.9), C.Red, NC)
	part(d, Vector3.new(2.2, 1.0, 0.3), CFrame.new(0, 1.0, 1.6), C.Red, NC)
	part(d, Vector3.new(0.9, 0.9, 0.9), CFrame.new(-0.4, 0.9, -0.6) * CFrame.Angles(0, 0.4, 0), C.Green, NC)
	part(d, Vector3.new(0.95, 0.2, 0.95), CFrame.new(-0.4, 0.9, -0.6) * CFrame.Angles(0, 0.4, 0), C.Red, NC)
	part(d, Vector3.new(0.7, 0.7, 0.7), CFrame.new(0.5, 0.8, -0.4) * CFrame.Angles(0, -0.3, 0), Color3.fromRGB(60, 110, 230), NC)
	-- Runners with an upturned curl.
	for _, x in { -1.15, 1.15 } do
		local pts = { Vector3.new(x, -1.15, 2.1), Vector3.new(x, -1.15, -1.6) }
		for _, p in arc(Vector3.new(x, -0.65, -1.6), 0.5, math.rad(-90), math.rad(-200), 5) do
			table.insert(pts, Vector3.new(x, p.Y, -1.6 + (p.X - x)))
		end
		tube(d, pts, 0.24, function()
			return DEEP
		end, gold)
		for _, z in { -1.0, 0.4, 1.6 } do
			part(d, Vector3.new(0.18, 0.75, 0.18), CFrame.new(x, -0.8, z), DEEP, gold)
		end
	end
	ball(d, 0.45, Vector3.new(-1.2, 1.85, 1.85), C.Gold, { Material = NEON, CanCollide = false })
	ball(d, 0.45, Vector3.new(1.2, 1.85, 1.85), C.Gold, { Material = NEON, CanCollide = false })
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
	petEyes(m, 0.65)
	part(m, Vector3.new(1.2, 0.8, 0.25), CFrame.new(0, 0.0, -1.1), Color3.fromRGB(205, 160, 110), NC)
	local nose = ball(m, 0.6, Vector3.new(0, 0.15, -1.32), Color3.fromRGB(255, 30, 30), { Material = NEON, CanCollide = false })
	light(nose, Color3.fromRGB(255, 40, 40), 8, 2)
	part(m, Vector3.new(1.6, 0.9, 0.08), CFrame.new(0, -0.15, 1.12), Color3.fromRGB(205, 160, 110), NC)
	for _, x in { -0.6, 0.6 } do
		local s = if x > 0 then 1 else -1
		local antler = Color3.fromRGB(90, 52, 28)
		tube(m, { Vector3.new(x, 1.25, 0), Vector3.new(x * 1.1, 1.9, 0), Vector3.new(x * 1.5, 2.4, 0.1) }, 0.22, function()
			return antler
		end, NC)
		tube(m, { Vector3.new(x * 1.1, 1.9, 0), Vector3.new(x * 0.8, 2.35, 0) }, 0.18, function()
			return antler
		end, NC)
		part(m, Vector3.new(0.55, 0.3, 0.18), CFrame.new(x * 1.95, 1.0, 0) * CFrame.Angles(0, 0, math.rad(s * -20)), C.Brown, NC)
		part(m, Vector3.new(0.35, 0.2, 0.2), CFrame.new(x * 1.9, 1.0, -0.06) * CFrame.Angles(0, 0, math.rad(s * -20)), Color3.fromRGB(230, 170, 150), NC)
	end
	for _, x in { -0.65, 0.65 } do
		for _, z in { -0.65, 0.65 } do
			part(m, Vector3.new(0.52, 0.18, 0.52), CFrame.new(x, -1.13, z), C.DarkBrown, NC)
		end
	end
	ball(m, 0.5, Vector3.new(0, 0.6, 1.2), C.White, NC)
	return finish(m, body)
end

petBuilders.Puppy = function()
	local m = newModel("Puppy")
	local body = petBody(m, C.Ginger)
	petEyes(m, 0.65)
	part(m, Vector3.new(0.9, 0.6, 0.3), CFrame.new(0, 0.1, -1.15), Color3.fromRGB(215, 150, 90), NC)
	ball(m, 0.42, Vector3.new(0, 0.3, -1.32), C.DarkBrown, NC)
	part(m, Vector3.new(0.3, 0.08, 0.05), CFrame.new(0, -0.05, -1.31), C.DarkBrown, NC)
	-- Floppy ears hanging down the sides.
	for _, side in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.3, 1.0, 0.6), CFrame.new(side * 1.18, 0.55, -0.45) * CFrame.Angles(0, 0, math.rad(side * 10)), Color3.fromRGB(165, 95, 45), NC)
	end
	-- White icing squiggles on top, front and sides.
	local function squiggle(from: Vector3, step: Vector3, n: number, up: Vector3)
		local pts = {}
		for i = 0, n do
			table.insert(pts, from + step * i + up * (if i % 2 == 0 then 1 else -1))
		end
		tube(m, pts, 0.13, function()
			return C.White
		end, NC)
	end
	squiggle(Vector3.new(-0.85, 1.32, -0.55), Vector3.new(0.34, 0, 0), 5, Vector3.new(0, 0, 0.12))
	squiggle(Vector3.new(-0.85, 1.32, 0.45), Vector3.new(0.34, 0, 0), 5, Vector3.new(0, 0, 0.12))
	squiggle(Vector3.new(-0.8, -0.55, -1.12), Vector3.new(0.32, 0, 0), 5, Vector3.new(0, 0.1, 0))
	for i, color in { C.Red, C.Green, C.Gold } do
		ball(m, 0.2, Vector3.new(-0.3 + (i - 1) * 0.3, -0.25, -1.13), color, NC)
	end
	tube(m, { Vector3.new(0, 0.6, 1.1), Vector3.new(0, 1.0, 1.4), Vector3.new(0, 1.3, 1.35) }, 0.28, function()
		return C.Ginger
	end, NC)
	return finish(m, body)
end

petBuilders.Penguin = function()
	local m = newModel("Penguin")
	local body = petBody(m, C.Black)
	part(m, Vector3.new(1.6, 1.6, 0.1), CFrame.new(0, 0.15, -1.1), C.White, NC)
	petEyes(m, 0.7)
	part(m, Vector3.new(0.55, 0.28, 0.5), CFrame.new(0, 0.38, -1.32), C.Orange, NC)
	for _, x in { -0.65, 0.65 } do
		part(m, Vector3.new(0.6, 0.15, 0.85), CFrame.new(x, -1.15, -0.25), C.Orange, NC)
		ball(m, 0.24, Vector3.new(x * 1.05, 0.4, -1.12), Color3.fromRGB(255, 150, 170), NC)
	end
	for _, side in { -1, 1 } do
		part(m, Vector3.new(0.25, 1.2, 0.8), CFrame.new(side * 1.2, 0.1, 0) * CFrame.Angles(0, 0, math.rad(side * 15)), C.Black, NC)
	end
	-- Santa hat: tapering slices that flop to the side, with a fluffy rim and pom-pom.
	vcyl(m, 0.45, 2.45, CFrame.new(0, 1.45, 0), C.White, { Material = Enum.Material.Sand, CanCollide = false })
	local hatPts = { Vector3.new(0, 1.7, 0), Vector3.new(0.15, 2.3, 0), Vector3.new(0.55, 2.8, 0), Vector3.new(1.05, 2.95, 0) }
	for i = 1, #hatPts - 1 do
		local a, b = hatPts[i], hatPts[i + 1]
		local d = 2.1 - i * 0.55
		tube(m, { a, b }, d, function()
			return C.Red
		end, NC)
		ball(m, d, b, C.Red, NC)
	end
	ball(m, 0.6, Vector3.new(1.3, 2.9, 0), C.White, { Material = Enum.Material.Sand, CanCollide = false })
	-- Striped scarf with a hanging tail.
	for i = 0, 5 do
		local color = if i % 2 == 0 then C.Red else C.Green
		part(m, Vector3.new(0.38, 0.38, 2.36), CFrame.new(-0.95 + i * 0.38, -0.2, 0), color, NC)
	end
	for i = 0, 2 do
		local color = if i % 2 == 0 then C.Green else C.Red
		part(m, Vector3.new(0.45, 0.35, 0.12), CFrame.new(0.6, -0.55 - i * 0.35, -1.2), color, NC)
	end
	return finish(m, body)
end

petBuilders.IceDragon = function()
	local m = newModel("IceDragon")
	local body = petBody(m, C.Ice, Enum.Material.Glass, 0.15)
	petEyes(m, 0.7, Color3.fromRGB(30, 80, 180))
	part(m, Vector3.new(1.1, 0.65, 0.45), CFrame.new(0, 0.05, -1.25), Color3.fromRGB(175, 232, 255), { Material = Enum.Material.Glass, CanCollide = false })
	for _, x in { -0.25, 0.25 } do
		ball(m, 0.14, Vector3.new(x, 0.2, -1.49), Color3.fromRGB(60, 120, 200), NC)
	end
	for _, x in { -0.55, 0.55 } do
		tube(m, { Vector3.new(x, 1.25, 0), Vector3.new(x * 1.15, 1.75, 0.15), Vector3.new(x * 1.35, 2.15, 0.45) }, 0.32, function(i)
			return if i % 2 == 0 then C.White else C.Red
		end, NC)
	end
	local spike = { Material = Enum.Material.Ice, CanCollide = false }
	for i = 0, 3 do
		part(m, Vector3.new(0.12, 0.5 - i * 0.06, 0.5 - i * 0.06), CFrame.new(0, 1.35 - i * 0.25, 0.4 + i * 0.4) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(200, 245, 255), spike)
	end
	-- Wings: three fanned membrane panels on each side.
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			part(m, Vector3.new(1.4 - k * 0.2, 0.08, 0.55), CFrame.new(side * (1.55 + k * 0.05), 0.95 - k * 0.2, 0.2 + k * 0.45) * CFrame.Angles(math.rad(k * -12), math.rad(side * k * 12), math.rad(side * (30 - k * 8))), Color3.fromRGB(130, 205, 255), {
				Material = Enum.Material.Glass,
				Transparency = 0.25,
				CanCollide = false,
			})
		end
	end
	tube(m, { Vector3.new(0, -0.3, 1.0), Vector3.new(0, -0.6, 1.6), Vector3.new(0.4, -0.75, 2.1), Vector3.new(0.9, -0.65, 2.3) }, 0.45, function()
		return C.Ice
	end, { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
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
	shell.Reflectance = 0.08
	local function band(y: number, color: Color3, h: number)
		local r = 1.5 * math.sqrt(math.max(0, 1 - (y / 2) ^ 2))
		vcyl(m, h, r * 2 + 0.06, CFrame.new(0, y, 0), color, NC)
	end
	band(0, C.Green, 0.55)
	band(0.34, C.Gold, 0.13)
	band(-0.34, C.Gold, 0.13)
	band(1.15, C.White, 0.2)
	band(-1.15, C.White, 0.2)
	-- White dots on the green band and gold studs on the red shell.
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		ball(m, 0.22, Vector3.new(math.cos(a) * 1.53, 0, math.sin(a) * 1.53), C.White, NC)
		local a2 = a + math.pi / 12
		local y = if i % 2 == 0 then 0.75 else -0.75
		local r = 1.5 * math.sqrt(1 - (y / 2) ^ 2)
		ball(m, 0.18, Vector3.new(math.cos(a2) * r, y, math.sin(a2) * r), C.Gold, { Material = NEON, CanCollide = false })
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
	-- Boots and mittens.
	for _, x in { -0.5, 0.5 } do
		part(m, Vector3.new(1.06, 0.6, 1.25) * s, CFrame.new(x * s, 0.3 * s, -0.1 * s), C.Black, NC)
	end
	for _, x in { -1.5, 1.5 } do
		part(m, Vector3.new(1.04, 0.5, 1.04) * s, CFrame.new(x * s, 2.15 * s, 0), C.White, NC)
	end
	part(m, Vector3.new(1.25, 1.25, 1.25) * s, CFrame.new(0, 4.62 * s, 0), C.Skin, { Name = "Head" })
	for _, x in { -0.27, 0.27 } do
		ball(m, 0.2 * s, Vector3.new(x * s, 4.78 * s, -0.62 * s), C.Black, NC)
		ball(m, 0.07 * s, Vector3.new((x + 0.05) * s, 4.83 * s, -0.71 * s), C.White, NC)
		ball(m, 0.22 * s, Vector3.new(x * 1.6 * s, 4.45 * s, -0.6 * s), Color3.fromRGB(255, 150, 150), NC)
	end
	ball(m, 0.24 * s, Vector3.new(0, 4.58 * s, -0.66 * s), Color3.fromRGB(255, 170, 140), NC)
	return torso
end

function ModelFactory.SantaCoach(): Model
	local m = newModel("SantaCoach")
	local s = 1.6
	local fur = { Material = Enum.Material.Sand, CanCollide = false }
	local torso = blockyCharacter(m, C.Red, C.Red, s)
	part(m, Vector3.new(2.06, 0.35, 1.06) * s, CFrame.new(0, 2.2 * s, 0), C.Black)
	part(m, Vector3.new(0.5, 0.32, 1.1) * s, CFrame.new(0, 2.2 * s, 0), C.Gold, { Material = NEON })
	part(m, Vector3.new(0.3, 2, 1.05) * s, CFrame.new(0, 3 * s, 0), C.White, fur)
	for _, x in { -1.5, 1.5 } do
		part(m, Vector3.new(1.08, 0.3, 1.08) * s, CFrame.new(x * s, 2.5 * s, 0), C.White, fur)
	end
	-- Fluffy beard and moustache.
	part(m, Vector3.new(1.3, 0.75, 0.45) * s, CFrame.new(0, 4.15 * s, -0.55 * s), C.White, { Material = Enum.Material.Sand, Name = "Beard" })
	ball(m, 0.9 * s, Vector3.new(0, 3.85 * s, -0.55 * s), C.White, fur)
	for _, x in { -0.3, 0.3 } do
		ball(m, 0.42 * s, Vector3.new(x * s, 4.4 * s, -0.68 * s), C.White, fur)
	end
	-- Hat with a floppy tip.
	vcyl(m, 0.35 * s, 1.45 * s, CFrame.new(0, 5.35 * s, 0), C.White, fur)
	local tip = { Vector3.new(0, 5.6, 0) * s, Vector3.new(0.1, 6.15, 0) * s, Vector3.new(0.5, 6.5, 0) * s }
	for i = 1, #tip - 1 do
		local d = (1.25 - i * 0.4) * s
		tube(m, { tip[i], tip[i + 1] }, d, function()
			return C.Red
		end, NC)
		ball(m, d, tip[i + 1], C.Red, NC)
	end
	ball(m, 0.5 * s, Vector3.new(0.78 * s, 6.5 * s, 0), C.White, fur)
	-- Coach whistle on a lanyard.
	part(m, Vector3.new(0.35, 0.25, 0.3) * s, CFrame.new(0.35 * s, 3.4 * s, -0.6 * s), C.Gold, { Material = Enum.Material.Metal, Name = "Whistle" })
	tube(m, { Vector3.new(-0.5, 4.0, -0.52) * s, Vector3.new(0.35, 3.45, -0.58) * s }, 0.06 * s, function()
		return C.Black
	end, NC)
	return finish(m, torso)
end

function ModelFactory.WorkshopElf(): Model
	local m = newModel("WorkshopElf")
	local s = 1.2
	local torso = blockyCharacter(m, C.Green, C.DarkRed, s)
	part(m, Vector3.new(2.06, 0.3, 1.06) * s, CFrame.new(0, 2.2 * s, 0), C.Gold)
	-- Zig-zag collar.
	for i = 0, 4 do
		part(m, Vector3.new(0.45, 0.45, 0.1) * s, CFrame.new((-0.8 + i * 0.4) * s, 3.85 * s, -0.52 * s) * CFrame.Angles(0, 0, math.rad(45)), C.Red, NC)
	end
	-- Curly-toed shoes.
	for _, x in { -0.5, 0.5 } do
		tube(m, { Vector3.new(x, 0.3, -0.4) * s, Vector3.new(x, 0.35, -0.95) * s, Vector3.new(x, 0.65, -1.15) * s }, 0.35 * s, function()
			return C.DarkGreen
		end, NC)
	end
	-- Pointy hat bending back with a bell.
	vcyl(m, 0.3 * s, 1.35 * s, CFrame.new(0, 5.35 * s, 0), C.Red, NC)
	local pts = { Vector3.new(0, 5.5, 0) * s, Vector3.new(0, 6.2, 0.15) * s, Vector3.new(0, 6.75, 0.55) * s, Vector3.new(0, 6.95, 1.05) * s }
	for i = 1, #pts - 1 do
		local d = (1.2 - i * 0.33) * s
		tube(m, { pts[i], pts[i + 1] }, d, function()
			return C.Green
		end, NC)
		ball(m, d, pts[i + 1], C.Green, NC)
	end
	ball(m, 0.4 * s, Vector3.new(0, 6.9, 1.3) * s, C.Gold, { Material = NEON })
	for _, x in { -0.8, 0.8 } do
		part(m, Vector3.new(0.55, 0.28, 0.22) * s, CFrame.new(x * s, 4.75 * s, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and 30 or -30)), C.Skin)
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
		local pos = Vector3.new(math.cos(a) * 12, y, math.sin(a) * 9.2)
		local bulb = ball(m, 1.1, pos, BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
		if i % 7 == 0 then
			light(bulb, bulb.Color, 16, 2)
		end
	end
	-- Garland of lights slung diagonally across the chest.
	local garland = { Vector3.new(-12, 27, -8.8), Vector3.new(-4, 21, -9.4), Vector3.new(4, 14, -9.4), Vector3.new(11, 7, -8.8) }
	tube(m, garland, 1.2, function()
		return C.DarkGreen
	end, { CanCollide = false })
	for i = 0, 9 do
		local t = i / 9
		local seg = math.min(#garland - 1, math.floor(t * (#garland - 1)) + 1)
		local local_t = t * (#garland - 1) - (seg - 1)
		local pos = garland[seg]:Lerp(garland[seg + 1], local_t) + Vector3.new(0, -1, -0.4)
		local bulb = ball(m, 2.6, pos, BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
		if i % 3 == 0 then
			light(bulb, bulb.Color, 18, 2)
		end
	end
	-- Fur tufts on the head and shoulders.
	for _, pos in { Vector3.new(-4, 41.5, 0), Vector3.new(0, 42, -1), Vector3.new(4, 41.5, 0), Vector3.new(-13, 28.5, 0), Vector3.new(13, 28.5, 0) } do
		ball(m, 5, pos, C.White, { Material = Enum.Material.Sand, CanCollide = false })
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
	local trunk = vcyl(m, h * 0.2, h * 0.1, CFrame.new(0, h * 0.1, 0), C.DarkBrown, { Name = "Trunk", Material = Enum.Material.Wood })
	local tiers = 4
	local slices = 5
	local top = 0
	for i = 0, tiers - 1 do
		local baseY = h * (0.15 + i * 0.18)
		local tierH = h * 0.26
		local baseD = h * (0.66 - i * 0.13)
		local sliceH = tierH / slices
		for k = 0, slices - 1 do
			local t = k / slices
			local d = baseD * (1 - t * 0.72)
			local isSnow = k == slices - 1
			local color = if isSnow then C.Snow elseif k % 2 == 0 then C.DarkGreen else Color3.fromRGB(34, 130, 62)
			vcyl(m, sliceH * 1.02, d, CFrame.new(0, baseY + sliceH * (k + 0.5), 0), color, {
				Material = if isSnow then Enum.Material.Sand else SMOOTH,
				CanCollide = i == 0 and k == 0,
			})
		end
		-- Snow lip and fairy-light bulbs around the tier's bottom edge.
		vcyl(m, sliceH * 0.35, baseD * 0.96, CFrame.new(0, baseY + sliceH * 1.05, 0), C.Snow, { Material = Enum.Material.Sand, CanCollide = false })
		local bulbs = 9 - i * 2
		for b = 0, bulbs - 1 do
			local a = (b / bulbs) * math.pi * 2 + i * 0.7
			ball(m, h * 0.04, Vector3.new(math.cos(a) * baseD / 2, baseY + sliceH * 0.4, math.sin(a) * baseD / 2), BULB_COLORS[((b + i) % #BULB_COLORS) + 1], {
				Material = NEON,
				CanCollide = false,
			})
		end
		top = baseY + tierH
	end
	-- Star: two crossed diamonds and a glowing core sitting on the tip.
	local starY = top + h * 0.04
	local star = part(m, Vector3.new(h * 0.08, h * 0.08, h * 0.03), CFrame.new(0, starY, 0) * CFrame.Angles(0, 0, math.rad(45)), C.Gold, { Material = NEON, CanCollide = false })
	part(m, Vector3.new(h * 0.08, h * 0.08, h * 0.03), CFrame.new(0, starY, 0) * CFrame.Angles(0, math.rad(90), math.rad(45)), C.Gold, { Material = NEON, CanCollide = false })
	part(m, Vector3.new(h * 0.03, h * 0.12, h * 0.03), CFrame.new(0, starY, 0), C.Gold, { Material = NEON, CanCollide = false })
	light(star, C.Gold, h * 0.6, 1)
	return finish(m, trunk)
end

function ModelFactory.Gift(size: number, color: Color3, ribbon: Color3): Model
	local m = newModel("Gift")
	local box = part(m, Vector3.new(size, size, size), CFrame.new(0, size / 2, 0), color, { Name = "Box" })
	part(m, Vector3.new(size * 1.06, size * 0.16, size * 1.06), CFrame.new(0, size * 0.92, 0), color, NC)
	part(m, Vector3.new(size * 1.08, size * 1.02, size * 0.18), CFrame.new(0, size / 2, 0), ribbon, NC)
	part(m, Vector3.new(size * 0.18, size * 1.02, size * 1.08), CFrame.new(0, size / 2, 0), ribbon, NC)
	for _, side in { -1, 1 } do
		tube(m, arc(Vector3.new(side * size * 0.2, size * 1.12, 0), size * 0.15, side > 0 and math.pi or 0, side > 0 and -0.3 or math.pi + 0.3, 5), size * 0.1, function()
			return ribbon
		end, NC)
	end
	ball(m, size * 0.2, Vector3.new(0, size * 1.05, 0), ribbon, NC)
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
	-- Darker brick ledge and base plinth.
	local ledge = Color3.fromRGB(125, 52, 38)
	part(m, Vector3.new(w + 0.8, 1.4, w + 0.8), CFrame.new(0, h - 2.2, 0), ledge, { Material = Enum.Material.Brick, CanCollide = false })
	part(m, Vector3.new(w + 1.2, 1.6, w + 1.2), CFrame.new(0, 0.8, 0), ledge, { Material = Enum.Material.Brick })
	-- Snow cap with drips and a neon green scoring rim.
	local capOpts = { Material = Enum.Material.Sand }
	for i = 0, 7 do
		local side = if i < 4 then -1 else 1
		local x = -w / 2 + 2 + (i % 4) * ((w - 4) / 3)
		local len = 1.2 + (i % 3) * 0.7
		part(m, Vector3.new(1.4, len, 0.5), CFrame.new(x, h - len / 2, side * (w / 2 + 0.15)), C.Snow, { Material = Enum.Material.Sand, CanCollide = false })
	end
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
	-- Shadowed and short-range so the glow stays inside the flue instead of tinting the bricks.
	light(glow, Color3.fromRGB(60, 255, 110), 9, 1.5).Shadows = true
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
	local beam = part(m, Vector3.new(span + 2, 1.6, 1.6), CFrame.new(0, height, 0), C.White, { Name = "Beam", CanCollide = false })
	-- Candy-striped crossbar with gold post caps.
	stripedPost(m, CFrame.new(-span / 2 - 1, height, 0) * CFrame.Angles(0, 0, -math.pi / 2), span + 2, 2.2, NC)
	for _, x in { -span / 2, span / 2 } do
		ball(m, 3, Vector3.new(x, height + 0.5, 0), C.Gold, { Material = Enum.Material.Neon, CanCollide = false })
		vcyl(m, 1, 3.2, CFrame.new(x, 0.5, 0), C.Snow, { Material = Enum.Material.Sand, CanCollide = false })
	end
	for i = 0, 15 do
		local x = -span / 2 + (i / 15) * span
		ball(m, 0.9, Vector3.new(x, height - 1.3, -1.1), BULB_COLORS[(i % #BULB_COLORS) + 1], { Material = NEON, CanCollide = false })
	end
	local sign = part(m, Vector3.new(18, 7, 1), CFrame.new(0, height + 4.5, 0), C.Red, { Name = "Sign", CanCollide = false })
	part(m, Vector3.new(19.4, 8.4, 0.8), CFrame.new(0, height + 4.5, 0.25), C.Gold, { Reflectance = 0.2, CanCollide = false })
	for _, x in { -6, 6 } do
		part(m, Vector3.new(0.4, 4, 0.4), CFrame.new(x, height + 1.4, 0.3), C.Gold, NC)
	end
	surfaceText(sign, Enum.NormalId.Front, label, C.White, C.DarkRed)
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
	-- A flat label whose Front face points up (Front-face SurfaceGui orientation is
	-- well defined: GUI up = part +Y). After the 90° tilt, GUI up points back toward
	-- the spawn side, so the text is turned 180° to read upright from behind the pad.
	local top = part(m, Vector3.new(radius * 1.3, radius * 1.3, 0.1), CFrame.new(0, 1.12, 0) * CFrame.Angles(math.rad(90), 0, 0), C.White, {
		Transparency = 1,
		CanCollide = false,
		Name = "Label",
	})
	local text = surfaceText(top, Enum.NormalId.Front, "THROW", C.Gold, C.DarkRed)
	text.Size = UDim2.fromScale(0.9, 0.4)
	text.Position = UDim2.fromScale(0.05, 0.3)
	text.Rotation = 180
	light(pad, Color3.fromRGB(255, 220, 120), 18, 1.5)
	return finish(m, pad)
end

-- Aerial scoring ring. Axis = model LookVector; projectile flies through it.
function ModelFactory.TargetRing(radius: number, mult: number, palette: { Color3 }?): Model
	local m = newModel("TargetRing")
	local colors = palette or { C.Red, C.White }
	local center = part(m, Vector3.new(1, 1, 1), CFrame.new(), C.White, { Transparency = 1, CanCollide = false, Name = "Center" })
	center.CanQuery = false
	ring(m, CFrame.new(), radius, 1.6, 36, function(i)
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
	vcyl(m, 1.2, 2.6, CFrame.new(0, 10.4, 0), C.Gold, { Reflectance = 0.2, CanCollide = false })
	local flame = ball(m, 2.2, Vector3.new(0, 11.2, 0), Color3.fromRGB(120, 255, 230), { Material = NEON, CanCollide = false })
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
	-- Name plank above the arch, readable from both sides.
	local plank = part(m, Vector3.new(15, 3.2, 0.8), CFrame.new(0, 17, 0), C.DarkGreen, { Name = "Sign", CanCollide = false })
	part(m, Vector3.new(15.8, 4, 0.6), CFrame.new(0, 17, 0), C.Gold, { Reflectance = 0.2, CanCollide = false })
	for _, x in { -5, 5 } do
		part(m, Vector3.new(0.4, 1.8, 0.4), CFrame.new(x, 15.4, 0), C.Gold, NC)
	end
	surfaceText(plank, Enum.NormalId.Front, label, C.White, C.DarkGreen)
	surfaceText(plank, Enum.NormalId.Back, label, C.White, C.DarkGreen)
	return finish(m, field)
end

return ModelFactory
