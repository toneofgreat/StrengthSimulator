local LettuceConfig = {}

-- Find The Chomiks style difficulty tiers
-- Names are DECEPTIVE: "Easy" is actually terrifying, etc.
LettuceConfig.DifficultyColors = {
	Easy                 = Color3.fromRGB(80, 200, 80),
	Medium               = Color3.fromRGB(255, 220, 50),
	Hard                 = Color3.fromRGB(255, 130, 30),
	Error                = Color3.fromRGB(255, 0, 60),
	Intense              = Color3.fromRGB(140, 30, 200),
	Insane               = Color3.fromRGB(15, 15, 15),
	Supreme              = Color3.fromRGB(255, 255, 255),
	Megadeath            = Color3.fromRGB(180, 0, 0),
	["The Final Difficulty"] = Color3.fromRGB(255, 180, 0),
}

LettuceConfig.DifficultyOrder = {
	"Easy", "Medium", "Hard", "Error", "Intense",
	"Insane", "Supreme", "Megadeath", "The Final Difficulty"
}

-- Top 5 hardest lettuces: IDs 51-55 (2 Insane + Supreme + Megadeath + The Final Difficulty)
-- These show "???" for fun fact even when found
LettuceConfig.Top5Ids = {51, 52, 53, 54, 55}

LettuceConfig.Lettuces = {
	-- ============================================================
	-- EASY (5) - Looks inviting, actually surrounded by brutal terrain
	-- ============================================================
	{ Id = 1,  Name = "Sunny Lettuce",          Difficulty = "Easy",   Area = "Spawn Island", Position = Vector3.new(0, 1.5, 0),
	  FunFact = "This lettuce sunbathes on the fountain every day. It has better skin than you." },
	{ Id = 2,  Name = "Beach Lettuce",           Difficulty = "Easy",   Area = "Spawn Island", Position = Vector3.new(10, 0.5, -65),
	  FunFact = "This lettuce tried to go surfing but realized it has no arms." },
	{ Id = 3,  Name = "Campfire Lettuce",        Difficulty = "Easy",   Area = "Mountain",     Position = Vector3.new(485, 0.5, 10),
	  FunFact = "It sits by the fire for warmth. Ironic for a food that's usually cooked." },
	{ Id = 4,  Name = "Portal Lettuce",          Difficulty = "Easy",   Area = "Dark Realm",   Position = Vector3.new(1000, 1.5, 5),
	  FunFact = "First lettuce in the Dark Realm. Last one most people ever find here." },
	{ Id = 5,  Name = "Park Bench Lettuce",      Difficulty = "Easy",   Area = "Spawn Island", Position = Vector3.new(-6, 1.5, -10),
	  FunFact = "This lettuce has been sitting on this bench for 3 years waiting for someone." },

	-- ============================================================
	-- MEDIUM (10) - Puzzles, keys, codes, color pads, mini-games
	-- ============================================================
	{ Id = 6,  Name = "Code Door Lettuce",       Difficulty = "Medium", Area = "Mountain",     Position = Vector3.new(548, 1, 37),
	  FunFact = "The code is hidden somewhere in the Dark Realm. Good luck reading in the dark." },
	{ Id = 7,  Name = "Switch Puzzle Lettuce",   Difficulty = "Medium", Area = "Mountain",     Position = Vector3.new(515, 1, 47),
	  FunFact = "3 switches across the entire map. The devs thought this was 'medium' difficulty." },
	{ Id = 8,  Name = "Color Sequence Lettuce",  Difficulty = "Medium", Area = "Mountain",     Position = Vector3.new(535, 1, -33),
	  FunFact = "R-G-B-Y-R-G. Six steps. One wrong step resets everything. 'Medium.'" },
	{ Id = 9,  Name = "Triple Key Lettuce",      Difficulty = "Medium", Area = "Dark Realm",   Position = Vector3.new(1050, 1.5, -35),
	  FunFact = "3 keys hidden in the hardest spots of the Dark Realm. Totally a normal puzzle." },
	{ Id = 10, Name = "Simon Says Lettuce",      Difficulty = "Medium", Area = "Spawn Island", Position = Vector3.new(55, 1, 35),
	  FunFact = "Simon says: suffer. 5 rounds of memorization with no room for error." },
	{ Id = 11, Name = "Maze Room Lettuce",       Difficulty = "Medium", Area = "Mountain",     Position = Vector3.new(470, 0.5, -10),
	  FunFact = "Wrong teleporter = back to start. There are 6 teleporters. Only 1 is right per room." },
	{ Id = 12, Name = "Timed Run Lettuce",       Difficulty = "Medium", Area = "Spawn Island", Position = Vector3.new(-40, 1, -63),
	  FunFact = "10 seconds to complete the course. The world record is 9.8 seconds." },
	{ Id = 13, Name = "Button Hunt Lettuce",     Difficulty = "Medium", Area = "Dark Realm",   Position = Vector3.new(1010, 1, 30),
	  FunFact = "5 buttons hidden in one room. Button 4 is behind a wall you can't see." },
	{ Id = 14, Name = "Invisible Path Lettuce",  Difficulty = "Medium", Area = "Dark Realm",   Position = Vector3.new(1080, 0.5, -60),
	  FunFact = "Walk across nothing. The path is there, you just can't see it. Trust issues." },
	{ Id = 15, Name = "Reverse Lettuce",         Difficulty = "Medium", Area = "Mountain",     Position = Vector3.new(540, 0.5, 43),
	  FunFact = "Every sign in this room lies. Left means right. Up means down. Fun means suffering." },

	-- ============================================================
	-- HARD (20) - Off-map obbies into the void, kill bricks below
	-- ============================================================
	-- Spawn Island obbies (5)
	{ Id = 16, Name = "Void Walker Lettuce",     Difficulty = "Hard",   Area = "Spawn Island", Position = Vector3.new(-90, 15, 80),
	  FunFact = "15 platforms into the void. The kill bricks below are very welcoming." },
	{ Id = 17, Name = "Dock Jumper Lettuce",     Difficulty = "Hard",   Area = "Spawn Island", Position = Vector3.new(-40, 20, -120),
	  FunFact = "Jump from the dock into nothingness. 20 platforms. Each smaller than the last." },
	{ Id = 18, Name = "Lighthouse Leap Lettuce", Difficulty = "Hard",   Area = "Spawn Island", Position = Vector3.new(100, 25, -80),
	  FunFact = "The lighthouse points to this obby. That's the only hint you get." },
	{ Id = 19, Name = "Garden Gauntlet Lettuce", Difficulty = "Hard",   Area = "Spawn Island", Position = Vector3.new(60, 18, 90),
	  FunFact = "25 platforms with 3-stud gaps. The flowers at the start are a cruel joke." },
	{ Id = 20, Name = "Fence Escape Lettuce",    Difficulty = "Hard",   Area = "Spawn Island", Position = Vector3.new(-80, 22, 55),
	  FunFact = "Jump over the fence into the void. 18 platforms. Don't look down." },
	-- Mountain obbies (8)
	{ Id = 21, Name = "Cave Exit Lettuce",       Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(560, 15, 60),
	  FunFact = "Exit the cave into the void. 20 platforms spiraling into nothing." },
	{ Id = 22, Name = "Cliff Diver Lettuce",     Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(530, 40, 100),
	  FunFact = "Jump off the cliff edge. 30 platforms going UP. Why does the void go up?" },
	{ Id = 23, Name = "Bridge Bail Lettuce",     Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(540, -5, 90),
	  FunFact = "Drop from the bridge into the void below. 25 tiny platforms." },
	{ Id = 24, Name = "Mining Shaft Lettuce",    Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(580, 10, -40),
	  FunFact = "The minecart rails lead nowhere. But the obby leads to this lettuce." },
	{ Id = 25, Name = "Waterfall Plunge Lettuce",Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(460, 25, -50),
	  FunFact = "Behind the waterfall, off the edge. 35 platforms. Some disappear." },
	{ Id = 26, Name = "Summit Dive Lettuce",     Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(510, 60, -50),
	  FunFact = "From the mountain summit, leap into the void. 40 platforms." },
	{ Id = 27, Name = "Forest Edge Lettuce",     Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(470, 12, -70),
	  FunFact = "The forest ends. The void begins. 22 platforms between you and this lettuce." },
	{ Id = 28, Name = "Gorge Runner Lettuce",    Difficulty = "Hard",   Area = "Mountain",     Position = Vector3.new(520, -10, 80),
	  FunFact = "Under the gorge, past the ledge, into the void. 28 platforms." },
	-- Dark Realm obbies (7)
	{ Id = 29, Name = "Corridor Escape Lettuce", Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1060, 15, 60),
	  FunFact = "The corridor leads to a wall. The wall leads to the void. 30 platforms." },
	{ Id = 30, Name = "Floating Fall Lettuce",   Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1050, 35, 80),
	  FunFact = "Jump from the highest floating platform. 35 platforms. In complete darkness." },
	{ Id = 31, Name = "Lava Leap Lettuce",       Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1000, 10, -70),
	  FunFact = "From the lava chamber edge. 40 platforms. Kill bricks AND lava below." },
	{ Id = 32, Name = "Ruin Jumper Lettuce",     Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1080, 20, 30),
	  FunFact = "The ruins crumble into the void. 32 platforms of ancient suffering." },
	{ Id = 33, Name = "Void Drifter Lettuce",    Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1100, 5, -30),
	  FunFact = "No landmark nearby. Just void and platforms. 38 of them." },
	{ Id = 34, Name = "Fog Crawler Lettuce",     Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1040, 8, -80),
	  FunFact = "Can't see the platforms through the fog. Can't see the kill bricks either." },
	{ Id = 35, Name = "Dark Tower Lettuce",      Difficulty = "Hard",   Area = "Dark Realm",   Position = Vector3.new(1070, 45, -50),
	  FunFact = "Spiral tower in the void. 45 platforms. Each one is darker than the last." },

	-- ============================================================
	-- ERROR (10) - Glitch/exploit-based: wall clips, ceiling gaps, speed tricks
	-- ============================================================
	{ Id = 36, Name = "Thin Wall Lettuce",       Difficulty = "Error",  Area = "Spawn Island", Position = Vector3.new(50, 7, 16),
	  FunFact = "The shop wall is 0.1 studs thick here. Walk right through it. Oops." },
	{ Id = 37, Name = "Ceiling Clip Lettuce",    Difficulty = "Error",  Area = "Mountain",     Position = Vector3.new(540, 9.5, 35),
	  FunFact = "There's a 0.3 stud gap in the cave ceiling. Jump-glitch through it." },
	{ Id = 38, Name = "Decoration Lettuce",      Difficulty = "Error",  Area = "Spawn Island", Position = Vector3.new(-30, 1.5, 25),
	  FunFact = "Inside the bush. The bush has CanCollide=false. Just walk in." },
	{ Id = 39, Name = "Underground Lettuce",     Difficulty = "Error",  Area = "Mountain",     Position = Vector3.new(505, -3, -30),
	  FunFact = "Under the map. There's a 1-stud hole near the forest. Find it." },
	{ Id = 40, Name = "Hollow Tree Lettuce",     Difficulty = "Error",  Area = "Mountain",     Position = Vector3.new(495, 2, -40),
	  FunFact = "The hollow log has a gap you can walk through. The lettuce is inside." },
	{ Id = 41, Name = "Missing Floor Lettuce",   Difficulty = "Error",  Area = "Dark Realm",   Position = Vector3.new(1035, 0.5, 25),
	  FunFact = "The floor tile is missing. Fall through to find this in the broken area." },
	{ Id = 42, Name = "Invisible Wall Lettuce",  Difficulty = "Error",  Area = "Dark Realm",   Position = Vector3.new(1070, 1, 46),
	  FunFact = "There's an invisible wall blocking you. But there's a 1-stud gap on the left." },
	{ Id = 43, Name = "Speed Glitch Lettuce",    Difficulty = "Error",  Area = "Spawn Island", Position = Vector3.new(30, 1, -30),
	  FunFact = "Use the speed boost milestone to clip through the palm tree collision." },
	{ Id = 44, Name = "Phantom Lettuce",         Difficulty = "Error",  Area = "Mountain",     Position = Vector3.new(555, 0.5, -15),
	  FunFact = "Inside the minecart. The minecart has a CanCollide=false bottom panel." },
	{ Id = 45, Name = "Void Peek Lettuce",       Difficulty = "Error",  Area = "Dark Realm",   Position = Vector3.new(1066, -0.5, 0),
	  FunFact = "The dark ground has a 2-stud gap at the edge. Slip through to find this." },

	-- ============================================================
	-- INTENSE (5) - Everything combined: obby + puzzle + key + glitch
	-- ============================================================
	{ Id = 46, Name = "Gauntlet Lettuce",        Difficulty = "Intense", Area = "Spawn Island", Position = Vector3.new(-120, 30, -30),
	  FunFact = "Glitch through a wall, solve a puzzle, then complete a 30-platform void obby." },
	{ Id = 47, Name = "Labyrinth Lettuce",       Difficulty = "Intense", Area = "Mountain",     Position = Vector3.new(450, 20, -90),
	  FunFact = "Maze + obby + key hunt + timed section. All in one. All in the void." },
	{ Id = 48, Name = "Nightmare Lettuce",       Difficulty = "Intense", Area = "Dark Realm",   Position = Vector3.new(1120, 40, 0),
	  FunFact = "45-platform obby with kill walls, 2 keys required to start, and a speed section." },
	{ Id = 49, Name = "Architect Lettuce",       Difficulty = "Intense", Area = "Mountain",     Position = Vector3.new(600, 35, 40),
	  FunFact = "Find 3 hidden buttons, clip through a ceiling, then survive a 50-platform obby." },
	{ Id = 50, Name = "Phantom Lord Lettuce",    Difficulty = "Intense", Area = "Dark Realm",   Position = Vector3.new(950, 25, -40),
	  FunFact = "Walk an invisible path, solve Simon Says in the dark, then obby through kill zones." },

	-- ============================================================
	-- INSANE (2) - Frame-perfect obby jumps, no room for error
	-- ============================================================
	{ Id = 51, Name = "Pixel Perfect Lettuce",   Difficulty = "Insane", Area = "Mountain",     Position = Vector3.new(510, 80, 0),
	  FunFact = "???" },
	{ Id = 52, Name = "Frame 1 Lettuce",         Difficulty = "Insane", Area = "Dark Realm",   Position = Vector3.new(1060, 90, -15),
	  FunFact = "???" },

	-- ============================================================
	-- SUPREME (1) - Supreme-tier void obby
	-- ============================================================
	{ Id = 53, Name = "Supreme Lettuce",         Difficulty = "Supreme", Area = "Dark Realm",  Position = Vector3.new(1200, 100, 0),
	  FunFact = "???" },

	-- ============================================================
	-- MEGADEATH (1) - Kill zones everywhere
	-- ============================================================
	{ Id = 54, Name = "Megadeath Lettuce",       Difficulty = "Megadeath", Area = "Dark Realm", Position = Vector3.new(1300, 80, 0),
	  FunFact = "???" },

	-- ============================================================
	-- THE FINAL DIFFICULTY (1) - The absolute final challenge
	-- ============================================================
	{ Id = 55, Name = "The Final Lettuce",       Difficulty = "The Final Difficulty", Area = "Dark Realm", Position = Vector3.new(1400, 120, 0),
	  FunFact = "???" },
}

LettuceConfig.MilestoneRewards = {
	{ LettucesRequired = 10, Name = "Speed Boost",   Description = "+8 WalkSpeed",                                    Type = "WalkSpeed",   Value = 8 },
	{ LettucesRequired = 25, Name = "Glow Effect",    Description = "Your character glows!",                           Type = "Glow",        Value = true },
	{ LettucesRequired = 40, Name = "Super Jump",     Description = "+25 JumpPower",                                   Type = "JumpPower",   Value = 25 },
	{ LettucesRequired = 55, Name = "LETTUCE MASTER",   Description = "Rainbow name + LETTUCE MASTER title + all effects!", Type = "LettuceMaster", Value = true },
}

function LettuceConfig.GetLettuce(id)
	for _, lettuce in ipairs(LettuceConfig.Lettuces) do
		if lettuce.Id == id then
			return lettuce
		end
	end
	return nil
end

function LettuceConfig.GetLettuceIndex(id)
	for i, lettuce in ipairs(LettuceConfig.Lettuces) do
		if lettuce.Id == id then
			return i
		end
	end
	return nil
end

function LettuceConfig.GetLettucesByArea(area)
	local result = {}
	for _, lettuce in ipairs(LettuceConfig.Lettuces) do
		if lettuce.Area == area then
			table.insert(result, lettuce)
		end
	end
	return result
end

function LettuceConfig.GetLettucesByDifficulty(difficulty)
	local result = {}
	for _, lettuce in ipairs(LettuceConfig.Lettuces) do
		if lettuce.Difficulty == difficulty then
			table.insert(result, lettuce)
		end
	end
	return result
end

function LettuceConfig.GetDifficultyColor(difficulty)
	return LettuceConfig.DifficultyColors[difficulty]
end

function LettuceConfig.IsTop5(id)
	for _, topId in ipairs(LettuceConfig.Top5Ids) do
		if topId == id then
			return true
		end
	end
	return false
end

function LettuceConfig.GetMilestoneReward(lettuceCount)
	for _, milestone in ipairs(LettuceConfig.MilestoneRewards) do
		if milestone.LettucesRequired == lettuceCount then
			return milestone
		end
	end
	return nil
end

function LettuceConfig.GetUnlockedMilestones(lettuceCount)
	local result = {}
	for _, milestone in ipairs(LettuceConfig.MilestoneRewards) do
		if lettuceCount >= milestone.LettucesRequired then
			table.insert(result, milestone)
		end
	end
	return result
end

return LettuceConfig
