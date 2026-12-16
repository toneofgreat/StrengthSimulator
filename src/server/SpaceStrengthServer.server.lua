-- SpaceStrengthServer.server.lua
-- Handles game logic, data persistence, income loop, and world building.

local Players           = game:GetService("Players")
local DataStoreService  = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local Lighting          = game:GetService("Lighting")
local Workspace         = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("SpaceStrengthConfig"))

-- ─── DataStores ────────────────────────────────────────────────────────────────
local PlayerStore     = DataStoreService:GetDataStore(Config.DataKey)
local LeaderboardStore = DataStoreService:GetOrderedDataStore(Config.LeaderboardKey)

-- ─── Remotes setup ─────────────────────────────────────────────────────────────
local Remotes = Instance.new("Folder")
Remotes.Name = "SpaceStrengthRemotes"
Remotes.Parent = ReplicatedStorage

local function makeEvent(name)
	local e = Instance.new("RemoteEvent")
	e.Name = name
	e.Parent = Remotes
	return e
end
local function makeFunction(name)
	local f = Instance.new("RemoteFunction")
	f.Name = name
	f.Parent = Remotes
	return f
end

local ClickRemote      = makeEvent("Click")
local PurchaseRemote   = makeEvent("Purchase")
local RebirthRemote    = makeEvent("Rebirth")
local UpdateRemote     = makeEvent("UpdateData")
local BuyTitleRemote   = makeEvent("BuyTitle")
local EquipTitleRemote = makeEvent("EquipTitle")
local GetLBRemote      = makeFunction("GetLeaderboard")

-- ─── In-memory player data ─────────────────────────────────────────────────────
-- [userId] = { strength, lifetimeStrength, rebirthTier, multiplier, ownedItems, lastClickTime }
local playerData = {}

local function defaultData()
	return {
		strength         = 0,
		lifetimeStrength = 0,
		rebirthTier      = 0,
		multiplier       = 1,
		ownedItems       = {},   -- { [itemId] = true }
		ownedTitles      = {},   -- { [titleId] = true }  — persists through rebirth
		equippedTitle    = "noobie",
		lastClickTime    = 0,
	}
end

-- ─── Tool creation ─────────────────────────────────────────────────────────────

-- Scale applied to every dBall/dRing call while a builder is running.
-- Set to 1.1^itemIndex before calling a builder, reset to 1 after.
local currentBuildScale = 1.0

-- Adds a decorative ball welded to the handle (all positions are local offsets from handle center)
local function dBall(tool, handle, size, color, mat, transp, cx, cy, cz)
	local s = currentBuildScale
	local p = Instance.new("Part")
	p.Shape       = Enum.PartType.Ball
	p.Size        = size * s
	p.Color       = color
	p.Material    = mat or Enum.Material.SmoothPlastic
	p.Transparency = transp or 0
	p.CastShadow  = false
	p.CanCollide  = false
	p.Anchored    = false
	p.CFrame      = CFrame.new((cx or 0) * s, (cy or 0) * s, (cz or 0) * s)
	p.Parent      = tool
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = handle
end

-- Places a ring of N small balls in a circle at radius r, height y — used for accretion disks / rings
local function dRing(tool, handle, n, r, y, bSize, color, mat, transp)
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		dBall(tool, handle, bSize, color, mat, transp, math.cos(a) * r, y, math.sin(a) * r)
	end
end

-- ── Planet builders (keyed by item id) ──────────────────────────────────────────
local BUILDERS = {}

BUILDERS.moon = function(t, h)
	h.Color    = Color3.fromRGB(175, 175, 182)
	h.Material = Enum.Material.SmoothPlastic
	local c = Color3.fromRGB(112, 110, 118)
	-- Craters (dark blobs on surface of 0.9-radius sphere)
	dBall(t, h, Vector3.new(.44,.44,.44), c, nil, 0,  .60,  .32,  .64)
	dBall(t, h, Vector3.new(.36,.36,.36), c, nil, 0, -.50,  .64,  .55)
	dBall(t, h, Vector3.new(.30,.30,.30), c, nil, 0,  .18, -.56,  .74)
	dBall(t, h, Vector3.new(.46,.46,.46), c, nil, 0, -.72, -.28,  .56)
	dBall(t, h, Vector3.new(.26,.26,.26), c, nil, 0,  .82,  .12,  .47)
	dBall(t, h, Vector3.new(.28,.28,.28), c, nil, 0,  .30,  .78, -.52)
	dBall(t, h, Vector3.new(.20,.20,.20), c, nil, 0, -.60, -.55, -.55)
end

BUILDERS.mars = function(t, h)
	h.Color    = Color3.fromRGB(186, 66, 18)
	h.Material = Enum.Material.SmoothPlastic
	local ice = Color3.fromRGB(235, 240, 255)
	-- North polar ice cap
	dBall(t, h, Vector3.new(.90,.44,.90), ice, nil, 0, 0, .84, 0)
	-- South polar ice cap (smaller)
	dBall(t, h, Vector3.new(.58,.26,.58), ice, nil, 0, 0, -.84, 0)
	-- Valles Marineris canyon (dark slash)
	dBall(t, h, Vector3.new(.72,.18,.22), Color3.fromRGB(128, 38, 8), nil, 0,  .24,  .10,  .86)
	-- Olympus Mons volcano region
	dBall(t, h, Vector3.new(.36,.36,.36), Color3.fromRGB(210, 88, 28), nil, 0, -.58,  .34,  .68)
	-- Dust storm haze
	dBall(t, h, Vector3.new(.44,.12,.44), Color3.fromRGB(220,110, 40), nil, .28,  .50, -.40,  .76)
	-- Hellas Basin (darker dip)
	dBall(t, h, Vector3.new(.32,.32,.32), Color3.fromRGB(150, 50, 12), nil, 0,  .40, -.72,  .56)
end

BUILDERS.earth = function(t, h)
	h.Color    = Color3.fromRGB(24, 92, 198)   -- deep ocean blue
	h.Material = Enum.Material.SmoothPlastic
	-- ── Continents ──
	-- North America (green)
	dBall(t, h, Vector3.new(.56,.60,.22), Color3.fromRGB(58,158,52),  nil, 0, -.50,  .36,  .72)
	-- Central America connector
	dBall(t, h, Vector3.new(.18,.22,.14), Color3.fromRGB(50,148,44),  nil, 0, -.36, -.02,  .88)
	-- South America (green)
	dBall(t, h, Vector3.new(.30,.52,.18), Color3.fromRGB(32,128,32),  nil, 0, -.40, -.30,  .82)
	-- Greenland (white-green)
	dBall(t, h, Vector3.new(.20,.18,.16), Color3.fromRGB(210,230,210),nil, 0, -.34,  .78,  .52)
	-- Europe (small, western)
	dBall(t, h, Vector3.new(.22,.26,.16), Color3.fromRGB(78,138,48),  nil, 0,  .52,  .52,  .64)
	-- Africa (sandy/green)
	dBall(t, h, Vector3.new(.30,.56,.22), Color3.fromRGB(178,148,58), nil, 0,  .54,  .00,  .74)
	-- Asia (large, back)
	dBall(t, h, Vector3.new(.74,.46,.28), Color3.fromRGB(88,148,54),  nil, 0,  .34,  .44, -.76)
	-- India (peninsula protrusion)
	dBall(t, h, Vector3.new(.16,.22,.14), Color3.fromRGB(160,140,60), nil, 0,  .60,  .10, -.74)
	-- Australia (sandy back-right)
	dBall(t, h, Vector3.new(.28,.22,.16), Color3.fromRGB(178,142,54), nil, 0,  .68, -.34, -.62)
	-- Antarctica (bottom ice)
	dBall(t, h, Vector3.new(.88,.30,.88), Color3.fromRGB(235,240,255),nil, 0,  .00, -.88,  .00)
	-- Arctic ice (north pole)
	dBall(t, h, Vector3.new(.38,.22,.38), Color3.fromRGB(230,238,255),nil,.12, -.28,  .88,  .30)
	-- ── Cloud wisps ──
	dBall(t, h, Vector3.new(.52,.11,.30), Color3.fromRGB(245,248,255),nil,.28,  .00,  .62,  .74)
	dBall(t, h, Vector3.new(.38,.10,.34), Color3.fromRGB(245,248,255),nil,.28, -.34,  .14,  .86)
	dBall(t, h, Vector3.new(.32,.10,.28), Color3.fromRGB(245,248,255),nil,.28,  .30, -.50,  .82)
	dBall(t, h, Vector3.new(.26,.10,.40), Color3.fromRGB(245,248,255),nil,.28, -.66,  .60,  .42)
end

BUILDERS.jupiter = function(t, h)
	h.Color    = Color3.fromRGB(210, 155, 75)
	h.Material = Enum.Material.SmoothPlastic
	-- Atmospheric bands (flattened balls at different heights)
	dBall(t, h, Vector3.new(1.68,.22,1.68), Color3.fromRGB(155, 88,34),  nil, 0, 0,  .60, 0)
	dBall(t, h, Vector3.new(1.78,.24,1.78), Color3.fromRGB(230,172, 98), nil, 0, 0,  .36, 0)
	dBall(t, h, Vector3.new(1.80,.24,1.80), Color3.fromRGB(158, 98,38),  nil, 0, 0,  .12, 0)
	dBall(t, h, Vector3.new(1.80,.24,1.80), Color3.fromRGB(238,188,108), nil, 0, 0, -.12, 0)
	dBall(t, h, Vector3.new(1.78,.24,1.78), Color3.fromRGB(148, 82,28),  nil, 0, 0, -.38, 0)
	dBall(t, h, Vector3.new(1.65,.22,1.65), Color3.fromRGB(198,138,62),  nil, 0, 0, -.62, 0)
	-- Great Red Spot
	dBall(t, h, Vector3.new(.40,.24,.30), Color3.fromRGB(194, 52,32), nil, 0,  .80, -.20,  .48)
	-- Light oval feature near the GRS
	dBall(t, h, Vector3.new(.22,.14,.18), Color3.fromRGB(240,214,168),nil, 0,  .78,  .08,  .52)
end

BUILDERS.sun = function(t, h)
	h.Color    = Color3.fromRGB(255, 215, 0)
	h.Material = Enum.Material.Neon
	h.Size     = Vector3.new(2.0, 2.0, 2.0)
	-- Corona layers
	dBall(t, h, Vector3.new(3.4,3.4,3.4), Color3.fromRGB(255,110,0),  Enum.Material.Neon, .74, 0,0,0)
	dBall(t, h, Vector3.new(2.7,2.7,2.7), Color3.fromRGB(255,170,0),  Enum.Material.Neon, .58, 0,0,0)
	-- Solar flare blobs
	dBall(t, h, Vector3.new(.40,.40,.40), Color3.fromRGB(255,130,0),  Enum.Material.Neon, .28,  1.50,  .50,  .00)
	dBall(t, h, Vector3.new(.36,.36,.36), Color3.fromRGB(255,140,0),  Enum.Material.Neon, .28, -1.50,  .30,  .00)
	dBall(t, h, Vector3.new(.34,.34,.34), Color3.fromRGB(255,120,0),  Enum.Material.Neon, .28,  .00,  1.50,  .40)
	dBall(t, h, Vector3.new(.38,.38,.38), Color3.fromRGB(255,150,0),  Enum.Material.Neon, .28,  .80, -1.40,  .00)
	dBall(t, h, Vector3.new(.32,.32,.32), Color3.fromRGB(255,110,0),  Enum.Material.Neon, .28,  .00,  .60,  1.50)
	dBall(t, h, Vector3.new(.35,.35,.35), Color3.fromRGB(255,140,0),  Enum.Material.Neon, .28,  1.10,  1.10,  1.10)
	-- Sunspots
	dBall(t, h, Vector3.new(.30,.30,.30), Color3.fromRGB(170, 70,0),  Enum.Material.Neon, 0,  .56,  .64,  .62)
	dBall(t, h, Vector3.new(.24,.24,.24), Color3.fromRGB(170, 70,0),  Enum.Material.Neon, 0, -.30,  .20,  .88)
	dBall(t, h, Vector3.new(.20,.20,.20), Color3.fromRGB(170, 70,0),  Enum.Material.Neon, 0,  .60, -.40,  .72)
end

BUILDERS.red_sun = function(t, h)
	h.Color    = Color3.fromRGB(220, 28, 0)
	h.Material = Enum.Material.Neon
	h.Size     = Vector3.new(2.0, 2.0, 2.0)
	dBall(t, h, Vector3.new(3.4,3.4,3.4), Color3.fromRGB(175,  8,0),   Enum.Material.Neon, .72, 0,0,0)
	dBall(t, h, Vector3.new(2.6,2.6,2.6), Color3.fromRGB(255, 55,0),   Enum.Material.Neon, .54, 0,0,0)
	-- Prominences (arching loops)
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		dBall(t, h, Vector3.new(.40,.55,.28), Color3.fromRGB(255, 80,0), Enum.Material.Neon, .22,
			math.cos(a) * 1.40,  .42, math.sin(a) * 1.40)
		dBall(t, h, Vector3.new(.20,.20,.20), Color3.fromRGB(255,120,0), Enum.Material.Neon, .10,
			math.cos(a) * 1.70,  .20, math.sin(a) * 1.70)
	end
end

BUILDERS.blue_sun = function(t, h)
	h.Color    = Color3.fromRGB(118, 178, 255)
	h.Material = Enum.Material.Neon
	h.Size     = Vector3.new(2.0, 2.0, 2.0)
	dBall(t, h, Vector3.new(3.5,3.5,3.5), Color3.fromRGB( 55,115,255),  Enum.Material.Neon, .72, 0,0,0)
	dBall(t, h, Vector3.new(2.7,2.7,2.7), Color3.fromRGB(148,198,255),  Enum.Material.Neon, .55, 0,0,0)
	-- Blue-white hot spots on surface
	dBall(t, h, Vector3.new(.30,.30,.30), Color3.fromRGB(218,238,255), Enum.Material.Neon, 0,  .60,  .58,  .52)
	dBall(t, h, Vector3.new(.26,.26,.26), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0, -.38,  .70,  .54)
	dBall(t, h, Vector3.new(.22,.22,.22), Color3.fromRGB(198,228,255), Enum.Material.Neon, 0,  .70, -.40,  .58)
	-- Plasma jets
	dBall(t, h, Vector3.new(.20,.60,.20), Color3.fromRGB(180,220,255), Enum.Material.Neon, .30, 0,  1.60, 0)
	dBall(t, h, Vector3.new(.20,.60,.20), Color3.fromRGB(180,220,255), Enum.Material.Neon, .30, 0, -1.60, 0)
end

BUILDERS.white_sun = function(t, h)
	h.Color    = Color3.fromRGB(255, 255, 255)
	h.Material = Enum.Material.Neon
	h.Size     = Vector3.new(2.0, 2.0, 2.0)
	dBall(t, h, Vector3.new(3.8,3.8,3.8), Color3.fromRGB(218,222,255), Enum.Material.Neon, .76, 0,0,0)
	dBall(t, h, Vector3.new(2.9,2.9,2.9), Color3.fromRGB(238,238,255), Enum.Material.Neon, .62, 0,0,0)
	-- Intense rays (8 bright spokes radiating out)
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		dBall(t, h, Vector3.new(.26,.26,.26), Color3.fromRGB(255,255,255), Enum.Material.Neon, .08,
			math.cos(a) * 1.55,  .28, math.sin(a) * 1.55)
		dBall(t, h, Vector3.new(.16,.16,.16), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0,
			math.cos(a) * 1.90,  .12, math.sin(a) * 1.90)
	end
end

BUILDERS.godly_star = function(t, h)
	h.Color    = Color3.fromRGB(255, 215, 0)
	h.Material = Enum.Material.Neon
	h.Size     = Vector3.new(1.6, 1.6, 1.6)
	-- Aura
	dBall(t, h, Vector3.new(3.2,3.2,3.2), Color3.fromRGB(255,195,0), Enum.Material.Neon, .80, 0,0,0)
	-- Six main star points (axis-aligned)
	local pts = {
		{ 2.10, 0, 0}, {-2.10, 0, 0},
		{ 0, 2.10, 0}, { 0,-2.10, 0},
		{ 0, 0, 2.10}, { 0, 0,-2.10},
	}
	for _, p in ipairs(pts) do
		dBall(t, h, Vector3.new(.46,.46,.46), Color3.fromRGB(255,225,50), Enum.Material.Neon, 0,  p[1],p[2],p[3])
		dBall(t, h, Vector3.new(.26,.26,.26), Color3.fromRGB(255,235,80), Enum.Material.Neon, .18, p[1]*.5,p[2]*.5,p[3]*.5)
	end
	-- Diagonal corner sparkles (rainbow)
	local sparkCols = {
		Color3.fromRGB(255,  0,  0),
		Color3.fromRGB(255,130,  0),
		Color3.fromRGB(  0,210,255),
		Color3.fromRGB(210,  0,255),
		Color3.fromRGB(  0,255,110),
		Color3.fromRGB(255,220,  0),
		Color3.fromRGB(255,  0,200),
		Color3.fromRGB(100,200,255),
	}
	for i, col in ipairs(sparkCols) do
		local a = (i / #sparkCols) * math.pi * 2
		dBall(t, h, Vector3.new(.22,.22,.22), col, Enum.Material.Neon, 0,
			math.cos(a) * 1.85,  math.sin(a * 0.7) * 0.80,  math.sin(a) * 1.85)
	end
end

-- Shared black hole builder — disk is a ring of small neon balls
local function buildBlackHole(t, h, innerR, outerR, diskColor, extraBuilder)
	h.Color    = Color3.fromRGB(5, 0, 10)
	h.Material = Enum.Material.SmoothPlastic
	-- Dark inner event-horizon glow
	dBall(t, h, Vector3.new(1.70,1.70,1.70), Color3.fromRGB(35,  0, 70), Enum.Material.Neon, .78, 0,0,0)
	dBall(t, h, Vector3.new(2.20,2.20,2.20), Color3.fromRGB(18,  0, 38), Enum.Material.Neon, .88, 0,0,0)
	-- Outer accretion disk (ring of blobs at 3 heights for depth)
	local bSz = Vector3.new(outerR - innerR, .18, outerR - innerR)
	local midR = (innerR + outerR) / 2
	dRing(t, h, 22, midR,  .00, bSz,            diskColor,             Enum.Material.Neon, .10)
	dRing(t, h, 18, midR,  .12, bSz * Vector3.new(.7,.7,.7), diskColor, Enum.Material.Neon, .25)
	dRing(t, h, 18, midR, -.12, bSz * Vector3.new(.7,.7,.7), diskColor, Enum.Material.Neon, .25)
	-- Bright inner ring (very hot)
	local innerBSz = Vector3.new(.22,.22,.22)
	dRing(t, h, 16, innerR, 0, innerBSz, Color3.fromRGB(255,255,200), Enum.Material.Neon, .20)
	if extraBuilder then extraBuilder(t, h) end
end

BUILDERS.blackhole = function(t, h)
	buildBlackHole(t, h, 1.20, 2.10, Color3.fromRGB(255, 150, 20))
end

BUILDERS.big_blackhole = function(t, h)
	buildBlackHole(t, h, 1.30, 2.50, Color3.fromRGB(255, 180, 30), function(t2, h2)
		-- Extra outer faint ring
		dRing(t2, h2, 20, 3.00, 0, Vector3.new(.26,.14,.26), Color3.fromRGB(255,110, 0), Enum.Material.Neon, .45)
	end)
end

BUILDERS.godly_blackhole = function(t, h)
	h.Color    = Color3.fromRGB(5, 0, 10)
	h.Material = Enum.Material.SmoothPlastic
	dBall(t, h, Vector3.new(1.80,1.80,1.80), Color3.fromRGB(55, 0,110), Enum.Material.Neon, .75, 0,0,0)
	dBall(t, h, Vector3.new(2.30,2.30,2.30), Color3.fromRGB(22, 0, 55), Enum.Material.Neon, .88, 0,0,0)
	-- Six rainbow rings stacked
	local rainbowCols = {
		Color3.fromRGB(255,  0,  0),
		Color3.fromRGB(255,160,  0),
		Color3.fromRGB(255,255,  0),
		Color3.fromRGB(  0,220, 80),
		Color3.fromRGB(  0,100,255),
		Color3.fromRGB(200,  0,255),
	}
	for i, col in ipairs(rainbowCols) do
		local yOff = (i - 3.5) * 0.09
		dRing(t, h, 20, 1.85, yOff, Vector3.new(.32,.14,.32), col, Enum.Material.Neon, .18)
	end
	-- Bright white core ring
	dRing(t, h, 14, 1.10, 0, Vector3.new(.24,.24,.24), Color3.fromRGB(255,255,255), Enum.Material.Neon, .15)
end

BUILDERS.purple_blackhole = function(t, h)
	buildBlackHole(t, h, 1.25, 2.30, Color3.fromRGB(160, 0, 255), function(t2, h2)
		-- Extra outer purple ring
		dRing(t2, h2, 20, 2.80, 0, Vector3.new(.24,.12,.24), Color3.fromRGB(100, 0,200), Enum.Material.Neon, .40)
		-- Inner violet glow
		dBall(t2, h2, Vector3.new(1.90,1.90,1.90), Color3.fromRGB(80, 0,160), Enum.Material.Neon, .70, 0,0,0)
	end)
end

BUILDERS.universe = function(t, h)
	h.Color    = Color3.fromRGB(6, 3, 18)
	h.Material = Enum.Material.SmoothPlastic
	-- Deep space glow layers
	dBall(t, h, Vector3.new(4.0,4.0,4.0), Color3.fromRGB(18, 4, 55), Enum.Material.Neon, .84, 0,0,0)
	dBall(t, h, Vector3.new(3.0,3.0,3.0), Color3.fromRGB(38, 8, 98), Enum.Material.Neon, .76, 0,0,0)
	-- Galaxies (flattened spirals represented as oblate glowing blobs)
	local galaxies = {
		{ Color3.fromRGB(255,200,100), {  1.40,  .40,  .80} },
		{ Color3.fromRGB(150,200,255), { -1.50,  .20, -.60} },
		{ Color3.fromRGB(255,150,200), {  .60, -1.40,  .80} },
		{ Color3.fromRGB(200,255,150), { -.80,  .60, -1.50} },
		{ Color3.fromRGB(255,100,255), {  1.20, -.80, -1.20} },
		{ Color3.fromRGB(100,200,255), { -1.00,-1.00,  1.00} },
		{ Color3.fromRGB(255,255,100), {  .40,  1.60, -.80} },
		{ Color3.fromRGB(200,150,255), { -1.60, -.40,  .40} },
	}
	for _, g in ipairs(galaxies) do
		local p = g[2]
		dBall(t, h, Vector3.new(.36,.12,.36), g[1], Enum.Material.Neon, .12, p[1],p[2],p[3])
		dBall(t, h, Vector3.new(.14,.14,.14), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0, p[1],p[2],p[3])
	end
	-- Star field (tiny bright white dots scattered around the surface)
	local starPos = {
		{ 1.00, 1.20,-.80}, {-.80, 1.40, .60}, { 1.20,-.60, 1.20},
		{-1.40,  .20,-1.00}, { .60,-1.60, .40}, {-.60,-.80,-1.60},
		{ 1.80,  .00, .00}, { .00, 1.80, .00}, { .00, .00, 1.80},
		{-1.80,  .00, .00}, { .00,-1.80, .00}, { .00, .00,-1.80},
	}
	for _, p in ipairs(starPos) do
		dBall(t, h, Vector3.new(.12,.12,.12), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0, p[1],p[2],p[3])
	end
end

BUILDERS.multiverse = function(t, h)
	h.Color    = Color3.fromRGB(8, 0, 22)
	h.Material = Enum.Material.SmoothPlastic
	-- Layered void glow
	dBall(t, h, Vector3.new(4.5,4.5,4.5), Color3.fromRGB(30,  0, 80),  Enum.Material.Neon, .88, 0,0,0)
	dBall(t, h, Vector3.new(3.2,3.2,3.2), Color3.fromRGB(60,  0,140),  Enum.Material.Neon, .80, 0,0,0)
	dBall(t, h, Vector3.new(2.0,2.0,2.0), Color3.fromRGB(90,  0,200),  Enum.Material.Neon, .70, 0,0,0)
	-- Rainbow orbital rings at different planes
	dRing(t, h, 10, 1.90,  0.00, Vector3.new(.22,.22,.22), Color3.fromRGB(255, 80,200), Enum.Material.Neon, .08)
	dRing(t, h, 10, 1.70,  0.30, Vector3.new(.18,.18,.18), Color3.fromRGB( 80,200,255), Enum.Material.Neon, .12)
	dRing(t, h, 10, 1.70, -0.30, Vector3.new(.18,.18,.18), Color3.fromRGB(255,220, 60), Enum.Material.Neon, .12)
	-- Orbiting vivid blobs
	local orbs = {
		{ Color3.fromRGB(255, 80,200), { 2.00, .20,  .00} },
		{ Color3.fromRGB( 80,200,255), {-2.00, .20,  .00} },
		{ Color3.fromRGB(255,220, 60), {  .00, .20, 2.00} },
		{ Color3.fromRGB( 80,255,120), {  .00, .20,-2.00} },
		{ Color3.fromRGB(255,100, 80), { 1.40, .20, 1.40} },
		{ Color3.fromRGB(160, 80,255), {-1.40, .20,-1.40} },
	}
	for _, b in ipairs(orbs) do
		local p = b[2]
		dBall(t, h, Vector3.new(.46,.46,.46), b[1], Enum.Material.Neon, .04, p[1],p[2],p[3])
		dBall(t, h, Vector3.new(.20,.20,.20), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0, p[1],p[2],p[3])
	end
	-- Dimensional rift sparks
	local rifts = {
		{ Color3.fromRGB(255, 60,255), { .80, 1.60,-.20} },
		{ Color3.fromRGB( 60,255,255), {-.80,-1.60, .20} },
		{ Color3.fromRGB(255,255, 60), { 1.60,-.20, .80} },
		{ Color3.fromRGB(255, 60,100), {-1.60, .20,-.80} },
	}
	for _, r in ipairs(rifts) do
		local p = r[2]
		dBall(t, h, Vector3.new(.16,.16,.16), r[1], Enum.Material.Neon, 0, p[1],p[2],p[3])
	end
end

BUILDERS.gigaverse = function(t, h)
	h.Color    = Color3.fromRGB(2, 0, 8)
	h.Material = Enum.Material.SmoothPlastic
	-- Deepest layered void
	dBall(t, h, Vector3.new(5.0,5.0,5.0), Color3.fromRGB( 40,  0,100), Enum.Material.Neon, .90, 0,0,0)
	dBall(t, h, Vector3.new(3.8,3.8,3.8), Color3.fromRGB( 80,  0,180), Enum.Material.Neon, .82, 0,0,0)
	dBall(t, h, Vector3.new(2.6,2.6,2.6), Color3.fromRGB(120,  0,255), Enum.Material.Neon, .74, 0,0,0)
	dBall(t, h, Vector3.new(1.6,1.6,1.6), Color3.fromRGB(180, 60,255), Enum.Material.Neon, .60, 0,0,0)
	-- Intense rainbow rings on 3 planes
	dRing(t, h, 12, 2.10,  0.00, Vector3.new(.24,.24,.24), Color3.fromRGB(255, 40,180), Enum.Material.Neon, .04)
	dRing(t, h, 12, 1.90,  0.40, Vector3.new(.20,.20,.20), Color3.fromRGB( 40,200,255), Enum.Material.Neon, .07)
	dRing(t, h, 12, 1.90, -0.40, Vector3.new(.20,.20,.20), Color3.fromRGB(255,220, 40), Enum.Material.Neon, .07)
	dRing(t, h, 10, 2.30,  0.00, Vector3.new(.16,.16,.16), Color3.fromRGB(120,255,120), Enum.Material.Neon, .10)
	-- Super-cluster orbital blobs
	local clusters = {
		{ Color3.fromRGB(255, 40,200), { 2.20, .00,  .00} },
		{ Color3.fromRGB( 40,200,255), {-2.20, .00,  .00} },
		{ Color3.fromRGB(255,220, 40), {  .00, .00, 2.20} },
		{ Color3.fromRGB( 40,255,100), {  .00, .00,-2.20} },
		{ Color3.fromRGB(255,100, 40), { 1.56, .00, 1.56} },
		{ Color3.fromRGB(180, 40,255), {-1.56, .00,-1.56} },
		{ Color3.fromRGB(255,255, 40), { 1.56, .00,-1.56} },
		{ Color3.fromRGB( 40,180,255), {-1.56, .00, 1.56} },
	}
	for _, b in ipairs(clusters) do
		local p = b[2]
		dBall(t, h, Vector3.new(.60,.60,.60), b[1],                       Enum.Material.Neon, .03, p[1],p[2],p[3])
		dBall(t, h, Vector3.new(.28,.28,.28), Color3.fromRGB(255,255,255), Enum.Material.Neon,  0,  p[1],p[2],p[3])
		dBall(t, h, Vector3.new(.16,.16,.16), b[1],                       Enum.Material.Neon, .10, p[1]+.44,p[2],p[3])
		dBall(t, h, Vector3.new(.16,.16,.16), Color3.fromRGB(255,255,255), Enum.Material.Neon, .10, p[1]-.44,p[2],p[3])
	end
	-- Hyper star field
	local stars = {
		{ 2.00, 1.00, .00}, {-2.00, 1.00, .00}, { 2.00,-1.00, .00}, {-2.00,-1.00, .00},
		{ .00, 2.00, 1.00}, { .00,-2.00, 1.00}, { .00, 2.00,-1.00}, { .00,-2.00,-1.00},
		{ 1.00, .00, 2.00}, {-1.00, .00, 2.00}, { 1.00, .00,-2.00}, {-1.00, .00,-2.00},
		{ 1.60, 1.20, 1.00}, {-1.60,-1.20, 1.00}, { 1.60,-1.20,-1.00}, {-1.60, 1.20,-1.00},
	}
	for _, p in ipairs(stars) do
		dBall(t, h, Vector3.new(.10,.10,.10), Color3.fromRGB(255,255,255), Enum.Material.Neon, 0, p[1],p[2],p[3])
	end
end

-- Returns the 1-based index of an item in Config.Items (nil if not found)
local function getItemIndex(itemId)
	for i, item in ipairs(Config.Items) do
		if item.id == itemId then return i end
	end
	return nil
end

-- ── Main tool factory ─────────────────────────────────────────────────────────
local function createItemTool(player, itemConfig)
	local tool = Instance.new("Tool")
	tool.Name           = itemConfig.name
	tool.ToolTip        = itemConfig.name .. "  |  +" .. itemConfig.income .. "/tick"
	tool.RequiresHandle = true
	tool.CanBeDropped   = false

	-- Each item is 1.1x bigger than the previous (index 1 = Mars = 1.1x base)
	local idx   = getItemIndex(itemConfig.id) or 1
	local scale = 1.1 ^ idx

	local handle = Instance.new("Part")
	handle.Name       = "Handle"
	handle.Shape      = Enum.PartType.Ball
	handle.Size       = Vector3.new(1.8 * scale, 1.8 * scale, 1.8 * scale)
	handle.CastShadow = false
	handle.CanCollide = false
	handle.Anchored   = false
	handle.CFrame     = CFrame.new(0, 0, 0)
	handle.Parent     = tool  -- parent before building so welds work

	-- Apply scaled planet appearance
	local builder = BUILDERS[itemConfig.id]
	if builder then
		currentBuildScale = scale
		builder(tool, handle)
		currentBuildScale = 1.0
	else
		handle.Color    = itemConfig.color
		handle.Material = Enum.Material.Neon
	end

	-- Point light using item colour
	local light = Instance.new("PointLight")
	light.Brightness = 2.0
	light.Range      = 20 * scale
	light.Color      = itemConfig.color
	light.Parent     = handle

	-- Persist through respawns via StarterGear
	local starterGear = player:FindFirstChildOfClass("StarterGear")
	if starterGear then
		tool:Clone().Parent = starterGear
	end

	-- Give immediately to current backpack
	tool.Parent = player.Backpack
end

local function giveAllTools(player)
	local d = playerData[player.UserId]
	if not d then return end
	-- Clear existing owned-item tools first to avoid duplicates
	local starterGear = player:FindFirstChildOfClass("StarterGear")
	for _, item in ipairs(Config.Items) do
		if d.ownedItems[item.id] then
			-- Remove from StarterGear
			if starterGear then
				local existing = starterGear:FindFirstChild(item.name)
				if existing then existing:Destroy() end
			end
			-- Remove from Backpack
			local existing = player.Backpack:FindFirstChild(item.name)
			if existing then existing:Destroy() end
			-- Recreate
			createItemTool(player, item)
		end
	end
end

local function removeAllTools(player)
	local starterGear = player:FindFirstChildOfClass("StarterGear")
	for _, item in ipairs(Config.Items) do
		if starterGear then
			local t = starterGear:FindFirstChild(item.name)
			if t then t:Destroy() end
		end
		local t2 = player.Backpack:FindFirstChild(item.name)
		if t2 then t2:Destroy() end
		-- Also remove from equipped character
		if player.Character then
			local t3 = player.Character:FindFirstChild(item.name)
			if t3 then t3:Destroy() end
		end
	end
end

-- ─── Player size scaling ───────────────────────────────────────────────────────
local function applyPlayerScale(player)
	local d = playerData[player.UserId]
	if not d then return end
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local itemCount = 0
	for _ in pairs(d.ownedItems) do itemCount = itemCount + 1 end
	local scale = 1.1 ^ itemCount  -- each item owned makes player 1.1x bigger

	for _, scaleName in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
		local v = humanoid:FindFirstChild(scaleName)
		if v and v:IsA("NumberValue") then
			v.Value = scale
		end
	end
end

-- ─── Title / aura display ──────────────────────────────────────────────────────
local function applyTitle(player)
	local d = playerData[player.UserId]
	if not d then return end
	local character = player.Character
	if not character then return end
	local head = character:FindFirstChild("Head")
	local hrp  = character:FindFirstChild("HumanoidRootPart")
	if not head or not hrp then return end

	-- Remove old title billboard and aura
	local oldBB = head:FindFirstChild("TitleBillboard")
	if oldBB then oldBB:Destroy() end
	local oldAura = hrp:FindFirstChild("PlayerAura")
	if oldAura then oldAura:Destroy() end

	-- Find title config
	local titleIdx, titleCfg = nil, nil
	for i, t in ipairs(Config.Titles) do
		if t.id == d.equippedTitle then
			titleIdx, titleCfg = i, t
			break
		end
	end
	if not titleCfg then return end

	-- ── Billboard above head ──
	local billboard = Instance.new("BillboardGui")
	billboard.Name          = "TitleBillboard"
	billboard.Size          = UDim2.new(0, 240, 0, 50)
	billboard.StudsOffset   = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop   = false
	billboard.LightInfluence = 0
	billboard.Parent        = head

	local frame = Instance.new("Frame")
	frame.Size                  = UDim2.new(1, 0, 1, 0)
	frame.BackgroundColor3      = titleCfg.color
	frame.BackgroundTransparency = 0.20
	frame.BorderSizePixel       = 0
	frame.Parent                = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color     = titleCfg.textColor
	stroke.Thickness = 2.5
	stroke.Parent    = frame

	local label = Instance.new("TextLabel")
	label.Size                    = UDim2.new(1, -10, 1, 0)
	label.Position                = UDim2.new(0, 5, 0, 0)
	label.BackgroundTransparency  = 1
	label.RichText                = true
	label.Text                    = Config.titleRichText(titleCfg)
	label.TextColor3              = titleCfg.textColor
	label.TextScaled              = true
	label.TextStrokeColor3        = titleCfg.color
	label.TextStrokeTransparency  = titleCfg.strokeTransparency or 0.4
	-- Apply unique font; fall back to GothamBold if the name isn't valid
	local fontOk, resolvedFont = pcall(function()
		return Enum.Font[titleCfg.font or "GothamBold"]
	end)
	label.Font = (fontOk and resolvedFont) or Enum.Font.GothamBold
	label.Parent                  = frame

	-- ── Aura glow sphere (title index 4+ = pro and above) ──
	if titleIdx >= 4 and titleCfg.auraColor then
		-- Transparency gets less (more visible) as tier increases
		local transp = 0.82 - (titleIdx / #Config.Titles) * 0.38

		local aura = Instance.new("Part")
		aura.Name         = "PlayerAura"
		aura.Shape        = Enum.PartType.Ball
		aura.Size         = Vector3.new(7, 7, 7)
		aura.Color        = titleCfg.auraColor
		aura.Material     = Enum.Material.Neon
		aura.Transparency = transp
		aura.CastShadow   = false
		aura.CanCollide   = false
		aura.Anchored     = false
		aura.CFrame       = hrp.CFrame
		aura.Parent       = character

		local auraWeld = Instance.new("WeldConstraint")
		auraWeld.Part0  = hrp
		auraWeld.Part1  = aura
		auraWeld.Parent = hrp
	end
end

-- ─── Helpers ───────────────────────────────────────────────────────────────────
local function getClickIncome(d)
	local total = Config.MoonBaseIncome
	for _, item in ipairs(Config.Items) do
		if d.ownedItems[item.id] then
			total = total + item.income
		end
	end
	return total * d.multiplier
end

local function updateLeaderstats(player)
	local d = playerData[player.UserId]
	if not d then return end

	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end

	local function setStat(statName, value, className)
		local s = ls:FindFirstChild(statName)
		if not s then
			s = Instance.new(className or "NumberValue")
			s.Name = statName
			s.Parent = ls
		end
		s.Value = math.floor(value)
	end

	setStat("Strength", d.strength)
	setStat("Rebirths", d.rebirthTier, "IntValue")
end

-- Auto-grant any title the player has earned via lifetime strength (no cost deducted)
local function autoGrantTitles(d)
	for _, title in ipairs(Config.Titles) do
		if not d.ownedTitles[title.id] and d.lifetimeStrength >= title.cost then
			d.ownedTitles[title.id] = true
		end
	end
end

local function sendUpdate(player)
	local d = playerData[player.UserId]
	if not d then return end
	autoGrantTitles(d)
	UpdateRemote:FireClient(player, {
		strength         = d.strength,
		lifetimeStrength = d.lifetimeStrength,
		rebirthTier      = d.rebirthTier,
		multiplier       = d.multiplier,
		ownedItems       = d.ownedItems,
		ownedTitles      = d.ownedTitles,
		equippedTitle    = d.equippedTitle,
		clickIncome      = getClickIncome(d),
	})
end

-- ─── Data persistence ──────────────────────────────────────────────────────────
local function loadData(player)
	local success, result = pcall(function()
		return PlayerStore:GetAsync("P_" .. player.UserId)
	end)

	local d = defaultData()
	if success and result then
		for k, v in pairs(result) do
			d[k] = v
		end
		if type(d.ownedItems) ~= "table" then
			d.ownedItems = {}
		end
	end

	-- Auto-grant free titles
	for _, title in ipairs(Config.Titles) do
		if title.cost == 0 then
			d.ownedTitles[title.id] = true
		end
	end
	if not d.ownedTitles[d.equippedTitle] then
		d.equippedTitle = "noobie"
	end

	playerData[player.UserId] = d
	updateLeaderstats(player)
	sendUpdate(player)

	-- Restore tools, size, and title once character exists
	task.spawn(function()
		if not player.Character then
			player.CharacterAdded:Wait()
		end
		task.wait(0.5)
		giveAllTools(player)
		applyPlayerScale(player)
		applyTitle(player)
	end)
end

local function saveData(player)
	local d = playerData[player.UserId]
	if not d then return end

	pcall(function()
		PlayerStore:SetAsync("P_" .. player.UserId, {
			strength         = d.strength,
			lifetimeStrength = d.lifetimeStrength,
			rebirthTier      = d.rebirthTier,
			multiplier       = d.multiplier,
			ownedItems       = d.ownedItems,
			ownedTitles      = d.ownedTitles,
			equippedTitle    = d.equippedTitle,
		})
	end)

	if d.lifetimeStrength > 0 then
		pcall(function()
			LeaderboardStore:SetAsync("P_" .. player.UserId, math.floor(d.lifetimeStrength))
		end)
	end
end

-- ─── Remote handlers ───────────────────────────────────────────────────────────
ClickRemote.OnServerEvent:Connect(function(player)
	local d = playerData[player.UserId]
	if not d then return end

	-- Rate-limit manual clicks
	local now = tick()
	if now - d.lastClickTime < Config.ManualClickCooldown then return end
	d.lastClickTime = now

	local income = getClickIncome(d)
	d.strength         = d.strength + income
	d.lifetimeStrength = d.lifetimeStrength + income
	updateLeaderstats(player)
	sendUpdate(player)
end)

PurchaseRemote.OnServerEvent:Connect(function(player, itemId)
	local d = playerData[player.UserId]
	if not d then return end

	-- Validate item
	local itemConfig = nil
	for _, item in ipairs(Config.Items) do
		if item.id == itemId then
			itemConfig = item
			break
		end
	end
	if not itemConfig then return end

	-- Check rebirth requirement
	if d.rebirthTier < itemConfig.requiredRebirth then return end

	-- Block repurchase — each item can only be owned once
	if d.ownedItems[itemId] then return end

	-- Enforce buy order: must own the previous item first
	local idx = getItemIndex(itemId)
	if idx and idx > 1 then
		local prevItem = Config.Items[idx - 1]
		if not d.ownedItems[prevItem.id] then return end
	end

	-- Check affordability
	if d.strength < itemConfig.cost then return end

	d.strength = d.strength - itemConfig.cost
	d.ownedItems[itemId] = true

	-- Give the item as a holdable tool and grow the player
	createItemTool(player, itemConfig)
	applyPlayerScale(player)

	updateLeaderstats(player)
	sendUpdate(player)
end)

RebirthRemote.OnServerEvent:Connect(function(player, tier)
	local d = playerData[player.UserId]
	if not d then return end

	local rebirthConfig = Config.Rebirths[tier]
	if not rebirthConfig then return end

	-- Must rebirth in order
	if tier ~= d.rebirthTier + 1 then return end

	-- Check cost
	if d.strength < rebirthConfig.cost then return end

	-- Apply rebirth: reset strength & items, stack multiplier
	d.rebirthTier = tier
	d.multiplier  = d.multiplier * rebirthConfig.multiplier
	d.strength    = 0
	d.ownedItems  = {}

	-- Remove all item tools and reset player to normal size
	removeAllTools(player)
	applyPlayerScale(player)  -- ownedItems is now {}, so scale = 1.1^0 = 1 (normal)

	updateLeaderstats(player)
	sendUpdate(player)
end)

-- Titles are now auto-granted by autoGrantTitles() inside sendUpdate.
-- This remote is kept so the client doesn't error, but does nothing.
BuyTitleRemote.OnServerEvent:Connect(function() end)

EquipTitleRemote.OnServerEvent:Connect(function(player, titleId)
	local d = playerData[player.UserId]
	if not d then return end
	if not d.ownedTitles[titleId] then return end  -- must own it

	d.equippedTitle = titleId
	applyTitle(player)
	sendUpdate(player)
end)

-- ─── Leaderboard (cached) ──────────────────────────────────────────────────────
local lbCache        = {}
local lbLastFetched  = 0

GetLBRemote.OnServerInvoke = function(_player)
	local now = tick()
	if now - lbLastFetched < Config.LeaderboardCacheTTL and #lbCache > 0 then
		return lbCache
	end

	local ok, pages = pcall(function()
		return LeaderboardStore:GetSortedAsync(false, Config.LeaderboardSize)
	end)
	if not ok or not pages then return lbCache end

	local ok2, page = pcall(function() return pages:GetCurrentPage() end)
	if not ok2 or not page then return lbCache end

	local results = {}
	for rank, entry in ipairs(page) do
		local userId = tonumber(tostring(entry.key):sub(3))  -- strip "P_"
		local name = "[Unknown]"
		pcall(function()
			name = Players:GetNameFromUserIdAsync(userId)
		end)
		table.insert(results, {
			rank     = rank,
			name     = name,
			strength = entry.value,
		})
	end

	lbCache       = results
	lbLastFetched = now
	return results
end

-- ─── Auto-income loop (every 0.3s, server-side) ────────────────────────────────
local incomeTimer = 0
RunService.Heartbeat:Connect(function(dt)
	incomeTimer = incomeTimer + dt
	if incomeTimer < Config.AutoClickRate then return end
	incomeTimer = incomeTimer - Config.AutoClickRate

	for _, player in ipairs(Players:GetPlayers()) do
		local d = playerData[player.UserId]
		if d then
			local income       = getClickIncome(d)
			d.strength         = d.strength + income
			d.lifetimeStrength = d.lifetimeStrength + income
			updateLeaderstats(player)
			sendUpdate(player)
		end
	end
end)

-- ─── Auto-save loop ────────────────────────────────────────────────────────────
task.spawn(function()
	while true do
		task.wait(Config.SaveInterval)
		for _, player in ipairs(Players:GetPlayers()) do
			saveData(player)
		end
	end
end)

-- ─── Player join / leave ───────────────────────────────────────────────────────
Players.PlayerAdded:Connect(function(player)
	loadData(player)
	-- Re-apply scale every time the character respawns (tools come back via StarterGear)
	player.CharacterAdded:Connect(function(_character)
		task.wait(0.5)
		applyPlayerScale(player)
		applyTitle(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player.UserId] = nil
end)

-- Handle players already in game (Studio test)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		loadData(player)
		player.CharacterAdded:Connect(function(_character)
			task.wait(0.5)
			applyPlayerScale(player)
			applyTitle(player)
		end)
	end)
end

-- ─── World building ────────────────────────────────────────────────────────────
local function buildWorld()
	-- Sky
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") or child:IsA("Atmosphere") then
			child:Destroy()
		end
	end

	local sky = Instance.new("Sky")
	sky.StarCount = 5000
	sky.Parent = Lighting

	Lighting.Brightness       = 0.3
	Lighting.ClockTime        = 0   -- midnight
	Lighting.OutdoorAmbient   = Color3.fromRGB(15, 15, 40)
	Lighting.Ambient          = Color3.fromRGB(10, 10, 25)
	Lighting.FogColor         = Color3.fromRGB(5, 5, 20)
	Lighting.FogEnd           = 5000
	Lighting.GlobalShadows    = true

	-- Baseplate
	local base = Workspace:FindFirstChild("Baseplate")
	if base and base:IsA("BasePart") then
		base.Color    = Color3.fromRGB(10, 8, 25)
		base.Material = Enum.Material.SmoothPlastic
		base.Size     = Vector3.new(1024, 4, 1024)
		base.Position = Vector3.new(0, -2, 0)
	end

	-- Spawn location
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawnLoc then
		spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Parent = Workspace
	end
	spawnLoc.Size     = Vector3.new(12, 1, 12)
	spawnLoc.Position = Vector3.new(0, 0.5, 50)
	spawnLoc.Anchored = true
	spawnLoc.Color    = Color3.fromRGB(40, 40, 90)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.TopSurface = Enum.SurfaceType.Smooth

	-- Moon (big glowing clickable sphere)
	local moonModel = Instance.new("Model")
	moonModel.Name = "ClickMoon"
	moonModel.Parent = Workspace

	local moon = Instance.new("Part")
	moon.Name       = "MoonPart"
	moon.Shape      = Enum.PartType.Ball
	moon.Size       = Vector3.new(22, 22, 22)
	moon.Position   = Vector3.new(0, 22, 0)
	moon.Anchored   = true
	moon.CanCollide = false
	moon.Color      = Color3.fromRGB(225, 225, 240)
	moon.Material   = Enum.Material.Neon
	moon.CastShadow = false
	moon.Parent     = moonModel
	moonModel.PrimaryPart = moon

	local glow = Instance.new("PointLight")
	glow.Brightness = 2
	glow.Range      = 80
	glow.Color      = Color3.fromRGB(180, 180, 255)
	glow.Parent     = moon

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.MaxActivationDistance = 120
	clickDetector.Parent = moon

	-- Billboard above the moon
	local billboard = Instance.new("BillboardGui")
	billboard.Size        = UDim2.new(0, 420, 0, 60)
	billboard.StudsOffset = Vector3.new(0, 17, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent      = moon

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size                = UDim2.new(1, 0, 1, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text                = "CLICK THE MOON!"
	titleLabel.TextColor3          = Color3.fromRGB(255, 255, 255)
	titleLabel.TextScaled          = true
	titleLabel.Font                = Enum.Font.GothamBold
	titleLabel.TextStrokeTransparency = 0.6
	titleLabel.Parent              = billboard

	-- Decorative ring around the moon
	local ring = Instance.new("Part")
	ring.Name       = "MoonRing"
	ring.Shape      = Enum.PartType.Cylinder
	ring.Size       = Vector3.new(2, 36, 36)
	ring.Position   = Vector3.new(0, 22, 0)
	ring.Orientation = Vector3.new(0, 0, 90)
	ring.Anchored   = true
	ring.CanCollide = false
	ring.Color      = Color3.fromRGB(80, 80, 180)
	ring.Material   = Enum.Material.Neon
	ring.CastShadow = false
	ring.Transparency = 0.6
	ring.Parent     = moonModel

	-- A few decorative star parts in the scene
	local starPositions = {
		Vector3.new(-80, 15, -60),
		Vector3.new(90, 20, -70),
		Vector3.new(-100, 10, 20),
		Vector3.new(70, 12, 30),
	}
	local starColors = {
		Color3.fromRGB(255, 255, 150),
		Color3.fromRGB(150, 200, 255),
		Color3.fromRGB(255, 150, 150),
		Color3.fromRGB(200, 255, 200),
	}
	for i, pos in ipairs(starPositions) do
		local star = Instance.new("Part")
		star.Shape      = Enum.PartType.Ball
		star.Size       = Vector3.new(6, 6, 6)
		star.Position   = pos
		star.Anchored   = true
		star.CanCollide = false
		star.Color      = starColors[i] or Color3.fromRGB(255, 255, 255)
		star.Material   = Enum.Material.Neon
		star.CastShadow = false
		star.Parent     = Workspace
	end
end

buildWorld()
