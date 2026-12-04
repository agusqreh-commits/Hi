-- Builds the whole world with WorldBuilder under Lune (engine methods stubbed) and
-- exports parts near each launch area as JSON for index.html.
-- Usage: lune run world.luau <north-pole-yeet/src> <outDir>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local process = require("@lune/process")
local SRC = process.args[1] .. "/"
local OUT = process.args[2]

local function pivotOf(m)
  local pp = m.PrimaryPart
  if pp then return pp.CFrame * pp.PivotOffset end
  return m.WorldPivot
end
roblox.implementMethod("Model", "GetPivot", function(m) return pivotOf(m) end)
roblox.implementMethod("Model", "PivotTo", function(m, target)
  local delta = target * pivotOf(m):Inverse()
  for _, d in m:GetDescendants() do
    if d:IsA("BasePart") then d.CFrame = delta * d.CFrame end
  end
  if not m.PrimaryPart then m.WorldPivot = target end
end)
roblox.implementMethod("Model", "ScaleTo", function(m, s)
  local cur = m:GetAttribute("_scale") or 1
  local f = s / cur
  local p = pivotOf(m)
  for _, d in m:GetDescendants() do
    if d:IsA("BasePart") then
      local rel = p:ToObjectSpace(d.CFrame)
      d.CFrame = p * (CFrame.new(rel.Position * f) * rel.Rotation)
      d.Size = d.Size * f
    end
  end
  m:SetAttribute("_scale", s)
end)

-- Minimal Random (Lune has none).
local Random = {}
Random.__index = Random
function Random.new(seed) return setmetatable({ s = (seed or 1) % 2147483647 }, Random) end
function Random:NextNumber(a, b)
  self.s = (self.s * 48271) % 2147483647
  local r = self.s / 2147483647
  if a then return a + (b - a) * r end
  return r
end
function Random:NextInteger(a, b) return math.floor(self:NextNumber(a, b + 1 - 1e-9)) end

local baseEnv = {
  Instance = roblox.Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
  UDim2 = roblox.UDim2, UDim = roblox.UDim, Vector2 = roblox.Vector2, ColorSequence = roblox.ColorSequence,
  ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, NumberSequence = roblox.NumberSequence,
  NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange, Random = Random,
}
local function load(path, extra)
  local env = extra or {}
  for k, v in baseEnv do if env[k] == nil then env[k] = v end end
  setmetatable(env, { __index = _G })
  return luau.load(fs.readFile(path), { environment = env })()
end
local Config = load(SRC .. "shared/Config.luau")
local MF = load(SRC .. "shared/ModelFactory.luau")
local Shared = { Config = Config, ModelFactory = MF }
local workspaceFolder = roblox.Instance.new("Folder")
local stubs = {
  ReplicatedStorage = { WaitForChild = function() return Shared end },
  CollectionService = { AddTag = function() end },
}
local WB = load(SRC .. "server/WorldBuilder.luau", {
  game = { GetService = function(_, n) return stubs[n] end },
  workspace = workspaceFolder,
  require = function(x) return x end,
})
local world = WB.Build()
print("pads", #world.Pads, "rings", #world.Rings, "sensors", #world.Sensors)

local function r(x) return math.floor(x * 100 + 0.5) / 100 end
local regions = {
  village = Vector3.new(0, 12, -8), villagewide = Vector3.new(0, 0, 400), workshopwide = Vector3.new(4000, 0, 500), glacierwide = Vector3.new(8000, 0, 500), workshop = Vector3.new(4000, 0, -5), glacier = Vector3.new(8000, 120, -40),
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
