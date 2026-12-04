--!strict
-- Builds the festive HUD in PlayerGui (matches images/ui_and_promo/02_ui_hud_shop_ref.jpg)
-- and exposes setters for the throw controller.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUD = {}

local FONT = Enum.Font.FredokaOne
local RED = Color3.fromRGB(220, 38, 50)
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 205, 60)
local WOOD = Color3.fromRGB(110, 62, 34)
local DARK = Color3.fromRGB(60, 30, 14)

-- UI helpers -----------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0)
	c.Parent = parent
end

local function candyStroke(parent: GuiObject, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = WHITE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	local grad = Instance.new("UIGradient")
	local keys = {}
	local stripes = 9
	for i = 0, stripes - 1 do
		local color = if i % 2 == 0 then RED else WHITE
		local t0 = i / stripes
		local t1 = (i + 1) / stripes - 0.001
		table.insert(keys, ColorSequenceKeypoint.new(t0, color))
		table.insert(keys, ColorSequenceKeypoint.new(math.max(t0, t1), color))
	end
	keys[#keys] = ColorSequenceKeypoint.new(1, keys[#keys].Value)
	grad.Color = ColorSequence.new(keys)
	grad.Rotation = 35
	grad.Parent = stroke
	return stroke
end

local function textStroke(label: TextLabel | TextButton, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or DARK
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = label
end

local function gradient(parent: Instance, a: Color3, b: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, textSize: number?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.Text = text
	l.TextColor3 = color or WHITE
	if textSize then
		l.TextSize = textSize
	else
		l.TextScaled = true
	end
	l.Parent = parent
	textStroke(l)
	return l
end

-- Root -----------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "YeetHUD"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = false
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.DisplayOrder = 5
screen.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = screen
local function rescale()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.55, 1.25)
	end
end
rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

-- Currency pills (top-left) ----------------------------------------------------

local function pill(y: number, icon: string, a: Color3, b: Color3): TextLabel
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(250, 46)
	frame.Position = UDim2.fromOffset(46, y)
	frame.BackgroundColor3 = WHITE
	frame.Parent = screen
	corner(frame)
	gradient(frame, a, b)
	candyStroke(frame, 4)
	local iconLabel = label(frame, icon, UDim2.fromOffset(60, 60), UDim2.fromOffset(-34, -7), 40)
	iconLabel.ZIndex = 2
	return label(frame, "0", UDim2.new(1, -40, 1, -8), UDim2.fromOffset(32, 4), nil, WHITE)
end

local coinsLabel = pill(14, "🔔", Color3.fromRGB(255, 214, 70), Color3.fromRGB(240, 150, 20))
local cheerLabel = pill(70, "🎁", Color3.fromRGB(80, 170, 255), Color3.fromRGB(30, 100, 220))
local zoneLabel = label(screen, "", UDim2.fromOffset(260, 22), UDim2.fromOffset(40, 122), 18, WHITE)
zoneLabel.TextXAlignment = Enum.TextXAlignment.Left

-- Quest tracker under the pills.
local questFrame = Instance.new("Frame")
questFrame.Size = UDim2.fromOffset(270, 140)
questFrame.Position = UDim2.fromOffset(20, 150)
questFrame.BackgroundColor3 = WOOD
questFrame.BackgroundTransparency = 0.1
questFrame.Visible = false
questFrame.Parent = screen
corner(questFrame, 14)
candyStroke(questFrame, 3)
label(questFrame, "SANTA'S QUESTS", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 4), 20, GOLD)
local questRows: { Frame } = {}
for i = 1, Config.QuestsPerDay do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -16, 0, 34)
	row.Position = UDim2.fromOffset(8, 30 + (i - 1) * 36)
	row.BackgroundColor3 = Color3.fromRGB(70, 38, 20)
	row.Parent = questFrame
	corner(row, 8)
	local text = label(row, "", UDim2.new(1, -86, 1, 0), UDim2.fromOffset(8, 0), 15)
	text.Name = "Text"
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextWrapped = true
	local claim = Instance.new("TextButton")
	claim.Name = "Claim"
	claim.Size = UDim2.fromOffset(72, 26)
	claim.Position = UDim2.new(1, -76, 0, 4)
	claim.Font = FONT
	claim.TextSize = 15
	claim.TextColor3 = WHITE
	claim.BackgroundColor3 = WHITE
	claim.Parent = row
	corner(claim, 8)
	gradient(claim, Color3.fromRGB(108, 244, 82), Color3.fromRGB(48, 198, 44))
	textStroke(claim)
	questRows[i] = row
end

-- Distance plaque (top-centre) -------------------------------------------------

local plaque = Instance.new("Frame")
plaque.AnchorPoint = Vector2.new(0.5, 0)
plaque.Size = UDim2.fromOffset(300, 92)
plaque.Position = UDim2.new(0.5, 0, 0, 8)
plaque.BackgroundColor3 = WOOD
plaque.Parent = screen
corner(plaque, 24)
gradient(plaque, Color3.fromRGB(140, 80, 44), Color3.fromRGB(96, 52, 28))
candyStroke(plaque, 5)
local flake = Instance.new("Frame")
flake.Size = UDim2.fromOffset(76, 76)
flake.Position = UDim2.fromOffset(-46, 8)
flake.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
flake.Parent = plaque
corner(flake)
candyStroke(flake, 5)
label(flake, "❄", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 46)
local distLabel = label(plaque, "DIST: 0m", UDim2.new(1, -30, 0, 36), UDim2.fromOffset(26, 6), nil, WHITE)
local comboLabel = label(plaque, "COMBO x1", UDim2.new(0.55, 0, 0, 26), UDim2.fromOffset(26, 46), nil, GOLD)
local bestLabel = label(plaque, "BEST 0m", UDim2.new(0.4, 0, 0, 22), UDim2.new(0.6, -4, 0, 49), nil, Color3.fromRGB(200, 240, 255))
-- Holly accents.
for _, x in { 0.38, 0.5, 0.62 } do
	local berry = Instance.new("Frame")
	berry.AnchorPoint = Vector2.new(0.5, 0.5)
	berry.Size = UDim2.fromOffset(14, 14)
	berry.Position = UDim2.new(x, 0, 1, 2)
	berry.BackgroundColor3 = if x == 0.5 then RED else Color3.fromRGB(40, 150, 60)
	berry.Parent = plaque
	corner(berry)
end

-- Yeti boss bar and Cheer Burst badge under the plaque.
local bossFrame = Instance.new("Frame")
bossFrame.AnchorPoint = Vector2.new(0.5, 0)
bossFrame.Size = UDim2.fromOffset(340, 34)
bossFrame.Position = UDim2.new(0.5, 0, 0, 112)
bossFrame.BackgroundColor3 = Color3.fromRGB(25, 30, 60)
bossFrame.Visible = false
bossFrame.Parent = screen
corner(bossFrame, 10)
candyStroke(bossFrame, 3)
local bossFill = Instance.new("Frame")
bossFill.Size = UDim2.fromScale(1, 1)
bossFill.BackgroundColor3 = Color3.fromRGB(90, 230, 255)
bossFill.Parent = bossFrame
corner(bossFill, 10)
gradient(bossFill, Color3.fromRGB(140, 240, 255), Color3.fromRGB(60, 150, 255))
local bossText = label(bossFrame, "HOLIDAY YETI", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 18)
bossText.ZIndex = 2

local burstLabel = label(screen, "", UDim2.fromOffset(340, 28), UDim2.new(0.5, -170, 0, 150), 22, GOLD)
burstLabel.Visible = false

-- Right-side buttons ------------------------------------------------------------

local rightColumn = Instance.new("Frame")
rightColumn.AnchorPoint = Vector2.new(1, 0.5)
rightColumn.Size = UDim2.fromOffset(90, 470)
rightColumn.Position = UDim2.new(1, -16, 0.45, 0)
rightColumn.BackgroundTransparency = 1
rightColumn.Parent = screen
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 12)
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = rightColumn

local function roundButton(order: number, icon: string, text: string, a: Color3, b: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = text
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(74, 74)
	button.BackgroundColor3 = WHITE
	button.Text = ""
	button.AutoButtonColor = true
	button.Parent = rightColumn
	corner(button)
	gradient(button, a, b)
	candyStroke(button, 5)
	label(button, icon, UDim2.fromScale(1, 0.75), UDim2.fromScale(0, 0.02), 36)
	local caption = label(button, text, UDim2.new(1, 20, 0, 20), UDim2.new(0, -10, 1, -14), 16)
	caption.Name = "Caption"
	button.MouseEnter:Connect(function()
		ClientState.PlaySound("HoverSound", nil, 0.3)
	end)
	return button
end

local green1, green2 = Color3.fromRGB(80, 200, 90), Color3.fromRGB(30, 130, 50)
local upgradesBtn = roundButton(1, "💪", "UPGRADES", green1, green2)
local throwBtnTab = roundButton(2, "☃️", "ITEMS", green1, green2)
local petsBtn = roundButton(3, "🐾", "PETS", green1, green2)
local zonesBtn = roundButton(4, "🗺️", "ZONES", green1, green2)
local camBtn = roundButton(5, "🎥", "CAM ON", Color3.fromRGB(80, 160, 255), Color3.fromRGB(30, 90, 200))

upgradesBtn.Activated:Connect(function()
	ClientState.OpenShop(1)
end)
throwBtnTab.Activated:Connect(function()
	ClientState.OpenShop(2)
end)
petsBtn.Activated:Connect(function()
	ClientState.OpenShop(3)
end)
zonesBtn.Activated:Connect(function()
	ClientState.OpenShop(4)
end)

-- Charge bar (bottom-centre) ---------------------------------------------------

local chargeRoot = Instance.new("Frame")
chargeRoot.AnchorPoint = Vector2.new(0.5, 1)
chargeRoot.Size = UDim2.fromOffset(560, 110)
chargeRoot.Position = UDim2.new(0.5, 0, 1, -14)
chargeRoot.BackgroundTransparency = 1
chargeRoot.Parent = screen
local powerTitle = label(chargeRoot, "POWER!", UDim2.fromOffset(220, 40), UDim2.new(0.5, -110, 0, 0), nil, GOLD)
local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 38)
bar.Position = UDim2.fromOffset(0, 42)
bar.BackgroundColor3 = WHITE
bar.ClipsDescendants = false
bar.Parent = chargeRoot
corner(bar, 19)
candyStroke(bar, 5)
local barGrad = Instance.new("UIGradient")
barGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 50, 40)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 210, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 210, 70)),
})
barGrad.Parent = bar
local sweet = Instance.new("Frame")
sweet.Name = "SweetSpot"
sweet.Size = UDim2.fromScale(0.1, 1)
sweet.BackgroundColor3 = GOLD
sweet.BackgroundTransparency = 0.15
sweet.Parent = bar
corner(sweet, 8)
local sweetStroke = Instance.new("UIStroke")
sweetStroke.Thickness = 3
sweetStroke.Color = WHITE
sweetStroke.Parent = sweet
local needle = Instance.new("Frame")
needle.AnchorPoint = Vector2.new(0.5, 0.5)
needle.Size = UDim2.new(0, 8, 1, 18)
needle.Position = UDim2.fromScale(0, 0.5)
needle.BackgroundColor3 = WHITE
needle.ZIndex = 3
needle.Parent = bar
corner(needle, 4)
local needleStroke = Instance.new("UIStroke")
needleStroke.Thickness = 2
needleStroke.Color = DARK
needleStroke.Parent = needle
label(chargeRoot, "weak", UDim2.fromOffset(120, 22), UDim2.new(0.05, 0, 0, 86), 18, Color3.fromRGB(255, 90, 80))
label(chargeRoot, "building", UDim2.fromOffset(120, 22), UDim2.new(0.5, -60, 0, 86), 18, Color3.fromRGB(255, 220, 70))
local sweetLabel = label(chargeRoot, "sweet spot", UDim2.fromOffset(120, 22), UDim2.new(0.8, -60, 0, 86), 18, Color3.fromRGB(110, 240, 110))
local hint = label(screen, "", UDim2.fromOffset(520, 28), UDim2.new(0.5, -260, 1, -160), 22, WHITE)

-- THROW button (bottom-right) --------------------------------------------------

local throwButton = Instance.new("TextButton")
throwButton.Name = "ThrowButton"
throwButton.AnchorPoint = Vector2.new(1, 1)
throwButton.Size = UDim2.fromOffset(190, 80)
throwButton.Position = UDim2.new(1, -22, 1, -22)
throwButton.BackgroundColor3 = WHITE
throwButton.Font = FONT
throwButton.Text = "THROW!"
throwButton.TextSize = 40
throwButton.TextColor3 = WHITE
throwButton.AutoButtonColor = false
throwButton.Parent = screen
corner(throwButton, 24)
gradient(throwButton, Color3.fromRGB(108, 244, 82), Color3.fromRGB(38, 168, 44))
candyStroke(throwButton, 6)
textStroke(throwButton, 3)
HUD.ThrowButton = throwButton

-- Popups and toasts -------------------------------------------------------------

local toastList = Instance.new("Frame")
toastList.AnchorPoint = Vector2.new(0.5, 0)
toastList.Size = UDim2.fromOffset(520, 200)
toastList.Position = UDim2.new(0.5, 0, 0, 190)
toastList.BackgroundTransparency = 1
toastList.Parent = screen
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastList

function HUD.Toast(text: string, color: Color3?)
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromOffset(520, 34)
	t.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
	t.BackgroundTransparency = 0.25
	t.Font = FONT
	t.TextSize = 22
	t.TextColor3 = color or WHITE
	t.Text = text
	t.TextWrapped = true
	t.Parent = toastList
	corner(t, 10)
	textStroke(t)
	task.delay(3, function()
		TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		t:Destroy()
	end)
	if #toastList:GetChildren() > 5 then
		for _, child in toastList:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end
end

-- Floating "+250 Coins!" style text. `screenPos` defaults to the screen centre.
function HUD.Popup(text: string, color: Color3?, screenPos: Vector2?, big: boolean?)
	local p = Instance.new("TextLabel")
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Size = UDim2.fromOffset(if big then 520 else 320, if big then 80 else 48)
	local cam = workspace.CurrentCamera
	local center = if cam then cam.ViewportSize / 2 / uiScale.Scale else Vector2.new(640, 360)
	local pos = if screenPos then screenPos / uiScale.Scale else center - Vector2.new(0, 60)
	p.Position = UDim2.fromOffset(pos.X, pos.Y)
	p.BackgroundTransparency = 1
	p.Font = FONT
	p.TextScaled = true
	p.Text = text
	p.TextColor3 = color or GOLD
	p.ZIndex = 10
	p.Parent = screen
	textStroke(p, 3)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = p
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(p, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(pos.X, pos.Y - 80),
	}):Play()
	task.delay(1.0, function()
		TweenService:Create(p, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		task.wait(0.45)
		p:Destroy()
	end)
end

-- Coins fly from screen centre into the coin pill.
local VFX = require(script.Parent:WaitForChild("VFX"))
function HUD.FlyCoins(count: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local k = uiScale.Scale
	local from = cam.ViewportSize / 2 / k
	local pillPos = (coinsLabel.AbsolutePosition + coinsLabel.AbsoluteSize / 2) / k
	VFX.FlyCoins(screen, from, pillPos, count)
end

-- Setters ----------------------------------------------------------------------

function HUD.SetCharge(charge: number, charging: boolean)
	needle.Position = UDim2.fromScale(math.clamp(charge, 0, 1), 0.5)
	powerTitle.Text = if charging then (if charge >= 0.999 then "MAX!" else "POWER!") else "HOLD TO CHARGE"
	powerTitle.TextColor3 = if charging then GOLD else WHITE
end

function HUD.SetSweetSpot(lo: number, hi: number)
	sweet.Position = UDim2.fromScale(lo, 0)
	sweet.Size = UDim2.fromScale(hi - lo, 1)
	sweetLabel.Position = UDim2.new((lo + hi) / 2, -60, 0, 86)
end

function HUD.SetPerfectFlash(on: boolean)
	sweetStroke.Color = if on then Color3.fromRGB(255, 255, 120) else WHITE
	sweetStroke.Thickness = if on then 5 else 3
end

function HUD.SetOnPad(onPad: boolean, text: string?)
	chargeRoot.Visible = onPad
	hint.Text = text or ""
	throwButton.Visible = onPad
end

function HUD.SetDistance(distance: number)
	distLabel.Text = "DIST: " .. Formulas.FormatNumber(distance) .. "m"
end

function HUD.SetCombo(combo: number)
	comboLabel.Text = "COMBO x" .. combo
	if combo > 1 then
		local s = Instance.new("UIScale")
		s.Scale = 1.4
		s.Parent = comboLabel
		TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(0.35, function()
			s:Destroy()
		end)
	end
end

function HUD.SetFollowCam(enabled: boolean)
	(camBtn:FindFirstChild("Caption") :: TextLabel).Text = if enabled then "CAM ON" else "CAM OFF"
end
HUD.CamButton = camBtn

local function bump(lbl: TextLabel)
	local s = lbl:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Scale = 1.2
	s.Parent = lbl
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local lastCoins = -1
local function renderState(state: Formulas.State)
	if lastCoins >= 0 and math.floor(state.Coins) ~= lastCoins then
		bump(coinsLabel)
	end
	lastCoins = math.floor(state.Coins)
	coinsLabel.Text = Formulas.FormatNumber(state.Coins) .. " Coins"
	cheerLabel.Text = Formulas.FormatNumber(state.Cheer) .. " Cheer"
	bestLabel.Text = "BEST " .. Formulas.FormatNumber(state.BestDistance) .. "m"
	local zone = Config.Zones[state.CurrentZone]
	zoneLabel.Text = "📍 " .. (if zone then zone.Name else "") .. (if state.Rebirths > 0 then "   ⭐x" .. Formulas.RebirthMultiplier(state) else "")
	HUD.SetFollowCam(state.FollowCam)
	local lo, hi = Formulas.SweetSpotRange(state)
	HUD.SetSweetSpot(lo, hi)
	bossFrame.Visible = state.CurrentZone == 3

	-- Quests
	for i, row in questRows do
		local entry = state.Quests.Active[i]
		local quest = entry and Config.GetQuest(entry.Id)
		row.Visible = quest ~= nil
		if entry and quest then
			local text = row:FindFirstChild("Text") :: TextLabel
			local claim = row:FindFirstChild("Claim") :: TextButton
			text.Text = quest.Text .. "  " .. math.min(entry.Progress, quest.Goal) .. "/" .. quest.Goal
			claim.Visible = true
			claim:SetAttribute("QuestId", entry.Id)
			if entry.Claimed then
				claim.Text = "DONE ✓"
				claim.AutoButtonColor = false
			elseif entry.Progress >= quest.Goal then
				claim.Text = "CLAIM"
				claim.AutoButtonColor = true
			else
				claim.Text = Formulas.FormatNumber(quest.Reward)
				claim.AutoButtonColor = false
			end
		end
	end
end

for _, row in questRows do
	local claim = row:FindFirstChild("Claim") :: TextButton
	claim.Activated:Connect(function()
		local id = claim:GetAttribute("QuestId")
		if type(id) == "string" and claim.Text == "CLAIM" then
			local ok, message = Remotes.Function("ClaimQuest"):InvokeServer(id)
			ClientState.PlaySound(if ok then "ClaimSound" else "FailSound")
			HUD.Toast(message, if ok then GOLD else Color3.fromRGB(255, 120, 120))
		end
	end)
end

ClientState.Changed:Connect(renderState)
if ClientState.State then
	renderState(ClientState.State)
end
ClientState.ToastRequested:Connect(HUD.Toast)
ClientState.QuestsRequested:Connect(function()
	questFrame.Visible = not questFrame.Visible
	ClientState.PlaySound(if questFrame.Visible then "OpenFrameSound" else "CloseSound")
end)
-- Show quests by default on wide screens.
task.delay(3, function()
	local cam = workspace.CurrentCamera
	if cam and cam.ViewportSize.X > 900 then
		questFrame.Visible = true
	end
end)

Remotes.Event("BossUpdate").OnClientEvent:Connect(function(health: number, maxHealth: number, alive: boolean)
	TweenService:Create(bossFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1) }):Play()
	bossText.Text = if alive then "HOLIDAY YETI  " .. Formulas.FormatNumber(health) .. " / " .. Formulas.FormatNumber(maxHealth) else "YETI DEFEATED! Respawning..."
end)

Remotes.Event("CheerBurst").OnClientEvent:Connect(function(endsAt: number)
	burstLabel.Visible = true
	task.spawn(function()
		while workspace:GetServerTimeNow() < endsAt do
			burstLabel.Text = "✨ SERVER CHEER BURST x2  " .. math.ceil(endsAt - workspace:GetServerTimeNow()) .. "s ✨"
			task.wait(0.25)
		end
		burstLabel.Visible = false
	end)
end)

return HUD
