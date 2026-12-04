-- Tabbed Shop UI client (free kit by BlaineCreates), adapted for North Pole Yeet!.
-- Keeps the kit's layout, 3D viewport icons, tab transitions and pop-in animation;
-- adds live coin prices, server purchases, page arrows for long categories, and
-- game-specific 3D icons built from ModelFactory.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local ModelFactory = require(Shared.ModelFactory)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("ShopGui")
local scrim = gui:WaitForChild("Scrim")
local openBtn = gui:WaitForChild("Open")
local panel = gui:WaitForChild("Panel")
local panelScale = panel:WaitForChild("ResponsiveScale")
local closeBtn = panel:WaitForChild("Close")
local tabsFrame = panel:WaitForChild("Tabs")
local gridFrame = panel:WaitForChild("Grid")
local title = panel:WaitForChild("Title")

local config = require(ReplicatedStorage:WaitForChild("FreeAssetDemos"):WaitForChild("ShopConfig"))

local CARDS_PER_PAGE = 4
local activeTabIndex = 1
local activePage = 1
local busy = false
local TAB_IDLE = ColorSequence.new(Color3.fromRGB(108, 244, 82), Color3.fromRGB(48, 198, 44))
local TAB_ACTIVE = ColorSequence.new(Color3.fromRGB(255, 224, 66), Color3.fromRGB(255, 162, 24))
local BUY_READY = ColorSequence.new(Color3.fromRGB(108, 244, 82), Color3.fromRGB(48, 198, 44))
local BUY_LOCKED = ColorSequence.new(Color3.fromRGB(170, 170, 185), Color3.fromRGB(120, 120, 135))
local BUY_OWNED = ColorSequence.new(Color3.fromRGB(255, 224, 66), Color3.fromRGB(255, 162, 24))

-- The HUD's right-side buttons open the shop, so the kit's own toggle is hidden.
openBtn.Visible = false

local function makePart(parent, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function zoneIcon(model, index)
	if index == 1 then
		makePart(model, Vector3.new(2.2, 0.3, 2.2), CFrame.new(0, -0.8, 0), Color3.fromRGB(240, 248, 255))
		makePart(model, Vector3.new(1.4, 1, 1.2), CFrame.new(0, -0.15, 0), Color3.fromRGB(196, 120, 60))
		makePart(model, Vector3.new(1.0, 0.25, 1.4), CFrame.new(-0.35, 0.5, 0) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(250, 250, 255))
		makePart(model, Vector3.new(1.0, 0.25, 1.4), CFrame.new(0.35, 0.5, 0) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(250, 250, 255))
	elseif index == 2 then
		local gear = ModelFactory.Gear(0.9, 0.35, Color3.fromRGB(170, 110, 60))
		gear:PivotTo(CFrame.Angles(0, math.rad(90), 0))
		gear.Parent = model
	elseif index == 3 then
		makePart(model, Vector3.new(1.6, 2.2, 1.6), CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(170, 220, 255), Enum.Material.Ice)
		makePart(model, Vector3.new(2.4, 0.2, 0.6), CFrame.new(0, 1.3, -0.4), Color3.fromRGB(80, 255, 160), Enum.Material.Neon)
		makePart(model, Vector3.new(2.4, 0.2, 0.6), CFrame.new(0, 1.0, 0.4), Color3.fromRGB(170, 100, 255), Enum.Material.Neon)
	elseif index == 4 then
		-- Candy cane with a lollipop.
		for i = 0, 5 do
			makePart(model, Vector3.new(0.5, 0.42, 0.5), CFrame.new(-0.5, -1.1 + i * 0.42, 0), if i % 2 == 0 then Color3.fromRGB(230, 40, 60) else Color3.fromRGB(255, 255, 255))
		end
		makePart(model, Vector3.new(0.5, 0.5, 1.1), CFrame.new(-0.5, 1.25, -0.3), Color3.fromRGB(230, 40, 60))
		makePart(model, Vector3.new(0.25, 1.4, 1.4), CFrame.new(0.6, 0.4, 0) * CFrame.Angles(0, math.rad(90), math.rad(90)), Color3.fromRGB(255, 120, 200), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makePart(model, Vector3.new(0.18, 1.2, 0.18), CFrame.new(0.6, -0.6, 0), Color3.fromRGB(255, 255, 255))
	elseif index == 5 then
		-- Floating island with a cloud.
		makePart(model, Vector3.new(2.2, 0.5, 2.2), CFrame.new(0, -0.3, 0), Color3.fromRGB(110, 200, 90))
		makePart(model, Vector3.new(1.4, 1.0, 1.4), CFrame.new(0, -0.95, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(150, 110, 80))
		for i, x in { -0.7, 0, 0.7 } do
			makePart(model, Vector3.one * (if i == 2 then 1.1 else 0.8), CFrame.new(x, 1.0, 0.2), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
	else
		-- Ringed planet and a star.
		makePart(model, Vector3.one * 1.8, CFrame.new(0, 0, 0), Color3.fromRGB(150, 100, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePart(model, Vector3.new(0.12, 3, 3), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(70)) * CFrame.Angles(math.rad(20), 0, 0), Color3.fromRGB(255, 220, 120), Enum.Material.Neon, Enum.PartType.Cylinder)
		makePart(model, Vector3.one * 0.5, CFrame.new(1.3, 1.0, 0), Color3.fromRGB(255, 250, 200), Enum.Material.Neon, Enum.PartType.Ball)
	end
end

local function addModel(model, built, scale)
	if scale then
		built:ScaleTo(scale)
	end
	built:PivotTo(CFrame.new())
	for _, d in built:GetDescendants() do
		if d:IsA("PointLight") or d:IsA("Sparkles") or d:IsA("Fire") then
			d:Destroy()
		end
	end
	built.Parent = model
end

local function build3DIcon(viewport, iconType)
	viewport:ClearAllChildren()
	local model = Instance.new("Model")

	local prefix, suffix = string.match(iconType, "^(%w+):(%w+)$")
	if prefix == "Throwable" then
		addModel(model, ModelFactory.Throwable(suffix))
	elseif prefix == "Pet" then
		addModel(model, ModelFactory.Pet(suffix))
	elseif prefix == "Zone" then
		zoneIcon(model, tonumber(suffix))
	elseif prefix == "Egg" then
		addModel(model, ModelFactory.Egg(Config.GetEgg(suffix) or Config.Eggs[1]))
	elseif prefix == "Egg3" then
		for i, x in { -2.2, 0, 2.2 } do
			local egg = ModelFactory.Egg(Config.GetEgg(suffix) or Config.Eggs[1])
			egg:PivotTo(CFrame.new(x, if i == 2 then 0.6 else 0, if i == 2 then -0.5 else 0))
			egg.Parent = model
		end
	elseif iconType == "Coin" or iconType == "CoinStack" then
		local function addCoin(cf, scale)
			makePart(model, Vector3.new(0.45, 2.2 * scale, 2.2 * scale), cf * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 198, 28), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			makePart(model, Vector3.new(0.52, 1.5 * scale, 1.5 * scale), cf * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 232, 84), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
		if iconType == "CoinStack" then
			addCoin(CFrame.new(-0.55, -0.35, 0.25) * CFrame.Angles(math.rad(15), math.rad(-20), 0), 0.85)
			addCoin(CFrame.new(-0.55, 0.08, 0.25) * CFrame.Angles(math.rad(15), math.rad(-20), 0), 0.85)
			addCoin(CFrame.new(0.55, 0.25, -0.2) * CFrame.Angles(math.rad(10), math.rad(25), 0), 0.92)
		else
			addCoin(CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(18), math.rad(-24), 0), 1)
		end

	elseif iconType == "Crown" then
		makePart(model, Vector3.new(0.75, 2.2, 2.2), CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 196, 26), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		for i = 0, 5 do
			local angle = math.rad(i * 60)
			local x = math.cos(angle) * 0.82
			local z = math.sin(angle) * 0.82
			makePart(model, Vector3.new(0.38, 0.85, 0.38), CFrame.new(x, 0.2, z) * CFrame.Angles(0, -angle, 0), Color3.fromRGB(255, 224, 66))
			local gemColor = if i % 2 == 0 then Color3.fromRGB(255, 58, 78) else Color3.fromRGB(64, 212, 255)
			makePart(model, Vector3.new(0.32, 0.32, 0.32), CFrame.new(x, 0.72, z), gemColor, Enum.Material.Neon, Enum.PartType.Ball)
		end

	elseif iconType == "Bolt" then
		makePart(model, Vector3.new(0.45, 1.35, 0.45), CFrame.new(0.28, 0.45, 0) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(255, 226, 48), Enum.Material.Neon)
		makePart(model, Vector3.new(1.15, 0.42, 0.45), CFrame.new(0, 0, 0), Color3.fromRGB(255, 204, 34), Enum.Material.Neon)
		makePart(model, Vector3.new(0.42, 1.35, 0.45), CFrame.new(-0.28, -0.45, 0) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(255, 174, 22), Enum.Material.Neon)

	elseif iconType == "Gem" then
		makePart(model, Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(35), math.rad(45), 0), Color3.fromRGB(58, 224, 255), Enum.Material.SmoothPlastic)
		makePart(model, Vector3.new(1.1, 1.85, 1.1), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(35), math.rad(45), 0), Color3.fromRGB(142, 244, 255), Enum.Material.Neon)

	elseif iconType == "Magnet" then
		makePart(model, Vector3.new(0.55, 1.4, 0.55), CFrame.new(-0.65, 0.2, 0), Color3.fromRGB(238, 52, 66))
		makePart(model, Vector3.new(0.55, 1.4, 0.55), CFrame.new(0.65, 0.2, 0), Color3.fromRGB(238, 52, 66))
		makePart(model, Vector3.new(1.85, 0.55, 0.55), CFrame.new(0, -0.55, 0), Color3.fromRGB(238, 52, 66))
		makePart(model, Vector3.new(0.58, 0.42, 0.58), CFrame.new(-0.65, 0.95, 0), Color3.fromRGB(224, 234, 248))
		makePart(model, Vector3.new(0.58, 0.42, 0.58), CFrame.new(0.65, 0.95, 0), Color3.fromRGB(224, 234, 248))

	elseif iconType == "Backpack" then
		makePart(model, Vector3.new(1.6, 1.9, 0.95), CFrame.new(0, 0, 0), Color3.fromRGB(232, 118, 68))
		makePart(model, Vector3.new(1.1, 0.85, 0.35), CFrame.new(0, -0.35, 0.55), Color3.fromRGB(186, 76, 38))
		makePart(model, Vector3.new(0.7, 0.35, 0.25), CFrame.new(0, 1.05, 0), Color3.fromRGB(142, 58, 28))

	elseif iconType == "Shield" then
		makePart(model, Vector3.new(1.8, 2.1, 0.35), CFrame.new(0, 0, 0), Color3.fromRGB(72, 224, 78))
		makePart(model, Vector3.new(1.25, 1.5, 0.42), CFrame.new(0, 0, 0.05), Color3.fromRGB(178, 255, 168))

	else
		makePart(model, Vector3.new(1.25, 0.32, 1.25), CFrame.new(0, -0.75, 0), Color3.fromRGB(54, 62, 78))
		makePart(model, Vector3.new(0.95, 1.25, 0.95), CFrame.new(0, 0, 0), Color3.fromRGB(255, 206, 86), Enum.Material.Neon)
		makePart(model, Vector3.new(1.3, 0.32, 1.3), CFrame.new(0, 0.75, 0), Color3.fromRGB(54, 62, 78))
	end

	model.Parent = viewport
	local cf, size = model:GetBoundingBox()
	local maxDim = math.max(size.X, size.Y, size.Z, 0.5)

	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	local dist = (maxDim / 2) / math.tan(math.rad(camera.FieldOfView / 2)) * 1.45
	-- The kit's icons face +Z; ModelFactory models face -Z, so view them from the front.
	local front = prefix == "Throwable" or prefix == "Pet" or prefix == "Egg" or prefix == "Egg3"
	local dir = if front then Vector3.new(0.65, 0.45, -0.95).Unit else Vector3.new(0.65, 0.45, 0.95).Unit
	camera.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.6)
	viewport.Ambient = Color3.fromRGB(170, 170, 185)
end

local function updateScale()
	local camera = workspace.CurrentCamera
	if camera then
		local vp = camera.ViewportSize
		local scaleX = (vp.X - 110) / 600
		local scaleY = (vp.Y - 120) / 384
		panelScale.Scale = math.min(1, scaleX, scaleY)
	end
end

local camConn
local function bindCamera()
	if camConn then camConn:Disconnect() end
	local cam = workspace.CurrentCamera
	if cam then
		camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	updateScale()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

for i, cat in config.Categories do
	local tab = tabsFrame:FindFirstChild("Tab" .. i)
	if tab and tab:FindFirstChild("Viewport") then
		build3DIcon(tab.Viewport, cat.IconType)
	end
end

-- Page arrows (added for categories with more than four items) --------------

local function makeArrow(name, text, xScale, xOffset)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromOffset(44, 44)
	b.Position = UDim2.new(xScale, xOffset, 0.5, 0)
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.FredokaOne
	b.Text = text
	b.TextSize = 30
	b.TextColor3 = Color3.new(1, 1, 1)
	b.ZIndex = 20
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	local grad = Instance.new("UIGradient")
	grad.Color = TAB_ACTIVE
	grad.Rotation = 90
	grad.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(120, 60, 10)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	local textStroke = Instance.new("UIStroke")
	textStroke.Thickness = 2
	textStroke.Color = Color3.fromRGB(120, 60, 10)
	textStroke.Parent = b
	b.Parent = panel
	return b
end

local prevBtn = makeArrow("PrevPage", "<", 0, -2)
local nextBtn = makeArrow("NextPage", ">", 1, 2)
local pageLabel = Instance.new("TextLabel")
pageLabel.Name = "PageLabel"
pageLabel.AnchorPoint = Vector2.new(0.5, 0)
pageLabel.Position = UDim2.new(0.5, 0, 1, 6)
pageLabel.Size = UDim2.fromOffset(120, 24)
pageLabel.BackgroundTransparency = 1
pageLabel.Font = Enum.Font.FredokaOne
pageLabel.TextSize = 20
pageLabel.TextColor3 = Color3.new(1, 1, 1)
pageLabel.Parent = panel
local pageStroke = Instance.new("UIStroke")
pageStroke.Thickness = 2
pageStroke.Parent = pageLabel

-- Live price / status text -------------------------------------------------

local function coins(n)
	return Formulas.FormatNumber(n) .. " COINS"
end

-- Returns button text, description override, button style, and optional title
-- and icon overrides.
local function describe(item, state)
	local action = item.Action
	if not state then
		return "...", item.Desc, BUY_LOCKED
	end
	if action.Kind == "Upgrade" then
		local upgrade = Config.GetUpgrade(action.Id)
		local level = Formulas.Level(state, action.Id)
		local cost = Formulas.UpgradeCost(action.Id, level)
		local desc = item.Desc .. "  (Lv." .. level .. "/" .. upgrade.MaxLevel .. ")"
		if not cost then
			return "MAXED", desc, BUY_OWNED
		end
		return coins(cost), desc, if state.Coins >= cost then BUY_READY else BUY_LOCKED
	elseif action.Kind == "Throwable" then
		local t = Config.GetThrowable(action.Id)
		if state.Equipped == action.Id then
			return "EQUIPPED", item.Desc, BUY_OWNED
		elseif state.Throwables[action.Id] then
			return "EQUIP", item.Desc, BUY_READY
		elseif Formulas.Level(state, "Grip") < t.GripRequired then
			return "GRIP LV." .. t.GripRequired, item.Desc .. "  (x" .. t.CoinMult .. " coins)", BUY_LOCKED
		end
		return coins(t.Cost), item.Desc .. "  (x" .. t.CoinMult .. " coins)", if state.Coins >= t.Cost then BUY_READY else BUY_LOCKED
	elseif action.Kind == "Egg" then
		-- Always the egg of the zone the player is standing in.
		local egg = Config.ZoneEgg(state.CurrentZone)
		local cost = if action.Id == 3 then egg.TripleCost else egg.Cost
		local best = nil
		for _, pet in Config.Pets do
			if pet.Egg == egg.Id and (not best or Config.RarityRank(pet.Rarity) > Config.RarityRank(best.Rarity)) then
				best = pet
			end
		end
		local desc = if best then string.format("%s %s %g%%", item.Desc, best.Name, Formulas.PetChance(best.Id)) else item.Desc
		if Formulas.BoostTimeLeft(state, "Luck") > 0 then
			desc = "LUCKY! " .. desc
		end
		local title = if action.Id == 3 then "3x " .. egg.Name else egg.Name
		local icon = (if action.Id == 3 then "Egg3:" else "Egg:") .. egg.Id
		return coins(cost), desc, if state.Coins >= cost then BUY_READY else BUY_LOCKED, title, icon
	elseif action.Kind == "EquipBest" then
		local power = Formulas.PetBonuses(state)
		return "EQUIP", #state.EquippedPets .. "/" .. state.PetSlots .. " pets  +" .. math.floor(power * 100) .. "% power", BUY_READY
	elseif action.Kind == "PetSlot" then
		local cost = Formulas.PetSlotCost(state)
		if not cost then
			return "MAXED", "Slots: " .. state.PetSlots .. "/" .. Config.MaxPetSlots, BUY_OWNED
		end
		return coins(cost), "Slots: " .. state.PetSlots .. "/" .. Config.MaxPetSlots, if state.Coins >= cost then BUY_READY else BUY_LOCKED
	elseif action.Kind == "Zone" then
		local zone = Config.Zones[action.Id]
		if state.Zones[zone.Id] then
			return if state.CurrentZone == zone.Index then "YOU ARE HERE" else "TRAVEL", item.Desc, BUY_OWNED
		end
		local free, affordable = Formulas.CanUnlockZone(state, action.Id)
		if free then
			return "FREE UNLOCK!", item.Desc, BUY_READY
		end
		return coins(zone.UnlockCost), item.Desc, if affordable then BUY_READY else BUY_LOCKED
	elseif action.Kind == "Rebirth" then
		local cost = Formulas.RebirthCost(state)
		return coins(cost), "Rebirths: " .. state.Rebirths .. "  (x" .. Formulas.RebirthMultiplier(state) .. ")", if state.Coins >= cost then BUY_READY else BUY_LOCKED
	end
	return item.Price, item.Desc, BUY_READY
end

local function renderCategory()
	local category = config.Categories[activeTabIndex]
	if not category then return end
	local state = ClientState.State
	local pages = math.max(1, math.ceil(#category.Items / CARDS_PER_PAGE))
	activePage = math.clamp(activePage, 1, pages)
	title.Text = category.Label

	for i = 1, 4 do
		local tab = tabsFrame:FindFirstChild("Tab" .. i)
		if tab then
			local selected = (i == activeTabIndex)
			tab.Gradient.Color = if selected then TAB_ACTIVE else TAB_IDLE
			TweenService:Create(tab, TweenInfo.new(0.14), {
				Size = if selected then UDim2.fromOffset(64, 64) else UDim2.fromOffset(56, 56),
			}):Play()
		end
	end

	for i = 1, CARDS_PER_PAGE do
		local card = gridFrame:FindFirstChild("Card" .. i)
		local item = category.Items[(activePage - 1) * CARDS_PER_PAGE + i]
		if card then
			if item then
				card.Visible = true
				local text, desc, style, titleOverride, iconOverride = describe(item, state)
				local iconType = iconOverride or item.IconType
				if card:GetAttribute("IconType") ~= iconType then
					card:SetAttribute("IconType", iconType)
					if item.ImageId and item.ImageId ~= "" then
						card.ImageIcon.Image = item.ImageId
						card.ImageIcon.Visible = true
						card.Viewport.Visible = false
					else
						card.ImageIcon.Visible = false
						card.Viewport.Visible = true
						build3DIcon(card.Viewport, iconType or "Coin")
					end
				end
				card.ItemTitle.Text = titleOverride or item.Name
				card.Description.Text = desc
				card.BuyButton.Text = text
				card.BuyButton.Gradient.Color = style
			else
				card.Visible = false
			end
		end
	end

	prevBtn.Visible = pages > 1
	nextBtn.Visible = pages > 1
	pageLabel.Visible = pages > 1
	pageLabel.Text = activePage .. " / " .. pages
end

local function close()
	if panel.Visible then
		ClientState.PlaySound("CloseSound")
	end
	scrim.Visible = false
	panel.Visible = false
end

local function open(tabIndex)
	if tabIndex then
		if tabIndex ~= activeTabIndex then
			activePage = 1
		end
		activeTabIndex = tabIndex
	end
	ClientState.PlaySound("OpenFrameSound")
	scrim.Visible = true
	panel.Visible = true
	renderCategory()
	updateScale()
	local targetScale = panelScale.Scale
	panelScale.Scale = targetScale * 0.92
	TweenService:Create(panelScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = targetScale,
	}):Play()
end

openBtn.Activated:Connect(function()
	if panel.Visible then close() else open() end
end)
closeBtn.Activated:Connect(close)
scrim.Activated:Connect(close)
prevBtn.Activated:Connect(function()
	activePage -= 1
	ClientState.PlaySound("SelectSound")
	renderCategory()
end)
nextBtn.Activated:Connect(function()
	activePage += 1
	ClientState.PlaySound("SelectSound")
	renderCategory()
end)

ClientState.OpenShopRequested:Connect(function(tabIndex)
	if panel.Visible and tabIndex == activeTabIndex then
		close()
	else
		open(tabIndex)
	end
end)
ClientState.Changed:Connect(function()
	if panel.Visible then
		renderCategory()
	end
end)

local function invoke(action)
	if action.Kind == "Upgrade" then
		return Remotes.Function("BuyUpgrade"):InvokeServer(action.Id)
	elseif action.Kind == "Throwable" then
		return Remotes.Function("BuyThrowable"):InvokeServer(action.Id)
	elseif action.Kind == "Egg" then
		local state = ClientState.State
		local egg = Config.ZoneEgg(if state then state.CurrentZone else 1)
		return Remotes.Function("HatchEgg"):InvokeServer(egg.Id, action.Id)
	elseif action.Kind == "EquipBest" then
		return Remotes.Function("EquipBestPets"):InvokeServer()
	elseif action.Kind == "PetSlot" then
		return Remotes.Function("BuyPetSlot"):InvokeServer()
	elseif action.Kind == "Zone" then
		return Remotes.Function("TeleportZone"):InvokeServer(action.Id)
	elseif action.Kind == "Rebirth" then
		return Remotes.Function("Rebirth"):InvokeServer()
	end
	return false, "Unknown item"
end

for i = 1, 4 do
	local tab = tabsFrame:FindFirstChild("Tab" .. i)
	if tab then
		tab.Activated:Connect(function()
			if activeTabIndex ~= i then
				activePage = 1
			end
			activeTabIndex = i
			ClientState.PlaySound("SelectSound")
			renderCategory()
		end)
	end

	local card = gridFrame:FindFirstChild("Card" .. i)
	local buyBtn = card and card:FindFirstChild("BuyButton")
	if buyBtn then
		buyBtn.Activated:Connect(function()
			local category = config.Categories[activeTabIndex]
			local item = category and category.Items[(activePage - 1) * CARDS_PER_PAGE + i]
			if not item or busy then return end
			busy = true
			local ok, message, extra = invoke(item.Action)
			busy = false
			if ok then
				ClientState.PlaySound(if item.Action.Kind == "Upgrade" then "UpgradeSound" else "PurchaseSound")
				if item.Action.Kind == "Egg" and type(extra) == "table" then
					close()
					ClientState.PlayHatch(extra)
					return
				elseif item.Action.Kind == "Zone" or item.Action.Kind == "Rebirth" then
					close()
					ClientState.Toast(message, Color3.fromRGB(120, 255, 140))
					return
				end
			else
				ClientState.PlaySound("FailSound")
			end
			buyBtn.Text = if ok then "DONE!" else "NOPE!"
			if not ok and message then
				ClientState.Toast(message, Color3.fromRGB(255, 120, 120))
			end
			task.delay(0.7, function()
				if buyBtn and buyBtn.Parent then
					renderCategory()
				end
			end)
		end)
	end
end

renderCategory()
