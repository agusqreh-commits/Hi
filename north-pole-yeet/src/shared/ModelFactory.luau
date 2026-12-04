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

local rgb = Color3.fromRGB

local function solid(color: Color3): (number) -> Color3
	return function(_: number)
		return color
	end
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, opts: PartOpts?): WedgePart
	local o: PartOpts = opts or {}
	local p = Instance.new("WedgePart")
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
	p.Name = o.Name or "Wedge"
	p.Parent = parent
	return p
end

-- Flat triangle (two mirrored wedges). Base centred on `cf`, tip along cf's Y,
-- width along cf's X, thickness along cf's Z.
local function spike(parent: Instance, cf: CFrame, w: number, h: number, t: number, color: Color3, opts: PartOpts?)
	local base = cf * CFrame.Angles(0, math.pi / 2, 0)
	wedge(parent, Vector3.new(t, h, w / 2), base * CFrame.new(0, h / 2, -w / 4), color, opts)
	wedge(parent, Vector3.new(t, h, w / 2), base * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0), color, opts)
end

-- Two crossed spikes: a little four-sided crystal pointing along cf's Y.
local function crystal(parent: Instance, cf: CFrame, w: number, h: number, color: Color3, opts: PartOpts?)
	spike(parent, cf, w, h, w * 0.35, color, opts)
	spike(parent, cf * CFrame.Angles(0, math.pi / 2, 0), w, h, w * 0.35, color, opts)
end

-- Five-point star in cf's XY plane (faces cf.LookVector), outer radius R.
local function star(parent: Instance, cf: CFrame, R: number, t: number, color: Color3, opts: PartOpts?): Part
	local r = R * 0.45
	local c36, s36 = math.cos(math.rad(36)), math.sin(math.rad(36))
	for i = 0, 4 do
		spike(parent, cf * CFrame.Angles(0, 0, math.rad(i * 72)) * CFrame.new(0, r * c36, 0), 2 * r * s36, R - r * c36, t, color, opts)
	end
	local o: PartOpts = table.clone(opts or {})
	o.Shape = Enum.PartType.Cylinder
	return part(parent, Vector3.new(t, 2 * r, 2 * r), cf * CFrame.Angles(0, math.pi / 2, 0), color, o)
end

-- Four-point twinkle (a plus sign) in cf's XY plane.
local function twinkle(parent: Instance, cf: CFrame, s: number, color: Color3, opts: PartOpts?)
	part(parent, Vector3.new(s * 0.22, s, 0.06), cf, color, opts)
	part(parent, Vector3.new(s, s * 0.22, 0.06), cf, color, opts)
end

-- Six-armed snowflake in cf's XY plane.
local function snowflake(parent: Instance, cf: CFrame, s: number, color: Color3, opts: PartOpts?)
	for i = 0, 2 do
		part(parent, Vector3.new(s, s * 0.14, 0.06), cf * CFrame.Angles(0, 0, math.rad(i * 60)), color, opts)
	end
end

-- Tapering tube through `pts` (diameter d0 at the start, d1 on the last segment).
local function taper(parent: Instance, pts: { Vector3 }, d0: number, d1: number, colorFn: (number) -> Color3, opts: PartOpts?)
	local n = #pts - 1
	for i = 1, n do
		local d = d0 + (d1 - d0) * ((i - 1) / math.max(1, n - 1))
		local nextD = if i < n then d0 + (d1 - d0) * (i / math.max(1, n - 1)) else d
		tube(parent, { pts[i], pts[i + 1] }, d, solid(colorFn(i)), opts)
		ball(parent, nextD, pts[i + 1], colorFn(i), opts)
	end
end

-- Flat disc facing cf.LookVector.
local function disc(parent: Instance, d: number, t: number, cf: CFrame, color: Color3, opts: PartOpts?): Part
	local o: PartOpts = table.clone(opts or {})
	o.Shape = Enum.PartType.Cylinder
	return part(parent, Vector3.new(t, d, d), cf * CFrame.Angles(0, math.pi / 2, 0), color, o)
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

throwableBuilders.Lollipop = function()
	local m = newModel("Lollipop")
	local root = rootPart(m, Vector3.new(3, 4.6, 1.2), Enum.PartType.Block, false)
	local d = decor(m)
	local opts = { CanCollide = false }
	local cy = 0.75
	disc(d, 3.0, 0.7, CFrame.new(0, cy, 0), rgb(255, 150, 200), opts)
	-- Two interleaved spirals (red and white) on each face.
	for _, face in { -1, 1 } do
		local strands: { Color3 } = if face < 0 then { rgb(235, 30, 80), C.White } else { rgb(235, 30, 80) }
		for k, color in strands do
			local pts = {}
			for i = 0, 11 do
				local t = i / 11
				local a = k * math.pi + t * math.pi * 3.6 * face
				local r = 0.1 + t * 1.25
				table.insert(pts, Vector3.new(math.cos(a) * r, cy + math.sin(a) * r, face * 0.33))
			end
			tube(d, pts, 0.3, solid(color), opts)
		end
	end
	ball(d, 0.45, Vector3.new(-0.6, cy + 0.65, -0.42), C.White, { Transparency = 0.35, CanCollide = false })
	vcyl(d, 1.6, 0.32, CFrame.new(0, cy - 2.2, 0), C.White, opts)
	-- Ribbon bow where the stick meets the candy.
	for _, s in { -1, 1 } do
		spike(d, CFrame.new(0, cy - 1.6, -0.05) * CFrame.Angles(0, 0, math.rad(s * 90)), 0.45, 0.5, 0.14, C.Green, opts)
	end
	ball(d, 0.26, Vector3.new(0, cy - 1.6, -0.08), C.Green, opts)
	return finish(m, root)
end

throwableBuilders.SnowGlobe = function()
	local m = newModel("SnowGlobe")
	local root = rootPart(m, Vector3.new(3, 3, 3), Enum.PartType.Ball, true, rgb(205, 235, 255))
	root.Material = Enum.Material.Glass
	root.Transparency = 0.6
	root.Reflectance = 0.15
	local d = decor(m)
	local opts = { CanCollide = false }
	local gold = { Material = Enum.Material.Metal, Reflectance = 0.15, CanCollide = false }
	vcyl(d, 0.55, 2.5, CFrame.new(0, -1.6, 0), C.Red, opts)
	vcyl(d, 0.12, 2.56, CFrame.new(0, -1.36, 0), C.Gold, gold)
	vcyl(d, 0.12, 2.56, CFrame.new(0, -1.84, 0), C.Gold, gold)
	vcyl(d, 0.25, 1.9, CFrame.new(0, -1.22, 0), C.Gold, gold)
	part(d, Vector3.new(0.9, 0.3, 0.06), CFrame.new(0, -1.6, -1.25), C.Gold, gold)
	-- Inside: a snowy mound, a little tree with a star, two presents and floating flakes.
	ellipsoid(d, Vector3.new(2.1, 0.6, 2.1), CFrame.new(0, -0.95, 0), C.Snow, { Material = Enum.Material.Sand, CanCollide = false })
	vcyl(d, 0.35, 0.2, CFrame.new(0, -0.6, 0), C.Brown, opts)
	crystal(d, CFrame.new(0, -0.5, 0), 1.1, 0.8, C.DarkGreen, opts)
	crystal(d, CFrame.new(0, -0.05, 0), 0.85, 0.7, C.Green, opts)
	crystal(d, CFrame.new(0, 0.35, 0), 0.6, 0.55, C.Green, opts)
	ball(d, 0.26, Vector3.new(0, 0.92, 0), C.Gold, { Material = NEON, CanCollide = false })
	part(d, Vector3.new(0.35, 0.35, 0.35), CFrame.new(0.55, -0.6, -0.35) * CFrame.Angles(0, 0.4, 0), C.Red, opts)
	part(d, Vector3.new(0.3, 0.3, 0.3), CFrame.new(-0.55, -0.62, -0.2) * CFrame.Angles(0, -0.3, 0), rgb(60, 110, 230), opts)
	local flakes = {
		Vector3.new(0.7, 0.6, -0.5), Vector3.new(-0.8, 0.3, -0.4), Vector3.new(0.4, 1.0, 0.3), Vector3.new(-0.5, 0.9, 0.5),
		Vector3.new(0.9, 0.1, 0.4), Vector3.new(-0.3, 0.5, -0.9), Vector3.new(0.1, 1.15, -0.5), Vector3.new(-0.95, 0.0, 0.3),
	}
	for _, p in flakes do
		ball(d, 0.14, p, C.White, opts)
	end
	light(root, rgb(180, 220, 255), 10, 1)
	return finish(m, root)
end

throwableBuilders.StarComet = function()
	local m = newModel("StarComet")
	local root = rootPart(m, Vector3.new(3, 3, 3), Enum.PartType.Ball, false)
	local d = decor(m)
	local glow = { Material = NEON, CanCollide = false }
	local GOLD = rgb(255, 185, 30)
	star(d, CFrame.new(), 1.65, 0.6, GOLD, glow)
	ball(d, 1.1, Vector3.new(0, 0, 0), rgb(255, 215, 90), glow)
	-- Flame tail streaming behind (+Z), fading from yellow to red.
	local flame = { rgb(255, 220, 80), rgb(255, 160, 40), rgb(255, 100, 30), rgb(230, 60, 40) }
	taper(d, { Vector3.new(0, 0, 0.5), Vector3.new(0, 0.15, 1.5), Vector3.new(0, 0.35, 2.4), Vector3.new(0, 0.55, 3.2), Vector3.new(0, 0.75, 3.8) }, 1.3, 0.35, function(i)
		return flame[i]
	end, { Material = NEON, Transparency = 0.15, CanCollide = false })
	for _, s in { -1, 1 } do
		taper(d, { Vector3.new(s * 0.6, -0.2, 0.6), Vector3.new(s * 0.75, -0.05, 1.6), Vector3.new(s * 0.8, 0.15, 2.5) }, 0.5, 0.25, function(i)
			return flame[i + 1]
		end, { Material = NEON, Transparency = 0.3, CanCollide = false })
	end
	for _, p in { Vector3.new(0.9, 0.9, 2.2), Vector3.new(-0.9, 0.7, 3.0), Vector3.new(0.4, -0.5, 3.4) } do
		twinkle(d, CFrame.new(p) * CFrame.Angles(0, math.rad(30), 0), 0.45, C.White, glow)
	end
	light(root, GOLD, 16, 2.5)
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

local function petBody(m: Model, color: Color3, material: Enum.Material?, transparency: number?, noFeet: boolean?): Part
	local body = part(m, Vector3.new(2.2, 2.0, 2.2), CFrame.new(0, 0.3, 0), color, {
		Material = material,
		Transparency = transparency,
		CanCollide = false,
		Name = "Body",
	})
	if noFeet then
		return body
	end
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

--------------------------------------------------------------------------------
-- Shared pieces for the egg pets below.
--------------------------------------------------------------------------------

local GLOW: PartOpts = { Material = NEON, CanCollide = false }

local function petGlow(body: BasePart, color: Color3, range: number)
	local s = Instance.new("Sparkles")
	s.SparkleColor = color
	s.Parent = body
	light(body, color, range, 1.6)
end

-- Triangle ears on top of the head (tilt in degrees, leaning outward).
local function petPointyEars(m: Model, color: Color3, inner: Color3?, x: number, y: number, z: number, w: number, h: number, tilt: number)
	for _, s in { -1, 1 } do
		local cf = CFrame.new(s * x, y, z) * CFrame.Angles(0, 0, math.rad(-s * tilt))
		spike(m, cf, w, h, 0.22, color, NC)
		if inner then
			spike(m, cf * CFrame.new(0, 0.06, -0.12), w * 0.55, h * 0.62, 0.04, inner, NC)
		end
	end
end

local function petRoundEars(m: Model, color: Color3, inner: Color3?, x: number, y: number, d: number, opts: PartOpts?)
	for _, s in { -1, 1 } do
		ball(m, d, Vector3.new(s * x, y, 0.1), color, opts or NC)
		if inner then
			ellipsoid(m, Vector3.new(d * 0.6, d * 0.6, 0.12), CFrame.new(s * x, y, 0.1 - d * 0.45), inner, NC)
		end
	end
end

-- Tall bunny ears, optionally with two coloured stripes.
local function petLongEars(m: Model, color: Color3, inner: Color3, x: number, h: number, tilt: number, stripe: Color3?)
	for _, s in { -1, 1 } do
		local cf = CFrame.new(s * x, 1.15 + h / 2, 0.1) * CFrame.Angles(0, 0, math.rad(-s * tilt))
		ellipsoid(m, Vector3.new(0.55, h, 0.3), cf, color, NC)
		ellipsoid(m, Vector3.new(0.3, h * 0.72, 0.1), cf * CFrame.new(0, 0.02, -0.13), inner, NC)
		if stripe then
			for _, f in { -0.1, 0.22 } do
				local k = math.sqrt(1 - (2 * f) ^ 2)
				ellipsoid(m, Vector3.new(0.57 * k, 0.12, 0.32 * k), cf * CFrame.new(0, f * h, 0), stripe, NC)
			end
		end
	end
end

-- Feathered wings: `n` fanned plates per side, swept back, optional neon tips.
local function petWings(m: Model, color: Color3, opts: PartOpts, tip: Color3?, y: number, z: number, len: number, n: number)
	for _, s in { -1, 1 } do
		local pivot = CFrame.new(s * 1.0, y, z) * CFrame.Angles(0, math.rad(-s * 20), 0)
		for k = 0, n - 1 do
			local l = len - k * 0.22
			local ang = math.rad(42 - k * (60 / math.max(1, n - 1)))
			local cf = pivot * CFrame.Angles(0, 0, s * ang) * CFrame.new(s * l / 2, 0, k * 0.06)
			part(m, Vector3.new(l, 0.42, 0.1), cf, color, opts)
			if tip then
				part(m, Vector3.new(0.4, 0.44, 0.12), cf * CFrame.new(s * (l / 2 - 0.18), 0, 0), tip, GLOW)
			end
		end
	end
end

local function petCheeks(m: Model, y: number)
	for _, s in { -1, 1 } do
		ball(m, 0.26, Vector3.new(s * 0.74, y, -1.12), rgb(255, 150, 170), NC)
	end
end

-- Coloured caps over the four feet (paws, hooves, boots).
local function petCaps(m: Model, color: Color3, opts: PartOpts?)
	for _, x in { -0.65, 0.65 } do
		for _, z in { -0.65, 0.65 } do
			part(m, Vector3.new(0.54, 0.2, 0.54), CFrame.new(x, -1.1, z), color, opts or NC)
		end
	end
end

-- Small bow (two triangles and a knot) facing -Z.
local function petBow(m: Model, pos: Vector3, color: Color3, knot: Color3)
	for _, s in { -1, 1 } do
		spike(m, CFrame.new(pos + Vector3.new(s * 0.46, 0, 0)) * CFrame.Angles(0, 0, math.rad(s * 90)), 0.48, 0.44, 0.1, color, NC)
	end
	ball(m, 0.24, pos + Vector3.new(0, 0, -0.04), knot, NC)
end

local function petSmile(m: Model, y: number, z: number, r: number, color: Color3)
	tube(m, arc(Vector3.new(0, y + r, z), r, math.rad(200), math.rad(340), 3), 0.07, solid(color), NC)
end

--------------------------------------------------------------------------------
-- Toy Egg pets.
--------------------------------------------------------------------------------

petBuilders.ToySoldier = function()
	local m = newModel("ToySoldier")
	local RED = rgb(210, 32, 44)
	local NAVY = rgb(32, 48, 115)
	local metal = { Material = Enum.Material.Metal, Reflectance = 0.15, CanCollide = false }
	local body = petBody(m, RED)
	body.Reflectance = 0.08
	part(m, Vector3.new(1.7, 0.8, 0.06), CFrame.new(0, 0.85, -1.12), C.Skin, NC)
	petEyes(m, 0.88)
	petCheeks(m, 0.62)
	-- Crossed white belts with a gold buckle, navy trousers with a gold waist belt.
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.16, 0.9, 0.05), CFrame.new(0, 0.12, -1.13) * CFrame.Angles(0, 0, math.rad(s * 45)), C.White, NC)
	end
	ball(m, 0.24, Vector3.new(0, 0.12, -1.15), C.Gold, metal)
	part(m, Vector3.new(2.24, 0.45, 2.24), CFrame.new(0, -0.48, 0), NAVY, NC)
	part(m, Vector3.new(2.26, 0.12, 2.26), CFrame.new(0, -0.22, 0), C.Gold, NC)
	-- Tall black busby with a visor, red band, gold badge and plume.
	vcyl(m, 1.1, 1.7, CFrame.new(0, 1.85, 0), C.Black, NC)
	vcyl(m, 0.14, 1.74, CFrame.new(0, 1.42, 0), RED, NC)
	part(m, Vector3.new(1.5, 0.1, 0.45), CFrame.new(0, 1.33, -0.95), C.Black, NC)
	disc(m, 0.45, 0.08, CFrame.new(0, 1.9, -0.86), C.Gold, metal)
	ball(m, 0.45, Vector3.new(0, 2.48, 0), RED, NC)
	-- Gold epaulettes, arms with white gloves, black boots.
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.4, 0.16, 0.9), CFrame.new(s * 0.96, 1.36, 0), C.Gold, metal)
		part(m, Vector3.new(0.28, 0.9, 0.5), CFrame.new(s * 1.22, 0.4, 0), RED, NC)
		ball(m, 0.38, Vector3.new(s * 1.22, -0.1, 0), C.White, NC)
	end
	petCaps(m, C.Black)
	return finish(m, body)
end

petBuilders.TeddyBear = function()
	local m = newModel("TeddyBear")
	local FUR = rgb(165, 108, 62)
	local TAN = rgb(232, 192, 140)
	local fabric = { Material = Enum.Material.Fabric, CanCollide = false }
	local body = petBody(m, FUR, Enum.Material.Fabric)
	petRoundEars(m, FUR, TAN, 0.75, 1.3, 0.75, fabric)
	petEyes(m, 0.8)
	ellipsoid(m, Vector3.new(1.0, 0.65, 0.4), CFrame.new(0, 0.3, -1.12), TAN, fabric)
	ellipsoid(m, Vector3.new(0.38, 0.24, 0.2), CFrame.new(0, 0.46, -1.32), C.DarkBrown, NC)
	part(m, Vector3.new(0.06, 0.2, 0.05), CFrame.new(0, 0.26, -1.32), C.DarkBrown, NC)
	petCheeks(m, 0.45)
	petBow(m, Vector3.new(0, -0.28, -1.16), C.Red, C.DarkRed)
	-- Stubby arms, paw pads, a stitched patch and a round tail.
	for _, s in { -1, 1 } do
		ball(m, 0.7, Vector3.new(s * 1.12, -0.05, -0.3), FUR, fabric)
	end
	for _, x in { -0.65, 0.65 } do
		ellipsoid(m, Vector3.new(0.36, 0.3, 0.06), CFrame.new(x, -0.95, -0.92), TAN, fabric)
	end
	part(m, Vector3.new(0.06, 0.55, 0.55), CFrame.new(1.12, 0.65, 0.35), rgb(120, 170, 230), fabric)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.07, 0.4, 0.05), CFrame.new(1.15, 0.65, 0.35) * CFrame.Angles(math.rad(s * 45), 0, 0), C.White, NC)
	end
	ball(m, 0.55, Vector3.new(0, -0.2, 1.15), TAN, fabric)
	return finish(m, body)
end

petBuilders.RoboElf = function()
	local m = newModel("RoboElf")
	local SILVER = rgb(190, 198, 212)
	local DARK = rgb(60, 65, 80)
	local metal = { Material = Enum.Material.Metal, Reflectance = 0.1, CanCollide = false }
	local body = petBody(m, SILVER, Enum.Material.Metal)
	body.Reflectance = 0.1
	-- Visor with glowing eyes, a speaker-grille mouth and a button panel.
	part(m, Vector3.new(1.7, 0.6, 0.08), CFrame.new(0, 0.75, -1.12), C.Black, NC)
	for _, x in { -0.42, 0.42 } do
		ball(m, 0.34, Vector3.new(x, 0.75, -1.16), rgb(80, 240, 255), GLOW)
	end
	for i = 0, 2 do
		part(m, Vector3.new(0.7, 0.06, 0.05), CFrame.new(0, 0.32 - i * 0.12, -1.12), DARK, NC)
	end
	part(m, Vector3.new(1.0, 0.42, 0.06), CFrame.new(0, -0.38, -1.12), DARK, NC)
	for i, color in { C.Red, C.Green, C.Gold } do
		ball(m, 0.18, Vector3.new(-0.5 + i * 0.25, -0.38, -1.16), color, GLOW)
	end
	for _, x in { -0.95, 0.95 } do
		for _, y in { 1.15, -0.55 } do
			ball(m, 0.14, Vector3.new(x, y, -1.11), DARK, metal)
		end
	end
	-- Pointy metal elf ears and a floppy elf hat with a bell.
	for _, s in { -1, 1 } do
		spike(m, CFrame.new(s * 1.06, 0.78, 0) * CFrame.Angles(0, 0, math.rad(-s * 72)), 0.5, 0.62, 0.14, SILVER, metal)
	end
	part(m, Vector3.new(2.3, 0.3, 2.3), CFrame.new(0, 1.35, 0), C.Red, NC)
	local hat = { Vector3.new(0, 1.45, 0), Vector3.new(0, 1.72, 0.02), Vector3.new(0.03, 2.0, 0.1), Vector3.new(0.1, 2.25, 0.22), Vector3.new(0.22, 2.46, 0.38), Vector3.new(0.38, 2.6, 0.56) }
	taper(m, hat, 1.75, 0.3, solid(C.Green), NC)
	ball(m, 0.4, Vector3.new(0.5, 2.64, 0.7), C.Gold, GLOW)
	-- Wind-up key on the back.
	local key = { Material = Enum.Material.Metal, Reflectance = 0.25, CanCollide = false }
	disc(m, 0.22, 0.8, CFrame.new(0, 0.8, 1.45), C.Gold, key)
	for _, s in { -1, 1 } do
		disc(m, 0.7, 0.12, CFrame.new(0, 0.8 + s * 0.36, 1.95) * CFrame.Angles(0, math.pi / 2, 0), C.Gold, key)
	end
	part(m, Vector3.new(0.12, 0.4, 0.24), CFrame.new(0, 0.8, 1.95), C.Gold, key)
	petCaps(m, DARK, metal)
	return finish(m, body)
end

petBuilders.JackInBox = function()
	local m = newModel("JackInBox")
	local BOX = rgb(90, 80, 220)
	local PURPLE = rgb(150, 60, 200)
	local gold = { Material = Enum.Material.Metal, Reflectance = 0.15, CanCollide = false }
	local steel = { Material = Enum.Material.Metal, Reflectance = 0.1, CanCollide = false }
	local body = petBody(m, BOX)
	-- Gold-trimmed box with a star, a crank and the lid flipped open behind.
	for _, x in { -1.1, 1.1 } do
		for _, z in { -1.1, 1.1 } do
			part(m, Vector3.new(0.18, 2.04, 0.18), CFrame.new(x, 0.3, z), C.Gold, gold)
		end
	end
	part(m, Vector3.new(2.36, 0.14, 2.36), CFrame.new(0, 1.3, 0), C.Gold, gold)
	star(m, CFrame.new(0, 0.3, -1.13), 0.62, 0.08, C.Gold, GLOW)
	disc(m, 0.15, 0.4, CFrame.new(1.32, 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), C.Gold, gold)
	part(m, Vector3.new(0.1, 0.55, 0.14), CFrame.new(1.5, 0.28, 0), C.Gold, gold)
	ball(m, 0.28, Vector3.new(1.52, 0.02, 0), C.Red, NC)
	part(m, Vector3.new(2.2, 0.12, 2.2), CFrame.new(0, 1.36, 1.1) * CFrame.Angles(math.rad(125), 0, 0) * CFrame.new(0, 0, -1.1), BOX, NC)
	-- Spring, ruffle collar and the jester head.
	vcyl(m, 0.7, 0.3, CFrame.new(0, 1.7, 0), rgb(170, 175, 185), steel)
	for i = 0, 3 do
		vcyl(m, 0.07, 0.75, CFrame.new(0, 1.42 + i * 0.16, 0), rgb(205, 210, 220), steel)
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		ball(m, 0.42, Vector3.new(math.cos(a) * 0.45, 2.02, math.sin(a) * 0.45), if i % 2 == 0 then C.White else C.Red, NC)
	end
	local hy = 2.55
	ball(m, 1.3, Vector3.new(0, hy, 0), C.Skin, NC)
	for _, s in { -1, 1 } do
		ball(m, 0.26, Vector3.new(s * 0.25, hy + 0.1, -0.57), C.Black, NC)
		ball(m, 0.09, Vector3.new(s * 0.25 + 0.05, hy + 0.15, -0.69), C.White, NC)
		ball(m, 0.2, Vector3.new(s * 0.4, hy - 0.13, -0.48), rgb(255, 140, 160), NC)
	end
	ball(m, 0.3, Vector3.new(0, hy - 0.05, -0.66), C.Red, NC)
	tube(m, arc(Vector3.new(0, hy - 0.1, -0.56), 0.2, math.rad(205), math.rad(335), 3), 0.07, solid(C.DarkRed), NC)
	vcyl(m, 0.22, 1.02, CFrame.new(0, hy + 0.42, 0), PURPLE, NC)
	for _, s in { -1, 1 } do
		local tip = Vector3.new(s * 0.92, hy + 0.72, -0.05)
		tube(m, { Vector3.new(s * 0.2, hy + 0.5, 0), Vector3.new(s * 0.6, hy + 0.92, 0), tip }, 0.3, solid(if s > 0 then C.Green else PURPLE), NC)
		ball(m, 0.28, tip + Vector3.new(0, -0.12, 0), C.Gold, GLOW)
	end
	petGlow(body, rgb(255, 215, 90), 9)
	return finish(m, body)
end

petBuilders.Nutcracker = function()
	local m = newModel("Nutcracker")
	local RED = rgb(200, 25, 40)
	local fur = { Material = Enum.Material.Sand, CanCollide = false }
	local gold = { Material = Enum.Material.Metal, Reflectance = 0.2, CanCollide = false }
	local body = petBody(m, RED)
	part(m, Vector3.new(1.7, 1.0, 0.06), CFrame.new(0, 0.78, -1.12), C.Skin, NC)
	petEyes(m, 0.98)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.38, 0.09, 0.05), CFrame.new(s * 0.45, 1.2, -1.15) * CFrame.Angles(0, 0, math.rad(s * -12)), C.Black, NC)
		ellipsoid(m, Vector3.new(0.6, 0.22, 0.2), CFrame.new(s * 0.26, 0.62, -1.18) * CFrame.Angles(0, 0, math.rad(s * 15)), C.White, fur)
		ellipsoid(m, Vector3.new(0.25, 1.1, 1.3), CFrame.new(s * 1.12, 0.85, 0.1), C.White, fur)
	end
	ball(m, 0.3, Vector3.new(0, 0.8, -1.2), rgb(255, 175, 140), NC)
	-- Square nutcracker jaw: dark mouth, white teeth, fluffy beard.
	part(m, Vector3.new(0.8, 0.26, 0.05), CFrame.new(0, 0.42, -1.15), C.Black, NC)
	part(m, Vector3.new(0.72, 0.09, 0.06), CFrame.new(0, 0.5, -1.16), C.White, NC)
	ellipsoid(m, Vector3.new(1.6, 0.55, 0.3), CFrame.new(0, 0.12, -1.13), C.White, fur)
	-- Belt, white trousers and black boots.
	part(m, Vector3.new(2.25, 0.2, 2.25), CFrame.new(0, -0.28, 0), C.Black, NC)
	part(m, Vector3.new(0.4, 0.28, 0.06), CFrame.new(0, -0.28, -1.15), C.Gold, gold)
	part(m, Vector3.new(2.24, 0.3, 2.24), CFrame.new(0, -0.55, 0), C.White, NC)
	petCaps(m, C.Black)
	-- Tall shako with a gold crown, a jewel and a white plume.
	vcyl(m, 1.3, 1.9, CFrame.new(0, 1.95, 0), C.Black, NC)
	vcyl(m, 0.2, 1.96, CFrame.new(0, 1.42, 0), C.Gold, gold)
	for i = 0, 6 do
		local a = math.rad(-165 + i * 25)
		local pos = Vector3.new(math.cos(a) * 0.97, 1.5, math.sin(a) * 0.97)
		spike(m, CFrame.lookAt(pos, pos * Vector3.new(2, 1, 2)), 0.3, 0.32, 0.06, C.Gold, gold)
	end
	ball(m, 0.32, Vector3.new(0, 1.98, -0.95), C.Red, GLOW)
	vcyl(m, 0.12, 0.5, CFrame.new(0, 2.62, 0), C.Gold, gold)
	tube(m, { Vector3.new(0, 2.6, 0.1), Vector3.new(0.1, 3.0, 0.15), Vector3.new(0.3, 3.3, 0.4) }, 0.32, solid(C.White), fur)
	ball(m, 0.32, Vector3.new(0.3, 3.3, 0.4), C.White, fur)
	-- Gold epaulettes and a glowing sceptre.
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.45, 0.16, 1.0), CFrame.new(s * 0.98, 1.36, 0), C.Gold, gold)
		part(m, Vector3.new(0.08, 0.32, 1.0), CFrame.new(s * 1.26, 1.2, 0), C.Gold, gold)
	end
	tube(m, { Vector3.new(1.42, -0.8, -0.5), Vector3.new(1.42, 0.95, -0.5) }, 0.14, solid(C.Gold), gold)
	ball(m, 0.4, Vector3.new(1.32, 0.1, -0.5), C.White, NC)
	ball(m, 0.42, Vector3.new(1.42, 1.1, -0.5), C.Gold, GLOW)
	petGlow(body, rgb(255, 210, 90), 9)
	return finish(m, body)
end

--------------------------------------------------------------------------------
-- Frost Egg pets.
--------------------------------------------------------------------------------

petBuilders.ArcticFox = function()
	local m = newModel("ArcticFox")
	local FUR = rgb(222, 230, 242)
	local body = petBody(m, FUR)
	petPointyEars(m, FUR, rgb(255, 195, 205), 0.62, 1.2, 0.15, 0.8, 0.9, 14)
	petEyes(m, 0.72, rgb(40, 60, 110))
	part(m, Vector3.new(0.85, 0.45, 0.4), CFrame.new(0, 0.22, -1.25), C.White, NC)
	ball(m, 0.26, Vector3.new(0, 0.38, -1.47), C.Black, NC)
	petCheeks(m, 0.42)
	-- Cheek ruffs and a fluffy chest.
	for _, s in { -1, 1 } do
		spike(m, CFrame.new(s * 1.0, 0.2, -0.8) * CFrame.Angles(0, 0, math.rad(-s * 110)), 0.55, 0.45, 0.2, C.White, NC)
	end
	ellipsoid(m, Vector3.new(1.3, 0.75, 0.2), CFrame.new(0, -0.32, -1.1), C.White, NC)
	-- Big bushy tail with an icy tip.
	local tailPts = { Vector3.new(0, -0.15, 1.2), Vector3.new(0.15, 0.2, 1.6), Vector3.new(0.35, 0.68, 1.85), Vector3.new(0.5, 1.18, 1.85) }
	local tailD = { 0.6, 0.85, 0.95, 0.72 }
	for i, p in tailPts do
		ball(m, tailD[i], p, if i == 4 then rgb(200, 235, 255) else FUR, NC)
	end
	petCaps(m, rgb(195, 205, 222))
	return finish(m, body)
end

petBuilders.SnowOwl = function()
	local m = newModel("SnowOwl")
	local SPOT = rgb(70, 75, 90)
	local body = petBody(m, C.White)
	-- Heart-shaped face disc with big golden eyes.
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(1.0, 0.95, 0.1), CFrame.new(s * 0.45, 0.72, -1.11), rgb(222, 228, 240), NC)
		ellipsoid(m, Vector3.new(0.5, 0.5, 0.2), CFrame.new(s * 0.45, 0.72, -1.17), rgb(255, 205, 50), NC)
		ball(m, 0.3, Vector3.new(s * 0.45, 0.72, -1.24), C.Black, NC)
		ball(m, 0.1, Vector3.new(s * 0.45 + 0.07, 0.8, -1.37), C.White, NC)
	end
	spike(m, CFrame.new(0, 0.5, -1.2) * CFrame.Angles(0, 0, math.pi), 0.3, 0.35, 0.2, C.Orange, NC)
	petPointyEars(m, C.White, nil, 0.8, 1.2, 0, 0.45, 0.55, 28)
	-- Folded wings with grey bars, speckles and orange talons.
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.3, 1.4, 1.5), CFrame.new(s * 1.12, 0.15, 0.15) * CFrame.Angles(0, 0, math.rad(s * 6)), rgb(240, 244, 250), NC)
		for k = 0, 1 do
			part(m, Vector3.new(0.08, 0.08, 0.7), CFrame.new(s * 1.27, 0.3 - k * 0.35, 0.2), SPOT, NC)
		end
	end
	for _, p in { Vector2.new(-0.55, -0.25), Vector2.new(0.05, -0.45), Vector2.new(0.55, -0.2), Vector2.new(-0.25, 0.0), Vector2.new(0.3, 0.05) } do
		part(m, Vector3.new(0.2, 0.07, 0.05), CFrame.new(p.X, p.Y, -1.12), SPOT, NC)
	end
	for _, p in { Vector2.new(-0.5, 0.2), Vector2.new(0.4, 0.5), Vector2.new(0, -0.4) } do
		part(m, Vector3.new(0.2, 0.05, 0.07), CFrame.new(p.X, 1.31, p.Y), SPOT, NC)
	end
	for _, x in { -0.65, 0.65 } do
		part(m, Vector3.new(0.6, 0.15, 0.85), CFrame.new(x, -1.15, -0.25), C.Orange, NC)
	end
	return finish(m, body)
end

petBuilders.PolarCub = function()
	local m = newModel("PolarCub")
	local FUR = rgb(248, 244, 234)
	local BLUE = rgb(70, 140, 230)
	local knit = { Material = Enum.Material.Fabric, CanCollide = false }
	local body = petBody(m, FUR)
	petEyes(m, 0.72)
	ellipsoid(m, Vector3.new(0.95, 0.62, 0.45), CFrame.new(0, 0.2, -1.13), C.White, NC)
	ellipsoid(m, Vector3.new(0.38, 0.24, 0.2), CFrame.new(0, 0.38, -1.35), C.Black, NC)
	petCheeks(m, 0.4)
	-- Knitted beanie with a pom-pom; ears peek out at the sides.
	petRoundEars(m, FUR, rgb(225, 205, 190), 1.02, 1.48, 0.62)
	part(m, Vector3.new(2.3, 0.28, 2.3), CFrame.new(0, 1.25, 0), C.White, knit)
	ellipsoid(m, Vector3.new(2.0, 1.0, 2.0), CFrame.new(0, 1.38, 0), BLUE, knit)
	ball(m, 0.6, Vector3.new(0, 1.95, 0), C.White, { Material = Enum.Material.Sand, CanCollide = false })
	-- Striped scarf with a snowflake pin.
	for i = 0, 5 do
		part(m, Vector3.new(0.38, 0.36, 2.36), CFrame.new(-0.95 + i * 0.38, -0.25, 0), if i % 2 == 0 then BLUE else C.White, knit)
	end
	for i = 0, 1 do
		part(m, Vector3.new(0.45, 0.3, 0.12), CFrame.new(0.6, -0.56 - i * 0.3, -1.2), if i % 2 == 0 then C.White else BLUE, knit)
	end
	snowflake(m, CFrame.new(-0.5, -0.25, -1.2), 0.32, C.White, GLOW)
	for _, x in { -0.65, 0.65 } do
		ellipsoid(m, Vector3.new(0.32, 0.26, 0.06), CFrame.new(x, -0.95, -0.92), rgb(90, 90, 100), NC)
	end
	ball(m, 0.45, Vector3.new(0, -0.3, 1.15), FUR, NC)
	return finish(m, body)
end

petBuilders.FrostWolf = function()
	local m = newModel("FrostWolf")
	local FUR = rgb(150, 172, 205)
	local DARK = rgb(85, 100, 140)
	local LIGHT = rgb(225, 235, 248)
	local ICE = rgb(150, 235, 255)
	local ice = { Material = Enum.Material.Ice, Transparency = 0.1, CanCollide = false }
	local body = petBody(m, FUR)
	part(m, Vector3.new(2.24, 0.35, 2.0), CFrame.new(0, 1.15, 0.12), DARK, NC)
	petPointyEars(m, DARK, rgb(255, 190, 200), 0.6, 1.25, 0.1, 0.75, 0.95, 10)
	-- Glowing eyes with fierce little brows.
	for _, s in { -1, 1 } do
		ball(m, 0.36, Vector3.new(s * 0.45, 0.72, -1.1), ICE, GLOW)
		ball(m, 0.12, Vector3.new(s * 0.45 + 0.08, 0.8, -1.25), C.White, NC)
		part(m, Vector3.new(0.4, 0.09, 0.05), CFrame.new(s * 0.45, 0.98, -1.13) * CFrame.Angles(0, 0, math.rad(s * 15)), DARK, NC)
	end
	part(m, Vector3.new(0.95, 0.5, 0.5), CFrame.new(0, 0.2, -1.3), LIGHT, NC)
	ball(m, 0.28, Vector3.new(0, 0.4, -1.56), C.Black, NC)
	for _, s in { -1, 1 } do
		spike(m, CFrame.new(s * 0.22, -0.05, -1.5) * CFrame.Angles(0, 0, math.pi), 0.12, 0.16, 0.06, C.White, NC)
	end
	ellipsoid(m, Vector3.new(1.4, 0.8, 0.25), CFrame.new(0, -0.32, -1.1), LIGHT, NC)
	-- Ice-crystal mane and an icy tail tip.
	for i, z in { -0.35, 0.15, 0.65 } do
		crystal(m, CFrame.new(0, 1.28, z) * CFrame.Angles(math.rad(25), 0, 0), 0.5 - i * 0.05, 0.85 - i * 0.12, ICE, ice)
	end
	taper(m, { Vector3.new(0, 0.1, 1.1), Vector3.new(0, 0.5, 1.6), Vector3.new(0, 1.0, 1.85) }, 0.6, 0.75, solid(FUR), NC)
	crystal(m, CFrame.new(0, 1.25, 1.92) * CFrame.Angles(math.rad(15), 0, 0), 0.5, 0.7, ICE, GLOW)
	petCaps(m, DARK)
	petGlow(body, ICE, 9)
	return finish(m, body)
end

petBuilders.IcePhoenix = function()
	local m = newModel("IcePhoenix")
	local ICE = rgb(170, 225, 255)
	local PALE = rgb(225, 245, 255)
	local CYAN = rgb(80, 230, 255)
	local glass = { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false }
	local body = petBody(m, ICE, Enum.Material.Glass, 0.1)
	petEyes(m, 0.75, rgb(20, 60, 140))
	ellipsoid(m, Vector3.new(1.4, 0.9, 0.15), CFrame.new(0, -0.25, -1.1), PALE, NC)
	spike(m, CFrame.new(0, 0.42, -1.1) * CFrame.Angles(-math.pi / 2, 0, 0), 0.42, 0.42, 0.24, C.Gold, { Material = Enum.Material.Metal, Reflectance = 0.2, CanCollide = false })
	petCheeks(m, 0.45)
	-- Three-plume crest with glowing tips.
	for _, x in { -0.3, 0, 0.3 } do
		local h = if x == 0 then 0.25 else 0
		local tip = Vector3.new(x * 1.6, 2.1 + h, 0.35)
		taper(m, { Vector3.new(x, 1.2, -0.3), Vector3.new(x * 1.3, 1.75 + h, -0.1), tip }, 0.28, 0.2, solid(PALE), NC)
		ball(m, 0.26, tip, CYAN, GLOW)
	end
	petWings(m, rgb(200, 238, 255), glass, CYAN, 0.8, 0.2, 1.8, 3)
	-- Long trailing tail feathers.
	for _, x in { -0.4, 0, 0.4 } do
		local drop = if x == 0 then 0 else 0.15
		local tip = Vector3.new(x * 1.4, 0.1 - drop, 2.35)
		taper(m, { Vector3.new(x * 0.5, 0.0, 1.0), Vector3.new(x, -0.1 - drop, 1.7), tip }, 0.32, 0.24, solid(PALE), glass)
		ball(m, 0.32, tip, CYAN, GLOW)
	end
	petCaps(m, C.Gold, { Material = Enum.Material.Metal, Reflectance = 0.2, CanCollide = false })
	petGlow(body, CYAN, 10)
	return finish(m, body)
end

--------------------------------------------------------------------------------
-- Candy Egg pets.
--------------------------------------------------------------------------------

petBuilders.GummyBear = function()
	local m = newModel("GummyBear")
	local GUMMY = rgb(255, 70, 90)
	local LIGHT = rgb(255, 140, 150)
	local jelly = { Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false }
	local body = petBody(m, GUMMY, Enum.Material.Glass, 0.3)
	body.Reflectance = 0.1
	petRoundEars(m, GUMMY, nil, 0.75, 1.3, 0.75, jelly)
	petEyes(m, 0.78)
	ellipsoid(m, Vector3.new(0.9, 0.55, 0.35), CFrame.new(0, 0.28, -1.12), LIGHT, jelly)
	ball(m, 0.26, Vector3.new(0, 0.42, -1.3), rgb(170, 20, 40), NC)
	petSmile(m, 0.12, -1.27, 0.14, rgb(170, 20, 40))
	ellipsoid(m, Vector3.new(1.3, 0.75, 0.15), CFrame.new(0, -0.35, -1.1), LIGHT, jelly)
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.5, 0.85, 0.55), CFrame.new(s * 1.15, 0.0, -0.2) * CFrame.Angles(0, 0, math.rad(s * 25)), GUMMY, jelly)
	end
	-- Sugar crystals dusted on top.
	for i = 0, 7 do
		local a = i * 2.4
		local r = 0.3 + (i % 3) * 0.25
		part(m, Vector3.new(0.12, 0.12, 0.12), CFrame.new(math.cos(a) * r, 1.32, math.sin(a) * r) * CFrame.Angles(0.5, a, 0.3), C.White, NC)
	end
	return finish(m, body)
end

petBuilders.MintBunny = function()
	local m = newModel("MintBunny")
	local RED = rgb(230, 30, 60)
	local MINT = rgb(120, 230, 160)
	local body = petBody(m, C.White)
	petLongEars(m, C.White, rgb(255, 190, 200), 0.5, 1.3, 8, RED)
	petEyes(m, 0.72)
	petCheeks(m, 0.45)
	ball(m, 0.24, Vector3.new(0, 0.42, -1.16), rgb(255, 130, 160), NC)
	petSmile(m, 0.1, -1.12, 0.14, rgb(200, 60, 90))
	petBow(m, Vector3.new(0, -0.3, -1.16), MINT, rgb(70, 190, 120))
	-- Peppermint swirls on both sides: red rim, white disc, four red petals.
	for _, s in { -1, 1 } do
		local c = CFrame.new(s * 1.1, 0.25, 0.1)
		disc(m, 1.4, 0.04, c * CFrame.Angles(0, math.pi / 2, 0), RED, NC)
		disc(m, 1.26, 0.04, c * CFrame.new(s * 0.015, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), C.White, NC)
		for k = 0, 3 do
			local cf = CFrame.new(s * 1.14, 0.25, 0.1) * CFrame.Angles(math.rad(k * 90 + 20), 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
			spike(m, cf * CFrame.new(0.12, 0.6, 0) * CFrame.Angles(0, 0, math.pi), 0.42, 0.6, 0.03, RED, NC)
		end
	end
	ball(m, 0.6, Vector3.new(0, -0.1, 1.18), MINT, { Material = Enum.Material.Sand, CanCollide = false })
	petCaps(m, rgb(255, 205, 215))
	return finish(m, body)
end

petBuilders.CupcakeCat = function()
	local m = newModel("CupcakeCat")
	local FUR = rgb(255, 214, 160)
	local WRAP1, WRAP2 = rgb(255, 120, 170), rgb(255, 175, 205)
	local FROST = rgb(255, 238, 246)
	local FROST2 = rgb(255, 196, 222)
	local body = petBody(m, FUR)
	-- Pleated cupcake wrapper round the lower body.
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		for i = 0, 3 do
			part(m, Vector3.new(0.55, 0.95, 0.08), rot * CFrame.new(-0.825 + i * 0.55, -0.22, -1.12), if (i + side) % 2 == 0 then WRAP1 else WRAP2, NC)
		end
	end
	petEyes(m, 0.72)
	ellipsoid(m, Vector3.new(0.24, 0.18, 0.12), CFrame.new(0, 0.5, -1.13), rgb(255, 120, 150), NC)
	for _, s in { -1, 1 } do
		for k = 0, 1 do
			part(m, Vector3.new(0.5, 0.04, 0.04), CFrame.new(s * 0.8, 0.5 - k * 0.13, -1.14) * CFrame.Angles(0, 0, math.rad(s * (k == 0 and 8 or -8))), C.DarkBrown, NC)
		end
	end
	-- Swirled frosting, a cherry, sprinkles, and cat ears poking out.
	part(m, Vector3.new(2.32, 0.3, 2.32), CFrame.new(0, 1.22, 0), FROST, NC)
	for i = 0, 3 do
		ball(m, 0.42, Vector3.new(-0.8 + i * 0.53, 1.08, -1.1), FROST, NC)
	end
	ellipsoid(m, Vector3.new(2.2, 0.6, 2.2), CFrame.new(0, 1.42, 0), FROST, NC)
	ellipsoid(m, Vector3.new(1.6, 0.6, 1.6), CFrame.new(0, 1.7, 0), FROST2, NC)
	ellipsoid(m, Vector3.new(0.95, 0.55, 0.95), CFrame.new(0, 2.0, 0), FROST, NC)
	ball(m, 0.5, Vector3.new(0, 2.36, 0), C.Red, { Reflectance = 0.15, CanCollide = false })
	tube(m, { Vector3.new(0, 2.55, 0), Vector3.new(0.12, 2.8, 0.1) }, 0.07, solid(C.DarkGreen), NC)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.3
		part(m, Vector3.new(0.24, 0.07, 0.07), CFrame.new(math.cos(a) * 0.72, 1.85, math.sin(a) * 0.72) * CFrame.Angles(0, a * 1.7, 0.4), BULB_COLORS[i % 5 + 1], NC)
	end
	petPointyEars(m, FUR, rgb(255, 170, 190), 0.92, 1.4, 0, 0.55, 0.62, 20)
	taper(m, { Vector3.new(0.3, -0.1, 1.1), Vector3.new(0.45, 0.3, 1.45), Vector3.new(0.45, 0.75, 1.55), Vector3.new(0.3, 0.95, 1.4) }, 0.28, 0.24, solid(FUR), NC)
	return finish(m, body)
end

petBuilders.CandyUnicorn = function()
	local m = newModel("CandyUnicorn")
	local COAT = rgb(255, 240, 248)
	local PINK = rgb(255, 150, 200)
	local RAINBOW = { rgb(255, 110, 150), rgb(255, 180, 90), rgb(255, 235, 110), rgb(130, 230, 150), rgb(110, 190, 255), rgb(190, 140, 255) }
	local body = petBody(m, COAT)
	petEyes(m, 0.72)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.16, 0.05, 0.04), CFrame.new(s * 0.68, 0.86, -1.12) * CFrame.Angles(0, 0, math.rad(s * 30)), C.Black, NC)
		ball(m, 0.14, Vector3.new(s * 0.3, 0.2, -1.34), rgb(220, 100, 150), NC)
	end
	part(m, Vector3.new(1.3, 0.55, 0.3), CFrame.new(0, 0.15, -1.18), PINK, NC)
	-- Lollipop-striped horn with a glowing tip.
	taper(m, { Vector3.new(0, 1.2, -0.7), Vector3.new(0, 1.55, -0.85), Vector3.new(0, 1.9, -1.0), Vector3.new(0, 2.25, -1.15) }, 0.5, 0.22, function(i)
		return if i % 2 == 0 then C.White else PINK
	end, NC)
	ball(m, 0.22, Vector3.new(0, 2.36, -1.2), C.Gold, GLOW)
	petPointyEars(m, COAT, PINK, 0.68, 1.2, 0.2, 0.5, 0.6, 15)
	-- Rainbow candy mane and tail.
	local mane = { Vector3.new(0, 1.4, -0.3), Vector3.new(0, 1.43, 0.12), Vector3.new(0, 1.36, 0.55), Vector3.new(0, 1.15, 0.95), Vector3.new(0, 0.8, 1.2), Vector3.new(0, 0.4, 1.25) }
	for i, p in mane do
		ball(m, 0.56 - i * 0.02, p, RAINBOW[i], NC)
	end
	taper(m, { Vector3.new(0, 0.0, 1.15), Vector3.new(0, -0.1, 1.6), Vector3.new(0.1, -0.4, 1.9), Vector3.new(0.15, -0.75, 1.95) }, 0.45, 0.35, function(i)
		return RAINBOW[i * 2 - 1]
	end, NC)
	-- Swirly lollipop mark on each side.
	for _, s in { -1, 1 } do
		disc(m, 0.6, 0.05, CFrame.new(s * 1.12, 0.0, 0.35) * CFrame.Angles(0, math.pi / 2, 0), PINK, NC)
		disc(m, 0.32, 0.05, CFrame.new(s * 1.13, 0.0, 0.35) * CFrame.Angles(0, math.pi / 2, 0), C.White, NC)
		part(m, Vector3.new(0.05, 0.4, 0.07), CFrame.new(s * 1.12, -0.45, 0.35), C.White, NC)
	end
	petCaps(m, rgb(200, 160, 255))
	petGlow(body, PINK, 9)
	return finish(m, body)
end

petBuilders.ChocoDragon = function()
	local m = newModel("ChocoDragon")
	local CHOC = rgb(110, 62, 36)
	local MILK = rgb(165, 104, 62)
	local PINK = rgb(255, 140, 190)
	local foil = { Material = Enum.Material.Foil, Reflectance = 0.2, CanCollide = false }
	local body = petBody(m, CHOC)
	-- Chocolate-bar belly squares.
	for _, x in { -0.3, 0.3 } do
		for _, y in { -0.15, -0.5 } do
			part(m, Vector3.new(0.5, 0.3, 0.1), CFrame.new(x, y, -1.12), MILK, NC)
		end
	end
	petEyes(m, 0.78)
	part(m, Vector3.new(1.0, 0.45, 0.4), CFrame.new(0, 0.3, -1.25), MILK, NC)
	for _, s in { -1, 1 } do
		ball(m, 0.12, Vector3.new(s * 0.22, 0.42, -1.45), rgb(60, 30, 15), NC)
	end
	-- White icing dripping over the top edge.
	part(m, Vector3.new(2.26, 0.18, 2.26), CFrame.new(0, 1.22, 0), C.White, NC)
	for _, d in { { -0.9, 0.45 }, { 0, 0.25 }, { 0.9, 0.38 } } do
		part(m, Vector3.new(0.18, d[2], 0.06), CFrame.new(d[1], 1.15 - d[2] / 2, -1.12), C.White, NC)
		ball(m, 0.2, Vector3.new(d[1], 1.15 - d[2], -1.12), C.White, NC)
	end
	-- Gold-foil horns, wings, sprinkle spikes and a candy-heart tail.
	for _, s in { -1, 1 } do
		taper(m, { Vector3.new(s * 0.5, 1.25, 0.1), Vector3.new(s * 0.65, 1.7, 0.3), Vector3.new(s * 0.7, 1.95, 0.65) }, 0.3, 0.2, solid(C.Gold), foil)
	end
	petWings(m, MILK, NC, PINK, 0.85, 0.3, 1.6, 3)
	for i, p in { Vector3.new(0, 1.38, -0.2), Vector3.new(0, 1.38, 0.35), Vector3.new(0, 1.2, 0.9), Vector3.new(0, 0.7, 1.2) } do
		ball(m, 0.32, p, BULB_COLORS[i], NC)
	end
	taper(m, { Vector3.new(0, -0.2, 1.1), Vector3.new(0, -0.45, 1.6), Vector3.new(0.25, -0.55, 2.05), Vector3.new(0.5, -0.45, 2.35) }, 0.42, 0.25, solid(CHOC), NC)
	local heart = CFrame.new(0.55, -0.3, 2.5) * CFrame.Angles(0, math.rad(-50), 0)
	for _, s in { -1, 1 } do
		ball(m, 0.32, (heart * CFrame.new(s * 0.13, 0.06, 0)).Position, PINK, GLOW)
	end
	spike(m, heart * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.pi), 0.56, 0.36, 0.18, PINK, GLOW)
	petCaps(m, rgb(70, 38, 22))
	petGlow(body, rgb(255, 190, 120), 9)
	return finish(m, body)
end

--------------------------------------------------------------------------------
-- Cloud Egg pets.
--------------------------------------------------------------------------------

petBuilders.CloudSheep = function()
	local m = newModel("CloudSheep")
	local WOOL = rgb(250, 252, 255)
	local FACE = rgb(125, 122, 145)
	local wool = { Material = Enum.Material.Sand, CanCollide = false }
	local body = petBody(m, WOOL, Enum.Material.Sand)
	part(m, Vector3.new(1.45, 1.1, 0.12), CFrame.new(0, 0.4, -1.12), FACE, NC)
	petEyes(m, 0.58)
	ellipsoid(m, Vector3.new(0.32, 0.18, 0.08), CFrame.new(0, 0.22, -1.19), rgb(255, 160, 180), NC)
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.65, 0.25, 0.4), CFrame.new(s * 0.98, 0.78, -0.95) * CFrame.Angles(0, 0, math.rad(-s * 20)), FACE, NC)
	end
	-- Puffy cloud wool.
	local puffs = {
		Vector3.new(0, 1.25, -0.95), Vector3.new(-0.7, 1.35, -0.55), Vector3.new(0.7, 1.35, -0.55), Vector3.new(-0.55, 1.42, 0.2),
		Vector3.new(0.55, 1.42, 0.2), Vector3.new(0, 1.45, 0.65), Vector3.new(-1.1, 0.6, 0.3), Vector3.new(1.1, 0.6, 0.3),
		Vector3.new(-1.1, -0.1, -0.35), Vector3.new(1.1, -0.1, -0.35), Vector3.new(-1.1, -0.2, 0.65), Vector3.new(1.1, -0.2, 0.65),
		Vector3.new(0, 0.5, 1.15), Vector3.new(0, -0.2, 1.15),
	}
	for i, p in puffs do
		ball(m, if i % 2 == 0 then 0.95 else 0.82, p, if i % 3 == 0 then C.Snow else WOOL, wool)
	end
	petCaps(m, FACE)
	return finish(m, body)
end

petBuilders.BalloonPig = function()
	local m = newModel("BalloonPig")
	local PINK = rgb(255, 178, 195)
	local DEEP = rgb(240, 120, 150)
	local BALLOON = rgb(90, 180, 255)
	local body = petBody(m, PINK)
	petEyes(m, 0.75)
	disc(m, 0.75, 0.28, CFrame.new(0, 0.3, -1.22), DEEP, NC)
	for _, x in { -0.14, 0.14 } do
		ball(m, 0.15, Vector3.new(x, 0.3, -1.34), rgb(160, 60, 90), NC)
	end
	petCheeks(m, 0.35)
	for _, s in { -1, 1 } do
		spike(m, CFrame.new(s * 0.62, 1.22, -0.45) * CFrame.Angles(math.rad(-40), 0, 0) * CFrame.Angles(0, 0, math.rad(-s * 15)), 0.6, 0.55, 0.12, PINK, NC)
	end
	-- Curly tail.
	local curl = {}
	for i = 0, 6 do
		local a = i * 0.95
		table.insert(curl, Vector3.new(math.cos(a) * 0.18, 0.35 + math.sin(a) * 0.18, 1.15 + i * 0.05))
	end
	tube(m, curl, 0.12, solid(DEEP), NC)
	-- A balloon tied to its back.
	local knot = Vector3.new(1.25, 2.95, 0.85)
	tube(m, { Vector3.new(0.85, 1.3, 0.55), Vector3.new(1.1, 2.1, 0.75), knot }, 0.04, solid(C.White), NC)
	ball(m, 0.2, knot, BALLOON, NC)
	ellipsoid(m, Vector3.new(1.15, 1.35, 1.15), CFrame.new(1.25, 3.6, 0.85), BALLOON, { Reflectance = 0.1, CanCollide = false })
	ball(m, 0.25, Vector3.new(1.02, 3.85, 0.42), C.White, { Transparency = 0.3, CanCollide = false })
	petCaps(m, DEEP)
	return finish(m, body)
end

petBuilders.SkyWhale = function()
	local m = newModel("SkyWhale")
	local BLUE = rgb(110, 170, 240)
	local BELLY = rgb(230, 240, 255)
	local body = petBody(m, BLUE, nil, nil, true)
	petEyes(m, 0.68)
	petCheeks(m, 0.45)
	petSmile(m, 0.2, -1.13, 0.22, rgb(40, 70, 140))
	part(m, Vector3.new(1.9, 0.72, 0.06), CFrame.new(0, -0.32, -1.12), BELLY, NC)
	for i = 0, 2 do
		part(m, Vector3.new(1.6, 0.05, 0.05), CFrame.new(0, -0.15 - i * 0.18, -1.15), rgb(170, 200, 240), NC)
	end
	-- Tail fluke, side flippers and a little water spout.
	taper(m, { Vector3.new(0, 0.3, 1.1), Vector3.new(0, 0.6, 1.6), Vector3.new(0, 1.0, 1.85) }, 0.7, 0.45, solid(BLUE), NC)
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.95, 0.18, 0.55), CFrame.new(s * 0.42, 1.12, 1.95) * CFrame.Angles(0, 0, math.rad(s * 25)), BLUE, NC)
		ellipsoid(m, Vector3.new(0.8, 0.14, 0.5), CFrame.new(s * 1.3, -0.15, -0.3) * CFrame.Angles(0, 0, math.rad(-s * 30)), BLUE, NC)
	end
	local water = { Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false }
	local spout = rgb(170, 225, 255)
	vcyl(m, 0.5, 0.25, CFrame.new(0, 1.55, -0.1), spout, water)
	ball(m, 0.4, Vector3.new(0, 1.95, -0.1), spout, water)
	for _, s in { -1, 1 } do
		ball(m, 0.28, Vector3.new(s * 0.32, 1.85, -0.1), spout, water)
	end
	-- Riding a small cloud instead of feet.
	local cloud = { Material = Enum.Material.Sand, CanCollide = false }
	for i, p in { Vector3.new(-0.6, -0.72, -0.4), Vector3.new(0.6, -0.72, -0.4), Vector3.new(0, -0.68, 0), Vector3.new(-0.6, -0.72, 0.5), Vector3.new(0.6, -0.72, 0.5), Vector3.new(0, -0.75, -0.7) } do
		ball(m, if i % 2 == 0 then 0.95 else 0.85, p, C.White, cloud)
	end
	return finish(m, body)
end

petBuilders.AngelCorgi = function()
	local m = newModel("AngelCorgi")
	local FUR = rgb(235, 150, 70)
	local HALO = rgb(255, 225, 110)
	local body = petBody(m, FUR)
	part(m, Vector3.new(1.4, 0.85, 0.06), CFrame.new(0, -0.25, -1.12), C.White, NC)
	part(m, Vector3.new(0.3, 0.75, 0.06), CFrame.new(0, 0.9, -1.12), C.White, NC)
	petEyes(m, 0.75)
	part(m, Vector3.new(1.0, 0.5, 0.35), CFrame.new(0, 0.32, -1.25), C.White, NC)
	ball(m, 0.3, Vector3.new(0, 0.5, -1.43), C.Black, NC)
	ellipsoid(m, Vector3.new(0.22, 0.25, 0.08), CFrame.new(0.12, 0.05, -1.4), rgb(255, 120, 140), NC)
	petCheeks(m, 0.45)
	petPointyEars(m, FUR, rgb(255, 200, 190), 0.62, 1.2, 0.1, 0.85, 1.0, 12)
	-- Halo, angel wings and a fluffy tail.
	ring(m, CFrame.new(0, 2.5, 0.1) * CFrame.Angles(math.rad(90), 0, 0), 0.55, 0.14, 12, solid(HALO), GLOW)
	petWings(m, C.White, NC, HALO, 0.75, 0.35, 1.4, 3)
	ball(m, 0.55, Vector3.new(0, 0.1, 1.15), C.White, { Material = Enum.Material.Sand, CanCollide = false })
	petCaps(m, C.White)
	petGlow(body, HALO, 9)
	return finish(m, body)
end

petBuilders.ThunderGriffin = function()
	local m = newModel("ThunderGriffin")
	local TAWNY = rgb(205, 155, 80)
	local STORM = rgb(70, 85, 135)
	local BOLT = rgb(255, 230, 60)
	local BEAK = rgb(255, 195, 50)
	local body = petBody(m, TAWNY)
	part(m, Vector3.new(2.24, 0.8, 1.2), CFrame.new(0, 0.92, -0.52), C.White, NC)
	petEyes(m, 0.85)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.4, 0.09, 0.05), CFrame.new(s * 0.45, 1.1, -1.14) * CFrame.Angles(0, 0, math.rad(s * 15)), STORM, NC)
	end
	ball(m, 0.42, Vector3.new(0, 0.6, -1.15), BEAK, NC)
	spike(m, CFrame.new(0, 0.55, -1.2) * CFrame.Angles(math.rad(-115), 0, 0), 0.42, 0.5, 0.3, BEAK, NC)
	petPointyEars(m, C.White, nil, 0.8, 1.25, -0.3, 0.4, 0.55, 35)
	petWings(m, STORM, NC, BOLT, 0.8, 0.3, 1.9, 4)
	-- Lightning bolt across the chest.
	local bolt = CFrame.new(0, -0.25, -1.13)
	part(m, Vector3.new(0.14, 0.42, 0.05), bolt * CFrame.new(0.06, 0.18, 0) * CFrame.Angles(0, 0, math.rad(-25)), BOLT, GLOW)
	part(m, Vector3.new(0.32, 0.1, 0.05), bolt, BOLT, GLOW)
	part(m, Vector3.new(0.14, 0.42, 0.05), bolt * CFrame.new(-0.06, -0.18, 0) * CFrame.Angles(0, 0, math.rad(-25)), BOLT, GLOW)
	-- Lion tail with a storm tuft.
	taper(m, { Vector3.new(0, -0.1, 1.1), Vector3.new(0, -0.3, 1.6), Vector3.new(0.1, 0.1, 2.0), Vector3.new(0.15, 0.55, 2.1) }, 0.2, 0.2, solid(TAWNY), NC)
	ball(m, 0.5, Vector3.new(0.15, 0.7, 2.1), STORM, NC)
	petCaps(m, BEAK)
	petGlow(body, BOLT, 10)
	return finish(m, body)
end

--------------------------------------------------------------------------------
-- Cosmic Egg pets.
--------------------------------------------------------------------------------

petBuilders.AstroPup = function()
	local m = newModel("AstroPup")
	local FUR = rgb(225, 180, 120)
	local SUIT = rgb(240, 242, 248)
	local metal = { Material = Enum.Material.Metal, Reflectance = 0.1, CanCollide = false }
	local body = petBody(m, FUR)
	petEyes(m, 0.75)
	part(m, Vector3.new(0.85, 0.5, 0.3), CFrame.new(0, 0.32, -1.18), rgb(245, 215, 170), NC)
	ball(m, 0.32, Vector3.new(0, 0.47, -1.34), C.DarkBrown, NC)
	petCheeks(m, 0.4)
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.3, 0.9, 0.6), CFrame.new(s * 1.18, 0.7, -0.4) * CFrame.Angles(0, 0, math.rad(s * 10)), rgb(160, 100, 55), NC)
	end
	-- Space suit with a mission badge, boots, helmet bubble and antenna.
	part(m, Vector3.new(2.28, 0.78, 2.28), CFrame.new(0, -0.32, 0), SUIT, NC)
	disc(m, 0.45, 0.06, CFrame.new(-0.45, -0.3, -1.15), rgb(60, 110, 230), NC)
	twinkle(m, CFrame.new(-0.45, -0.3, -1.19), 0.3, C.White, GLOW)
	part(m, Vector3.new(0.5, 0.16, 0.06), CFrame.new(0.42, -0.25, -1.15), C.Red, NC)
	petCaps(m, rgb(150, 155, 170), metal)
	ball(m, 3.5, Vector3.new(0, 0.6, 0), rgb(200, 230, 255), { Material = Enum.Material.Glass, Transparency = 0.72, Reflectance = 0.1, CanCollide = false })
	ring(m, CFrame.new(0, -0.2, 0) * CFrame.Angles(math.rad(90), 0, 0), 1.56, 0.26, 16, solid(rgb(175, 180, 195)), metal)
	tube(m, { Vector3.new(0.6, 2.15, 0.3), Vector3.new(0.75, 2.75, 0.35) }, 0.08, solid(rgb(160, 165, 180)), metal)
	ball(m, 0.24, Vector3.new(0.75, 2.8, 0.35), C.Red, GLOW)
	return finish(m, body)
end

petBuilders.MoonBunny = function()
	local m = newModel("MoonBunny")
	local FUR = rgb(220, 220, 240)
	local CRATER = rgb(185, 185, 215)
	local MOON = rgb(255, 240, 150)
	local body = petBody(m, FUR)
	petLongEars(m, FUR, rgb(255, 190, 210), 0.5, 1.35, 10)
	petEyes(m, 0.65)
	petCheeks(m, 0.4)
	ball(m, 0.22, Vector3.new(0, 0.38, -1.15), rgb(255, 140, 170), NC)
	part(m, Vector3.new(0.22, 0.16, 0.05), CFrame.new(0, 0.18, -1.12), C.White, NC)
	-- Glowing crescent moon on the forehead.
	tube(m, arc(Vector3.new(0, 1.03, -1.14), 0.18, math.rad(60), math.rad(300), 5), 0.11, solid(MOON), GLOW)
	-- Moon craters on the sides and top.
	for _, s in { -1, 1 } do
		disc(m, 0.5, 0.05, CFrame.new(s * 1.11, 0.6, 0.4) * CFrame.Angles(0, math.pi / 2, 0), CRATER, NC)
		disc(m, 0.32, 0.05, CFrame.new(s * 1.11, -0.15, -0.3) * CFrame.Angles(0, math.pi / 2, 0), CRATER, NC)
	end
	disc(m, 0.45, 0.05, CFrame.new(0.4, 1.31, 0.6) * CFrame.Angles(math.rad(90), 0, 0), CRATER, NC)
	disc(m, 0.3, 0.05, CFrame.new(-0.45, 1.31, -0.4) * CFrame.Angles(math.rad(90), 0, 0), CRATER, NC)
	ball(m, 0.6, Vector3.new(0, -0.1, 1.15), C.White, { Material = Enum.Material.Sand, CanCollide = false })
	petCaps(m, rgb(200, 200, 225))
	return finish(m, body)
end

petBuilders.AlienBlob = function()
	local m = newModel("AlienBlob")
	local JELLY = rgb(120, 235, 140)
	local jelly = { Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false }
	local body = petBody(m, JELLY, Enum.Material.Glass, 0.25, true)
	-- Jelly puddle and drips instead of feet, with a glowing core.
	ellipsoid(m, Vector3.new(2.7, 0.45, 2.7), CFrame.new(0, -0.85, 0), JELLY, jelly)
	for _, p in { Vector3.new(-0.75, -0.45, -1.1), Vector3.new(0.85, -0.5, -1.1), Vector3.new(1.1, -0.45, 0.5), Vector3.new(-1.1, -0.4, 0.3) } do
		ellipsoid(m, Vector3.new(0.4, 0.6, 0.4), CFrame.new(p), JELLY, jelly)
	end
	local core = ball(m, 0.8, Vector3.new(0, 0.2, 0.2), rgb(230, 255, 120), GLOW)
	light(core, JELLY, 6, 1)
	for _, p in { Vector3.new(0.5, 0.9, 0.5), Vector3.new(-0.6, -0.2, 0.6), Vector3.new(0.6, -0.3, -0.3) } do
		ball(m, 0.18, p, C.White, { Transparency = 0.3, CanCollide = false })
	end
	-- Three eyes, a smile and two antennae.
	ball(m, 0.62, Vector3.new(0, 0.82, -1.08), C.White, NC)
	ball(m, 0.32, Vector3.new(0, 0.82, -1.33), C.Black, NC)
	ball(m, 0.11, Vector3.new(0.07, 0.9, -1.47), C.White, NC)
	for _, s in { -1, 1 } do
		ball(m, 0.4, Vector3.new(s * 0.66, 0.55, -1.08), C.White, NC)
		ball(m, 0.2, Vector3.new(s * 0.66, 0.55, -1.26), C.Black, NC)
		ball(m, 0.07, Vector3.new(s * 0.66 + 0.04, 0.6, -1.35), C.White, NC)
		local tip = Vector3.new(s * 0.75, 2.0, -0.15)
		tube(m, { Vector3.new(s * 0.4, 1.25, 0), Vector3.new(s * 0.55, 1.7, -0.05), tip }, 0.1, solid(JELLY), NC)
		ball(m, 0.3, tip, rgb(255, 100, 220), GLOW)
	end
	petSmile(m, 0.12, -1.12, 0.22, rgb(30, 110, 60))
	return finish(m, body)
end

petBuilders.CometCat = function()
	local m = newModel("CometCat")
	local NAVY = rgb(40, 50, 115)
	local GOLD = rgb(255, 215, 80)
	local LIGHT = rgb(225, 230, 255)
	local body = petBody(m, NAVY)
	petPointyEars(m, NAVY, rgb(255, 150, 190), 0.62, 1.2, 0.1, 0.75, 0.85, 14)
	part(m, Vector3.new(1.1, 0.5, 0.3), CFrame.new(0, 0.25, -1.18), LIGHT, NC)
	ellipsoid(m, Vector3.new(0.24, 0.16, 0.1), CFrame.new(0, 0.45, -1.33), rgb(255, 130, 170), NC)
	for _, s in { -1, 1 } do
		ball(m, 0.4, Vector3.new(s * 0.45, 0.78, -1.1), GOLD, GLOW)
		part(m, Vector3.new(0.09, 0.26, 0.06), CFrame.new(s * 0.45, 0.78, -1.29), C.Black, NC)
		ball(m, 0.1, Vector3.new(s * 0.45 + 0.1, 0.87, -1.27), C.White, NC)
		for k = 0, 1 do
			part(m, Vector3.new(0.5, 0.04, 0.04), CFrame.new(s * 0.82, 0.32 + k * 0.12, -1.15) * CFrame.Angles(0, 0, math.rad(s * (k == 0 and -8 or 8))), LIGHT, NC)
		end
		for _, p in { Vector2.new(0.5, 0.35), Vector2.new(-0.1, -0.4) } do
			twinkle(m, CFrame.new(s * 1.12, p.X, p.Y) * CFrame.Angles(0, math.pi / 2, 0), 0.3, C.White, GLOW)
		end
	end
	star(m, CFrame.new(0, 1.08, -1.13), 0.25, 0.06, GOLD, GLOW)
	-- Comet tail: a navy tail ending in a blazing comet.
	taper(m, { Vector3.new(0, 0.1, 1.1), Vector3.new(0, 0.45, 1.6), Vector3.new(0, 1.0, 1.85) }, 0.35, 0.35, solid(NAVY), NC)
	ball(m, 0.75, Vector3.new(0, 1.42, 1.9), rgb(255, 230, 110), GLOW)
	ball(m, 0.6, Vector3.new(0, 1.62, 2.35), rgb(255, 170, 60), { Material = NEON, Transparency = 0.2, CanCollide = false })
	ball(m, 0.42, Vector3.new(0, 1.78, 2.75), rgb(255, 110, 50), { Material = NEON, Transparency = 0.4, CanCollide = false })
	ball(m, 0.25, Vector3.new(0, 1.88, 3.05), rgb(255, 110, 50), { Material = NEON, Transparency = 0.55, CanCollide = false })
	petCaps(m, LIGHT)
	petGlow(body, rgb(255, 190, 90), 9)
	return finish(m, body)
end

petBuilders.NebulaDragon = function()
	local m = newModel("NebulaDragon")
	local PURPLE = rgb(90, 50, 165)
	local LAV = rgb(150, 100, 220)
	local PINK = rgb(255, 110, 200)
	local BLUE = rgb(90, 180, 255)
	local GOLD = rgb(255, 225, 110)
	local nebula = { Material = NEON, Transparency = 0.35, CanCollide = false }
	local body = petBody(m, PURPLE)
	-- Nebula clouds and stars across the sides.
	for _, s in { -1, 1 } do
		ellipsoid(m, Vector3.new(0.06, 0.8, 1.1), CFrame.new(s * 1.11, 0.45, 0.25) * CFrame.Angles(math.rad(30), 0, 0), PINK, nebula)
		ellipsoid(m, Vector3.new(0.06, 0.55, 0.8), CFrame.new(s * 1.115, -0.2, -0.35) * CFrame.Angles(math.rad(-20), 0, 0), BLUE, nebula)
		ball(m, 0.1, Vector3.new(s * 1.13, 0.9, -0.5), C.White, GLOW)
		ball(m, 0.1, Vector3.new(s * 1.13, -0.3, 0.6), C.White, GLOW)
	end
	petEyes(m, 0.78, GOLD)
	part(m, Vector3.new(1.0, 0.5, 0.45), CFrame.new(0, 0.28, -1.25), LAV, NC)
	for _, s in { -1, 1 } do
		ball(m, 0.12, Vector3.new(s * 0.22, 0.4, -1.48), PINK, GLOW)
		taper(m, { Vector3.new(s * 0.45, 1.25, 0), Vector3.new(s * 0.6, 1.7, 0.15), Vector3.new(s * 0.55, 2.05, 0.5) }, 0.28, 0.18, solid(rgb(225, 210, 255)), NC)
	end
	petWings(m, rgb(150, 90, 255), { Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false }, PINK, 0.85, 0.3, 1.8, 3)
	crystal(m, CFrame.new(0, 1.28, 0.45) * CFrame.Angles(math.rad(25), 0, 0), 0.4, 0.6, BLUE, GLOW)
	-- Tail tipped with a golden star.
	taper(m, { Vector3.new(0, -0.2, 1.1), Vector3.new(0, -0.4, 1.6), Vector3.new(0.2, -0.4, 2.05), Vector3.new(0.4, -0.2, 2.35) }, 0.42, 0.24, solid(PURPLE), NC)
	star(m, CFrame.new(0.5, -0.05, 2.5) * CFrame.Angles(0, math.rad(-45), 0), 0.42, 0.12, GOLD, GLOW)
	petCaps(m, LAV)
	petGlow(body, rgb(200, 130, 255), 10)
	return finish(m, body)
end

petBuilders.StarReindeer = function()
	local m = newModel("StarReindeer")
	local COAT = rgb(232, 236, 255)
	local MUZZLE = rgb(200, 195, 245)
	local GOLD = rgb(255, 215, 90)
	local CYAN = rgb(90, 215, 255)
	local ANTLER = rgb(255, 200, 70)
	local VIOLET = rgb(120, 70, 200)
	local foil = { Material = Enum.Material.Foil, Reflectance = 0.2, CanCollide = false }
	local body = petBody(m, COAT)
	body.Reflectance = 0.08
	petEyes(m, 0.7, rgb(40, 40, 110))
	part(m, Vector3.new(1.2, 0.72, 0.25), CFrame.new(0, 0.12, -1.1), MUZZLE, NC)
	local nose = star(m, CFrame.new(0, 0.2, -1.27), 0.3, 0.12, GOLD, GLOW)
	light(nose, GOLD, 8, 2)
	-- Glowing antlers tipped with stars, and ears.
	for _, s in { -1, 1 } do
		local x = s * 0.6
		tube(m, { Vector3.new(x, 1.25, 0), Vector3.new(x * 1.15, 1.9, 0), Vector3.new(x * 1.6, 2.45, 0.1) }, 0.2, solid(ANTLER), GLOW)
		tube(m, { Vector3.new(x * 1.15, 1.9, 0), Vector3.new(x * 0.8, 2.4, 0) }, 0.16, solid(ANTLER), GLOW)
		tube(m, { Vector3.new(x * 1.35, 2.15, 0.05), Vector3.new(x * 1.95, 2.3, 0.05) }, 0.14, solid(ANTLER), GLOW)
		twinkle(m, CFrame.new(x * 1.6, 2.58, 0.1), 0.42, CYAN, GLOW)
		ball(m, 0.14, Vector3.new(x * 0.8, 2.45, 0), CYAN, GLOW)
		part(m, Vector3.new(0.55, 0.3, 0.18), CFrame.new(x * 1.95, 1.0, 0) * CFrame.Angles(0, 0, math.rad(s * -20)), COAT, NC)
		part(m, Vector3.new(0.35, 0.2, 0.2), CFrame.new(x * 1.9, 1.0, -0.06) * CFrame.Angles(0, 0, math.rad(s * -20)), rgb(230, 170, 200), NC)
	end
	-- Violet collar with golden bells.
	part(m, Vector3.new(2.26, 0.2, 2.26), CFrame.new(0, -0.42, 0), VIOLET, NC)
	for _, x in { -0.45, 0, 0.45 } do
		ball(m, 0.28, Vector3.new(x, -0.6, -1.18), GOLD, foil)
	end
	-- Constellations on each flank.
	for _, s in { -1, 1 } do
		local pts = { Vector3.new(s * 1.13, 0.75, 0.55), Vector3.new(s * 1.13, 0.25, 0.05), Vector3.new(s * 1.13, 0.05, 0.7) }
		for i, p in pts do
			ball(m, if i == 1 then 0.2 else 0.15, p, GOLD, GLOW)
		end
		for i = 1, 2 do
			local a, b = pts[i], pts[i + 1]
			part(m, Vector3.new(0.03, 0.03, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rgb(200, 210, 255), GLOW)
		end
	end
	-- Star tail.
	twinkle(m, CFrame.new(0, 0.6, 1.2) * CFrame.Angles(0, 0, math.rad(45)), 0.5, GOLD, GLOW)
	petCaps(m, GOLD, foil)
	petGlow(body, GOLD, 12)
	return finish(m, body)
end

function ModelFactory.Pet(id: string): Model
	local builder = petBuilders[id] or petBuilders.Reindeer
	return builder()
end

--------------------------------------------------------------------------------
-- Eggs (hatch animation, shop icon, zone displays). One builder for every egg:
-- the colour scheme comes from the def, and each egg id adds its own decoration.
-- The model keeps the name "HolidayEgg" for older callers.
--------------------------------------------------------------------------------

export type EggDef = { Shell: Color3, Band: Color3, Accent: Color3, Id: string? }

-- CFrame on the egg shell (3x4x3 ellipsoid) at height y and angle a, pushed `out`
-- along the surface normal. LookVector points outward, so XY is the tangent plane.
local function eggSurface(y: number, a: number, out: number): CFrame
	local r = 1.5 * math.sqrt(math.max(0, 1 - (y / 2) ^ 2))
	local p = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
	local n = Vector3.new(p.X / 2.25, p.Y / 4, p.Z / 2.25).Unit
	return CFrame.lookAt(p + n * out, p + n * (out + 1))
end

function ModelFactory.Egg(def: EggDef?): Model
	local d: EggDef = def or { Id = "Holiday", Shell = C.Red, Band = C.Green, Accent = C.Gold }
	local id = d.Id or "Holiday"
	local m = newModel("HolidayEgg")
	if d.Id then
		m:SetAttribute("EggId", d.Id)
	end
	local shell = ellipsoid(m, Vector3.new(3, 4, 3), CFrame.new(), d.Shell, { Name = "Shell", CanCollide = false })
	shell.Reflectance = 0.08
	local glow: PartOpts = { Material = NEON, CanCollide = false }
	local function band(y: number, color: Color3, h: number, opts: PartOpts?)
		local r = 1.5 * math.sqrt(math.max(0, 1 - (y / 2) ^ 2))
		vcyl(m, h, r * 2 + 0.06, CFrame.new(0, y, 0), color, opts or NC)
	end

	if id == "Toy" then
		local metal = { Material = Enum.Material.Metal, Reflectance = 0.15, CanCollide = false }
		band(0, d.Band, 0.55)
		band(0.34, d.Accent, 0.12)
		band(-0.34, d.Accent, 0.12)
		-- Bolt heads round the band, polka dots, and a little cog on top.
		for i = 0, 9 do
			local cf = eggSurface(0, i / 10 * math.pi * 2, 0.04)
			disc(m, 0.28, 0.14, cf, rgb(200, 205, 215), metal)
			part(m, Vector3.new(0.2, 0.05, 0.03), cf * CFrame.new(0, 0, -0.08), rgb(90, 95, 110), NC)
		end
		for i = 0, 7 do
			local y = if i % 2 == 0 then 0.95 else -0.95
			disc(m, 0.5, 0.05, eggSurface(y, i / 8 * math.pi * 2 + math.pi / 8, 0.01), if i % 2 == 0 then d.Accent else C.White, NC)
		end
		vcyl(m, 0.25, 0.25, CFrame.new(0, 1.95, 0), d.Band, metal)
		vcyl(m, 0.2, 0.9, CFrame.new(0, 2.08, 0), d.Band, metal)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			part(m, Vector3.new(0.22, 0.2, 0.22), CFrame.new(math.cos(a) * 0.48, 2.08, math.sin(a) * 0.48) * CFrame.Angles(0, -a, 0), d.Band, metal)
		end
		vcyl(m, 0.3, 0.3, CFrame.new(0, 2.15, 0), d.Accent, metal)
	elseif id == "Frost" then
		shell.Material = Enum.Material.Glass
		shell.Transparency = 0.05
		shell.Reflectance = 0.2
		local ice = { Material = Enum.Material.Ice, Transparency = 0.15, CanCollide = false }
		band(0, d.Band, 0.5, { Material = Enum.Material.Ice, CanCollide = false })
		band(0.32, d.Accent, 0.08, glow)
		band(-0.32, d.Accent, 0.08, glow)
		-- A crown of ice crystals, one on top, and glowing snowflakes.
		for i = 0, 5 do
			local cf = eggSurface(1.15, i / 6 * math.pi * 2, -0.05) * CFrame.Angles(-math.pi / 2, 0, 0)
			crystal(m, cf, 0.36, 0.6, rgb(200, 245, 255), ice)
		end
		crystal(m, CFrame.new(0, 1.85, 0), 0.42, 0.75, rgb(200, 245, 255), ice)
		for i = 0, 7 do
			local y = if i % 2 == 0 then 0.72 else -0.9
			snowflake(m, eggSurface(y, i / 8 * math.pi * 2 + 0.3, 0.02), 0.5, C.White, glow)
		end
	elseif id == "Candy" then
		band(0, d.Band, 0.45)
		band(0.27, d.Accent, 0.1)
		band(-0.27, d.Accent, 0.1)
		-- A candy swirl winding round each half of the shell.
		for _, half in { -1, 1 } do
			local pts = {}
			for i = 0, 12 do
				local t = i / 12
				local y = half * (0.4 + t * 1.3)
				local cf = eggSurface(y, t * math.pi * 2.6 + (if half > 0 then 0 else math.pi), 0.03)
				table.insert(pts, cf.Position)
			end
			tube(m, pts, 0.22, solid(d.Accent), NC)
		end
		for i = 0, 9 do
			local y = (i % 5) * 0.32 - 0.6 + (if i < 5 then 0.95 else -0.95) * 0.5
			local cf = eggSurface(y, i * 2.1, 0.03) * CFrame.Angles(0, 0, i * 0.9)
			part(m, Vector3.new(0.24, 0.07, 0.07), cf, BULB_COLORS[i % 5 + 1], NC)
		end
		ellipsoid(m, Vector3.new(0.95, 0.42, 0.95), CFrame.new(0, 1.92, 0), C.White, NC)
		ball(m, 0.38, Vector3.new(0, 2.18, 0), C.Red, { Reflectance = 0.15, CanCollide = false })
	elseif id == "Cloud" then
		band(0, d.Band, 0.5)
		local wool = { Material = Enum.Material.Sand, CanCollide = false }
		for i = 0, 9 do
			ball(m, 0.18, eggSurface(0, i / 10 * math.pi * 2, 0.04).Position, d.Accent, glow)
		end
		-- Puffy cloud round the base, a puff on top and two little wings.
		for i = 0, 9 do
			ball(m, if i % 2 == 0 then 0.82 else 0.7, eggSurface(-1.05, i / 10 * math.pi * 2, 0).Position, C.White, wool)
		end
		ball(m, 0.6, Vector3.new(0, 1.9, 0), C.White, wool)
		for i = 0, 2 do
			ball(m, 0.5, eggSurface(1.6, i / 3 * math.pi * 2, 0).Position, C.White, wool)
		end
		for _, s in { -1, 1 } do
			local pivot = CFrame.new(s * 1.35, 0.6, 0.25) * CFrame.Angles(0, math.rad(-s * 20), 0)
			for k = 0, 2 do
				local l = 0.85 - k * 0.15
				local cf = pivot * CFrame.Angles(0, 0, s * math.rad(38 - k * 26)) * CFrame.new(s * l / 2, 0, k * 0.05)
				part(m, Vector3.new(l, 0.3, 0.08), cf, C.White, NC)
				part(m, Vector3.new(0.25, 0.32, 0.1), cf * CFrame.new(s * (l / 2 - 0.12), 0, 0), d.Accent, NC)
			end
		end
	elseif id == "Cosmic" then
		shell.Reflectance = 0.15
		band(0, d.Band, 0.18, glow)
		-- Tilted planetary ring, twinkling stars and a star on top.
		ring(m, CFrame.Angles(0, 0, math.rad(18)) * CFrame.Angles(math.rad(90), 0, 0), 1.8, 0.14, 24, function(i)
			return if i % 3 == 0 then d.Accent else d.Band
		end, { Material = NEON, Transparency = 0.15, CanCollide = false })
		for i = 0, 9 do
			local y = ((i * 7) % 10) / 10 * 2.6 - 1.4
			twinkle(m, eggSurface(y, i * 2.4, 0.02) * CFrame.Angles(0, 0, math.rad(i * 20)), if i % 2 == 0 then 0.42 else 0.3, d.Accent, glow)
		end
		for i = 0, 7 do
			ball(m, 0.1, eggSurface(((i * 3) % 8) / 8 * 2.8 - 1.4, i * 1.3 + 0.7, 0.02).Position, C.White, glow)
		end
		star(m, CFrame.new(0, 2.15, 0), 0.38, 0.14, d.Accent, glow)
	else
		-- Holiday: green band with gold trim, white rings, dots and studs.
		band(0, d.Band, 0.55)
		band(0.34, d.Accent, 0.13)
		band(-0.34, d.Accent, 0.13)
		band(1.15, C.White, 0.2)
		band(-1.15, C.White, 0.2)
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			ball(m, 0.22, Vector3.new(math.cos(a) * 1.53, 0, math.sin(a) * 1.53), C.White, NC)
			local a2 = a + math.pi / 12
			local y = if i % 2 == 0 then 0.75 else -0.75
			local r = 1.5 * math.sqrt(1 - (y / 2) ^ 2)
			ball(m, 0.18, Vector3.new(math.cos(a2) * r, y, math.sin(a2) * r), d.Accent, glow)
		end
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
