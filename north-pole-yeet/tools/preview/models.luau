-- Exports every ModelFactory model as JSON for index.html.
-- Usage: lune run models.luau <ModelFactory.luau> <out.json>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local src = process.args[1]
local out = process.args[2]
local env = setmetatable({
  Instance = roblox.Instance, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3,
  Enum = roblox.Enum, UDim2 = roblox.UDim2, UDim = roblox.UDim, Vector2 = roblox.Vector2,
  ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
  NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
}, { __index = _G })
local MF = luau.load(fs.readFile(src), { environment = env })()
local C = MF.Colors
local builds = {
  { "Snowball", function() return MF.Throwable("Snowball") end },
  { "Present", function() return MF.Throwable("Present") end },
  { "CandyCane", function() return MF.Throwable("CandyCane") end },
  { "Bauble", function() return MF.Throwable("Bauble") end },
  { "Gingerbread", function() return MF.Throwable("Gingerbread") end },
  { "Sleigh", function() return MF.Throwable("Sleigh") end },
  { "Reindeer", function() return MF.Pet("Reindeer") end },
  { "Puppy", function() return MF.Pet("Puppy") end },
  { "Penguin", function() return MF.Pet("Penguin") end },
  { "IceDragon", function() return MF.Pet("IceDragon") end },
  { "Egg", MF.Egg },
  { "SantaCoach", MF.SantaCoach },
  { "WorkshopElf", MF.WorkshopElf },
  { "Snowman", MF.Snowman },
  { "YetiBoss", MF.YetiBoss },
  { "PineTree", function() return MF.PineTree(26) end },
  { "Gift", function() return MF.Gift(4, C.Red, C.Gold) end },
  { "CandyFence", function() return MF.CandyFence(24) end },
  { "Chimney", MF.Chimney },
  { "Cottage", function() return MF.Cottage(24, 18, C.Ginger, C.Red) end },
  { "DistanceArch", function() return MF.DistanceArch("100m", 60) end },
  { "LaunchPad", function() return MF.LaunchPad(10) end },
  { "TargetRing", function() return MF.TargetRing(9, 3) end },
  { "Conveyor", function() return MF.Conveyor(40, 10) end },
  { "Gear", function() return MF.Gear(12, 4, roblox.Color3.fromRGB(170, 110, 60)) end },
  { "PeppermintTorch", MF.PeppermintTorch },
  { "Portal", function() return MF.Portal("TOY WORKSHOP", C.Gold) end },
}
local function r(x) return math.floor(x * 1000 + 0.5) / 1000 end
local result = {}
for _, b in builds do
  local ok, model = pcall(b[2])
  if not ok then print("FAIL", b[1], model) continue end
  local parts = {}
  for _, d in model:GetDescendants() do
    if d:IsA("BasePart") and d.Transparency < 1 then
      local cf = d.CFrame
      local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
      local shape = d.ClassName
      if d:IsA("Part") then shape = d.Shape.Name end
      local mesh = d:FindFirstChildOfClass("SpecialMesh")
      if mesh then shape = "Mesh" .. mesh.MeshType.Name end
      local light = d:FindFirstChildOfClass("PointLight")
      table.insert(parts, { s = shape, z = { r(d.Size.X), r(d.Size.Y), r(d.Size.Z) },
        c = { r(x), r(y), r(z), r(r00), r(r01), r(r02), r(r10), r(r11), r(r12), r(r20), r(r21), r(r22) },
        col = { math.floor(d.Color.R * 255), math.floor(d.Color.G * 255), math.floor(d.Color.B * 255) },
        m = d.Material.Name, t = r(d.Transparency), rf = r(d.Reflectance), l = light ~= nil })
    end
  end
  table.insert(result, { name = b[1], parts = parts })
  print(b[1], #parts)
end
fs.writeFile(out, require("@lune/serde").encode("json", result))
