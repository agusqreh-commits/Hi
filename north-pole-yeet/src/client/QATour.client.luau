--!strict
-- Studio-only QA tour. Press the "QA TOUR" button (bottom-left) and the camera
-- flies through every zone's key spots, fires the throw VFX, opens the shop tabs
-- and plays an egg hatch, then shows the server SelfTest report in a copyable box.
-- Start a screen recording (Win+Alt+R) before pressing it and you get one video
-- of the whole game instead of taking screenshots by hand.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

if not RunService:IsStudio() then
	return
end

local ClientState = require(script.Parent:WaitForChild("ClientState"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

type Stop = { Label: string, From: Vector3, Look: Vector3, Action: string? }

-- World positions match WorldBuilder's layout (zones are 4,000 studs apart on X).
local STOPS: { Stop } = {
	{ Label = "Village — spawn view of the launch deck", From = Vector3.new(0, 24, -36), Look = Vector3.new(0, 10, 10), Action = "charge" },
	{ Label = "Village — deck overview (Santa, Elf stall, egg, portals)", From = Vector3.new(25, 45, 40), Look = Vector3.new(0, 12, -12) },
	{ Label = "Village — runway, arches and rings", From = Vector3.new(0, 40, 30), Look = Vector3.new(0, 20, 300) },
	{ Label = "Village — ×2 ring close-up", From = Vector3.new(14, 46, 30), Look = Vector3.new(0, 42, 56), Action = "ring" },
	{ Label = "Village — chimney target + smoke", From = Vector3.new(-6, 32, 60), Look = Vector3.new(-26, 12, 85), Action = "splash" },
	{ Label = "Village — grumpy snowman", From = Vector3.new(34, 22, 96), Look = Vector3.new(14, 12, 120), Action = "hit" },
	{ Label = "Village — frozen pond bullseye", From = Vector3.new(0, 45, 500), Look = Vector3.new(0, 25, 640) },
	{ Label = "Village — cottages and mountains", From = Vector3.new(60, 30, 160), Look = Vector3.new(160, 30, 300) },
	{ Label = "Workshop — throw dais", From = Vector3.new(4030, 45, 45), Look = Vector3.new(4000, 2, -10), Action = "charge" },
	{ Label = "Workshop — the hall", From = Vector3.new(4000, 30, -40), Look = Vector3.new(4000, 40, 300) },
	{ Label = "Workshop — conveyor presents", From = Vector3.new(4060, 30, 130), Look = Vector3.new(4000, 5, 160), Action = "hit" },
	{ Label = "Workshop — wall decorations", From = Vector3.new(4090, 60, 120), Look = Vector3.new(4128, 40, 260) },
	{ Label = "Workshop — golden sleigh chute", From = Vector3.new(4000, 70, 1140), Look = Vector3.new(4000, 25, 1250) },
	{ Label = "Glacier — launch peak", From = Vector3.new(8030, 170, 30), Look = Vector3.new(8000, 120, -40), Action = "charge" },
	{ Label = "Glacier — canyon, icebergs and aurora", From = Vector3.new(8000, 150, -50), Look = Vector3.new(8000, 60, 400) },
	{ Label = "Glacier — iceberg landing", From = Vector3.new(7990, 110, 300), Look = Vector3.new(8050, 75, 340), Action = "splash" },
	{ Label = "Glacier — Yeti fortress", From = Vector3.new(8000, 75, 1040), Look = Vector3.new(8000, 45, 1180), Action = "hit" },
	{ Label = "Candy Forest — cake deck", From = Vector3.new(12030, 40, 40), Look = Vector3.new(12000, 14, -12), Action = "charge" },
	{ Label = "Candy Forest — runway, gumdrops and candy canes", From = Vector3.new(12000, 45, -30), Look = Vector3.new(12000, 20, 350) },
	{ Label = "Candy Forest — gumdrop bounce", From = Vector3.new(12030, 35, 110), Look = Vector3.new(12000, 10, 150), Action = "hit" },
	{ Label = "Candy Forest — giant lollipop bullseye", From = Vector3.new(12000, 60, 1300), Look = Vector3.new(12000, 40, 1450) },
	{ Label = "Sky Islands — launch island", From = Vector3.new(16030, 70, 40), Look = Vector3.new(16000, 40, -12), Action = "charge" },
	{ Label = "Sky Islands — floating islands and balloons", From = Vector3.new(16000, 75, -30), Look = Vector3.new(16000, 30, 450) },
	{ Label = "Sky Islands — island landing", From = Vector3.new(16040, 70, 120), Look = Vector3.new(16000, 30, 170), Action = "splash" },
	{ Label = "Galaxy — launch gantry", From = Vector3.new(20030, 50, 40), Look = Vector3.new(20000, 20, -12), Action = "charge" },
	{ Label = "Galaxy — planets and stars", From = Vector3.new(20000, 60, -30), Look = Vector3.new(20000, 60, 500) },
	{ Label = "Galaxy — planet smash", From = Vector3.new(20030, 100, 230), Look = Vector3.new(19976, 90, 320), Action = "hit" },
}

-- UI ---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "QATour"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(0, 1)
button.Position = UDim2.new(0, 12, 1, -12)
button.Size = UDim2.fromOffset(140, 40)
button.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
button.TextColor3 = Color3.new(1, 1, 1)
button.Font = Enum.Font.FredokaOne
button.TextSize = 20
button.Text = "▶ QA TOUR"
button.Parent = gui
Instance.new("UICorner").Parent = button

local caption = Instance.new("TextLabel")
caption.AnchorPoint = Vector2.new(0.5, 0)
caption.Position = UDim2.new(0.5, 0, 0, 120)
caption.Size = UDim2.fromOffset(760, 40)
caption.BackgroundColor3 = Color3.fromRGB(20, 20, 35)
caption.BackgroundTransparency = 0.3
caption.TextColor3 = Color3.new(1, 1, 1)
caption.Font = Enum.Font.FredokaOne
caption.TextSize = 24
caption.Visible = false
caption.Parent = gui
Instance.new("UICorner").Parent = caption

local reportFrame = Instance.new("Frame")
reportFrame.AnchorPoint = Vector2.new(0.5, 0.5)
reportFrame.Position = UDim2.fromScale(0.5, 0.5)
reportFrame.Size = UDim2.fromScale(0.7, 0.75)
reportFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 35)
reportFrame.Visible = false
reportFrame.Parent = gui
Instance.new("UICorner").Parent = reportFrame
local reportBox = Instance.new("TextBox")
reportBox.Position = UDim2.fromOffset(12, 12)
reportBox.Size = UDim2.new(1, -24, 1, -64)
reportBox.BackgroundColor3 = Color3.fromRGB(35, 35, 55)
reportBox.TextColor3 = Color3.new(1, 1, 1)
reportBox.Font = Enum.Font.Code
reportBox.TextSize = 14
reportBox.TextXAlignment = Enum.TextXAlignment.Left
reportBox.TextYAlignment = Enum.TextYAlignment.Top
reportBox.TextWrapped = true
reportBox.ClearTextOnFocus = false
reportBox.TextEditable = false
reportBox.MultiLine = true
reportBox.Parent = reportFrame
local closeReport = button:Clone()
closeReport.AnchorPoint = Vector2.new(1, 1)
closeReport.Position = UDim2.new(1, -12, 1, -10)
closeReport.Text = "CLOSE"
closeReport.Parent = reportFrame
closeReport.Activated:Connect(function()
	reportFrame.Visible = false
end)

-- Tour ---------------------------------------------------------------------------

local function demo(action: string?, look: Vector3)
	if action == "charge" then
		VFX.ReleaseBurst(look + Vector3.new(0, 3, 0), 1, true)
	elseif action == "ring" then
		VFX.Flash(look, Color3.fromRGB(150, 255, 190), 22)
		ClientState.Burst("Sparkles", look, 3)
	elseif action == "splash" then
		VFX.SnowSplash(look, 1.4)
	elseif action == "hit" then
		VFX.Flash(look, Color3.fromRGB(255, 220, 90), 24)
		ClientState.Burst("Confetti", look, 3)
		VFX.Shake(1.2, 0.35)
	end
end

local running = false
local function showReport()
	local value = ReplicatedStorage:FindFirstChild("SelfTestReport")
	if value and value:IsA("StringValue") and value.Value ~= "" then
		reportBox.Text = value.Value .. "\n\n(Click in the box, Ctrl+A, Ctrl+C to copy and send this report.)"
	else
		reportBox.Text = "Self-test is still running (it starts 4s after Play and takes ~15s). Press QA TOUR again in a moment."
	end
	reportFrame.Visible = true
end

local function runTour()
	if running then
		return
	end
	running = true
	button.Text = "TOURING…"
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.Anchored = true -- don't fall while the camera is away
	end
	camera.CameraType = Enum.CameraType.Scriptable
	caption.Visible = true
	for i, stop in STOPS do
		caption.Text = string.format("%d/%d  %s", i, #STOPS, stop.Label)
		local target = CFrame.lookAt(stop.From, stop.Look)
		if i == 1 then
			camera.CFrame = target
		else
			local tween = TweenService:Create(camera, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = target })
			tween:Play()
			tween.Completed:Wait()
		end
		task.wait(0.6)
		demo(stop.Action, stop.Look)
		task.wait(2.2)
	end
	-- UI walkthrough: every shop tab, then an egg hatch (visual only, nothing is bought).
	for tab = 1, 4 do
		caption.Text = "Shop — tab " .. tab .. " / 4"
		ClientState.OpenShop(tab)
		task.wait(2)
	end
	ClientState.OpenShop(4)
	caption.Text = "Egg hatch animation (demo, free)"
	ClientState.PlayHatch({ "IceDragon" })
	task.wait(7)

	caption.Visible = false
	camera.CameraType = Enum.CameraType.Custom
	if hrp then
		hrp.Anchored = false
	end
	button.Text = "▶ QA TOUR"
	running = false
	showReport()
end

button.Activated:Connect(function()
	task.spawn(runTour)
end)
