--!strict
-- Renders every player's equipped cube pets locally and bobs them behind the
-- character. The server only replicates the "EquippedPets" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ModelFactory = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelFactory"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

type Entry = { Key: string, Pets: { Model }, Offsets: { CFrame } }

local entries: { [Player]: Entry } = {}
-- Degrees from straight behind (+Z); positive is the character's right.
local SIDE_ANGLES = { 70, -70, 108, -108, 42, -42 }
local folder = Instance.new("Folder")
folder.Name = "Pets"
folder.Parent = workspace

local function clear(player: Player)
	local entry = entries[player]
	if entry then
		for _, pet in entry.Pets do
			pet:Destroy()
		end
		entries[player] = nil
	end
end

local function rebuild(player: Player)
	local key = player:GetAttribute("EquippedPets")
	local keyText = if type(key) == "string" then key else ""
	local existing = entries[player]
	if existing and existing.Key == keyText then
		return
	end
	clear(player)
	local entry: Entry = { Key = keyText, Pets = {}, Offsets = {} }
	local ids = string.split(keyText, ",")
	local index = 0
	for _, id in ids do
		if id ~= "" then
			index += 1
			local pet = ModelFactory.Pet(id)
			for _, d in pet:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				end
			end
			-- Rarity-coloured sparkle trail; legendaries shine brighter.
			local def = Config.GetPet(id)
			local body = pet.PrimaryPart
			if def and body then
				local e = Instance.new("ParticleEmitter")
				e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				e.Color = ColorSequence.new(Config.RarityColors[def.Rarity] or Color3.new(1, 1, 1))
				e.LightEmission = 1
				local rank = Config.RarityRank(def.Rarity)
				e.Size = NumberSequence.new(0.3 + rank * 0.08, 0)
				e.Lifetime = NumberRange.new(0.5, 0.9)
				e.Rate = ({ 4, 6, 14, 20, 30, 45 })[rank] or 6
				e.Speed = NumberRange.new(0.5, 1.5)
				e.SpreadAngle = Vector2.new(180, 180)
				e.Parent = body
				-- Mythic pets shimmer through the rainbow and glow.
				if def.Rarity == "Mythic" then
					e.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
						ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 90)),
						ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 220, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 120, 255)),
					})
					local glow = Instance.new("PointLight")
					glow.Color = Config.RarityColors.Mythic
					glow.Range = 10
					glow.Brightness = 2
					glow.Parent = body
				end
			end
			pet.Parent = folder
			table.insert(entry.Pets, pet)
			-- Pets walk beside the player at hip height, alternating sides, so they never
			-- sit between the camera and the character.
			local angle = math.rad(SIDE_ANGLES[((index - 1) % #SIDE_ANGLES) + 1])
			local radius = 4.6 + math.floor((index - 1) / #SIDE_ANGLES) * 2.5
			table.insert(entry.Offsets, CFrame.new(math.sin(angle) * radius, -1.4, math.cos(angle) * radius))
		end
	end
	entries[player] = entry
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player)
	end)
	rebuild(player)
end

Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerRemoving:Connect(clear)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local alpha = 1 - math.exp(-dt * 8)
	for player, entry in entries do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for i, pet in entry.Pets do
			if hrp then
				local base = hrp.CFrame * entry.Offsets[i]
				local bob = math.abs(math.sin(t * 4 + i)) * 0.6
				local target = CFrame.new(base.Position + Vector3.new(0, bob, 0)) * hrp.CFrame.Rotation * CFrame.Angles(0, math.sin(t * 1.5 + i) * 0.2, 0)
				local current = pet:GetPivot()
				if (current.Position - target.Position).Magnitude > 60 then
					pet:PivotTo(target)
				else
					pet:PivotTo(current:Lerp(target, alpha))
				end
			end
		end
	end
end)
