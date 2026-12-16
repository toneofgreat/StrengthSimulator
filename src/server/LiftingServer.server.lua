local Players            = game:GetService("Players")
local DataStoreService   = game:GetService("DataStoreService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local RunService         = game:GetService("RunService")
local Workspace          = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("LiftingConfig"))

-- ============================================================
-- REMOTES  (created FIRST so client never gets a nil WaitForChild)
-- ============================================================
local function makeRemote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = ReplicatedStorage
	return r
end

local R = {
	UpdateData        = makeRemote("UpdateData"),
	Lift              = makeRemote("Lift"),
	BuyWeight         = makeRemote("BuyWeight"),
	BuyPet            = makeRemote("BuyPet"),
	EquipPet          = makeRemote("EquipPet"),
	BuyTitle          = makeRemote("BuyTitle"),
	EquipTitle        = makeRemote("EquipTitle"),
	BuyMorph          = makeRemote("BuyMorph"),
	EquipMorph        = makeRemote("EquipMorph"),
	Rebirth           = makeRemote("Rebirth"),
	Ascend            = makeRemote("Ascend"),
	BossUpdate        = makeRemote("BossUpdate"),
	UpdateLeaderboard = makeRemote("UpdateLeaderboard"),
	Notification      = makeRemote("Notification"),
}

-- ============================================================
-- DATASTORES (wrapped so Studio without API Services doesn't crash)
-- ============================================================
local PlayerDS, StrengthLB, TimeLB
local dsOk = pcall(function()
	PlayerDS   = DataStoreService:GetDataStore("LiftingSimulator_Player_v1")
	StrengthLB = DataStoreService:GetOrderedDataStore("LiftingSimulator_Strength_v1")
	TimeLB     = DataStoreService:GetOrderedDataStore("LiftingSimulator_Time_v1")
end)
if not dsOk then
	warn("⚠️ DataStore unavailable — enable 'Allow HTTP Requests' + 'Enable Studio Access to API Services' for saving to work.")
end

-- ============================================================
-- HELPERS
-- ============================================================
local function fmt(n)
	n = math.floor(n or 0)
	if     n >= 1e18 then return string.format("%.2fQT", n/1e18)
	elseif n >= 1e15 then return string.format("%.2fQ",  n/1e15)
	elseif n >= 1e12 then return string.format("%.2fT",  n/1e12)
	elseif n >= 1e9  then return string.format("%.2fB",  n/1e9)
	elseif n >= 1e6  then return string.format("%.2fM",  n/1e6)
	elseif n >= 1e3  then return string.format("%.2fK",  n/1e3)
	else return tostring(n) end
end

local function tFind(t, v)
	for _, x in pairs(t) do if x == v then return true end end
	return false
end

-- ============================================================
-- PLAYER DATA
-- ============================================================
local playerData = {}

local function defaultData()
	return {
		strength      = 0,
		maxStrength   = 0,
		coins         = 0,
		timePlayed    = 0,
		rebirths      = 0,
		ascensions    = 0,
		rebirthMult   = 1,
		ascensionMult = 1,
		currentWeight = 1,
		ownedWeights  = {1},
		equippedPet   = nil,
		ownedPets     = {},
		equippedTitle = "Newbie",
		ownedTitles   = {"Newbie"},
		currentMorph  = "Default",
		ownedMorphs   = {"Default"},
		bossKills     = {},
	}
end

local function loadData(player)
	local data
	local ok, result = pcall(function()
		if not PlayerDS then return nil end
		return PlayerDS:GetAsync("p_"..player.UserId)
	end)
	if ok and result then
		data = result
		local def = defaultData()
		for k, v in pairs(def) do
			if data[k] == nil then data[k] = v end
		end
	else
		data = defaultData()
	end
	data._sessionStart = os.time()
	playerData[player.UserId] = data
	return data
end

local function saveData(player)
	local data = playerData[player.UserId]
	if not data then return end
	local sessionSecs = os.time() - (data._sessionStart or os.time())
	data.timePlayed   = (data.timePlayed or 0) + sessionSecs
	data._sessionStart = os.time()
	if data.strength > (data.maxStrength or 0) then
		data.maxStrength = data.strength
	end
	local toSave = {}
	for k, v in pairs(data) do
		if string.sub(k, 1, 1) ~= "_" then
			toSave[k] = v
		end
	end
	if PlayerDS then pcall(function() PlayerDS:SetAsync("p_"..player.UserId, toSave) end) end
	if StrengthLB and (data.maxStrength or 0) > 0 then
		pcall(function()
			StrengthLB:SetAsync("p_"..player.UserId, math.min(math.floor(data.maxStrength), 2^53-1))
		end)
	end
	if TimeLB and (data.timePlayed or 0) > 0 then
		pcall(function()
			TimeLB:SetAsync("p_"..player.UserId, math.min(math.floor(data.timePlayed), 2^53-1))
		end)
	end
end

local function sendData(player)
	local data = playerData[player.UserId]
	if data then R.UpdateData:FireClient(player, data) end
end

-- ============================================================
-- MULTIPLIER
-- ============================================================
local function getMult(data)
	local petMult = 1
	if data.equippedPet then
		for _, p in pairs(Config.PETS) do
			if p.name == data.equippedPet then
				petMult = 1 + p.mult; break
			end
		end
	end
	return (data.rebirthMult or 1) * (data.ascensionMult or 1) * petMult
end

-- ============================================================
-- MORPH
-- ============================================================
local function applyMorph(player)
	local data = playerData[player.UserId]
	if not data then return end
	local morphData
	for _, m in pairs(Config.MORPHS) do
		if m.name == data.currentMorph then morphData = m; break end
	end
	if not morphData then return end
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local s = morphData.scale
	local function setScale(n, v)
		local sv = hum:FindFirstChild(n)
		if sv then sv.Value = v end
	end
	setScale("BodyDepthScale",  s.z)
	setScale("BodyHeightScale", s.y)
	setScale("BodyWidthScale",  s.x)
	setScale("HeadScale",       math.max(0.8, s.y * 0.85))
	for _, part in pairs(char:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.Color = morphData.bodyColor
		end
	end
end

-- ============================================================
-- EQUIPPED WEIGHT VISUAL
-- ============================================================
local function updateWeightModel(player) --luacheck: ignore
	-- Visuals handled client-side in LiftingClient.client.lua
end

-- ============================================================
-- MAP BUILDING
-- ============================================================
local bossArenaPos = Vector3.new(300, 1, 0)

local function makePart(parent, name, sz, cf, col, mat, canCol, trans)
	local p = Instance.new("Part")
	p.Name        = name or "Part"
	p.Size        = sz
	p.CFrame      = cf
	p.Color       = col or Color3.fromRGB(163,162,165)
	p.Material    = mat or Enum.Material.SmoothPlastic
	p.Anchored    = true
	p.CanCollide  = canCol ~= false
	p.Transparency= trans or 0
	p.TopSurface  = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent      = parent
	return p
end

local function neon(parent, name, sz, cf, col)
	return makePart(parent, name, sz, cf, col, Enum.Material.Neon, false, 0)
end

local function addSurfaceLabel(part, face, text, textCol)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face or Enum.NormalId.Front
	sg.AlwaysOnTop = false
	sg.Parent = part
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.new(1,0,1,0)
	tl.BackgroundTransparency = 1
	tl.Text = text
	tl.TextColor3 = textCol or Color3.fromRGB(255,255,255)
	tl.Font = Enum.Font.GothamBold
	tl.TextScaled = true
	tl.Parent = sg
end

local function makeBench(f, pos)
	makePart(f,"Seat",   Vector3.new(4,0.4,1.2), CFrame.new(pos),                            Color3.fromRGB(40,40,40),   Enum.Material.SmoothPlastic)
	makePart(f,"Back",   Vector3.new(4,0.4,0.8), CFrame.new(pos+Vector3.new(0,0.3,-0.9))*CFrame.Angles(math.rad(-20),0,0), Color3.fromRGB(50,50,50), Enum.Material.SmoothPlastic)
	for _,ox in pairs({1.5,-1.5}) do for _,oz in pairs({0.4,-0.4}) do
		makePart(f,"Leg", Vector3.new(0.2,0.9,0.2), CFrame.new(pos+Vector3.new(ox,-0.65,oz)), Color3.fromRGB(100,100,110), Enum.Material.Metal)
	end end
end

local function makeBarbell(f, pos, plateCol)
	makePart(f,"Bar",    Vector3.new(8,0.3,0.3),  CFrame.new(pos),                            Color3.fromRGB(160,162,170),Enum.Material.Metal)
	for _,ox in pairs({3.5,-3.5}) do
		makePart(f,"Plate",  Vector3.new(0.4,2,2), CFrame.new(pos+Vector3.new(ox,0,0)),       plateCol or Color3.fromRGB(40,40,40), Enum.Material.Metal)
	end
	for _,ox in pairs({2.8,-2.8}) do
		makePart(f,"InnerPl",Vector3.new(0.4,1.5,1.5),CFrame.new(pos+Vector3.new(ox,0,0)),    plateCol or Color3.fromRGB(70,70,70), Enum.Material.Metal)
	end
end

local function makeTreadmill(f, pos)
	makePart(f,"TBase",   Vector3.new(3,0.3,5),   CFrame.new(pos),                             Color3.fromRGB(25,25,25),  Enum.Material.SmoothPlastic)
	makePart(f,"TBelt",   Vector3.new(2.6,0.06,4),CFrame.new(pos+Vector3.new(0,0.18,0)),        Color3.fromRGB(55,55,55),  Enum.Material.SmoothPlastic)
	makePart(f,"TConsole",Vector3.new(2,0.7,0.3), CFrame.new(pos+Vector3.new(0,1.1,-2.1))*CFrame.Angles(math.rad(-30),0,0), Color3.fromRGB(35,35,35), Enum.Material.SmoothPlastic)
	neon(f, "TScreen", Vector3.new(1.2,0.35,0.05), CFrame.new(pos+Vector3.new(0,1.28,-2.2))*CFrame.Angles(math.rad(-30),0,0), Color3.fromRGB(0,200,100))
	for _,ox in pairs({0.9,-0.9}) do
		makePart(f,"THandle",Vector3.new(0.1,1.2,0.1),CFrame.new(pos+Vector3.new(ox,0.9,-1.8)), Color3.fromRGB(80,80,80), Enum.Material.Metal)
	end
end

local function makeRack(f, pos)
	makePart(f,"RBase",Vector3.new(5,0.3,1.5),  CFrame.new(pos),                              Color3.fromRGB(55,55,55),  Enum.Material.Metal)
	makePart(f,"RPole",Vector3.new(0.3,3,0.3),  CFrame.new(pos+Vector3.new(0,1.65,0)),        Color3.fromRGB(110,112,120),Enum.Material.Metal)
	makePart(f,"RArm", Vector3.new(4.4,0.2,0.2),CFrame.new(pos+Vector3.new(0,3.15,0)),        Color3.fromRGB(110,112,120),Enum.Material.Metal)
	local plateColors = {Color3.fromRGB(20,20,20),Color3.fromRGB(190,40,40),Color3.fromRGB(40,40,190),Color3.fromRGB(40,170,40),Color3.fromRGB(200,180,0)}
	for i=1,5 do
		local s = 1.4 - i*0.1
		makePart(f,"RP"..i, Vector3.new(0.3,s*2,s*2), CFrame.new(pos+Vector3.new(-2+i*0.7,3.15,0)), plateColors[i], Enum.Material.Metal)
	end
end

local function makeLiftStation(f, pos, glowCol, label)
	makePart(f,"LBase",  Vector3.new(6,0.3,4),   CFrame.new(pos),                              Color3.fromRGB(25,25,30),  Enum.Material.SmoothPlastic)
	for _,ox in pairs({2.5,-2.5}) do for _,oz in pairs({1.5,-1.5}) do
		makePart(f,"Upright",Vector3.new(0.3,4,0.3),CFrame.new(pos+Vector3.new(ox,2.2,oz)),   Color3.fromRGB(110,112,120),Enum.Material.Metal)
	end end
	makePart(f,"CrossF",Vector3.new(5.5,0.3,0.3),CFrame.new(pos+Vector3.new(0,4.1,-1.5)),    Color3.fromRGB(110,112,120),Enum.Material.Metal)
	makePart(f,"CrossB",Vector3.new(5.5,0.3,0.3),CFrame.new(pos+Vector3.new(0,4.1,1.5)),     Color3.fromRGB(110,112,120),Enum.Material.Metal)
	makeBarbell(f, pos+Vector3.new(0,2.2,0), glowCol)
	neon(f,"ZoneGlow",Vector3.new(6,0.05,4),    CFrame.new(pos+Vector3.new(0,0.2,0)),         glowCol or Color3.fromRGB(100,200,100))
	local sign = makePart(f,"ZoneSign",Vector3.new(4,0.8,0.2),CFrame.new(pos+Vector3.new(0,4.8,-1.5)), Color3.fromRGB(15,15,20))
	addSurfaceLabel(sign, Enum.NormalId.Front, label or "LIFT", glowCol)
end

local function makeLampPost(f, pos)
	makePart(f,"Pole",  Vector3.new(0.4,8,0.4),  CFrame.new(pos+Vector3.new(0,4,0)),           Color3.fromRGB(70,72,80),  Enum.Material.Metal)
	makePart(f,"Arm",   Vector3.new(0.3,0.3,2),  CFrame.new(pos+Vector3.new(0,8.2,0.9)),       Color3.fromRGB(70,72,80),  Enum.Material.Metal)
	neon(f,"Light",     Vector3.new(0.9,0.4,0.9),CFrame.new(pos+Vector3.new(0,8.1,1.9)),       Color3.fromRGB(255,240,180))
end

local function makeTree(f, pos)
	makePart(f,"Trunk",Vector3.new(1,6,1), CFrame.new(pos+Vector3.new(0,3,0)), Color3.fromRGB(100,70,40), Enum.Material.Wood)
	local sizes = {5,4,3}
	local heights = {7,9,10.5}
	for i=1,3 do
		local leaf = Instance.new("Part")
		leaf.Shape  = Enum.PartType.Ball
		leaf.Size   = Vector3.new(sizes[i],sizes[i],sizes[i])
		leaf.CFrame = CFrame.new(pos+Vector3.new(0,heights[i],0))
		leaf.Color  = Color3.fromRGB(30,110+i*10,30)
		leaf.Material = Enum.Material.Grass
		leaf.Anchored = true
		leaf.CanCollide = false
		leaf.TopSurface = Enum.SurfaceType.Smooth
		leaf.BottomSurface = Enum.SurfaceType.Smooth
		leaf.Parent = f
	end
end

local function makePillar(f, pos, h)
	makePart(f,"Pillar",Vector3.new(1.5,h,1.5),   CFrame.new(pos+Vector3.new(0,h/2,0)),       Color3.fromRGB(145,135,125),Enum.Material.SmoothPlastic)
	makePart(f,"PCap",  Vector3.new(2,0.4,2),     CFrame.new(pos+Vector3.new(0,h+0.2,0)),     Color3.fromRGB(100,90,80),  Enum.Material.SmoothPlastic)
end

local function buildMap()
	local map = Instance.new("Folder")
	map.Name = "LiftingSimulatorMap"
	map.Parent = Workspace

	-- ---- GYM SHELL ----
	local GW, GH, GD = 160, 30, 220   -- width, height, depth
	local GX, GY, GZ = 0, 0, 20       -- center position

	-- Floor
	makePart(map,"GymFloor",  Vector3.new(GW,1,GD),   CFrame.new(GX,GY+0.5,GZ),             Color3.fromRGB(48,48,54),  Enum.Material.SmoothPlastic)
	-- Back wall
	makePart(map,"WallBack",  Vector3.new(GW,GH,1),   CFrame.new(GX,GY+GH/2,GZ+GD/2),      Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	-- Side walls
	makePart(map,"WallLeft",  Vector3.new(1,GH,GD),   CFrame.new(GX-GW/2,GY+GH/2,GZ),      Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	makePart(map,"WallRight", Vector3.new(1,GH,GD),   CFrame.new(GX+GW/2,GY+GH/2,GZ),      Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	-- Front walls (with 50-stud entrance gap)
	makePart(map,"FrontL",    Vector3.new(55,GH,1),   CFrame.new(GX-42,GY+GH/2,GZ-GD/2),   Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	makePart(map,"FrontR",    Vector3.new(55,GH,1),   CFrame.new(GX+42,GY+GH/2,GZ-GD/2),   Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	makePart(map,"FrontTop",  Vector3.new(GW,10,1),   CFrame.new(GX,GY+GH-5,GZ-GD/2),      Color3.fromRGB(58,58,68),  Enum.Material.SmoothPlastic)
	-- Ceiling
	makePart(map,"GymCeil",   Vector3.new(GW,1,GD),   CFrame.new(GX,GY+GH,GZ),              Color3.fromRGB(38,38,44),  Enum.Material.SmoothPlastic)

	-- Door-frame neon
	for _,ox in pairs({-25,25}) do
		neon(map,"DoorNeon",Vector3.new(0.4,GH-10,0.4),CFrame.new(GX+ox,GY+(GH-10)/2,GZ-GD/2),Color3.fromRGB(0,200,255))
	end
	neon(map,"DoorNeonTop",Vector3.new(50,0.4,0.4),CFrame.new(GX,GY+GH-10,GZ-GD/2),Color3.fromRGB(0,200,255))

	-- Ceiling lights (neon grid)
	for i=-3,3 do
		neon(map,"CLightX",Vector3.new(GW-4,0.3,0.3),CFrame.new(GX,GY+GH-0.6,GZ+i*28),Color3.fromRGB(255,250,230))
	end
	for i=-5,5 do
		neon(map,"CLightZ",Vector3.new(0.3,0.3,GD-4),CFrame.new(GX+i*14,GY+GH-0.6,GZ),Color3.fromRGB(255,250,230))
	end

	-- Interior pillars
	for _,ix in pairs({-1,0,1}) do
		for iz=-2,2 do
			makePillar(map, Vector3.new(GX+ix*50, GY+1, GZ+iz*35), GH-1)
		end
	end

	-- ---- ZONE CARPETS ----
	local zones = {
		{col=Color3.fromRGB(28,70,28),  z=GZ-GD/2+15, d=28},   -- Spawn (green)
		{col=Color3.fromRGB(28,48,95),  z=GZ-GD/2+50, d=40},   -- Beginner (blue)
		{col=Color3.fromRGB(95,48,18),  z=GZ-GD/2+95, d=40},   -- Intermediate (orange)
		{col=Color3.fromRGB(95,18,18),  z=GZ-GD/2+140,d=40},   -- Advanced (red)
		{col=Color3.fromRGB(55,0,75),   z=GZ-GD/2+178,d=26},   -- God (purple)
	}
	for _,z in pairs(zones) do
		makePart(map,"ZoneCarpet",Vector3.new(GW-6,0.2,z.d),CFrame.new(GX,GY+1.1,z.z),z.col,Enum.Material.Fabric,false)
	end

	-- ---- BEGINNER ZONE (bzZ = center of beginner carpet) ----
	local bzZ = GZ - GD/2 + 50
	for _,ox in pairs({-33,-11,11,33}) do
		makeBench(map, Vector3.new(GX+ox, GY+1.5, bzZ-8))
		makeBarbell(map, Vector3.new(GX+ox, GY+2, bzZ-8), Color3.fromRGB(50,50,50))
	end
	for _,ox in pairs({-22,0,22}) do
		makeTreadmill(map, Vector3.new(GX+ox, GY+1.5, bzZ+8))
	end
	makeRack(map, Vector3.new(GX-62, GY+1.5, bzZ))
	makeRack(map, Vector3.new(GX+62, GY+1.5, bzZ))
	-- Mirror on left wall
	makePart(map,"Mirror", Vector3.new(50,14,0.2), CFrame.new(GX-GW/2+1,GY+8,bzZ), Color3.fromRGB(200,230,255), Enum.Material.Glass, false, 0.1)
	makePart(map,"MirrorF",Vector3.new(50.6,14.6,0.15),CFrame.new(GX-GW/2+1,GY+8,bzZ+0.18),Color3.fromRGB(80,60,40),Enum.Material.SmoothPlastic)
	makeLiftStation(map, Vector3.new(GX, GY+1.5, bzZ+16), Color3.fromRGB(50,210,50), "BEGINNER LIFT")

	-- ---- INTERMEDIATE ZONE ----
	local izZ = GZ - GD/2 + 95
	for _,ox in pairs({-28,0,28}) do
		makeBench(map, Vector3.new(GX+ox, GY+1.5, izZ-10))
		makeBarbell(map, Vector3.new(GX+ox, GY+2, izZ-10), Color3.fromRGB(190,40,40))
	end
	for _,ox in pairs({-22,0,22}) do
		makeTreadmill(map, Vector3.new(GX+ox, GY+1.5, izZ+8))
	end
	makeRack(map, Vector3.new(GX-62, GY+1.5, izZ))
	makeRack(map, Vector3.new(GX+62, GY+1.5, izZ))
	makePart(map,"Mirror2",Vector3.new(50,14,0.2), CFrame.new(GX+GW/2-1,GY+8,izZ), Color3.fromRGB(200,230,255), Enum.Material.Glass, false, 0.1)
	makePart(map,"Mirror2F",Vector3.new(50.6,14.6,0.15),CFrame.new(GX+GW/2-1,GY+8,izZ-0.18),Color3.fromRGB(80,60,40),Enum.Material.SmoothPlastic)
	makeLiftStation(map, Vector3.new(GX, GY+1.5, izZ+16), Color3.fromRGB(255,150,0), "INTERMEDIATE LIFT")

	-- ---- ADVANCED ZONE ----
	local azZ = GZ - GD/2 + 140
	for _,ox in pairs({-28,0,28}) do
		makeBench(map, Vector3.new(GX+ox, GY+1.5, azZ-10))
		makeBarbell(map, Vector3.new(GX+ox, GY+2, azZ-10), Color3.fromRGB(190,0,0))
	end
	-- Pull-up bars
	for _,ox in pairs({-30,0,30}) do
		local p = Vector3.new(GX+ox, GY, azZ+10)
		makePart(map,"PUPoleL",Vector3.new(0.3,5,0.3),CFrame.new(p+Vector3.new(2,2.5,0)),Color3.fromRGB(80,80,80),Enum.Material.Metal)
		makePart(map,"PUPoleR",Vector3.new(0.3,5,0.3),CFrame.new(p+Vector3.new(-2,2.5,0)),Color3.fromRGB(80,80,80),Enum.Material.Metal)
		makePart(map,"PUBar",  Vector3.new(4,0.3,0.3),CFrame.new(p+Vector3.new(0,5,0)),   Color3.fromRGB(120,122,130),Enum.Material.Metal)
	end
	makeRack(map, Vector3.new(GX-62, GY+1.5, azZ))
	makeRack(map, Vector3.new(GX+62, GY+1.5, azZ))
	makeLiftStation(map, Vector3.new(GX, GY+1.5, azZ+16), Color3.fromRGB(255,50,50), "ADVANCED LIFT")

	-- ---- GOD ZONE (raised platform) ----
	local gzZ = GZ - GD/2 + 178
	-- Raised dais
	makePart(map,"GodDais",  Vector3.new(GW-22,2.5,28), CFrame.new(GX,GY+2.25,gzZ+12),  Color3.fromRGB(38,0,58),  Enum.Material.SmoothPlastic)
	-- Stairs up to dais (left side)
	for s=1,5 do
		makePart(map,"GodStair"..s,Vector3.new(14,0.5,2),CFrame.new(GX-GW/2+13,GY+s*0.5-0.25,gzZ+s*1.8),Color3.fromRGB(55,0,75),Enum.Material.SmoothPlastic)
	end
	-- Neon trim around dais
	neon(map,"GodTrimF",  Vector3.new(GW-22,0.3,0.3),CFrame.new(GX,GY+3.6,gzZ),          Color3.fromRGB(180,0,255))
	neon(map,"GodTrimB",  Vector3.new(GW-22,0.3,0.3),CFrame.new(GX,GY+3.6,gzZ+24),       Color3.fromRGB(180,0,255))
	for _,ox in pairs({GW/2-12,-(GW/2-12)}) do
		neon(map,"GodTrimS",Vector3.new(0.3,0.3,28),CFrame.new(GX+ox,GY+3.6,gzZ+12),     Color3.fromRGB(180,0,255))
	end
	-- Extra barbells on the dais
	for _,ox in pairs({-30,0,30}) do
		makeBarbell(map, Vector3.new(GX+ox, GY+4, gzZ+18), Color3.fromRGB(255,200,0))
	end
	makeLiftStation(map, Vector3.new(GX, GY+4, gzZ+8), Color3.fromRGB(180,0,255), "⚡ GOD ZONE ⚡")

	-- ---- TROPHY HALL (side corridor off left wall) ----
	local TX = GX - GW/2 - 22
	makePart(map,"THFloor",Vector3.new(22,1,GD),   CFrame.new(TX,GY+0.5,GZ),              Color3.fromRGB(60,40,20),  Enum.Material.Wood)
	makePart(map,"THWallL",Vector3.new(1,GH,GD),   CFrame.new(TX-11,GY+GH/2,GZ),          Color3.fromRGB(70,50,25),  Enum.Material.Wood)
	makePart(map,"THCeil", Vector3.new(22,1,GD),   CFrame.new(TX,GY+GH,GZ),               Color3.fromRGB(60,40,20),  Enum.Material.Wood)
	neon(map,"THLight",    Vector3.new(0.3,0.3,GD-4),CFrame.new(TX-5,GY+GH-0.6,GZ),      Color3.fromRGB(255,220,100))
	-- Trophy cases
	for i=-5,5 do
		local tp = Vector3.new(TX-6, GY+1, GZ+i*18)
		makePart(map,"TCase",  Vector3.new(2,2.5,2),   CFrame.new(tp+Vector3.new(0,1.25,0)),Color3.fromRGB(50,40,20),  Enum.Material.Wood)
		-- Glass front
		makePart(map,"TGlass", Vector3.new(0.1,2,1.8), CFrame.new(tp+Vector3.new(-1.05,1.25,0)),Color3.fromRGB(200,230,255),Enum.Material.Glass,false,0.3)
		-- Trophy cup inside
		local cup = makePart(map,"TCup",Vector3.new(0.8,1.5,0.8),CFrame.new(tp+Vector3.new(0,1.8,0)),Color3.fromRGB(255,200,0),Enum.Material.Metal)
		-- Neon base under case
		neon(map,"TCaseGlow",Vector3.new(2.2,0.2,2.2),CFrame.new(tp+Vector3.new(0,0.1,0)),Color3.fromRGB(255,180,0))
	end
	-- Connecting door hole in left wall (just absence of wall – we open the wall naturally since it's a separate part)
	-- (No wall placed at the corridor opening)

	-- ---- SPAWN AREA (outside gym) ----
	makePart(map,"SpawnPad",  Vector3.new(100,0.5,70), CFrame.new(GX,GY+0.5,GZ-GD/2-38),  Color3.fromRGB(55,85,40),  Enum.Material.Grass)
	makePart(map,"Path",      Vector3.new(50,0.3,18),  CFrame.new(GX,GY+0.6,GZ-GD/2-12),  Color3.fromRGB(100,90,80), Enum.Material.Concrete)

	-- Welcome arch
	local wSign = makePart(map,"WelcomeSign",Vector3.new(44,6,0.5),CFrame.new(GX,GY+19,GZ-GD/2-2),Color3.fromRGB(15,15,22))
	addSurfaceLabel(wSign, Enum.NormalId.Back, "💪 LIFTING SIMULATOR 💪", Color3.fromRGB(255,200,0))

	-- Arch pillars
	for _,ox in pairs({-22,22}) do
		makePart(map,"ArchPillar",Vector3.new(2,22,2),CFrame.new(GX+ox,GY+11,GZ-GD/2-2),Color3.fromRGB(80,75,70),Enum.Material.SmoothPlastic)
		neon(map,"ArchNeon",Vector3.new(0.3,22,0.3),CFrame.new(GX+ox+0.2,GY+11,GZ-GD/2-2),Color3.fromRGB(0,200,255))
	end

	-- Spawn lamps
	for _,ox in pairs({-18,18}) do
		makeLampPost(map, Vector3.new(GX+ox, GY+0.5, GZ-GD/2-15))
		makeLampPost(map, Vector3.new(GX+ox, GY+0.5, GZ-GD/2-35))
	end

	-- Spawn trees
	for _,tp in pairs({{-35,-62},{35,-62},{-48,-42},{48,-42},{-30,-28},{30,-28}}) do
		makeTree(map, Vector3.new(GX+tp[1], GY+0.5, GZ-GD/2+tp[2]))
	end

	-- Decorative spawn benches
	for _,ox in pairs({-20,20}) do
		makePart(map,"SpawnBench",Vector3.new(4,0.5,1),CFrame.new(GX+ox,GY+1,GZ-GD/2-42),Color3.fromRGB(80,60,40),Enum.Material.Wood)
		makePart(map,"SBLeg",     Vector3.new(0.2,1,0.2),CFrame.new(GX+ox-1.5,GY+0.5,GZ-GD/2-42),Color3.fromRGB(60,50,30),Enum.Material.Wood)
		makePart(map,"SBLeg2",    Vector3.new(0.2,1,0.2),CFrame.new(GX+ox+1.5,GY+0.5,GZ-GD/2-42),Color3.fromRGB(60,50,30),Enum.Material.Wood)
	end

	-- ---- OUTDOOR TREES & ROCKS ----
	local extraTrees = {
		{-110, 30},{110, 30},{-110, -50},{110, -50},
		{-90, 90},{90, 90},{-90, -90},{90, -90},
		{-120, 0},{120, 0},
	}
	for _,tp in pairs(extraTrees) do
		makeTree(map, Vector3.new(tp[1], GY+0.5, tp[2]))
	end
	local rocks = {
		{Vector3.new(-88,0,-80), Vector3.new(4,3,4)},
		{Vector3.new(90,0,-75),  Vector3.new(3,2,5)},
		{Vector3.new(-85,0,90),  Vector3.new(5,2,3)},
		{Vector3.new(90,0,85),   Vector3.new(3,2.5,4)},
	}
	for _,r in pairs(rocks) do
		makePart(map,"Rock",r[2],CFrame.new(r[1]+Vector3.new(0,r[2].Y/2,0)),Color3.fromRGB(108,100,90),Enum.Material.SmoothPlastic)
	end

	-- ---- BOSS ARENA ----
	local AX, AZ, AR = 300, 0, 52    -- arena center, radius
	bossArenaPos = Vector3.new(AX, GY+1, AZ)

	-- Arena floor (dark stone)
	makePart(map,"ArenaFloor",Vector3.new(AR*2,0.5,AR*2),CFrame.new(AX,GY+0.5,AZ),Color3.fromRGB(28,18,18),Enum.Material.SmoothPlastic)

	-- 8 pillars and wall panels around the arena
	for i=0,7 do
		local ang  = (i/8)*math.pi*2
		local nang = ((i+1)/8)*math.pi*2
		local px   = AX + math.cos(ang)*AR
		local pz   = AZ + math.sin(ang)*AR
		makePillar(map, Vector3.new(px,GY+0.5,pz), 16)
		-- Wall panel between pillars
		local mid  = (ang+nang)/2
		local mx   = AX + math.cos(mid)*AR
		local mz   = AZ + math.sin(mid)*AR
		local wp   = makePart(map,"ArenaWall",Vector3.new(38,13,1.5),CFrame.new(mx,GY+7,mz)*CFrame.Angles(0,mid,0),Color3.fromRGB(38,25,25),Enum.Material.SmoothPlastic)
	end

	-- Neon ring on arena floor
	for i=0,15 do
		local ang = (i/16)*math.pi*2
		neon(map,"ArenaNeon",Vector3.new(0.8,0.3,0.8),CFrame.new(AX+math.cos(ang)*AR,GY+0.8,AZ+math.sin(ang)*AR),Color3.fromRGB(255,40,40))
	end

	-- Boss spawn pad (center of arena)
	makePart(map,"BossSpawnPad",Vector3.new(12,0.5,12),CFrame.new(AX,GY+1,AZ),Color3.fromRGB(55,0,0),Enum.Material.SmoothPlastic)
	for _,v in pairs({{1,0},{-1,0},{0,1},{0,-1}}) do
		neon(map,"PadNeon",Vector3.new(v[1]==0 and 0.3 or 12.2, 0.2, v[2]==0 and 0.3 or 12.2),
			CFrame.new(AX+v[1]*6.1,GY+1.3,AZ+v[2]*6.1),Color3.fromRGB(255,0,0))
	end

	-- Arena sign
	local aSign = makePart(map,"ArenaSign",Vector3.new(22,5,0.5),CFrame.new(AX,GY+18,AZ-AR+2),Color3.fromRGB(15,5,5))
	addSurfaceLabel(aSign, Enum.NormalId.Back, "⚔️ BOSS ARENA ⚔️", Color3.fromRGB(255,50,50))

	-- Path from gym to arena
	makePart(map,"ArenaPath",Vector3.new(8,0.3,130),CFrame.new((GX+GW/2+AX)/2,GY+0.6,AZ),Color3.fromRGB(80,60,50),Enum.Material.Cobblestone)
	-- Lamp posts along path
	for i=1,4 do
		makeLampPost(map, Vector3.new(GX+GW/2+i*24,GY+0.5,AZ-6))
		makeLampPost(map, Vector3.new(GX+GW/2+i*24,GY+0.5,AZ+6))
	end

	print("✅ Map built successfully.")
end

-- ============================================================
-- BOSS SYSTEM
-- ============================================================
local bossState = {
	active=false, bossIndex=0, currentHP=0, maxHP=0,
	model=nil, respawnTimer=0,
}

local function spawnBoss(bossIdx)
	if bossState.active then return end
	local bData = Config.BOSSES[bossIdx]
	if not bData then return end

	local pos = bossArenaPos

	local folder = Instance.new("Folder")
	folder.Name = "Boss_" .. bData.name
	folder.Parent = Workspace

	-- Construct boss model from parts
	local body = makePart(folder,"BossBody",Vector3.new(10,14,8), CFrame.new(pos),                        bData.color,Enum.Material.SmoothPlastic)
	            makePart(folder,"BossHead",Vector3.new(8,8,8),    CFrame.new(pos+Vector3.new(0,11,0)),     bData.color,Enum.Material.SmoothPlastic)
	            makePart(folder,"BossArmL",Vector3.new(3,12,3),   CFrame.new(pos+Vector3.new(-7,1,0))*CFrame.Angles(0,0,math.rad(18)), bData.color,Enum.Material.SmoothPlastic)
	            makePart(folder,"BossArmR",Vector3.new(3,12,3),   CFrame.new(pos+Vector3.new(7,1,0))*CFrame.Angles(0,0,math.rad(-18)),bData.color,Enum.Material.SmoothPlastic)
	            makePart(folder,"BossLegL",Vector3.new(4,8,4),    CFrame.new(pos+Vector3.new(-3,-11,0)),   bData.color,Enum.Material.SmoothPlastic)
	            makePart(folder,"BossLegR",Vector3.new(4,8,4),    CFrame.new(pos+Vector3.new(3,-11,0)),    bData.color,Enum.Material.SmoothPlastic)
	-- Glowing eyes
	neon(folder,"EyeL",Vector3.new(1.5,1.5,0.5),CFrame.new(pos+Vector3.new(-2,12,-4)),Color3.fromRGB(255,50,0))
	neon(folder,"EyeR",Vector3.new(1.5,1.5,0.5),CFrame.new(pos+Vector3.new(2,12,-4)), Color3.fromRGB(255,50,0))

	-- Billboard health bar on head
	local head = folder:FindFirstChild("BossHead")
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(0,220,0,34)
		bb.StudsOffset = Vector3.new(0,7,0)
		bb.AlwaysOnTop = false
		bb.Parent = head
		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(1,0,1,0)
		bg.BackgroundColor3 = Color3.fromRGB(15,15,15)
		bg.BorderSizePixel = 2
		bg.Parent = bb
		local bar = Instance.new("Frame")
		bar.Name = "HPBar"
		bar.Size = UDim2.new(1,0,0.55,-4)
		bar.Position = UDim2.new(0,2,0.23,0)
		bar.BackgroundColor3 = Color3.fromRGB(200,50,50)
		bar.BorderSizePixel = 0
		bar.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Name = "HPLabel"
		lbl.Size = UDim2.new(1,0,1,0)
		lbl.BackgroundTransparency = 1
		lbl.Text = bData.name
		lbl.TextColor3 = Color3.fromRGB(255,255,255)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		lbl.Parent = bg
		bossState.worldHPBar   = bar
		bossState.worldHPLabel = lbl
	end

	-- Click detector on the body for attacking
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = 60
	cd.Parent = body

	bossState.active     = true
	bossState.bossIndex  = bossIdx
	bossState.currentHP  = bData.hp
	bossState.maxHP      = bData.hp
	bossState.model      = folder

	-- Broadcast
	R.BossUpdate:FireAllClients({
		active=true, name=bData.name, hp=bData.hp, maxHP=bData.hp,
		reqStrength=bData.reqStrength, desc=bData.desc,
		col={bData.color.R, bData.color.G, bData.color.B},
	})

	cd.MouseClick:Connect(function(player)
		local data = playerData[player.UserId]
		if not data or not bossState.active then return end
		if (data.strength or 0) < bData.reqStrength then
			R.Notification:FireClient(player, "⚠️ Need "..fmt(bData.reqStrength).." Strength!", Color3.fromRGB(255,120,0))
			return
		end
		local dmg = math.max(1, (data.strength or 1) * getMult(data))
		bossState.currentHP = math.max(0, bossState.currentHP - dmg)

		-- Update world health bar
		local pct = bossState.currentHP / bossState.maxHP
		if bossState.worldHPBar then
			bossState.worldHPBar.Size = UDim2.new(math.max(0,pct),0,0.55,-4)
		end
		if bossState.worldHPLabel then
			bossState.worldHPLabel.Text = bData.name.." - "..fmt(bossState.currentHP)
		end

		-- Broadcast HP update
		R.BossUpdate:FireAllClients({
			active=true, name=bData.name,
			hp=bossState.currentHP, maxHP=bossState.maxHP,
		})

		if bossState.currentHP <= 0 then
			bossState.active = false
			if bossState.model then bossState.model:Destroy(); bossState.model=nil end
			R.BossUpdate:FireAllClients({active=false, killed=true, name=bData.name})

			-- Rewards to all players; killer gets the pet
			for _, p in pairs(Players:GetPlayers()) do
				local d = playerData[p.UserId]
				if d then
					d.coins = (d.coins or 0) + bData.coinReward
					if p == player then
						local pn = bData.petReward
						if pn and not tFind(d.ownedPets or {}, pn) then
							if not d.ownedPets then d.ownedPets = {} end
							table.insert(d.ownedPets, pn)
							d.equippedPet = pn
							R.Notification:FireClient(p, "🐾 New pet: "..pn.."!", Color3.fromRGB(255,215,0))
						end
					end
					R.Notification:FireClient(p, "💀 "..bData.name.." defeated! 💰+"..fmt(bData.coinReward), Color3.fromRGB(255,150,0))
					sendData(p)
				end
			end
			bossState.respawnTimer = bData.respawnTime or 300
		end
	end)
end

-- ============================================================
-- PLAYER EVENTS
-- ============================================================
Players.PlayerAdded:Connect(function(player)
	loadData(player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart")
		char:WaitForChild("RightHand", 5)  -- wait up to 5s for R15 hand
		task.wait(0.2)
		applyMorph(player)
		updateWeightModel(player)
	end)
	task.wait(2)
	sendData(player)
end)

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player.UserId] = nil
end)

-- ============================================================
-- REMOTE HANDLERS
-- ============================================================
R.Lift.OnServerEvent:Connect(function(player)
	local data = playerData[player.UserId]
	if not data then return end
	local now = tick()
	if data._lastLift and (now - data._lastLift) < 0.14 then return end
	data._lastLift = now

	local wData = Config.WEIGHTS[data.currentWeight or 1]
	if not wData then return end
	local mult     = getMult(data)
	local gain     = math.floor(wData.gain * mult)
	local coinGain = math.floor(wData.coinReward * mult)

	data.strength = (data.strength or 0) + gain
	data.coins    = (data.coins    or 0) + coinGain
	if data.strength > (data.maxStrength or 0) then
		data.maxStrength = data.strength
	end

	-- Auto-unlock titles
	for _, t in pairs(Config.TITLES) do
		if data.strength >= t.reqStrength and not tFind(data.ownedTitles or {}, t.name) then
			if not data.ownedTitles then data.ownedTitles = {} end
			table.insert(data.ownedTitles, t.name)
			R.Notification:FireClient(player, "🏆 Title unlocked: "..t.name.."!", t.color)
		end
	end
	sendData(player)
end)

R.BuyWeight.OnServerEvent:Connect(function(player, idx)
	local data  = playerData[player.UserId]; if not data then return end
	local wData = Config.WEIGHTS[idx];       if not wData then return end
	local owned = data.ownedWeights or {1}
	if tFind(owned, idx) then
		data.currentWeight = idx; updateWeightModel(player); sendData(player); return
	end
	-- Must unlock next in sequence
	if not tFind(owned, idx-1) and idx ~= 1 then
		R.Notification:FireClient(player, "❌ Unlock the previous weight first!", Color3.fromRGB(255,50,50)); return
	end
	if (data.coins or 0) < wData.price then
		R.Notification:FireClient(player, "❌ Need 💰"..fmt(wData.price).." coins!", Color3.fromRGB(255,50,50)); return
	end
	table.insert(data.ownedWeights, idx)
	data.currentWeight = idx
	updateWeightModel(player)
	R.Notification:FireClient(player, "✅ Equipped: "..wData.name.."!", Color3.fromRGB(0,255,100))
	sendData(player)
end)

R.BuyPet.OnServerEvent:Connect(function(player, petName)
	local data = playerData[player.UserId]; if not data then return end
	local petData
	for _,p in pairs(Config.PETS) do if p.name==petName then petData=p; break end end
	if not petData then return end
	if petData.bossOnly then R.Notification:FireClient(player,"❌ Boss-drop only!",Color3.fromRGB(255,50,50)); return end
	if tFind(data.ownedPets or {}, petName) then R.Notification:FireClient(player,"❌ Already owned!",Color3.fromRGB(255,100,0)); return end
	if (data.coins or 0) < petData.price then R.Notification:FireClient(player,"❌ Need 💰"..fmt(petData.price).." coins!",Color3.fromRGB(255,50,50)); return end
	if not data.ownedPets then data.ownedPets = {} end
	table.insert(data.ownedPets, petName)
	data.equippedPet = petName
	R.Notification:FireClient(player,"🐾 Got: "..petName.."!", Color3.fromRGB(0,255,100))
	sendData(player)
end)

R.EquipPet.OnServerEvent:Connect(function(player, petName)
	local data = playerData[player.UserId]; if not data then return end
	if petName == nil or tFind(data.ownedPets or {}, petName) then
		data.equippedPet = petName; sendData(player)
	end
end)

R.BuyTitle.OnServerEvent:Connect(function(player, titleName)
	local data = playerData[player.UserId]; if not data then return end
	local td
	for _,t in pairs(Config.TITLES) do if t.name==titleName then td=t; break end end
	if not td then return end
	if (data.strength or 0) < td.reqStrength then R.Notification:FireClient(player,"❌ Need "..fmt(td.reqStrength).." str!",Color3.fromRGB(255,100,0)); return end
	if tFind(data.ownedTitles or {}, titleName) then data.equippedTitle=titleName; sendData(player); return end
	if (data.coins or 0) < td.price then R.Notification:FireClient(player,"❌ Need 💰"..fmt(td.price).." coins!",Color3.fromRGB(255,50,50)); return end
	if not data.ownedTitles then data.ownedTitles = {} end
	table.insert(data.ownedTitles, titleName)
	data.equippedTitle = titleName
	R.Notification:FireClient(player,"🏷️ Title: "..titleName.."!", Color3.fromRGB(0,255,100))
	sendData(player)
end)

R.EquipTitle.OnServerEvent:Connect(function(player, titleName)
	local data = playerData[player.UserId]; if not data then return end
	if tFind(data.ownedTitles or {}, titleName) then data.equippedTitle=titleName; sendData(player) end
end)

R.BuyMorph.OnServerEvent:Connect(function(player, morphName)
	local data = playerData[player.UserId]; if not data then return end
	local md
	for _,m in pairs(Config.MORPHS) do if m.name==morphName then md=m; break end end
	if not md then return end
	if (data.maxStrength or 0) < md.reqStrength then R.Notification:FireClient(player,"❌ Need "..fmt(md.reqStrength).." max str!",Color3.fromRGB(255,100,0)); return end
	if tFind(data.ownedMorphs or {}, morphName) then
		data.currentMorph = morphName; applyMorph(player); sendData(player); return
	end
	if (data.coins or 0) < md.price then R.Notification:FireClient(player,"❌ Need 💰"..fmt(md.price).." coins!",Color3.fromRGB(255,50,50)); return end
	if not data.ownedMorphs then data.ownedMorphs = {} end
	table.insert(data.ownedMorphs, morphName)
	data.currentMorph = morphName
	applyMorph(player)
	R.Notification:FireClient(player,"💪 Morph: "..morphName.."!", Color3.fromRGB(0,200,255))
	sendData(player)
end)

R.EquipMorph.OnServerEvent:Connect(function(player, morphName)
	local data = playerData[player.UserId]; if not data then return end
	if tFind(data.ownedMorphs or {}, morphName) then
		data.currentMorph = morphName; applyMorph(player); sendData(player)
	end
end)

R.Rebirth.OnServerEvent:Connect(function(player)
	local data = playerData[player.UserId]; if not data then return end
	local nextIdx  = (data.rebirths or 0) + 1
	local rbData   = Config.REBIRTHS[nextIdx]
	if not rbData then R.Notification:FireClient(player,"⚡ Max rebirths! Ascend!",Color3.fromRGB(255,200,0)); return end
	if (data.strength or 0) < rbData.reqStrength then
		R.Notification:FireClient(player,"❌ Need "..fmt(rbData.reqStrength).." Strength!",Color3.fromRGB(255,50,50)); return
	end
	data.rebirths     = nextIdx
	data.rebirthMult  = (data.rebirthMult or 1) * rbData.mult
	data.strength     = 0
	data.coins        = 0
	data.currentWeight= 1
	data.ownedWeights = {1}
	updateWeightModel(player)
	R.Notification:FireClient(player,"⚡ REBIRTH "..nextIdx.."! "..rbData.name.."! x"..rbData.mult.." mult!", rbData.color)
	sendData(player); saveData(player)
end)

R.Ascend.OnServerEvent:Connect(function(player)
	local data = playerData[player.UserId]; if not data then return end
	local nextIdx = (data.ascensions or 0) + 1
	local aData   = Config.ASCENSIONS[nextIdx]
	if not aData then R.Notification:FireClient(player,"❌ Max ascensions reached!",Color3.fromRGB(255,50,50)); return end
	if (data.rebirths or 0) < aData.reqRebirths then
		R.Notification:FireClient(player,"❌ Need "..aData.reqRebirths.." Rebirths!",Color3.fromRGB(255,50,50)); return
	end
	data.ascensions    = nextIdx
	data.ascensionMult = (data.ascensionMult or 1) * aData.permMult
	data.rebirths      = 0
	data.rebirthMult   = 1
	data.strength      = 0
	data.currentWeight = 1
	data.ownedWeights  = {1}
	updateWeightModel(player)
	R.Notification:FireClient(player,"✨ ASCENSION "..nextIdx.."! "..aData.name.."! x"..aData.permMult.." PERMANENT!", aData.color)
	sendData(player); saveData(player)
end)

-- ============================================================
-- LEADERBOARD
-- ============================================================
local function updateLeaderboards()
	local function getTop50(store)
		if not store then return {} end
		local pages, ok = nil, false
		ok = pcall(function() pages = store:GetSortedAsync(false, 50) end)
		if not ok or not pages then return {} end
		local page = nil
		ok = pcall(function() page = pages:GetCurrentPage() end)
		if not ok or not page then return {} end
		local results = {}
		for _, entry in pairs(page) do
			local uid = tonumber(string.sub(entry.key, 3)) -- strip "p_"
			if uid then table.insert(results, {userId=uid, value=entry.value}) end
		end
		return results
	end
	local strTop  = getTop50(StrengthLB)
	local timeTop = getTop50(TimeLB)
	local function resolve(list)
		local out = {}
		for _, e in pairs(list) do
			local name = "Player_"..e.userId
			pcall(function() name = Players:GetNameFromUserIdAsync(e.userId) end)
			table.insert(out, {name=name, value=e.value})
		end
		return out
	end
	R.UpdateLeaderboard:FireAllClients(resolve(strTop), resolve(timeTop))
end

-- ============================================================
-- MAIN LOOP
-- ============================================================
local lastSave     = tick()
local lastLBUpdate = tick()
local lastBossCheck = tick()

RunService.Heartbeat:Connect(function(dt)
	local now = tick()

	-- Boss respawn
	if not bossState.active then
		bossState.respawnTimer = math.max(0, (bossState.respawnTimer or 0) - dt)
		if bossState.respawnTimer <= 0 and (now - lastBossCheck) > 30 then
			lastBossCheck = now
			-- Pick the highest boss that at least one player can fight
			local highestStr = 0
			for _, p in pairs(Players:GetPlayers()) do
				local d = playerData[p.UserId]
				if d and (d.strength or 0) > highestStr then highestStr = d.strength end
			end
			local toSpawn = 1
			for i = #Config.BOSSES, 1, -1 do
				if highestStr >= Config.BOSSES[i].reqStrength then toSpawn = i; break end
			end
			spawnBoss(toSpawn)
		end
	end

	-- Auto-save every 60s
	if (now - lastSave) > 60 then
		lastSave = now
		for _, p in pairs(Players:GetPlayers()) do saveData(p) end
	end

	-- Leaderboard refresh every 90s
	if (now - lastLBUpdate) > 90 then
		lastLBUpdate = now
		task.spawn(updateLeaderboards)
	end
end)

-- ============================================================
-- INIT
-- ============================================================
buildMap()
task.delay(8,  function() spawnBoss(1) end)
task.delay(6,  updateLeaderboards)
print("💪 Lifting Simulator Server loaded!")

