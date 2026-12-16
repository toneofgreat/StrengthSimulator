-- BugForestServer.server.lua
-- Main server for the Bug Morphing Forest Game

local Players            = game:GetService("Players")
local DataStoreService   = game:GetService("DataStoreService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local TweenService       = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage:WaitForChild("BugForestConfig"))
local rc  = Cfg.rc

-- ============================================================
-- REMOTES
-- ============================================================

local Remotes      = Instance.new("Folder")
Remotes.Name       = "BugForestRemotes"
Remotes.Parent     = ReplicatedStorage

local function mkEvent(n) local r=Instance.new("RemoteEvent");r.Name=n;r.Parent=Remotes;return r end
local function mkFunc(n)  local r=Instance.new("RemoteFunction");r.Name=n;r.Parent=Remotes;return r end

local RE_UpdateHUD     = mkEvent("UpdateHUD")
local RE_UnlockMorph   = mkEvent("UnlockMorph")
local RE_ApplyMorph    = mkEvent("ApplyMorph")
local RE_UseAbility    = mkEvent("UseAbility")
local RE_AbilityFX     = mkEvent("AbilityFX")
local RE_DmgIndicator  = mkEvent("DmgIndicator")
local RE_Notify        = mkEvent("Notify")
local RE_MinigameWarn  = mkEvent("MinigameWarn")
local RE_MinigameStart = mkEvent("MinigameStart")
local RE_MinigameEnd   = mkEvent("MinigameEnd")
local RE_WebShot       = mkEvent("WebShot")
local RE_GrappleHook   = mkEvent("GrappleHook")
local RE_KillFeed      = mkEvent("KillFeed")      -- NEW: scrolling kill feed
local RE_ScreenShake   = mkEvent("ScreenShake")   -- NEW: camera shake on boss hits
local RE_BossHPBar     = mkEvent("BossHPBar")     -- NEW: screen-wide boss HP bar
local RE_MorphAura     = mkEvent("MorphAura")     -- NEW: aura colour when morph changes

local RF_GetData  = mkFunc("GetData")
local RF_GetShop  = mkFunc("GetShop")
local RF_BuyMorph = mkFunc("BuyMorph")

-- ============================================================
-- PLAYER DATA
-- ============================================================

local DataStore  = DataStoreService:GetDataStore(Cfg.DataStoreKey)
local PlayerData = {}

local function loadData(player)
	local ok, data = pcall(function() return DataStore:GetAsync("p_"..player.UserId) end)
	local pd = (ok and data) or Cfg.GetDefaultPlayerData()
	for k, v in pairs(Cfg.GetDefaultPlayerData()) do
		if pd[k] == nil then pd[k] = v end
	end
	PlayerData[player.UserId] = pd
end

local function saveData(player)
	local pd = PlayerData[player.UserId]
	if pd then pcall(function() DataStore:SetAsync("p_"..player.UserId, pd) end) end
end

-- ============================================================
-- FORWARD DECLARATIONS
-- ============================================================

local checkMorphUnlocks
local applyMorph
local dealDamageToNPC
local giveKillRewards

-- ============================================================
-- WORLD
-- ============================================================

local WorldFolder      = Instance.new("Folder")
WorldFolder.Name       = "BugForestWorld"
WorldFolder.Parent     = workspace

-- Ground
local ground        = Instance.new("Part")
ground.Name         = "ForestFloor"
ground.Size         = Vector3.new(700, 4, 700)
ground.Position     = Vector3.new(0, -2, 0)
ground.Anchored     = true
ground.Material     = Enum.Material.Grass
ground.Color        = Color3.fromRGB(58, 98, 38)
ground.Parent       = WorldFolder

-- Rolling border hills
local hillData = {
	{-285,-285,85,26},{285,-285,72,21},{-285,285,92,31},{285,285,78,23},
	{0,-292,62,19},{0,292,66,21},{-292,0,56,17},{292,0,72,23},
	{-205,-205,52,16},{205,205,56,19},{-155,252,46,13},{155,-252,51,15},
	{-252,105,42,11},{252,-105,46,13},{-180,180,48,14},{180,-180,44,12},
}
for _, h in ipairs(hillData) do
	local hill      = Instance.new("Part")
	hill.Shape      = Enum.PartType.Ball
	hill.Size       = Vector3.new(h[3]*2, h[4]*2, h[3]*2)
	hill.Position   = Vector3.new(h[1], h[4]-4, h[2])
	hill.Anchored   = true
	hill.Material   = Enum.Material.Grass
	hill.Color      = Color3.fromRGB(52, 92, 33)
	hill.Parent     = WorldFolder
end

-- ============================================================
-- COLOUR HELPERS
-- ============================================================

local function randColor(base, range)
	range = range or 18
	return rc(base, math.random(-range,range), math.random(-range,range), math.random(-range,range))
end

-- ============================================================
-- FOREST BUILDERS
-- ============================================================

local function newA(model, sz, pos, mat, col)   -- newAnchored shorthand
	local p = Instance.new("Part")
	p.Size = sz; p.Position = pos; p.Anchored = true
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Color    = col or Color3.fromRGB(200,200,200)
	p.Parent   = model
	return p
end

local function buildOakTree(x, z, folder)
	local m = Instance.new("Model"); m.Name="OakTree"; m.Parent=folder
	local h    = math.random(22,44)
	local r    = math.random(12,22)/10
	local tCol = Color3.fromRGB(math.random(68,98), math.random(40,60), math.random(14,28))
	local lCol = Color3.fromRGB(math.random(32,62), math.random(100,138), math.random(18,44))

	local trunk = newA(m, Vector3.new(r*2,h,r*2), Vector3.new(x,h/2-2,z), Enum.Material.Wood, tCol)
	trunk.Name = "Trunk"

	-- Bark ridges
	for i=1,5 do
		local a = i/5*math.pi*2
		local ridge = newA(m, Vector3.new(r*0.28,math.random(3,7),r*0.28),
			Vector3.new(x+math.cos(a)*r*0.92, math.random(3,h-5), z+math.sin(a)*r*0.92),
			Enum.Material.Wood, randColor(tCol,10))
		ridge.CFrame = ridge.CFrame * CFrame.Angles(math.random(-12,12)*math.pi/180, 0, math.random(-8,8)*math.pi/180)
	end

	-- Roots (3-5 segments each)
	for rt=1,math.random(3,5) do
		local a = rt/5*math.pi*2 + math.random()*0.4
		for seg=1,3 do
			local st = seg/3
			local rp = newA(m, Vector3.new(r*(1.1-st*0.7), 0.9-st*0.4, 2.2),
				Vector3.new(x+math.cos(a)*(r+seg*2.2), -1.6+st*0.4, z+math.sin(a)*(r+seg*2.2)),
				Enum.Material.Wood, randColor(tCol,8))
			rp.CFrame = rp.CFrame * CFrame.Angles(0, -a+math.pi/2, 0.18+st*0.14)
		end
	end

	-- Canopy clusters (9 spheres)
	local cy = h - 3
	local cr = math.random(6,11)
	local offsets = {
		{0,0,0,1},{1.6,-2.2,0,.78},{-1.6,-2.2,0,.78},{0,-2.2,1.6,.78},{0,-2.2,-1.6,.78},
		{1.3,1.8,1.3,.72},{-1.3,1.8,-1.3,.72},{1.3,1.8,-1.3,.68},{-1.3,1.8,1.3,.68},
	}
	for _,o in ipairs(offsets) do
		local sz = cr*o[4]*(0.82+math.random()*0.32)
		local leaf = newA(m, Vector3.new(sz,sz*0.78,sz),
			Vector3.new(x+o[1]*1.6, cy+o[2], z+o[3]*1.6),
			Enum.Material.LeafyGrass, randColor(lCol,14))
		leaf.Shape = Enum.PartType.Ball
	end

	-- Hanging moss strands
	if math.random() < 0.32 then
		for s=1,math.random(2,5) do
			newA(m, Vector3.new(0.28,math.random(2,5),0.28),
				Vector3.new(x+math.random(-5,5), cy-math.random(1,4), z+math.random(-5,5)),
				Enum.Material.LeafyGrass, Color3.fromRGB(58,128,48))
		end
	end

	-- Cobweb strands near low branches (atmospheric detail)
	if math.random() < 0.2 then
		for w=1,math.random(2,4) do
			local wa = math.random()*math.pi*2
			local wr = math.random(3,6)
			local web = newA(m, Vector3.new(0.08, 0.08, wr),
				Vector3.new(x+math.cos(wa)*wr*0.5, math.random(4,10), z+math.sin(wa)*wr*0.5),
				Enum.Material.SmoothPlastic, Color3.fromRGB(240,240,230))
			web.Transparency = 0.5
			web.CFrame = web.CFrame * CFrame.Angles(0, -wa, 0)
		end
	end

	m.PrimaryPart = trunk
end

local function buildPineTree(x, z, folder)
	local m = Instance.new("Model"); m.Name="PineTree"; m.Parent=folder
	local h    = math.random(30,56)
	local tCol = Color3.fromRGB(math.random(62,88), math.random(38,54), math.random(13,24))
	local lCol = Color3.fromRGB(math.random(18,44), math.random(78,108), math.random(22,48))

	local trunk = newA(m, Vector3.new(2.6,h,2.6), Vector3.new(x,h/2-2,z), Enum.Material.Wood, tCol)
	trunk.Name = "Trunk"

	local layers = math.random(5,9)
	for l=1,layers do
		local t  = l/layers
		local lr = (1-t*0.72)*math.random(7,12)
		local lh = math.random(3,6)
		local ly = h*0.14 + (h*0.74)*t - 4
		local cone = newA(m, Vector3.new(lr*2,lh,lr*2), Vector3.new(x,ly,z), Enum.Material.LeafyGrass, randColor(lCol,10))
		if l > 1 and math.random() < 0.25 then
			local snow = newA(m, Vector3.new(lr*1.8,0.4,lr*1.8), Vector3.new(x,ly-lh/2-0.2,z), Enum.Material.SmoothPlastic, Color3.fromRGB(230,235,240))
			_ = snow
		end
	end

	local tip = newA(m, Vector3.new(3,3,3), Vector3.new(x,h-2,z), Enum.Material.LeafyGrass, lCol)
	tip.Shape = Enum.PartType.Ball
	m.PrimaryPart = trunk
end

local function buildBirchTree(x, z, folder)
	local m = Instance.new("Model"); m.Name="BirchTree"; m.Parent=folder
	local h    = math.random(18,36)
	local tCol = Color3.fromRGB(215, 208, 192)
	local lCol = Color3.fromRGB(155, 208, 88)

	local trunk = newA(m, Vector3.new(2.2,h,2.2), Vector3.new(x,h/2-2,z), Enum.Material.Wood, tCol)
	trunk.Name = "Trunk"

	for i=1,math.random(4,8) do
		newA(m, Vector3.new(2.4,math.random(4,10)/10,2.4),
			Vector3.new(x,math.random(4,h-6),z), Enum.Material.Wood, Color3.fromRGB(55,48,42))
	end

	for i=1,math.random(6,9) do
		local a   = (i/9)*math.pi*2 + math.random()*0.6
		local dist = math.random(18,34)/10
		local sz   = math.random(6,9)
		local leaf = newA(m, Vector3.new(sz,sz*0.7,sz),
			Vector3.new(x+math.cos(a)*dist, h-2+math.random(-2,3), z+math.sin(a)*dist),
			Enum.Material.LeafyGrass, randColor(lCol,16))
		leaf.Shape = Enum.PartType.Ball
	end

	m.PrimaryPart = trunk
end

local function buildAncientTree(x, z, folder)
	local m = Instance.new("Model"); m.Name="AncientTree"; m.Parent=folder
	local h    = math.random(56,82)
	local r    = math.random(30,40)/10
	local tCol = Color3.fromRGB(48,33,16)
	local lCol = Color3.fromRGB(22,82,22)

	local trunk = newA(m, Vector3.new(r*2,h,r*2), Vector3.new(x,h/2-2,z), Enum.Material.Wood, tCol)
	trunk.Name = "Trunk"

	for rt=1,6 do
		local a = (rt/6)*math.pi*2
		for seg=1,4 do
			local st = seg/4
			local rp = newA(m, Vector3.new(r*(1.18-st*0.82), 1.55-st*0.82, 2.2),
				Vector3.new(x+math.cos(a)*(r+seg*2.6), -1.5+st*0.5, z+math.sin(a)*(r+seg*2.6)),
				Enum.Material.Wood, randColor(tCol,8))
			rp.CFrame = rp.CFrame * CFrame.Angles(0, -a+math.pi/2, 0.2+st*0.16)
		end
	end

	for b=1,math.random(4,7) do
		local a    = math.random()*math.pi*2
		local bh   = h*0.5 + math.random()*h*0.3
		local bLen = math.random(6,12)
		local branch = newA(m, Vector3.new(r*0.4,r*0.4,bLen),
			Vector3.new(x+math.cos(a)*bLen*0.5, bh-2, z+math.sin(a)*bLen*0.5),
			Enum.Material.Wood, randColor(tCol,6))
		branch.CFrame = branch.CFrame * CFrame.Angles(0,-a,0.22)
	end

	local cy = h-8
	for ring=1,3 do
		local count = ring*6
		for i=1,count do
			local a  = (i/count)*math.pi*2
			local rR = ring*6
			local sz = math.random(10,18) - ring*2
			local leaf = newA(m, Vector3.new(sz,sz*0.72,sz),
				Vector3.new(x+math.cos(a)*rR, cy-ring*3+math.random(-2,3), z+math.sin(a)*rR),
				Enum.Material.LeafyGrass, randColor(lCol,14))
			leaf.Shape = Enum.PartType.Ball
		end
	end
	local crown = newA(m, Vector3.new(22,15,22), Vector3.new(x,cy+3,z), Enum.Material.LeafyGrass, lCol)
	crown.Shape = Enum.PartType.Ball

	for k=1,math.random(5,9) do
		local ka = math.random()*math.pi*2
		local kh = math.random(4,h-10)
		newA(m, Vector3.new(r*0.35,math.random(2,5),r*0.35),
			Vector3.new(x+math.cos(ka)*r*0.95, kh-2, z+math.sin(ka)*r*0.95),
			Enum.Material.Wood, randColor(tCol,5))
	end

	-- Ancient tree: large cobweb networks between lower branches
	for w=1,math.random(3,6) do
		local wa = math.random()*math.pi*2
		local wl = math.random(6,14)
		local webPart = newA(m, Vector3.new(0.1,0.1,wl),
			Vector3.new(x+math.cos(wa)*wl*0.5, math.random(5,15), z+math.sin(wa)*wl*0.5),
			Enum.Material.SmoothPlastic, Color3.fromRGB(235,235,222))
		webPart.Transparency = 0.4
		webPart.CFrame = webPart.CFrame * CFrame.Angles(0,-wa,0)
		-- cross thread
		local wa2 = wa + math.pi/2
		local webPart2 = newA(m, Vector3.new(0.1,0.1,wl*0.7),
			Vector3.new(x+math.cos(wa2)*wl*0.35, math.random(5,15), z+math.sin(wa2)*wl*0.35),
			Enum.Material.SmoothPlastic, Color3.fromRGB(235,235,222))
		webPart2.Transparency = 0.5
		webPart2.CFrame = webPart2.CFrame * CFrame.Angles(0,-wa2,0)
	end

	m.PrimaryPart = trunk
end

-- ---- Mushroom ----
local function buildMushroom(x, z, cfg, folder)
	local sc = cfg.MinScale + math.random()*(cfg.MaxScale-cfg.MinScale)
	local m  = Instance.new("Model"); m.Name="Mushroom"; m.Parent=folder
	local stemH = sc*2.5; local capR = sc*3

	local stem = newA(m, Vector3.new(sc*0.78,stemH,sc*0.78), Vector3.new(x,stemH/2-2,z), Enum.Material.SmoothPlastic, cfg.StemColor)
	stem.Name = "Stem"

	-- Gill rings under cap
	for g=1,3 do
		local gr = capR*(0.3+g*0.2)
		local gill = newA(m, Vector3.new(gr*2,sc*0.06,gr*2), Vector3.new(x,stemH-2+capR*0.14,z), Enum.Material.SmoothPlastic, rc(cfg.CapColor,-15,-15,-15))
		gill.Shape = Enum.PartType.Cylinder
		gill.Orientation = Vector3.new(0,0,90)
	end

	local cap = newA(m, Vector3.new(capR*2,capR,capR*2), Vector3.new(x,stemH+capR*0.5-3,z), Enum.Material.SmoothPlastic, cfg.CapColor)
	cap.Shape = Enum.PartType.Ball

	for s=1,math.random(3,8) do
		local sa = math.random()*math.pi*2; local sd = math.random(30,80)/100*capR
		local sp = newA(m, Vector3.new(sc*0.42,sc*0.18,sc*0.42), Vector3.new(x+math.cos(sa)*sd,stemH+capR*0.42-3,z+math.sin(sa)*sd), Enum.Material.SmoothPlastic, Color3.fromRGB(248,248,245))
		sp.Shape = Enum.PartType.Ball
	end

	if cfg.Glowing then
		local light = Instance.new("PointLight")
		light.Color = cfg.GlowColor; light.Range = sc*8; light.Brightness = 2.2
		light.Parent = cap
	end
	m.PrimaryPart = stem
end

-- ---- Rock ----
local function buildRock(x, z, folder)
	local sc   = math.random(8,26)/10
	local rCol = Color3.fromRGB(math.random(88,128),math.random(84,122),math.random(78,112))
	local m    = Instance.new("Model"); m.Name="Rock"; m.Parent=folder

	local mainR = newA(m, Vector3.new(sc*3,sc*2,sc*2.5), Vector3.new(x,sc-2,z), Enum.Material.Rock, rCol)
	mainR.CFrame = CFrame.new(x,sc-2,z)*CFrame.Angles(math.random(-14,14)*math.pi/180,math.random(0,360)*math.pi/180,math.random(-9,9)*math.pi/180)
	mainR.Name = "Rock"

	for _=1,math.random(1,4) do
		local cs = sc*(0.38+math.random()*0.58)
		local chunk = newA(m, Vector3.new(cs*2,cs*1.5,cs*1.8), Vector3.new(x+math.random(-20,20)/10*sc,sc*0.8-2,z+math.random(-20,20)/10*sc), Enum.Material.Rock, randColor(rCol,14))
		chunk.CFrame = chunk.CFrame*CFrame.Angles(math.random(-20,20)*math.pi/180,math.random(0,360)*math.pi/180,math.random(-14,14)*math.pi/180)
	end

	if math.random()<0.42 then
		local moss = newA(m,Vector3.new(sc*2,sc*0.5,sc*2),Vector3.new(x,sc*1.5-2,z),Enum.Material.LeafyGrass,Color3.fromRGB(48,108,38))
		moss.Shape = Enum.PartType.Ball
	end
	if math.random()<0.15 then
		local crystal = newA(m,Vector3.new(sc*0.3,sc*1.2,sc*0.3),Vector3.new(x+math.random(-5,5)/10*sc,sc*1.2-2,z+math.random(-5,5)/10*sc),Enum.Material.Neon,Color3.fromRGB(80,200,255))
		crystal.Transparency = 0.4
	end

	m.PrimaryPart = mainR
end

-- ---- Flower ----
local flowerTypes = {
	{petal=Color3.fromRGB(255,148,200),center=Color3.fromRGB(255,218,48),stem=Color3.fromRGB(68,148,38)},
	{petal=Color3.fromRGB(195,98,255), center=Color3.fromRGB(255,252,98),stem=Color3.fromRGB(58,138,34)},
	{petal=Color3.fromRGB(255,252,98), center=Color3.fromRGB(195,118,18),stem=Color3.fromRGB(63,142,36)},
	{petal=Color3.fromRGB(98,178,255), center=Color3.fromRGB(255,248,198),stem=Color3.fromRGB(68,152,38)},
	{petal=Color3.fromRGB(255,75,75),  center=Color3.fromRGB(255,228,48),stem=Color3.fromRGB(65,145,36)},
	{petal=Color3.fromRGB(255,165,0),  center=Color3.fromRGB(255,240,150),stem=Color3.fromRGB(62,140,35)},
}
local function buildFlower(x, z, folder)
	local ft  = flowerTypes[math.random(#flowerTypes)]
	local sc  = 0.3+math.random()*0.7
	local m   = Instance.new("Model"); m.Name="Flower"; m.Parent=folder
	local stemH = sc*3+0.5
	local stem  = newA(m,Vector3.new(0.14*sc,stemH,0.14*sc),Vector3.new(x,stemH/2-2,z),Enum.Material.Grass,ft.stem)
	stem.Name = "Stem"
	for l=1,math.random(1,3) do
		local lh=stemH*(0.28+l*0.2); local la=math.random()*math.pi*2
		local leaf=newA(m,Vector3.new(sc*0.78,0.14,sc*0.48),Vector3.new(x+math.cos(la)*sc*0.5,lh-2,z+math.sin(la)*sc*0.5),Enum.Material.Grass,ft.stem)
		leaf.CFrame=leaf.CFrame*CFrame.Angles(0.18,la,0.08)
	end
	local pCount=math.random(5,8); local pR=sc*0.58
	for p=1,pCount do
		local a=p/pCount*math.pi*2
		local petal=newA(m,Vector3.new(pR,pR*0.28,pR*1.35),Vector3.new(x+math.cos(a)*pR*0.82,stemH-2+sc*0.3,z+math.sin(a)*pR*0.82),Enum.Material.SmoothPlastic,ft.petal)
		petal.Shape=Enum.PartType.Ball
		petal.CFrame=petal.CFrame*CFrame.Angles(0,-a,0.28)
	end
	local center=newA(m,Vector3.new(pR*0.68,pR*0.48,pR*0.68),Vector3.new(x,stemH-2+sc*0.3,z),Enum.Material.SmoothPlastic,ft.center)
	center.Shape=Enum.PartType.Ball
	m.PrimaryPart = stem
end

-- ---- Fallen Log ----
local function buildFallenLog(x, z, folder)
	local len  = math.random(10,26)
	local rad  = math.random(8,16)/10
	local ang  = math.random()*math.pi*2
	local lCol = Color3.fromRGB(math.random(72,108),math.random(48,72),math.random(18,38))
	local m    = Instance.new("Model"); m.Name="FallenLog"; m.Parent=folder

	local log  = newA(m,Vector3.new(len,rad*2,rad*2),Vector3.new(x,rad*0.68-2,z),Enum.Material.Wood,lCol)
	log.Shape  = Enum.PartType.Cylinder
	log.CFrame = CFrame.new(x,rad*0.68-2,z)*CFrame.Angles(0,ang,math.pi/2)
	log.Name   = "Log"

	for _,side in ipairs({-1,1}) do
		local endC = newA(m,Vector3.new(0.28,rad*1.92,rad*1.92),
			Vector3.new(x+math.cos(ang+math.pi/2)*side*len/2,rad*0.68-2,z+math.sin(ang+math.pi/2)*side*len/2),
			Enum.Material.Wood, rc(lCol,18,12,8))
		endC.Shape=Enum.PartType.Cylinder
		endC.CFrame=endC.CFrame*CFrame.Angles(0,ang,math.pi/2)
	end

	if math.random()<0.52 then
		local moss=newA(m,Vector3.new(len*0.78,0.38,rad*1.45),Vector3.new(x,rad*1.38-2,z),Enum.Material.LeafyGrass,Color3.fromRGB(52,118,42))
		moss.CFrame=CFrame.new(x,rad*1.38-2,z)*CFrame.Angles(0,ang,0)
	end

	for _=1,math.random(0,4) do
		local mOff=math.random(-1,1)*len*0.34
		local mX=x+math.cos(ang+math.pi/2)*mOff
		local mZ=z+math.sin(ang+math.pi/2)*mOff
		newA(m,Vector3.new(0.2,0.45,0.2),Vector3.new(mX,rad*1.5-2,mZ),Enum.Material.SmoothPlastic,Color3.fromRGB(218,208,188))
		local mc2=newA(m,Vector3.new(0.58,0.32,0.58),Vector3.new(mX,rad*1.5-1.52,mZ),Enum.Material.SmoothPlastic,Color3.fromRGB(math.random(145,215),math.random(38,88),math.random(18,58)))
		mc2.Shape=Enum.PartType.Ball
	end
	m.PrimaryPart = log
end

-- ---- Puddle ----
local function buildPuddle(x, z, folder)
	local sz=math.random(9,22)
	local p=Instance.new("Part"); p.Name="Puddle"
	p.Size=Vector3.new(sz,0.18,sz*(0.58+math.random()*0.58))
	p.Position=Vector3.new(x,-1.82,z); p.Anchored=true
	p.Material=Enum.Material.Glass; p.Color=Color3.fromRGB(78,138,178)
	p.Reflectance=0.62; p.Transparency=0.38; p.Parent=folder
	for _=1,math.random(0,4) do
		local lily=Instance.new("Part")
		lily.Size=Vector3.new(2.2,0.18,2.2)
		lily.Position=Vector3.new(x+math.random(-sz/2,sz/2)*0.6,-1.62,z+math.random(-sz/4,sz/4))
		lily.Anchored=true; lily.Material=Enum.Material.Grass; lily.Color=Color3.fromRGB(58,128,48); lily.Parent=folder
		local lf=Instance.new("Part"); lf.Shape=Enum.PartType.Ball
		lf.Size=Vector3.new(0.5,0.25,0.5); lf.Position=lily.Position+Vector3.new(0,0.22,0)
		lf.Anchored=true; lf.CanCollide=false; lf.Material=Enum.Material.SmoothPlastic; lf.Color=Color3.fromRGB(248,248,240); lf.Parent=folder
	end
end

-- ---- Grass ----
local function buildGrassPatch(x, z, folder)
	for _=1,math.random(6,16) do
		local bh=math.random(5,19)/10
		local blade=Instance.new("Part")
		blade.Size=Vector3.new(0.08,bh,0.08)
		blade.Position=Vector3.new(x+math.random(-320,320)/100,bh/2-2,z+math.random(-320,320)/100)
		blade.Anchored=true; blade.Material=Enum.Material.Grass
		blade.Color=Color3.fromRGB(math.random(48,78),math.random(118,168),math.random(28,58))
		blade.CFrame=blade.CFrame*CFrame.Angles(math.random(-14,14)*math.pi/180,math.random(0,360)*math.pi/180,math.random(-12,12)*math.pi/180)
		blade.Parent=folder
	end
end

-- ---- Firefly ----
local function spawnFirefly(x, y, z, folder)
	local ff=Instance.new("Part"); ff.Name="Firefly"
	ff.Size=Vector3.new(0.28,0.28,0.28); ff.Shape=Enum.PartType.Ball
	ff.Position=Vector3.new(x,y,z); ff.Anchored=true; ff.CanCollide=false
	ff.Material=Enum.Material.Neon; ff.Color=Color3.fromRGB(255,255,95); ff.Parent=folder
	local light=Instance.new("PointLight"); light.Color=Color3.fromRGB(195,255,95)
	light.Range=6; light.Brightness=2.2; light.Parent=ff
	local base=Vector3.new(x,y,z); local target=base; local t=math.random()*math.pi*2
	task.spawn(function()
		while ff.Parent do
			t=t+0.02
			if math.random()<0.018 then target=Vector3.new(x+math.random(-9,9),y+math.random(-3,3),z+math.random(-9,9)) end
			ff.Position=ff.Position:Lerp(target,0.012)+Vector3.new(0,math.sin(t*2)*0.018,0)
			light.Brightness=1.6+math.sin(t*3.2)*0.56
			task.wait(0.05)
		end
	end)
end

-- ---- NEW: Ancient stone ruins (atmospheric props around the forest) ----
local function buildStoneRuin(x, z, folder)
	local m   = Instance.new("Model"); m.Name="StoneRuin"; m.Parent=folder
	local col = Color3.fromRGB(math.random(105,135), math.random(100,128), math.random(95,120))

	-- Tumbled stone pillars
	for p=1,math.random(3,6) do
		local pa = p/6*math.pi*2 + math.random()*0.8
		local pr = math.random(4,9)
		local ph = math.random(2,8)
		local pillar = newA(m, Vector3.new(1.5, ph, 1.5),
			Vector3.new(x+math.cos(pa)*pr, ph/2-2, z+math.sin(pa)*pr),
			Enum.Material.Rock, randColor(col,10))
		pillar.CFrame = pillar.CFrame * CFrame.Angles(math.random(-25,25)*math.pi/180, math.random(0,360)*math.pi/180, math.random(-20,20)*math.pi/180)
		-- Vine creeping up pillar
		if math.random()<0.5 then
			for v=1,math.random(2,5) do
				local vine = newA(m, Vector3.new(0.22, math.random(1,3), 0.22),
					Vector3.new(x+math.cos(pa)*pr+math.random(-5,5)/10, v*1.2-2, z+math.sin(pa)*pr+math.random(-5,5)/10),
					Enum.Material.Grass, Color3.fromRGB(48,120,38))
			end
		end
	end

	-- Broken wall segment
	local wallAng = math.random()*math.pi*2
	local wallLen = math.random(5,12)
	local wall = newA(m, Vector3.new(wallLen, math.random(2,4), 1.2),
		Vector3.new(x, math.random(1,3)-2, z),
		Enum.Material.Rock, randColor(col,8))
	wall.CFrame = wall.CFrame * CFrame.Angles(math.random(-8,8)*math.pi/180, wallAng, math.random(-5,5)*math.pi/180)

	-- Moss on everything
	local ruinMoss = newA(m, Vector3.new(wallLen*0.7,0.3,1.5), Vector3.new(x, math.random(1,3)-1.5, z),
		Enum.Material.LeafyGrass, Color3.fromRGB(52,115,42))
	ruinMoss.CFrame = ruinMoss.CFrame * CFrame.Angles(0, wallAng, 0)

	m.PrimaryPart = wall
end

-- ============================================================
-- GENERATE FOREST
-- ============================================================

local function generateForest()
	local cfg  = Cfg.Forest
	local half = cfg.Size/2
	local occ  = {}

	local function taken(x,z,r)
		for _,o in ipairs(occ) do
			local dx,dz = x-o[1], z-o[2]
			if dx*dx+dz*dz < (r+o[3])^2 then return true end
		end
		return false
	end
	local function findPos(r, margin)
		margin = margin or 22
		for _=1,60 do
			local x=math.random(-half+margin, half-margin)
			local z=math.random(-half+margin, half-margin)
			if not taken(x,z,r) then table.insert(occ,{x,z,r}); return x,z end
		end
		return math.random(-half+margin,half-margin), math.random(-half+margin,half-margin)
	end

	-- Trees
	local treeBuilders = {buildOakTree,buildPineTree,buildBirchTree,buildAncientTree}
	local treeWeights  = {40,28,22,10}
	for _=1,cfg.TreeCount do
		local x,z = findPos(9,32)
		local roll=math.random(100); local cum=0; local idx=1
		for i,w in ipairs(treeWeights) do
			cum=cum+w
			if roll<=cum then idx=i; break end
		end
		pcall(treeBuilders[idx], x, z, WorldFolder)
	end

	-- Mushrooms
	for _,mt in ipairs(cfg.MushroomTypes) do
		local count = math.floor(cfg.MushroomCount * mt.Weight / 100)
		for _=1,count do
			local x,z=findPos(2)
			pcall(buildMushroom, x, z, mt, WorldFolder)
		end
	end

	-- Rocks
	for _=1,cfg.RockCount do
		local x,z=findPos(3)
		pcall(buildRock,x,z,WorldFolder)
	end

	-- Flowers
	for _=1,cfg.FlowerCount do
		pcall(buildFlower, math.random(-282,282), math.random(-282,282), WorldFolder)
	end

	-- Fallen logs
	for _=1,cfg.FallenLogCount do
		local x,z=findPos(5)
		pcall(buildFallenLog,x,z,WorldFolder)
	end

	-- Grass
	for _=1,cfg.GrassPatchCount do
		pcall(buildGrassPatch, math.random(-285,285), math.random(-285,285), WorldFolder)
	end

	-- Puddles
	for _=1,cfg.PuddleCount do
		local x,z=findPos(6)
		pcall(buildPuddle,x,z,WorldFolder)
	end

	-- Fireflies
	for _=1,cfg.FireflyCount do
		pcall(spawnFirefly, math.random(-255,255), math.random(2,9), math.random(-255,255), WorldFolder)
	end

	-- NEW: Stone ruins scattered around the forest (adds lore atmosphere)
	for _=1,12 do
		local x,z=findPos(8,40)
		pcall(buildStoneRuin,x,z,WorldFolder)
	end

	-- Spawn clearing
	local clearing=Instance.new("Part"); clearing.Size=Vector3.new(22,0.4,22)
	clearing.Position=Vector3.new(0,-1.82,0); clearing.Anchored=true
	clearing.Material=Enum.Material.Grass; clearing.Color=Color3.fromRGB(68,118,48)
	clearing.Parent=WorldFolder

	local spawn=Instance.new("SpawnLocation"); spawn.Size=Vector3.new(6,1,6)
	spawn.Position=Vector3.new(0,-1,0); spawn.Anchored=true; spawn.Neutral=true
	spawn.Material=Enum.Material.SmoothPlastic; spawn.Color=Color3.fromRGB(255,120,50)
	spawn.Parent=workspace

	-- Frog arena (distinctive mud pit in NW corner)
	local arena=Instance.new("Part"); arena.Size=Vector3.new(90,2,90)
	arena.Position=Vector3.new(-220,-1,-220); arena.Anchored=true
	arena.Material=Enum.Material.Mud; arena.Color=Color3.fromRGB(75,105,48)
	arena.Parent=WorldFolder

	local arenaSign=Instance.new("Part"); arenaSign.Size=Vector3.new(12,8,1)
	arenaSign.Position=Vector3.new(-220,4,-268); arenaSign.Anchored=true
	arenaSign.Material=Enum.Material.Wood; arenaSign.Color=Color3.fromRGB(90,58,25); arenaSign.Parent=WorldFolder
	local sg=Instance.new("SurfaceGui"); sg.Face=Enum.NormalId.Front; sg.Parent=arenaSign
	local sl=Instance.new("TextLabel"); sl.Size=UDim2.new(1,0,1,0); sl.BackgroundTransparency=1
	sl.Text="⚠ DANGER ⚠\nUltimate Frog Territory"; sl.TextColor3=Color3.fromRGB(255,60,0)
	sl.Font=Enum.Font.GothamBold; sl.TextScaled=true; sl.Parent=sg

	for r=1,8 do
		local a=(r/8)*math.pi*2
		pcall(buildRock,-220+math.cos(a)*42,-220+math.sin(a)*42,WorldFolder)
	end
	for _=1,5 do
		pcall(buildPuddle,-220+math.random(-30,30),-220+math.random(-30,30),WorldFolder)
	end

	print("[BugForest] Forest generation complete.")
end

-- ============================================================
-- NPC MODEL BUILDERS
-- ============================================================

local NPCFolder=Instance.new("Folder"); NPCFolder.Name="BugNPCs"; NPCFolder.Parent=workspace

local function addBillboard(rootPart, displayName, nameColor, yOffset)
	local bb=Instance.new("BillboardGui"); bb.Size=UDim2.new(4,0,1.2,0)
	bb.StudsOffset=Vector3.new(0,yOffset or 4,0); bb.AlwaysOnTop=false; bb.Parent=rootPart
	local nl=Instance.new("TextLabel"); nl.Size=UDim2.new(1,0,0.48,0)
	nl.BackgroundTransparency=1; nl.Text=displayName; nl.TextColor3=nameColor
	nl.TextStrokeTransparency=0; nl.Font=Enum.Font.GothamBold; nl.TextScaled=true; nl.Parent=bb
	local bgHP=Instance.new("Frame"); bgHP.Name="HPBar"; bgHP.Size=UDim2.new(1,0,0.38,0)
	bgHP.Position=UDim2.new(0,0,0.55,0); bgHP.BackgroundColor3=Color3.fromRGB(40,40,40)
	bgHP.BorderSizePixel=0; bgHP.Parent=bb
	local fill=Instance.new("Frame"); fill.Name="Fill"; fill.Size=UDim2.new(1,0,1,0)
	fill.BackgroundColor3=Color3.fromRGB(58,200,58); fill.BorderSizePixel=0; fill.Parent=bgHP
end

local function buildBeetleNPC(cfg, parentFolder)
	local m=Instance.new("Model"); m.Name=cfg.Name; m.Parent=parentFolder
	local s=cfg.Scale; local bc=cfg.Color; local ac=cfg.AltColor

	local body=Instance.new("Part"); body.Name="HumanoidRootPart"
	body.Size=Vector3.new(2.6*s,1.55*s,4.1*s); body.Position=Vector3.new(0,1.6*s,0)
	body.Anchored=true; body.Material=Enum.Material.SmoothPlastic; body.Color=bc; body.Parent=m

	local elytra=Instance.new("Part"); elytra.Size=Vector3.new(2.3*s,0.82*s,3.55*s)
	elytra.CFrame=body.CFrame*CFrame.new(0,0.65*s,0.22*s); elytra.Anchored=true
	elytra.Material=Enum.Material.SmoothPlastic; elytra.Color=ac; elytra.Parent=m

	local suture=Instance.new("Part"); suture.Size=Vector3.new(0.1,0.08,3.55*s)
	suture.CFrame=elytra.CFrame*CFrame.new(0,0.46,0); suture.Anchored=true
	suture.Material=Enum.Material.SmoothPlastic; suture.Color=Color3.fromRGB(15,8,3); suture.Parent=m

	local head=Instance.new("Part"); head.Name="Head"
	head.Size=Vector3.new(1.82*s,1.52*s,1.55*s); head.CFrame=body.CFrame*CFrame.new(0,0.12*s,-2.58*s)
	head.Anchored=true; head.Material=Enum.Material.SmoothPlastic; head.Color=bc; head.Parent=m

	for _,sx in ipairs({-0.82,0.82}) do
		local eye=Instance.new("Part"); eye.Shape=Enum.PartType.Ball
		eye.Size=Vector3.new(0.62*s,0.62*s,0.5*s); eye.CFrame=head.CFrame*CFrame.new(sx*s,0.32*s,-0.62*s)
		eye.Anchored=true; eye.Material=Enum.Material.Neon; eye.Color=Color3.fromRGB(28,195,28); eye.Parent=m
	end

	if cfg.IsBoss then
		for _,sx in ipairs({-0.28,0.28}) do
			local horn=Instance.new("Part"); horn.Size=Vector3.new(0.38*s,0.38*s,4.2*s)
			horn.CFrame=head.CFrame*CFrame.new(sx*s,0.78*s,-2.2*s)*CFrame.Angles(-0.32,sx*0.12,0)
			horn.Anchored=true; horn.Material=Enum.Material.SmoothPlastic; horn.Color=rc(ac,25,15,5); horn.Parent=m
		end
	else
		local horn=Instance.new("Part"); horn.Size=Vector3.new(0.42*s,0.42*s,3.2*s)
		horn.CFrame=head.CFrame*CFrame.new(0,0.68*s,-1.85*s)*CFrame.Angles(-0.28,0,0)
		horn.Anchored=true; horn.Material=Enum.Material.SmoothPlastic; horn.Color=rc(ac,22,12,4); horn.Parent=m
	end

	for _,sx in ipairs({-0.52,0.52}) do
		for seg=1,5 do
			local ant=Instance.new("Part"); ant.Size=Vector3.new(0.14*s,0.14*s,0.9*s)
			ant.CFrame=CFrame.new(head.CFrame.X+sx*0.72*s+sx*(seg-1)*0.28*s, head.CFrame.Y+0.82*s+seg*0.28*s, head.CFrame.Z-0.52*s-seg*0.48*s)*CFrame.Angles(0.38-seg*0.08,sx*0.28,sx*0.08)
			ant.Anchored=true; ant.Material=Enum.Material.SmoothPlastic; ant.Color=bc; ant.Parent=m
		end
	end

	for side=-1,1,2 do
		for li=1,3 do
			local lz=(li-2)*1.25*s
			local femur=Instance.new("Part"); femur.Size=Vector3.new(0.28*s,0.28*s,1.85*s)
			femur.CFrame=body.CFrame*CFrame.new(side*1.62*s,-0.32*s,lz)*CFrame.Angles(0,0,side*0.42)
			femur.Anchored=true; femur.Material=Enum.Material.SmoothPlastic; femur.Color=bc; femur.Parent=m
			local tibia=Instance.new("Part"); tibia.Size=Vector3.new(0.22*s,0.22*s,1.55*s)
			tibia.CFrame=femur.CFrame*CFrame.new(side*0.55*s,-0.5*s,0.85*s)*CFrame.Angles(0.28,0,side*0.18)
			tibia.Anchored=true; tibia.Material=Enum.Material.SmoothPlastic; tibia.Color=ac; tibia.Parent=m
			local tarsus=Instance.new("Part"); tarsus.Size=Vector3.new(0.16*s,0.16*s,0.72*s)
			tarsus.CFrame=tibia.CFrame*CFrame.new(side*0.18*s,-0.48*s,0.72*s)*CFrame.Angles(0.38,0,0)
			tarsus.Anchored=true; tarsus.Material=Enum.Material.SmoothPlastic; tarsus.Color=Color3.fromRGB(14,8,3); tarsus.Parent=m
		end
	end

	local pn=Instance.new("Part"); pn.Shape=Enum.PartType.Ball
	pn.Size=Vector3.new(2.1*s,0.9*s,1.8*s); pn.CFrame=body.CFrame*CFrame.new(0,0.78*s,-1.55*s)
	pn.Anchored=true; pn.Material=Enum.Material.SmoothPlastic; pn.Color=bc; pn.Parent=m

	-- Boss: glowing aura under the model
	if cfg.IsBoss then
		local glow=Instance.new("Part"); glow.Shape=Enum.PartType.Ball
		glow.Size=Vector3.new(s*3,s*0.5,s*3); glow.CFrame=body.CFrame*CFrame.new(0,-1.2*s,0)
		glow.Anchored=true; glow.CanCollide=false; glow.Material=Enum.Material.Neon
		glow.Color=Color3.fromRGB(200,150,0); glow.Transparency=0.5; glow.Parent=m
	end

	addBillboard(body, cfg.DisplayName, cfg.IsBoss and Color3.fromRGB(255,200,50) or Color3.fromRGB(200,180,80), 3.5*s)
	m.PrimaryPart=body; return m
end

local function buildSpiderNPC(cfg, parentFolder)
	local m=Instance.new("Model"); m.Name=cfg.Name; m.Parent=parentFolder
	local s=cfg.Scale; local bc=cfg.Color; local ac=cfg.AltColor

	local abdo=Instance.new("Part"); abdo.Shape=Enum.PartType.Ball
	abdo.Size=Vector3.new(2.6*s,2.3*s,3.1*s); abdo.Position=Vector3.new(0,2.1*s,1.6*s)
	abdo.Anchored=true; abdo.Material=Enum.Material.SmoothPlastic; abdo.Color=bc; abdo.Parent=m

	local marking=Instance.new("Part"); marking.Shape=Enum.PartType.Ball
	marking.Size=Vector3.new(1.3*s,0.95*s,2.1*s); marking.CFrame=CFrame.new(0,2.5*s,1.4*s)
	marking.Anchored=true; marking.Material=Enum.Material.SmoothPlastic; marking.Color=rc(bc,35,0,55); marking.Parent=m

	for ss=-1,1,2 do
		local sp=Instance.new("Part"); sp.Size=Vector3.new(0.32*s,0.32*s,0.65*s)
		sp.CFrame=CFrame.new(ss*0.52*s,1.6*s,3.2*s); sp.Anchored=true
		sp.Material=Enum.Material.SmoothPlastic; sp.Color=Color3.fromRGB(22,14,8); sp.Parent=m
	end

	local ceph=Instance.new("Part"); ceph.Name="HumanoidRootPart"; ceph.Shape=Enum.PartType.Ball
	ceph.Size=Vector3.new(2.1*s,1.88*s,2.1*s); ceph.Position=Vector3.new(0,2.1*s,-1.6*s)
	ceph.Anchored=true; ceph.Material=Enum.Material.SmoothPlastic; ceph.Color=rc(bc,18,0,0); ceph.Parent=m

	local eyePos={{-0.52,0.65,-0.94},{0.52,0.65,-0.94},{-0.82,0.32,-0.72},{0.82,0.32,-0.72},{-0.72,0.52,-0.42},{0.72,0.52,-0.42},{-0.48,0.42,0.08},{0.48,0.42,0.08}}
	local eyeC={Color3.fromRGB(255,48,48),Color3.fromRGB(255,98,0),Color3.fromRGB(195,195,0)}
	for i,ep in ipairs(eyePos) do
		local eye=Instance.new("Part"); eye.Shape=Enum.PartType.Ball
		eye.Size=Vector3.new(0.31*s,0.31*s,0.21*s); eye.CFrame=ceph.CFrame*CFrame.new(ep[1]*s,ep[2]*s,ep[3]*s)
		eye.Anchored=true; eye.Material=Enum.Material.Neon; eye.Color=eyeC[((i-1)%3)+1]; eye.Parent=m
	end

	for fx=-1,1,2 do
		local base=Instance.new("Part"); base.Size=Vector3.new(0.38*s,0.38*s,0.62*s)
		base.CFrame=ceph.CFrame*CFrame.new(fx*0.48*s,-0.28*s,-1.12*s)
		base.Anchored=true; base.Material=Enum.Material.SmoothPlastic; base.Color=rc(bc,-8,-4,0); base.Parent=m
		local fang=Instance.new("Part"); fang.Size=Vector3.new(0.18*s,0.85*s,0.18*s)
		fang.CFrame=base.CFrame*CFrame.new(0,-0.52*s,0.18*s)*CFrame.Angles(0.42,0,fx*0.28)
		fang.Anchored=true; fang.Material=Enum.Material.SmoothPlastic; fang.Color=Color3.fromRGB(215,210,195); fang.Parent=m
	end

	for side=-1,1,2 do
		for li=1,4 do
			local lz=(li-2.5)*0.92*s; local lBy=1.65*s
			local coxa=Instance.new("Part"); coxa.Size=Vector3.new(0.28*s,0.28*s,0.62*s)
			coxa.CFrame=CFrame.new(side*1.12*s,lBy,lz)*CFrame.Angles(0,0,side*0.28)
			coxa.Anchored=true; coxa.Material=Enum.Material.SmoothPlastic; coxa.Color=ac; coxa.Parent=m
			local femLen=2.1*s
			local femur=Instance.new("Part"); femur.Size=Vector3.new(0.24*s,0.24*s,femLen)
			femur.CFrame=CFrame.new(side*(1.12+femLen/2*0.68)*s,lBy-0.28*s,lz)*CFrame.Angles(0,0,side*1.18)
			femur.Anchored=true; femur.Material=Enum.Material.SmoothPlastic; femur.Color=ac; femur.Parent=m
			local tibLen=2.3*s
			local tibia=Instance.new("Part"); tibia.Size=Vector3.new(0.19*s,0.19*s,tibLen)
			tibia.CFrame=CFrame.new(side*(1.12+femLen*0.68/s+tibLen*0.38/s)*s,lBy-1.25*s,lz)*CFrame.Angles(0,0,side*0.78)
			tibia.Anchored=true; tibia.Material=Enum.Material.SmoothPlastic; tibia.Color=rc(ac,18,12,0); tibia.Parent=m
			local tarsus=Instance.new("Part"); tarsus.Size=Vector3.new(0.14*s,0.14*s,1.05*s)
			tarsus.CFrame=CFrame.new(side*(1.12+femLen*0.68/s+tibLen*0.78/s)*s,lBy-2.3*s,lz+side*0.18*s)*CFrame.Angles(0.28,0,side*0.28)
			tarsus.Anchored=true; tarsus.Material=Enum.Material.SmoothPlastic; tarsus.Color=Color3.fromRGB(12,8,3); tarsus.Parent=m
		end
	end

	-- Mega spider: pulsing glow eyes
	if cfg.IsBoss then
		local glowOrb=Instance.new("Part"); glowOrb.Shape=Enum.PartType.Ball
		glowOrb.Size=Vector3.new(s*2.5,s*2.5,s*2.5); glowOrb.CFrame=ceph.CFrame
		glowOrb.Anchored=true; glowOrb.CanCollide=false; glowOrb.Material=Enum.Material.Neon
		glowOrb.Color=Color3.fromRGB(115,0,195); glowOrb.Transparency=0.7; glowOrb.Parent=m
	end

	addBillboard(ceph, cfg.DisplayName, cfg.IsBoss and Color3.fromRGB(200,100,255) or Color3.fromRGB(160,120,200), 4.2*s)
	m.PrimaryPart=ceph; return m
end

local function buildFrogNPC(cfg, parentFolder)
	local m=Instance.new("Model"); m.Name=cfg.Name; m.Parent=parentFolder
	local s=cfg.Scale; local bc=cfg.Color; local sc2=cfg.SpotColor; local bel=cfg.BellyColor
	local sp=cfg.SpawnPosition; local px,py,pz=sp.X,sp.Y,sp.Z

	local body=Instance.new("Part"); body.Name="HumanoidRootPart"; body.Shape=Enum.PartType.Ball
	body.Size=Vector3.new(8*s,5.5*s,6.2*s); body.Position=Vector3.new(px,py+3*s,pz)
	body.Anchored=true; body.Material=Enum.Material.SmoothPlastic; body.Color=bc; body.Parent=m

	local belly=Instance.new("Part"); belly.Shape=Enum.PartType.Ball
	belly.Size=Vector3.new(6.5*s,4*s,5*s); belly.CFrame=CFrame.new(px,py+2.5*s,pz+0.5*s)
	belly.Anchored=true; belly.Material=Enum.Material.SmoothPlastic; belly.Color=bel; belly.Parent=m

	for _=1,14 do
		local ssz=math.random(8,22)/10*s; local theta=math.random()*math.pi*2; local phi=math.random()*math.pi
		local spot=Instance.new("Part"); spot.Shape=Enum.PartType.Ball
		spot.Size=Vector3.new(ssz,ssz*0.38,ssz)
		spot.Position=Vector3.new(px+math.sin(phi)*math.cos(theta)*4*s, py+3*s+math.cos(phi)*2.8*s, pz+math.sin(phi)*math.sin(theta)*3.2*s)
		spot.Anchored=true; spot.Material=Enum.Material.SmoothPlastic; spot.Color=sc2; spot.Parent=m
	end

	local head=Instance.new("Part"); head.Name="Head"; head.Shape=Enum.PartType.Ball
	head.Size=Vector3.new(6.2*s,4.1*s,4.2*s); head.Position=Vector3.new(px,py+3*s,pz-4.2*s)
	head.Anchored=true; head.Material=Enum.Material.SmoothPlastic; head.Color=bc; head.Parent=m

	for nx=-1,1,2 do
		local n=Instance.new("Part"); n.Shape=Enum.PartType.Ball
		n.Size=Vector3.new(0.8*s,0.5*s,0.8*s); n.Position=Vector3.new(px+nx*1.2*s,py+4*s,pz-5.8*s)
		n.Anchored=true; n.Material=Enum.Material.SmoothPlastic; n.Color=rc(bc,-15,-10,0); n.Parent=m
	end

	for ex=-1,1,2 do
		local eyeBase=Instance.new("Part"); eyeBase.Shape=Enum.PartType.Ball
		eyeBase.Size=Vector3.new(2.6*s,2.6*s,2.6*s); eyeBase.Position=Vector3.new(px+ex*2.6*s,py+5.5*s,pz-3.2*s)
		eyeBase.Anchored=true; eyeBase.Material=Enum.Material.SmoothPlastic; eyeBase.Color=Color3.fromRGB(255,218,148); eyeBase.Parent=m
		local pupil=Instance.new("Part"); pupil.Shape=Enum.PartType.Ball
		pupil.Size=Vector3.new(1.55*s,1.95*s,1.55*s); pupil.Position=Vector3.new(px+ex*2.6*s,py+5.5*s,pz-4.2*s)
		pupil.Anchored=true; pupil.Material=Enum.Material.Neon; pupil.Color=cfg.EyeColor; pupil.Parent=m
		local slit=Instance.new("Part"); slit.Size=Vector3.new(0.28*s,1.55*s,0.14*s)
		slit.CFrame=CFrame.new(px+ex*2.6*s,py+5.5*s,pz-4.5*s)
		slit.Anchored=true; slit.Material=Enum.Material.SmoothPlastic; slit.Color=Color3.fromRGB(4,2,0); slit.Parent=m
	end

	local mouth=Instance.new("Part"); mouth.Size=Vector3.new(5.2*s,0.35*s,0.35*s)
	mouth.CFrame=CFrame.new(px,py+2.2*s,pz-5.5*s)*CFrame.Angles(0.18,0,0)
	mouth.Anchored=true; mouth.Material=Enum.Material.SmoothPlastic; mouth.Color=Color3.fromRGB(12,6,2); mouth.Parent=m

	local legData={{-3.8,pz-1.5*s,false},{3.8,pz-1.5*s,false},{-4.5,pz+3.5*s,true},{4.5,pz+3.5*s,true}}
	for _,ld in ipairs(legData) do
		local thigh=Instance.new("Part"); thigh.Size=Vector3.new(2.6*s,1.58*s,4.2*s)
		thigh.CFrame=CFrame.new(px+ld[1]*s,py+1.2*s,ld[2])*CFrame.Angles(0,0,ld[1]>0 and 0.28 or -0.28)
		thigh.Anchored=true; thigh.Material=Enum.Material.SmoothPlastic; thigh.Color=rc(bc,-8,-18,0); thigh.Parent=m
		local shin=Instance.new("Part"); shin.Size=Vector3.new(2.1*s,1.25*s,3.65*s)
		shin.CFrame=CFrame.new(px+ld[1]*s*1.22,py+0.38*s,ld[2]+(ld[3] and 3.2 or -3.2)*s)*CFrame.Angles(0,0,ld[1]>0 and 0.18 or -0.18)
		shin.Anchored=true; shin.Material=Enum.Material.SmoothPlastic; shin.Color=rc(bc,8,-8,0); shin.Parent=m
		local foot=Instance.new("Part"); foot.Size=Vector3.new(2.8*s,0.38*s,1.8*s)
		foot.Position=Vector3.new(px+ld[1]*s*1.42,py-0.2*s,ld[2]+(ld[3] and 5.5 or -5.5)*s)
		foot.Anchored=true; foot.Material=Enum.Material.SmoothPlastic; foot.Color=rc(bc,12,8,0); foot.Parent=m
	end

	-- Frog: toxic puddle aura under it
	local aura=Instance.new("Part"); aura.Shape=Enum.PartType.Cylinder
	aura.Size=Vector3.new(0.5,s*10,s*10); aura.CFrame=CFrame.new(px,py-1,pz)*CFrame.Angles(0,0,math.pi/2)
	aura.Anchored=true; aura.CanCollide=false; aura.Material=Enum.Material.Neon
	aura.Color=Color3.fromRGB(80,200,0); aura.Transparency=0.82; aura.Parent=m

	-- World-space boss HP billboard (large)
	local bb=Instance.new("BillboardGui"); bb.Size=UDim2.new(18,0,3.5,0)
	bb.StudsOffset=Vector3.new(0,8*s,0); bb.Parent=body
	local bnl=Instance.new("TextLabel"); bnl.Size=UDim2.new(1,0,0.44,0); bnl.BackgroundTransparency=1
	bnl.Text="☠  ULTIMATE YELLOW SPOTTED FROG  ☠"; bnl.TextColor3=Color3.fromRGB(255,222,0)
	bnl.TextStrokeTransparency=0; bnl.Font=Enum.Font.GothamBold; bnl.TextScaled=true; bnl.Parent=bb
	local bgHP=Instance.new("Frame"); bgHP.Name="HPBar"; bgHP.Size=UDim2.new(1,0,0.36,0)
	bgHP.Position=UDim2.new(0,0,0.55,0); bgHP.BackgroundColor3=Color3.fromRGB(28,28,28); bgHP.BorderSizePixel=0; bgHP.Parent=bb
	local fill=Instance.new("Frame"); fill.Name="Fill"; fill.Size=UDim2.new(1,0,1,0)
	fill.BackgroundColor3=Color3.fromRGB(255,200,0); fill.BorderSizePixel=0; fill.Parent=bgHP

	m.PrimaryPart=body; return m
end

-- ============================================================
-- NPC SYSTEM
-- ============================================================

local ActiveNPCs = {}

local function updateNPCBar(npcData)
	local rp  = npcData.model and npcData.model.PrimaryPart; if not rp then return end
	local bb  = rp:FindFirstChild("BillboardGui"); if not bb then return end
	local hpb = bb:FindFirstChild("HPBar"); if not hpb then return end
	local fill = hpb:FindFirstChild("Fill"); if not fill then return end
	local pct = math.max(0, npcData.currentHp / npcData.maxHp)
	fill.Size = UDim2.new(pct,0,1,0)
	fill.BackgroundColor3 = Color3.fromRGB(math.floor((1-pct)*215), math.floor(pct*195+28), 35)
end

local function spawnNPC(enemyName, position)
	local cfg = Cfg.Enemies[enemyName]; if not cfg then return end
	local model
	if     enemyName=="Beetle" or enemyName=="MegaBeetle" then model=buildBeetleNPC(cfg,NPCFolder)
	elseif enemyName=="SpiderNPC" or enemyName=="MegaSpider" then model=buildSpiderNPC(cfg,NPCFolder)
	elseif enemyName=="UltimateFrog" then model=buildFrogNPC(cfg,NPCFolder) end
	if not model then return end
	local rootPart=model.PrimaryPart; if not rootPart then return end

	-- Move entire model to spawn position, preserving all relative part offsets
	if enemyName ~= "UltimateFrog" then
		local hipY = rootPart.Position.Y
		model:SetPrimaryPartCFrame(CFrame.new(position.X, hipY, position.Z))
	end

	local hum=Instance.new("Humanoid"); hum.MaxHealth=cfg.HP; hum.Health=cfg.HP
	hum.WalkSpeed=cfg.Speed; hum.HipHeight=rootPart.Position.Y
	hum.NameDisplayDistance=0; hum.Parent=model

	for _,p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p ~= rootPart then
			local w=Instance.new("WeldConstraint"); w.Part0=rootPart; w.Part1=p; w.Parent=rootPart
			p.Anchored=false; p.CanCollide=false
		end
	end
	rootPart.Anchored=false; rootPart.CanCollide=true

	local npcData={
		model=model, config=cfg, name=enemyName,
		maxHp=cfg.HP, currentHp=cfg.HP, target=nil,
		lastAttack=0, lastAbility=0, spawnPosition=rootPart.Position, isAlive=true,
	}
	table.insert(ActiveNPCs, npcData)
	return npcData
end

-- ============================================================
-- NPC AI
-- ============================================================

task.spawn(function()
	while true do
		local now=tick()
		for i=#ActiveNPCs,1,-1 do
			local npc=ActiveNPCs[i]
			if not npc.isAlive or not npc.model or not npc.model.Parent then
				table.remove(ActiveNPCs,i); continue
			end
			local rp=npc.model.PrimaryPart
			local hum=npc.model:FindFirstChildOfClass("Humanoid")
			if not rp or not hum or hum.Health<=0 then continue end

			local nearestPl,nearestDist=nil,npc.config.DetectionRange
			for _,pl in ipairs(Players:GetPlayers()) do
				local ch=pl.Character
				if ch then
					local cr=ch:FindFirstChild("HumanoidRootPart")
					if cr then
						local d=(rp.Position-cr.Position).Magnitude
						if d<nearestDist then nearestDist=d; nearestPl=pl end
					end
				end
			end

			if nearestPl and nearestPl.Character then
				npc.target=nearestPl
				local tr=nearestPl.Character:FindFirstChild("HumanoidRootPart")
				if tr then
					hum:MoveTo(tr.Position)
					if nearestDist<=npc.config.AttackRange and now-npc.lastAttack>=1.4 then
						npc.lastAttack=now
						local th=nearestPl.Character:FindFirstChildOfClass("Humanoid")
						if th and th.Health>0 then
							local dmg=npc.config.Damage
							-- Shell shield halves damage
							if nearestPl.Character:GetAttribute("ShellShield") then dmg=dmg*0.5 end
							th:TakeDamage(dmg)
							RE_DmgIndicator:FireClient(nearestPl, math.floor(dmg), false)
						end
					end

					if npc.config.IsBoss and now-npc.lastAbility>=npc.config.AbilityCooldown then
						npc.lastAbility=now
						-- Frog alternates between its two abilities
						npc._abilityToggle = not npc._abilityToggle
						local ab = (npc.config.Ability2 and npc._abilityToggle)
							and npc.config.Ability2
							or npc.config.BossAbility
						RE_ScreenShake:FireAllClients(0.85) -- screen shake on every boss ability

						if ab=="GroundSlam" then
							RE_AbilityFX:FireAllClients("GroundSlam",rp.Position,npc.config.Scale)
							for _,pl2 in ipairs(Players:GetPlayers()) do
								local ch2=pl2.Character
								if ch2 then
									local r2=ch2:FindFirstChild("HumanoidRootPart")
									if r2 and (r2.Position-rp.Position).Magnitude<npc.config.Scale*12 then
										local h2=ch2:FindFirstChildOfClass("Humanoid")
										if h2 then h2:TakeDamage(npc.config.Damage*0.55); r2.AssemblyLinearVelocity=Vector3.new(0,80,0) end
									end
								end
							end
						elseif ab=="WebCocoon" then
							RE_AbilityFX:FireAllClients("WebCocoon",rp.Position,npc.config.Scale)
							for _,pl2 in ipairs(Players:GetPlayers()) do
								local ch2=pl2.Character
								if ch2 then
									local r2=ch2:FindFirstChild("HumanoidRootPart")
									if r2 and (r2.Position-rp.Position).Magnitude<npc.config.Scale*10 then
										local h2=ch2:FindFirstChildOfClass("Humanoid")
										if h2 then h2.WalkSpeed=0; task.delay(5,function() if h2 and h2.Parent then h2.WalkSpeed=16 end end) end
									end
								end
							end
						elseif ab=="TongueSlap" then
							RE_AbilityFX:FireAllClients("TongueSlap",rp.Position,20)
							RE_ScreenShake:FireAllClients(1.5)
							for _,pl2 in ipairs(Players:GetPlayers()) do
								local ch2=pl2.Character
								if ch2 then
									local r2=ch2:FindFirstChild("HumanoidRootPart")
									if r2 and (r2.Position-rp.Position).Magnitude<65 then
										local h2=ch2:FindFirstChildOfClass("Humanoid")
										if h2 then h2:TakeDamage(npc.config.Damage*0.72); r2.AssemblyLinearVelocity=(rp.Position-r2.Position).Unit*85 end
									end
								end
							end
						elseif ab=="ToxicLeap" then
							-- Frog leaps into the air and lands with a toxic shockwave
							RE_AbilityFX:FireAllClients("ToxicLeap",rp.Position,20)
							RE_ScreenShake:FireAllClients(1.2)
							rp.AssemblyLinearVelocity=Vector3.new(
								(nearestPl.Character.HumanoidRootPart.Position.X-rp.Position.X)*0.18,
								120,
								(nearestPl.Character.HumanoidRootPart.Position.Z-rp.Position.Z)*0.18
							)
							task.delay(1.4, function()
								if not npc.isAlive then return end
								local landPos=npc.model.PrimaryPart and npc.model.PrimaryPart.Position or rp.Position
								RE_AbilityFX:FireAllClients("ToxicLeap",landPos,28)
								RE_ScreenShake:FireAllClients(1.8)
								for _,pl2 in ipairs(Players:GetPlayers()) do
									local ch2=pl2.Character
									if ch2 then
										local r2=ch2:FindFirstChild("HumanoidRootPart")
										if r2 and (r2.Position-landPos).Magnitude<38 then
											local h2=ch2:FindFirstChildOfClass("Humanoid")
											if h2 then
												h2:TakeDamage(npc.config.Damage*0.55)
												r2.AssemblyLinearVelocity=Vector3.new(
													(r2.Position.X-landPos.X)*1.8,
													95,
													(r2.Position.Z-landPos.Z)*1.8
												)
											end
										end
									end
								end
							end)
						end

						-- Update screen-wide boss HP bar
						if npc.config.IsWorldBoss then
							RE_BossHPBar:FireAllClients(npc.config.DisplayName, npc.currentHp, npc.maxHp, true)
						end
					end
				end
			else
				npc.target=nil
				if now%5<0.18 then hum:MoveTo(npc.spawnPosition+Vector3.new(math.random(-14,14),0,math.random(-14,14))) end
			end
		end
		task.wait(0.18)
	end
end)

-- ============================================================
-- COMBAT
-- ============================================================

checkMorphUnlocks = function(player)
	local pd=PlayerData[player.UserId]; if not pd then return end
	for morphName,_ in pairs(Cfg.Morphs) do
		if not pd.UnlockedMorphs[morphName] and Cfg.CanUnlock(pd,morphName) then
			pd.UnlockedMorphs[morphName]=true
			RE_UnlockMorph:FireClient(player,morphName)
			RE_Notify:FireClient(player,"🔓 NEW MORPH: "..Cfg.Morphs[morphName].DisplayName.."!",Color3.fromRGB(98,255,148),5)
		end
	end
end

giveKillRewards = function(player, npcData)
	local pd=PlayerData[player.UserId]; if not pd then return end
	local rw=npcData.config.KillRewards
	if rw.BeetleKills     then pd.TotalBeetleKills =(pd.TotalBeetleKills  or 0)+rw.BeetleKills     end
	if rw.MegaBeetleKills then pd.MegaBeetleKills  =(pd.MegaBeetleKills   or 0)+rw.MegaBeetleKills  end
	if rw.SpiderKills     then pd.TotalSpiderKills =(pd.TotalSpiderKills  or 0)+rw.SpiderKills      end
	if rw.MegaSpiderKills then pd.MegaSpiderKills  =(pd.MegaSpiderKills   or 0)+rw.MegaSpiderKills  end
	if rw.UltimateFrogKills then pd.UltimateFrogKills=(pd.UltimateFrogKills or 0)+1 end
	pd.TotalKills=(pd.TotalKills or 0)+1
	checkMorphUnlocks(player)
	RE_UpdateHUD:FireClient(player,pd)
end

-- NEW: animated death (shrink + fade) then respawn
local function npcDeathAnimation(npcData, attacker)
	local model=npcData.model; if not model then return end
	-- Fire kill feed to all clients
	RE_KillFeed:FireAllClients(
		attacker and attacker.Name or "A bug",
		npcData.config.DisplayName,
		npcData.config.IsBoss
	)
	-- Shrink and fade all parts
	task.spawn(function()
		local parts={}
		for _,p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then table.insert(parts,p) end
		end
		local info=TweenInfo.new(1.1, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _,p in ipairs(parts) do
			local goal={Transparency=1, Size=p.Size*0.05}
			TweenService:Create(p,info,goal):Play()
		end
		task.wait(1.2)
		if model.Parent then model:Destroy() end
	end)
end

dealDamageToNPC = function(npcData, damage, attacker)
	if not npcData.isAlive then return end
	npcData.currentHp=npcData.currentHp-damage
	updateNPCBar(npcData)
	if attacker then RE_DmgIndicator:FireClient(attacker,math.floor(damage),true) end

	if npcData.currentHp<=0 then
		npcData.isAlive=false
		RE_AbilityFX:FireAllClients("EnemyDeath",npcData.model.PrimaryPart.Position,npcData.config.Scale)
		npcDeathAnimation(npcData, attacker)

		if attacker then giveKillRewards(attacker,npcData) end

		if npcData.config.IsBoss then
			RE_Notify:FireAllClients("BOSS DEFEATED: "..npcData.config.DisplayName..(attacker and " by "..attacker.Name or ""),Color3.fromRGB(255,215,0),7)
			RE_BossHPBar:FireAllClients(npcData.config.DisplayName,0,npcData.maxHp,false)
		end

		local spawnPos=npcData.spawnPosition; local enemyName=npcData.name; local rt=npcData.config.RespawnTime
		task.delay(rt,function()
			if enemyName=="UltimateFrog" then
				pcall(spawnNPC,enemyName,Cfg.Enemies.UltimateFrog.SpawnPosition)
				RE_BossHPBar:FireAllClients(npcData.config.DisplayName,Cfg.Enemies.UltimateFrog.HP,Cfg.Enemies.UltimateFrog.HP,true)
			else
				pcall(spawnNPC,enemyName,spawnPos)
			end
		end)
	else
		local hum=npcData.model:FindFirstChildOfClass("Humanoid")
		if hum then hum.Health=math.max(0,npcData.currentHp) end
	end
end

-- ============================================================
-- ABILITY HANDLING
-- ============================================================

RE_UseAbility.OnServerEvent:Connect(function(player, abilityName, targetPosition, targetModel)
	local pd=PlayerData[player.UserId]; if not pd then return end
	local mc=Cfg.Morphs[pd.CurrentMorph]; if not mc then return end
	local baseDmg=mc.Damage

	local npcHit
	if targetModel then
		for _,npc in ipairs(ActiveNPCs) do
			if npc.model==targetModel and npc.isAlive then npcHit=npc; break end
		end
	end

	if abilityName=="BasicAttack" then
		if npcHit then dealDamageToNPC(npcHit,baseDmg,player) end

	elseif abilityName=="HornCharge" then
		if npcHit then dealDamageToNPC(npcHit,baseDmg*3,player) end
		RE_AbilityFX:FireAllClients("HornCharge",targetPosition,mc.Scale)

	elseif abilityName=="VenomBite" then
		if npcHit then
			dealDamageToNPC(npcHit,baseDmg*0.5,player)
			local dps=mc.Ability.DotDps or 8
			task.spawn(function() for _=1,12 do task.wait(1) if npcHit.isAlive then dealDamageToNPC(npcHit,dps,player) end end end)
		end
		RE_AbilityFX:FireAllClients("VenomBite",targetPosition,mc.Scale)

	elseif abilityName=="VenomSting" then
		if npcHit then
			dealDamageToNPC(npcHit,baseDmg*5,player)
			local dps=mc.Ability.DotDps or 15
			task.spawn(function() for _=1,15 do task.wait(1) if npcHit.isAlive then dealDamageToNPC(npcHit,dps,player) end end end)
		end
		RE_AbilityFX:FireAllClients("VenomSting",targetPosition,mc.Scale)

	elseif abilityName=="WebTrap" then
		if npcHit then
			local hum2=npcHit.model:FindFirstChildOfClass("Humanoid")
			if hum2 then hum2.WalkSpeed=0; task.delay(mc.Ability.Duration or 8,function() if hum2 and hum2.Parent then hum2.WalkSpeed=npcHit.config.Speed end end) end
		end
		RE_AbilityFX:FireAllClients("WebTrap",targetPosition,mc.Scale)

	elseif abilityName=="SwarmCall" then
		local pos=player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position
		if pos then
			RE_AbilityFX:FireAllClients("SwarmCall",pos,5)
			task.spawn(function()
				for _=1,30 do task.wait(0.5)
					for _,npc in ipairs(ActiveNPCs) do
						if npc.isAlive and npc.model.PrimaryPart and (npc.model.PrimaryPart.Position-pos).Magnitude<=26 then
							dealDamageToNPC(npc,baseDmg*0.28,player)
						end
					end
				end
			end)
		end

	elseif abilityName=="PollenStorm" and targetPosition then
		RE_AbilityFX:FireAllClients("PollenStorm",targetPosition,20)
		for _,npc in ipairs(ActiveNPCs) do
			if npc.isAlive and npc.model.PrimaryPart and (npc.model.PrimaryPart.Position-targetPosition).Magnitude<=20 then
				dealDamageToNPC(npc,baseDmg*2.2,player)
				local h2=npc.model:FindFirstChildOfClass("Humanoid")
				if h2 then local os=npc.config.Speed; h2.WalkSpeed=os*(mc.Ability.SlowFactor or 0.4)
					task.delay(mc.Ability.Duration or 5,function() if h2 and h2.Parent then h2.WalkSpeed=os end end) end
			end
		end

	elseif abilityName=="Earthquake" and targetPosition then
		RE_AbilityFX:FireAllClients("Earthquake",targetPosition,15)
		RE_ScreenShake:FireAllClients(0.6)
		for _,npc in ipairs(ActiveNPCs) do
			if npc.isAlive and npc.model.PrimaryPart and (npc.model.PrimaryPart.Position-targetPosition).Magnitude<=16 then
				dealDamageToNPC(npc,baseDmg*1.55,player)
				npc.model.PrimaryPart.AssemblyLinearVelocity=Vector3.new(0,55,0)
			end
		end

	elseif abilityName=="ShellShield" then
		local char=player.Character
		if char then char:SetAttribute("ShellShield",true); task.delay(6,function() if char then char:SetAttribute("ShellShield",false) end end) end
		RE_AbilityFX:FireAllClients("ShellShield",player.Character and player.Character.HumanoidRootPart and player.Character.HumanoidRootPart.Position or Vector3.new(),1)

	elseif abilityName=="SprintBurst" then
		local char=player.Character
		if char then local hum=char:FindFirstChildOfClass("Humanoid")
			if hum then local os=hum.WalkSpeed; hum.WalkSpeed=os*1.5; task.delay(5,function() if hum and hum.Parent then hum.WalkSpeed=os end end) end end

	elseif abilityName=="RegenAura" then
		local char=player.Character
		if char then local hum=char:FindFirstChildOfClass("Humanoid")
			if hum then task.spawn(function() for _=1,8 do task.wait(1) if hum and hum.Parent then hum.Health=math.min(hum.MaxHealth,hum.Health+hum.MaxHealth*0.05) end end end) end end

	elseif abilityName=="Leap" then
		local char=player.Character
		if char then local rp=char:FindFirstChild("HumanoidRootPart")
			if rp then rp.AssemblyLinearVelocity=Vector3.new(rp.AssemblyLinearVelocity.X,120,rp.AssemblyLinearVelocity.Z) end end
	end
end)

RE_WebShot.OnServerEvent:Connect(function(player, targetModel)
	for _,npc in ipairs(ActiveNPCs) do
		if npc.model==targetModel and npc.isAlive then
			local hum=npc.model:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed=0; task.delay(12,function() if hum and hum.Parent then hum.WalkSpeed=npc.config.Speed end end) end
			RE_AbilityFX:FireAllClients("WebShot",npc.model.PrimaryPart.Position,1); break
		end
	end
end)

RE_GrappleHook.OnServerEvent:Connect(function(player, targetPos)
	local char=player.Character; if not char then return end
	local rp=char:FindFirstChild("HumanoidRootPart"); if not rp then return end
	local dir=(targetPos-rp.Position).Unit
	local dist=math.min((targetPos-rp.Position).Magnitude,80)
	rp.CFrame=CFrame.new(rp.Position+dir*dist)*CFrame.Angles(0,math.atan2(dir.X,dir.Z),0)
end)

-- ============================================================
-- MORPH VISUALS  (builds bug body parts on player character)
-- ============================================================

local MORPH_SCALES = {
	Ladybug=0.88, Beetle=1.05, Centipede=1.0, Spider=1.15,
	Bee=1.15, Butterfly=1.1, Wasp=1.2, WebSpider=1.35,
}

local function weldTo(part, target, folder)
	part.Anchored=false; part.CanCollide=false; part.CastShadow=false
	local w=Instance.new("WeldConstraint"); w.Part0=target; w.Part1=part; w.Parent=part
	part.Parent=folder
end

local function ap(sz, cf, col, mat, trans)
	local p=Instance.new("Part"); p.Size=sz; p.CFrame=cf
	p.Material=mat or Enum.Material.SmoothPlastic; p.Color=col
	p.Transparency=trans or 0; p.CanCollide=false; p.CastShadow=false
	return p
end

local function buildMorphVisuals(char, mc)
	-- Clear old visuals
	local old=char:FindFirstChild("_MorphVis"); if old then old:Destroy() end
	local folder=Instance.new("Folder"); folder.Name="_MorphVis"; folder.Parent=char

	local torso=char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	local head =char:FindFirstChild("Head")
	local hum  =char:FindFirstChildOfClass("Humanoid")
	if not torso or not head then return end

	-- Recolour base character
	for _,p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then
			if p.Name=="Torso" or p.Name=="UpperTorso" or p.Name=="LowerTorso" then
				p.Color=mc.Color
			elseif p.Name=="Head" then
				p.Color=mc.Color
			else
				p.Color=mc.AltColor or mc.Color
			end
		end
	end

	-- Scale body
	if hum then
		pcall(function()
			local desc=hum:GetAppliedDescription()
			local s=MORPH_SCALES[mc.Name] or 1.0
			desc.BodyDepthScale=s; desc.BodyHeightScale=s
			desc.BodyWidthScale=s; desc.HeadScale=s
			hum:ApplyDescription(desc)
		end)
	end

	local c=mc.Color; local a=mc.AltColor or mc.Color
	local n=mc.Name

	if n=="Ladybug" then
		-- Spots on back
		for i=1,6 do
			local ang=i/6*math.pi*2
			local spot=ap(Vector3.new(0.38,0.22,0.38),
				torso.CFrame*CFrame.new(math.cos(ang)*0.42,0.25,-0.52+math.sin(ang)*0.18),
				Color3.fromRGB(8,8,8)); spot.Shape=Enum.PartType.Ball; weldTo(spot,torso,folder)
		end
		-- Elytra split line
		local line=ap(Vector3.new(0.08,0.88,0.06),torso.CFrame*CFrame.new(0,0.05,-0.52),Color3.fromRGB(8,8,8))
		weldTo(line,torso,folder)
		-- Antennae
		for _,sx in ipairs({-1,1}) do
			local ant=ap(Vector3.new(0.09,0.55,0.09),head.CFrame*CFrame.new(sx*0.18,0.52,-0.05)*CFrame.Angles(-0.2,0,sx*0.18),Color3.fromRGB(8,8,8))
			weldTo(ant,head,folder)
			local tip=ap(Vector3.new(0.14,0.14,0.14),head.CFrame*CFrame.new(sx*0.2,0.82,-0.05),Color3.fromRGB(8,8,8))
			tip.Shape=Enum.PartType.Ball; weldTo(tip,head,folder)
		end

	elseif n=="Beetle" then
		-- Single central horn
		local horn=ap(Vector3.new(0.28,1.1,0.28),head.CFrame*CFrame.new(0,0.72,-0.28)*CFrame.Angles(-0.38,0,0),a)
		weldTo(horn,head,folder)
		local htip=ap(Vector3.new(0.18,0.18,0.18),head.CFrame*CFrame.new(0,1.18,-0.55),a)
		htip.Shape=Enum.PartType.Ball; weldTo(htip,head,folder)
		-- Elytra halves
		for _,sx in ipairs({-1,1}) do
			local el=ap(Vector3.new(0.6,0.18,0.95),torso.CFrame*CFrame.new(sx*0.36,0.08,-0.5),a)
			el.Shape=Enum.PartType.Ball; weldTo(el,torso,folder)
		end
		-- Pronotum (shield between head and elytra)
		local pn=ap(Vector3.new(1.05,0.16,0.65),torso.CFrame*CFrame.new(0,0.08,-0.18),a)
		pn.Shape=Enum.PartType.Ball; weldTo(pn,torso,folder)

	elseif n=="Centipede" then
		-- Segmented body effect via stripes
		for i=1,5 do
			local seg=ap(Vector3.new(1.08,0.18,1.08),torso.CFrame*CFrame.new(0,-0.55+i*0.22,0),
				i%2==0 and a or c)
			weldTo(seg,torso,folder)
		end
		-- Many legs (3 per side)
		for i=1,3 do
			for _,sx in ipairs({-1,1}) do
				local leg=ap(Vector3.new(0.82,0.1,0.1),
					torso.CFrame*CFrame.new(sx*0.65,-0.28+(i-2)*0.32,0.12)*CFrame.Angles(0,0,sx*0.5),c)
				weldTo(leg,torso,folder)
			end
		end
		for _,sx in ipairs({-1,1}) do
			local ant=ap(Vector3.new(0.08,0.7,0.08),head.CFrame*CFrame.new(sx*0.18,0.48,-0.08)*CFrame.Angles(-0.18,0,sx*0.12),c)
			weldTo(ant,head,folder)
		end

	elseif n=="Spider" then
		-- Large abdomen
		local abdo=ap(Vector3.new(1.5,1.28,1.75),torso.CFrame*CFrame.new(0,0.08,0.98),c)
		abdo.Shape=Enum.PartType.Ball; weldTo(abdo,torso,folder)
		local mark=ap(Vector3.new(0.65,0.5,1.1),torso.CFrame*CFrame.new(0,0.18,0.88),Color3.fromRGB(195,0,0))
		mark.Shape=Enum.PartType.Ball; weldTo(mark,torso,folder)
		-- 4 extra legs per side
		for i=1,2 do
			for _,sx in ipairs({-1,1}) do
				local femur=ap(Vector3.new(1.1,0.14,0.14),
					torso.CFrame*CFrame.new(sx*0.72,-0.1+(i-1)*0.35,0.12)*CFrame.Angles(0,0,sx*0.55),a)
				weldTo(femur,torso,folder)
				local tibia=ap(Vector3.new(0.9,0.1,0.1),
					torso.CFrame*CFrame.new(sx*1.28,-0.45+(i-1)*0.35,0.18)*CFrame.Angles(0,0,sx*1.1),a)
				weldTo(tibia,torso,folder)
			end
		end
		-- Chelicerae
		for _,sx in ipairs({-1,1}) do
			local ch=ap(Vector3.new(0.14,0.5,0.14),head.CFrame*CFrame.new(sx*0.22,-0.55,-0.48)*CFrame.Angles(0.38,0,sx*0.15),Color3.fromRGB(210,200,185))
			weldTo(ch,head,folder)
		end

	elseif n=="Bee" then
		-- Black/yellow stripes on torso
		for i=1,3 do
			local stripe=ap(Vector3.new(1.04,0.21,1.04),torso.CFrame*CFrame.new(0,-0.42+i*0.28,0),Color3.fromRGB(8,8,8))
			weldTo(stripe,torso,folder)
		end
		-- Wings (2 per side, glass)
		for wi=1,2 do
			for _,sx in ipairs({-1,1}) do
				local wing=ap(Vector3.new(1.2-wi*0.2,0.05,0.75-wi*0.1),
					torso.CFrame*CFrame.new(sx*0.8,0.32-wi*0.12,-0.05+wi*0.1)*CFrame.Angles(0,sx*0.25,sx*0.28),
					Color3.fromRGB(218,224,255),Enum.Material.Glass,0.38)
				weldTo(wing,torso,folder)
			end
		end
		-- Stinger
		local st=ap(Vector3.new(0.14,0.52,0.14),torso.CFrame*CFrame.new(0,-0.58,0.65)*CFrame.Angles(-0.45,0,0),Color3.fromRGB(185,145,15))
		weldTo(st,torso,folder)
		-- Antennae
		for _,sx in ipairs({-1,1}) do
			local ant=ap(Vector3.new(0.08,0.6,0.08),head.CFrame*CFrame.new(sx*0.18,0.5,-0.08)*CFrame.Angles(-0.18,0,sx*0.14),Color3.fromRGB(8,8,8))
			weldTo(ant,head,folder)
			local tip=ap(Vector3.new(0.16,0.16,0.16),head.CFrame*CFrame.new(sx*0.2,0.8,-0.1),Color3.fromRGB(8,8,8))
			tip.Shape=Enum.PartType.Ball; weldTo(tip,head,folder)
		end

	elseif n=="Butterfly" then
		-- 4 large neon wings
		local wingShapes={
			{sx=-1,wi=1,sz=Vector3.new(1.85,0.06,1.45),off=Vector3.new(-1.15,0.32,0),rot=CFrame.Angles(0,-0.1,-0.22)},
			{sx= 1,wi=1,sz=Vector3.new(1.85,0.06,1.45),off=Vector3.new( 1.15,0.32,0),rot=CFrame.Angles(0, 0.1, 0.22)},
			{sx=-1,wi=2,sz=Vector3.new(1.35,0.06,1.08),off=Vector3.new(-0.98,-0.32,0.08),rot=CFrame.Angles(0,-0.22,-0.38)},
			{sx= 1,wi=2,sz=Vector3.new(1.35,0.06,1.08),off=Vector3.new( 0.98,-0.32,0.08),rot=CFrame.Angles(0, 0.22, 0.38)},
		}
		local wingCols={c,c,a,a}
		for i,w in ipairs(wingShapes) do
			local wing=ap(w.sz,torso.CFrame*CFrame.new(w.off.X,w.off.Y,w.off.Z)*w.rot,wingCols[i],Enum.Material.Neon,0.2)
			weldTo(wing,torso,folder)
		end
		for _,sx in ipairs({-1,1}) do
			local ant=ap(Vector3.new(0.08,0.68,0.08),head.CFrame*CFrame.new(sx*0.18,0.5,-0.08)*CFrame.Angles(-0.15,0,sx*0.12),Color3.fromRGB(8,8,8))
			weldTo(ant,head,folder)
			local tip=ap(Vector3.new(0.18,0.18,0.18),head.CFrame*CFrame.new(sx*0.2,0.78,-0.1),c)
			tip.Shape=Enum.PartType.Ball; weldTo(tip,head,folder)
		end

	elseif n=="Wasp" then
		-- Yellow/black stripes
		for i=1,4 do
			local stripe=ap(Vector3.new(1.04,0.2,1.04),torso.CFrame*CFrame.new(0,-0.5+i*0.25,0),
				i%2==0 and Color3.fromRGB(8,8,8) or c)
			weldTo(stripe,torso,folder)
		end
		-- Narrow waist
		local waist=ap(Vector3.new(0.68,0.35,0.68),torso.CFrame*CFrame.new(0,-0.05,0.55),Color3.fromRGB(8,8,8))
		waist.Shape=Enum.PartType.Ball; weldTo(waist,torso,folder)
		-- Pointed abdomen
		local abd=ap(Vector3.new(0.82,1.15,0.82),torso.CFrame*CFrame.new(0,-0.12,1.15)*CFrame.Angles(-0.25,0,0),c)
		abd.Shape=Enum.PartType.Ball; weldTo(abd,torso,folder)
		-- Stinger
		local st=ap(Vector3.new(0.1,0.62,0.1),torso.CFrame*CFrame.new(0,-0.52,1.68)*CFrame.Angles(-0.5,0,0),Color3.fromRGB(22,14,4))
		weldTo(st,torso,folder)
		-- Wings
		for _,sx in ipairs({-1,1}) do
			local wing=ap(Vector3.new(1.55,0.05,0.82),torso.CFrame*CFrame.new(sx*0.88,0.28,-0.05)*CFrame.Angles(0,sx*0.12,sx*0.25),Color3.fromRGB(212,218,248),Enum.Material.Glass,0.32)
			weldTo(wing,torso,folder)
		end

	elseif n=="WebSpider" then
		-- Huge glowing abdomen
		local abdo=ap(Vector3.new(2.35,2.05,2.75),torso.CFrame*CFrame.new(0,0.1,1.5),c)
		abdo.Shape=Enum.PartType.Ball; weldTo(abdo,torso,folder)
		local gmark=ap(Vector3.new(0.95,0.75,1.65),torso.CFrame*CFrame.new(0,0.2,1.4),mc.GlowColor or Color3.fromRGB(150,0,255))
		gmark.Shape=Enum.PartType.Ball; gmark.Material=Enum.Material.Neon; weldTo(gmark,torso,folder)
		-- 4 legs per side (two joints)
		for i=1,4 do
			for _,sx in ipairs({-1,1}) do
				local femur=ap(Vector3.new(1.45,0.16,0.16),
					torso.CFrame*CFrame.new(sx*0.82,-0.22+(i-2.5)*0.38,0.15)*CFrame.Angles(0,0,sx*0.55),a)
				weldTo(femur,torso,folder)
				local tibia=ap(Vector3.new(1.25,0.12,0.12),
					torso.CFrame*CFrame.new(sx*1.62,-0.62+(i-2.5)*0.38,0.22)*CFrame.Angles(0,0,sx*1.15),a)
				weldTo(tibia,torso,folder)
			end
		end
		-- Fangs
		for _,sx in ipairs({-1,1}) do
			local fang=ap(Vector3.new(0.16,0.62,0.16),head.CFrame*CFrame.new(sx*0.24,-0.6,-0.5)*CFrame.Angles(0.42,0,sx*0.18),Color3.fromRGB(215,205,188))
			weldTo(fang,head,folder)
		end
		-- Glowing eyes (4 pairs)
		for i=1,4 do
			for _,sx in ipairs({-1,1}) do
				local eye=ap(Vector3.new(0.18,0.18,0.12),head.CFrame*CFrame.new(sx*(0.18+i*0.08),0.12-i*0.06,-0.52),Color3.fromRGB(255,0,100))
				eye.Shape=Enum.PartType.Ball; eye.Material=Enum.Material.Neon; weldTo(eye,head,folder)
			end
		end
	end
end

-- ============================================================
-- MORPH SYSTEM
-- ============================================================

applyMorph = function(player, morphName)
	local mc=Cfg.Morphs[morphName]; local pd=PlayerData[player.UserId]
	if not mc or not pd or not pd.UnlockedMorphs[morphName] then return end
	pd.CurrentMorph=morphName
	local char=player.Character
	if char then
		local hum=char:FindFirstChildOfClass("Humanoid")
		if hum then hum.MaxHealth=mc.HP; hum.Health=math.min(hum.Health,mc.HP); hum.WalkSpeed=mc.Speed; hum.JumpPower=mc.JumpPower end
		pcall(buildMorphVisuals, char, mc)
	end
	RE_ApplyMorph:FireClient(player,morphName,mc)
	RE_MorphAura:FireClient(player,mc.Color,mc.AltColor or mc.Color)
	RE_UpdateHUD:FireClient(player,pd)
end

RF_BuyMorph.OnServerInvoke=function(player, morphName)
	local pd=PlayerData[player.UserId]; if not pd then return false,"No data" end
	if pd.UnlockedMorphs[morphName] then applyMorph(player,morphName); return true,"Equipped!" end
	if Cfg.CanUnlock(pd,morphName) then
		pd.UnlockedMorphs[morphName]=true; applyMorph(player,morphName); return true,"Unlocked and equipped!"
	end
	local missing=Cfg.GetUnmetRequirements(pd,morphName)
	return false,"Requirements not met:\n"..table.concat(missing,"\n")
end

RF_GetData.OnServerInvoke=function(player) return PlayerData[player.UserId] or Cfg.GetDefaultPlayerData() end

RF_GetShop.OnServerInvoke=function(player)
	local pd=PlayerData[player.UserId]; if not pd then return {} end
	local out={}
	for _,entry in ipairs(Cfg.GetSortedMorphs()) do
		local mc=Cfg.Morphs[entry.name]
		table.insert(out,{
			name=entry.name, displayName=mc.DisplayName,
			isUnlocked=pd.UnlockedMorphs[entry.name]==true,
			canUnlock=Cfg.CanUnlock(pd,entry.name),
			isEquipped=pd.CurrentMorph==entry.name,
			color=mc.Color, hp=mc.HP, damage=mc.Damage, speed=mc.Speed, jumpPower=mc.JumpPower,
			abilityName=mc.Ability.Name, abilityDesc=mc.Ability.Description,
			ability2=mc.Ability2 and mc.Ability2.Name or nil,
			requirements=mc.UnlockRequirement,
			missing=Cfg.GetUnmetRequirements(pd,entry.name),
			description=mc.Description or "",
			-- progress data for the client progress bars
			beetleKills=pd.TotalBeetleKills or 0,
			megaBeetleKills=pd.MegaBeetleKills or 0,
			spiderKills=pd.TotalSpiderKills or 0,
			megaSpiderKills=pd.MegaSpiderKills or 0,
			frogKills=pd.UltimateFrogKills or 0,
		})
	end
	return out
end

-- ============================================================
-- MINIGAME
-- ============================================================

local OBBY_CENTER=Cfg.Minigame.ObbyCenter
local obbyParts={}; local mgActive=false; local mgWinner=nil

local function buildObby()
	for _,p in ipairs(obbyParts) do pcall(function() p:Destroy() end) end
	obbyParts={}
	local function mkP(name,sz,pos,col,mat)
		local p=Instance.new("Part"); p.Name=name; p.Size=sz; p.Position=pos
		p.Anchored=true; p.Material=mat or Enum.Material.SmoothPlastic; p.Color=col; p.Parent=workspace
		table.insert(obbyParts,p); return p
	end
	mkP("ObbyStart",Vector3.new(14,2,14),OBBY_CENTER,Color3.fromRGB(98,255,98))
	local stages={
		{Vector3.new(9,3,0),Vector3.new(5,1,5),Color3.fromRGB(200,100,100),"static"},
		{Vector3.new(9,3,0),Vector3.new(4,1,4),Color3.fromRGB(100,200,100),"static"},
		{Vector3.new(0,2,9),Vector3.new(3,1,6),Color3.fromRGB(100,100,200),"spin"},
		{Vector3.new(10,2,0),Vector3.new(4,1,4),Color3.fromRGB(200,200,100),"static"},
		{Vector3.new(0,3,9),Vector3.new(3,1,3),Color3.fromRGB(200,148,48),"move"},
		{Vector3.new(10,-1,0),Vector3.new(5,1,5),Color3.fromRGB(148,98,200),"static"},
		{Vector3.new(8,2,0),Vector3.new(2.5,1,2.5),Color3.fromRGB(48,200,200),"static"},
		{Vector3.new(0,3,8),Vector3.new(6,1,2),Color3.fromRGB(255,148,48),"static"},
		{Vector3.new(10,0,0),Vector3.new(4,1,4),Color3.fromRGB(200,48,48),"spin"},
		{Vector3.new(0,5,9),Vector3.new(3,1,3),Color3.fromRGB(98,255,148),"static"},
		{Vector3.new(10,2,0),Vector3.new(5,1,5),Color3.fromRGB(148,48,200),"move"},
		{Vector3.new(9,-2,-8),Vector3.new(4,1,4),Color3.fromRGB(255,198,48),"static"},
		{Vector3.new(10,3,0),Vector3.new(3,1,3),Color3.fromRGB(48,148,255),"spin"},
		{Vector3.new(0,4,10),Vector3.new(4,1,4),Color3.fromRGB(200,98,48),"static"},
		{Vector3.new(10,4,0),Vector3.new(3,1,3),Color3.fromRGB(100,255,200),"move"},
		{Vector3.new(10,5,0),Vector3.new(10,2,10),Color3.fromRGB(255,212,0),"finish"},
	}
	local cur=OBBY_CENTER
	for _,s in ipairs(stages) do
		cur=cur+s[1]
		local part=mkP(s[4]=="finish" and "ObbyFinish" or "ObbyPlat",s[2],cur,s[3])
		if s[4]=="spin" then
			task.spawn(function() local sp2=math.random(55,115)
				while part.Parent do part.CFrame=part.CFrame*CFrame.Angles(0,math.rad(sp2)*0.05,0); task.wait(0.05) end end)
		elseif s[4]=="move" then
			task.spawn(function() local base2=cur; local t=math.random()*math.pi*2
				while part.Parent do t=t+0.02; part.CFrame=CFrame.new(base2+Vector3.new(math.sin(t)*7,0,0)); task.wait(0.05) end end)
		elseif s[4]=="finish" then
			local sg2=Instance.new("SurfaceGui"); sg2.Face=Enum.NormalId.Top; sg2.Parent=part
			local lbl2=Instance.new("TextLabel"); lbl2.Size=UDim2.new(1,0,1,0); lbl2.BackgroundTransparency=1
			lbl2.Text="FINISH!"; lbl2.TextColor3=Color3.fromRGB(255,255,255); lbl2.Font=Enum.Font.GothamBold; lbl2.TextScaled=true; lbl2.Parent=sg2
		end
	end
	local lava=mkP("KillFloor",Vector3.new(350,2,350),OBBY_CENTER+Vector3.new(80,-35,30),Color3.fromRGB(200,48,0),Enum.Material.Lava)
	lava.Touched:Connect(function(hit)
		local pl=Players:GetPlayerFromCharacter(hit.Parent)
		if pl and pl.Character then
			local h=pl.Character:FindFirstChildOfClass("Humanoid")
			if h then h.Health=0
				task.delay(0.8,function()
					if pl.Character then local r=pl.Character:FindFirstChild("HumanoidRootPart")
						if r then r.CFrame=CFrame.new(OBBY_CENTER+Vector3.new(0,6,0)) end end
				end)
			end
		end
	end)
end

local function startMinigame()
	if mgActive then return end; mgActive=true; mgWinner=nil
	RE_Notify:FireAllClients("MINIGAME IN 30s! Ladybug Obby — first to finish gets an ABILITY!",Color3.fromRGB(98,198,255),8)
	RE_MinigameWarn:FireAllClients(30)
	task.wait(30)
	local saved={}
	for _,pl in ipairs(Players:GetPlayers()) do
		if pl.Character then
			local rp=pl.Character:FindFirstChild("HumanoidRootPart")
			local hum=pl.Character:FindFirstChildOfClass("Humanoid")
			if rp and hum then
				saved[pl.UserId]=rp.CFrame
				rp.CFrame=CFrame.new(OBBY_CENTER+Vector3.new(0,6,0))
				hum.MaxHealth=Cfg.Morphs.Ladybug.HP; hum.Health=Cfg.Morphs.Ladybug.HP
				hum.WalkSpeed=Cfg.Morphs.Ladybug.Speed; hum.JumpPower=Cfg.Morphs.Ladybug.JumpPower
			end
		end
	end
	buildObby()
	RE_MinigameStart:FireAllClients(OBBY_CENTER,Cfg.Minigame.Duration)
	local finishPart=workspace:FindFirstChild("ObbyFinish"); local conn
	if finishPart then
		conn=finishPart.Touched:Connect(function(hit)
			if mgWinner then return end
			local pl=Players:GetPlayerFromCharacter(hit.Parent)
			if pl and saved[pl.UserId] then
				mgWinner=pl
				local pd=PlayerData[pl.UserId]
				if pd then
					local morph=pd.CurrentMorph; local abilities=pd.MorphAbilities[morph] or {}
					if #abilities<Cfg.Minigame.MaxAbilities then
						local available={}
						for _,ab in ipairs(Cfg.BonusAbilities) do
							local has=false
							for _,ex in ipairs(abilities) do if ex==ab.Name then has=true;break end end
							if not has then table.insert(available,ab) end
						end
						if #available>0 then
							local chosen=available[math.random(#available)]
							table.insert(abilities,chosen.Name); pd.MorphAbilities[morph]=abilities
							pd.MinigameWins=(pd.MinigameWins or 0)+1
							RE_Notify:FireClient(pl,"🏆 YOU WON! New ability for "..morph..": "..chosen.Name,Color3.fromRGB(255,215,0),8)
							RE_UpdateHUD:FireClient(pl,pd)
						end
					end
				end
				RE_Notify:FireAllClients(pl.Name.." WON THE MINIGAME! 🏆",Color3.fromRGB(255,215,0),5)
			end
		end)
	end
	task.wait(Cfg.Minigame.Duration)
	if conn then conn:Disconnect() end
	RE_MinigameEnd:FireAllClients()
	for _,pl in ipairs(Players:GetPlayers()) do
		if pl.Character and saved[pl.UserId] then
			local rp=pl.Character:FindFirstChild("HumanoidRootPart")
			if rp then rp.CFrame=saved[pl.UserId] end
			local pd=PlayerData[pl.UserId]
			if pd then applyMorph(pl,pd.CurrentMorph) end
		end
	end
	mgActive=false
end

task.spawn(function() while true do task.wait(Cfg.Minigame.Interval); task.spawn(startMinigame) end end)

-- ============================================================
-- PLAYER MANAGEMENT
-- ============================================================

local function setupPlayer(player)
	loadData(player)
	player.CharacterAdded:Connect(function(char)
		task.wait(1)
		local pd=PlayerData[player.UserId]
		if not pd then return end
		local hum=char:FindFirstChildOfClass("Humanoid")
		local mc=Cfg.Morphs[pd.CurrentMorph]
		if hum and mc then
			hum.MaxHealth=mc.HP; hum.Health=mc.HP
			hum.WalkSpeed=mc.Speed; hum.JumpPower=mc.JumpPower
		end
		pcall(buildMorphVisuals, char, mc)
		RE_ApplyMorph:FireClient(player, pd.CurrentMorph, mc)
		RE_UpdateHUD:FireClient(player, pd)
	end)
	if player.Character then
		task.spawn(function()
			task.wait(1.5)
			local pd=PlayerData[player.UserId]
			if pd then applyMorph(player,pd.CurrentMorph); RE_UpdateHUD:FireClient(player,pd) end
		end)
	end
end

Players.PlayerAdded:Connect(setupPlayer)

-- Handle players already in game when this script runs
for _,player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end

Players.PlayerRemoving:Connect(function(player) saveData(player); PlayerData[player.UserId]=nil end)

task.spawn(function() while true do task.wait(300) for _,pl in ipairs(Players:GetPlayers()) do saveData(pl) end end end)

-- Population maintenance
task.spawn(function()
	while true do
		task.wait(30)
		local beetles,spiders=0,0
		for _,npc in ipairs(ActiveNPCs) do
			if npc.isAlive then
				if npc.name=="Beetle" then beetles=beetles+1 end
				if npc.name=="SpiderNPC" then spiders=spiders+1 end
			end
		end
		while beetles<18 do
			local x=math.random(-250,250); local z=math.random(-250,250)
			if math.abs(x)>18 or math.abs(z)>18 then safeSpawn("Beetle",Vector3.new(x,0,z)) end
			beetles=beetles+1
		end
		while spiders<5 do safeSpawn("SpiderNPC",Vector3.new(math.random(-205,205),0,math.random(-205,205))); spiders=spiders+1 end
	end
end)

-- ============================================================
-- BOOT
-- ============================================================

do
	local ok,err=pcall(generateForest)
	if not ok then warn("[BugForest] Forest generation FAILED: "..tostring(err))
	else print("[BugForest] Forest generated OK") end
end

task.wait(2)

local function safeSpawn(name, pos)
	local ok,err=pcall(spawnNPC,name,pos)
	if not ok then warn("[BugForest] spawnNPC("..name..") FAILED: "..tostring(err)) end
end

for _=1,20 do
	local x=math.random(-252,252); local z=math.random(-252,252)
	if math.abs(x)>18 or math.abs(z)>18 then safeSpawn("Beetle",Vector3.new(x,0,z)) end
end
for _=1,8 do safeSpawn("SpiderNPC",Vector3.new(math.random(-205,205),0,math.random(-205,205))) end
safeSpawn("MegaBeetle",Vector3.new(148,0,148))
safeSpawn("MegaBeetle",Vector3.new(-148,0,-148))
safeSpawn("MegaSpider",Vector3.new(198,0,-198))
safeSpawn("UltimateFrog",Cfg.Enemies.UltimateFrog.SpawnPosition)

print("[BugForest] Server initialised — "..#ActiveNPCs.." NPCs active.")
