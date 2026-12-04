--!strict
-- Client-side store for the synced player state plus small shared helpers
-- (signals between client scripts and Egg Kit sound playback).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)

local ClientState = {}

ClientState.State = nil :: Formulas.State?

local changed = Instance.new("BindableEvent")
ClientState.Changed = changed.Event

local openShop = Instance.new("BindableEvent")
ClientState.OpenShopRequested = openShop.Event

local toast = Instance.new("BindableEvent")
ClientState.ToastRequested = toast.Event

local hatch = Instance.new("BindableEvent")
ClientState.HatchRequested = hatch.Event

local quests = Instance.new("BindableEvent")
ClientState.QuestsRequested = quests.Event

function ClientState.OpenShop(tabIndex: number)
	openShop:Fire(tabIndex)
end

function ClientState.Toast(text: string, color: Color3?)
	toast:Fire(text, color)
end

function ClientState.PlayHatch(results: { string })
	hatch:Fire(results)
end

function ClientState.OpenQuests()
	quests:Fire()
end

-- Sounds and particles reused from the Fake an Egg kit (ReplicatedStorage.EggKit).
local eggKit = ReplicatedStorage:WaitForChild("EggKit")

function ClientState.PlaySound(name: string, pitch: number?, volume: number?)
	local folder = eggKit:FindFirstChild("Sounds")
	local template = folder and folder:FindFirstChild(name)
	if not template then
		template = eggKit:FindFirstChild("PrizeSounds") and eggKit.PrizeSounds:FindFirstChild(name)
	end
	if not template or not template:IsA("Sound") then
		return
	end
	local sound = template:Clone()
	if pitch then
		sound.PlaybackSpeed = pitch
	end
	if volume then
		sound.Volume = volume
	end
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

function ClientState.Gradient(name: string, text: boolean?): UIGradient?
	local folder = eggKit:FindFirstChild(if text then "TextGradients" else "Gradients")
	local g = folder and folder:FindFirstChild(name)
	if g and g:IsA("UIGradient") then
		return g:Clone()
	end
	return nil
end

-- Emits one of the kit's particle bursts at a world position.
function ClientState.Burst(name: string, position: Vector3, scale: number?)
	local particles = eggKit:FindFirstChild("Particles")
	local folder = particles and particles:FindFirstChild(name)
	if not folder then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = workspace.CurrentCamera
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder
	for _, template in folder:GetChildren() do
		if template:IsA("ParticleEmitter") then
			local emitter = template:Clone()
			if scale and scale ~= 1 then
				local points = {}
				for _, k in emitter.Size.Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(k.Time, k.Value * scale, k.Envelope * scale))
				end
				emitter.Size = NumberSequence.new(points)
			end
			emitter.Parent = attachment
			local amount = emitter:GetAttribute("Amount")
			local multi = emitter:GetAttribute("MultiAmount")
			if type(multi) == "number" then
				local hits = emitter:GetAttribute("MultiHits")
				local delay = emitter:GetAttribute("MultiDelay")
				local count = if type(hits) == "number" and hits > 0 then hits else 1
				task.spawn(function()
					for _ = 1, count do
						emitter:Emit(multi)
						task.wait(if type(delay) == "number" then delay else 0.05)
					end
				end)
			else
				emitter:Emit(if type(amount) == "number" and amount > 0 then amount else 15)
			end
		end
	end
	task.delay(5, function()
		holder:Destroy()
	end)
end

Remotes.Event("StateSync").OnClientEvent:Connect(function(state)
	ClientState.State = state
	changed:Fire(state)
end)

Remotes.Event("Notify").OnClientEvent:Connect(function(text, color)
	toast:Fire(text, color)
end)

return ClientState
