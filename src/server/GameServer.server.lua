-- GameServer (Script) - ServerScriptService
-- Find The Lettuces - Server (Find The Chomiks style)

print("[FindTheLettuces] Server starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local DataStoreService = game:GetService("DataStoreService")

-- Early ground so players don't fall
do
	local g = Instance.new("Part")
	g.Name = "EarlyGround"
	g.Size = Vector3.new(512, 4, 512)
	g.Position = Vector3.new(0, -2, 0)
	g.Anchored = true
	g.Color = Color3.fromRGB(80, 160, 60)
	g.Material = Enum.Material.Grass
	g.TopSurface = Enum.SurfaceType.Smooth
	g.BottomSurface = Enum.SurfaceType.Smooth
	g.Parent = workspace

	local s = Instance.new("SpawnLocation")
	s.Name = "EarlySpawn"
	s.Size = Vector3.new(8, 1, 8)
	s.Position = Vector3.new(0, 0.5, 8)
	s.Anchored = true
	s.Transparency = 1
	s.Parent = workspace
end

local LettuceConfig = require(ReplicatedStorage:WaitForChild("LettuceConfig", 10))
print("[FindTheLettuces] LettuceConfig loaded!")

--------------------------------------------------------------
-- DATA STORES
--------------------------------------------------------------
local PlayerDataStore, TopLettucesStore
local dsOk = pcall(function()
	PlayerDataStore = DataStoreService:GetDataStore("FindLettuces_PlayerData_v1")
	TopLettucesStore = DataStoreService:GetOrderedDataStore("FindLettuces_TopLettuces_v1")
end)
if not dsOk then
	warn("[FindTheLettuces] DataStore not available (Studio?)")
end

--------------------------------------------------------------
-- REMOTES
--------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function makeRemote(name, className)
	local r = Instance.new(className or "RemoteFunction")
	r.Name = name
	r.Parent = remotes
	return r
end

local getLettuceDataRemote = makeRemote("GetLettuceData")
local getTopLettucePlayersRemote = makeRemote("GetTopLettucePlayers")
local getRewardsRemote = makeRemote("GetRewards")
local codeDoorRemote = makeRemote("CodeDoor")
local findLettuceRemote = makeRemote("FindLettuce", "RemoteEvent")
local toggleSwitchRemote = makeRemote("ToggleSwitch", "RemoteEvent")
local stepColorPadRemote = makeRemote("StepColorPad", "RemoteEvent")
local collectKeyRemote = makeRemote("CollectKey", "RemoteEvent")
local lettuceFoundNotify = makeRemote("LettuceFoundNotify", "RemoteEvent")
local milestoneNotify = makeRemote("MilestoneNotify", "RemoteEvent")
local puzzleSolvedNotify = makeRemote("PuzzleSolvedNotify", "RemoteEvent")
local simonSaysRemote = makeRemote("SimonSays", "RemoteEvent")
local timedRunRemote = makeRemote("TimedRun", "RemoteEvent")
local buttonHuntRemote = makeRemote("ButtonHunt", "RemoteEvent")

--------------------------------------------------------------
-- PLAYER DATA
--------------------------------------------------------------
local playerData = {}

local DEFAULT_DATA = {
	FoundLettuces = {},
	UnlockedRewards = {},
	SwitchesFound = {},
	KeysFound = {},
	ColorPadProgress = 0,
	ButtonsFound = {},
	SimonProgress = 0,
}

local function loadData(player)
	local data = nil
	if PlayerDataStore then
		local ok, result = pcall(function()
			return PlayerDataStore:GetAsync("player_" .. player.UserId)
		end)
		if ok and result then
			data = result
		end
	end
	if not data then
		data = {}
	end
	-- Merge defaults
	for k, v in pairs(DEFAULT_DATA) do
		if data[k] == nil then
			if type(v) == "table" then
				data[k] = {}
			else
				data[k] = v
			end
		end
	end
	playerData[player.UserId] = data
	return data
end

local function saveData(player)
	local data = playerData[player.UserId]
	if not data or not PlayerDataStore then return end
	pcall(function()
		PlayerDataStore:SetAsync("player_" .. player.UserId, data)
	end)
end

local function getData(player)
	return playerData[player.UserId]
end

local function getLettuceCount(player)
	local data = getData(player)
	if not data then return 0 end
	local count = 0
	for _ in pairs(data.FoundLettuces) do
		count = count + 1
	end
	return count
end

--------------------------------------------------------------
-- LEADERSTATS
--------------------------------------------------------------
local function setupLeaderstats(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local lettuces = Instance.new("IntValue")
	lettuces.Name = "Lettuces"
	lettuces.Value = getLettuceCount(player)
	lettuces.Parent = ls
end

local function updateLeaderstats(player)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local b = ls:FindFirstChild("Lettuces")
		if b then
			b.Value = getLettuceCount(player)
		end
	end
end

--------------------------------------------------------------
-- MILESTONE REWARDS
--------------------------------------------------------------
local function applyRewards(player)
	local data = getData(player)
	if not data then return end
	local count = getLettuceCount(player)
	local milestones = LettuceConfig.GetUnlockedMilestones(count)

	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")

	local hasSpeed = false
	local hasGlow = false
	local hasJump = false
	local hasMaster = false

	for _, ms in ipairs(milestones) do
		data.UnlockedRewards[tostring(ms.LettucesRequired)] = true
		if ms.Type == "WalkSpeed" then hasSpeed = true end
		if ms.Type == "Glow" then hasGlow = true end
		if ms.Type == "JumpPower" then hasJump = true end
		if ms.Type == "LettuceMaster" then hasMaster = true end
	end

	if humanoid then
		if hasSpeed or hasMaster then
			humanoid.WalkSpeed = 16 + 8
		end
		if hasJump or hasMaster then
			humanoid.JumpPower = 50 + 25
		end
	end

	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local existingGlow = hrp:FindFirstChild("MilestoneGlow")
			if (hasGlow or hasMaster) and not existingGlow then
				local pl = Instance.new("PointLight")
				pl.Name = "MilestoneGlow"
				pl.Color = Color3.fromRGB(255, 255, 200)
				pl.Brightness = 1.5
				pl.Range = 20
				pl.Parent = hrp
			end
		end

		local head = char:FindFirstChild("Head")
		if head then
			local existingBB = head:FindFirstChild("LettuceMasterBB")
			if hasMaster and not existingBB then
				local bb = Instance.new("BillboardGui")
				bb.Name = "LettuceMasterBB"
				bb.Size = UDim2.new(6, 0, 1.5, 0)
				bb.StudsOffset = Vector3.new(0, 2.5, 0)
				bb.AlwaysOnTop = true
				bb.Parent = head

				local label = Instance.new("TextLabel")
				label.Name = "Title"
				label.Size = UDim2.new(1, 0, 1, 0)
				label.BackgroundTransparency = 1
				label.Text = "LETTUCE MASTER"
				label.TextColor3 = Color3.fromRGB(255, 200, 50)
				label.TextScaled = true
				label.Font = Enum.Font.GothamBold
				label.Parent = bb
			end
		end
	end
end

local function checkMilestone(player)
	local count = getLettuceCount(player)
	local ms = LettuceConfig.GetMilestoneReward(count)
	if ms then
		applyRewards(player)
		milestoneNotify:FireClient(player, {
			Name = ms.Name,
			Description = ms.Description,
			LettucesRequired = ms.LettucesRequired,
		})
	end
end

--------------------------------------------------------------
-- LIGHTING
--------------------------------------------------------------
do
	Lighting.Ambient = Color3.fromRGB(140, 140, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 140)
	Lighting.Brightness = 2
	Lighting.ClockTime = 14

	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.3
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(200, 220, 255)
	atmo.Decay = Color3.fromRGB(100, 130, 180)
	atmo.Glare = 0.2
	atmo.Haze = 1.5
	atmo.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.3
	bloom.Size = 24
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
end

--------------------------------------------------------------
-- MAP HELPERS
--------------------------------------------------------------
local worldFolder = Instance.new("Folder")
worldFolder.Name = "World"
worldFolder.Parent = workspace

local lettuceFolder = Instance.new("Folder")
lettuceFolder.Name = "Lettuces"
lettuceFolder.Parent = workspace

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = props.Parent or worldFolder
	return p
end

local function makeWedge(props)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		w[k] = v
	end
	w.Parent = props.Parent or worldFolder
	return w
end

local function makeBall(props)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = props.Parent or worldFolder
	return p
end

local function makeCylinder(props)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = props.Parent or worldFolder
	return p
end

local function makeSign(pos, text, parent)
	local signPost = makePart({
		Name = "SignPost",
		Size = Vector3.new(0.5, 4, 0.5),
		Position = pos + Vector3.new(0, 2, 0),
		Color = Color3.fromRGB(120, 80, 40),
		Material = Enum.Material.Wood,
		Parent = parent or worldFolder,
	})
	local signBoard = makePart({
		Name = "SignBoard",
		Size = Vector3.new(5, 2.5, 0.4),
		Position = pos + Vector3.new(0, 4.5, 0),
		Color = Color3.fromRGB(180, 140, 80),
		Material = Enum.Material.Wood,
		Parent = parent or worldFolder,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = signBoard
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.new(1, 0, 1, 0)
	tl.BackgroundTransparency = 1
	tl.Text = text
	tl.TextColor3 = Color3.fromRGB(40, 30, 10)
	tl.TextScaled = true
	tl.Font = Enum.Font.GothamBold
	tl.Parent = sg
	return signPost, signBoard
end

local function makePointLight(parent, color, brightness, range)
	local pl = Instance.new("PointLight")
	pl.Color = color or Color3.new(1, 1, 1)
	pl.Brightness = brightness or 1
	pl.Range = range or 12
	pl.Parent = parent
	return pl
end

local function makeLamppost(pos, parent)
	local pole = makePart({
		Name = "LampPole",
		Size = Vector3.new(0.6, 12, 0.6),
		Position = pos + Vector3.new(0, 6, 0),
		Color = Color3.fromRGB(60, 60, 60),
		Material = Enum.Material.Metal,
		Parent = parent or worldFolder,
	})
	local lamp = makeBall({
		Name = "Lamp",
		Size = Vector3.new(2, 2, 2),
		Position = pos + Vector3.new(0, 12.5, 0),
		Color = Color3.fromRGB(255, 240, 180),
		Material = Enum.Material.Neon,
		Parent = parent or worldFolder,
	})
	makePointLight(lamp, Color3.fromRGB(255, 240, 180), 1, 20)
	return pole, lamp
end

local function makePalmTree(pos, parent)
	local trunk = makeCylinder({
		Name = "PalmTrunk",
		Size = Vector3.new(12, 1.5, 1.5),
		Position = pos + Vector3.new(0, 6, 0),
		Orientation = Vector3.new(0, 0, 90),
		Color = Color3.fromRGB(139, 100, 50),
		Material = Enum.Material.Wood,
		Parent = parent or worldFolder,
	})
	local leaves = makeBall({
		Name = "PalmLeaves",
		Size = Vector3.new(8, 4, 8),
		Position = pos + Vector3.new(0, 13, 0),
		Color = Color3.fromRGB(30, 140, 30),
		Material = Enum.Material.Grass,
		Parent = parent or worldFolder,
	})
	return trunk, leaves
end

local function makePineTree(pos, parent)
	local trunk = makeCylinder({
		Name = "PineTrunk",
		Size = Vector3.new(10, 1.2, 1.2),
		Position = pos + Vector3.new(0, 5, 0),
		Orientation = Vector3.new(0, 0, 90),
		Color = Color3.fromRGB(100, 70, 30),
		Material = Enum.Material.Wood,
		Parent = parent or worldFolder,
	})
	for i = 0, 2 do
		local sz = 8 - i * 2.5
		makePart({
			Name = "PineFoliage",
			Size = Vector3.new(sz, 3, sz),
			Position = pos + Vector3.new(0, 10 + i * 2.5, 0),
			Color = Color3.fromRGB(20, 100, 20),
			Material = Enum.Material.Grass,
			Parent = parent or worldFolder,
		})
	end
	return trunk
end

local function makeTeleporter(pos, targetPos, label, color, parent)
	local pad = makePart({
		Name = "Teleporter_" .. label,
		Size = Vector3.new(8, 1, 8),
		Position = pos,
		Color = color or Color3.fromRGB(80, 120, 255),
		Material = Enum.Material.Neon,
		Parent = parent or worldFolder,
	})
	makePointLight(pad, color or Color3.fromRGB(80, 120, 255), 2, 16)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(6, 0, 1.5, 0)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = false
	bb.Parent = pad

	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.new(1, 0, 1, 0)
	tl.BackgroundTransparency = 1
	tl.Text = "Teleport to " .. label
	tl.TextColor3 = Color3.new(1, 1, 1)
	tl.TextScaled = true
	tl.Font = Enum.Font.GothamBold
	tl.TextStrokeTransparency = 0.5
	tl.Parent = bb

	pad.Touched:Connect(function(hit)
		local char = hit.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local plr = hum and Players:GetPlayerFromCharacter(char)
		if plr and hum.Health > 0 then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then
				if hrp:GetAttribute("TeleDebounce") then return end
				hrp:SetAttribute("TeleDebounce", true)
				hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 5, 0))
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				task.delay(2, function()
					if hrp and hrp.Parent then
						hrp:SetAttribute("TeleDebounce", nil)
					end
				end)
			end
		end
	end)

	return pad
end

--------------------------------------------------------------
-- KILL BRICK HELPER
--------------------------------------------------------------
local function makeKillBrick(props)
	local kb = makePart({
		Name = props.Name or "KillBrick",
		Size = props.Size or Vector3.new(50, 2, 50),
		Position = props.Position or Vector3.new(0, -20, 0),
		Color = Color3.fromRGB(200, 60, 10),
		Material = Enum.Material.Neon,
		Parent = props.Parent or worldFolder,
	})
	kb.Touched:Connect(function(hit)
		local char = hit.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
	end)
	return kb
end

--------------------------------------------------------------
-- OBBY BUILDER HELPER
--------------------------------------------------------------
local function buildObby(startPos, direction, platformCount, startSize, endSize, parent, killY)
	-- direction: normalized Vector3 direction
	-- Platforms go from startSize down to endSize
	local platforms = {}
	local gap = 6
	for i = 0, platformCount - 1 do
		local t = i / math.max(platformCount - 1, 1)
		local sz = startSize + (endSize - startSize) * t
		local platSize = Vector3.new(sz, 2, sz)
		local offset = direction * (i * gap)
		local yOffset = math.sin(i * 0.3) * 2
		local pos = startPos + offset + Vector3.new(0, yOffset, 0)
		local plat = makePart({
			Name = "ObbyPlat_" .. i,
			Size = platSize,
			Position = pos,
			Color = Color3.fromRGB(80, 80, 100),
			Material = Enum.Material.SmoothPlastic,
			Parent = parent or worldFolder,
		})
		if i == platformCount - 1 then
			plat.Color = Color3.fromRGB(255, 200, 50)
			plat.Material = Enum.Material.Neon
		end
		table.insert(platforms, plat)
	end
	-- Kill brick below the obby
	local midPoint = startPos + direction * ((platformCount - 1) * gap / 2)
	local length = platformCount * gap + 20
	makeKillBrick({
		Name = "ObbyKill",
		Size = Vector3.new(length, 2, length),
		Position = Vector3.new(midPoint.X, killY or (startPos.Y - 30), midPoint.Z),
		Parent = parent or worldFolder,
	})
	return platforms
end

--------------------------------------------------------------
-- BUILD AREA 1: SPAWN ISLAND (center 0,0,0)
--------------------------------------------------------------
local function buildSpawnIsland()
	local area = Instance.new("Folder")
	area.Name = "SpawnIsland"
	area.Parent = worldFolder

	-- Ground
	makePart({
		Name = "IslandGround",
		Size = Vector3.new(180, 2, 180),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(80, 170, 60),
		Material = Enum.Material.Grass,
		Parent = area,
	})

	-- Beach ring
	for angle = 0, 350, 20 do
		local rad = math.rad(angle)
		local dist = 80
		makePart({
			Name = "Sand",
			Size = Vector3.new(20, 1, 20),
			Position = Vector3.new(math.cos(rad) * dist, -0.5, math.sin(rad) * dist),
			Color = Color3.fromRGB(230, 210, 160),
			Material = Enum.Material.Sand,
			Parent = area,
		})
	end

	-- Beach area (south)
	makePart({
		Name = "Beach",
		Size = Vector3.new(80, 1, 40),
		Position = Vector3.new(0, -0.5, -65),
		Color = Color3.fromRGB(230, 210, 160),
		Material = Enum.Material.Sand,
		Parent = area,
	})

	-- Water around
	makePart({
		Name = "Water",
		Size = Vector3.new(300, 1, 300),
		Position = Vector3.new(0, -2, 0),
		Color = Color3.fromRGB(50, 120, 200),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		Parent = area,
	})

	-- Central Fountain
	makeCylinder({
		Name = "FountainBase",
		Size = Vector3.new(2, 10, 10),
		Position = Vector3.new(0, 1, 0),
		Orientation = Vector3.new(0, 0, 90),
		Color = Color3.fromRGB(180, 180, 190),
		Material = Enum.Material.Marble,
		Parent = area,
	})
	makeCylinder({
		Name = "FountainPillar",
		Size = Vector3.new(6, 1.5, 1.5),
		Position = Vector3.new(0, 4, 0),
		Orientation = Vector3.new(0, 0, 90),
		Color = Color3.fromRGB(180, 180, 190),
		Material = Enum.Material.Marble,
		Parent = area,
	})
	local fTop = makeBall({
		Name = "FountainTop",
		Size = Vector3.new(3, 3, 3),
		Position = Vector3.new(0, 7.5, 0),
		Color = Color3.fromRGB(80, 140, 255),
		Material = Enum.Material.Neon,
		Parent = area,
	})
	makePointLight(fTop, Color3.fromRGB(100, 160, 255), 1, 15)

	-- Benches
	for _, offset in ipairs({Vector3.new(10, 0, 6), Vector3.new(-10, 0, -6), Vector3.new(6, 0, -10), Vector3.new(-6, 0, 10)}) do
		makePart({
			Name = "Bench",
			Size = Vector3.new(4, 1.5, 1.5),
			Position = Vector3.new(offset.X, 0.75, offset.Z),
			Color = Color3.fromRGB(120, 80, 40),
			Material = Enum.Material.Wood,
			Parent = area,
		})
	end

	-- Welcome Arch
	makePart({
		Name = "ArchLeft",
		Size = Vector3.new(1.5, 10, 1.5),
		Position = Vector3.new(-4, 5, 30),
		Color = Color3.fromRGB(200, 170, 120),
		Material = Enum.Material.Brick,
		Parent = area,
	})
	makePart({
		Name = "ArchRight",
		Size = Vector3.new(1.5, 10, 1.5),
		Position = Vector3.new(4, 5, 30),
		Color = Color3.fromRGB(200, 170, 120),
		Material = Enum.Material.Brick,
		Parent = area,
	})
	local archTop = makePart({
		Name = "ArchTop",
		Size = Vector3.new(10, 1.5, 2),
		Position = Vector3.new(0, 10.5, 30),
		Color = Color3.fromRGB(200, 170, 120),
		Material = Enum.Material.Brick,
		Parent = area,
	})
	local archGui = Instance.new("SurfaceGui")
	archGui.Face = Enum.NormalId.Front
	archGui.Parent = archTop
	local archLabel = Instance.new("TextLabel")
	archLabel.Size = UDim2.new(1, 0, 1, 0)
	archLabel.BackgroundTransparency = 1
	archLabel.Text = "FIND THE LETTUCES"
	archLabel.TextColor3 = Color3.fromRGB(255, 200, 50)
	archLabel.TextScaled = true
	archLabel.Font = Enum.Font.GothamBold
	archLabel.Parent = archGui

	-- Shop
	makePart({ Name = "ShopFloor", Size = Vector3.new(16, 1, 12), Position = Vector3.new(50, 0.5, 15), Color = Color3.fromRGB(200, 180, 140), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "ShopWallBack", Size = Vector3.new(16, 12, 1), Position = Vector3.new(50, 6.5, 9.5), Color = Color3.fromRGB(220, 200, 160), Material = Enum.Material.Brick, Parent = area })
	makePart({ Name = "ShopWallLeft", Size = Vector3.new(1, 12, 12), Position = Vector3.new(42.5, 6.5, 15), Color = Color3.fromRGB(220, 200, 160), Material = Enum.Material.Brick, Parent = area })
	makePart({ Name = "ShopWallRight", Size = Vector3.new(1, 12, 12), Position = Vector3.new(57.5, 6.5, 15), Color = Color3.fromRGB(220, 200, 160), Material = Enum.Material.Brick, Parent = area })
	makePart({ Name = "ShopRoof", Size = Vector3.new(18, 1, 14), Position = Vector3.new(50, 13, 15), Color = Color3.fromRGB(150, 60, 60), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "Chimney", Size = Vector3.new(2, 5, 2), Position = Vector3.new(48, 16, 18), Color = Color3.fromRGB(120, 80, 60), Material = Enum.Material.Brick, Parent = area })

	-- Thin wall in shop for Error lettuce #36 (0.1 stud thick)
	makePart({
		Name = "ShopThinWall",
		Size = Vector3.new(0.1, 12, 6),
		Position = Vector3.new(50, 6.5, 16),
		Color = Color3.fromRGB(220, 200, 160),
		Material = Enum.Material.Brick,
		Parent = area,
	})

	-- Building2
	makePart({ Name = "Building2", Size = Vector3.new(14, 14, 14), Position = Vector3.new(55, 7, 35), Color = Color3.fromRGB(190, 170, 140), Material = Enum.Material.Brick, Parent = area })
	makePart({ Name = "Building2Roof", Size = Vector3.new(16, 1, 16), Position = Vector3.new(55, 14.5, 35), Color = Color3.fromRGB(130, 50, 50), Material = Enum.Material.Slate, Parent = area })

	-- Simon Says room inside Building2
	-- 4 pads on the floor
	local simonColors = {
		{name = "Red", color = Color3.fromRGB(255, 50, 50)},
		{name = "Blue", color = Color3.fromRGB(50, 50, 255)},
		{name = "Green", color = Color3.fromRGB(50, 255, 50)},
		{name = "Yellow", color = Color3.fromRGB(255, 255, 50)},
	}
	local simonPadPositions = {
		Vector3.new(52, 0.6, 32),
		Vector3.new(58, 0.6, 32),
		Vector3.new(52, 0.6, 38),
		Vector3.new(58, 0.6, 38),
	}
	for i, info in ipairs(simonColors) do
		local pad = makePart({
			Name = "SimonPad_" .. info.name,
			Size = Vector3.new(4, 0.5, 4),
			Position = simonPadPositions[i],
			Color = info.color,
			Material = Enum.Material.Neon,
			Parent = area,
		})
		pad.Touched:Connect(function(hit)
			local char = hit.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = hum and Players:GetPlayerFromCharacter(char)
			if plr then
				simonSaysRemote:FireClient(plr, info.name)
			end
		end)
	end
	makeSign(Vector3.new(55, 0, 28), "Simon Says!\nWatch the pads light up,\nthen repeat the sequence!", area)

	-- Park
	makePart({ Name = "ParkGrass", Size = Vector3.new(40, 0.5, 40), Position = Vector3.new(-40, 0.25, 35), Color = Color3.fromRGB(60, 150, 40), Material = Enum.Material.Grass, Parent = area })
	makePart({ Name = "SlideBase", Size = Vector3.new(4, 6, 4), Position = Vector3.new(-50, 3, 28), Color = Color3.fromRGB(200, 50, 50), Material = Enum.Material.SmoothPlastic, Parent = area })
	makeWedge({ Name = "SlideRamp", Size = Vector3.new(3, 6, 8), Position = Vector3.new(-50, 3, 34), Color = Color3.fromRGB(255, 200, 50), Material = Enum.Material.SmoothPlastic, Parent = area })
	makePart({ Name = "PicnicTable", Size = Vector3.new(6, 0.5, 3), Position = Vector3.new(-35, 2.5, 40), Color = Color3.fromRGB(120, 80, 40), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "PicnicLeg1", Size = Vector3.new(0.5, 2.5, 0.5), Position = Vector3.new(-37, 1.25, 40), Color = Color3.fromRGB(120, 80, 40), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "PicnicLeg2", Size = Vector3.new(0.5, 2.5, 0.5), Position = Vector3.new(-33, 1.25, 40), Color = Color3.fromRGB(120, 80, 40), Material = Enum.Material.Wood, Parent = area })

	-- Fence
	for i = 0, 7 do
		makePart({
			Name = "Fence",
			Size = Vector3.new(5, 3, 0.5),
			Position = Vector3.new(-60 + i * 5, 1.5, 55),
			Color = Color3.fromRGB(160, 130, 80),
			Material = Enum.Material.Wood,
			Parent = area,
		})
	end

	-- Garden
	for i = 1, 6 do
		local flowerColors = {
			Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 180, 50), Color3.fromRGB(200, 80, 200),
			Color3.fromRGB(80, 180, 255), Color3.fromRGB(255, 255, 100), Color3.fromRGB(255, 130, 180),
		}
		makeBall({
			Name = "Flower",
			Size = Vector3.new(2, 2, 2),
			Position = Vector3.new(20 + i * 3, 1, 45 + math.sin(i) * 3),
			Color = flowerColors[i],
			Material = Enum.Material.Grass,
			Parent = area,
		})
	end

	-- Bush (CanCollide=false for Error lettuce #38)
	makeBall({
		Name = "Bush",
		Size = Vector3.new(6, 4, 6),
		Position = Vector3.new(-30, 2, 25),
		Color = Color3.fromRGB(30, 110, 30),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = area,
	})

	-- Dock
	for i = 0, 5 do
		makePart({
			Name = "DockPlank",
			Size = Vector3.new(6, 0.5, 4),
			Position = Vector3.new(-40, 0.8, -45 - i * 4),
			Color = Color3.fromRGB(130, 90, 40),
			Material = Enum.Material.Wood,
			Parent = area,
		})
	end
	for i = 0, 2 do
		makeCylinder({ Name = "DockPole", Size = Vector3.new(4, 0.8, 0.8), Position = Vector3.new(-37, -1, -45 - i * 8), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(100, 70, 30), Material = Enum.Material.Wood, Parent = area })
		makeCylinder({ Name = "DockPole", Size = Vector3.new(4, 0.8, 0.8), Position = Vector3.new(-43, -1, -45 - i * 8), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(100, 70, 30), Material = Enum.Material.Wood, Parent = area })
	end
	makePart({ Name = "Crate1", Size = Vector3.new(3, 3, 3), Position = Vector3.new(-36, 2, -48), Color = Color3.fromRGB(160, 120, 60), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "Crate2", Size = Vector3.new(3, 3, 3), Position = Vector3.new(-36, 2, -52), Color = Color3.fromRGB(140, 100, 50), Material = Enum.Material.Wood, Parent = area })

	-- Timed run course near dock (for Medium lettuce #12)
	local timedRunStart = makePart({
		Name = "TimedRunStart",
		Size = Vector3.new(4, 0.5, 4),
		Position = Vector3.new(-40, 0.5, -38),
		Color = Color3.fromRGB(50, 255, 50),
		Material = Enum.Material.Neon,
		Parent = area,
	})
	makeSign(Vector3.new(-40, 0, -35), "TIMED RUN!\nTouch the green pad to start!\n10 seconds to reach the end!", area)
	-- Timed run platforms
	for i = 0, 7 do
		makePart({
			Name = "TimedRunPlat_" .. i,
			Size = Vector3.new(3, 1, 3),
			Position = Vector3.new(-40, 1 + i * 2, -42 - i * 4),
			Color = Color3.fromRGB(200, 200, 50),
			Material = Enum.Material.SmoothPlastic,
			Parent = area,
		})
	end
	local timedRunEnd = makePart({
		Name = "TimedRunEnd",
		Size = Vector3.new(4, 0.5, 4),
		Position = Vector3.new(-40, 1 + 8 * 2, -42 - 8 * 4),
		Color = Color3.fromRGB(255, 50, 50),
		Material = Enum.Material.Neon,
		Parent = area,
	})
	timedRunStart.Touched:Connect(function(hit)
		local char = hit.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local plr = hum and Players:GetPlayerFromCharacter(char)
		if plr then
			timedRunRemote:FireClient(plr, "start")
		end
	end)
	timedRunEnd.Touched:Connect(function(hit)
		local char = hit.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local plr = hum and Players:GetPlayerFromCharacter(char)
		if plr then
			timedRunRemote:FireClient(plr, "finish")
		end
	end)

	-- Rock
	makeBall({ Name = "BigRock", Size = Vector3.new(8, 6, 8), Position = Vector3.new(-55, 2, -40), Color = Color3.fromRGB(120, 120, 120), Material = Enum.Material.Slate, Parent = area })

	-- Lighthouse
	makeCylinder({ Name = "LighthouseBase", Size = Vector3.new(25, 6, 6), Position = Vector3.new(65, 12.5, -45), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(240, 240, 240), Material = Enum.Material.SmoothPlastic, Parent = area })
	makeCylinder({ Name = "LighthouseStripe1", Size = Vector3.new(3, 6.2, 6.2), Position = Vector3.new(65, 8, -45), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(200, 50, 50), Material = Enum.Material.SmoothPlastic, Parent = area })
	makeCylinder({ Name = "LighthouseStripe2", Size = Vector3.new(3, 6.2, 6.2), Position = Vector3.new(65, 16, -45), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(200, 50, 50), Material = Enum.Material.SmoothPlastic, Parent = area })
	local lhLight = makeBall({ Name = "LighthouseLight", Size = Vector3.new(4, 4, 4), Position = Vector3.new(65, 26, -45), Color = Color3.fromRGB(255, 255, 150), Material = Enum.Material.Neon, Parent = area })
	makePointLight(lhLight, Color3.fromRGB(255, 255, 200), 3, 40)

	-- Tide pool
	makePart({ Name = "TidePool", Size = Vector3.new(6, 0.3, 6), Position = Vector3.new(35, -0.1, -65), Color = Color3.fromRGB(60, 130, 180), Material = Enum.Material.Glass, Transparency = 0.3, Parent = area })

	-- Palm trees
	for _, pos in ipairs({
		Vector3.new(30, 0, -30), Vector3.new(-20, 0, -50), Vector3.new(50, 0, -40),
		Vector3.new(-60, 0, 10), Vector3.new(35, 0, 50),
	}) do
		makePalmTree(pos, area)
	end

	-- Lampposts
	for _, pos in ipairs({
		Vector3.new(-20, 0, 10), Vector3.new(20, 0, -10),
		Vector3.new(-15, 0, -30), Vector3.new(30, 0, 25),
	}) do
		makeLamppost(pos, area)
	end

	makeSign(Vector3.new(10, 0, 20), "Welcome to Spawn Island!\nFind all the lettuces!", area)
	makeSign(Vector3.new(60, 0, -30), "Lighthouse ahead!\nTeleporter nearby.", area)

	-- Teleporter to Mountain
	makeTeleporter(Vector3.new(70, 0.5, -55), Vector3.new(490, 0.5, 0), "Mountain", Color3.fromRGB(80, 200, 80), area)
end

--------------------------------------------------------------
-- BUILD AREA 2: MOUNTAIN (center 500, 0, 0)
--------------------------------------------------------------
local function buildMountain()
	local area = Instance.new("Folder")
	area.Name = "Mountain"
	area.Parent = worldFolder

	-- Mountain ground
	makePart({ Name = "MountainGround", Size = Vector3.new(200, 2, 200), Position = Vector3.new(500, -1, 0), Color = Color3.fromRGB(100, 80, 50), Material = Enum.Material.Ground, Parent = area })

	-- Forest ground patch
	makePart({ Name = "ForestGround", Size = Vector3.new(60, 0.5, 60), Position = Vector3.new(500, 0.25, -25), Color = Color3.fromRGB(50, 120, 30), Material = Enum.Material.Grass, Parent = area })

	-- Underground hole for Error lettuce #39 (1-stud hole near forest)
	makePart({
		Name = "UndergroundRoom",
		Size = Vector3.new(10, 4, 10),
		Position = Vector3.new(505, -4, -30),
		Color = Color3.fromRGB(40, 30, 25),
		Material = Enum.Material.Slate,
		Parent = area,
	})
	-- Hole in ground (1 stud gap)
	makePart({
		Name = "GroundHole",
		Size = Vector3.new(1, 0.5, 1),
		Position = Vector3.new(505, 0.25, -28),
		Color = Color3.fromRGB(50, 120, 30),
		Material = Enum.Material.Grass,
		Transparency = 1,
		CanCollide = false,
		Parent = area,
	})

	-- Base camp
	makePart({ Name = "TentFloor", Size = Vector3.new(8, 0.3, 6), Position = Vector3.new(490, 0.15, 15), Color = Color3.fromRGB(180, 140, 80), Material = Enum.Material.Fabric, Parent = area })
	makePart({ Name = "TentWall1", Size = Vector3.new(8, 5, 0.3), Position = Vector3.new(490, 2.65, 12), Orientation = Vector3.new(-15, 0, 0), Color = Color3.fromRGB(220, 160, 80), Material = Enum.Material.Fabric, Parent = area })
	makePart({ Name = "TentWall2", Size = Vector3.new(8, 5, 0.3), Position = Vector3.new(490, 2.65, 18), Orientation = Vector3.new(15, 0, 0), Color = Color3.fromRGB(220, 160, 80), Material = Enum.Material.Fabric, Parent = area })
	makePart({ Name = "CampfireRing", Size = Vector3.new(3, 0.5, 3), Position = Vector3.new(485, 0.25, 10), Color = Color3.fromRGB(80, 80, 80), Material = Enum.Material.Slate, Parent = area })
	local fire = makePart({ Name = "CampfireFire", Size = Vector3.new(1.5, 2, 1.5), Position = Vector3.new(485, 1.5, 10), Color = Color3.fromRGB(255, 130, 20), Material = Enum.Material.Neon, Parent = area })
	makePointLight(fire, Color3.fromRGB(255, 150, 50), 1.5, 15)

	-- River
	for i = 0, 8 do
		makePart({ Name = "River", Size = Vector3.new(6, 0.3, 10), Position = Vector3.new(475, -0.15, -20 + i * 10), Color = Color3.fromRGB(40, 100, 180), Material = Enum.Material.Glass, Transparency = 0.3, Parent = area })
	end
	for i = 0, 3 do
		makePart({ Name = "SteppingStone", Size = Vector3.new(3, 1, 3), Position = Vector3.new(475, 0.5, 30 + i * 5), Color = Color3.fromRGB(130, 130, 130), Material = Enum.Material.Slate, Parent = area })
	end

	-- Waterfall
	makePart({ Name = "WaterfallCliff", Size = Vector3.new(12, 20, 4), Position = Vector3.new(480, 10, -22), Color = Color3.fromRGB(120, 100, 70), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "WaterfallWater", Size = Vector3.new(6, 18, 1), Position = Vector3.new(480, 10, -19.5), Color = Color3.fromRGB(60, 150, 255), Material = Enum.Material.Glass, Transparency = 0.4, Parent = area })

	-- Mountain tiers
	makePart({ Name = "MountainBase", Size = Vector3.new(60, 10, 60), Position = Vector3.new(510, 5, 0), Color = Color3.fromRGB(110, 90, 60), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "MountainMid", Size = Vector3.new(40, 15, 40), Position = Vector3.new(510, 17.5, 0), Color = Color3.fromRGB(120, 100, 70), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "MountainTop", Size = Vector3.new(20, 20, 20), Position = Vector3.new(510, 35, 0), Color = Color3.fromRGB(130, 110, 80), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "MountainPeak", Size = Vector3.new(8, 10, 8), Position = Vector3.new(510, 50, 0), Color = Color3.fromRGB(200, 200, 200), Material = Enum.Material.Slate, Parent = area })

	-- Stairs up mountain
	for i = 0, 14 do
		makePart({
			Name = "Stair_" .. i,
			Size = Vector3.new(4, 1, 3),
			Position = Vector3.new(525, 1 + i * 3, -30 + i * 2),
			Color = Color3.fromRGB(100, 85, 55),
			Material = Enum.Material.Slate,
			Parent = area,
		})
	end

	-- Cave system
	makePart({ Name = "CaveEntrance", Size = Vector3.new(10, 8, 2), Position = Vector3.new(540, 4, 20), Color = Color3.fromRGB(60, 50, 40), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "CaveFloor", Size = Vector3.new(20, 1, 30), Position = Vector3.new(540, -0.5, 30), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "CaveRoof", Size = Vector3.new(20, 1, 30), Position = Vector3.new(540, 8.5, 30), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Slate, Parent = area })
	-- Cave ceiling gap for Error lettuce #37 (0.3 stud gap)
	makePart({
		Name = "CaveCeilingGap",
		Size = Vector3.new(2, 0.3, 2),
		Position = Vector3.new(540, 9.2, 35),
		Color = Color3.fromRGB(50, 40, 35),
		Material = Enum.Material.Slate,
		Transparency = 1,
		CanCollide = false,
		Parent = area,
	})
	makePart({ Name = "CaveWallL", Size = Vector3.new(1, 9, 30), Position = Vector3.new(530, 4, 30), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "CaveWallR", Size = Vector3.new(1, 9, 30), Position = Vector3.new(550, 4, 30), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Slate, Parent = area })

	-- Deep cave
	makePart({ Name = "DeepCaveFloor", Size = Vector3.new(16, 1, 16), Position = Vector3.new(545, -8.5, 25), Color = Color3.fromRGB(40, 30, 50), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "DeepCaveRoof", Size = Vector3.new(16, 1, 16), Position = Vector3.new(545, -1.5, 25), Color = Color3.fromRGB(40, 30, 50), Material = Enum.Material.Slate, Parent = area })
	makeWedge({ Name = "CaveRamp", Size = Vector3.new(6, 8, 10), Position = Vector3.new(540, -4, 20), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Slate, Parent = area })
	for i = 1, 4 do
		makePart({
			Name = "Crystal",
			Size = Vector3.new(1, 3 + i * 0.5, 1),
			Position = Vector3.new(542 + i * 2, -7, 25 + i),
			Orientation = Vector3.new(0, 0, math.random(-15, 15)),
			Color = Color3.fromRGB(100, 50, 200),
			Material = Enum.Material.Neon,
			Transparency = 0.3,
			Parent = area,
		})
	end

	-- Reverse controls room for Medium lettuce #15
	makePart({ Name = "ReverseFloor", Size = Vector3.new(15, 1, 20), Position = Vector3.new(540, -0.5, 43), Color = Color3.fromRGB(60, 50, 40), Material = Enum.Material.Slate, Parent = area })
	makeSign(Vector3.new(540, 0, 38), "REVERSE ROOM\nGo LEFT to find the lettuce\n(or maybe RIGHT?)", area)
	makeSign(Vector3.new(535, 0, 45), "The lettuce is to the RIGHT ->", area) -- Lies, it's to the left
	makeSign(Vector3.new(545, 0, 45), "<- NOT this way!", area) -- Also lies, lettuce IS this way (far back left)

	-- Thin path from Mountain to Dark Realm
	for i = 0, 41 do
		makePart({
			Name = "PathToDark_" .. i,
			Size = Vector3.new(10, 1, 4),
			Position = Vector3.new(570 + i * 10, 0, 0),
			Color = Color3.fromRGB(60, 50, 40),
			Material = Enum.Material.Slate,
			Parent = area,
		})
	end
	makeSign(Vector3.new(575, 0, 3), "Path to Dark Realm ->\nStay on the path...", area)

	-- Rope bridge
	for i = 0, 9 do
		makePart({ Name = "BridgePlank", Size = Vector3.new(5, 1, 2), Position = Vector3.new(515 + i * 3, -1 + math.sin(i * 0.5) * 0.5, 50), Color = Color3.fromRGB(130, 90, 40), Material = Enum.Material.Wood, Parent = area })
	end
	makePart({ Name = "BridgePost1", Size = Vector3.new(1, 5, 1), Position = Vector3.new(515, 1.5, 50), Color = Color3.fromRGB(100, 70, 30), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "BridgePost2", Size = Vector3.new(1, 5, 1), Position = Vector3.new(542, 1.5, 50), Color = Color3.fromRGB(100, 70, 30), Material = Enum.Material.Wood, Parent = area })
	makePart({ Name = "Gorge", Size = Vector3.new(30, 8, 8), Position = Vector3.new(527, -6, 50), Color = Color3.fromRGB(50, 40, 30), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "GorgeLedge", Size = Vector3.new(5, 1, 3), Position = Vector3.new(525, -3.5, 55), Color = Color3.fromRGB(90, 80, 60), Material = Enum.Material.Slate, Parent = area })

	-- Mining area
	makePart({ Name = "MiningGround", Size = Vector3.new(20, 0.5, 20), Position = Vector3.new(555, 0.25, -10), Color = Color3.fromRGB(80, 70, 50), Material = Enum.Material.Ground, Parent = area })
	-- Minecart with CanCollide=false bottom for Error lettuce #44
	makePart({ Name = "MinecartBody", Size = Vector3.new(4, 2, 3), Position = Vector3.new(555, 1.5, -15), Color = Color3.fromRGB(120, 100, 80), Material = Enum.Material.Metal, Parent = area })
	makePart({ Name = "MinecartBottom", Size = Vector3.new(4, 0.3, 3), Position = Vector3.new(555, 0.5, -15), Color = Color3.fromRGB(120, 100, 80), Material = Enum.Material.Metal, CanCollide = false, Transparency = 0, Parent = area })
	makePart({ Name = "Rail1", Size = Vector3.new(20, 0.2, 0.3), Position = Vector3.new(555, 0.6, -14), Color = Color3.fromRGB(100, 100, 110), Material = Enum.Material.Metal, Parent = area })
	makePart({ Name = "Rail2", Size = Vector3.new(20, 0.2, 0.3), Position = Vector3.new(555, 0.6, -16), Color = Color3.fromRGB(100, 100, 110), Material = Enum.Material.Metal, Parent = area })

	-- Pine trees
	for _, pos in ipairs({
		Vector3.new(500, 0, -25), Vector3.new(510, 0, -35), Vector3.new(495, 0, -40),
		Vector3.new(505, 0, -45), Vector3.new(515, 0, -30), Vector3.new(488, 0, -20),
	}) do
		makePineTree(pos, area)
	end

	-- Hollow log (for Error lettuce #40)
	makeCylinder({
		Name = "HollowLog",
		Size = Vector3.new(8, 4, 4),
		Position = Vector3.new(495, 2, -40),
		Orientation = Vector3.new(0, 90, 90),
		Color = Color3.fromRGB(90, 60, 30),
		Material = Enum.Material.Wood,
		Parent = area,
	})

	-- Mushrooms
	for i = 1, 5 do
		makeCylinder({ Name = "MushroomStem", Size = Vector3.new(3, 1, 1), Position = Vector3.new(508 + i * 2, 1.5, -33 - i), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(220, 200, 170), Material = Enum.Material.SmoothPlastic, Parent = area })
		makeBall({ Name = "MushroomCap", Size = Vector3.new(3, 2, 3), Position = Vector3.new(508 + i * 2, 3.5, -33 - i), Color = Color3.fromRGB(200, 50 + i * 20, 50), Material = Enum.Material.SmoothPlastic, Parent = area })
	end

	-- Hedge Maze
	local mazeCenter = Vector3.new(470, 0, -10)
	local wallH = 5
	local wallThick = 1
	local mazeColor = Color3.fromRGB(30, 100, 20)
	local mazeMat = Enum.Material.Grass
	makePart({ Name = "MazeN", Size = Vector3.new(40, wallH, wallThick), Position = mazeCenter + Vector3.new(0, wallH/2, -20), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeS", Size = Vector3.new(40, wallH, wallThick), Position = mazeCenter + Vector3.new(0, wallH/2, 20), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeW", Size = Vector3.new(wallThick, wallH, 40), Position = mazeCenter + Vector3.new(-20, wallH/2, 0), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeE1", Size = Vector3.new(wallThick, wallH, 16), Position = mazeCenter + Vector3.new(20, wallH/2, -12), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeE2", Size = Vector3.new(wallThick, wallH, 16), Position = mazeCenter + Vector3.new(20, wallH/2, 12), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI1", Size = Vector3.new(20, wallH, wallThick), Position = mazeCenter + Vector3.new(-5, wallH/2, -10), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI2", Size = Vector3.new(wallThick, wallH, 15), Position = mazeCenter + Vector3.new(-10, wallH/2, -5), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI3", Size = Vector3.new(15, wallH, wallThick), Position = mazeCenter + Vector3.new(5, wallH/2, 0), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI4", Size = Vector3.new(wallThick, wallH, 12), Position = mazeCenter + Vector3.new(0, wallH/2, 8), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI5", Size = Vector3.new(12, wallH, wallThick), Position = mazeCenter + Vector3.new(8, wallH/2, 10), Color = mazeColor, Material = mazeMat, Parent = area })
	makePart({ Name = "MazeI6", Size = Vector3.new(wallThick, wallH, 10), Position = mazeCenter + Vector3.new(10, wallH/2, -5), Color = mazeColor, Material = mazeMat, Parent = area })

	-- Cliff
	makePart({ Name = "CliffWall", Size = Vector3.new(4, 30, 10), Position = Vector3.new(532, 15, 60), Color = Color3.fromRGB(120, 100, 70), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "CliffLedge", Size = Vector3.new(4, 1, 3), Position = Vector3.new(530, 25, 60), Color = Color3.fromRGB(130, 110, 80), Material = Enum.Material.Slate, Parent = area })

	-- Signs
	makeSign(Vector3.new(490, 0, 0), "Welcome to the Mountain!\nExplore carefully.", area)
	makeSign(Vector3.new(495, 0, -5), "Forest Trail ->\nWatch your step!", area)
	makeSign(Vector3.new(540, 0, 18), "Dark cave ahead...\nPortal lies within.", area)
	makeSign(Vector3.new(490, 0, -10), "Hedge maze entrance\nto the west!", area)

	-- Teleporter back to island
	makeTeleporter(Vector3.new(490, 0.5, -50), Vector3.new(0, 0.5, 0), "Spawn Island", Color3.fromRGB(100, 200, 255), area)
end

--------------------------------------------------------------
-- BUILD AREA 3: DARK REALM (center 1000, 0, 0)
--------------------------------------------------------------
local function buildDarkRealm()
	local area = Instance.new("Folder")
	area.Name = "DarkRealm"
	area.Parent = worldFolder

	-- Dark ground (with a gap at edge for Error lettuce #45)
	makePart({ Name = "DarkGround", Size = Vector3.new(180, 2, 180), Position = Vector3.new(1030, -1, 0), Color = Color3.fromRGB(25, 20, 30), Material = Enum.Material.Slate, Parent = area })
	-- Gap in ground for Error lettuce #45
	makePart({
		Name = "DarkGroundGap",
		Size = Vector3.new(2, 2, 2),
		Position = Vector3.new(1066, -1, 0),
		Color = Color3.fromRGB(25, 20, 30),
		Material = Enum.Material.Slate,
		Transparency = 1,
		CanCollide = false,
		Parent = area,
	})
	-- Underground pocket for Error lettuce #45
	makePart({
		Name = "VoidPeekRoom",
		Size = Vector3.new(6, 3, 6),
		Position = Vector3.new(1066, -3, 0),
		Color = Color3.fromRGB(20, 15, 25),
		Material = Enum.Material.Slate,
		Parent = area,
	})

	-- Fog floor
	makePart({ Name = "FogFloor", Size = Vector3.new(180, 0.5, 180), Position = Vector3.new(1030, 0.3, 0), Color = Color3.fromRGB(40, 20, 60), Material = Enum.Material.Glass, Transparency = 0.7, Parent = area })

	-- Portal entrance
	makePart({ Name = "PortalPlatform", Size = Vector3.new(12, 1, 12), Position = Vector3.new(1000, 0.5, 0), Color = Color3.fromRGB(80, 30, 120), Material = Enum.Material.Neon, Parent = area })
	makePart({ Name = "PortalArchL", Size = Vector3.new(1.5, 10, 1.5), Position = Vector3.new(997, 6, 0), Color = Color3.fromRGB(60, 20, 80), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "PortalArchR", Size = Vector3.new(1.5, 10, 1.5), Position = Vector3.new(1003, 6, 0), Color = Color3.fromRGB(60, 20, 80), Material = Enum.Material.Slate, Parent = area })
	makePart({ Name = "PortalArchTop", Size = Vector3.new(8, 1.5, 2), Position = Vector3.new(1000, 11.5, 0), Color = Color3.fromRGB(100, 40, 140), Material = Enum.Material.Neon, Parent = area })

	-- Dark corridors
	for i = 0, 4 do
		makePart({ Name = "CorridorFloor_" .. i, Size = Vector3.new(10, 1, 15), Position = Vector3.new(1010 + i * 10, 0.5, 30), Color = Color3.fromRGB(30, 25, 35), Material = Enum.Material.Slate, Parent = area })
		makePart({ Name = "CorridorWallL_" .. i, Size = Vector3.new(1, 8, 15), Position = Vector3.new(1005 + i * 10, 5, 30), Color = Color3.fromRGB(35, 30, 40), Material = Enum.Material.Slate, Parent = area })
		makePart({ Name = "CorridorWallR_" .. i, Size = Vector3.new(1, 8, 15), Position = Vector3.new(1015 + i * 10, 5, 30), Color = Color3.fromRGB(35, 30, 40), Material = Enum.Material.Slate, Parent = area })
		makePart({ Name = "CorridorCeiling_" .. i, Size = Vector3.new(10, 1, 15), Position = Vector3.new(1010 + i * 10, 9.5, 30), Color = Color3.fromRGB(30, 25, 35), Material = Enum.Material.Slate, Parent = area })
	end
	-- Missing floor tile for Error lettuce #41
	makePart({
		Name = "MissingFloor",
		Size = Vector3.new(3, 1, 3),
		Position = Vector3.new(1035, 0.5, 25),
		Color = Color3.fromRGB(30, 25, 35),
		Material = Enum.Material.Slate,
		Transparency = 1,
		CanCollide = false,
		Parent = area,
	})

	-- Button hunt room for Medium lettuce #13
	local buttonRoom = Instance.new("Folder")
	buttonRoom.Name = "ButtonRoom"
	buttonRoom.Parent = area
	makePart({ Name = "BtnRoomFloor", Size = Vector3.new(20, 1, 15), Position = Vector3.new(1010, 0.5, 30), Color = Color3.fromRGB(30, 25, 35), Material = Enum.Material.Slate, Parent = buttonRoom })
	local buttonPositions = {
		Vector3.new(1005, 2, 25), Vector3.new(1015, 2, 35), Vector3.new(1008, 5, 30),
		Vector3.new(1012, 2, 28), Vector3.new(1018, 4, 33),
	}
	for i, bPos in ipairs(buttonPositions) do
		local btn = makePart({
			Name = "HuntButton_" .. i,
			Size = Vector3.new(1, 1, 1),
			Position = bPos,
			Color = Color3.fromRGB(255, 100, 30),
			Material = Enum.Material.Neon,
			Parent = buttonRoom,
		})
		local btnBB = Instance.new("BillboardGui")
		btnBB.Size = UDim2.new(2, 0, 0.8, 0)
		btnBB.StudsOffset = Vector3.new(0, 1.5, 0)
		btnBB.Parent = btn
		local btnLabel = Instance.new("TextLabel")
		btnLabel.Size = UDim2.new(1, 0, 1, 0)
		btnLabel.BackgroundTransparency = 1
		btnLabel.Text = "Button " .. i
		btnLabel.TextColor3 = Color3.fromRGB(255, 200, 50)
		btnLabel.TextScaled = true
		btnLabel.Font = Enum.Font.GothamBold
		btnLabel.TextStrokeTransparency = 0.5
		btnLabel.Parent = btnBB
		btn.Touched:Connect(function(hit)
			local char = hit.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = hum and Players:GetPlayerFromCharacter(char)
			if plr then
				buttonHuntRemote:FireClient(plr, i)
			end
		end)
	end

	-- Dim corridor lights
	for i = 0, 2 do
		local cLight = makePart({ Name = "CorridorLight", Size = Vector3.new(1, 0.3, 1), Position = Vector3.new(1015 + i * 15, 9, 30), Color = Color3.fromRGB(120, 40, 160), Material = Enum.Material.Neon, Parent = area })
		makePointLight(cLight, Color3.fromRGB(120, 40, 160), 0.5, 10)
	end

	-- Hint sign for code door
	makeSign(Vector3.new(1025, 1, 25), "The ancient code is... 1337", area)

	-- Invisible path for Medium lettuce #14 (Transparency=1 parts)
	for i = 0, 12 do
		makePart({
			Name = "InvisPath_" .. i,
			Size = Vector3.new(3, 1, 3),
			Position = Vector3.new(1060 + i * 3, 0.5, -50 - i * 2),
			Color = Color3.fromRGB(40, 20, 60),
			Material = Enum.Material.Glass,
			Transparency = 1,
			Parent = area,
		})
	end

	-- Floating platforms
	for i = 0, 5 do
		local fp = makePart({
			Name = "FloatingPlatform_" .. i,
			Size = Vector3.new(6, 1, 6),
			Position = Vector3.new(1010 + i * 8, 10 + i * 3, 40 + (i % 2) * 5),
			Color = Color3.fromRGB(50, 30, 70),
			Material = Enum.Material.Slate,
			Parent = area,
		})
		if i % 2 == 0 then
			makePointLight(fp, Color3.fromRGB(100, 50, 150), 0.5, 8)
		end
	end

	-- Lava chamber
	makePart({ Name = "LavaChamberFloor", Size = Vector3.new(40, 1, 30), Position = Vector3.new(1020, -0.5, -30), Color = Color3.fromRGB(200, 60, 10), Material = Enum.Material.Neon, Parent = area })
	for i = 0, 4 do
		makePart({ Name = "LavaSafe_" .. i, Size = Vector3.new(4, 2, 4), Position = Vector3.new(1005 + i * 8, 1.5, -25 - (i % 2) * 10), Color = Color3.fromRGB(50, 40, 40), Material = Enum.Material.Slate, Parent = area })
	end
	for i = 0, 9 do
		makePart({ Name = "LavaWalk_" .. i, Size = Vector3.new(1, 1.5, 1), Position = Vector3.new(1025, 1, -35 - i * 2), Color = Color3.fromRGB(60, 50, 50), Material = Enum.Material.Slate, Parent = area })
	end

	-- Ruins
	for i = 0, 3 do
		makePart({ Name = "RuinPillar_" .. i, Size = Vector3.new(2, 8 - i, 2), Position = Vector3.new(1050 + i * 5, (8 - i) / 2, 10 + (i % 2) * 5), Color = Color3.fromRGB(70, 60, 50), Material = Enum.Material.Slate, Parent = area })
	end
	for i = 1, 5 do
		makePart({ Name = "Rubble_" .. i, Size = Vector3.new(2 + i * 0.3, 1.5, 2 + i * 0.2), Position = Vector3.new(1052 + i * 2, 0.75, 8 + i), Orientation = Vector3.new(0, i * 30, 0), Color = Color3.fromRGB(60, 50, 45), Material = Enum.Material.Slate, Parent = area })
	end

	-- Vault
	makePart({ Name = "VaultExterior", Size = Vector3.new(12, 10, 12), Position = Vector3.new(1050, 5, -35), Color = Color3.fromRGB(40, 40, 50), Material = Enum.Material.DiamondPlate, Parent = area })
	local vaultDoor = makePart({ Name = "VaultDoor", Size = Vector3.new(5, 7, 0.5), Position = Vector3.new(1050, 3.5, -29), Color = Color3.fromRGB(80, 80, 100), Material = Enum.Material.DiamondPlate, Parent = area })
	local vdGui = Instance.new("SurfaceGui")
	vdGui.Face = Enum.NormalId.Front
	vdGui.Parent = vaultDoor
	local vdLabel = Instance.new("TextLabel")
	vdLabel.Size = UDim2.new(1, 0, 1, 0)
	vdLabel.BackgroundTransparency = 1
	vdLabel.Text = "VAULT\n3 Keys Required"
	vdLabel.TextColor3 = Color3.fromRGB(255, 50, 50)
	vdLabel.TextScaled = true
	vdLabel.Font = Enum.Font.GothamBold
	vdLabel.Parent = vdGui

	-- 3 Keys
	local keyPositions = {
		Vector3.new(1015, 2, 35),
		Vector3.new(1045, 2, -20),
		Vector3.new(1060, 2, 5),
	}
	for i, kPos in ipairs(keyPositions) do
		local key = makePart({
			Name = "VaultKey_" .. i,
			Size = Vector3.new(1.5, 1.5, 0.5),
			Position = kPos,
			Color = Color3.fromRGB(255, 200, 50),
			Material = Enum.Material.Neon,
			Parent = area,
		})
		local keyBB = Instance.new("BillboardGui")
		keyBB.Size = UDim2.new(3, 0, 1, 0)
		keyBB.StudsOffset = Vector3.new(0, 2, 0)
		keyBB.Parent = key
		local keyLabel = Instance.new("TextLabel")
		keyLabel.Size = UDim2.new(1, 0, 1, 0)
		keyLabel.BackgroundTransparency = 1
		keyLabel.Text = "Key " .. i .. "/3"
		keyLabel.TextColor3 = Color3.fromRGB(255, 200, 50)
		keyLabel.TextScaled = true
		keyLabel.Font = Enum.Font.GothamBold
		keyLabel.TextStrokeTransparency = 0.5
		keyLabel.Parent = keyBB

		key.Touched:Connect(function(hit)
			local char = hit.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = hum and Players:GetPlayerFromCharacter(char)
			if plr then
				collectKeyRemote:FireClient(plr, i)
			end
		end)
	end

	-- Invisible wall with gap for Error lettuce #42
	makePart({
		Name = "InvisibleWall",
		Size = Vector3.new(8, 6, 1),
		Position = Vector3.new(1070, 2.5, 44),
		Color = Color3.fromRGB(10, 8, 15),
		Material = Enum.Material.Slate,
		Transparency = 1,
		CanCollide = true,
		Parent = area,
	})
	-- Gap in the invisible wall (left side)
	makePart({
		Name = "InvisWallGap",
		Size = Vector3.new(1, 6, 1),
		Position = Vector3.new(1066, 2.5, 44),
		Color = Color3.fromRGB(10, 8, 15),
		Material = Enum.Material.Slate,
		Transparency = 1,
		CanCollide = false,
		Parent = area,
	})

	-- 40-platform Obby Tower
	for i = 0, 39 do
		local angle = i * 0.5
		local radius = 8
		local oP = makePart({
			Name = "DarkObby_" .. i,
			Size = Vector3.new(4, 1, 4),
			Position = Vector3.new(1060 + math.cos(angle) * radius, 3 + i * 2, -15 + math.sin(angle) * radius),
			Color = Color3.fromRGB(60, 30, 80),
			Material = Enum.Material.SmoothPlastic,
			Parent = area,
		})
		if i == 39 then
			oP.Color = Color3.fromRGB(255, 50, 50)
			oP.Material = Enum.Material.Neon
		end
	end

	-- Signs
	makeSign(Vector3.new(1005, 0, 5), "Welcome to the Dark Realm.\nBeware...", area)

	-- Teleporter back
	makeTeleporter(Vector3.new(995, 0.5, -5), Vector3.new(0, 0.5, 0), "Spawn Island", Color3.fromRGB(100, 200, 255), area)
end

--------------------------------------------------------------
-- BUILD OFF-MAP OBBIES (Hard tier, 20 lettuces)
--------------------------------------------------------------
local function buildObbies()
	local obbyFolder = Instance.new("Folder")
	obbyFolder.Name = "Obbies"
	obbyFolder.Parent = worldFolder

	-- Spawn Island obbies (5) - Lettuce IDs 16-20
	-- Obby 1: From island edge south-west, 15 platforms
	buildObby(Vector3.new(-90, 5, 70), Vector3.new(0, 0.3, 1).Unit, 15, 4, 3, obbyFolder, -25)
	-- Obby 2: From dock south, 20 platforms
	buildObby(Vector3.new(-40, 5, -85), Vector3.new(0, 0.3, -1).Unit, 20, 4, 2.5, obbyFolder, -25)
	-- Obby 3: From lighthouse east, 18 platforms
	buildObby(Vector3.new(90, 5, -75), Vector3.new(1, 0.3, -0.5).Unit, 18, 4, 3, obbyFolder, -25)
	-- Obby 4: From garden NE, 25 platforms
	buildObby(Vector3.new(55, 5, 80), Vector3.new(0.5, 0.3, 1).Unit, 25, 4, 2, obbyFolder, -25)
	-- Obby 5: From fence west, 18 platforms
	buildObby(Vector3.new(-80, 5, 50), Vector3.new(-1, 0.3, 0.5).Unit, 18, 4, 3, obbyFolder, -25)

	-- Mountain obbies (8) - Lettuce IDs 21-28
	-- Obby 6: From cave exit east, 20 platforms
	buildObby(Vector3.new(555, 5, 55), Vector3.new(1, 0.3, 1).Unit, 20, 4, 3, obbyFolder, -25)
	-- Obby 7: From cliff edge south, 30 platforms going UP
	buildObby(Vector3.new(530, 25, 70), Vector3.new(0, 0.5, 1).Unit, 30, 4, 2.5, obbyFolder, -5)
	-- Obby 8: Under bridge east, 25 platforms
	buildObby(Vector3.new(545, -3, 55), Vector3.new(0, -0.1, 1).Unit, 25, 3.5, 2.5, obbyFolder, -35)
	-- Obby 9: Mining area SE, 22 platforms
	buildObby(Vector3.new(570, 5, -35), Vector3.new(1, 0.2, -1).Unit, 22, 4, 3, obbyFolder, -25)
	-- Obby 10: Behind waterfall west, 35 platforms
	buildObby(Vector3.new(460, 10, -40), Vector3.new(-1, 0.3, -1).Unit, 35, 4, 2, obbyFolder, -20)
	-- Obby 11: Summit north, 40 platforms
	buildObby(Vector3.new(510, 55, -20), Vector3.new(0, 0.15, -1).Unit, 40, 3.5, 2, obbyFolder, 25)
	-- Obby 12: Forest edge west, 22 platforms
	buildObby(Vector3.new(465, 5, -60), Vector3.new(-1, 0.2, -1).Unit, 22, 4, 3, obbyFolder, -25)
	-- Obby 13: Gorge south, 28 platforms
	buildObby(Vector3.new(520, -5, 65), Vector3.new(0, -0.1, 1).Unit, 28, 3.5, 2, obbyFolder, -35)

	-- Dark Realm obbies (7) - Lettuce IDs 29-35
	-- Obby 14: Corridor exit east, 30 platforms
	buildObby(Vector3.new(1055, 5, 55), Vector3.new(1, 0.3, 1).Unit, 30, 4, 2.5, obbyFolder, -25)
	-- Obby 15: Floating platform high, 35 platforms
	buildObby(Vector3.new(1050, 25, 55), Vector3.new(0, 0.3, 1).Unit, 35, 3.5, 2, obbyFolder, -5)
	-- Obby 16: Lava chamber edge south, 40 platforms
	buildObby(Vector3.new(1000, 5, -55), Vector3.new(0, 0.2, -1).Unit, 40, 3.5, 2, obbyFolder, -25)
	-- Obby 17: Ruins east, 32 platforms
	buildObby(Vector3.new(1070, 5, 25), Vector3.new(1, 0.3, 0).Unit, 32, 4, 2.5, obbyFolder, -25)
	-- Obby 18: Far east void, 38 platforms
	buildObby(Vector3.new(1090, 5, -20), Vector3.new(1, 0.1, -0.5).Unit, 38, 3.5, 2, obbyFolder, -25)
	-- Obby 19: Fog south, 36 platforms
	buildObby(Vector3.new(1040, 5, -65), Vector3.new(0, 0.1, -1).Unit, 36, 3.5, 2.5, obbyFolder, -25)
	-- Obby 20: Dark tower spiral, 45 platforms
	buildObby(Vector3.new(1070, 10, -40), Vector3.new(0, 0.5, -1).Unit, 45, 3, 2, obbyFolder, -20)
end

--------------------------------------------------------------
-- BUILD INTENSE OBBIES (Intense tier, 5 lettuces)
--------------------------------------------------------------
local function buildIntenseObbies()
	local intenseFolder = Instance.new("Folder")
	intenseFolder.Name = "IntenseObbies"
	intenseFolder.Parent = worldFolder

	-- Intense #46: Gauntlet (Spawn Island) - glitch wall + 30 platform obby
	-- Glitch entry wall
	makePart({
		Name = "GauntletEntry",
		Size = Vector3.new(0.1, 8, 6),
		Position = Vector3.new(-85, 4, -25),
		Color = Color3.fromRGB(80, 170, 60),
		Material = Enum.Material.Grass,
		Parent = intenseFolder,
	})
	buildObby(Vector3.new(-95, 5, -30), Vector3.new(-1, 0.5, 0).Unit, 30, 3.5, 2, intenseFolder, -25)

	-- Intense #47: Labyrinth (Mountain) - maze + obby
	buildObby(Vector3.new(440, 5, -80), Vector3.new(-1, 0.3, -1).Unit, 40, 3, 2, intenseFolder, -25)

	-- Intense #48: Nightmare (Dark Realm) - 45 platforms with kill walls
	local nightmareStart = Vector3.new(1100, 5, 0)
	for i = 0, 44 do
		local t = i / 44
		local sz = 3.5 - t * 1.5
		local pos = nightmareStart + Vector3.new(i * 6, math.sin(i * 0.3) * 2, math.cos(i * 0.5) * 3)
		makePart({
			Name = "NightPlat_" .. i,
			Size = Vector3.new(sz, 1, sz),
			Position = pos,
			Color = Color3.fromRGB(60, 20, 40),
			Material = Enum.Material.SmoothPlastic,
			Parent = intenseFolder,
		})
		-- Kill walls on sides every 5 platforms
		if i % 5 == 0 and i > 0 then
			makeKillBrick({
				Name = "NightKillWall_" .. i,
				Size = Vector3.new(1, 6, sz + 4),
				Position = pos + Vector3.new(0, 3, sz + 2),
				Parent = intenseFolder,
			})
		end
	end
	makeKillBrick({
		Name = "NightKillFloor",
		Size = Vector3.new(300, 2, 50),
		Position = Vector3.new(nightmareStart.X + 130, -25, nightmareStart.Z),
		Parent = intenseFolder,
	})

	-- Intense #49: Architect (Mountain) - 50 platform obby
	buildObby(Vector3.new(580, 5, 35), Vector3.new(1, 0.4, 0.5).Unit, 50, 3, 1.5, intenseFolder, -25)

	-- Intense #50: Phantom Lord (Dark Realm) - invisible path then obby
	for i = 0, 8 do
		makePart({
			Name = "PhantomInvis_" .. i,
			Size = Vector3.new(3, 1, 3),
			Position = Vector3.new(960 - i * 3, 1, -30 - i * 3),
			Color = Color3.fromRGB(40, 20, 60),
			Material = Enum.Material.Glass,
			Transparency = 1,
			Parent = intenseFolder,
		})
	end
	buildObby(Vector3.new(935, 5, -55), Vector3.new(-1, 0.4, -1).Unit, 30, 3, 2, intenseFolder, -25)
end

--------------------------------------------------------------
-- BUILD INSANE + SUPREME + MEGADEATH + FINAL OBBIES
--------------------------------------------------------------
local function buildEndgameObbies()
	local endFolder = Instance.new("Folder")
	endFolder.Name = "EndgameObbies"
	endFolder.Parent = worldFolder

	-- Insane #51: Pixel Perfect (Mountain) - 60 platforms, 1.5 stud, frame-perfect
	local pp_start = Vector3.new(510, 56, 0)
	for i = 0, 59 do
		local angle = i * 0.4
		local radius = 5
		makePart({
			Name = "PixelPlat_" .. i,
			Size = Vector3.new(1.5, 1, 1.5),
			Position = pp_start + Vector3.new(math.cos(angle) * radius, i * 2, math.sin(angle) * radius),
			Color = Color3.fromRGB(15, 15, 15),
			Material = Enum.Material.SmoothPlastic,
			Parent = endFolder,
		})
	end
	makeKillBrick({
		Name = "PixelKill",
		Size = Vector3.new(40, 2, 40),
		Position = Vector3.new(510, 25, 0),
		Parent = endFolder,
	})

	-- Insane #52: Frame 1 (Dark Realm) - 70 platforms, 1.2 stud
	local f1_start = Vector3.new(1060, 83, -15)
	for i = 0, 69 do
		local angle = i * 0.3
		local radius = 6
		makePart({
			Name = "Frame1Plat_" .. i,
			Size = Vector3.new(1.2, 1, 1.2),
			Position = f1_start + Vector3.new(math.cos(angle) * radius, i * 1.8, math.sin(angle) * radius),
			Color = Color3.fromRGB(15, 15, 15),
			Material = Enum.Material.SmoothPlastic,
			Parent = endFolder,
		})
	end
	makeKillBrick({
		Name = "Frame1Kill",
		Size = Vector3.new(40, 2, 40),
		Position = Vector3.new(1060, 52, -15),
		Parent = endFolder,
	})

	-- Supreme #53: 100-platform spiral tower, shrinks from 3x3 to 1x1
	local sup_start = Vector3.new(1200, 5, 0)
	for i = 0, 99 do
		local t = i / 99
		local sz = 3 - t * 2 -- 3 -> 1
		local angle = i * 0.35
		local radius = 7
		makePart({
			Name = "SupremePlat_" .. i,
			Size = Vector3.new(sz, 1, sz),
			Position = sup_start + Vector3.new(math.cos(angle) * radius, i * 1.5, math.sin(angle) * radius),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			Parent = endFolder,
		})
	end
	makeKillBrick({
		Name = "SupremeKill",
		Size = Vector3.new(60, 2, 60),
		Position = Vector3.new(1200, -25, 0),
		Parent = endFolder,
	})

	-- Megadeath #54: 80 platforms with kill brick walls on sides, 1-stud wide paths
	local mega_start = Vector3.new(1300, 5, 0)
	for i = 0, 79 do
		local t = i / 79
		local sz = 2.5 - t * 1.5 -- 2.5 -> 1
		local pos = mega_start + Vector3.new(i * 5, math.sin(i * 0.4) * 3, math.cos(i * 0.6) * 4)
		makePart({
			Name = "MegaPlat_" .. i,
			Size = Vector3.new(sz, 1, sz),
			Position = pos,
			Color = Color3.fromRGB(180, 0, 0),
			Material = Enum.Material.Neon,
			Parent = endFolder,
		})
		-- Kill walls on both sides
		if i % 3 == 0 then
			makeKillBrick({
				Name = "MegaKillL_" .. i,
				Size = Vector3.new(1, 8, sz + 2),
				Position = pos + Vector3.new(0, 4, sz + 2),
				Parent = endFolder,
			})
			makeKillBrick({
				Name = "MegaKillR_" .. i,
				Size = Vector3.new(1, 8, sz + 2),
				Position = pos + Vector3.new(0, 4, -(sz + 2)),
				Parent = endFolder,
			})
		end
	end
	makeKillBrick({
		Name = "MegaKillFloor",
		Size = Vector3.new(500, 2, 50),
		Position = Vector3.new(mega_start.X + 200, -25, mega_start.Z),
		Parent = endFolder,
	})

	-- The Final Difficulty #55: 120+ platforms, tiny + kill walls + gaps + precision
	local final_start = Vector3.new(1400, 5, 0)
	for i = 0, 124 do
		local t = i / 124
		local sz = 2.5 - t * 1.5 -- 2.5 -> 1
		local angle = i * 0.25
		local radius = 8 + math.sin(i * 0.1) * 3
		local yOff = i * 1.5 + math.sin(i * 0.5) * 3
		local pos = final_start + Vector3.new(math.cos(angle) * radius, yOff, math.sin(angle) * radius)
		makePart({
			Name = "FinalPlat_" .. i,
			Size = Vector3.new(sz, 1, sz),
			Position = pos,
			Color = Color3.fromRGB(255, 180, 0),
			Material = Enum.Material.Neon,
			Parent = endFolder,
		})
		-- Kill walls every 4 platforms
		if i % 4 == 0 and i > 0 then
			makeKillBrick({
				Name = "FinalKillW_" .. i,
				Size = Vector3.new(sz + 4, 6, 0.5),
				Position = pos + Vector3.new(0, 3, 3),
				Parent = endFolder,
			})
		end
		-- Kill ceiling every 8 platforms
		if i % 8 == 0 and i > 0 then
			makeKillBrick({
				Name = "FinalKillC_" .. i,
				Size = Vector3.new(sz + 6, 0.5, sz + 6),
				Position = pos + Vector3.new(0, 5, 0),
				Parent = endFolder,
			})
		end
	end
	makeKillBrick({
		Name = "FinalKillFloor",
		Size = Vector3.new(60, 2, 60),
		Position = Vector3.new(1400, -25, 0),
		Parent = endFolder,
	})
end

--------------------------------------------------------------
-- LETTUCE CREATION (Hologram style - all same size neon strips)
--------------------------------------------------------------
local lettuceModels = {}

local function makeLettuceHologram(lettuceData)
	local diffColor = LettuceConfig.GetDifficultyColor(lettuceData.Difficulty)
	if not diffColor then return end

	local baseSize = 2.5

	local lettuce = Instance.new("Part")
	lettuce.Name = "Lettuce_" .. lettuceData.Id
	lettuce.Anchored = true
	lettuce.CanCollide = false
	lettuce.Size = Vector3.new(baseSize * 1.6, baseSize * 0.15, baseSize * 0.15)
	lettuce.Position = lettuceData.Position
	lettuce.Color = diffColor
	lettuce.Material = Enum.Material.Neon
	lettuce.Transparency = 0
	lettuce.TopSurface = Enum.SurfaceType.Smooth
	lettuce.BottomSurface = Enum.SurfaceType.Smooth
	lettuce.Parent = lettuceFolder

	lettuceModels[lettuceData.Id] = lettuce

	lettuce.Touched:Connect(function(hit)
		local char = hit.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local plr = hum and Players:GetPlayerFromCharacter(char)
		if plr then
			local data = getData(plr)
			if data and not data.FoundLettuces[tostring(lettuceData.Id)] then
				data.FoundLettuces[tostring(lettuceData.Id)] = true
				updateLeaderstats(plr)
				saveData(plr)

				if TopLettucesStore then
					pcall(function()
						TopLettucesStore:SetAsync(tostring(plr.UserId), getLettuceCount(plr))
					end)
				end

				lettuceFoundNotify:FireClient(plr, {
					Id = lettuceData.Id,
					Name = lettuceData.Name,
					Difficulty = lettuceData.Difficulty,
					Count = getLettuceCount(plr),
					Total = #LettuceConfig.Lettuces,
				})

				checkMilestone(plr)
			end
		end
	end)

	return lettuce
end

local function placeAllLettuces()
	for _, lettuceData in ipairs(LettuceConfig.Lettuces) do
		makeLettuceHologram(lettuceData)
	end
	print("[FindTheLettuces] Placed " .. #LettuceConfig.Lettuces .. " hologram lettuces!")
end

--------------------------------------------------------------
-- PUZZLE: CODE DOOR (Mountain cave, code = "1337")
--------------------------------------------------------------
local codeDoorOpen = false
local codeDoorWall = nil

local function buildCodeDoor()
	codeDoorWall = makePart({
		Name = "CodeDoorWall",
		Size = Vector3.new(6, 8, 2),
		Position = Vector3.new(548, 4, 32),
		Color = Color3.fromRGB(100, 50, 50),
		Material = Enum.Material.DiamondPlate,
	})
	local cdGui = Instance.new("SurfaceGui")
	cdGui.Face = Enum.NormalId.Front
	cdGui.Parent = codeDoorWall
	local cdLabel = Instance.new("TextLabel")
	cdLabel.Size = UDim2.new(1, 0, 1, 0)
	cdLabel.BackgroundTransparency = 1
	cdLabel.Text = "LOCKED\nEnter Code"
	cdLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
	cdLabel.TextScaled = true
	cdLabel.Font = Enum.Font.GothamBold
	cdLabel.Parent = cdGui

	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = 12
	cd.Parent = codeDoorWall
end

--------------------------------------------------------------
-- PUZZLE: 3-SWITCH (Mountain)
--------------------------------------------------------------
local switchWall = nil
local switchPositions = {
	Vector3.new(520, 3, -20),
	Vector3.new(505, 6, 40),
	Vector3.new(535, 2, -45),
}

local function buildSwitchPuzzle()
	switchWall = makePart({
		Name = "SwitchWall",
		Size = Vector3.new(6, 8, 2),
		Position = Vector3.new(515, 4, 42),
		Color = Color3.fromRGB(80, 80, 90),
		Material = Enum.Material.DiamondPlate,
	})
	local swGui = Instance.new("SurfaceGui")
	swGui.Face = Enum.NormalId.Front
	swGui.Parent = switchWall
	local swLabel = Instance.new("TextLabel")
	swLabel.Size = UDim2.new(1, 0, 1, 0)
	swLabel.BackgroundTransparency = 1
	swLabel.Text = "LOCKED\n0/3 Switches"
	swLabel.TextColor3 = Color3.fromRGB(255, 150, 50)
	swLabel.TextScaled = true
	swLabel.Font = Enum.Font.GothamBold
	swLabel.Name = "SwitchLabel"
	swLabel.Parent = swGui

	for i, sPos in ipairs(switchPositions) do
		local sw = makePart({
			Name = "Switch_" .. i,
			Size = Vector3.new(1.5, 1.5, 1.5),
			Position = sPos,
			Color = Color3.fromRGB(255, 100, 30),
			Material = Enum.Material.Neon,
		})
		local swBB = Instance.new("BillboardGui")
		swBB.Size = UDim2.new(3, 0, 1, 0)
		swBB.StudsOffset = Vector3.new(0, 2, 0)
		swBB.Parent = sw
		local swBBLabel = Instance.new("TextLabel")
		swBBLabel.Size = UDim2.new(1, 0, 1, 0)
		swBBLabel.BackgroundTransparency = 1
		swBBLabel.Text = "Switch " .. i
		swBBLabel.TextColor3 = Color3.fromRGB(255, 200, 50)
		swBBLabel.TextScaled = true
		swBBLabel.Font = Enum.Font.GothamBold
		swBBLabel.TextStrokeTransparency = 0.5
		swBBLabel.Parent = swBB

		sw.Touched:Connect(function(hit)
			local char = hit.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = hum and Players:GetPlayerFromCharacter(char)
			if plr then
				toggleSwitchRemote:FireClient(plr, i)
			end
		end)
	end
end

--------------------------------------------------------------
-- PUZZLE: COLOR PADS (Mountain, R->G->B->Y->R->G, 6-step)
--------------------------------------------------------------
local colorPadSequence = {"Red", "Green", "Blue", "Yellow", "Red", "Green"}
local colorPadColors = {
	Red = Color3.fromRGB(255, 50, 50),
	Green = Color3.fromRGB(50, 255, 50),
	Blue = Color3.fromRGB(50, 50, 255),
	Yellow = Color3.fromRGB(255, 255, 50),
}
local colorPadPositions = {
	Vector3.new(530, 0.5, -25),
	Vector3.new(535, 0.5, -25),
	Vector3.new(540, 0.5, -25),
	Vector3.new(530, 0.5, -30),
}
local colorPadWall = nil

local function buildColorPads()
	colorPadWall = makePart({
		Name = "ColorPadWall",
		Size = Vector3.new(6, 8, 2),
		Position = Vector3.new(535, 4, -28),
		Color = Color3.fromRGB(80, 80, 90),
		Material = Enum.Material.DiamondPlate,
	})

	local padNames = {"Red", "Green", "Blue", "Yellow"}
	for i, name in ipairs(padNames) do
		local pad = makePart({
			Name = "ColorPad_" .. name,
			Size = Vector3.new(4, 0.5, 4),
			Position = colorPadPositions[i],
			Color = colorPadColors[name],
			Material = Enum.Material.Neon,
		})
		local padBB = Instance.new("BillboardGui")
		padBB.Size = UDim2.new(3, 0, 1, 0)
		padBB.StudsOffset = Vector3.new(0, 2, 0)
		padBB.Parent = pad
		local padLabel = Instance.new("TextLabel")
		padLabel.Size = UDim2.new(1, 0, 1, 0)
		padLabel.BackgroundTransparency = 1
		padLabel.Text = name
		padLabel.TextColor3 = colorPadColors[name]
		padLabel.TextScaled = true
		padLabel.Font = Enum.Font.GothamBold
		padLabel.TextStrokeTransparency = 0.5
		padLabel.Parent = padBB

		pad.Touched:Connect(function(hit)
			local char = hit.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = hum and Players:GetPlayerFromCharacter(char)
			if plr then
				stepColorPadRemote:FireClient(plr, name)
			end
		end)
	end

	makeSign(Vector3.new(535, 0, -20), "Step on the pads:\nR -> G -> B -> Y -> R -> G")
end

--------------------------------------------------------------
-- PUZZLE STATE TRACKING (per player, server-authoritative)
--------------------------------------------------------------
local playerSwitches = {}
local playerColorStep = {}
local playerKeys = {}
local playerButtons = {}
local playerSimon = {}
local playerTimedRun = {}

--------------------------------------------------------------
-- REMOTE HANDLERS
--------------------------------------------------------------

getLettuceDataRemote.OnServerInvoke = function(player)
	local data = getData(player)
	if not data then return {FoundLettuces = {}, Total = #LettuceConfig.Lettuces} end
	return {
		FoundLettuces = data.FoundLettuces,
		Total = #LettuceConfig.Lettuces,
	}
end

getTopLettucePlayersRemote.OnServerInvoke = function(player)
	local result = {}
	if TopLettucesStore then
		local ok, pages = pcall(function()
			return TopLettucesStore:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local entries = pages:GetCurrentPage()
			for _, entry in ipairs(entries) do
				local userId = tonumber(entry.key)
				local pName = "Player"
				pcall(function()
					pName = Players:GetNameFromUserIdAsync(userId)
				end)
				table.insert(result, { Name = pName, Lettuces = entry.value })
			end
		end
	end
	if #result == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			table.insert(result, { Name = plr.Name, Lettuces = getLettuceCount(plr) })
		end
		table.sort(result, function(a, b) return a.Lettuces > b.Lettuces end)
	end
	return result
end

getRewardsRemote.OnServerInvoke = function(player)
	local data = getData(player)
	if not data then return {} end
	return data.UnlockedRewards
end

codeDoorRemote.OnServerInvoke = function(player, code)
	if tostring(code) == "1337" then
		if codeDoorWall and codeDoorWall.Parent then
			codeDoorWall:Destroy()
			codeDoorOpen = true
		end
		puzzleSolvedNotify:FireClient(player, "Code Door opened!")
		return true
	end
	return false
end

toggleSwitchRemote.OnServerEvent:Connect(function(player, switchId)
	local userId = player.UserId
	if not playerSwitches[userId] then
		playerSwitches[userId] = {}
	end
	playerSwitches[userId][switchId] = true

	local count = 0
	for _ in pairs(playerSwitches[userId]) do count = count + 1 end

	if switchWall and switchWall.Parent then
		local sg = switchWall:FindFirstChildOfClass("SurfaceGui")
		if sg then
			local lbl = sg:FindFirstChild("SwitchLabel")
			if lbl then
				lbl.Text = "LOCKED\n" .. count .. "/3 Switches"
			end
		end
	end

	if count >= 3 then
		if switchWall and switchWall.Parent then
			switchWall:Destroy()
		end
		puzzleSolvedNotify:FireClient(player, "Switch puzzle solved! Wall opened!")
		local data = getData(player)
		if data then
			data.SwitchesFound = playerSwitches[userId]
			saveData(player)
		end
	end
end)

stepColorPadRemote.OnServerEvent:Connect(function(player, colorName)
	local userId = player.UserId
	if not playerColorStep[userId] then
		playerColorStep[userId] = 1
	end

	local expected = colorPadSequence[playerColorStep[userId]]
	if colorName == expected then
		playerColorStep[userId] = playerColorStep[userId] + 1
		if playerColorStep[userId] > #colorPadSequence then
			if colorPadWall and colorPadWall.Parent then
				colorPadWall:Destroy()
			end
			puzzleSolvedNotify:FireClient(player, "Color sequence correct! Wall opened!")
			local data = getData(player)
			if data then
				data.ColorPadProgress = #colorPadSequence
				saveData(player)
			end
			playerColorStep[userId] = nil
		end
	else
		playerColorStep[userId] = 1
		puzzleSolvedNotify:FireClient(player, "Wrong order! Sequence reset.")
	end
end)

collectKeyRemote.OnServerEvent:Connect(function(player, keyId)
	local userId = player.UserId
	if not playerKeys[userId] then
		playerKeys[userId] = {}
	end
	if playerKeys[userId][keyId] then return end
	playerKeys[userId][keyId] = true

	local count = 0
	for _ in pairs(playerKeys[userId]) do count = count + 1 end

	puzzleSolvedNotify:FireClient(player, "Key " .. keyId .. " collected! (" .. count .. "/3)")

	if count >= 3 then
		local vaultDoorRef = workspace:FindFirstChild("World")
		if vaultDoorRef then
			vaultDoorRef = vaultDoorRef:FindFirstChild("DarkRealm")
			if vaultDoorRef then
				local vd = vaultDoorRef:FindFirstChild("VaultDoor")
				if vd then
					vd:Destroy()
				end
			end
		end
		puzzleSolvedNotify:FireClient(player, "All 3 keys collected! Vault is open!")
		local data = getData(player)
		if data then
			data.KeysFound = playerKeys[userId]
			saveData(player)
		end
	end
end)

-- Simon Says handler
simonSaysRemote.OnServerEvent:Connect(function(player, colorName)
	local userId = player.UserId
	if not playerSimon[userId] then
		playerSimon[userId] = { round = 1, step = 1 }
	end
	-- Simon sequence is deterministic per round
	local simonSequences = {
		{"Red"},
		{"Red", "Blue"},
		{"Red", "Blue", "Green"},
		{"Red", "Blue", "Green", "Yellow"},
		{"Red", "Blue", "Green", "Yellow", "Red"},
	}
	local state = playerSimon[userId]
	local seq = simonSequences[state.round]
	if seq and colorName == seq[state.step] then
		state.step = state.step + 1
		if state.step > #seq then
			if state.round >= 5 then
				puzzleSolvedNotify:FireClient(player, "Simon Says complete! Lettuce unlocked!")
				playerSimon[userId] = nil
			else
				state.round = state.round + 1
				state.step = 1
				puzzleSolvedNotify:FireClient(player, "Round " .. (state.round - 1) .. " complete! Next round...")
			end
		end
	else
		state.round = 1
		state.step = 1
		puzzleSolvedNotify:FireClient(player, "Wrong! Simon Says reset to round 1.")
	end
end)

-- Button Hunt handler
buttonHuntRemote.OnServerEvent:Connect(function(player, buttonId)
	local userId = player.UserId
	if not playerButtons[userId] then
		playerButtons[userId] = {}
	end
	if playerButtons[userId][buttonId] then return end
	playerButtons[userId][buttonId] = true

	local count = 0
	for _ in pairs(playerButtons[userId]) do count = count + 1 end

	puzzleSolvedNotify:FireClient(player, "Button " .. buttonId .. " pressed! (" .. count .. "/5)")

	if count >= 5 then
		puzzleSolvedNotify:FireClient(player, "All 5 buttons pressed! Lettuce unlocked!")
		local data = getData(player)
		if data then
			data.ButtonsFound = playerButtons[userId]
			saveData(player)
		end
	end
end)

-- Timed Run handler
timedRunRemote.OnServerEvent:Connect(function(player, action)
	local userId = player.UserId
	if action == "start" then
		playerTimedRun[userId] = tick()
		puzzleSolvedNotify:FireClient(player, "GO! 10 seconds!")
	elseif action == "finish" then
		local startTime = playerTimedRun[userId]
		if startTime then
			local elapsed = tick() - startTime
			if elapsed <= 10 then
				puzzleSolvedNotify:FireClient(player, string.format("Finished in %.1f seconds! Lettuce unlocked!", elapsed))
			else
				puzzleSolvedNotify:FireClient(player, string.format("Too slow! %.1f seconds. Try again!", elapsed))
			end
			playerTimedRun[userId] = nil
		end
	end
end)

--------------------------------------------------------------
-- PLAYER JOIN / LEAVE
--------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	local data = loadData(player)
	setupLeaderstats(player)
	updateLeaderstats(player)

	if data.SwitchesFound then
		playerSwitches[player.UserId] = data.SwitchesFound
	end
	if data.KeysFound then
		playerKeys[player.UserId] = data.KeysFound
	end
	if data.ColorPadProgress and data.ColorPadProgress >= #colorPadSequence then
		playerColorStep[player.UserId] = nil
	end
	if data.ButtonsFound then
		playerButtons[player.UserId] = data.ButtonsFound
	end

	if TopLettucesStore then
		pcall(function()
			TopLettucesStore:SetAsync(tostring(player.UserId), getLettuceCount(player))
		end)
	end

	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			task.wait(0.5)
			applyRewards(player)
		end
	end)

	if player.Character then
		task.delay(1, function()
			applyRewards(player)
		end)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player.UserId] = nil
	playerSwitches[player.UserId] = nil
	playerColorStep[player.UserId] = nil
	playerKeys[player.UserId] = nil
	playerButtons[player.UserId] = nil
	playerSimon[player.UserId] = nil
	playerTimedRun[player.UserId] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

--------------------------------------------------------------
-- BUILD WORLD
--------------------------------------------------------------
print("[FindTheLettuces] Building Spawn Island...")
buildSpawnIsland()
print("[FindTheLettuces] Building Mountain...")
buildMountain()
print("[FindTheLettuces] Building Dark Realm...")
buildDarkRealm()
print("[FindTheLettuces] Building off-map obbies...")
buildObbies()
print("[FindTheLettuces] Building intense obbies...")
buildIntenseObbies()
print("[FindTheLettuces] Building endgame obbies...")
buildEndgameObbies()
print("[FindTheLettuces] Building puzzles...")
buildCodeDoor()
buildSwitchPuzzle()
buildColorPads()
print("[FindTheLettuces] Placing lettuces...")
placeAllLettuces()
print("[FindTheLettuces] Server ready! " .. #LettuceConfig.Lettuces .. " lettuces placed.")
