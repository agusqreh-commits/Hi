--!strict
-- Creates remotes on the server and waits for them on the client.

local RunService = game:GetService("RunService")

local EVENTS = {
	"RequestThrow", -- client -> server: (charge: number, look: Vector3)
	"StateSync", -- server -> client: (state)
	"ThrowFeedback", -- server -> client: (kind: string, data: table)
	"BossUpdate", -- server -> all: (health, maxHealth, alive)
	"Notify", -- server -> client: (text, color?)
	"CheerBurst", -- server -> all: (endsAt)
	"Announce", -- server -> all: (text, color) big banner, e.g. a Mythic hatch
	"Milestone", -- server -> client: (distance, coins) a distance milestone was reached
}

local FUNCTIONS = {
	"BuyUpgrade",
	"BuyThrowable",
	"HatchEgg",
	"EquipBestPets",
	"BuyPetSlot",
	"TeleportZone",
	"Rebirth",
	"ClaimQuest",
	"SetFollowCam",
	"ClaimDaily", -- () -> (ok, message, RewardResult?)
	"ClaimGift", -- (index) -> (ok, message, RewardResult?)
	"SpinWheel", -- () -> (ok, message, { Prize: number, Reward: RewardResult }?)
}

local folder: Folder
if RunService:IsServer() then
	local existing = script.Parent:FindFirstChild("RemoteInstances")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "RemoteInstances"
		for _, name in EVENTS do
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
		for _, name in FUNCTIONS do
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
		folder.Parent = script.Parent
	end
else
	folder = script.Parent:WaitForChild("RemoteInstances") :: Folder
end

local Remotes = {}

function Remotes.Event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
