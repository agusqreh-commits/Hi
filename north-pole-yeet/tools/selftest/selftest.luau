-- Offline version of the in-game SelfTest, for checking world and throw
-- changes without opening Studio. It builds the real world with WorldBuilder,
-- then:
--   * runs the same static checks (pads, spawn ground, rings, targets,
--     prompts, portals, runway ground);
--   * flies every throwable from every pad (starter stats, full charge) plus a
--     fully-upgraded Golden Sleigh, as ballistic arcs with the real launch
--     formulas, and reports the first solid part each one would hit.
-- Parts are treated as boxes (balls as spheres) and bounces aren't simulated,
-- so this catches blocked or roof-clipping throws, not roll distance.
-- Usage: lune run selftest.luau <north-pole-yeet/src>   (exit code 1 on FAIL)
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local built = require("../lib/buildWorld")(process.args[1] or "../../src")
local Config, Formulas, world = built.Config, built.Formulas, built.World

local PROJECTILE_RADIUS = 1
local GRAVITY = 196.2

local counts = { PASS = 0, WARN = 0, FAIL = 0 }
local function report(level: string, text: string)
	counts[level] += 1
	print(string.format("[SelfTest] %s  %s", level, text))
end
local function check(ok: boolean, passText: string, failText: string?, level: string?)
	if ok then
		report("PASS", passText)
	else
		report(level or "FAIL", failText or passText)
	end
end
local function zoneName(i: number): string
	return Config.Zones[i].Name
end

-- Solid parts as boxes in local space, for segment casts.
type Solid = { Part: any, Inverse: any, Half: any, Ball: boolean, Center: any, Radius: number }
local solids: { Solid } = {}
for _, d in world.Root:GetDescendants() do
	if d:IsA("BasePart") and d.CanCollide then
		local ball = d:IsA("Part") and d.Shape == roblox.Enum.PartType.Ball
		table.insert(solids, {
			Part = d,
			Inverse = d.CFrame:Inverse(),
			Half = d.Size / 2 + Vector3.new(PROJECTILE_RADIUS, PROJECTILE_RADIUS, PROJECTILE_RADIUS),
			Ball = ball,
			Center = d.CFrame.Position,
			Radius = math.min(d.Size.X, d.Size.Y, d.Size.Z) / 2 + PROJECTILE_RADIUS,
		})
	end
end

-- Returns the fraction along [a, a+dir] where it first enters the solid, or nil.
local function castSolid(s: Solid, a, dir): number?
	if s.Ball then
		local m = a - s.Center
		local b = m:Dot(dir)
		local c = m:Dot(m) - s.Radius * s.Radius
		local aa = dir:Dot(dir)
		local disc = b * b - aa * c
		if disc < 0 then
			return nil
		end
		local t = (-b - math.sqrt(disc)) / aa
		return if t >= 0 and t <= 1 then t elseif c < 0 then 0 else nil
	end
	local o = s.Inverse * a
	local d = s.Inverse:VectorToWorldSpace(dir)
	local tmin, tmax = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local oa, da, h = (o :: any)[axis], (d :: any)[axis], (s.Half :: any)[axis]
		if math.abs(da) < 1e-9 then
			if math.abs(oa) > h then
				return nil
			end
		else
			local t1, t2 = (-h - oa) / da, (h - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	return tmin
end

local function raycast(from, dir): (any?, number?)
	local best, hit = math.huge, nil
	-- Cheap bounding-sphere reject before the box test.
	local mid, reach = from + dir / 2, dir.Magnitude / 2
	for _, s in solids do
		local size = s.Half.Magnitude
		if (s.Center - mid).Magnitude <= size + reach then
			local t = castSolid(s, from, dir)
			if t and t < best then
				best, hit = t, s.Part
			end
		end
	end
	return hit, if hit then best else nil
end

local function predictRange(speed: number, direction, h0: number, groundY: number, gravity: number): number
	local vy = direction.Y * speed
	local vx = Vector3.new(direction.X, 0, direction.Z).Magnitude * speed
	local t = (vy + math.sqrt(vy * vy + 2 * gravity * (h0 - groundY))) / gravity
	return vx * t
end

local function defaultState()
	return {
		Coins = 0, Cheer = 0, BestDistance = 0, Rebirths = 0,
		Levels = { Power = 0, Grip = 0, SweetSpot = 0, CoinMult = 0 },
		Throwables = { Snowball = true }, Equipped = "Snowball", Pets = {}, EquippedPets = {},
		PetSlots = Config.BasePetSlots, Zones = { Village = true }, CurrentZone = 1,
		Quests = { Day = 0, Active = {} }, FollowCam = true,
	}
end

-- Static checks ---------------------------------------------------------------
for _, zone in Config.Zones do
	local name = zoneName(zone.Index)
	local pads, rings, sensors, prompts = 0, 0, {}, {}
	for _, pad in world.Pads do
		if pad.Zone == zone.Index then
			pads += 1
			check(raycast(pad.Spawn.Position, Vector3.new(0, -30, 0)) ~= nil, name .. ": ground under the spawn point", name .. ": nothing to stand on under the spawn point")
		end
	end
	for _, ring in world.Rings do
		if ring.Zone == zone.Index then
			rings += 1
		end
	end
	for _, sensor in world.Sensors do
		if sensor:GetAttribute("Zone") == zone.Index then
			local kind = sensor:GetAttribute("TargetKind")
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
	check(pads == 1, name .. ": 1 launch pad", name .. ": expected 1 launch pad, found " .. pads)
	check(rings >= 4, name .. ": " .. rings .. " target rings", name .. ": only " .. rings .. " target rings", "WARN")
	local kinds = {}
	for kind, n in sensors do
		table.insert(kinds, kind .. "×" .. n)
	end
	table.sort(kinds)
	check(#kinds > 0, name .. ": targets " .. table.concat(kinds, ", "), name .. ": no scoring targets")
	for _, prompt in { "QuestPrompt", "ShopPrompt", "EggPrompt" } do
		check((prompts[prompt] or 0) == 1, name .. ": " .. prompt, name .. ": missing " .. prompt)
	end
	local portals = prompts.PortalPrompt or 0
	check(portals == 2, name .. ": " .. portals .. " portals", name .. ": expected 2 portals")
end
for _, zone in Config.Zones do
	if zone.Indoor then
		continue
	end
	local index = zone.Index
	local missing = 0
	for d = 0, 2000, 100 do
		for _, x in { -600, 0, 600 } do
			if not raycast(zone.Origin + Vector3.new(x, 400, d), Vector3.new(0, -800, 0)) then
				missing += 1
			end
		end
	end
	check(missing == 0, zoneName(index) .. ": ground under the whole runway", zoneName(index) .. ": " .. missing .. " sample points with no ground")
end

-- Throws ----------------------------------------------------------------------
local function fly(pad, throwable, state, label: string)
	local speed = Formulas.LaunchSpeed(state, throwable.Id, 1, false)
	local zone = Config.Zones[pad.Zone]
	local gravity = GRAVITY * Formulas.GravityScale(throwable, pad.Zone)
	local direction = Formulas.CapApex(Formulas.LaunchDirection(pad.Forward, pad.Forward), speed, gravity, zone.MaxApex)
	local origin = pad.Part.CFrame.Position + Vector3.new(0, 5.5, 0) + Vector3.new(direction.X, 0, direction.Z).Unit * 4
	local predicted = math.min(predictRange(speed, direction, origin.Y, zone.Origin.Y + zone.GroundY, gravity) + 4, zone.RunwayEnd or math.huge)
	local pos, vel = origin, direction * speed
	local dt, t = 1 / 120, 0
	local hit, apex = nil, origin.Y
	while t < Config.ProjectileLifetime and pos.Y > zone.Origin.Y + zone.GroundY - 150 do
		local nextVel = vel - Vector3.new(0, gravity * dt, 0)
		local step = (vel + nextVel) / 2 * dt
		-- Like the in-game test, ignore contacts in the first 0.15s (the pad itself).
		local part, frac = nil, nil
		if t > 0.15 then
			part, frac = raycast(pos, step)
		end
		if part then
			pos = pos + step * frac
			hit = part
			break
		end
		pos, vel, t = pos + step, nextVel, t + dt
		apex = math.max(apex, pos.Y)
	end
	local flight = Vector3.new(pos.X - pad.Part.CFrame.Position.X, 0, pos.Z - pad.Part.CFrame.Position.Z).Magnitude
	local ratio = flight / math.max(1, predicted)
	local summary = string.format("%s: flies %dm (predicted %dm), peaks %d studs up", label, math.floor(flight), math.floor(predicted), math.floor(apex - origin.Y))
	local what = if hit then hit:GetFullName() else "nothing"
	if not hit then
		report("FAIL", summary .. " — never touches the ground")
	elseif ratio < 0.6 then
		report("FAIL", summary .. " — blocked early by " .. what)
	elseif ratio < 0.85 or ratio > 1.25 then
		report("WARN", summary .. " — first contact with " .. what)
	else
		report("PASS", summary .. " — lands on " .. what)
	end
end

local maxed = defaultState()
maxed.Levels.Power = 30
maxed.EquippedPets = { "IceDragon", "IceDragon", "IceDragon" }
for _, pad in world.Pads do
	for _, throwable in Config.Throwables do
		fly(pad, throwable, defaultState(), zoneName(pad.Zone) .. " / " .. throwable.Short)
	end
	fly(pad, Config.Throwables[#Config.Throwables], maxed, zoneName(pad.Zone) .. " / MAXED " .. Config.Throwables[#Config.Throwables].Short)
end

print(string.format("[SelfTest] OFFLINE SELF-TEST: %d passed, %d warnings, %d failed", counts.PASS, counts.WARN, counts.FAIL))
process.exit(if counts.FAIL > 0 then 1 else 0)
