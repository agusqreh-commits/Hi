-- Builds the whole world with WorldBuilder under Lune (engine methods stubbed) and
-- exports parts near each launch area as JSON for index.html.
-- Usage: lune run world.luau <north-pole-yeet/src> <outDir>
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3 = roblox.Vector3
local process = require("@lune/process")
local built = require("../lib/buildWorld")(process.args[1])
local OUT = process.args[2]

local world = built.World
print("pads", #world.Pads, "rings", #world.Rings, "sensors", #world.Sensors)

local function r(x) return math.floor(x * 100 + 0.5) / 100 end
local regions = {
  village = Vector3.new(0, 12, -8), villagewide = Vector3.new(0, 0, 400), workshopwide = Vector3.new(4000, 0, 500), glacierwide = Vector3.new(8000, 0, 500), workshop = Vector3.new(4000, 0, -5), glacier = Vector3.new(8000, 120, -40),
  candywide = Vector3.new(12000, 0, 500), candy = Vector3.new(12000, 14, -8), skywide = Vector3.new(16000, 0, 500), sky = Vector3.new(16000, 41, -8), galaxywide = Vector3.new(20000, 0, 500), galaxy = Vector3.new(20000, 20, -8),
}
local total = 0
for name, center in regions do
  local parts = {}
  for _, d in world.Root:GetDescendants() do
    if d:IsA("BasePart") and d.Transparency < 1 and (d.CFrame.Position - center).Magnitude < (if string.find(name, "wide") then 2200 else 90) and (string.find(name, "wide") ~= nil or math.max(d.Size.X, d.Size.Y, d.Size.Z) < 400) then
      local x, y, z, a, b, c, e, f, g, h, i, j = d.CFrame:GetComponents()
      local shape = if d:IsA("Part") then d.Shape.Name else d.ClassName
      local mesh = d:FindFirstChildOfClass("SpecialMesh")
      if mesh then shape = "Mesh" .. mesh.MeshType.Name end
      table.insert(parts, { s = shape, z = { r(d.Size.X), r(d.Size.Y), r(d.Size.Z) }, c = { r(x), r(y), r(z), r(a), r(b), r(c), r(e), r(f), r(g), r(h), r(i), r(j) },
        col = { math.floor(d.Color.R * 255), math.floor(d.Color.G * 255), math.floor(d.Color.B * 255) }, m = d.Material.Name, t = r(d.Transparency) })
    end
  end
  total += #parts
  fs.writeFile(OUT .. "/world_" .. name .. ".json", serde.encode("json", { { name = name, parts = parts } }))
  print(name, #parts)
end
local count = 0
for _, d in world.Root:GetDescendants() do if d:IsA("BasePart") then count += 1 end end
print("total world parts", count)
