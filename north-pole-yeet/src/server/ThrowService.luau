--!strict
-- Server-authoritative throwing: spawns projectiles, detects rings and targets,
-- measures distance and pays out Jingle Coins and Cheer XP.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local ModelFactory = require(Shared.ModelFactory)
local Remotes = require(Shared.Remotes)
local DataManager = require(script.Parent.DataManager)
local QuestService = require(script.Parent.QuestService)
local BossService = require(script.Parent.BossService)
local WorldBuilder = require(script.Parent.WorldBuilder)

type World = WorldBuilder.World

type Throw = {
	Player: Player,
	Model: Model,
	Root: BasePart,
	Origin: Vector3,
	Zone: number,
	Throwable: Config.Throwable,
	Prev: Vector3,
	StartTime: number,
	Perfect: boolean,
	PowerMult: number,
	Combo: number,
	Bonus: number,
	Rings: number,
	HitRings: { [BasePart]: boolean },
	HitTargets: { [any]: boolean },
	MaxDistance: number,
	StillTime: number,
	ImpactTime: number?,
	LastDistanceSend: number,
	Done: boolean,
}

local ThrowService = {}

local world: World
local active: { [Player]: Throw } = {}
local lastThrow: { [Player]: number } = {}
local projectileFolder: Folder
local overlapParams = OverlapParams.new()
local rayParams = RaycastParams.new()

local PROJECTILE_GROUP = "Projectiles"
local PLAYER_GROUP = "Players"

local function setupCollisionGroups()
	PhysicsService:RegisterCollisionGroup(PROJECTILE_GROUP)
	PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(PROJECTILE_GROUP, PLAYER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(PROJECTILE_GROUP, PROJECTILE_GROUP, false)
end

local function feedback(player: Player, kind: string, data: { [string]: any })
	Remotes.Event("ThrowFeedback"):FireClient(player, kind, data)
end

local function horizontal(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function findPad(position: Vector3): WorldBuilder.Pad?
	for _, pad in world.Pads do
		local p = pad.Part.Position
		if horizontal(p, position) <= Config.LaunchPadRadius and math.abs(position.Y - p.Y) < 10 then
			return pad
		end
	end
	return nil
end

-- Held item ------------------------------------------------------------------

local function attachHeldItem(player: Player)
	local character = player.Character
	local state = DataManager.Get(player)
	if not character or not state then
		return
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local old = character:FindFirstChild("HeldThrowable")
	if old then
		old:Destroy()
	end
	local model = ModelFactory.Throwable(state.Equipped)
	model.Name = "HeldThrowable"
	model:ScaleTo(0.45)
	ModelFactory.MakePhysical(model, true)
	local root = model.PrimaryPart :: BasePart
	model:PivotTo(hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.6, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = root
	weld.Parent = root
	model.Parent = character
end
ThrowService.AttachHeldItem = attachHeldItem

local function onCharacter(player: Player, character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = PLAYER_GROUP
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = PLAYER_GROUP
		end
	end)
	-- Every respawn happens at the Village spawn.
	if DataManager.Get(player) then
		DataManager.Update(player, function(s)
			s.CurrentZone = 1
		end)
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		task.wait(0.5)
		attachHeldItem(player)
	end
end

-- Projectiles ----------------------------------------------------------------

local function addTrail(root: BasePart, color: Color3, perfect: boolean)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.6, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.6, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	if perfect then
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 120)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
		})
		trail.Lifetime = 1
	else
		trail.Color = ColorSequence.new(color)
	end
	trail.Parent = root
end

-- `gravityScale` is the throwable's gravity times the zone's (see Formulas.GravityScale).
local function spawnProjectile(throwable: Config.Throwable, origin: Vector3, velocity: Vector3, perfect: boolean, gravityScale: number): Model
	local model = ModelFactory.Throwable(throwable.Id)
	ModelFactory.MakePhysical(model)
	local root = model.PrimaryPart :: BasePart
	-- Grippy so landings settle instead of sliding for hundreds of metres.
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.9, throwable.Elasticity, 100, 100)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = PROJECTILE_GROUP
		end
	end
	model:PivotTo(CFrame.lookAt(origin, origin + velocity))
	addTrail(root, throwable.TrailColor, perfect)

	if gravityScale < 1 then
		local attachment = Instance.new("Attachment")
		attachment.Parent = root
		local force = Instance.new("VectorForce")
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Force = Vector3.new(0, root:GetMass() * workspace.Gravity * (1 - gravityScale), 0)
		force.Parent = root
	end

	model.Parent = projectileFolder
	root:SetNetworkOwner(nil)
	root.AssemblyLinearVelocity = velocity
	if throwable.Id == "CandyCane" then
		root.AssemblyAngularVelocity = Vector3.new(0, 18, 0)
	else
		root.AssemblyAngularVelocity = Vector3.new(math.random() * 6 - 3, math.random() * 6 - 3, math.random() * 6 - 3)
	end
	return model
end

ThrowService.SpawnProjectile = spawnProjectile

-- Fires (player, distance) after every scored throw.
local landed = Instance.new("BindableEvent")
ThrowService.Landed = landed.Event

-- Touched also fires for parts whose collision groups don't collide (other
-- projectiles, players), so only count hits the projectile would bounce off.
function ThrowService.IsSolidHit(root: BasePart, hit: BasePart): boolean
	return hit.CanCollide and PhysicsService:CollisionGroupsAreCollidable(root.CollisionGroup, hit.CollisionGroup)
end

local function knockSnowman(model: Model)
	local entry = world.Snowmen[model]
	if not entry or entry.Down then
		return
	end
	entry.Down = true
	local home = entry.Home
	local target = home * CFrame.new(0, 0, 2) * CFrame.Angles(math.rad(80), 0, 0)
	task.spawn(function()
		for i = 1, 15 do
			local alpha = TweenService:GetValue(i / 15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			model:PivotTo(home:Lerp(target, alpha))
			task.wait(0.03)
		end
		task.wait(5)
		for i = 1, 15 do
			model:PivotTo(target:Lerp(home, i / 15))
			task.wait(0.03)
		end
		entry.Down = false
	end)
end

local function finish(throw: Throw)
	if throw.Done then
		return
	end
	throw.Done = true
	active[throw.Player] = nil
	local player = throw.Player
	local model = throw.Model

	task.delay(2.5, function()
		if model.Parent then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(0.5), { Transparency = 1 }):Play()
				end
			end
			task.wait(0.55)
			model:Destroy()
		end
	end)

	local state = DataManager.Get(player)
	if not state or not player.Parent then
		return
	end
	local zone = Config.Zones[throw.Zone]
	local distance = math.floor(throw.MaxDistance)
	local base = distance * Config.CoinsPerMetre + throw.Bonus
	local coins = base
		* throw.Combo
		* Formulas.CoinMultiplier(state)
		* throw.Throwable.CoinMult
		* zone.CoinMult
		* (if throw.Perfect then Config.PerfectCoinBoost else 1)
		* BossService.CheerMultiplier()
	coins = math.floor(coins)
	local xp = math.floor(distance * Config.CheerPerMetre * throw.Throwable.XPMult * math.sqrt(throw.Combo) * Formulas.RebirthMultiplier(state))
	local newBest = distance > state.BestDistance
	local hadFreeUnlock = {}
	for _, z in Config.Zones do
		hadFreeUnlock[z.Index] = state.BestDistance >= z.UnlockDistance
	end

	DataManager.Update(player, function(s)
		s.Coins += coins
		s.Cheer += xp
		if newBest then
			s.BestDistance = distance
		end
	end)
	feedback(player, "Land", {
		Distance = distance,
		Coins = coins,
		XP = xp,
		Combo = throw.Combo,
		Best = state.BestDistance,
		NewBest = newBest,
		Perfect = throw.Perfect,
		Position = throw.Root.Position,
	})

	landed:Fire(player, distance)
	QuestService.Progress(player, "Throws", 1)
	QuestService.Progress(player, "MaxDistance", distance)
	if throw.Perfect then
		QuestService.Progress(player, "Perfect", 1)
	end
	if throw.Rings > 0 then
		QuestService.Progress(player, "Ring", throw.Rings)
	end

	for _, z in Config.Zones do
		if not hadFreeUnlock[z.Index] and state.BestDistance >= z.UnlockDistance and not state.Zones[z.Id] then
			Remotes.Event("Notify"):FireClient(player, z.Name .. " can now be unlocked for free!", Color3.fromRGB(120, 255, 140))
		end
	end
end

local function onTarget(throw: Throw, sensorPart: BasePart)
	local kind = sensorPart:GetAttribute("TargetKind")
	if type(kind) ~= "string" then
		return
	end
	local key: any = sensorPart
	if kind == "Snowman" and sensorPart.Parent then
		key = sensorPart.Parent
	end
	if throw.HitTargets[key] then
		return
	end
	throw.HitTargets[key] = true
	local player = throw.Player
	local zoneMult = Config.Zones[throw.Zone].CoinMult
	local bonus = (sensorPart:GetAttribute("Bonus") :: number?) or 0

	if kind == "Yeti" then
		local damage = throw.Throwable.BossDamage * math.sqrt(throw.PowerMult) * (if throw.Perfect then 1.5 else 1)
		local dealt = BossService.Damage(player, damage)
		if dealt > 0 then
			throw.Bonus += dealt * 2
			throw.Combo = math.min(Config.MaxCombo, throw.Combo + 1)
			if throw.Throwable.Id == "Sleigh" then
				BossService.StartCheerBurst()
			end
		end
		feedback(player, "Hit", { Kind = kind, Bonus = dealt * 2, Damage = dealt, Combo = throw.Combo, Position = throw.Root.Position })
		return
	end

	if kind == "Bullseye" then
		bonus *= throw.Throwable.BullseyeCoinBonus
		QuestService.Progress(player, "Bullseye", 1)
	elseif kind == "Chimney" then
		QuestService.Progress(player, "Chimney", 1)
	elseif kind == "Snowman" then
		local model = sensorPart.Parent
		if model and model:IsA("Model") then
			local entry = world.Snowmen[model]
			if entry and entry.Down then
				return
			end
			knockSnowman(model)
		end
		QuestService.Progress(player, "Snowman", 1)
	elseif kind == "Iceberg" then
		throw.Combo = math.min(Config.MaxCombo, throw.Combo + 1)
	elseif kind == "Gumdrop" or kind == "Island" or kind == "Star" or kind == "Balloon" then
		throw.Combo = math.min(Config.MaxCombo, throw.Combo + 1)
		if kind == "Gumdrop" or kind == "Island" then
			QuestService.Progress(player, kind, 1)
		end
	elseif kind == "Planet" then
		throw.Combo = math.min(Config.MaxCombo, throw.Combo + 2)
		QuestService.Progress(player, "Planet", 1)
	end
	bonus = math.floor(bonus * zoneMult)
	throw.Bonus += bonus
	feedback(player, "Hit", { Kind = kind, Bonus = bonus, Combo = throw.Combo, Position = throw.Root.Position })
end

local function step(dt: number)
	local now = os.clock()
	local serverTime = workspace:GetServerTimeNow()
	for player, throw in active do
		local root = throw.Root
		if not root.Parent or not player.Parent then
			finish(throw)
			continue
		end
		local pos = root.Position
		local prev = throw.Prev
		local moved = pos - prev

		-- Ring crossings (segment vs ring plane).
		for _, ring in world.Rings do
			if ring.Zone == throw.Zone and not throw.HitRings[ring.Center] then
				local cf = ring.Center.CFrame
				local n = cf.LookVector
				local c = cf.Position
				local d0 = (prev - c):Dot(n)
				local d1 = (pos - c):Dot(n)
				if d0 * d1 <= 0 and d0 ~= d1 then
					local t = d0 / (d0 - d1)
					local cross = prev + moved * t
					if (cross - c).Magnitude <= ring.Radius * throw.Throwable.RingHitboxMult then
						throw.HitRings[ring.Center] = true
						throw.Rings += 1
						throw.Combo = math.min(Config.MaxCombo, math.floor(throw.Combo * ring.Mult * throw.Throwable.RingComboBonus + 0.5))
						feedback(player, "Ring", { Mult = ring.Mult, Combo = throw.Combo, Position = cross })
					end
				end
			end
		end

		-- Targets: swept ray for fast movement plus an overlap test for slow contact.
		if moved.Magnitude > 0.05 then
			local result = workspace:Raycast(prev, moved, rayParams)
			if result and result.Instance:IsA("BasePart") then
				onTarget(throw, result.Instance)
			end
		end
		for _, hit in workspace:GetPartBoundsInRadius(pos, 2.5, overlapParams) do
			onTarget(throw, hit)
		end

		-- Presents riding the workshop conveyors.
		if throw.Zone == 2 then
			for b, belt in world.Belts do
				for i, phase in belt.Phases do
					local key = b * 100 + i
					if not throw.HitTargets[key] then
						local p = WorldBuilder.PresentPosition(belt, phase, serverTime)
						if (p - pos).Magnitude < 5 then
							throw.HitTargets[key] = true
							throw.Combo = math.min(Config.MaxCombo, throw.Combo + 1)
							throw.Bonus += 75 * Config.Zones[2].CoinMult
							feedback(player, "Hit", { Kind = "Present", Bonus = 75 * Config.Zones[2].CoinMult, Combo = throw.Combo, Position = pos })
						end
					end
				end
			end
		end

		local dist = horizontal(pos, throw.Origin)
		if dist > throw.MaxDistance then
			throw.MaxDistance = dist
		end
		if now - throw.LastDistanceSend > 0.1 then
			throw.LastDistanceSend = now
			feedback(player, "Distance", { Distance = math.floor(throw.MaxDistance) })
		end

		local age = now - throw.StartTime
		-- Distance stops counting shortly after the first ground contact, so a
		-- throw is scored on its flight plus a short bounce, not a long roll.
		local settle = 0.6 + throw.Throwable.Elasticity * 1.2
		local settled = throw.ImpactTime ~= nil and now - (throw.ImpactTime :: number) > settle
		if age > 0.4 and root.AssemblyLinearVelocity.Magnitude < 4 then
			throw.StillTime += dt
		else
			throw.StillTime = 0
		end
		local zoneOrigin = Config.Zones[throw.Zone].Origin
		if settled or throw.StillTime > 0.35 or age > Config.ProjectileLifetime or pos.Y < zoneOrigin.Y + Config.Zones[throw.Zone].GroundY - 150 then
			finish(throw)
		end
		throw.Prev = pos
	end
end

local function onRequestThrow(player: Player, charge: any, look: any)
	if type(charge) ~= "number" or charge ~= charge or typeof(look) ~= "Vector3" or look.Magnitude < 0.5 then
		return
	end
	local state = DataManager.Get(player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastThrow[player] or 0) < Config.ThrowCooldown then
		return
	end
	local pad = findPad(hrp.Position)
	if not pad then
		Remotes.Event("Notify"):FireClient(player, "Step onto a glowing Launch Pad to throw!", Color3.fromRGB(255, 200, 80))
		return
	end
	local zone = Config.Zones[pad.Zone]
	if not state.Zones[zone.Id] then
		return
	end
	lastThrow[player] = now

	local previous = active[player]
	if previous then
		finish(previous)
	end

	local throwable = Config.GetThrowable(state.Equipped) or Config.Throwables[1]
	charge = math.clamp(charge, 0, 1)
	local perfect = Formulas.IsPerfect(state, charge)
	local speed = Formulas.LaunchSpeed(state, throwable.Id, charge, perfect)
	local gravityScale = Formulas.GravityScale(throwable, pad.Zone)
	local direction = Formulas.CapApex(Formulas.LaunchDirection(pad.Forward, (look :: Vector3).Unit), speed, workspace.Gravity * gravityScale, zone.MaxApex)
	local origin = hrp.Position + Vector3.new(0, 2.5, 0) + Vector3.new(direction.X, 0, direction.Z).Unit * 4
	local model = spawnProjectile(throwable, origin, direction * speed, perfect, gravityScale)

	local throw: Throw = {
		Player = player,
		Model = model,
		Root = model.PrimaryPart :: BasePart,
		Origin = pad.Part.Position,
		Zone = pad.Zone,
		Throwable = throwable,
		Prev = origin,
		StartTime = now,
		Perfect = perfect,
		PowerMult = Formulas.PowerMultiplier(state),
		Combo = 1,
		Bonus = 0,
		Rings = 0,
		HitRings = {},
		HitTargets = {},
		MaxDistance = 0,
		StillTime = 0,
		ImpactTime = nil,
		LastDistanceSend = 0,
		Done = false,
	}
	active[player] = throw
	throw.Root.Touched:Connect(function(hit: BasePart)
		if throw.ImpactTime == nil and os.clock() - now > 0.15 and ThrowService.IsSolidHit(throw.Root, hit) then
			throw.ImpactTime = os.clock()
			feedback(player, "Impact", { Position = throw.Root.Position - Vector3.new(0, 1.2, 0), Scale = 0.8 + throwable.Tier * 0.15 })
		end
	end)
	feedback(player, "Launch", { Projectile = model, Perfect = perfect, Charge = charge, Speed = speed })
end

function ThrowService.Init(w: World)
	world = w
	setupCollisionGroups()

	projectileFolder = Instance.new("Folder")
	projectileFolder.Name = "Projectiles"
	projectileFolder.Parent = workspace

	overlapParams.FilterType = Enum.RaycastFilterType.Include
	local sensors: { Instance } = table.clone(world.Sensors) :: any
	overlapParams.FilterDescendantsInstances = sensors
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = sensors

	Remotes.Event("RequestThrow").OnServerEvent:Connect(onRequestThrow)
	-- The first character usually spawns before the profile loads.
	DataManager.Loaded:Connect(attachHeldItem)
	RunService.Heartbeat:Connect(step)

	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local throw = active[player]
		if throw then
			finish(throw)
		end
		lastThrow[player] = nil
	end)
end

return ThrowService
