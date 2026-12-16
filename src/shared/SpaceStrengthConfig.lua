-- SpaceStrengthConfig.lua
-- Shared config for Space Strength Simulator

local Config = {}

-- Items you can buy from the shop.
-- Each purchase adds `income` strength per auto-click tick (every 0.3s).
-- Multiple of the same item can be owned; income stacks.
-- requiredRebirth: minimum rebirth tier needed to see/buy this item.
Config.Items = {
	-- Rebirth 0 (always available)
	{ id = "mars",            name = "Mars",            cost = 100,        income = 2,    requiredRebirth = 0, color = Color3.fromRGB(188, 74,  60 ) },
	{ id = "earth",           name = "Earth",           cost = 400,        income = 5,    requiredRebirth = 0, color = Color3.fromRGB(70,  130, 180) },
	{ id = "jupiter",         name = "Jupiter",         cost = 1000,       income = 10,   requiredRebirth = 0, color = Color3.fromRGB(201, 144, 57 ) },
	{ id = "sun",             name = "Sun",             cost = 3000,       income = 15,   requiredRebirth = 0, color = Color3.fromRGB(255, 200, 0  ) },
	-- Rebirth 1+
	{ id = "red_sun",         name = "Red Sun",         cost = 7500,       income = 25,   requiredRebirth = 1, color = Color3.fromRGB(255, 60,  0  ) },
	{ id = "blue_sun",        name = "Blue Sun",        cost = 15000,      income = 40,   requiredRebirth = 1, color = Color3.fromRGB(0,   120, 255) },
	{ id = "white_sun",       name = "White Sun",       cost = 50000,      income = 100,  requiredRebirth = 1, color = Color3.fromRGB(235, 235, 235) },
	{ id = "godly_star",      name = "Godly Star",      cost = 250000,     income = 200,  requiredRebirth = 1, color = Color3.fromRGB(255, 215, 0  ) },
	-- Rebirth 2+
	{ id = "blackhole",       name = "Blackhole",       cost = 5000000,    income = 300,  requiredRebirth = 2, color = Color3.fromRGB(40,  0,   70 ) },
	{ id = "big_blackhole",   name = "Big Blackhole",   cost = 30000000,   income = 400,  requiredRebirth = 2, color = Color3.fromRGB(60,  0,   100) },
	{ id = "godly_blackhole", name = "Godly Blackhole", cost = 100000000,  income = 500,  requiredRebirth = 2, color = Color3.fromRGB(100, 0,   140) },
	{ id = "purple_blackhole",name = "Purple Blackhole",cost = 200000000,  income = 750,  requiredRebirth = 2, color = Color3.fromRGB(128, 0,   255) },
	{ id = "universe",        name = "The Universe",    cost = 1000000000,  income = 1000, requiredRebirth = 2, color = Color3.fromRGB(15,   5,   30) },
	{ id = "multiverse",      name = "Multiverse",      cost = 10000000000, income = 2000, requiredRebirth = 2, color = Color3.fromRGB(40,   0,   90) },
	{ id = "gigaverse",       name = "Gigaverse",       cost = 55000000000, income = 5500, requiredRebirth = 2, color = Color3.fromRGB(100,  0,  180) },
}

-- Rebirths reset strength & items, multiply all future income.
-- Multipliers stack: tier1 (3x) * tier2 (10x) = 30x total.
Config.Rebirths = {
	{ tier = 1, cost = 5000,    multiplier = 3,  name = "Rebirth I",  desc = "Resets progress. Grants 3x multiplier and unlocks Solar items!" },
	{ tier = 2, cost = 1000000, multiplier = 10, name = "Rebirth II", desc = "Resets progress. Grants 10x multiplier and unlocks Cosmic items!" },
}

Config.MoonBaseIncome    = 1    -- strength per auto-click from the Moon alone
Config.AutoClickRate     = 0.3  -- seconds between auto-click income ticks
Config.ManualClickCooldown = 0.25 -- minimum seconds between manual clicks (server-side)

Config.LeaderboardSize   = 50
Config.SaveInterval      = 60   -- auto-save every 60 seconds
Config.LeaderboardCacheTTL = 60 -- refresh leaderboard cache every 60 seconds

Config.DataKey           = "SpaceStr_PlayerData_v2"
Config.LeaderboardKey    = "SpaceStr_Leaderboard_v1"

-- Titles for the Aura Shop. Owned titles persist through rebirth.
-- color = badge background, textColor = title text, auraColor = glow sphere around player
-- font = Roblox Enum.Font name (string), color1/color2 = split two-tone text colors
-- strokeTransparency = TextStrokeTransparency (0=fully visible, 1=hidden). Lower = fancier.
Config.Titles = {
	-- ── Trash tier (free) ── dull, gray, plain
	{ id = "noobie",       name = "Noobie",       cost = 0,           color = Color3.fromRGB( 55, 55, 55), textColor = Color3.fromRGB(130,130,130), auraColor = nil,                          font = "SourceSans",       strokeTransparency = 0.80, color1 = Color3.fromRGB(110,110,110), color2 = Color3.fromRGB(150,150,150) },
	{ id = "sad",          name = ":(",            cost = 0,           color = Color3.fromRGB( 40, 55,100), textColor = Color3.fromRGB(110,130,190), auraColor = nil,                          font = "SourceSansItalic", strokeTransparency = 0.75, color1 = Color3.fromRGB( 90,110,180), color2 = Color3.fromRGB(130,155,210) },
	-- ── Starter tier ── a hint of color, still cheap-looking
	{ id = "neutral",      name = ":/",            cost = 100,         color = Color3.fromRGB( 40, 90,155), textColor = Color3.fromRGB(150,195,255), auraColor = nil,                          font = "Gotham",           strokeTransparency = 0.70, color1 = Color3.fromRGB(130,180,255), color2 = Color3.fromRGB(200,230,255) },
	{ id = "pro",          name = "pro",           cost = 10000,       color = Color3.fromRGB( 20,110, 45), textColor = Color3.fromRGB(110,255,135), auraColor = Color3.fromRGB( 40,210, 70),  font = "Oswald",           strokeTransparency = 0.60, color1 = Color3.fromRGB( 60,230, 90), color2 = Color3.fromRGB(150,255, 70) },
	-- ── Mid tier ── saturated and fun
	{ id = "happy",        name = ":)",            cost = 100000,      color = Color3.fromRGB(  0,155,155), textColor = Color3.fromRGB(100,255,255), auraColor = Color3.fromRGB(  0,215,215),  font = "Cartoon",          strokeTransparency = 0.50, color1 = Color3.fromRGB(  0,240,210), color2 = Color3.fromRGB(140,255,255) },
	{ id = "hacker",       name = "hacker",        cost = 1000000,     color = Color3.fromRGB(  0, 70, 15), textColor = Color3.fromRGB(  0,255, 60), auraColor = Color3.fromRGB(  0,195, 55),  font = "Code",             strokeTransparency = 0.40, color1 = Color3.fromRGB(  0,255, 60), color2 = Color3.fromRGB( 60,255,  0) },
	-- ── High tier ── bold fonts, vivid neons, strong contrast
	{ id = "expert",       name = "expert",        cost = 5000000,     color = Color3.fromRGB(140,105,  0), textColor = Color3.fromRGB(255,225, 40), auraColor = Color3.fromRGB(220,185,  0),  font = "Highway",          strokeTransparency = 0.30, color1 = Color3.fromRGB(255,185,  0), color2 = Color3.fromRGB(255,255, 60) },
	{ id = "legend",       name = "legend",        cost = 10000000,    color = Color3.fromRGB(155, 55,  0), textColor = Color3.fromRGB(255,130, 30), auraColor = Color3.fromRGB(255,100,  0),  font = "Fantasy",          strokeTransparency = 0.22, color1 = Color3.fromRGB(255, 60,  0), color2 = Color3.fromRGB(255,220, 40) },
	{ id = "legendary",    name = "legendary",     cost = 15000000,    color = Color3.fromRGB(110,  0,  0), textColor = Color3.fromRGB(255, 70, 40), auraColor = Color3.fromRGB(215, 30,  0),  font = "GothamBlack",      strokeTransparency = 0.15, color1 = Color3.fromRGB(255, 20,  0), color2 = Color3.fromRGB(255,175,  0) },
	-- ── Elite tier ── divine/metallic, thick strokes, near-white glow
	{ id = "god",          name = "god",           cost = 20000000,    color = Color3.fromRGB(120, 90,  0), textColor = Color3.fromRGB(255,210,  0), auraColor = Color3.fromRGB(255,200,  0),  font = "Fantasy",          strokeTransparency = 0.10, color1 = Color3.fromRGB(255,205,  0), color2 = Color3.fromRGB(255,255,185) },
	{ id = "xd",           name = "XD",            cost = 40000000,    color = Color3.fromRGB( 90,  0,155), textColor = Color3.fromRGB(210, 90,255), auraColor = Color3.fromRGB(155, 30,255),  font = "SciFi",            strokeTransparency = 0.08, color1 = Color3.fromRGB(225, 30,255), color2 = Color3.fromRGB( 30,240,255) },
	-- ── Legend tier ── over-the-top neon, dominant stroke, huge aura contrast
	{ id = "lifter_exe",   name = "lifter.exe",    cost = 100000000,   color = Color3.fromRGB(  0, 95,135), textColor = Color3.fromRGB(  0,225,255), auraColor = Color3.fromRGB(  0,175,230),  font = "Code",             strokeTransparency = 0.06, color1 = Color3.fromRGB(  0,255,230), color2 = Color3.fromRGB(  0,175,255) },
	{ id = "crazy",        name = "CRAZY",         cost = 200000000,   color = Color3.fromRGB(165,  0,100), textColor = Color3.fromRGB(255, 50,195), auraColor = Color3.fromRGB(230,  0,155),  font = "GothamBlack",      strokeTransparency = 0.04, color1 = Color3.fromRGB(255,  0,155), color2 = Color3.fromRGB(255,215,  0) },
	{ id = "omega",        name = "omega",         cost = 500000000,   color = Color3.fromRGB(120,  0,  0), textColor = Color3.fromRGB(255, 30, 30), auraColor = Color3.fromRGB(200,  0,  0),  font = "Highway",          strokeTransparency = 0.02, color1 = Color3.fromRGB(255,  0,  0), color2 = Color3.fromRGB(255,125, 20) },
	-- ── Godlike tier ── maximum everything
	{ id = "supremebeing", name = "supremebeing",  cost = 2000000000,  color = Color3.fromRGB( 30,  0, 60), textColor = Color3.fromRGB(225,170,255), auraColor = Color3.fromRGB(175, 70,255),  font = "SciFi",            strokeTransparency = 0.00, color1 = Color3.fromRGB(165, 10,255), color2 = Color3.fromRGB(255,215,255) },
}

-- Returns a RichText string with the title name split in half, each half a different color.
-- Falls back to a single-color label if color1/color2 are missing.
function Config.titleRichText(title)
	local c1 = title.color1 or title.textColor
	local c2 = title.color2 or title.textColor
	local name = title.name
	local half = math.max(1, math.floor(#name / 2))
	local part1 = name:sub(1, half)
	local part2 = name:sub(half + 1)
	local function hex(c)
		return string.format("#%02X%02X%02X",
			math.clamp(math.floor(c.R * 255), 0, 255),
			math.clamp(math.floor(c.G * 255), 0, 255),
			math.clamp(math.floor(c.B * 255), 0, 255))
	end
	if part2 == "" then
		return string.format('<font color="%s">%s</font>', hex(c1), part1)
	end
	return string.format('<font color="%s">%s</font><font color="%s">%s</font>',
		hex(c1), part1, hex(c2), part2)
end

-- Formats large numbers into readable strings (e.g. 1500 → "1.5K")
function Config.formatNumber(n)
	n = math.floor(n)
	if n >= 1e15 then
		return string.format("%.2fQ",  n / 1e15)
	elseif n >= 1e12 then
		return string.format("%.2fT",  n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.2fB",  n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM",  n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK",  n / 1e3)
	else
		return tostring(n)
	end
end

return Config
