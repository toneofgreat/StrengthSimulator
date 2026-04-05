-- GameClient (LocalScript) - StarterPlayerScripts
-- Find The Lettuces - Client UI (Find The Chomiks style)

print("[FindTheLettuces] Client starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local LettuceConfig = require(ReplicatedStorage:WaitForChild("LettuceConfig", 10))

local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
if not remotes then
	warn("[FindTheLettuces] Remotes folder not found!")
	return
end

local getLettuceDataRemote = remotes:WaitForChild("GetLettuceData")
local getTopLettucePlayersRemote = remotes:WaitForChild("GetTopLettucePlayers")
local getRewardsRemote = remotes:WaitForChild("GetRewards")
local codeDoorRemote = remotes:WaitForChild("CodeDoor")
local findLettuceRemote = remotes:WaitForChild("FindLettuce")
local toggleSwitchRemote = remotes:WaitForChild("ToggleSwitch")
local stepColorPadRemote = remotes:WaitForChild("StepColorPad")
local collectKeyRemote = remotes:WaitForChild("CollectKey")
local lettuceFoundNotify = remotes:WaitForChild("LettuceFoundNotify")
local milestoneNotify = remotes:WaitForChild("MilestoneNotify")
local puzzleSolvedNotify = remotes:WaitForChild("PuzzleSolvedNotify")
local simonSaysRemote = remotes:WaitForChild("SimonSays")
local timedRunRemote = remotes:WaitForChild("TimedRun")
local buttonHuntRemote = remotes:WaitForChild("ButtonHunt")

print("[FindTheLettuces] Client remotes loaded!")

--------------------------------------------------------------
-- THEME
--------------------------------------------------------------
local THEME = {
	Background = Color3.fromRGB(15, 15, 25),
	Panel = Color3.fromRGB(25, 25, 40),
	PanelLight = Color3.fromRGB(35, 35, 55),
	Accent = Color3.fromRGB(255, 180, 50),
	AccentGreen = Color3.fromRGB(50, 200, 80),
	AccentRed = Color3.fromRGB(220, 60, 60),
	Text = Color3.fromRGB(240, 240, 240),
	TextDim = Color3.fromRGB(160, 160, 180),
	Gold = Color3.fromRGB(255, 200, 50),
	Silver = Color3.fromRGB(200, 200, 210),
	Bronze = Color3.fromRGB(205, 127, 50),
}

--------------------------------------------------------------
-- UI HELPERS
--------------------------------------------------------------
local function createCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function createStroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(60, 60, 80)
	s.Thickness = thickness or 1.5
	s.Parent = parent
	return s
end

local function createPadding(parent, padding)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, padding or 8)
	p.PaddingBottom = UDim.new(0, padding or 8)
	p.PaddingLeft = UDim.new(0, padding or 8)
	p.PaddingRight = UDim.new(0, padding or 8)
	p.Parent = parent
	return p
end

--------------------------------------------------------------
-- SCREEN GUI
--------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FindTheLettucesUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player:WaitForChild("PlayerGui")

--------------------------------------------------------------
-- STATE
--------------------------------------------------------------
local foundLettuces = {}
local lettuceCount = 0
local totalLettuces = #LettuceConfig.Lettuces
local currentArea = "Spawn Island"
local activePanel = nil

--------------------------------------------------------------
-- STATS PANEL (top-left)
--------------------------------------------------------------
local statsPanel = Instance.new("Frame")
statsPanel.Name = "StatsPanel"
statsPanel.Size = UDim2.new(0, 220, 0, 60)
statsPanel.Position = UDim2.new(0, 15, 0, 15)
statsPanel.BackgroundColor3 = THEME.Panel
statsPanel.BackgroundTransparency = 0.15
statsPanel.Parent = screenGui
createCorner(statsPanel, 10)
createStroke(statsPanel, THEME.Accent, 2)

createPadding(statsPanel, 10)

local lettuceCountLabel = Instance.new("TextLabel")
lettuceCountLabel.Name = "LettuceCount"
lettuceCountLabel.Size = UDim2.new(1, 0, 0.6, 0)
lettuceCountLabel.Position = UDim2.new(0, 0, 0, 0)
lettuceCountLabel.BackgroundTransparency = 1
lettuceCountLabel.Text = "0/55 Lettuces Found"
lettuceCountLabel.TextColor3 = THEME.Gold
lettuceCountLabel.TextScaled = true
lettuceCountLabel.Font = Enum.Font.GothamBold
lettuceCountLabel.TextXAlignment = Enum.TextXAlignment.Left
lettuceCountLabel.Parent = statsPanel

local areaLabel = Instance.new("TextLabel")
areaLabel.Name = "AreaLabel"
areaLabel.Size = UDim2.new(1, 0, 0.35, 0)
areaLabel.Position = UDim2.new(0, 0, 0.6, 0)
areaLabel.BackgroundTransparency = 1
areaLabel.Text = "Spawn Island"
areaLabel.TextColor3 = THEME.TextDim
areaLabel.TextScaled = true
areaLabel.Font = Enum.Font.Gotham
areaLabel.TextXAlignment = Enum.TextXAlignment.Left
areaLabel.Parent = statsPanel

--------------------------------------------------------------
-- SIDE BUTTONS
--------------------------------------------------------------
local function createSideButton(name, text, position, color)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.new(0, 140, 0, 40)
	btn.Position = position
	btn.BackgroundColor3 = color or THEME.Panel
	btn.BackgroundTransparency = 0.1
	btn.Text = text
	btn.TextColor3 = THEME.Text
	btn.TextScaled = true
	btn.Font = Enum.Font.GothamBold
	btn.Parent = screenGui
	createCorner(btn, 8)
	createStroke(btn, color or THEME.Accent, 1.5)
	return btn
end

local indexBtn = createSideButton("IndexBtn", "Lettuce Index", UDim2.new(1, -155, 0, 15), THEME.Accent)
local leaderBtn = createSideButton("LeaderBtn", "Leaderboard", UDim2.new(1, -155, 0, 65), THEME.AccentGreen)

--------------------------------------------------------------
-- MOBILE SHIFTLOCK
--------------------------------------------------------------
local shiftLockEnabled = false
local shiftLockBtn = Instance.new("TextButton")
shiftLockBtn.Name = "ShiftLockBtn"
shiftLockBtn.Size = UDim2.new(0, 50, 0, 50)
shiftLockBtn.Position = UDim2.new(0, 15, 1, -65)
shiftLockBtn.BackgroundColor3 = THEME.Panel
shiftLockBtn.BackgroundTransparency = 0.2
shiftLockBtn.Text = "SL"
shiftLockBtn.TextColor3 = THEME.TextDim
shiftLockBtn.TextScaled = true
shiftLockBtn.Font = Enum.Font.GothamBold
shiftLockBtn.Visible = UserInputService.TouchEnabled
shiftLockBtn.Parent = screenGui
createCorner(shiftLockBtn, 10)
createStroke(shiftLockBtn, THEME.TextDim, 1.5)

shiftLockBtn.MouseButton1Click:Connect(function()
	shiftLockEnabled = not shiftLockEnabled
	if shiftLockEnabled then
		shiftLockBtn.BackgroundColor3 = THEME.Accent
		shiftLockBtn.TextColor3 = THEME.Text
		player.DevEnableMouseLock = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	else
		shiftLockBtn.BackgroundColor3 = THEME.Panel
		shiftLockBtn.TextColor3 = THEME.TextDim
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)

RunService.RenderStepped:Connect(function()
	if shiftLockEnabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		local char = player.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local cam = workspace.CurrentCamera
			if hrp and cam then
				local camLook = cam.CFrame.LookVector
				local flatLook = Vector3.new(camLook.X, 0, camLook.Z).Unit
				hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + flatLook)
			end
		end
	end
end)

--------------------------------------------------------------
-- LETTUCE INDEX PANEL
--------------------------------------------------------------
local indexPanel = Instance.new("Frame")
indexPanel.Name = "IndexPanel"
indexPanel.Size = UDim2.new(0, 500, 0, 500)
indexPanel.Position = UDim2.new(0.5, -250, 0.5, -250)
indexPanel.BackgroundColor3 = THEME.Panel
indexPanel.BackgroundTransparency = 0.05
indexPanel.Visible = false
indexPanel.Parent = screenGui
createCorner(indexPanel, 12)
createStroke(indexPanel, THEME.Accent, 2)

local indexTitle = Instance.new("TextLabel")
indexTitle.Size = UDim2.new(1, 0, 0, 40)
indexTitle.BackgroundTransparency = 1
indexTitle.Text = "LETTUCE INDEX"
indexTitle.TextColor3 = THEME.Gold
indexTitle.TextScaled = true
indexTitle.Font = Enum.Font.GothamBold
indexTitle.Parent = indexPanel

local indexClose = Instance.new("TextButton")
indexClose.Size = UDim2.new(0, 30, 0, 30)
indexClose.Position = UDim2.new(1, -35, 0, 5)
indexClose.BackgroundColor3 = THEME.AccentRed
indexClose.Text = "X"
indexClose.TextColor3 = THEME.Text
indexClose.TextScaled = true
indexClose.Font = Enum.Font.GothamBold
indexClose.Parent = indexPanel
createCorner(indexClose, 6)

local indexScroll = Instance.new("ScrollingFrame")
indexScroll.Name = "IndexScroll"
indexScroll.Size = UDim2.new(1, -20, 1, -50)
indexScroll.Position = UDim2.new(0, 10, 0, 45)
indexScroll.BackgroundTransparency = 1
indexScroll.ScrollBarThickness = 6
indexScroll.ScrollBarImageColor3 = THEME.Accent
indexScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
indexScroll.Parent = indexPanel

local indexGrid = Instance.new("UIGridLayout")
indexGrid.CellSize = UDim2.new(0, 228, 0, 90)
indexGrid.CellPadding = UDim2.new(0, 8, 0, 8)
indexGrid.SortOrder = Enum.SortOrder.LayoutOrder
indexGrid.Parent = indexScroll

local function refreshLettuceIndex()
	for _, child in ipairs(indexScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for i, lettuce in ipairs(LettuceConfig.Lettuces) do
		local isFound = foundLettuces[tostring(lettuce.Id)] ~= nil
		local diffColor = LettuceConfig.GetDifficultyColor(lettuce.Difficulty)
		local isTop5 = LettuceConfig.IsTop5(lettuce.Id)

		local card = Instance.new("Frame")
		card.Name = "Lettuce_" .. lettuce.Id
		card.Size = UDim2.new(0, 228, 0, 90)
		card.LayoutOrder = i
		card.BackgroundColor3 = isFound and Color3.fromRGB(30, 50, 30) or THEME.PanelLight
		card.BackgroundTransparency = 0.1
		card.Parent = indexScroll
		createCorner(card, 8)

		-- Difficulty color bar (left edge)
		local colorBar = Instance.new("Frame")
		colorBar.Size = UDim2.new(0, 5, 1, -4)
		colorBar.Position = UDim2.new(0, 2, 0, 2)
		colorBar.BackgroundColor3 = diffColor
		colorBar.BorderSizePixel = 0
		colorBar.Parent = card
		createCorner(colorBar, 3)

		-- Lettuce number
		local numLabel = Instance.new("TextLabel")
		numLabel.Size = UDim2.new(0, 30, 0, 20)
		numLabel.Position = UDim2.new(0, 12, 0, 5)
		numLabel.BackgroundTransparency = 1
		numLabel.Text = "#" .. lettuce.Id
		numLabel.TextColor3 = diffColor
		numLabel.TextScaled = true
		numLabel.Font = Enum.Font.GothamBold
		numLabel.TextXAlignment = Enum.TextXAlignment.Left
		numLabel.Parent = card

		-- Difficulty badge
		local diffLabel = Instance.new("TextLabel")
		diffLabel.Size = UDim2.new(0, 80, 0, 16)
		diffLabel.Position = UDim2.new(0, 45, 0, 7)
		diffLabel.BackgroundColor3 = diffColor
		diffLabel.BackgroundTransparency = 0.3
		diffLabel.Text = lettuce.Difficulty
		diffLabel.TextColor3 = THEME.Text
		diffLabel.TextScaled = true
		diffLabel.Font = Enum.Font.GothamBold
		diffLabel.Parent = card
		createCorner(diffLabel, 4)

		-- Name - ALWAYS visible (never "???")
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, -15, 0, 18)
		nameLabel.Position = UDim2.new(0, 12, 0, 27)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = lettuce.Name
		nameLabel.TextColor3 = isFound and THEME.Text or THEME.TextDim
		nameLabel.TextScaled = true
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.Parent = card

		-- Fun fact / Not Found line
		local descLabel = Instance.new("TextLabel")
		descLabel.Size = UDim2.new(1, -15, 0, 28)
		descLabel.Position = UDim2.new(0, 12, 0, 47)
		descLabel.BackgroundTransparency = 1
		descLabel.TextColor3 = THEME.TextDim
		descLabel.TextScaled = true
		descLabel.Font = Enum.Font.Gotham
		descLabel.TextXAlignment = Enum.TextXAlignment.Left
		descLabel.TextWrapped = true
		descLabel.Parent = card

		if isFound then
			-- Show fun fact, but "???" for top 5
			if isTop5 then
				descLabel.Text = "???"
				descLabel.TextColor3 = Color3.fromRGB(255, 0, 60)
			else
				descLabel.Text = lettuce.FunFact or ""
			end
		else
			-- Not found: show area + "Not Found", NO description/hint
			descLabel.Text = lettuce.Area .. " - Not Found"
		end

		-- Found checkmark
		if isFound then
			local check = Instance.new("TextLabel")
			check.Size = UDim2.new(0, 24, 0, 24)
			check.Position = UDim2.new(1, -30, 0, 5)
			check.BackgroundTransparency = 1
			check.Text = "OK"
			check.TextColor3 = THEME.AccentGreen
			check.TextScaled = true
			check.Font = Enum.Font.GothamBold
			check.Parent = card
		end

		-- Mini lettuce icon
		local iconFrame = Instance.new("Frame")
		iconFrame.Size = UDim2.new(0, 20, 0, 20)
		iconFrame.Position = UDim2.new(1, -30, 1, -28)
		iconFrame.BackgroundTransparency = 1
		iconFrame.Parent = card

		for s = 0, 2 do
			local miniStrip = Instance.new("Frame")
			miniStrip.Size = UDim2.new(1, 0, 0, 4)
			miniStrip.Position = UDim2.new(0, 0, 0, s * 6)
			miniStrip.BackgroundColor3 = diffColor
			miniStrip.BackgroundTransparency = isFound and 0.2 or 0.6
			miniStrip.BorderSizePixel = 0
			miniStrip.Parent = iconFrame
			createCorner(miniStrip, 2)
		end
	end

	local rows = math.ceil(#LettuceConfig.Lettuces / 2)
	indexScroll.CanvasSize = UDim2.new(0, 0, 0, rows * 98 + 10)
end

--------------------------------------------------------------
-- LEADERBOARD PANEL
--------------------------------------------------------------
local leaderPanel = Instance.new("Frame")
leaderPanel.Name = "LeaderPanel"
leaderPanel.Size = UDim2.new(0, 380, 0, 450)
leaderPanel.Position = UDim2.new(0.5, -190, 0.5, -225)
leaderPanel.BackgroundColor3 = THEME.Panel
leaderPanel.BackgroundTransparency = 0.05
leaderPanel.Visible = false
leaderPanel.Parent = screenGui
createCorner(leaderPanel, 12)
createStroke(leaderPanel, THEME.AccentGreen, 2)

local leaderTitle = Instance.new("TextLabel")
leaderTitle.Size = UDim2.new(1, 0, 0, 40)
leaderTitle.BackgroundTransparency = 1
leaderTitle.Text = "TOP LETTUCE FINDERS"
leaderTitle.TextColor3 = THEME.Gold
leaderTitle.TextScaled = true
leaderTitle.Font = Enum.Font.GothamBold
leaderTitle.Parent = leaderPanel

local leaderClose = Instance.new("TextButton")
leaderClose.Size = UDim2.new(0, 30, 0, 30)
leaderClose.Position = UDim2.new(1, -35, 0, 5)
leaderClose.BackgroundColor3 = THEME.AccentRed
leaderClose.Text = "X"
leaderClose.TextColor3 = THEME.Text
leaderClose.TextScaled = true
leaderClose.Font = Enum.Font.GothamBold
leaderClose.Parent = leaderPanel
createCorner(leaderClose, 6)

local leaderScroll = Instance.new("ScrollingFrame")
leaderScroll.Size = UDim2.new(1, -20, 1, -50)
leaderScroll.Position = UDim2.new(0, 10, 0, 45)
leaderScroll.BackgroundTransparency = 1
leaderScroll.ScrollBarThickness = 4
leaderScroll.ScrollBarImageColor3 = THEME.AccentGreen
leaderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leaderScroll.Parent = leaderPanel

local leaderLayout = Instance.new("UIListLayout")
leaderLayout.Padding = UDim.new(0, 6)
leaderLayout.SortOrder = Enum.SortOrder.LayoutOrder
leaderLayout.Parent = leaderScroll

local function refreshLeaderboard()
	for _, child in ipairs(leaderScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local ok, topPlayers = pcall(function()
		return getTopLettucePlayersRemote:InvokeServer()
	end)
	if not ok or not topPlayers then return end

	for i, entry in ipairs(topPlayers) do
		if i > 10 then break end

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 36)
		row.LayoutOrder = i
		row.BackgroundColor3 = THEME.PanelLight
		row.BackgroundTransparency = 0.2
		row.Parent = leaderScroll
		createCorner(row, 6)

		local rankColor = THEME.TextDim
		if i == 1 then rankColor = THEME.Gold
		elseif i == 2 then rankColor = THEME.Silver
		elseif i == 3 then rankColor = THEME.Bronze end

		local rankLabel = Instance.new("TextLabel")
		rankLabel.Size = UDim2.new(0, 30, 1, 0)
		rankLabel.Position = UDim2.new(0, 8, 0, 0)
		rankLabel.BackgroundTransparency = 1
		rankLabel.Text = "#" .. i
		rankLabel.TextColor3 = rankColor
		rankLabel.TextScaled = true
		rankLabel.Font = Enum.Font.GothamBold
		rankLabel.Parent = row

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(0.5, 0, 1, 0)
		nameLabel.Position = UDim2.new(0, 45, 0, 0)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = entry.Name
		nameLabel.TextColor3 = THEME.Text
		nameLabel.TextScaled = true
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.Parent = row

		local progressBg = Instance.new("Frame")
		progressBg.Size = UDim2.new(0, 100, 0, 12)
		progressBg.Position = UDim2.new(1, -140, 0.5, -6)
		progressBg.BackgroundColor3 = THEME.Background
		progressBg.Parent = row
		createCorner(progressBg, 4)

		local progressFill = Instance.new("Frame")
		local pct = math.clamp((entry.Lettuces or 0) / totalLettuces, 0, 1)
		progressFill.Size = UDim2.new(pct, 0, 1, 0)
		progressFill.BackgroundColor3 = rankColor
		progressFill.BorderSizePixel = 0
		progressFill.Parent = progressBg
		createCorner(progressFill, 4)

		local countLabel = Instance.new("TextLabel")
		countLabel.Size = UDim2.new(0, 35, 1, 0)
		countLabel.Position = UDim2.new(1, -35, 0, 0)
		countLabel.BackgroundTransparency = 1
		countLabel.Text = tostring(entry.Lettuces or 0)
		countLabel.TextColor3 = rankColor
		countLabel.TextScaled = true
		countLabel.Font = Enum.Font.GothamBold
		countLabel.Parent = row
	end

	leaderScroll.CanvasSize = UDim2.new(0, 0, 0, math.min(#topPlayers, 10) * 42 + 10)
end

--------------------------------------------------------------
-- PANEL TOGGLE
--------------------------------------------------------------
local function togglePanel(panelName)
	if panelName == "index" then
		if activePanel == "index" then
			indexPanel.Visible = false
			activePanel = nil
		else
			leaderPanel.Visible = false
			indexPanel.Visible = true
			activePanel = "index"
			refreshLettuceIndex()
		end
	elseif panelName == "leaderboard" then
		if activePanel == "leaderboard" then
			leaderPanel.Visible = false
			activePanel = nil
		else
			indexPanel.Visible = false
			leaderPanel.Visible = true
			activePanel = "leaderboard"
			refreshLeaderboard()
		end
	end
end

indexBtn.MouseButton1Click:Connect(function() togglePanel("index") end)
leaderBtn.MouseButton1Click:Connect(function() togglePanel("leaderboard") end)
indexClose.MouseButton1Click:Connect(function() togglePanel("index") end)
leaderClose.MouseButton1Click:Connect(function() togglePanel("leaderboard") end)

--------------------------------------------------------------
-- LETTUCE FOUND POPUP
--------------------------------------------------------------
local function showLettuceFoundPopup(info)
	local diffColor = LettuceConfig.GetDifficultyColor(info.Difficulty) or THEME.Accent

	local popup = Instance.new("Frame")
	popup.Size = UDim2.new(0, 320, 0, 120)
	popup.Position = UDim2.new(0.5, -160, 0.5, -60)
	popup.BackgroundColor3 = THEME.Panel
	popup.BackgroundTransparency = 0.05
	popup.Parent = screenGui
	createCorner(popup, 12)
	createStroke(popup, diffColor, 3)

	popup.Size = UDim2.new(0, 0, 0, 0)
	popup.Position = UDim2.new(0.5, 0, 0.5, 0)
	TweenService:Create(popup, TweenInfo.new(0.3, Enum.EasingStyle.Back), {
		Size = UDim2.new(0, 320, 0, 120),
		Position = UDim2.new(0.5, -160, 0.5, -60),
	}):Play()

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 30)
	title.Position = UDim2.new(0, 0, 0, 10)
	title.BackgroundTransparency = 1
	title.Text = "LETTUCE FOUND!"
	title.TextColor3 = diffColor
	title.TextScaled = true
	title.Font = Enum.Font.GothamBold
	title.Parent = popup

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.Position = UDim2.new(0, 0, 0, 42)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = info.Name .. " [" .. info.Difficulty .. "]"
	nameLabel.TextColor3 = THEME.Text
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = popup

	local countLabel = Instance.new("TextLabel")
	countLabel.Size = UDim2.new(1, 0, 0, 28)
	countLabel.Position = UDim2.new(0, 0, 0, 68)
	countLabel.BackgroundTransparency = 1
	countLabel.Text = info.Count .. "/" .. info.Total
	countLabel.TextColor3 = THEME.Gold
	countLabel.TextScaled = true
	countLabel.Font = Enum.Font.GothamBold
	countLabel.Parent = popup

	task.delay(3, function()
		if popup and popup.Parent then
			TweenService:Create(popup, TweenInfo.new(0.3), {
				BackgroundTransparency = 1,
			}):Play()
			task.wait(0.3)
			if popup and popup.Parent then
				popup:Destroy()
			end
		end
	end)
end

--------------------------------------------------------------
-- MILESTONE POPUP
--------------------------------------------------------------
local function showMilestonePopup(info)
	local popup = Instance.new("Frame")
	popup.Size = UDim2.new(0, 400, 0, 160)
	popup.Position = UDim2.new(0.5, -200, 0.5, -80)
	popup.BackgroundColor3 = Color3.fromRGB(30, 25, 15)
	popup.BackgroundTransparency = 0.05
	popup.Parent = screenGui
	createCorner(popup, 14)
	createStroke(popup, THEME.Gold, 3)

	popup.Size = UDim2.new(0, 0, 0, 0)
	popup.Position = UDim2.new(0.5, 0, 0.5, 0)
	TweenService:Create(popup, TweenInfo.new(0.4, Enum.EasingStyle.Back), {
		Size = UDim2.new(0, 400, 0, 160),
		Position = UDim2.new(0.5, -200, 0.5, -80),
	}):Play()

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 35)
	title.Position = UDim2.new(0, 0, 0, 15)
	title.BackgroundTransparency = 1
	title.Text = "MILESTONE UNLOCKED!"
	title.TextColor3 = THEME.Gold
	title.TextScaled = true
	title.Font = Enum.Font.GothamBold
	title.Parent = popup

	local rewardName = Instance.new("TextLabel")
	rewardName.Size = UDim2.new(1, 0, 0, 30)
	rewardName.Position = UDim2.new(0, 0, 0, 55)
	rewardName.BackgroundTransparency = 1
	rewardName.Text = info.Name
	rewardName.TextColor3 = THEME.Text
	rewardName.TextScaled = true
	rewardName.Font = Enum.Font.GothamBold
	rewardName.Parent = popup

	local rewardDesc = Instance.new("TextLabel")
	rewardDesc.Size = UDim2.new(1, 0, 0, 22)
	rewardDesc.Position = UDim2.new(0, 0, 0, 90)
	rewardDesc.BackgroundTransparency = 1
	rewardDesc.Text = info.Description
	rewardDesc.TextColor3 = THEME.AccentGreen
	rewardDesc.TextScaled = true
	rewardDesc.Font = Enum.Font.Gotham
	rewardDesc.Parent = popup

	local reqLabel = Instance.new("TextLabel")
	reqLabel.Size = UDim2.new(1, 0, 0, 18)
	reqLabel.Position = UDim2.new(0, 0, 0, 118)
	reqLabel.BackgroundTransparency = 1
	reqLabel.Text = info.LettucesRequired .. " Lettuces"
	reqLabel.TextColor3 = THEME.TextDim
	reqLabel.TextScaled = true
	reqLabel.Font = Enum.Font.Gotham
	reqLabel.Parent = popup

	task.delay(4, function()
		if popup and popup.Parent then
			TweenService:Create(popup, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.wait(0.3)
			if popup and popup.Parent then popup:Destroy() end
		end
	end)
end

--------------------------------------------------------------
-- AREA ENTER POPUP
--------------------------------------------------------------
local lastAreaPopup = ""
local function showAreaPopup(areaName)
	if areaName == lastAreaPopup then return end
	lastAreaPopup = areaName

	local areaColors = {
		["Spawn Island"] = Color3.fromRGB(80, 200, 120),
		["Mountain"] = Color3.fromRGB(180, 140, 80),
		["Dark Realm"] = Color3.fromRGB(150, 40, 200),
	}
	local color = areaColors[areaName] or THEME.Text

	local popup = Instance.new("TextLabel")
	popup.Size = UDim2.new(0, 400, 0, 60)
	popup.Position = UDim2.new(0.5, -200, 0.15, 0)
	popup.BackgroundTransparency = 1
	popup.Text = string.upper(areaName)
	popup.TextColor3 = color
	popup.TextScaled = true
	popup.Font = Enum.Font.GothamBold
	popup.TextStrokeTransparency = 0.5
	popup.TextTransparency = 1
	popup.Parent = screenGui

	TweenService:Create(popup, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
	task.delay(2, function()
		if popup and popup.Parent then
			TweenService:Create(popup, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			task.wait(0.6)
			if popup and popup.Parent then popup:Destroy() end
		end
	end)
end

--------------------------------------------------------------
-- PUZZLE SOLVED POPUP
--------------------------------------------------------------
local function showPuzzlePopup(message)
	local popup = Instance.new("TextLabel")
	popup.Size = UDim2.new(0, 350, 0, 50)
	popup.Position = UDim2.new(0.5, -175, 0.75, 0)
	popup.BackgroundColor3 = THEME.Panel
	popup.BackgroundTransparency = 0.1
	popup.Text = message
	popup.TextColor3 = THEME.AccentGreen
	popup.TextScaled = true
	popup.Font = Enum.Font.GothamBold
	popup.Parent = screenGui
	createCorner(popup, 8)
	createStroke(popup, THEME.AccentGreen, 2)

	task.delay(3, function()
		if popup and popup.Parent then
			TweenService:Create(popup, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.3)
			if popup and popup.Parent then popup:Destroy() end
		end
	end)
end

--------------------------------------------------------------
-- CODE DOOR INPUT UI
--------------------------------------------------------------
local codeDoorFrame = Instance.new("Frame")
codeDoorFrame.Name = "CodeDoorUI"
codeDoorFrame.Size = UDim2.new(0, 300, 0, 150)
codeDoorFrame.Position = UDim2.new(0.5, -150, 0.5, -75)
codeDoorFrame.BackgroundColor3 = THEME.Panel
codeDoorFrame.BackgroundTransparency = 0.05
codeDoorFrame.Visible = false
codeDoorFrame.Parent = screenGui
createCorner(codeDoorFrame, 12)
createStroke(codeDoorFrame, THEME.AccentRed, 2)

local codeTitle = Instance.new("TextLabel")
codeTitle.Size = UDim2.new(1, 0, 0, 30)
codeTitle.Position = UDim2.new(0, 0, 0, 10)
codeTitle.BackgroundTransparency = 1
codeTitle.Text = "Enter Code:"
codeTitle.TextColor3 = THEME.Text
codeTitle.TextScaled = true
codeTitle.Font = Enum.Font.GothamBold
codeTitle.Parent = codeDoorFrame

local codeInput = Instance.new("TextBox")
codeInput.Size = UDim2.new(0.7, 0, 0, 35)
codeInput.Position = UDim2.new(0.15, 0, 0, 48)
codeInput.BackgroundColor3 = THEME.PanelLight
codeInput.Text = ""
codeInput.PlaceholderText = "Enter code..."
codeInput.TextColor3 = THEME.Text
codeInput.PlaceholderColor3 = THEME.TextDim
codeInput.TextScaled = true
codeInput.Font = Enum.Font.Gotham
codeInput.ClearTextOnFocus = true
codeInput.Parent = codeDoorFrame
createCorner(codeInput, 6)

local codeSubmit = Instance.new("TextButton")
codeSubmit.Size = UDim2.new(0.4, 0, 0, 32)
codeSubmit.Position = UDim2.new(0.1, 0, 0, 95)
codeSubmit.BackgroundColor3 = THEME.AccentGreen
codeSubmit.Text = "Submit"
codeSubmit.TextColor3 = THEME.Text
codeSubmit.TextScaled = true
codeSubmit.Font = Enum.Font.GothamBold
codeSubmit.Parent = codeDoorFrame
createCorner(codeSubmit, 6)

local codeCancel = Instance.new("TextButton")
codeCancel.Size = UDim2.new(0.4, 0, 0, 32)
codeCancel.Position = UDim2.new(0.5, 0, 0, 95)
codeCancel.BackgroundColor3 = THEME.AccentRed
codeCancel.Text = "Cancel"
codeCancel.TextColor3 = THEME.Text
codeCancel.TextScaled = true
codeCancel.Font = Enum.Font.GothamBold
codeCancel.Parent = codeDoorFrame
createCorner(codeCancel, 6)

codeSubmit.MouseButton1Click:Connect(function()
	local code = codeInput.Text
	local ok, result = pcall(function()
		return codeDoorRemote:InvokeServer(code)
	end)
	if ok and result then
		codeDoorFrame.Visible = false
		showPuzzlePopup("Code correct! Door opened!")
	else
		codeInput.Text = ""
		codeInput.PlaceholderText = "Wrong code!"
		task.delay(1, function()
			codeInput.PlaceholderText = "Enter code..."
		end)
	end
end)

codeCancel.MouseButton1Click:Connect(function()
	codeDoorFrame.Visible = false
end)

local function setupCodeDoorClick()
	local mouse = player:GetMouse()
	mouse.Button1Down:Connect(function()
		local target = mouse.Target
		if target and target.Name == "CodeDoorWall" then
			codeDoorFrame.Visible = true
			codeInput.Text = ""
		end
	end)
end
setupCodeDoorClick()

--------------------------------------------------------------
-- REMOTE EVENT HANDLERS
--------------------------------------------------------------
lettuceFoundNotify.OnClientEvent:Connect(function(info)
	foundLettuces[tostring(info.Id)] = true
	lettuceCount = info.Count
	lettuceCountLabel.Text = lettuceCount .. "/" .. totalLettuces .. " Lettuces Found"

	showLettuceFoundPopup(info)

	if activePanel == "index" then
		refreshLettuceIndex()
	end
end)

milestoneNotify.OnClientEvent:Connect(function(info)
	showMilestonePopup(info)
end)

puzzleSolvedNotify.OnClientEvent:Connect(function(message)
	showPuzzlePopup(message)
end)

toggleSwitchRemote.OnClientEvent:Connect(function(switchId)
	showPuzzlePopup("Switch " .. switchId .. " activated!")
end)

stepColorPadRemote.OnClientEvent:Connect(function(colorName)
	-- Handled by puzzle solved notify
end)

collectKeyRemote.OnClientEvent:Connect(function(keyId)
	-- Handled by puzzle solved notify
end)

simonSaysRemote.OnClientEvent:Connect(function(colorName)
	-- Server handles simon logic, client just gets puzzle solved notifications
end)

timedRunRemote.OnClientEvent:Connect(function(action)
	-- Server handles timing, client gets puzzle solved notifications
end)

buttonHuntRemote.OnClientEvent:Connect(function(buttonId)
	-- Server handles button counting, client gets puzzle solved notifications
end)

--------------------------------------------------------------
-- AREA DETECTION
--------------------------------------------------------------
local function detectArea()
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local x = hrp.Position.X
	if x < 250 then
		currentArea = "Spawn Island"
	elseif x < 750 then
		currentArea = "Mountain"
	else
		currentArea = "Dark Realm"
	end

	areaLabel.Text = currentArea
	showAreaPopup(currentArea)
end

--------------------------------------------------------------
-- INITIAL DATA LOAD
--------------------------------------------------------------
local function loadInitialData()
	local ok, data = pcall(function()
		return getLettuceDataRemote:InvokeServer()
	end)
	if ok and data then
		foundLettuces = data.FoundLettuces or {}
		local count = 0
		for _ in pairs(foundLettuces) do count = count + 1 end
		lettuceCount = count
		lettuceCountLabel.Text = lettuceCount .. "/" .. totalLettuces .. " Lettuces Found"
	end
end

task.spawn(loadInitialData)

--------------------------------------------------------------
-- POLLING / UPDATE LOOP
--------------------------------------------------------------
local areaCheckTime = 0
RunService.Heartbeat:Connect(function(dt)
	areaCheckTime = areaCheckTime + dt
	if areaCheckTime >= 1 then
		areaCheckTime = 0
		detectArea()
	end
end)

--------------------------------------------------------------
-- RAINBOW NAME EFFECT (for Lettuce Master)
--------------------------------------------------------------
local function startRainbowEffect()
	task.spawn(function()
		local hue = 0
		while true do
			hue = (hue + 0.01) % 1
			local char = player.Character
			if char then
				local head = char:FindFirstChild("Head")
				if head then
					local bb = head:FindFirstChild("LettuceMasterBB")
					if bb then
						local lbl = bb:FindFirstChild("Title")
						if lbl then
							lbl.TextColor3 = Color3.fromHSV(hue, 1, 1)
						end
					end
				end
			end
			task.wait(0.05)
		end
	end)
end

-- Start rainbow if already lettuce master (55 lettuces)
task.spawn(function()
	task.wait(2)
	if lettuceCount >= 55 then
		startRainbowEffect()
	end
end)

-- Also start on milestone
milestoneNotify.OnClientEvent:Connect(function(info)
	if info.LettucesRequired == 55 then
		startRainbowEffect()
	end
end)

print("[FindTheLettuces] Client ready!")
