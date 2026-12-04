-- Builds the game's world under Lune with the few engine methods WorldBuilder
-- needs stubbed. Shared by the preview exporter and the offline self-test.
-- Usage: local World = require("../lib/buildWorld")(srcDir)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

return function(SRC: string)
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
  local Config = load(SRC .. "/shared/Config.luau")
  local MF = load(SRC .. "/shared/ModelFactory.luau")
  local Shared = { Config = Config, ModelFactory = MF }
  local workspaceFolder = roblox.Instance.new("Folder")
  local stubs = {
    ReplicatedStorage = { WaitForChild = function() return Shared end },
    CollectionService = { AddTag = function() end },
  }
  local gameStub = { GetService = function(_, n) return stubs[n] end }
  local EZ = load(SRC .. "/server/ExpansionZones.luau", {
    game = gameStub, workspace = workspaceFolder,
    script = { Parent = { WorldTypes = {} } },
    require = function(x) return x end,
  })
  local WB = load(SRC .. "/server/WorldBuilder.luau", {
    script = { Parent = { ExpansionZones = EZ, WorldTypes = {} } },
    game = { GetService = function(_, n) return stubs[n] end },
    workspace = workspaceFolder,
    require = function(x) return x end,
  })
  local Formulas = load(SRC .. "/shared/Formulas.luau", {
    script = { Parent = { Config = Config } },
    require = function(x) return x end,
  })
  return { Config = Config, ModelFactory = MF, Formulas = Formulas, WorldBuilder = WB, World = WB.Build() }
end
