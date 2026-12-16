-- SpaceStrengthClient.client.lua
-- Handles UI, click detection, shop, rebirth panel, and leaderboard.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")

local Config  = require(ReplicatedStorage:WaitForChild("SpaceStrengthConfig"))
local Remotes = ReplicatedStorage:WaitForChild("SpaceStrengthRemotes")

local ClickRemote      = Remotes:WaitForChild("Click")
local PurchaseRemote   = Remotes:WaitForChild("Purchase")
local RebirthRemote    = Remotes:WaitForChild("Rebirth")
local UpdateRemote     = Remotes:WaitForChild("UpdateData")
local BuyTitleRemote   = Remotes:WaitForChild("BuyTitle")
local EquipTitleRemote = Remotes:WaitForChild("EquipTitle")
local GetLBRemote      = Remotes:WaitForChild("GetLeaderboard")

local LocalPlayer = Players.LocalPlayer

-- ─── Local state ───────────────────────────────────────────────────────────────
local localData = {
	strength         = 0,
	lifetimeStrength = 0,
	rebirthTier      = 0,
	multiplier       = 1,
	ownedItems       = {},
	ownedTitles      = {},
	equippedTitle    = "noobie",
	clickIncome      = 1,
}

local fmt = Config.formatNumber

-- ─── UI helpers ────────────────────────────────────────────────────────────────
local function makeFrame(props)
	local f = Instance.new("Frame")
	for k, v in pairs(props) do f[k] = v end
	return f
end

local function makeLabel(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.fromRGB(255, 255, 255)
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	return l
end

local function makeButton(props)
	local b = Instance.new("TextButton")
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.AutoButtonColor = true
	for k, v in pairs(props) do b[k] = v end
	return b
end

local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
end

local function addStroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(255, 255, 255)
	s.Thickness = thickness or 1.5
	s.Parent = parent
end

local DARK_BG   = Color3.fromRGB(12, 10, 28)
local PANEL_BG  = Color3.fromRGB(20, 16, 45)
local ACCENT    = Color3.fromRGB(100, 80, 220)
local GREEN_BTN = Color3.fromRGB(50, 180, 70)
local RED_BTN   = Color3.fromRGB(180, 50, 50)
local GOLD      = Color3.fromRGB(255, 210, 50)

-- ─── ScreenGui setup ───────────────────────────────────────────────────────────
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SpaceStrengthGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

-- ─── Top stats bar ─────────────────────────────────────────────────────────────
local topBar = makeFrame({
	Name = "TopBar",
	Size = UDim2.new(1, 0, 0, 56),
	Position = UDim2.new(0, 0, 0, 0),
	BackgroundColor3 = DARK_BG,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Parent = screenGui,
})

local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 20)
topLayout.Parent = topBar

local function makeStatLabel(name, default)
	local lbl = makeLabel({
		Name = name,
		Size = UDim2.new(0, 200, 0, 40),
		Text = default,
		TextColor3 = Color3.fromRGB(220, 220, 255),
		Font = Enum.Font.Gotham,
		Parent = topBar,
	})
	return lbl
end

local strengthLabel    = makeStatLabel("StrengthLabel",    "Strength: 0")
local perTickLabel     = makeStatLabel("PerTickLabel",     "Per Tick: 1")
local multiplierLabel  = makeStatLabel("MultiplierLabel",  "Multiplier: 1x")
local rebirthLabel     = makeStatLabel("RebirthLabel",     "Rebirths: 0")

-- ─── Shop toggle button ────────────────────────────────────────────────────────
local shopToggle = makeButton({
	Name = "ShopToggle",
	Size = UDim2.new(0, 110, 0, 44),
	Position = UDim2.new(1, -120, 0, 62),
	BackgroundColor3 = ACCENT,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "SHOP",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = screenGui,
})
addCorner(shopToggle)

-- ─── Leaderboard toggle button ────────────────────────────────────────────────
local lbToggle = makeButton({
	Name = "LBToggle",
	Size = UDim2.new(0, 110, 0, 44),
	Position = UDim2.new(1, -120, 0, 116),
	BackgroundColor3 = Color3.fromRGB(40, 100, 40),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "LEADERBOARD",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	Parent = screenGui,
})
addCorner(lbToggle)

-- ─── Rebirth button ────────────────────────────────────────────────────────────
local rebirthToggle = makeButton({
	Name = "RebirthToggle",
	Size = UDim2.new(0, 160, 0, 50),
	Position = UDim2.new(0.5, -80, 1, -70),
	BackgroundColor3 = Color3.fromRGB(180, 60, 220),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "REBIRTH",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = screenGui,
})
addCorner(rebirthToggle)

-- ─── Shop panel ────────────────────────────────────────────────────────────────
local shopPanel = makeFrame({
	Name = "ShopPanel",
	Size = UDim2.new(0, 340, 1, -120),
	Position = UDim2.new(1, 10, 0, 60),  -- off-screen (hidden)
	BackgroundColor3 = PANEL_BG,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Parent = screenGui,
})
addCorner(shopPanel, 12)
addStroke(shopPanel, ACCENT, 1.5)

local shopVisible = false

local shopTitleBar = makeFrame({
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	Parent = shopPanel,
})
addCorner(shopTitleBar, 12)

makeLabel({
	Size = UDim2.new(0.8, 0, 1, 0),
	Position = UDim2.new(0, 12, 0, 0),
	Text = "SPACE SHOP",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = shopTitleBar,
})

local shopClose = makeButton({
	Size = UDim2.new(0, 40, 0, 40),
	Position = UDim2.new(1, -46, 0, 4),
	BackgroundColor3 = RED_BTN,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = shopTitleBar,
})
addCorner(shopClose)

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Size = UDim2.new(1, -10, 1, -58)
shopScroll.Position = UDim2.new(0, 5, 0, 52)
shopScroll.BackgroundTransparency = 1
shopScroll.ScrollBarThickness = 6
shopScroll.ScrollBarImageColor3 = ACCENT
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.Parent = shopPanel

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.Padding = UDim.new(0, 6)
shopListLayout.Parent = shopScroll

local shopPadding = Instance.new("UIPadding")
shopPadding.PaddingLeft   = UDim.new(0, 4)
shopPadding.PaddingRight  = UDim.new(0, 4)
shopPadding.PaddingTop    = UDim.new(0, 4)
shopPadding.Parent = shopScroll

-- Item row references for updates
local shopItemRows = {}

local function buildShopRows()
	for _, child in ipairs(shopScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	shopItemRows = {}

	for _, item in ipairs(Config.Items) do
		local row = makeFrame({
			Name = "Row_" .. item.id,
			Size = UDim2.new(1, -8, 0, 72),
			BackgroundColor3 = Color3.fromRGB(28, 22, 55),
			BorderSizePixel = 0,
			Parent = shopScroll,
		})
		addCorner(row)

		-- Color swatch
		local swatch = makeFrame({
			Size = UDim2.new(0, 10, 1, -10),
			Position = UDim2.new(0, 0, 0, 5),
			BackgroundColor3 = item.color,
			BorderSizePixel = 0,
			Parent = row,
		})
		addCorner(swatch, 5)

		-- Item name
		local nameLabel = makeLabel({
			Size = UDim2.new(0.55, 0, 0, 24),
			Position = UDim2.new(0, 16, 0, 6),
			Text = item.name,
			TextColor3 = item.color,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.GothamBold,
			Parent = row,
		})

		-- Cost & income info
		local infoLabel = makeLabel({
			Size = UDim2.new(0.55, 0, 0, 20),
			Position = UDim2.new(0, 16, 0, 32),
			Text = "Cost: " .. fmt(item.cost) .. "  |  +" .. fmt(item.income) .. "/tick",
			TextColor3 = Color3.fromRGB(180, 180, 220),
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.Gotham,
			Parent = row,
		})

		-- Owned count
		local ownedLabel = makeLabel({
			Name = "Owned",
			Size = UDim2.new(0.2, 0, 0, 20),
			Position = UDim2.new(0, 16, 0, 50),
			Text = "Owned: 0",
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.Gotham,
			Parent = row,
		})

		-- Buy button
		local buyBtn = makeButton({
			Name = "BuyBtn",
			Size = UDim2.new(0, 80, 0, 56),
			Position = UDim2.new(1, -88, 0, 8),
			BackgroundColor3 = GREEN_BTN,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			Text = "BUY",
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			Parent = row,
		})
		addCorner(buyBtn)

		-- Lock overlay (shown when rebirth locked)
		local lockOverlay = makeFrame({
			Name = "LockOverlay",
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.3,
			Visible = false,
			Parent = row,
		})
		addCorner(lockOverlay)

		local lockLabel = makeLabel({
			Size = UDim2.new(1, 0, 1, 0),
			Text = "Rebirth " .. tostring(item.requiredRebirth) .. " Required",
			TextColor3 = Color3.fromRGB(255, 100, 100),
			Parent = lockOverlay,
		})

		-- Buy click
		buyBtn.MouseButton1Click:Connect(function()
			if localData.rebirthTier < item.requiredRebirth then return end
			if localData.strength < item.cost then return end
			PurchaseRemote:FireServer(item.id)
		end)

		shopItemRows[item.id] = {
			row         = row,
			ownedLabel  = ownedLabel,
			buyBtn      = buyBtn,
			lockOverlay = lockOverlay,
		}
	end
end

buildShopRows()

-- Update shop row states based on current data
local function updateShopRows()
	for itemIndex, item in ipairs(Config.Items) do
		local refs = shopItemRows[item.id]
		if refs then
			local locked = localData.rebirthTier < item.requiredRebirth
			refs.lockOverlay.Visible = locked

			-- Check buy order: must own the previous item first
			local prevItem = (itemIndex > 1) and Config.Items[itemIndex - 1] or nil
			local orderLocked = prevItem and not localData.ownedItems[prevItem.id]

			if localData.ownedItems[item.id] then
				refs.buyBtn.Text = "OWNED"
				refs.buyBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
				refs.ownedLabel.Text = "Owned: YES"
			elseif locked then
				refs.buyBtn.Text = "LOCKED"
				refs.buyBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
			elseif orderLocked then
				refs.buyBtn.Text = "BUY " .. prevItem.name .. " FIRST"
				refs.buyBtn.BackgroundColor3 = Color3.fromRGB(80, 60, 20)
				refs.ownedLabel.Text = "Owned: NO"
			elseif localData.strength >= item.cost then
				refs.buyBtn.Text = "BUY"
				refs.buyBtn.BackgroundColor3 = GREEN_BTN
				refs.ownedLabel.Text = "Owned: NO"
			else
				refs.buyBtn.Text = "BUY"
				refs.buyBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
				refs.ownedLabel.Text = "Owned: NO"
			end
		end
	end
end

-- Shop open/close tween
local shopOpenPos  = UDim2.new(1, -350, 0, 60)
local shopClosePos = UDim2.new(1, 10,   0, 60)
local shopTweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function setShopVisible(visible)
	shopVisible = visible
	local targetPos = visible and shopOpenPos or shopClosePos
	TweenService:Create(shopPanel, shopTweenInfo, { Position = targetPos }):Play()
end

shopToggle.MouseButton1Click:Connect(function() setShopVisible(not shopVisible) end)
shopClose.MouseButton1Click:Connect(function() setShopVisible(false) end)

-- ─── Aura toggle button ───────────────────────────────────────────────────────
local auraToggle = makeButton({
	Name = "AuraToggle",
	Size = UDim2.new(0, 110, 0, 44),
	Position = UDim2.new(1, -120, 0, 170),
	BackgroundColor3 = Color3.fromRGB(120, 50, 180),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "AURA SHOP",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	Parent = screenGui,
})
addCorner(auraToggle)

-- ─── Aura panel ───────────────────────────────────────────────────────────────
local auraPanel = makeFrame({
	Name = "AuraPanel",
	Size = UDim2.new(0, 340, 1, -120),
	Position = UDim2.new(0, -350, 0, 60),   -- off-screen left (hidden)
	BackgroundColor3 = PANEL_BG,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Parent = screenGui,
})
addCorner(auraPanel, 12)
addStroke(auraPanel, Color3.fromRGB(120, 50, 180), 1.5)

local auraVisible = false
local auraTweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local auraOpenPos  = UDim2.new(0, 10,   0, 60)
local auraClosePos = UDim2.new(0, -350, 0, 60)

local function setAuraVisible(v)
	auraVisible = v
	TweenService:Create(auraPanel, auraTweenInfo, { Position = v and auraOpenPos or auraClosePos }):Play()
end

local auraTitleBar = makeFrame({
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundColor3 = Color3.fromRGB(100, 40, 160),
	BorderSizePixel = 0,
	Parent = auraPanel,
})
addCorner(auraTitleBar, 12)

makeLabel({
	Size = UDim2.new(0.78, 0, 1, 0),
	Position = UDim2.new(0, 12, 0, 0),
	Text = "AURA SHOP",
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = auraTitleBar,
})

local auraClose = makeButton({
	Size = UDim2.new(0, 40, 0, 40),
	Position = UDim2.new(1, -46, 0, 4),
	BackgroundColor3 = RED_BTN,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = auraTitleBar,
})
addCorner(auraClose)

local auraScroll = Instance.new("ScrollingFrame")
auraScroll.Size = UDim2.new(1, -10, 1, -58)
auraScroll.Position = UDim2.new(0, 5, 0, 52)
auraScroll.BackgroundTransparency = 1
auraScroll.ScrollBarThickness = 6
auraScroll.ScrollBarImageColor3 = Color3.fromRGB(120, 50, 180)
auraScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
auraScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
auraScroll.Parent = auraPanel

local auraListLayout = Instance.new("UIListLayout")
auraListLayout.Padding = UDim.new(0, 6)
auraListLayout.Parent = auraScroll

local auraPadding = Instance.new("UIPadding")
auraPadding.PaddingLeft = UDim.new(0, 4)
auraPadding.PaddingRight = UDim.new(0, 4)
auraPadding.PaddingTop = UDim.new(0, 4)
auraPadding.Parent = auraScroll

-- Aura row references for updates
local auraTitleRows = {}

local function buildAuraRows()
	for _, child in ipairs(auraScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	auraTitleRows = {}

	for _, title in ipairs(Config.Titles) do
		local row = makeFrame({
			Name = "TitleRow_" .. title.id,
			Size = UDim2.new(1, -8, 0, 68),
			BackgroundColor3 = Color3.fromRGB(25, 18, 50),
			BorderSizePixel = 0,
			Parent = auraScroll,
		})
		addCorner(row)

		-- Colored title preview badge
		local badge = makeFrame({
			Size = UDim2.new(0, 120, 0, 36),
			Position = UDim2.new(0, 8, 0.5, -18),
			BackgroundColor3 = title.color,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Parent = row,
		})
		addCorner(badge, 10)
		addStroke(badge, title.textColor, 1.5)

		local badgeLabel = makeLabel({
			Size = UDim2.new(1, -6, 1, 0),
			Position = UDim2.new(0, 3, 0, 0),
			RichText = true,
			Text = Config.titleRichText(title),
			TextColor3 = title.textColor,
			TextStrokeColor3 = title.color,
			TextStrokeTransparency = title.strokeTransparency or 0.4,
			Font = Enum.Font.GothamBold,
			Parent = badge,
		})
		-- Apply the title's unique font if available
		local ok, f = pcall(function() return Enum.Font[title.font or "GothamBold"] end)
		if ok and f then badgeLabel.Font = f end

		-- Cost label (shows lifetime strength milestone needed)
		local costLabel = makeLabel({
			Size = UDim2.new(0, 130, 0, 24),
			Position = UDim2.new(0, 8, 1, -28),
			Text = title.cost == 0 and "FREE" or ("Need: " .. fmt(title.cost) .. " total"),
			TextColor3 = title.cost == 0 and Color3.fromRGB(100, 255, 100) or Color3.fromRGB(180, 180, 220),
			Font = Enum.Font.Gotham,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextSize = 13,
			TextScaled = false,
			Parent = row,
		})

		-- Action button
		local actionBtn = makeButton({
			Name = "ActionBtn",
			Size = UDim2.new(0, 100, 0, 52),
			Position = UDim2.new(1, -108, 0, 8),
			BackgroundColor3 = GREEN_BTN,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			Text = "BUY",
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			Parent = row,
		})
		addCorner(actionBtn)

		actionBtn.MouseButton1Click:Connect(function()
			if localData.equippedTitle == title.id then return end
			if localData.ownedTitles[title.id] then
				EquipTitleRemote:FireServer(title.id)
			end
		end)

		auraTitleRows[title.id] = { row = row, actionBtn = actionBtn, costLabel = costLabel }
	end
end

buildAuraRows()

local function updateAuraRows()
	for _, title in ipairs(Config.Titles) do
		local refs = auraTitleRows[title.id]
		if refs then
			local owned    = localData.ownedTitles[title.id]
			local equipped = localData.equippedTitle == title.id

			if equipped then
				refs.actionBtn.Text             = "EQUIPPED"
				refs.actionBtn.BackgroundColor3 = GOLD
			elseif owned then
				refs.actionBtn.Text             = "EQUIP"
				refs.actionBtn.BackgroundColor3 = Color3.fromRGB(60, 100, 220)
			else
				refs.actionBtn.Text             = "LOCKED"
				refs.actionBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
			end

			-- Update cost label to show how far away the player is
			if refs.costLabel then
				if owned then
					refs.costLabel.Text      = title.cost == 0 and "FREE" or ("Earned: " .. fmt(title.cost))
					refs.costLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
				else
					refs.costLabel.Text      = "Need: " .. fmt(title.cost) .. " total"
					refs.costLabel.TextColor3 = Color3.fromRGB(180, 180, 220)
				end
			end
		end
	end
end

auraToggle.MouseButton1Click:Connect(function() setAuraVisible(not auraVisible) end)
auraClose.MouseButton1Click:Connect(function() setAuraVisible(false) end)

-- ─── Leaderboard panel ────────────────────────────────────────────────────────
local lbPanel = makeFrame({
	Name = "LeaderboardPanel",
	Size = UDim2.new(0, 300, 0, 500),
	Position = UDim2.new(0, 10, 0, 60),
	BackgroundColor3 = PANEL_BG,
	BackgroundTransparency = 0.05,
	Visible = false,
	BorderSizePixel = 0,
	Parent = screenGui,
})
addCorner(lbPanel, 12)
addStroke(lbPanel, Color3.fromRGB(50, 180, 50), 1.5)

local lbVisible = false

local lbTitleBar = makeFrame({
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundColor3 = Color3.fromRGB(30, 120, 50),
	BorderSizePixel = 0,
	Parent = lbPanel,
})
addCorner(lbTitleBar, 12)

makeLabel({
	Size = UDim2.new(0.75, 0, 1, 0),
	Position = UDim2.new(0, 12, 0, 0),
	Text = "TOP 50 STRENGTH",
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = lbTitleBar,
})

local lbClose = makeButton({
	Size = UDim2.new(0, 40, 0, 40),
	Position = UDim2.new(1, -46, 0, 4),
	BackgroundColor3 = RED_BTN,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = lbTitleBar,
})
addCorner(lbClose)

local lbScroll = Instance.new("ScrollingFrame")
lbScroll.Size = UDim2.new(1, -10, 1, -58)
lbScroll.Position = UDim2.new(0, 5, 0, 52)
lbScroll.BackgroundTransparency = 1
lbScroll.ScrollBarThickness = 5
lbScroll.ScrollBarImageColor3 = Color3.fromRGB(50, 180, 50)
lbScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
lbScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
lbScroll.Parent = lbPanel

local lbListLayout = Instance.new("UIListLayout")
lbListLayout.Padding = UDim.new(0, 4)
lbListLayout.Parent = lbScroll

local lbPadding = Instance.new("UIPadding")
lbPadding.PaddingLeft = UDim.new(0, 4)
lbPadding.PaddingRight = UDim.new(0, 4)
lbPadding.PaddingTop = UDim.new(0, 4)
lbPadding.Parent = lbScroll

local function populateLeaderboard(entries)
	for _, child in ipairs(lbScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	if not entries or #entries == 0 then
		makeLabel({
			Size = UDim2.new(1, -8, 0, 40),
			Text = "No data yet!",
			TextColor3 = Color3.fromRGB(180, 180, 180),
			Parent = lbScroll,
		})
		return
	end

	local rankColors = {
		Color3.fromRGB(255, 215, 0),   -- 1st gold
		Color3.fromRGB(200, 200, 200), -- 2nd silver
		Color3.fromRGB(200, 130, 70),  -- 3rd bronze
	}

	for _, entry in ipairs(entries) do
		local entryFrame = makeFrame({
			Size = UDim2.new(1, -8, 0, 38),
			BackgroundColor3 = Color3.fromRGB(22, 18, 50),
			BorderSizePixel = 0,
			Parent = lbScroll,
		})
		addCorner(entryFrame, 6)

		local rankColor = rankColors[entry.rank] or Color3.fromRGB(180, 180, 220)
		local rankStr = "#" .. entry.rank

		makeLabel({
			Size = UDim2.new(0, 36, 1, 0),
			Position = UDim2.new(0, 4, 0, 0),
			Text = rankStr,
			TextColor3 = rankColor,
			Font = Enum.Font.GothamBold,
			Parent = entryFrame,
		})

		makeLabel({
			Size = UDim2.new(0.5, 0, 1, 0),
			Position = UDim2.new(0, 44, 0, 0),
			Text = entry.name,
			TextColor3 = Color3.fromRGB(220, 220, 255),
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.Gotham,
			Parent = entryFrame,
		})

		makeLabel({
			Size = UDim2.new(0.35, 0, 1, 0),
			Position = UDim2.new(0.62, 0, 0, 0),
			Text = fmt(entry.strength),
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = Enum.Font.GothamBold,
			Parent = entryFrame,
		})
	end
end

local function openLeaderboard()
	lbPanel.Visible = true
	lbVisible = true

	-- Show loading state
	for _, child in ipairs(lbScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	makeLabel({
		Size = UDim2.new(1, -8, 0, 40),
		Text = "Loading...",
		TextColor3 = Color3.fromRGB(180, 180, 180),
		Parent = lbScroll,
	})

	task.spawn(function()
		local ok, result = pcall(function()
			return GetLBRemote:InvokeServer()
		end)
		if ok and result then
			populateLeaderboard(result)
		else
			populateLeaderboard({})
		end
	end)
end

local function closeLeaderboard()
	lbPanel.Visible = false
	lbVisible = false
end

lbToggle.MouseButton1Click:Connect(function()
	if lbVisible then closeLeaderboard() else openLeaderboard() end
end)
lbClose.MouseButton1Click:Connect(closeLeaderboard)

-- ─── Rebirth panel ────────────────────────────────────────────────────────────
local rebirthPanel = makeFrame({
	Name = "RebirthPanel",
	Size = UDim2.new(0, 420, 0, 320),
	Position = UDim2.new(0.5, -210, 0.5, -160),
	BackgroundColor3 = Color3.fromRGB(18, 10, 35),
	Visible = false,
	BorderSizePixel = 0,
	Parent = screenGui,
})
addCorner(rebirthPanel, 16)
addStroke(rebirthPanel, Color3.fromRGB(180, 60, 220), 2)

local rebirthVisible = false

local rbTitle = makeLabel({
	Size = UDim2.new(1, 0, 0, 50),
	Text = "REBIRTH",
	TextColor3 = Color3.fromRGB(220, 100, 255),
	Font = Enum.Font.GothamBold,
	Parent = rebirthPanel,
})

local rbInfo = makeLabel({
	Size = UDim2.new(0.9, 0, 0, 80),
	Position = UDim2.new(0.05, 0, 0, 55),
	Text = "",
	TextColor3 = Color3.fromRGB(200, 200, 240),
	Font = Enum.Font.Gotham,
	TextWrapped = true,
	TextScaled = false,
	TextSize = 16,
	Parent = rebirthPanel,
})

local rbWarning = makeLabel({
	Size = UDim2.new(0.9, 0, 0, 40),
	Position = UDim2.new(0.05, 0, 0, 140),
	Text = "WARNING: Resets all strength and items!",
	TextColor3 = Color3.fromRGB(255, 100, 100),
	Font = Enum.Font.Gotham,
	TextSize = 14,
	TextWrapped = true,
	TextScaled = false,
	Parent = rebirthPanel,
})

local rbConfirm = makeButton({
	Size = UDim2.new(0, 160, 0, 50),
	Position = UDim2.new(0.5, -170, 0, 195),
	BackgroundColor3 = Color3.fromRGB(180, 60, 220),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "CONFIRM REBIRTH",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	Parent = rebirthPanel,
})
addCorner(rbConfirm)

local rbCancel = makeButton({
	Size = UDim2.new(0, 120, 0, 50),
	Position = UDim2.new(0.5, 20, 0, 195),
	BackgroundColor3 = RED_BTN,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "CANCEL",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	Parent = rebirthPanel,
})
addCorner(rbCancel)

local rbAlreadyMax = makeLabel({
	Size = UDim2.new(0.9, 0, 0, 50),
	Position = UDim2.new(0.05, 0, 0, 250),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 210, 50),
	Font = Enum.Font.Gotham,
	TextSize = 15,
	Parent = rebirthPanel,
})

local rbCloseBtn = makeButton({
	Size = UDim2.new(0, 40, 0, 40),
	Position = UDim2.new(1, -48, 0, 8),
	BackgroundColor3 = RED_BTN,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Parent = rebirthPanel,
})
addCorner(rbCloseBtn)

local pendingRebirthTier = 0

local function updateRebirthPanel()
	local nextTier = localData.rebirthTier + 1
	local rb = Config.Rebirths[nextTier]

	if not rb then
		rbInfo.Text = "You have reached max rebirth tier!\nCurrent multiplier: " .. localData.multiplier .. "x"
		rbWarning.Visible = false
		rbConfirm.Visible = false
		rbAlreadyMax.Text = "MAX REBIRTH ACHIEVED!"
		pendingRebirthTier = 0
		return
	end

	rbWarning.Visible = true
	rbConfirm.Visible = true
	rbAlreadyMax.Text = ""

	local canAfford = localData.strength >= rb.cost
	rbInfo.Text = rb.name .. "\n" ..
		rb.desc .. "\n" ..
		"Cost: " .. fmt(rb.cost) .. " strength\n" ..
		"Your strength: " .. fmt(localData.strength) ..
		(canAfford and "" or "  (NOT ENOUGH!)")

	if canAfford then
		rbConfirm.BackgroundColor3 = Color3.fromRGB(180, 60, 220)
		rbConfirm.Text = "CONFIRM REBIRTH"
	else
		rbConfirm.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
		rbConfirm.Text = "NEED " .. fmt(rb.cost - localData.strength) .. " MORE"
	end

	pendingRebirthTier = nextTier
end

rebirthToggle.MouseButton1Click:Connect(function()
	rebirthVisible = not rebirthVisible
	rebirthPanel.Visible = rebirthVisible
	if rebirthVisible then
		updateRebirthPanel()
	end
end)

rbCloseBtn.MouseButton1Click:Connect(function()
	rebirthPanel.Visible = false
	rebirthVisible = false
end)

rbCancel.MouseButton1Click:Connect(function()
	rebirthPanel.Visible = false
	rebirthVisible = false
end)

rbConfirm.MouseButton1Click:Connect(function()
	if pendingRebirthTier == 0 then return end
	local rb = Config.Rebirths[pendingRebirthTier]
	if not rb then return end
	if localData.strength < rb.cost then return end

	RebirthRemote:FireServer(pendingRebirthTier)
	rebirthPanel.Visible = false
	rebirthVisible = false

	-- Flash confirmation
	task.spawn(function()
		local flashLabel = makeLabel({
			Size = UDim2.new(0, 500, 0, 80),
			Position = UDim2.new(0.5, -250, 0.5, -40),
			Text = "REBIRTH! " .. rb.multiplier .. "x MULTIPLIER!",
			TextColor3 = Color3.fromRGB(255, 215, 50),
			Font = Enum.Font.GothamBold,
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.3,
			ZIndex = 10,
			Parent = screenGui,
		})
		addCorner(flashLabel, 12)
		task.wait(2.5)
		TweenService:Create(flashLabel, TweenInfo.new(0.5), {
			TextTransparency = 1,
			BackgroundTransparency = 1,
		}):Play()
		task.wait(0.6)
		flashLabel:Destroy()
	end)
end)

-- ─── Click popup (floating "+X" text) ─────────────────────────────────────────
-- Reuse a pool of BillboardGui labels on the Moon to show click income.
-- We keep a single label and re-trigger its tween each time.
local moonPart = nil
task.spawn(function()
	local moonModel = workspace:WaitForChild("ClickMoon", 10)
	if moonModel then
		moonPart = moonModel:FindFirstChild("MoonPart")
	end
end)

local clickBillboard = nil
local function ensureClickBillboard()
	if clickBillboard then return end
	if not moonPart then return end

	clickBillboard = Instance.new("BillboardGui")
	clickBillboard.Size = UDim2.new(0, 180, 0, 50)
	clickBillboard.StudsOffset = Vector3.new(0, 6, 0)
	clickBillboard.AlwaysOnTop = true
	clickBillboard.Parent = moonPart

	local cl = makeLabel({
		Name = "ClickLabel",
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		TextColor3 = GOLD,
		Font = Enum.Font.GothamBold,
		Parent = clickBillboard,
	})
end

local clickLabelTween = nil
local function showClickPopup()
	ensureClickBillboard()
	if not clickBillboard then return end

	local cl = clickBillboard:FindFirstChild("ClickLabel")
	if not cl then return end

	cl.Text = "+" .. fmt(localData.clickIncome)
	cl.TextTransparency = 0

	if clickLabelTween then clickLabelTween:Cancel() end
	clickLabelTween = TweenService:Create(cl, TweenInfo.new(0.8, Enum.EasingStyle.Quad), {
		TextTransparency = 1,
	})
	clickLabelTween:Play()
end

-- Moon pulse on click
local moonPulseTween = nil
local function pulseMoon()
	if not moonPart then return end
	local origSize = Vector3.new(22, 22, 22)
	if moonPulseTween then moonPulseTween:Cancel() end
	moonPart.Size = Vector3.new(24, 24, 24)
	moonPulseTween = TweenService:Create(moonPart, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
		Size = origSize,
	})
	moonPulseTween:Play()
end

-- ─── Moon click detection ──────────────────────────────────────────────────────
task.spawn(function()
	local moonModel = workspace:WaitForChild("ClickMoon", 15)
	if not moonModel then return end
	local mp = moonModel:WaitForChild("MoonPart", 10)
	if not mp then return end

	local cd = mp:WaitForChild("ClickDetector", 10)
	if not cd then return end

	cd.MouseClick:Connect(function(player)
		if player ~= LocalPlayer then return end
		ClickRemote:FireServer()
		pulseMoon()
		showClickPopup()
	end)
end)

-- ─── Data sync from server ─────────────────────────────────────────────────────
UpdateRemote.OnClientEvent:Connect(function(serverData)
	localData.strength         = serverData.strength or 0
	localData.lifetimeStrength = serverData.lifetimeStrength or 0
	localData.rebirthTier      = serverData.rebirthTier or 0
	localData.multiplier       = serverData.multiplier or 1
	localData.ownedItems       = serverData.ownedItems or {}
	localData.ownedTitles      = serverData.ownedTitles or {}
	localData.equippedTitle    = serverData.equippedTitle or "noobie"
	localData.clickIncome      = serverData.clickIncome or 1

	-- Update top bar
	strengthLabel.Text   = "Strength: " .. fmt(localData.strength)
	perTickLabel.Text    = "Per Tick: +" .. fmt(localData.clickIncome)
	multiplierLabel.Text = "Multiplier: " .. localData.multiplier .. "x"
	rebirthLabel.Text    = "Rebirths: "  .. localData.rebirthTier

	if shopVisible then updateShopRows() end
	if rebirthVisible then updateRebirthPanel() end
	if auraVisible then updateAuraRows() end

	showClickPopup()
end)
