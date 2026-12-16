-- BugForestClient.client.lua
-- Client for the Bug Morphing Forest Game

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris            = game:GetService("Debris")

local Cfg        = require(ReplicatedStorage:WaitForChild("BugForestConfig"))
local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer.PlayerGui

local Remotes = ReplicatedStorage:WaitForChild("BugForestRemotes")
local RE_UpdateHUD     = Remotes:WaitForChild("UpdateHUD")
local RE_UnlockMorph   = Remotes:WaitForChild("UnlockMorph")
local RE_ApplyMorph    = Remotes:WaitForChild("ApplyMorph")
local RE_UseAbility    = Remotes:WaitForChild("UseAbility")
local RE_AbilityFX     = Remotes:WaitForChild("AbilityFX")
local RE_DmgIndicator  = Remotes:WaitForChild("DmgIndicator")
local RE_Notify        = Remotes:WaitForChild("Notify")
local RE_MinigameWarn  = Remotes:WaitForChild("MinigameWarn")
local RE_MinigameStart = Remotes:WaitForChild("MinigameStart")
local RE_MinigameEnd   = Remotes:WaitForChild("MinigameEnd")
local RE_WebShot       = Remotes:WaitForChild("WebShot")
local RE_GrappleHook   = Remotes:WaitForChild("GrappleHook")
local RE_KillFeed      = Remotes:WaitForChild("KillFeed")
local RE_ScreenShake   = Remotes:WaitForChild("ScreenShake")
local RE_BossHPBar     = Remotes:WaitForChild("BossHPBar")
local RE_MorphAura     = Remotes:WaitForChild("MorphAura")

local RF_GetData = Remotes:WaitForChild("GetData")
local RF_GetShop = Remotes:WaitForChild("GetShop")
local RF_BuyMorph = Remotes:WaitForChild("BuyMorph")

-- ============================================================
-- STATE
-- ============================================================

local CurrentMorph  = "Ladybug"
local PlayerData    = {}
local Cooldowns     = {}   -- [abilityName] = lastUsedTick
local ShopOpen      = false
local InMinigame    = false
local MgTimeLeft    = 0

-- ============================================================
-- GUI ROOT
-- ============================================================

local Gui = Instance.new("ScreenGui")
Gui.Name            = "BugForestUI"
Gui.ResetOnSpawn    = false
Gui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
Gui.Parent          = PlayerGui

-- ============================================================
-- HELPER: rounded frame
-- ============================================================

local function rounded(parent, sz, pos, col, trans, radius)
	local f = Instance.new("Frame")
	f.Size                 = sz
	f.Position             = pos
	f.BackgroundColor3     = col or Color3.fromRGB(20,20,20)
	f.BackgroundTransparency = trans or 0
	f.BorderSizePixel      = 0
	f.Parent               = parent
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius or 8); c.Parent = f
	return f
end

local function label(parent, sz, pos, text, col, font, align)
	local l = Instance.new("TextLabel")
	l.Size                 = sz
	l.Position             = pos or UDim2.new(0,0,0,0)
	l.BackgroundTransparency = 1
	l.Text                 = text or ""
	l.TextColor3           = col or Color3.fromRGB(255,255,255)
	l.Font                 = font or Enum.Font.Gotham
	l.TextScaled           = true
	l.TextXAlignment       = align or Enum.TextXAlignment.Center
	l.Parent               = parent
	return l
end

local function button(parent, sz, pos, text, bgCol, textCol)
	local b = Instance.new("TextButton")
	b.Size             = sz
	b.Position         = pos
	b.BackgroundColor3 = bgCol or Color3.fromRGB(60,120,200)
	b.Text             = text or ""
	b.TextColor3       = textCol or Color3.fromRGB(255,255,255)
	b.Font             = Enum.Font.GothamBold
	b.TextScaled       = true
	b.BorderSizePixel  = 0
	b.Parent           = parent
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,8); c.Parent = b
	return b
end

-- ============================================================
-- TOP BAR
-- ============================================================

local TopBar = rounded(Gui, UDim2.new(1,0,0,60), UDim2.new(0,0,0,0), Color3.fromRGB(8,14,8), 0.28, 0)

-- Morph indicator (left)
local MorphBox  = rounded(TopBar, UDim2.new(0,210,0,50), UDim2.new(0,8,0,5), Color3.fromRGB(18,24,18), 0.22, 10)
local MorphName = label(MorphBox, UDim2.new(1,-10,0.5,0), UDim2.new(0,8,0,0), "LADYBUG", Color3.fromRGB(255,100,100), Enum.Font.GothamBold, Enum.TextXAlignment.Left)
local MorphStat = label(MorphBox, UDim2.new(1,-10,0.45,0), UDim2.new(0,8,0.53,0), "HP:100 | DMG:5 | SPD:16", Color3.fromRGB(188,188,188), Enum.Font.Gotham, Enum.TextXAlignment.Left)

-- Kill counter (centre)
local KillBox  = rounded(TopBar, UDim2.new(0,340,0,50), UDim2.new(0.5,-170,0,5), Color3.fromRGB(14,20,14), 0.22, 10)
local KillText = label(KillBox, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "Beetles: 0 | Spiders: 0 | Total: 0", Color3.fromRGB(220,178,78), Enum.Font.GothamBold)

-- Minigame wins (right of centre)
local WinBox  = rounded(TopBar, UDim2.new(0,145,0,50), UDim2.new(0.5,176,0,5), Color3.fromRGB(14,20,14), 0.22, 10)
local WinText = label(WinBox, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "Wins: 0", Color3.fromRGB(255,215,0), Enum.Font.GothamBold)

-- Shop button (right)
local ShopBtn = button(TopBar, UDim2.new(0,128,0,46), UDim2.new(1,-136,0,7), "MORPH SHOP", Color3.fromRGB(72,135,72))

-- ============================================================
-- HEALTH BAR
-- ============================================================

local HPFrame = rounded(Gui, UDim2.new(0,310,0,32), UDim2.new(0,10,1,-165), Color3.fromRGB(28,28,28), 0, 7)
local HPFill  = rounded(HPFrame, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), Color3.fromRGB(58,205,58), 0, 7)
HPFill.Name   = "Fill"
local HPText  = label(HPFrame, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "100 / 100", Color3.fromRGB(255,255,255), Enum.Font.GothamBold)

-- ============================================================
-- ABILITY BAR (bottom centre)
-- ============================================================

local AbilityBar = Instance.new("Frame")
AbilityBar.Size                 = UDim2.new(0,720,0,72)
AbilityBar.Position             = UDim2.new(0.5,-360,1,-90)
AbilityBar.BackgroundTransparency = 1
AbilityBar.Parent               = Gui

local AbilitySlots = {}

local function makeAbilitySlot(idx)
	local xPos = (idx-1)*74
	local slot  = rounded(AbilityBar, UDim2.new(0,68,0,68), UDim2.new(0,xPos,0,0), Color3.fromRGB(18,18,22), 0.2, 9)
	slot.Name   = "Slot"..idx

	local icon  = label(slot, UDim2.new(1,0,0.58,0), UDim2.new(0,0,0,0), "?", Color3.fromRGB(255,200,98), Enum.Font.GothamBold)
	local name  = label(slot, UDim2.new(1,0,0.32,0), UDim2.new(0,0,0.62,0), "",  Color3.fromRGB(190,190,190), Enum.Font.Gotham)
	local keyLbl = rounded(slot, UDim2.new(0.36,0,0.28,0), UDim2.new(0,2,0,2), Color3.fromRGB(45,45,78), 0, 4)
	local keyT  = label(keyLbl, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), tostring(idx), Color3.fromRGB(255,255,255), Enum.Font.GothamBold)

	local cdOver = rounded(slot, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), Color3.fromRGB(0,0,0), 0.45, 9)
	cdOver.Visible = false; cdOver.ZIndex = 4
	local cdText = label(cdOver, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "0", Color3.fromRGB(255,255,255), Enum.Font.GothamBold)
	cdText.ZIndex = 5

	slot.Visible = idx == 1
	table.insert(AbilitySlots, {frame=slot, icon=icon, name=name, keyText=keyT, cdOver=cdOver, cdText=cdText})
end

for i = 1, 10 do makeAbilitySlot(i) end

-- ============================================================
-- NOTIFICATION BANNER
-- ============================================================

local NotifFrame = rounded(Gui, UDim2.new(0,440,0,82), UDim2.new(0.5,-220,0,68), Color3.fromRGB(14,24,14), 0.1, 12)
NotifFrame.Name    = "NotifFrame"
NotifFrame.Visible = false

local NotifText = label(NotifFrame, UDim2.new(1,-18,1,0), UDim2.new(0,9,0,0), "", Color3.fromRGB(255,255,255), Enum.Font.GothamBold)
NotifText.TextWrapped = true

-- ============================================================
-- MORPH SHOP
-- ============================================================

local ShopFrame = rounded(Gui, UDim2.new(0,720,0,520), UDim2.new(0.5,-360,0.5,-260), Color3.fromRGB(10,16,10), 0.04, 14)
ShopFrame.Visible = false

label(ShopFrame, UDim2.new(0.75,0,0,48), UDim2.new(0,14,0,4), "MORPH SHOP", Color3.fromRGB(92,255,115), Enum.Font.GothamBold)

local CloseBtn = button(ShopFrame, UDim2.new(0,42,0,42), UDim2.new(1,-48,0,5), "X", Color3.fromRGB(175,45,45))

local ShopScroll = Instance.new("ScrollingFrame")
ShopScroll.Size                 = UDim2.new(1,-16,1,-58)
ShopScroll.Position             = UDim2.new(0,8,0,52)
ShopScroll.BackgroundTransparency = 1
ShopScroll.BorderSizePixel      = 0
ShopScroll.ScrollBarThickness   = 5
ShopScroll.ScrollBarImageColor3 = Color3.fromRGB(78,158,78)
ShopScroll.CanvasSize           = UDim2.new(0,0,0,0)
ShopScroll.Parent               = ShopFrame

local ShopGrid = Instance.new("UIGridLayout")
ShopGrid.CellSize    = UDim2.new(0,328,0,195)
ShopGrid.CellPadding = UDim2.new(0,8,0,8)
ShopGrid.Parent      = ShopScroll

-- ============================================================
-- MINIGAME OVERLAY
-- ============================================================

local MgOverlay = Instance.new("Frame")
MgOverlay.Size                 = UDim2.new(1,0,1,0)
MgOverlay.BackgroundTransparency = 1
MgOverlay.Visible              = false
MgOverlay.Parent               = Gui

local MgBanner = rounded(MgOverlay, UDim2.new(0.82,0,0,82), UDim2.new(0.09,0,0.04,0), Color3.fromRGB(8,8,12), 0.3, 12)
label(MgBanner, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "MINIGAME: LADYBUG OBBY RACE!", Color3.fromRGB(95,195,255), Enum.Font.GothamBold)

local MgTimer = label(MgOverlay, UDim2.new(0,200,0,60), UDim2.new(0.5,-100,0,92), "2:00", Color3.fromRGB(255,198,48), Enum.Font.GothamBold)
label(MgOverlay, UDim2.new(0.58,0,0,48), UDim2.new(0.21,0,0.2,0), "Race to the GOLDEN platform! Winner gets a new ability!", Color3.fromRGB(195,255,195), Enum.Font.Gotham)

-- ============================================================
-- KILL FEED  (right edge, scrolls up)
-- ============================================================

local KillFeedFrame = Instance.new("Frame")
KillFeedFrame.Size                 = UDim2.new(0, 285, 0, 310)
KillFeedFrame.Position             = UDim2.new(1, -295, 0, 68)
KillFeedFrame.BackgroundTransparency = 1
KillFeedFrame.ClipsDescendants     = true
KillFeedFrame.Parent               = Gui

local KillFeedLayout = Instance.new("UIListLayout")
KillFeedLayout.SortOrder           = Enum.SortOrder.LayoutOrder
KillFeedLayout.VerticalAlignment   = Enum.VerticalAlignment.Bottom
KillFeedLayout.Padding             = UDim.new(0, 4)
KillFeedLayout.Parent              = KillFeedFrame

local killFeedEntries = {}

local function addKillFeedEntry(killerName, victimName, isBoss)
	local col = isBoss and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(220, 220, 220)
	local bgCol = isBoss and Color3.fromRGB(55, 38, 8) or Color3.fromRGB(12, 20, 12)

	local row = rounded(KillFeedFrame, UDim2.new(1, 0, 0, 30), UDim2.new(0,0,0,0), bgCol, 0.18, 7)
	row.LayoutOrder = #killFeedEntries + 1
	row.BackgroundTransparency = 0.18

	local txt = label(row, UDim2.new(1,-8,1,0), UDim2.new(0,4,0,0),
		(isBoss and "★ " or "") .. killerName .. " killed " .. victimName,
		col, Enum.Font.Gotham, Enum.TextXAlignment.Left)
	txt.TextWrapped = false

	table.insert(killFeedEntries, row)

	-- Fade in
	row.BackgroundTransparency = 1
	txt.TextTransparency = 1
	TweenService:Create(row, TweenInfo.new(0.22), {BackgroundTransparency = 0.18}):Play()
	TweenService:Create(txt, TweenInfo.new(0.22), {TextTransparency = 0}):Play()

	-- Remove oldest if over 8
	if #killFeedEntries > 8 then
		local old = table.remove(killFeedEntries, 1)
		TweenService:Create(old, TweenInfo.new(0.35), {BackgroundTransparency=1}):Play()
		task.delay(0.4, function() if old and old.Parent then old:Destroy() end end)
	end

	-- Auto-expire after 7 seconds
	task.delay(7, function()
		if row and row.Parent then
			TweenService:Create(row, TweenInfo.new(0.5), {BackgroundTransparency=1}):Play()
			task.wait(0.55)
			if row and row.Parent then
				row:Destroy()
				for i, v in ipairs(killFeedEntries) do
					if v == row then table.remove(killFeedEntries, i); break end
				end
			end
		end
	end)
end

-- ============================================================
-- BOSS HP BAR  (top centre, below topbar)
-- ============================================================

local BossHPContainer = rounded(Gui, UDim2.new(0, 480, 0, 52), UDim2.new(0.5,-240, 0, 68), Color3.fromRGB(12,6,6), 0.12, 10)
BossHPContainer.Visible = false
BossHPContainer.Name    = "BossHPContainer"

local BossNameLabel = label(BossHPContainer, UDim2.new(1,0,0,22), UDim2.new(0,0,0,0),
	"BOSS", Color3.fromRGB(255,80,80), Enum.Font.GothamBold)

local BossHPTrack = rounded(BossHPContainer, UDim2.new(1,-16,0,18), UDim2.new(0,8,0,26), Color3.fromRGB(35,10,10), 0, 5)
local BossHPFill  = rounded(BossHPTrack, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), Color3.fromRGB(205,38,38), 0, 5)
BossHPFill.Name   = "BossFill"
local BossHPText  = label(BossHPTrack, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0), "", Color3.fromRGB(255,255,255), Enum.Font.GothamBold)

local bossHPHideTimer = nil

-- ============================================================
-- LOW HP VIGNETTE
-- ============================================================

local Vignette = Instance.new("Frame")
Vignette.Size                 = UDim2.new(1, 0, 1, 0)
Vignette.BackgroundColor3     = Color3.fromRGB(180, 0, 0)
Vignette.BackgroundTransparency = 1
Vignette.BorderSizePixel      = 0
Vignette.ZIndex               = 2
Vignette.Parent               = Gui

local VigGrad = Instance.new("UIGradient")
VigGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255,0,0)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255,0,0)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(0,0,0)),
})
VigGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.32, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
VigGrad.Rotation = 0
VigGrad.Parent   = Vignette

-- ============================================================
-- MORPH AURA PARTICLE SYSTEM
-- ============================================================

local activeAuraConn = nil

local function startMorphAura(mainCol, altCol)
	if activeAuraConn then activeAuraConn:Disconnect(); activeAuraConn = nil end
	local lastSpawn = 0
	activeAuraConn = RunService.Heartbeat:Connect(function()
		local now = tick()
		if now - lastSpawn < 0.12 then return end
		lastSpawn = now
		local char = LocalPlayer.Character
		if not char then return end
		local rp = char:FindFirstChild("HumanoidRootPart")
		if not rp then return end
		local col = (math.random() > 0.5) and mainCol or altCol
		local p = Instance.new("Part")
		p.Size       = Vector3.new(0.22, 0.22, 0.22)
		p.Shape      = Enum.PartType.Ball
		p.Position   = rp.Position + Vector3.new(
			math.random(-28,28)/10, math.random(-10,28)/10, math.random(-28,28)/10)
		p.Anchored   = true
		p.CanCollide = false
		p.Material   = Enum.Material.Neon
		p.Color      = col
		p.CastShadow = false
		p.Parent     = workspace
		TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0,0,0), Transparency = 1,
			Position = p.Position + Vector3.new(0, 3.5, 0)
		}):Play()
		Debris:AddItem(p, 1.0)
	end)
end

-- ============================================================
-- PARTICLE EFFECTS
-- ============================================================

local function burst(position, color, count, speed)
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Size     = Vector3.new(0.28, 0.28, 0.28)
		p.Shape    = Enum.PartType.Ball
		p.Position = position + Vector3.new(math.random(-2,2), math.random(0,2), math.random(-2,2))
		p.Material = Enum.Material.Neon
		p.Color    = color
		p.CanCollide = false
		p.Parent   = workspace
		p.AssemblyLinearVelocity = Vector3.new(
			math.random(-speed, speed),
			math.random(speed/2, speed*2),
			math.random(-speed, speed)
		)
		TweenService:Create(p, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0,0,0), Transparency = 1
		}):Play()
		Debris:AddItem(p, 1.1)
	end
end

local function ringExpand(position, color, radius)
	local ring = Instance.new("Part")
	ring.Shape         = Enum.PartType.Cylinder
	ring.Size          = Vector3.new(0.4, 2, 2)
	ring.CFrame        = CFrame.new(position + Vector3.new(0,0.5,0)) * CFrame.Angles(0,0,math.pi/2)
	ring.Anchored      = true
	ring.CanCollide    = false
	ring.Material      = Enum.Material.Neon
	ring.Color         = color
	ring.Transparency  = 0.28
	ring.Parent        = workspace
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, radius*2, radius*2), Transparency = 1
	}):Play()
	Debris:AddItem(ring, 0.7)
end

local function floatingNumber(position, amount, isHurt)
	local anchor = Instance.new("Part")
	anchor.Size        = Vector3.new(0.1,0.1,0.1)
	anchor.Position    = position + Vector3.new(math.random(-18,18)/10, 4, 0)
	anchor.Anchored    = true; anchor.Transparency = 1; anchor.CanCollide = false
	anchor.Parent      = workspace

	local bb = Instance.new("BillboardGui")
	bb.Size        = UDim2.new(0,90,0,44)
	bb.AlwaysOnTop = true
	bb.Parent      = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size                 = UDim2.new(1,0,1,0)
	lbl.BackgroundTransparency = 1
	lbl.Text                 = (isHurt and "-" or "+") .. math.floor(amount)
	lbl.TextColor3           = isHurt and Color3.fromRGB(255,75,75) or Color3.fromRGB(255,198,48)
	lbl.Font                 = Enum.Font.GothamBold
	lbl.TextScaled           = true
	lbl.TextStrokeTransparency = 0
	lbl.Parent               = bb

	TweenService:Create(lbl, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 1}):Play()
	Debris:AddItem(anchor, 1.3)
end

-- ============================================================
-- ABILITY EFFECT LOOKUP
-- ============================================================

local FXTable = {
	HornCharge    = {color=Color3.fromRGB(188,118,28),  count=22, speed=32, aoe=false},
	VenomBite     = {color=Color3.fromRGB(72,218,38),   count=18, speed=14, aoe=false},
	WebTrap       = {color=Color3.fromRGB(215,215,195), count=26, speed=10, aoe=false},
	SwarmCall     = {color=Color3.fromRGB(255,218,48),  count=32, speed=18, aoe=true,  aoeR=26},
	PollenStorm   = {color=Color3.fromRGB(188,255,88),  count=44, speed=11, aoe=true,  aoeR=22},
	VenomSting    = {color=Color3.fromRGB(195,45,195),  count=28, speed=22, aoe=false},
	WebShot       = {color=Color3.fromRGB(188,188,225), count=22, speed=24, aoe=false},
	EnemyDeath    = {color=Color3.fromRGB(255,98,48),   count=35, speed=22, aoe=true,  aoeR=8},
	GroundSlam    = {color=Color3.fromRGB(148,98,48),   count=55, speed=28, aoe=true,  aoeR=20},
	TongueSlap    = {color=Color3.fromRGB(255,198,0),   count=45, speed=32, aoe=true,  aoeR=24},
	ToxicLeap     = {color=Color3.fromRGB(80,220,0),    count=40, speed=30, aoe=true,  aoeR=18},
	WebCocoon     = {color=Color3.fromRGB(210,210,188), count=30, speed=12, aoe=true,  aoeR=14},
	ShellShield   = {color=Color3.fromRGB(255,148,148), count=22, speed=10, aoe=false},
	Earthquake    = {color=Color3.fromRGB(148,98,48),   count=38, speed=22, aoe=true,  aoeR=18},
	SprintBurst   = {color=Color3.fromRGB(98,198,255),  count=16, speed=26, aoe=false},
	RegenAura     = {color=Color3.fromRGB(98,255,148),  count=18, speed=9,  aoe=false},
	GrapplingHook = {color=Color3.fromRGB(138,88,205),  count=12, speed=20, aoe=false},
}

RE_AbilityFX.OnClientEvent:Connect(function(effectName, position, scale)
	local fx = FXTable[effectName]
	if not fx then return end
	burst(position, fx.color, fx.count, fx.speed)
	if fx.aoe then ringExpand(position, fx.color, (fx.aoeR or 12) * (scale or 1)) end

	-- Glow flash for certain effects
	if effectName == "ShellShield" then
		local char = LocalPlayer.Character
		if char then
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") then
					local orig = p.Color
					TweenService:Create(p, TweenInfo.new(0.25), {Color = Color3.fromRGB(255,80,80)}):Play()
					task.delay(0.25, function()
						TweenService:Create(p, TweenInfo.new(0.25), {Color = orig}):Play()
					end)
				end
			end
		end
	end
end)

-- ============================================================
-- HUD UPDATE
-- ============================================================

local function updateHUD(pd)
	if not pd then return end
	PlayerData = pd
	CurrentMorph = pd.CurrentMorph or "Ladybug"

	local mc = Cfg.Morphs[CurrentMorph]
	if mc then
		MorphName.Text      = mc.DisplayName:upper()
		MorphName.TextColor3 = mc.Color
		MorphStat.Text      = string.format("HP:%d | DMG:%d | SPD:%d", mc.HP, mc.Damage, mc.Speed)
	end

	KillText.Text = string.format("Beetles: %d | Spiders: %d | Total: %d",
		pd.TotalBeetleKills or 0, pd.TotalSpiderKills or 0, pd.TotalKills or 0)
	WinText.Text  = "Wins: " .. (pd.MinigameWins or 0)

	-- Build ability list for slots
	local abilities = {}
	if mc and mc.Ability then
		table.insert(abilities, {name=mc.Ability.Name, key="Q", cd=mc.Ability.Cooldown, effect=mc.Ability.Effect})
	end
	if mc and mc.Ability2 then
		table.insert(abilities, {name=mc.Ability2.Name, key="E", cd=mc.Ability2.Cooldown, effect=mc.Ability2.Effect})
	end
	if pd.MorphAbilities and pd.MorphAbilities[CurrentMorph] then
		for n, abName in ipairs(pd.MorphAbilities[CurrentMorph]) do
			for _, ab in ipairs(Cfg.BonusAbilities) do
				if ab.Name == abName then
					table.insert(abilities, {name=ab.Name, key=tostring(n), cd=ab.Cooldown, effect=ab.Effect})
					break
				end
			end
		end
	end

	for i, slot in ipairs(AbilitySlots) do
		if i <= #abilities then
			local ab = abilities[i]
			slot.frame.Visible  = true
			slot.icon.Text      = ab.key
			slot.name.Text      = ab.name:sub(1,9)
			slot.keyText.Text   = ab.key
			SlotAbilityData[i]  = {name=ab.name, cooldown=ab.cd, effect=ab.effect}
		else
			slot.frame.Visible  = false
			SlotAbilityData[i]  = nil
		end
	end
end

-- ============================================================
-- COOLDOWN DISPLAY
-- ============================================================

local function startCooldown(slotIdx, duration)
	local slot = AbilitySlots[slotIdx]
	if not slot then return end
	task.spawn(function()
		local s = tick()
		while tick()-s < duration do
			local rem = duration-(tick()-s)
			slot.cdOver.Visible = true
			slot.cdText.Text    = string.format("%.0f", rem)
			slot.cdOver.Size    = UDim2.new(1,0, rem/duration, 0)
			slot.cdOver.Position = UDim2.new(0,0, 1-rem/duration, 0)
			task.wait(0.05)
		end
		slot.cdOver.Visible = false
	end)
end

-- ============================================================
-- COMBAT - TARGETING + ATTACK
-- ============================================================

local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Find the nearest enemy NPC within range (used by mobile + as fallback)
local function getNearestEnemy(maxDist)
	local char = LocalPlayer.Character
	local rp   = char and char:FindFirstChild("HumanoidRootPart")
	if not rp then return nil, nil end
	local best, bestDist, bestPos = nil, maxDist or 60, nil
	local npcFolder = workspace:FindFirstChild("BugNPCs")
	if not npcFolder then return nil, nil end
	for _, model in ipairs(npcFolder:GetChildren()) do
		local mrp = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		local hum = model:FindFirstChildOfClass("Humanoid")
		if mrp and hum and hum.Health > 0 then
			local d = (mrp.Position - rp.Position).Magnitude
			if d < bestDist then bestDist = d; best = model; bestPos = mrp.Position end
		end
	end
	return best, bestPos
end

local function getMouseRayHit(maxDist)
	local cam   = workspace.CurrentCamera
	local mouse = LocalPlayer:GetMouse()
	local unit  = cam:ScreenPointToRay(mouse.X, mouse.Y)
	local char  = LocalPlayer.Character
	RayParams.FilterDescendantsInstances = char and {char} or {}
	local result = workspace:Raycast(unit.Origin, unit.Direction*(maxDist or 65), RayParams)
	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		return result.Instance, result.Position, model
	end
	return nil, nil, nil
end

-- Returns best (targetModel, hitPos) — mouse raycast first, nearest enemy fallback
local function getTarget(maxDist)
	local _, hitPos, model = getMouseRayHit(maxDist or 65)
	if model and model:FindFirstChildOfClass("Humanoid") then
		return model, hitPos
	end
	-- Fallback: nearest enemy (mobile / missed click)
	local nearModel, nearPos = getNearestEnemy(maxDist or 65)
	return nearModel, nearPos
end

local lastBasicAttack = 0

local function tryUseAbility(abilityName, slotIdx, cooldown, effectKey)
	local now = tick()
	if Cooldowns[abilityName] and now - Cooldowns[abilityName] < cooldown then return false end
	Cooldowns[abilityName] = now
	startCooldown(slotIdx, cooldown)

	local char = LocalPlayer.Character
	if not char then return true end
	local rp = char:FindFirstChild("HumanoidRootPart")

	-- Grappling Hook — shoot toward camera look direction
	if effectKey == "GrapplingHook" then
		local cam   = workspace.CurrentCamera
		local lookV = cam.CFrame.LookVector
		RayParams.FilterDescendantsInstances = rp and {rp.Parent} or {}
		local result = workspace:Raycast(rp.Position, lookV * 80, RayParams)
		local dest   = result and result.Position or (rp.Position + lookV * 60)
		RE_GrappleHook:FireServer(dest)
		local len  = (dest - rp.Position).Magnitude
		local beam = Instance.new("Part")
		beam.Size      = Vector3.new(0.18, 0.18, len)
		beam.CFrame    = CFrame.new((rp.Position + dest)/2, dest)
		beam.Anchored  = true; beam.CanCollide = false
		beam.Material  = Enum.Material.Neon; beam.Color = Color3.fromRGB(138,88,205)
		beam.Transparency = 0.18; beam.Parent = workspace
		TweenService:Create(beam, TweenInfo.new(0.32), {Transparency=1}):Play()
		Debris:AddItem(beam, 0.4)
		return true
	end

	-- Web Shot — needs a target
	if effectKey == "WebShot" then
		local targetModel, hitPos = getTarget(65)
		if targetModel then
			RE_WebShot:FireServer(targetModel)
			burst(hitPos or rp.Position, Color3.fromRGB(215,215,195), 20, 14)
		else
			-- No target — show "no target" flash
			local mc2 = Cfg.Morphs[CurrentMorph]
			if rp then burst(rp.Position + Vector3.new(0,2,0), Color3.fromRGB(200,200,200), 8, 10) end
		end
		return true
	end

	-- All other abilities: get best target + position
	local targetModel, hitPos = getTarget(65)
	local usePos = hitPos or (rp and rp.Position) or Vector3.new()
	RE_UseAbility:FireServer(abilityName, usePos, targetModel)

	local mc = Cfg.Morphs[CurrentMorph]
	local fxCol = mc and mc.Ability and mc.Ability.Color or Color3.fromRGB(255,255,255)
	if rp then burst(rp.Position + Vector3.new(0,2,0), fxCol, 16, 20) end
	return true
end

local function doBasicAttack()
	local now = tick()
	if now - lastBasicAttack < 0.45 then return end
	lastBasicAttack = now
	local targetModel, hitPos = getTarget(60)
	if targetModel then
		RE_UseAbility:FireServer("BasicAttack", hitPos, targetModel)
		local mc = Cfg.Morphs[CurrentMorph]
		burst(hitPos, mc and mc.Color or Color3.fromRGB(255,255,255), 8, 14)
	end
end

-- ============================================================
-- MOBILE ATTACK + ABILITY BUTTONS
-- ============================================================

-- Big ATTACK button (bottom left, always visible)
local AttackBtn = Instance.new("TextButton")
AttackBtn.Size              = UDim2.new(0, 110, 0, 110)
AttackBtn.Position          = UDim2.new(0, 18, 1, -138)
AttackBtn.BackgroundColor3  = Color3.fromRGB(185, 42, 42)
AttackBtn.Text              = "⚔\nATTACK"
AttackBtn.TextColor3        = Color3.fromRGB(255, 255, 255)
AttackBtn.Font              = Enum.Font.GothamBold
AttackBtn.TextScaled        = true
AttackBtn.BorderSizePixel   = 0
AttackBtn.ZIndex            = 6
AttackBtn.Parent            = Gui
local _ac = Instance.new("UICorner"); _ac.CornerRadius = UDim.new(0.5,0); _ac.Parent = AttackBtn
AttackBtn.MouseButton1Click:Connect(doBasicAttack)

-- Wire each ability slot frame to fire on tap
local SlotAbilityData = {}   -- [slotIdx] = {name, cooldown, effect}

local function wireSlotButton(idx)
	local slot = AbilitySlots[idx]
	if not slot then return end
	-- Add an invisible TextButton on top so mobile can tap it
	local tapBtn = Instance.new("TextButton")
	tapBtn.Size                 = UDim2.new(1,0,1,0)
	tapBtn.BackgroundTransparency = 1
	tapBtn.Text                 = ""
	tapBtn.ZIndex               = 6
	tapBtn.Parent               = slot.frame
	tapBtn.MouseButton1Click:Connect(function()
		local data = SlotAbilityData[idx]
		if data then tryUseAbility(data.name, idx, data.cooldown, data.effect) end
	end)
end

for i = 1, 10 do wireSlotButton(i) end

-- ============================================================
-- KEYBOARD INPUT
-- ============================================================

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		doBasicAttack(); return
	end

	local mc = Cfg.Morphs[CurrentMorph]
	if not mc then return end

	if input.KeyCode == Enum.KeyCode.Q and mc.Ability then
		tryUseAbility(mc.Ability.Name, 1, mc.Ability.Cooldown, mc.Ability.Effect)
	end
	if input.KeyCode == Enum.KeyCode.E and mc.Ability2 then
		tryUseAbility(mc.Ability2.Name, 2, mc.Ability2.Cooldown, mc.Ability2.Effect)
	end

	local numKeys = {
		Enum.KeyCode.One, Enum.KeyCode.Two,   Enum.KeyCode.Three,
		Enum.KeyCode.Four,Enum.KeyCode.Five,  Enum.KeyCode.Six,
		Enum.KeyCode.Seven,Enum.KeyCode.Eight,Enum.KeyCode.Nine,
		Enum.KeyCode.Zero,
	}
	for i, kc in ipairs(numKeys) do
		if input.KeyCode == kc then
			local bonus = PlayerData.MorphAbilities and PlayerData.MorphAbilities[CurrentMorph]
			if bonus and bonus[i] then
				for _, ab in ipairs(Cfg.BonusAbilities) do
					if ab.Name == bonus[i] then
						tryUseAbility(ab.Name, i+2, ab.Cooldown, ab.Effect); break
					end
				end
			end
		end
	end
end)

-- ============================================================
-- SHOP
-- ============================================================

local function refreshShop()
	for _, c in ipairs(ShopScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end

	local shopData = RF_GetShop:InvokeServer()
	for _, morph in ipairs(shopData) do
		local card = rounded(ShopScroll, UDim2.new(0,328,0,195), UDim2.new(0,0,0,0),
			morph.isUnlocked and Color3.fromRGB(22,38,22) or Color3.fromRGB(18,18,24), 0, 11)

		-- Colour stripe
		local stripe = Instance.new("Frame")
		stripe.Size             = UDim2.new(0,7,1,0)
		stripe.BackgroundColor3 = morph.color
		stripe.BorderSizePixel  = 0
		stripe.Parent           = card
		local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0,4); sc.Parent = stripe

		-- Name
		local nl = label(card, UDim2.new(0.62,0,0,36), UDim2.new(0,16,0,5),
			morph.displayName,
			morph.isUnlocked and Color3.fromRGB(95,255,118) or Color3.fromRGB(175,175,175),
			Enum.Font.GothamBold, Enum.TextXAlignment.Left)

		-- Stats row
		label(card, UDim2.new(1,-16,0,26), UDim2.new(0,16,0,42),
			string.format("HP: %d   DMG: %d   SPD: %d   JP: %d", morph.hp, morph.damage, morph.speed, morph.jumpPower),
			Color3.fromRGB(175,215,175), Enum.Font.Gotham, Enum.TextXAlignment.Left)

		-- Ability
		label(card, UDim2.new(1,-16,0,22), UDim2.new(0,16,0,68),
			"Q: " .. morph.abilityName .. (morph.ability2 and "  E: "..morph.ability2 or ""),
			Color3.fromRGB(255,198,98), Enum.Font.Gotham, Enum.TextXAlignment.Left)

		-- Description
		local descL = label(card, UDim2.new(1,-16,0,34), UDim2.new(0,16,0,91),
			morph.description, Color3.fromRGB(155,155,155), Enum.Font.Gotham, Enum.TextXAlignment.Left)
		descL.TextWrapped = true

		-- Requirements + progress bars (if locked)
		if not morph.isUnlocked and morph.requirements then
			local yOff = 125
			for reqKey, reqVal in pairs(morph.requirements) do
				if type(reqVal) == "number" and reqVal > 0 then
					local cur = 0
					if reqKey == "Beetles"        then cur = PlayerData.TotalBeetleKills or 0
					elseif reqKey == "Spiders"    then cur = PlayerData.TotalSpiderKills or 0
					elseif reqKey == "MegaBeetles" then cur = PlayerData.MegaBeetleKills or 0
					elseif reqKey == "MegaSpiders" then cur = PlayerData.MegaSpiderKills or 0
					elseif reqKey == "UltimateFrog" then cur = PlayerData.UltimateFrogKills or 0
					end
					local pct = math.min(1, cur / reqVal)
					local barTrack = rounded(card, UDim2.new(1,-16,0,14), UDim2.new(0,8,0,yOff), Color3.fromRGB(28,28,28), 0, 4)
					local barFill  = rounded(barTrack, UDim2.new(pct,0,1,0), UDim2.new(0,0,0,0),
						pct >= 1 and Color3.fromRGB(58,205,58) or Color3.fromRGB(195,145,28), 0, 4)
					barFill.Name = "ProgFill"
					label(barTrack, UDim2.new(1,0,1,0), UDim2.new(0,0,0,0),
						reqKey .. ": " .. math.min(cur, reqVal) .. "/" .. reqVal,
						Color3.fromRGB(230,230,230), Enum.Font.Gotham)
					yOff = yOff + 17
				end
			end
			if #morph.missing > 0 then
				label(card, UDim2.new(1,-16,0,22), UDim2.new(0,16,0,yOff),
					table.concat(morph.missing, "  "),
					Color3.fromRGB(255,115,78), Enum.Font.Gotham, Enum.TextXAlignment.Left).TextWrapped = true
			end
		elseif not morph.isUnlocked and #morph.missing > 0 then
			label(card, UDim2.new(1,-16,0,26), UDim2.new(0,16,0,128),
				"Need: " .. table.concat(morph.missing, " | "),
				Color3.fromRGB(255,115,78), Enum.Font.Gotham, Enum.TextXAlignment.Left).TextWrapped = true
		end

		-- Button
		local btnText, btnCol
		if morph.isEquipped then
			btnText, btnCol = "EQUIPPED", Color3.fromRGB(45,138,45)
		elseif morph.isUnlocked then
			btnText, btnCol = "EQUIP", Color3.fromRGB(55,115,195)
		elseif morph.canUnlock then
			btnText, btnCol = "UNLOCK", Color3.fromRGB(195,145,28)
		else
			btnText, btnCol = "LOCKED", Color3.fromRGB(55,55,55)
		end

		local btn = button(card, UDim2.new(0,95,0,34), UDim2.new(1,-102,0,10), btnText, btnCol)
		btn.MouseButton1Click:Connect(function()
			local ok, msg = RF_BuyMorph:InvokeServer(morph.name)
			if ok then
				refreshShop()
			else
				-- Show notification locally
				NotifFrame.Visible   = true
				NotifText.Text       = msg or "Locked"
				NotifText.TextColor3 = Color3.fromRGB(255,95,78)
				task.delay(3.5, function() NotifFrame.Visible = false end)
			end
		end)
	end

	-- Resize scroll canvas
	local rows = math.ceil(#shopData / 2)
	ShopScroll.CanvasSize = UDim2.new(0, 0, 0, rows * 204 + 18)
end

ShopBtn.MouseButton1Click:Connect(function()
	ShopOpen = not ShopOpen
	ShopFrame.Visible = ShopOpen
	if ShopOpen then refreshShop() end
end)
CloseBtn.MouseButton1Click:Connect(function()
	ShopOpen = false; ShopFrame.Visible = false
end)

-- ============================================================
-- REMOTE HANDLERS
-- ============================================================

RE_UpdateHUD.OnClientEvent:Connect(updateHUD)

RE_ApplyMorph.OnClientEvent:Connect(function(morphName, mc)
	CurrentMorph = morphName
	local pd = RF_GetData:InvokeServer()
	updateHUD(pd)

	local char = LocalPlayer.Character
	if char then
		local rp = char:FindFirstChild("HumanoidRootPart")
		if rp then
			-- Morph-switch burst
			burst(rp.Position + Vector3.new(0,2,0), mc.Color, 30, 28)
			ringExpand(rp.Position, mc.Color, 14)
		end
		-- Recolour character body parts to morph colours
		local altCol = mc.AltColor or mc.Color
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				local useAlt = (p.Name == "LeftArm" or p.Name == "RightArm"
					or p.Name == "LeftLeg" or p.Name == "RightLeg"
					or p.Name:find("Arm") or p.Name:find("Leg"))
				TweenService:Create(p, TweenInfo.new(0.35), {
					Color = useAlt and altCol or mc.Color
				}):Play()
			end
		end
	end

	-- Start morph aura
	startMorphAura(mc.Color, mc.AltColor or mc.Color)
end)

RE_UnlockMorph.OnClientEvent:Connect(function(morphName)
	-- notification handled by server separately
end)

RE_Notify.OnClientEvent:Connect(function(msg, col, dur)
	NotifFrame.Visible   = true
	NotifText.Text       = msg
	NotifText.TextColor3 = col or Color3.fromRGB(255,255,255)
	task.delay(dur or 4, function()
		TweenService:Create(NotifFrame, TweenInfo.new(0.45), {Size=UDim2.new(0,440,0,0)}):Play()
		task.wait(0.5)
		NotifFrame.Visible = false
		NotifFrame.Size    = UDim2.new(0,440,0,82)
	end)
end)

RE_DmgIndicator.OnClientEvent:Connect(function(amount, isHit)
	local char = LocalPlayer.Character
	if char then
		local rp = char:FindFirstChild("HumanoidRootPart")
		if rp then floatingNumber(rp.Position, amount, not isHit) end
	end
end)

RE_MinigameWarn.OnClientEvent:Connect(function(secs)
	NotifFrame.Visible   = true
	NotifText.Text       = "MINIGAME STARTING IN " .. secs .. "s!"
	NotifText.TextColor3 = Color3.fromRGB(95,195,255)
	task.delay(6, function() NotifFrame.Visible = false end)
end)

RE_MinigameStart.OnClientEvent:Connect(function(_, dur)
	InMinigame  = true
	MgTimeLeft  = dur
	MgOverlay.Visible = true
end)

RE_MinigameEnd.OnClientEvent:Connect(function()
	InMinigame = false
	MgOverlay.Visible = false
	local pd = RF_GetData:InvokeServer()
	updateHUD(pd)
end)

-- Kill Feed
RE_KillFeed.OnClientEvent:Connect(function(killerName, victimName, isBoss)
	addKillFeedEntry(killerName or "Unknown", victimName or "Enemy", isBoss)
end)

-- Screen Shake
local shakeOffset = Vector3.new()
local shakeMag    = 0
local shakeDecay  = 0

RE_ScreenShake.OnClientEvent:Connect(function(intensity)
	shakeMag   = intensity or 1
	shakeDecay = 8
end)

RunService.RenderStepped:Connect(function(dt)
	if shakeMag <= 0 then return end
	shakeMag = math.max(0, shakeMag - shakeDecay * dt)
	local cam = workspace.CurrentCamera
	if cam then
		local rx = (math.random()-0.5) * shakeMag * 0.04
		local ry = (math.random()-0.5) * shakeMag * 0.04
		cam.CFrame = cam.CFrame * CFrame.Angles(rx, ry, 0)
	end
end)

-- Boss HP Bar
RE_BossHPBar.OnClientEvent:Connect(function(bossName, hp, maxHP)
	if hp <= 0 then
		TweenService:Create(BossHPContainer, TweenInfo.new(0.5), {Size=UDim2.new(0,480,0,0)}):Play()
		task.wait(0.6)
		BossHPContainer.Visible = false
		BossHPContainer.Size    = UDim2.new(0,480,0,52)
		return
	end
	BossHPContainer.Visible = true
	BossNameLabel.Text = (bossName or "BOSS"):upper()
	local pct = math.max(0, math.min(1, hp / math.max(1, maxHP)))
	TweenService:Create(BossHPFill, TweenInfo.new(0.22), {Size=UDim2.new(pct,0,1,0)}):Play()
	BossHPFill.BackgroundColor3 = Color3.fromRGB(
		math.floor((1-pct)*205 + 180),
		math.floor(pct*38),
		38
	)
	BossHPText.Text = math.floor(hp) .. " / " .. math.floor(maxHP)

	-- Auto-hide if no further updates for 5 seconds
	if bossHPHideTimer then task.cancel(bossHPHideTimer) end
	bossHPHideTimer = task.delay(5, function()
		TweenService:Create(BossHPContainer, TweenInfo.new(0.5), {BackgroundTransparency=1}):Play()
		task.wait(0.6)
		BossHPContainer.Visible = false
		BossHPContainer.BackgroundTransparency = 0.12
	end)
end)

-- Morph Aura remote (server-triggered for other clients to see confirmation)
RE_MorphAura.OnClientEvent:Connect(function(mainCol, altCol)
	startMorphAura(mainCol, altCol)
end)

-- ============================================================
-- HEARTBEAT: HP BAR + MINIGAME TIMER
-- ============================================================

RunService.Heartbeat:Connect(function(dt)
	-- HP bar + low HP vignette
	local char = LocalPlayer.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			local pct = hum.Health / math.max(1, hum.MaxHealth)
			HPFill.Size = UDim2.new(pct, 0, 1, 0)
			HPFill.BackgroundColor3 = Color3.fromRGB(
				math.floor((1-pct)*215),
				math.floor(pct*198+22),
				28
			)
			HPText.Text = string.format("%d / %d", math.floor(hum.Health), hum.MaxHealth)

			-- Vignette: pulse when HP < 25%
			if pct < 0.25 then
				local pulse = 0.55 + 0.45 * math.sin(tick() * 4)
				Vignette.BackgroundTransparency = 0.15 + (1 - pct/0.25) * 0.45 * pulse
			else
				Vignette.BackgroundTransparency = 1
			end
		end
	end

	-- Minigame timer
	if InMinigame then
		MgTimeLeft = math.max(0, MgTimeLeft - dt)
		local m = math.floor(MgTimeLeft / 60)
		local s = math.floor(MgTimeLeft % 60)
		MgTimer.Text = string.format("%d:%02d", m, s)
	end
end)

-- ============================================================
-- CHARACTER ADDED
-- ============================================================

local function onCharacter(_)
	task.wait(1.2)
	local pd = RF_GetData:InvokeServer()
	if pd then updateHUD(pd) end
end

LocalPlayer.CharacterAdded:Connect(onCharacter)

-- Initial load
task.spawn(function()
	task.wait(2.5)
	local pd = RF_GetData:InvokeServer()
	if pd then updateHUD(pd) end
end)

print("[BugForest] Client initialised.")
