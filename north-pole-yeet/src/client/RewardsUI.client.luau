--!strict
-- Reward-loop UI: left-side DAILY / GIFTS / SPIN buttons and their panels
-- (7-day login streak, session playtime gifts, Lucky Wheel), active boost
-- badges, the distance milestone bar, celebratory reward popups and the
-- server-wide announcement banner. Server side lives in RewardsService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local HUD = require(script.Parent:WaitForChild("HUD"))

type State = Formulas.State
type RewardResult = { Kind: string, Amount: number, Id: string?, Text: string, Pets: { string }? }

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local RED = Color3.fromRGB(220, 38, 50)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)
local GOLD = Color3.fromRGB(255, 205, 60)
local WOOD = Color3.fromRGB(110, 62, 34)
local DARK = Color3.fromRGB(60, 30, 14)
local CARD = Color3.fromRGB(70, 38, 20)
local ICE = Color3.fromRGB(200, 240, 255)
local FAIL = Color3.fromRGB(255, 120, 120)
local GREEN1, GREEN2 = Color3.fromRGB(108, 244, 82), Color3.fromRGB(48, 198, 44)
local SEQ_GREEN = ColorSequence.new(GREEN1, GREEN2)
local SEQ_GRAY = ColorSequence.new(Color3.fromRGB(170, 170, 185), Color3.fromRGB(120, 120, 135))
local SEQ_GOLD = ColorSequence.new(Color3.fromRGB(255, 224, 66), Color3.fromRGB(255, 162, 24))

-- UI helpers (same look as HUD.luau) ---------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0)
	c.Parent = parent
end

local function candyStroke(parent: GuiObject, thickness: number): UIStroke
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

local function plainStroke(parent: GuiObject, thickness: number, color: Color3): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function textStroke(lbl: TextLabel | TextButton, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or DARK
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = lbl
end

local function gradient(parent: Instance, a: Color3, b: Color3, rotation: number?): UIGradient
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

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, textSize: number): (TextButton, UIGradient)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = WHITE
	b.Font = FONT
	b.Text = text
	b.TextSize = textSize
	b.TextColor3 = WHITE
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 12)
	local g = gradient(b, GREEN1, GREEN2)
	textStroke(b)
	return b, g
end

local function setButtonStyle(b: TextButton, g: UIGradient, seq: ColorSequence, enabled: boolean)
	g.Color = seq
	b.AutoButtonColor = enabled
end

local function fmtTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

local function fmtShort(seconds: number): string
	if seconds >= 3600 then
		local s = math.ceil(seconds)
		return string.format("%dh%02dm", s // 3600, (s % 3600) // 60)
	end
	return fmtTime(seconds)
end

local function getBoost(id: string?): Config.Boost?
	for _, b in Config.Boosts do
		if b.Id == id then
			return b
		end
	end
	return nil
end

-- Icon and colour for a reward kind (popups and cards).
local function rewardStyle(kind: string, id: string?): (string, Color3)
	if kind == "Coins" then
		return "🔔", GOLD
	elseif kind == "Spins" then
		return "🎡", Color3.fromRGB(190, 90, 255)
	elseif kind == "Egg" then
		return "🥚", Color3.fromRGB(255, 110, 220)
	elseif kind == "Boost" then
		local b = getBoost(id)
		if b then
			return b.Icon, b.Color
		end
		return "⚡", Color3.fromRGB(80, 160, 255)
	end
	return "🎁", GOLD
end

-- Screens ----------------------------------------------------------------------

local scales: { UIScale } = {}

local function makeScreen(name: string, order: number): ScreenGui
	local s = Instance.new("ScreenGui")
	s.Name = name
	s.ResetOnSpawn = false
	s.IgnoreGuiInset = false
	s.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	s.DisplayOrder = order
	s.Parent = playerGui
	local u = Instance.new("UIScale")
	u.Parent = s
	table.insert(scales, u)
	return s
end

-- Above the HUD (5), below the egg hatch (30).
local screen = makeScreen("RewardsUI", 6)
local fxScreen = makeScreen("RewardsFX", 25)

local function rescale()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		local s = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.55, 1.25)
		for _, u in scales do
			u.Scale = s
		end
	end
end
rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

-- Size of the screen in (unscaled) layout pixels.
local function canvasSize(): Vector2
	return screen.AbsoluteSize / math.max(scales[1].Scale, 0.01)
end

local function invoke(name: string, ...: any): (boolean, string, any)
	local fn = Remotes.Function(name)
	local success, ok, message, result = pcall(fn.InvokeServer, fn, ...)
	if not success then
		return false, "Connection hiccup, try again!", nil
	end
	return ok == true, if type(message) == "string" then message else "", result
end

local function fail(message: string)
	ClientState.PlaySound("FailSound")
	if message ~= "" then
		ClientState.Toast(message, FAIL)
	end
end

-- Confetti -----------------------------------------------------------------------

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 70, 80),
	Color3.fromRGB(255, 205, 60),
	Color3.fromRGB(90, 220, 110),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(255, 120, 220),
	WHITE,
}
local CONFETTI_EMOJI = { "🎉", "✨", "⭐", "❄️", "🎊" }
local rng = Random.new()

local function confetti(count: number, origin: UDim2)
	for i = 1, count do
		local piece: GuiObject
		if i % 4 == 0 then
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromOffset(34, 34)
			l.Font = FONT
			l.TextSize = 28
			l.Text = CONFETTI_EMOJI[rng:NextInteger(1, #CONFETTI_EMOJI)]
			piece = l
		else
			local f = Instance.new("Frame")
			f.Size = UDim2.fromOffset(rng:NextInteger(8, 14), rng:NextInteger(12, 22))
			f.BackgroundColor3 = CONFETTI_COLORS[rng:NextInteger(1, #CONFETTI_COLORS)]
			f.BorderSizePixel = 0
			piece = f
		end
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = origin
		piece.Rotation = rng:NextNumber(0, 360)
		piece.ZIndex = 8
		piece.Parent = fxScreen
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(160, 420)
		local target = origin + UDim2.fromOffset(math.cos(angle) * dist, math.sin(angle) * dist * 0.7 - 60)
		local duration = rng:NextNumber(0.8, 1.4)
		TweenService:Create(piece, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = target,
			Rotation = piece.Rotation + rng:NextNumber(-540, 540),
		}):Play()
		task.delay(duration, function()
			local fade = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local goal: { [string]: any } = { Position = target + UDim2.fromOffset(0, 90) }
			if piece:IsA("TextLabel") then
				goal.TextTransparency = 1
			else
				goal.BackgroundTransparency = 1
			end
			TweenService:Create(piece, fade, goal):Play()
			task.wait(0.65)
			piece:Destroy()
		end)
	end
end

-- Reward popup (queued) -----------------------------------------------------------

type PopupItem = {
	Title: string,
	Text: string,
	Icon: string,
	Color: Color3,
	Sound: string,
	Wide: boolean,
	After: (() -> ())?,
}

local popupQueue: { PopupItem } = {}
local popupRunning = false

local function showPopupNow(item: PopupItem)
	local root = Instance.new("Frame")
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.45)
	root.Size = UDim2.fromOffset(if item.Wide then 620 else 460, 250)
	root.BackgroundTransparency = 1
	root.ZIndex = 4
	root.Parent = fxScreen
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = root

	-- Spinning sunburst behind the card.
	local rays = Instance.new("Frame")
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(640, 640)
	rays.BackgroundTransparency = 1
	rays.ZIndex = 1
	rays.Parent = root
	for i = 0, 5 do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 70, 1, 0)
		ray.Rotation = i * 30
		ray.BackgroundColor3 = item.Color:Lerp(WHITE, 0.4)
		ray.BackgroundTransparency = 0.35
		ray.BorderSizePixel = 0
		ray.ZIndex = 1
		ray.Parent = rays
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
	end
	local spin = TweenService:Create(rays, TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
	spin:Play()

	local card = Instance.new("TextButton")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = WHITE
	card.Text = ""
	card.AutoButtonColor = false
	card.ZIndex = 2
	card.Parent = root
	corner(card, 28)
	gradient(card, item.Color:Lerp(WHITE, 0.15), item.Color:Lerp(BLACK, 0.35))
	candyStroke(card, 6)
	local title = label(card, item.Title, UDim2.new(1, -40, 0, 52), UDim2.fromOffset(20, 10), nil, GOLD)
	textStroke(title, 3)
	label(card, item.Icon, UDim2.new(1, 0, 0, 76), UDim2.fromOffset(0, 64), 64)
	local text = label(card, item.Text, UDim2.new(1, -40, 0, 50), UDim2.fromOffset(20, 146), nil, WHITE)
	textStroke(text, 3)
	local hint = label(card, "tap to continue", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 222), 14, ICE)
	hint.TextTransparency = 0.25

	ClientState.PlaySound(item.Sound)
	confetti(if item.Wide then 56 else 40, UDim2.fromScale(0.5, 0.45))
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local done = false
	card.Activated:Connect(function()
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < 2.8 do
		task.wait(0.05)
	end
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
	task.wait(0.22)
	spin:Cancel()
	root:Destroy()
end

local function queuePopup(item: PopupItem)
	table.insert(popupQueue, item)
	if popupRunning then
		return
	end
	popupRunning = true
	task.spawn(function()
		while #popupQueue > 0 do
			local nextItem = table.remove(popupQueue, 1) :: PopupItem
			showPopupNow(nextItem)
			if nextItem.After then
				task.spawn(nextItem.After)
			end
			task.wait(0.15)
		end
		popupRunning = false
	end)
end

local function showReward(result: RewardResult)
	local icon, color = rewardStyle(result.Kind, result.Id)
	local pets = result.Pets
	local isCoins = result.Kind == "Coins"
	queuePopup({
		Title = "YOU GOT!",
		Text = result.Text,
		Icon = icon,
		Color = color,
		Sound = if result.Kind == "Egg" or result.Kind == "Spins" then "ConfettiSound" else "PurchaseSound",
		Wide = false,
		After = function()
			if isCoins then
				HUD.FlyCoins(12)
			end
			if pets and #pets > 0 then
				ClientState.PlayHatch(pets)
			end
		end,
	})
end

-- Panels -------------------------------------------------------------------------

type Panel = { Name: string, Frame: Frame, Scale: UIScale, Size: Vector2 }

local panels: { [string]: Panel } = {}
local currentPanel: Panel? = nil

local scrim = Instance.new("TextButton")
scrim.Name = "Scrim"
scrim.Size = UDim2.fromScale(1, 1)
scrim.BackgroundColor3 = BLACK
scrim.BackgroundTransparency = 0.45
scrim.Text = ""
scrim.AutoButtonColor = false
scrim.Visible = false
scrim.ZIndex = 20
scrim.Parent = screen

local function closePanel(instant: boolean?)
	local p = currentPanel
	if not p then
		return
	end
	currentPanel = nil
	scrim.Visible = false
	if instant then
		p.Frame.Visible = false
		return
	end
	ClientState.PlaySound("CloseSound")
	local tween = TweenService:Create(p.Scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
		Scale = p.Scale.Scale * 0.6,
	})
	tween.Completed:Once(function()
		if currentPanel ~= p then
			p.Frame.Visible = false
		end
	end)
	tween:Play()
end

local refresh: () -> () -- defined below, once every widget exists

local function openPanel(name: string)
	local p = panels[name]
	if not p then
		return
	end
	if currentPanel == p then
		closePanel()
		return
	end
	closePanel(true)
	currentPanel = p
	scrim.Visible = true
	p.Frame.Visible = true
	refresh()
	ClientState.PlaySound("OpenFrameSound")
	local canvas = canvasSize()
	local target = math.min(1, (canvas.Y - 70) / p.Size.Y, (canvas.X - 40) / p.Size.X)
	p.Scale.Scale = target * 0.6
	TweenService:Create(p.Scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
end

local function makePanel(name: string, title: string, w: number, h: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name .. "Panel"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(w, h)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.BackgroundColor3 = WOOD
	frame.Visible = false
	frame.ZIndex = 21
	frame.Parent = screen
	corner(frame, 24)
	gradient(frame, Color3.fromRGB(140, 80, 44), Color3.fromRGB(96, 52, 28))
	candyStroke(frame, 6)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local ribbon = Instance.new("Frame")
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Size = UDim2.fromOffset(math.min(w - 120, 340), 50)
	ribbon.Position = UDim2.new(0.5, 0, 0, 0)
	ribbon.BackgroundColor3 = WHITE
	ribbon.ZIndex = 3
	ribbon.Parent = frame
	corner(ribbon)
	gradient(ribbon, Color3.fromRGB(240, 60, 70), Color3.fromRGB(180, 20, 35))
	candyStroke(ribbon, 4)
	local titleLabel = label(ribbon, title, UDim2.new(1, -30, 1, -12), UDim2.fromOffset(15, 6), nil, GOLD)
	titleLabel.ZIndex = 3

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Size = UDim2.fromOffset(50, 50)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.BackgroundColor3 = WHITE
	close.Font = FONT
	close.Text = "X"
	close.TextSize = 30
	close.TextColor3 = WHITE
	close.ZIndex = 3
	close.Parent = frame
	corner(close)
	gradient(close, Color3.fromRGB(255, 90, 90), Color3.fromRGB(200, 30, 40))
	candyStroke(close, 4)
	textStroke(close)
	close.Activated:Connect(function()
		closePanel()
	end)

	panels[name] = { Name = name, Frame = frame, Scale = scale, Size = Vector2.new(w, h) }
	return frame
end

scrim.Activated:Connect(function()
	closePanel()
end)
ClientState.OpenShopRequested:Connect(function()
	closePanel(true)
end)

-- Left-side reward buttons ---------------------------------------------------------
-- Below the quest tracker (20,150 270x140) and the milestone bar (y 298-324);
-- the three buttons end around y 576, well above the QA tour button (bottom-left).

type SideButton = { Button: TextButton, Badge: Frame, Glow: Frame, Timer: TextLabel }

local SIDE_X, SIDE_Y, SIDE_STEP, SIDE_SIZE = 20, 336, 82, 64

local function sideButton(index: number, icon: string, text: string, a: Color3, b: Color3): SideButton
	local holder = Instance.new("Frame")
	holder.Name = text
	holder.Size = UDim2.fromOffset(SIDE_SIZE, SIDE_SIZE)
	holder.Position = UDim2.fromOffset(SIDE_X, SIDE_Y + (index - 1) * SIDE_STEP)
	holder.BackgroundTransparency = 1
	holder.Parent = screen

	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromOffset(SIDE_SIZE + 26, SIDE_SIZE + 26)
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = 0.45
	glow.Visible = false
	glow.ZIndex = 1
	glow.Parent = holder
	corner(glow)
	local glowScale = Instance.new("UIScale")
	glowScale.Parent = glow
	local pulse = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(glowScale, pulse, { Scale = 0.78 }):Play()
	TweenService:Create(glow, pulse, { BackgroundTransparency = 0.85 }):Play()

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = WHITE
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.ZIndex = 2
	btn.Parent = holder
	corner(btn)
	gradient(btn, a, b)
	candyStroke(btn, 5)
	label(btn, icon, UDim2.fromScale(1, 0.75), UDim2.fromScale(0, 0.02), 32)
	label(btn, text, UDim2.new(1, 20, 0, 20), UDim2.new(0, -10, 1, -14), 15)
	btn.MouseEnter:Connect(function()
		ClientState.PlaySound("HoverSound", nil, 0.3)
	end)

	local badge = Instance.new("Frame")
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Size = UDim2.fromOffset(24, 24)
	badge.Position = UDim2.new(1, -6, 0, 6)
	badge.BackgroundColor3 = RED
	badge.Visible = false
	badge.Parent = btn
	corner(badge)
	plainStroke(badge, 2, WHITE)
	label(badge, "!", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 18)

	local timer = label(holder, "", UDim2.fromOffset(64, 22), UDim2.new(1, -4, 0.5, -8), 15, WHITE)
	timer.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
	timer.BackgroundTransparency = 0.2
	timer.ZIndex = 3
	timer.Visible = false
	corner(timer, 8)

	return { Button = btn, Badge = badge, Glow = glow, Timer = timer }
end

local dailyBtn = sideButton(1, "📅", "DAILY", Color3.fromRGB(255, 110, 110), Color3.fromRGB(200, 30, 45))
local giftsBtn = sideButton(2, "🎁", "GIFTS", Color3.fromRGB(80, 200, 90), Color3.fromRGB(30, 130, 50))
local spinBtn = sideButton(3, "🎡", "SPIN", Color3.fromRGB(190, 110, 255), Color3.fromRGB(110, 40, 200))

dailyBtn.Button.Activated:Connect(function()
	openPanel("Daily")
end)
giftsBtn.Button.Activated:Connect(function()
	openPanel("Gifts")
end)
spinBtn.Button.Activated:Connect(function()
	openPanel("Wheel")
end)

local function setSideState(sb: SideButton, ready: boolean, timerText: string?)
	sb.Badge.Visible = ready
	sb.Glow.Visible = ready
	sb.Timer.Visible = timerText ~= nil
	sb.Timer.Text = timerText or ""
end

-- Milestone bar (under the quest tracker) ---------------------------------------------

local msFrame = Instance.new("Frame")
msFrame.Size = UDim2.fromOffset(270, 26)
msFrame.Position = UDim2.fromOffset(20, 298)
msFrame.BackgroundColor3 = Color3.fromRGB(25, 30, 60)
msFrame.Parent = screen
corner(msFrame, 10)
candyStroke(msFrame, 3)
local msFill = Instance.new("Frame")
msFill.Size = UDim2.fromScale(0, 1)
msFill.BackgroundColor3 = WHITE
msFill.Parent = msFrame
corner(msFill, 10)
gradient(msFill, Color3.fromRGB(255, 224, 66), Color3.fromRGB(255, 150, 30))
local msText = label(msFrame, "", UDim2.new(1, -12, 1, -6), UDim2.fromOffset(6, 3), nil, WHITE)
msText.ZIndex = 2
local msScale = Instance.new("UIScale")
msScale.Parent = msFrame

-- Boost badges (column right of the reward buttons) ------------------------------------

local boostColumn = Instance.new("Frame")
boostColumn.Size = UDim2.fromOffset(140, 120)
boostColumn.Position = UDim2.fromOffset(150, SIDE_Y)
boostColumn.BackgroundTransparency = 1
boostColumn.Parent = screen
local boostLayout = Instance.new("UIListLayout")
boostLayout.Padding = UDim.new(0, 6)
boostLayout.SortOrder = Enum.SortOrder.LayoutOrder
boostLayout.Parent = boostColumn

local boostPills: { [string]: TextLabel } = {}
for i, boost in Config.Boosts do
	local pillFrame = Instance.new("Frame")
	pillFrame.Name = boost.Id
	pillFrame.LayoutOrder = i
	pillFrame.Size = UDim2.fromOffset(134, 30)
	pillFrame.BackgroundColor3 = WHITE
	pillFrame.Visible = false
	pillFrame.Parent = boostColumn
	corner(pillFrame)
	gradient(pillFrame, boost.Color:Lerp(WHITE, 0.15), boost.Color:Lerp(BLACK, 0.3))
	plainStroke(pillFrame, 2, WHITE)
	boostPills[boost.Id] = label(pillFrame, "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), nil, WHITE)
end

-- Daily rewards panel ------------------------------------------------------------------

local dailyFrame = makePanel("Daily", "DAILY REWARDS", 830, 340)
local streakLabel = label(dailyFrame, "", UDim2.new(1, -120, 0, 30), UDim2.fromOffset(60, 36), 24, WHITE)
local dailyInfo = label(dailyFrame, "", UDim2.new(1, -40, 0, 24), UDim2.new(0, 20, 1, -34), 20, ICE)

type DayCard = {
	Frame: Frame,
	Stroke: UIStroke,
	Reward: TextLabel,
	Status: TextLabel,
	Claim: TextButton,
	Tick: Frame,
}

local dayCards: { DayCard } = {}
local claimBusy = false

local function claimDaily()
	if claimBusy then
		return
	end
	claimBusy = true
	local ok, message, result = invoke("ClaimDaily")
	claimBusy = false
	if ok and type(result) == "table" then
		closePanel()
		showReward(result :: RewardResult)
	else
		fail(message)
	end
end

do
	local x = 22
	for i, reward in Config.DailyRewards do
		local big = i == #Config.DailyRewards
		local w = if big then 150 else 96
		local h = if big then 222 else 200
		local card = Instance.new("Frame")
		card.Size = UDim2.fromOffset(w, h)
		card.Position = UDim2.fromOffset(x, if big then 74 else 85)
		card.BackgroundColor3 = if big then WHITE else CARD
		card.Parent = dailyFrame
		corner(card, 14)
		if big then
			gradient(card, Color3.fromRGB(255, 214, 70), Color3.fromRGB(220, 130, 20))
		end
		local stroke = plainStroke(card, 2, Color3.fromRGB(150, 95, 55))
		label(card, (if big then "⭐ DAY " else "DAY ") .. i, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 6), if big then 22 else 18, if big then WHITE else GOLD)
		local icon, _ = rewardStyle(reward.Kind, reward.Id)
		label(card, icon, UDim2.new(1, 0, 0, if big then 70 else 54), UDim2.fromOffset(0, 30), if big then 58 else 40)
		local rewardTop = if big then 102 else 86
		local rewardLabel = label(card, "", UDim2.new(1, -8, 0, 46), UDim2.fromOffset(4, rewardTop), if big then 20 else 16, WHITE)
		rewardLabel.TextWrapped = true
		local status = label(card, "", UDim2.new(1, -8, 0, 32), UDim2.new(0, 4, 1, -40), 16, ICE)
		local claim, _ = button(card, "CLAIM!", UDim2.new(1, -12, 0, 34), UDim2.new(0, 6, 1, -42), 18)
		claim.Visible = false
		claim.Activated:Connect(claimDaily)
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = UDim2.fromOffset(30, 30)
		tick.Position = UDim2.new(1, -4, 0, 4)
		tick.BackgroundColor3 = Color3.fromRGB(48, 198, 44)
		tick.Visible = false
		tick.ZIndex = 2
		tick.Parent = card
		corner(tick)
		plainStroke(tick, 2, WHITE)
		label(tick, "✓", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 20).ZIndex = 2
		dayCards[i] = { Frame = card, Stroke = stroke, Reward = rewardLabel, Status = status, Claim = claim, Tick = tick }
		x += w + 10
	end
end

local function renderDaily(state: State, now: number)
	local ready = Formulas.DailyReady(state, now)
	local nextIndex = Formulas.NextDailyIndex(state, now)
	local claimedUpTo = if ready then nextIndex - 1 else state.DailyStreak
	local todayIndex = if ready then nextIndex else state.DailyStreak
	for i, card in dayCards do
		local reward = Config.DailyRewards[i]
		card.Reward.Text = Formulas.RewardText(state, reward)
		local claimed = i <= claimedUpTo
		local isToday = i == todayIndex
		card.Tick.Visible = claimed
		card.Claim.Visible = isToday and ready
		card.Status.Visible = not card.Claim.Visible
		if claimed then
			card.Status.Text = "CLAIMED"
			card.Status.TextColor3 = Color3.fromRGB(140, 255, 120)
		elseif not ready and i == claimedUpTo + 1 then
			card.Status.Text = "TOMORROW"
			card.Status.TextColor3 = GOLD
		else
			card.Status.Text = "🔒"
			card.Status.TextColor3 = ICE
		end
		card.Stroke.Color = if isToday then GOLD else Color3.fromRGB(150, 95, 55)
		card.Stroke.Thickness = if isToday then 4 else 2
		if i ~= #dayCards then
			card.Frame.BackgroundColor3 = if claimed then Color3.fromRGB(50, 95, 40) elseif isToday then Color3.fromRGB(130, 78, 34) else CARD
		end
	end
	local days = claimedUpTo .. (if claimedUpTo == 1 then " day" else " days")
	if ready then
		streakLabel.Text = if claimedUpTo > 0 then "🔥 Streak: " .. days .. " — don't break it!" else "🔥 Log in every day for bigger rewards!"
		dailyInfo.Text = "Day " .. nextIndex .. " is ready — claim it now!"
	else
		streakLabel.Text = "🔥 Streak: " .. days .. " — come back tomorrow!"
		dailyInfo.Text = "Next reward in " .. fmtTime((Formulas.Today(now) + 1) * 86400 - now)
	end
end

-- Playtime gifts panel -----------------------------------------------------------------

local giftsFrame = makePanel("Gifts", "PLAYTIME GIFTS", 680, 412)
local giftsInfo = label(giftsFrame, "", UDim2.new(1, -120, 0, 28), UDim2.fromOffset(60, 36), 22, WHITE)

type GiftCard = { Frame: Frame, Stroke: UIStroke, Icon: TextLabel, Reward: TextLabel, Status: TextLabel, Claim: TextButton }
local giftCards: { GiftCard } = {}
local giftBusy = false

local function claimGift(index: number)
	if giftBusy then
		return
	end
	giftBusy = true
	local ok, message, result = invoke("ClaimGift", index)
	giftBusy = false
	if ok and type(result) == "table" then
		showReward(result :: RewardResult)
	else
		fail(message)
	end
end

do
	local perRow = 4
	local count = #Config.PlaytimeGifts
	for i, gift in Config.PlaytimeGifts do
		local row = (i - 1) // perRow
		local col = (i - 1) % perRow
		local inRow = math.min(perRow, count - row * perRow)
		local xPad = (perRow - inRow) * 162 / 2
		local card = Instance.new("Frame")
		card.Size = UDim2.fromOffset(150, 150)
		card.Position = UDim2.fromOffset(22 + xPad + col * 162, 76 + row * 162)
		card.BackgroundColor3 = CARD
		card.Parent = giftsFrame
		corner(card, 14)
		local stroke = plainStroke(card, 2, Color3.fromRGB(150, 95, 55))
		label(card, gift.Minutes .. " MIN", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 5), 20, GOLD)
		local icon = label(card, "🎁", UDim2.new(1, 0, 0, 46), UDim2.fromOffset(0, 27), 38)
		local rewardLabel = label(card, "", UDim2.new(1, -8, 0, 34), UDim2.fromOffset(4, 74), 15, WHITE)
		rewardLabel.TextWrapped = true
		local status = label(card, "", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 112), 18, ICE)
		local claim, _ = button(card, "CLAIM!", UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 110), 18)
		claim.Visible = false
		claim.Activated:Connect(function()
			claimGift(i)
		end)
		giftCards[i] = { Frame = card, Stroke = stroke, Icon = icon, Reward = rewardLabel, Status = status, Claim = claim }
	end
end

-- Returns whether any gift is ready and the seconds until the next locked one.
local function giftSummary(state: State, now: number): (boolean, number?)
	local anyReady = false
	local nextIn: number? = nil
	for i, gift in Config.PlaytimeGifts do
		if not state.GiftsClaimed[tostring(i)] then
			if Formulas.GiftReady(state, i, now) then
				anyReady = true
			else
				local left = gift.Minutes * 60 - (now - state.SessionStart)
				if nextIn == nil or left < nextIn then
					nextIn = left
				end
			end
		end
	end
	return anyReady, nextIn
end

local function renderGifts(state: State, now: number)
	local elapsed = math.max(0, now - state.SessionStart)
	for i, card in giftCards do
		local gift = Config.PlaytimeGifts[i]
		card.Reward.Text = Formulas.RewardText(state, gift.Reward)
		local opened = state.GiftsClaimed[tostring(i)] == true
		local ready = Formulas.GiftReady(state, i, now)
		card.Claim.Visible = ready
		card.Status.Visible = not ready
		if opened then
			card.Status.Text = "OPENED ✓"
			card.Status.TextColor3 = Color3.fromRGB(140, 255, 120)
			card.Icon.TextTransparency = 0.5
			card.Frame.BackgroundColor3 = Color3.fromRGB(50, 95, 40)
		else
			card.Status.Text = "🔒 " .. fmtTime(gift.Minutes * 60 - elapsed)
			card.Status.TextColor3 = ICE
			card.Icon.TextTransparency = 0
			card.Frame.BackgroundColor3 = if ready then Color3.fromRGB(130, 78, 34) else CARD
		end
		card.Stroke.Color = if ready then GOLD else Color3.fromRGB(150, 95, 55)
		card.Stroke.Thickness = if ready then 4 else 2
	end
	giftsInfo.Text = "⏱ Played " .. fmtTime(elapsed) .. " — keep playing for more gifts!"
end

-- Lucky wheel panel --------------------------------------------------------------------

local wheelFrame = makePanel("Wheel", "LUCKY WHEEL", 460, 510)
local RADIUS = 160
local SLICES = #Config.WheelPrizes
local SLICE_ANGLE = 360 / SLICES

local wheel = Instance.new("Frame")
wheel.Name = "Wheel"
wheel.AnchorPoint = Vector2.new(0.5, 0)
wheel.Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2)
wheel.Position = UDim2.new(0.5, 0, 0, 52)
wheel.BackgroundColor3 = DARK
wheel.Parent = wheelFrame
corner(wheel)

-- The rotor turns; everything on it rotates with it. Angles are clockwise from the top.
local rotor = Instance.new("Frame")
rotor.Name = "Rotor"
rotor.Size = UDim2.fromScale(1, 1)
rotor.BackgroundTransparency = 1
rotor.Parent = wheel

local function radial(angle: number, distance: number): UDim2
	local rad = math.rad(angle)
	return UDim2.new(0.5, math.sin(rad) * distance, 0.5, -math.cos(rad) * distance)
end

-- Bar from the centre to `length` along `angle`.
local function spoke(angle: number, width: number, length: number, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, length)
	f.Position = radial(angle, length / 2)
	f.Rotation = angle
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = rotor
	return f
end

do
	-- Wedges approximated by 15 overlapping 10px spokes per slice (3 degrees apart).
	local spokesPerSlice = 15
	for i, prize in Config.WheelPrizes do
		local start = (i - 1) * SLICE_ANGLE
		for k = 0, spokesPerSlice - 1 do
			local angle = start + (k + 0.5) * SLICE_ANGLE / spokesPerSlice
			spoke(angle, 10, RADIUS, prize.Color)
		end
	end
	for i, prize in Config.WheelPrizes do
		local start = (i - 1) * SLICE_ANGLE
		spoke(start, 3, RADIUS, WHITE, 0.2).ZIndex = 2
		local peg = Instance.new("Frame")
		peg.AnchorPoint = Vector2.new(0.5, 0.5)
		peg.Size = UDim2.fromOffset(10, 10)
		peg.Position = radial(start, RADIUS - 10)
		peg.BackgroundColor3 = WHITE
		peg.ZIndex = 3
		peg.Parent = rotor
		corner(peg)
		local centre = start + SLICE_ANGLE / 2
		local light = prize.Color.R * 0.299 + prize.Color.G * 0.587 + prize.Color.B * 0.114 > 0.85
		local text = label(rotor, prize.Label, UDim2.fromOffset(RADIUS * 0.62, 26), radial(centre, RADIUS * 0.6), nil, if light then RED else WHITE)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Rotation = centre - 90
		text.ZIndex = 3
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 22
		limit.Parent = text
	end
end

local rim = Instance.new("Frame")
rim.Size = UDim2.fromScale(1, 1)
rim.BackgroundTransparency = 1
rim.ZIndex = 4
rim.Parent = wheel
corner(rim)
candyStroke(rim, 8)

local hub = Instance.new("Frame")
hub.AnchorPoint = Vector2.new(0.5, 0.5)
hub.Size = UDim2.fromOffset(60, 60)
hub.Position = UDim2.fromScale(0.5, 0.5)
hub.BackgroundColor3 = WHITE
hub.ZIndex = 5
hub.Parent = wheel
corner(hub)
gradient(hub, Color3.fromRGB(255, 224, 66), Color3.fromRGB(230, 140, 20))
candyStroke(hub, 4)
label(hub, "⭐", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 30).ZIndex = 5

-- Pointer: a red diamond poking into the top of the wheel.
local pointer = Instance.new("Frame")
pointer.AnchorPoint = Vector2.new(0.5, 0.5)
pointer.Size = UDim2.fromOffset(34, 34)
pointer.Position = UDim2.new(0.5, 0, 0, 54)
pointer.Rotation = 45
pointer.BackgroundColor3 = RED
pointer.ZIndex = 6
pointer.Parent = wheelFrame
corner(pointer, 6)
plainStroke(pointer, 3, WHITE)

local spinButton, spinGradient = button(wheelFrame, "SPIN", UDim2.fromOffset(300, 64), UDim2.new(0.5, -150, 0, 390), 30)
local wheelInfo = label(wheelFrame, "", UDim2.new(1, -40, 0, 24), UDim2.new(0, 20, 0, 466), 18, ICE)

local spinning = false

local function wobblePointer()
	pointer.Rotation = 20
	TweenService:Create(pointer, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rotation = 45 }):Play()
end

local function spinWheel()
	if spinning then
		return
	end
	local state = ClientState.State
	if not state then
		return
	end
	local now = Formulas.Now()
	if not Formulas.FreeSpinReady(state, now) and state.Spins <= 0 then
		fail("Next free spin in " .. fmtTime(state.NextFreeSpin - now))
		return
	end
	spinning = true
	refresh()
	local ok, message, data = invoke("SpinWheel")
	if not ok or type(data) ~= "table" or type(data.Prize) ~= "number" then
		spinning = false
		fail(message)
		refresh()
		return
	end
	local prize = data.Prize :: number
	local reward = data.Reward :: RewardResult

	-- Rotate so the prize slice's centre (plus a little jitter) ends under the pointer.
	local current = rotor.Rotation
	local centre = (prize - 0.5) * SLICE_ANGLE
	local base = current + 360 * 5
	local jitter = rng:NextNumber(-0.3, 0.3) * SLICE_ANGLE
	local target = base + ((-(base + centre)) % 360) + jitter

	local lastSlot = math.floor(current / SLICE_ANGLE)
	local lastTick = 0
	local conn = RunService.Heartbeat:Connect(function()
		local slot = math.floor(rotor.Rotation / SLICE_ANGLE)
		if slot ~= lastSlot then
			lastSlot = slot
			local t = os.clock()
			if t - lastTick > 0.06 then
				lastTick = t
				ClientState.PlaySound("SelectSound", 1.3, 0.35)
				wobblePointer()
			end
		end
	end)
	local tween = TweenService:Create(rotor, TweenInfo.new(4.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = target })
	tween:Play()
	tween.Completed:Wait()
	conn:Disconnect()
	rotor.Rotation = target % 360
	spinning = false
	ClientState.PlaySound("UpgradeSound")
	task.wait(0.35)
	if type(reward) == "table" then
		showReward(reward)
	end
	refresh()
end

spinButton.Activated:Connect(spinWheel)

local function renderWheel(state: State, now: number)
	local free = Formulas.FreeSpinReady(state, now)
	if spinning then
		spinButton.Text = "SPINNING..."
		setButtonStyle(spinButton, spinGradient, SEQ_GOLD, false)
	elseif free then
		spinButton.Text = "FREE SPIN!"
		setButtonStyle(spinButton, spinGradient, SEQ_GREEN, true)
	elseif state.Spins > 0 then
		spinButton.Text = "SPIN (x" .. state.Spins .. " left)"
		setButtonStyle(spinButton, spinGradient, SEQ_GREEN, true)
	else
		spinButton.Text = "Next free in " .. fmtTime(state.NextFreeSpin - now)
		setButtonStyle(spinButton, spinGradient, SEQ_GRAY, false)
	end
	spinButton.TextSize = if spinButton.Text:len() > 14 then 24 else 30
	wheelInfo.Text = "🎡 Spins: " .. state.Spins .. "   •   1 free spin every " .. Config.FreeSpinMinutes .. " min"
end

-- Milestones and boosts -----------------------------------------------------------------

local function renderMilestone(state: State)
	local index = Formulas.NextMilestone(state)
	local milestone = index and Config.Milestones[index]
	if milestone then
		local coins = Formulas.RewardCoins(state, milestone.Coins)
		msText.Text = "NEXT MILESTONE " .. Formulas.FormatNumber(milestone.Distance) .. "m → " .. Formulas.FormatNumber(coins) .. " coins"
		msFill.Size = UDim2.fromScale(math.clamp(state.BestDistance / milestone.Distance, 0, 1), 1)
	else
		msText.Text = "🏆 ALL MILESTONES REACHED!"
		msFill.Size = UDim2.fromScale(1, 1)
	end
end

local function renderBoosts(state: State, now: number)
	for _, boost in Config.Boosts do
		local pillLabel = boostPills[boost.Id]
		local left = Formulas.BoostTimeLeft(state, boost.Id, now)
		local pillFrame = pillLabel.Parent :: Frame
		pillFrame.Visible = left > 0
		if left > 0 then
			pillLabel.Text = boost.Icon .. " " .. boost.Name .. "  " .. fmtTime(left)
			pillLabel.TextColor3 = if left <= 10 then Color3.fromRGB(255, 200, 200) else WHITE
		end
	end
end

-- Refresh (on state change and at 4 Hz for countdowns) -----------------------------------

refresh = function()
	local state = ClientState.State
	if not state then
		return
	end
	local now = Formulas.Now()

	local dailyReady = Formulas.DailyReady(state, now)
	setSideState(dailyBtn, dailyReady, if dailyReady then nil else fmtShort((Formulas.Today(now) + 1) * 86400 - now))

	local giftReady, giftNext = giftSummary(state, now)
	setSideState(giftsBtn, giftReady, if giftReady then "OPEN!" elseif giftNext then fmtShort(giftNext) else nil)

	local freeSpin = Formulas.FreeSpinReady(state, now)
	local spinText = if freeSpin then "FREE" elseif state.Spins > 0 then "x" .. state.Spins else fmtShort(state.NextFreeSpin - now)
	setSideState(spinBtn, freeSpin or state.Spins > 0, spinText)

	renderMilestone(state)
	renderBoosts(state, now)

	local open = currentPanel and currentPanel.Name
	if open == "Daily" then
		renderDaily(state, now)
	elseif open == "Gifts" then
		renderGifts(state, now)
	elseif open == "Wheel" then
		renderWheel(state, now)
	end
end

local autoOpened = false
local function onState()
	refresh()
	if not autoOpened and ClientState.State then
		autoOpened = true
		task.delay(1.8, function()
			local state = ClientState.State
			if state and Formulas.DailyReady(state) and currentPanel == nil then
				openPanel("Daily")
			end
		end)
	end
end

ClientState.Changed:Connect(onState)
onState()

task.spawn(function()
	while true do
		task.wait(0.25)
		refresh()
	end
end)

-- Milestone reached -------------------------------------------------------------------

Remotes.Event("Milestone").OnClientEvent:Connect(function(distance: any, coins: any)
	local d = if type(distance) == "number" then distance else 0
	local c = if type(coins) == "number" then coins else 0
	msScale.Scale = 1.15
	TweenService:Create(msScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	queuePopup({
		Title = "MILESTONE " .. Formulas.FormatNumber(d) .. "m!",
		Text = "+" .. Formulas.FormatNumber(c) .. " Coins",
		Icon = "🏁",
		Color = Color3.fromRGB(80, 170, 255),
		Sound = "FireworksSound",
		Wide = true,
		After = function()
			HUD.FlyCoins(16)
		end,
	})
end)

-- Server announcements (slide in from the top, queued) --------------------------------------

type Announcement = { Text: string, Color: Color3 }
local announceQueue: { Announcement } = {}
local announceRunning = false

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 80)),
	ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 160, 40)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 220, 110)),
	ColorSequenceKeypoint.new(0.67, Color3.fromRGB(70, 170, 255)),
	ColorSequenceKeypoint.new(0.83, Color3.fromRGB(150, 90, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 210)),
})

local function showAnnouncement(item: Announcement)
	local mythic = string.find(string.upper(item.Text), "MYTHIC", 1, true) ~= nil
	local hidden = UDim2.new(0.5, 0, 0, -100)
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Size = UDim2.fromOffset(720, 64)
	banner.Position = hidden
	banner.BackgroundColor3 = WHITE
	banner.ZIndex = 10
	banner.Parent = fxScreen
	corner(banner, 18)
	candyStroke(banner, 4)
	local shimmer: Tween? = nil
	if mythic then
		local g = Instance.new("UIGradient")
		g.Color = RAINBOW
		g.Offset = Vector2.new(-0.5, 0)
		g.Parent = banner
		shimmer = TweenService:Create(g, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Offset = Vector2.new(0.5, 0),
		})
	else
		gradient(banner, item.Color:Lerp(WHITE, 0.15), item.Color:Lerp(BLACK, 0.35))
	end
	local text = label(banner, (if mythic then "🌟 " else "📣 ") .. item.Text, UDim2.new(1, -30, 1, -14), UDim2.fromOffset(15, 7), nil, WHITE)
	text.ZIndex = 10
	textStroke(text, 3)
	if shimmer then
		shimmer:Play()
	end
	ClientState.PlaySound(if mythic then "FireworksSound" else "SelectSound")
	TweenService:Create(banner, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 8),
	}):Play()
	if mythic then
		task.delay(0.3, confetti, 30, UDim2.new(0.5, 0, 0, 40))
	end
	task.wait(0.45 + 4)
	TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = hidden }):Play()
	task.wait(0.4)
	if shimmer then
		shimmer:Cancel()
	end
	banner:Destroy()
end

Remotes.Event("Announce").OnClientEvent:Connect(function(text: any, color: any)
	table.insert(announceQueue, {
		Text = tostring(text),
		Color = if typeof(color) == "Color3" then color else GOLD,
	})
	if announceRunning then
		return
	end
	announceRunning = true
	task.spawn(function()
		while #announceQueue > 0 do
			showAnnouncement(table.remove(announceQueue, 1) :: Announcement)
		end
		announceRunning = false
	end)
end)
