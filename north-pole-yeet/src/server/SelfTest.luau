--!strict
-- Studio-only automatic playtest. A few seconds after Play it:
--   * checks every zone has its pad, spawn ground, rings, targets and prompts;
--   * throws every throwable from every launch pad (starter stats, full charge)
--     plus one fully-upgraded Golden Sleigh per zone, using the real projectile
--     code, and checks each one flies the predicted distance, lands, and stops;
--   * samples the runway to make sure there is ground all the way out.
-- Results print to Output as PASS / WARN / FAIL lines and are copied into
-- ReplicatedStorage.SelfTestReport so the QA tour can show them on screen.
-- Set the Workspace attribute "SkipSelfTest" to true to turn it off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local DataManager = require(script.Parent.DataManager)
local ThrowService = require(script.Parent.ThrowService)
local WorldBuilder = require(script.Parent.WorldBuilder)

local SelfTest = {}

type Line = { Level: string, Text: string }

local lines: { Line } = {}
local function report(level: string, text: string)
	table.insert(lines, { Level = level, Text = text })
	local message = string.format("[SelfTest] %s  %s", level, text)
	if level == "FAIL" then
		warn(message)
	else
		print(message)
	end
end

local function check(ok: boolean, passText: string, failText: string?, level: string?)
	if ok then
		report("PASS", passText)
	else
		report(level or "FAIL", failText or passText)
	end
end

-- Ballistic horizontal range from height h0 down to groundY.
local function predictRange(speed: number, direction: Vector3, h0: number, groundY: number, gravity: number): number
	local vy = direction.Y * speed
	local vx = Vector3.new(direction.X, 0, direction.Z).Magnitude * speed
	local dh = h0 - groundY
	local t = (vy + math.sqrt(vy * vy + 2 * gravity * dh)) / gravity
	return vx * t
end

local function zoneName(index: number): string
	return Config.Zones[index].Name
end

local function staticChecks(world: WorldBuilder.World)
	for _, zone in Config.Zones do
		local pads, rings, sensors, prompts = 0, 0, {}, {}
		for _, pad in world.Pads do
			if pad.Zone == zone.Index then
				pads += 1
				local below = workspace:Raycast(pad.Spawn.Position, Vector3.new(0, -30, 0))
				check(below ~= nil, zoneName(zone.Index) .. ": ground under the spawn point", zoneName(zone.Index) .. ": nothing to stand on under the spawn point")
			end
		end
		for _, ring in world.Rings do
			if ring.Zone == zone.Index then
				rings += 1
			end
		end
		for _, sensor in world.Sensors do
			if sensor:GetAttribute("Zone") == zone.Index then
				local kind = sensor:GetAttribute("TargetKind") :: string
				sensors[kind] = (sensors[kind] or 0) + 1
			end
		end
		local folder = world.Root:FindFirstChild(zone.Id)
		if folder then
			for _, d in folder:GetDescendants() do
				if d:IsA("ProximityPrompt") then
					prompts[d.Name] = (prompts[d.Name] or 0) + 1
				end
			end
		end
		check(pads == 1, zoneName(zone.Index) .. ": 1 launch pad", zoneName(zone.Index) .. ": expected 1 launch pad, found " .. pads)
		check(rings >= 4, zoneName(zone.Index) .. ": " .. rings .. " target rings", zoneName(zone.Index) .. ": only " .. rings .. " target rings", "WARN")
		local kinds = {}
		for kind, n in sensors do
			table.insert(kinds, kind .. "×" .. n)
		end
		table.sort(kinds)
		check(#kinds > 0, zoneName(zone.Index) .. ": targets " .. table.concat(kinds, ", "), zoneName(zone.Index) .. ": no scoring targets")
		for _, name in { "QuestPrompt", "ShopPrompt", "EggPrompt" } do
			check((prompts[name] or 0) == 1, zoneName(zone.Index) .. ": " .. name, zoneName(zone.Index) .. ": missing " .. name)
		end
		check((prompts.PortalPrompt or 0) == 2, zoneName(zone.Index) .. ": " .. (prompts.PortalPrompt or 0) .. " portals", zoneName(zone.Index) .. ": expected 2 portals")
	end

	-- Ground all the way down the outdoor runways (the world edge used to be visible).
	for _, zone in Config.Zones do
		if zone.Indoor then
			continue
		end
		local index = zone.Index
		local missing = 0
		for d = 0, 2000, 100 do
			for _, x in { -600, 0, 600 } do
				local from = zone.Origin + Vector3.new(x, 400, d)
				if not workspace:Raycast(from, Vector3.new(0, -800, 0)) then
					missing += 1
				end
			end
		end
		check(missing == 0, zoneName(index) .. ": ground under the whole runway", zoneName(index) .. ": " .. missing .. " sample points with no ground (world edge visible)")
	end
end

type Throw = { Label: string, Zone: number, Model: Model, Root: BasePart, Origin: Vector3, Predicted: number, Started: number, Impact: number?, ImpactDistance: number?, Max: number, Settle: number, Done: boolean, Result: string? }

local function launch(world: WorldBuilder.World, pad: WorldBuilder.Pad, throwable: Config.Throwable, state: Formulas.State, label: string): Throw
	local speed = Formulas.LaunchSpeed(state, throwable.Id, 1, false)
	local zone = Config.Zones[pad.Zone]
	local gravityScale = Formulas.GravityScale(throwable, pad.Zone)
	local gravity = workspace.Gravity * gravityScale
	local direction = Formulas.CapApex(Formulas.LaunchDirection(pad.Forward, pad.Forward), speed, gravity, zone.MaxApex)
	local origin = pad.Part.Position + Vector3.new(0, 5.5, 0) + Vector3.new(direction.X, 0, direction.Z).Unit * 4
	local model = ThrowService.SpawnProjectile(throwable, origin, direction * speed, false, gravityScale)
	local throw: Throw = {
		Label = label,
		Zone = pad.Zone,
		Model = model,
		Root = model.PrimaryPart :: BasePart,
		Origin = pad.Part.Position,
		Predicted = math.min(predictRange(speed, direction, origin.Y, zone.Origin.Y + zone.GroundY, gravity) + 4, zone.RunwayEnd or math.huge),
		Started = os.clock(),
		Impact = nil,
		ImpactDistance = nil,
		Max = 0,
		Settle = 0.6 + throwable.Elasticity * 1.2,
		Done = false,
		Result = nil,
	}
	throw.Root.Touched:Connect(function(hit: BasePart)
		if throw.Impact == nil and os.clock() - throw.Started > 0.15 and ThrowService.IsSolidHit(throw.Root, hit) then
			throw.Impact = os.clock()
			local p = throw.Root.Position
			throw.ImpactDistance = Vector3.new(p.X - throw.Origin.X, 0, p.Z - throw.Origin.Z).Magnitude
			local what = hit:GetFullName()
			throw.Result = what
		end
	end)
	return throw
end

local function judge(t: Throw)
	local flight = t.ImpactDistance or t.Max
	local ratio = flight / math.max(1, t.Predicted)
	local summary = string.format("%s: flew %dm (predicted %dm), scored %dm", t.Label, math.floor(flight), math.floor(t.Predicted), math.floor(t.Max))
	if not t.Impact then
		report("FAIL", summary .. " — never touched the ground")
	elseif ratio < 0.6 then
		report("FAIL", summary .. " — blocked early by " .. tostring(t.Result))
	elseif ratio < 0.85 or ratio > 1.25 then
		report("WARN", summary .. " — first contact with " .. tostring(t.Result))
	elseif t.Max > flight * 1.6 + 30 then
		report("WARN", summary .. " — long bounce/roll after landing")
	else
		report("PASS", summary)
	end
end

local function throwChecks(world: WorldBuilder.World)
	local starter = DataManager.DefaultState()
	local maxed = DataManager.DefaultState()
	maxed.Levels.Power = 30
	maxed.EquippedPets = { "IceDragon", "IceDragon", "IceDragon" }

	local throws: { Throw } = {}
	for _, pad in world.Pads do
		for _, throwable in Config.Throwables do
			table.insert(throws, launch(world, pad, throwable, starter, zoneName(pad.Zone) .. " / " .. throwable.Short))
			task.wait(0.05)
		end
		table.insert(throws, launch(world, pad, Config.Throwables[#Config.Throwables], maxed, zoneName(pad.Zone) .. " / MAXED " .. Config.Throwables[#Config.Throwables].Short))
	end

	local connection: RBXScriptConnection
	local finished = Instance.new("BindableEvent")
	connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local pending = 0
		for _, t in throws do
			if not t.Done then
				local p = t.Root.Position
				local d = Vector3.new(p.X - t.Origin.X, 0, p.Z - t.Origin.Z).Magnitude
				t.Max = math.max(t.Max, d)
				local settled = t.Impact ~= nil and now - (t.Impact :: number) > t.Settle
				local fell = p.Y < Config.Zones[t.Zone].Origin.Y + Config.Zones[t.Zone].GroundY - 150
				if settled or fell or now - t.Started > Config.ProjectileLifetime then
					t.Done = true
					if fell and not t.Impact then
						t.Result = "fell out of the world"
					end
					t.Model:Destroy()
				else
					pending += 1
				end
			end
		end
		if pending == 0 then
			connection:Disconnect()
			finished:Fire()
		end
	end)
	finished.Event:Wait()
	for _, t in throws do
		judge(t)
	end
end

function SelfTest.Run(world: WorldBuilder.World)
	if not RunService:IsStudio() or workspace:GetAttribute("SkipSelfTest") == true then
		return
	end
	task.delay(4, function()
		print("[SelfTest] Running automatic playtest… (set Workspace attribute SkipSelfTest = true to disable)")
		local ok, err = pcall(function()
			staticChecks(world)
			throwChecks(world)
		end)
		if not ok then
			report("FAIL", "Self-test crashed: " .. tostring(err))
		end
		local counts = { PASS = 0, WARN = 0, FAIL = 0 }
		local text = {}
		for _, line in lines do
			counts[line.Level] += 1
			table.insert(text, line.Level .. "  " .. line.Text)
		end
		local summary = string.format("SELF-TEST: %d passed, %d warnings, %d failed", counts.PASS, counts.WARN, counts.FAIL)
		print("[SelfTest] " .. summary)
		local value = ReplicatedStorage:FindFirstChild("SelfTestReport") :: StringValue?
		if not value then
			local v = Instance.new("StringValue")
			v.Name = "SelfTestReport"
			v.Parent = ReplicatedStorage
			value = v
		end
		(value :: StringValue).Value = summary .. "\n" .. table.concat(text, "\n")
	end)
end

return SelfTest
