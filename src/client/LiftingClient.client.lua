-- LiftingClient.client.lua
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local playerGui = player.PlayerGui

-- Config loads fast (ModuleScript, no yielding needed in practice)
local Config = require(ReplicatedStorage:WaitForChild("LiftingConfig", 10))

-- ============================================================
-- STATE (declared FIRST so every function below can use them)
-- ============================================================
local R          = {}           -- remotes, filled asynchronously
local localData  = {}
local lbStrength = {}
local lbTime     = {}
local bossInfo   = {active = false}
local autoOn     = false
local liftCD     = false
local autoTimer  = 0

-- ============================================================
-- FORMATTERS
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

local function fmtTime(s)
	s = math.floor(s or 0)
	local h = math.floor(s/3600); local m = math.floor((s%3600)/60)
	if h > 0 then return h.."h "..m.."m" elseif m > 0 then return m.."m "..(s%60).."s" else return s.."s" end
end

local function tFind(t, v)
	if type(t) ~= "table" then return false end
	for _, x in ipairs(t) do if x == v then return true end end
	return false
end

-- ============================================================
-- UI HELPERS
-- ============================================================
local function mkFrame(p, nm, sz, pos, col, tr, z)
	local f = Instance.new("Frame")
	f.Name=nm; f.Size=sz; f.Position=pos
	f.BackgroundColor3=col or Color3.fromRGB(22,22,32)
	f.BackgroundTransparency=tr or 0; f.BorderSizePixel=0; f.ZIndex=z or 1
	f.Parent=p; return f
end
local function mkLabel(p, nm, sz, pos, txt, col, ts, fnt, z, xa)
	local l = Instance.new("TextLabel")
	l.Name=nm; l.Size=sz; l.Position=pos; l.BackgroundTransparency=1
	l.Text=txt or ""; l.TextColor3=col or Color3.fromRGB(255,255,255)
	l.TextSize=ts or 16; l.Font=fnt or Enum.Font.GothamBold; l.ZIndex=z or 1
	l.TextWrapped=true; l.TextXAlignment=xa or Enum.TextXAlignment.Center
	l.Parent=p; return l
end
local function mkBtn(p, nm, sz, pos, txt, bg, tc, z)
	local b = Instance.new("TextButton")
	b.Name=nm; b.Size=sz; b.Position=pos
	b.BackgroundColor3=bg or Color3.fromRGB(50,90,200); b.BorderSizePixel=0
	b.Text=txt or ""; b.TextColor3=tc or Color3.fromRGB(255,255,255)
	b.TextSize=15; b.Font=Enum.Font.GothamBold; b.ZIndex=z or 1
	b.AutoButtonColor=true; b.Parent=p; return b
end
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 8); c.Parent=p
end
local function stroke(p, col, th)
	local s = Instance.new("UIStroke"); s.Color=col or Color3.fromRGB(100,100,100)
	s.Thickness=th or 1; s.Parent=p
end
local function grad(p, cs, rot)
	local g = Instance.new("UIGradient"); g.Color=cs; g.Rotation=rot or 90; g.Parent=p
end
local function listLayout(p, pad)
	local l = Instance.new("UIListLayout"); l.SortOrder=Enum.SortOrder.LayoutOrder
	l.Padding=UDim.new(0,pad or 5); l.Parent=p
end
local function mkScroll(p, nm, sz, pos, z)
	local sf = Instance.new("ScrollingFrame")
	sf.Name=nm; sf.Size=sz; sf.Position=pos; sf.BackgroundTransparency=1
	sf.BorderSizePixel=0; sf.ScrollBarThickness=7
	sf.ScrollBarImageColor3=Color3.fromRGB(0,150,255)
	sf.CanvasSize=UDim2.new(0,0,0,0); sf.AutomaticCanvasSize=Enum.AutomaticSize.Y
	sf.ZIndex=z or 1; sf.Parent=p; return sf
end
local function pad(p, px)
	local u = Instance.new("UIPadding")
	u.PaddingLeft=UDim.new(0,px); u.PaddingRight=UDim.new(0,px); u.PaddingTop=UDim.new(0,px); u.Parent=p
end

-- ============================================================
-- SCREEN GUI  (created immediately — no waiting)
-- ============================================================
local sg = Instance.new("ScreenGui")
sg.Name="LiftingGui"; sg.ResetOnSpawn=false; sg.DisplayOrder=10; sg.Parent=playerGui

-- ---- TOP BAR ----
local topBar = mkFrame(sg,"TopBar",UDim2.new(1,0,0,58),UDim2.new(0,0,0,0),Color3.fromRGB(12,12,20),0,5)
stroke(topBar,Color3.fromRGB(0,150,255),2)
grad(topBar,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(12,12,28)),ColorSequenceKeypoint.new(1,Color3.fromRGB(18,18,40))}))
mkLabel(topBar,"Logo",UDim2.new(0,185,1,0),UDim2.new(0,10,0,0),"💪 LIFTING SIM",Color3.fromRGB(255,200,0),18,Enum.Font.GothamBlack,6,Enum.TextXAlignment.Left)

local strF = mkFrame(topBar,"StrF",UDim2.new(0,195,0,42),UDim2.new(0.5,-200,0,8),Color3.fromRGB(18,18,38),0,6)
corner(strF,8); stroke(strF,Color3.fromRGB(0,200,255),1)
local strLbl     = mkLabel(strF,"Str",  UDim2.new(1,0,0.5,0),UDim2.new(0,0,0,0),  "💪 0",       Color3.fromRGB(100,220,255),17,Enum.Font.GothamBold,7)
local strGainLbl = mkLabel(strF,"Gain", UDim2.new(1,0,0.5,0),UDim2.new(0,0,0.5,0),"+0/lift",     Color3.fromRGB(100,255,100),12,Enum.Font.Gotham,7)

local coinF = mkFrame(topBar,"CoinF",UDim2.new(0,175,0,42),UDim2.new(0.5,10,0,8),Color3.fromRGB(35,28,8),0,6)
corner(coinF,8); stroke(coinF,Color3.fromRGB(255,200,0),1)
local coinLbl = mkLabel(coinF,"Coins",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),"💰 0",Color3.fromRGB(255,220,50),17,Enum.Font.GothamBold,7)

local pInfoF = mkFrame(topBar,"PInfo",UDim2.new(0,240,0,46),UDim2.new(1,-248,0,6),Color3.fromRGB(18,12,28),0,6)
corner(pInfoF,8); stroke(pInfoF,Color3.fromRGB(150,50,255),1)
local titleLbl   = mkLabel(pInfoF,"TitleL",  UDim2.new(1,-8,0.5,0),UDim2.new(0,6,0,0),   "[Newbie] "..player.Name,    Color3.fromRGB(200,200,255),13,Enum.Font.GothamBold,7,Enum.TextXAlignment.Left)
local rebirthLbl = mkLabel(pInfoF,"RebirthL",UDim2.new(1,-8,0.5,0),UDim2.new(0,6,0.5,0),"⚡ R:0 | ✨ Asc:0  x1.00",Color3.fromRGB(255,150,50),11,Enum.Font.Gotham,7,Enum.TextXAlignment.Left)

-- Progress bar
local progBg = mkFrame(sg,"ProgBg",UDim2.new(0,260,0,8),UDim2.new(0.5,-130,0,60),Color3.fromRGB(20,20,32),0,5)
corner(progBg,4)
local progFill = mkFrame(progBg,"Fill",UDim2.new(0,0,1,0),UDim2.new(0,0,0,0),Color3.fromRGB(0,200,100),0,6)
corner(progFill,4)
grad(progFill,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(0,255,150)),ColorSequenceKeypoint.new(1,Color3.fromRGB(0,150,80))}))

-- ---- LIFT PANEL ---- (compact horizontal bar pinned to very bottom)
local liftPanel = mkFrame(sg,"LiftPanel",UDim2.new(0,520,0,68),UDim2.new(0.5,-260,1,-74),Color3.fromRGB(10,12,22),0,5)
corner(liftPanel,12); stroke(liftPanel,Color3.fromRGB(0,200,255),2)
grad(liftPanel,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(10,18,38)),ColorSequenceKeypoint.new(1,Color3.fromRGB(6,10,20))}))

-- left: weight name + stats
local weightNameLbl  = mkLabel(liftPanel,"WName",UDim2.new(0,178,0,24),UDim2.new(0,8,0,4),   "🏋️ Paper Weight",  Color3.fromRGB(200,200,255),13,Enum.Font.GothamBold,6,Enum.TextXAlignment.Left)
local gainPerLiftLbl = mkLabel(liftPanel,"GainL",UDim2.new(0,178,0,16),UDim2.new(0,8,0,28),  "+0 str/lift",      Color3.fromRGB(100,255,100),11,Enum.Font.Gotham,6,Enum.TextXAlignment.Left)
local multLbl        = mkLabel(liftPanel,"MultL",UDim2.new(0,178,0,16),UDim2.new(0,8,0,46),  "Mult: 1.00x",      Color3.fromRGB(200,200,100),11,Enum.Font.Gotham,6,Enum.TextXAlignment.Left)

-- center: big lift button
local liftBtn = mkBtn(liftPanel,"LiftBtn",UDim2.new(0,164,0,54),UDim2.new(0,192,0,7),"LIFT!",Color3.fromRGB(0,140,50),Color3.fromRGB(255,255,255),6)
liftBtn.TextSize=28; corner(liftBtn,10); stroke(liftBtn,Color3.fromRGB(0,255,100),2)
grad(liftBtn,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(0,175,55)),ColorSequenceKeypoint.new(1,Color3.fromRGB(0,90,25))}))

-- right: auto toggle
local autoLiftBtn = mkBtn(liftPanel,"AutoBtn",UDim2.new(0,142,0,54),UDim2.new(0,364,0,7),"🔒 AUTO\n(Rebirth 1)",Color3.fromRGB(42,42,42),Color3.fromRGB(150,150,150),6)
autoLiftBtn.TextSize=11; corner(autoLiftBtn,8)

-- ---- SIDE BUTTONS ----
local sideF = mkFrame(sg,"Side",UDim2.new(0,95,0,360),UDim2.new(1,-104,0.5,-180),Color3.fromRGB(8,8,18),0.2,5)
corner(sideF,10)
local function sideBtn(nm,txt,col,yp)
	local b=mkBtn(sideF,nm,UDim2.new(1,-8,0,58),UDim2.new(0,4,0,yp),txt,col,Color3.fromRGB(255,255,255),6)
	b.TextSize=12; corner(b,8); stroke(b,Color3.fromRGB(255,255,255,60),1); return b
end
local shopSideBtn    = sideBtn("ShopBtn",   "🛒\nSHOP",     Color3.fromRGB(20,75,180),  4)
local rebirthSideBtn = sideBtn("RebirthBtn","⚡\nREBIRTH", Color3.fromRGB(180,80,20),  68)
local ascendSideBtn  = sideBtn("AscendBtn", "✨\nASCEND",  Color3.fromRGB(100,20,180), 132)
local lbSideBtn      = sideBtn("LBBtn",     "🏆\nTOP 50",  Color3.fromRGB(20,140,70),  196)
local bossSideBtn    = sideBtn("BossBtn",   "⚔️\nBOSS",   Color3.fromRGB(140,20,20),  260)

-- ---- SHOP SCREEN ----
local shopF = mkFrame(sg,"Shop",UDim2.new(0,610,0,530),UDim2.new(0.5,-305,0.5,-265),Color3.fromRGB(10,12,22),0,10)
corner(shopF,14); stroke(shopF,Color3.fromRGB(0,150,255),2); shopF.Visible=false

local shopHdr = mkFrame(shopF,"SHdr",UDim2.new(1,0,0,52),UDim2.new(0,0,0,0),Color3.fromRGB(12,18,38),0,11)
corner(shopHdr,14)
grad(shopHdr,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(0,80,200)),ColorSequenceKeypoint.new(1,Color3.fromRGB(0,40,100))}))
mkLabel(shopHdr,"T",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),"🛒 SHOP",Color3.fromRGB(255,255,255),22,Enum.Font.GothamBlack,12)
local shopCloseBtn=mkBtn(shopHdr,"X",UDim2.new(0,40,0,36),UDim2.new(1,-44,0,8),"✕",Color3.fromRGB(180,40,40),Color3.fromRGB(255,255,255),12)
corner(shopCloseBtn,8)

local tabBarF=mkFrame(shopF,"Tabs",UDim2.new(1,-16,0,38),UDim2.new(0,8,0,56),Color3.fromRGB(18,18,28),0,11)
corner(tabBarF,8)
local TAB_NAMES  = {"WEIGHTS","PETS","TITLES","MORPHS"}
local TAB_COLORS = {Color3.fromRGB(55,110,200),Color3.fromRGB(190,70,190),Color3.fromRGB(190,140,20),Color3.fromRGB(20,155,115)}
local tabBtns    = {}
for i,tn in ipairs(TAB_NAMES) do
	local tw=1/#TAB_NAMES
	local tb=mkBtn(tabBarF,"Tab_"..tn,UDim2.new(tw,-4,1,-4),UDim2.new(tw*(i-1),2,0,2),tn,Color3.fromRGB(28,28,45),Color3.fromRGB(180,180,180),12)
	tb.TextSize=12; corner(tb,6); tabBtns[i]=tb
end

local shopContF=mkFrame(shopF,"SCont",UDim2.new(1,-16,1,-106),UDim2.new(0,8,0,100),Color3.fromRGB(14,14,24),0,11)
corner(shopContF,8)
local shopScroll=mkScroll(shopContF,"SS",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),12)
listLayout(shopScroll,6); pad(shopScroll,6)
local currentTab="WEIGHTS"

local RARITY_COL={Common=Color3.fromRGB(180,180,180),Uncommon=Color3.fromRGB(50,200,50),Rare=Color3.fromRGB(60,110,255),Epic=Color3.fromRGB(155,0,255),Legendary=Color3.fromRGB(255,150,0),Mythic=Color3.fromRGB(255,50,100)}

local function clearScroll(sf)
	for _,c in pairs(sf:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
end

local function makeShopRow(col,nm,desc,price,owned,canBuy,onBuy,onEquip,isEq,extra,icon)
	local row=mkFrame(shopScroll,"R_"..nm,UDim2.new(1,-4,0,96),UDim2.new(0,2,0,0),Color3.fromRGB(18,20,32),0,13)
	corner(row,8); stroke(row,col or Color3.fromRGB(80,80,100),1)
	-- icon swatch (larger, with emoji displayed inside)
	local sw=mkFrame(row,"SW",UDim2.new(0,72,0,72),UDim2.new(0,8,0.5,-36),col or Color3.fromRGB(100,100,100),0,14); corner(sw,10)
	if icon and icon~="" then
		local il=mkLabel(sw,"Icon",UDim2.new(1,-4,1,-4),UDim2.new(0,2,0,2),icon,Color3.fromRGB(255,255,255),36,Enum.Font.GothamBold,15)
		il.TextScaled=true
	end
	mkFrame(row,"Glow",UDim2.new(0,80,0,80),UDim2.new(0,4,0.5,-40),col or Color3.fromRGB(100,100,100),0.75,13)
	mkLabel(row,"Nm",  UDim2.new(1,-175,0,22),UDim2.new(0,90,0,6),   nm,   Color3.fromRGB(255,255,255),15,Enum.Font.GothamBold,14,Enum.TextXAlignment.Left)
	mkLabel(row,"Ds",  UDim2.new(1,-175,0,34),UDim2.new(0,90,0,28),  desc or "",Color3.fromRGB(155,155,175),11,Enum.Font.Gotham,14,Enum.TextXAlignment.Left)
	if extra then mkLabel(row,"Ex",UDim2.new(1,-175,0,16),UDim2.new(0,90,0,64),extra,Color3.fromRGB(120,200,255),11,Enum.Font.GothamBold,14,Enum.TextXAlignment.Left) end
	mkLabel(row,"Pr",  UDim2.new(0,90,0,20), UDim2.new(1,-180,0,8), price or "FREE",(canBuy or owned) and Color3.fromRGB(255,215,0) or Color3.fromRGB(130,90,90),12,Enum.Font.GothamBold,14)
	if owned then
		if isEq then
			local b=mkBtn(row,"EqB",UDim2.new(0,86,0,30),UDim2.new(1,-94,0.5,-15),"✓ EQUIPPED",Color3.fromRGB(0,110,0),Color3.fromRGB(200,255,200),14)
			b.TextSize=11; corner(b,6)
		else
			local b=mkBtn(row,"EqB",UDim2.new(0,86,0,30),UDim2.new(1,-94,0.5,-15),"EQUIP",Color3.fromRGB(35,90,175),Color3.fromRGB(255,255,255),14)
			b.TextSize=13; corner(b,6); stroke(b,Color3.fromRGB(0,150,255),1)
			if onEquip then b.MouseButton1Click:Connect(onEquip) end
		end
	elseif canBuy then
		local b=mkBtn(row,"BuyB",UDim2.new(0,86,0,30),UDim2.new(1,-94,0.5,-15),"BUY",Color3.fromRGB(15,130,50),Color3.fromRGB(255,255,255),14)
		b.TextSize=15; corner(b,6); stroke(b,Color3.fromRGB(0,230,80),1)
		if onBuy then b.MouseButton1Click:Connect(onBuy) end
	else
		local b=mkBtn(row,"LkB",UDim2.new(0,86,0,30),UDim2.new(1,-94,0.5,-15),"🔒 LOCKED",Color3.fromRGB(55,38,38),Color3.fromRGB(140,100,100),14)
		b.TextSize=11; corner(b,6)
	end
end

local function populateShop(tab)
	clearScroll(shopScroll); currentTab=tab
	for i,tb in ipairs(tabBtns) do
		tb.BackgroundColor3=(TAB_NAMES[i]==tab) and TAB_COLORS[i] or Color3.fromRGB(28,28,45)
		tb.TextColor3=(TAB_NAMES[i]==tab) and Color3.fromRGB(255,255,255) or Color3.fromRGB(170,170,170)
	end
	local d = localData
	if tab=="WEIGHTS" then
		for i,w in ipairs(Config.WEIGHTS) do
			local ow=tFind(d.ownedWeights or {1},i); local isEq=(d.currentWeight or 1)==i
			local prev=i==1 or tFind(d.ownedWeights or {1},i-1)
			local can=prev and not ow and (d.coins or 0)>=w.price
			makeShopRow(w.color,w.name,w.desc,w.price==0 and "FREE" or "💰"..fmt(w.price),ow,can,
				function() if R.BuyWeight then R.BuyWeight:FireServer(i) end end,
				function() if R.BuyWeight then R.BuyWeight:FireServer(i) end end,
				isEq,"+"..fmt(w.gain).." str | +"..fmt(w.coinReward).." coins/lift", w.icon)
		end
	elseif tab=="PETS" then
		for _,p in ipairs(Config.PETS) do
			local ow=tFind(d.ownedPets or {},p.name); local isEq=d.equippedPet==p.name
			local can=not ow and not p.bossOnly and (d.coins or 0)>=p.price
			makeShopRow(p.color,p.name,p.desc,p.bossOnly and "👾 BOSS DROP" or "💰"..fmt(p.price),ow,can,
				function() if R.BuyPet then R.BuyPet:FireServer(p.name) end end,
				function() if R.EquipPet then R.EquipPet:FireServer(p.name) end end,
				isEq,p.rarity.." | +"..math.floor(p.mult*100).."% Strength", p.icon)
		end
	elseif tab=="TITLES" then
		for _,t in ipairs(Config.TITLES) do
			local ow=tFind(d.ownedTitles or {"Newbie"},t.name); local isEq=d.equippedTitle==t.name
			local can=not ow and (d.strength or 0)>=t.reqStrength and (d.coins or 0)>=t.price
			makeShopRow(t.color,t.name,t.desc,t.price==0 and "FREE" or "💰"..fmt(t.price),ow,can,
				function() if R.BuyTitle then R.BuyTitle:FireServer(t.name) end end,
				function() if R.EquipTitle then R.EquipTitle:FireServer(t.name) end end,
				isEq,"Requires: "..fmt(t.reqStrength).." Strength", t.icon)
		end
	elseif tab=="MORPHS" then
		for _,m in ipairs(Config.MORPHS) do
			local ow=tFind(d.ownedMorphs or {"Default"},m.name); local isEq=d.currentMorph==m.name
			local can=not ow and (d.maxStrength or 0)>=m.reqStrength and (d.coins or 0)>=m.price
			makeShopRow(m.color,m.name,m.desc,m.price==0 and "FREE" or "💰"..fmt(m.price),ow,can,
				function() if R.BuyMorph then R.BuyMorph:FireServer(m.name) end end,
				function() if R.EquipMorph then R.EquipMorph:FireServer(m.name) end end,
				isEq,"Req "..fmt(m.reqStrength).." max str | Scale "..m.scale.x.."x", m.icon)
		end
	end
end

for i,tb in ipairs(tabBtns) do tb.MouseButton1Click:Connect(function() populateShop(TAB_NAMES[i]) end) end
shopCloseBtn.MouseButton1Click:Connect(function() shopF.Visible=false end)
shopSideBtn.MouseButton1Click:Connect(function()
	shopF.Visible=not shopF.Visible
	if shopF.Visible then populateShop(currentTab) end
end)

-- ---- LEADERBOARD ----
local lbF=mkFrame(sg,"LB",UDim2.new(0,440,0,580),UDim2.new(0.5,-220,0.5,-290),Color3.fromRGB(10,12,22),0,10)
corner(lbF,14); stroke(lbF,Color3.fromRGB(255,200,0),2); lbF.Visible=false

local lbHdr=mkFrame(lbF,"LBH",UDim2.new(1,0,0,52),UDim2.new(0,0,0,0),Color3.fromRGB(28,22,5),0,11)
corner(lbHdr,14)
grad(lbHdr,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(100,78,0)),ColorSequenceKeypoint.new(1,Color3.fromRGB(50,38,0))}))
mkLabel(lbHdr,"T",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),"🏆 TOP 50 LEADERBOARD",Color3.fromRGB(255,220,50),20,Enum.Font.GothamBlack,12)
local lbClose=mkBtn(lbHdr,"X",UDim2.new(0,40,0,36),UDim2.new(1,-44,0,8),"✕",Color3.fromRGB(180,40,40),Color3.fromRGB(255,255,255),12)
corner(lbClose,8); lbClose.MouseButton1Click:Connect(function() lbF.Visible=false end)

local lbTabF=mkFrame(lbF,"LBTabs",UDim2.new(1,-16,0,38),UDim2.new(0,8,0,56),Color3.fromRGB(18,18,28),0,11)
corner(lbTabF,8)
local lbStrTab =mkBtn(lbTabF,"ST",UDim2.new(0.5,-2,1,-4),UDim2.new(0,2,0,2),"💪 STRENGTH",   Color3.fromRGB(0,80,200),Color3.fromRGB(255,255,255),12)
local lbTimeTab=mkBtn(lbTabF,"TT",UDim2.new(0.5,-2,1,-4),UDim2.new(0.5,2,0,2),"⏱️ TIME PLAYED",Color3.fromRGB(28,28,45),Color3.fromRGB(170,170,170),12)
lbStrTab.TextSize=13; lbTimeTab.TextSize=13; corner(lbStrTab,6); corner(lbTimeTab,6)

local lbContF=mkFrame(lbF,"LBC",UDim2.new(1,-16,1,-104),UDim2.new(0,8,0,100),Color3.fromRGB(14,14,22),0,11)
corner(lbContF,8)
local lbScroll=mkScroll(lbContF,"LBS",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),12)
listLayout(lbScroll,5); pad(lbScroll,5)
local currentLBTab="STRENGTH"
local MEDAL={"🥇","🥈","🥉"}

local function populateLB(tab)
	currentLBTab=tab
	lbStrTab.BackgroundColor3 =tab=="STRENGTH" and Color3.fromRGB(0,100,220) or Color3.fromRGB(28,28,45)
	lbTimeTab.BackgroundColor3=tab=="TIME"     and Color3.fromRGB(140,95,15)  or Color3.fromRGB(28,28,45)
	lbStrTab.TextColor3=Color3.fromRGB(255,255,255)
	lbTimeTab.TextColor3=tab=="TIME" and Color3.fromRGB(255,255,255) or Color3.fromRGB(170,170,170)
	for _,c in pairs(lbScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local data=tab=="STRENGTH" and lbStrength or lbTime
	if #data==0 then mkLabel(lbScroll,"E",UDim2.new(1,0,0,40),UDim2.new(0,0,0,6),"No leaderboard data yet...",Color3.fromRGB(140,140,140),14,Enum.Font.Gotham,13); return end
	for i,e in ipairs(data) do
		local isMe=e.name==player.Name
		local rf=mkFrame(lbScroll,"R"..i,UDim2.new(1,-4,0,46),UDim2.new(0,2,0,0),isMe and Color3.fromRGB(14,24,44) or Color3.fromRGB(16,18,30),0,13)
		corner(rf,6); if isMe then stroke(rf,Color3.fromRGB(0,200,255),2) end
		local rc=i<=3 and ({Color3.fromRGB(255,215,0),Color3.fromRGB(200,200,200),Color3.fromRGB(200,120,50)})[i] or Color3.fromRGB(180,180,180)
		mkLabel(rf,"Rk",UDim2.new(0,38,1,0),UDim2.new(0,5,0,0),i<=3 and MEDAL[i] or "#"..i,rc,17,Enum.Font.GothamBold,14,Enum.TextXAlignment.Left)
		mkLabel(rf,"Nm",UDim2.new(1,-170,1,0),UDim2.new(0,48,0,0),isMe and ("⭐ "..e.name) or e.name,isMe and Color3.fromRGB(100,220,255) or Color3.fromRGB(220,220,220),14,Enum.Font.GothamBold,14,Enum.TextXAlignment.Left)
		local vt=tab=="STRENGTH" and ("💪 "..fmt(e.value)) or ("⏱️ "..fmtTime(e.value))
		mkLabel(rf,"Vl",UDim2.new(0,112,1,0),UDim2.new(1,-118,0,0),vt,rc,14,Enum.Font.GothamBold,14,Enum.TextXAlignment.Right)
	end
end

lbStrTab.MouseButton1Click:Connect(function() populateLB("STRENGTH") end)
lbTimeTab.MouseButton1Click:Connect(function() populateLB("TIME") end)
lbSideBtn.MouseButton1Click:Connect(function() lbF.Visible=not lbF.Visible; if lbF.Visible then populateLB(currentLBTab) end end)

-- ---- BOSS HUD ----
local bossHud=mkFrame(sg,"BH",UDim2.new(0,420,0,64),UDim2.new(0.5,-210,0,62),Color3.fromRGB(14,4,4),0,8)
corner(bossHud,10); stroke(bossHud,Color3.fromRGB(255,40,0),2); bossHud.Visible=false
local bossNameLbl=mkLabel(bossHud,"BN",UDim2.new(1,0,0,24),UDim2.new(0,0,0,2),"BOSS",Color3.fromRGB(255,100,50),15,Enum.Font.GothamBold,9)
local bossHPBg=mkFrame(bossHud,"HB",UDim2.new(0.95,0,0,18),UDim2.new(0.025,0,0,28),Color3.fromRGB(38,8,8),0,9); corner(bossHPBg,6)
local bossHPBar=mkFrame(bossHPBg,"HF",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),Color3.fromRGB(210,45,45),0,10); corner(bossHPBar,6)
grad(bossHPBar,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,90,45)),ColorSequenceKeypoint.new(1,Color3.fromRGB(170,18,18))}))
local bossHPTxt=mkLabel(bossHPBg,"HT",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),"",Color3.fromRGB(255,255,255),12,Enum.Font.GothamBold,11)

-- ---- REBIRTH POPUP ----
local rbPop=mkFrame(sg,"RBP",UDim2.new(0,400,0,240),UDim2.new(0.5,-200,0.5,-120),Color3.fromRGB(10,14,28),0,15)
corner(rbPop,16); stroke(rbPop,Color3.fromRGB(255,150,0),2); rbPop.Visible=false
grad(rbPop,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(14,20,42)),ColorSequenceKeypoint.new(1,Color3.fromRGB(8,10,20))}))
mkLabel(rbPop,"T",UDim2.new(1,0,0,44),UDim2.new(0,0,0,10),"⚡ REBIRTH",Color3.fromRGB(255,150,0),26,Enum.Font.GothamBlack,16)
local rbInfoLbl=mkLabel(rbPop,"I",UDim2.new(1,-20,0,80),UDim2.new(0,10,0,58),"",Color3.fromRGB(200,200,200),13,Enum.Font.Gotham,16)
local rbConfirm=mkBtn(rbPop,"C",UDim2.new(0.45,0,0,44),UDim2.new(0,10,1,-54),"⚡ CONFIRM",Color3.fromRGB(200,95,0),Color3.fromRGB(255,255,255),16)
local rbCancel =mkBtn(rbPop,"X",UDim2.new(0.45,0,0,44),UDim2.new(0.5,4,1,-54),"CANCEL",    Color3.fromRGB(55,55,55),Color3.fromRGB(200,200,200),16)
rbConfirm.TextSize=15; rbCancel.TextSize=15; corner(rbConfirm,10); corner(rbCancel,10)
rbCancel.MouseButton1Click:Connect(function() rbPop.Visible=false end)

-- ---- ASCEND POPUP ----
local ascPop=mkFrame(sg,"AP",UDim2.new(0,400,0,260),UDim2.new(0.5,-200,0.5,-130),Color3.fromRGB(8,4,18),0,15)
corner(ascPop,16); stroke(ascPop,Color3.fromRGB(200,100,255),3); ascPop.Visible=false
grad(ascPop,ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(18,4,38)),ColorSequenceKeypoint.new(1,Color3.fromRGB(7,2,14))}))
mkLabel(ascPop,"T",UDim2.new(1,0,0,44),UDim2.new(0,0,0,10),"✨ ASCENSION",Color3.fromRGB(200,100,255),26,Enum.Font.GothamBlack,16)
local ascInfoLbl=mkLabel(ascPop,"I",UDim2.new(1,-20,0,90),UDim2.new(0,10,0,58),"",Color3.fromRGB(200,200,200),13,Enum.Font.Gotham,16)
local ascConfirm=mkBtn(ascPop,"C",UDim2.new(0.45,0,0,44),UDim2.new(0,10,1,-54),"✨ ASCEND",Color3.fromRGB(115,45,195),Color3.fromRGB(255,255,255),16)
local ascCancel =mkBtn(ascPop,"X",UDim2.new(0.45,0,0,44),UDim2.new(0.5,4,1,-54),"CANCEL",   Color3.fromRGB(55,55,55),Color3.fromRGB(200,200,200),16)
ascConfirm.TextSize=15; ascCancel.TextSize=15; corner(ascConfirm,10); corner(ascCancel,10)
ascCancel.MouseButton1Click:Connect(function() ascPop.Visible=false end)

-- ---- NOTIFICATIONS (bottom-right, stack up) ----
local notifStack={}
local function showNotif(text,col)
	while #notifStack>5 do local o=table.remove(notifStack,1); if o and o.Parent then o:Destroy() end end
	local idx=#notifStack+1
	local n=mkFrame(sg,"Notif_"..tick(),UDim2.new(0,340,0,42),UDim2.new(1,-350,1,-(52+(idx-1)*48)),Color3.fromRGB(14,14,24),0,20)
	corner(n,8); stroke(n,col or Color3.fromRGB(0,200,100),2)
	mkLabel(n,"T",UDim2.new(1,-14,1,0),UDim2.new(0,7,0,0),text,col or Color3.fromRGB(200,255,200),13,Enum.Font.GothamBold,21)
	table.insert(notifStack,n)
	task.delay(3.5,function()
		for _,c in pairs(n:GetChildren()) do if c:IsA("TextLabel") then TweenService:Create(c,TweenInfo.new(0.4),{TextTransparency=1}):Play() end end
		TweenService:Create(n,TweenInfo.new(0.4),{BackgroundTransparency=1}):Play()
		task.wait(0.45)
		if n and n.Parent then n:Destroy() end
		for i2,n2 in ipairs(notifStack) do if n2==n then table.remove(notifStack,i2); break end end
		for i2,n2 in ipairs(notifStack) do
			if n2 and n2.Parent then TweenService:Create(n2,TweenInfo.new(0.2),{Position=UDim2.new(1,-350,1,-(52+(i2-1)*48))}):Play() end
		end
	end)
end

-- ============================================================
-- HUD UPDATE
-- ============================================================
local function updateHUD()
	local d=localData; if not next(d) then return end
	local str=d.strength or 0; local coins=d.coins or 0
	local rb=d.rebirths or 0;  local asc=d.ascensions or 0
	local wData=Config.WEIGHTS[d.currentWeight or 1]

	local petMult=1
	if d.equippedPet then
		for _,p in ipairs(Config.PETS) do if p.name==d.equippedPet then petMult=1+p.mult; break end end
	end
	local totalMult=(d.rebirthMult or 1)*(d.ascensionMult or 1)*petMult
	local gain=math.floor((wData and wData.gain or 1)*totalMult)

	strLbl.Text="💪 "..fmt(str);   strGainLbl.Text="+"..fmt(gain).."/lift"
	coinLbl.Text="💰 "..fmt(coins)

	local tCol=Color3.fromRGB(200,200,255)
	for _,t in ipairs(Config.TITLES) do if t.name==(d.equippedTitle or "Newbie") then tCol=t.color; break end end
	titleLbl.Text="["..( d.equippedTitle or "Newbie").."] "..player.Name; titleLbl.TextColor3=tCol
	rebirthLbl.Text="⚡ R:"..rb.." | ✨ Asc:"..asc.."  x"..string.format("%.2f",totalMult)
	weightNameLbl.Text="🏋️ "..(wData and wData.name or "???")
	gainPerLiftLbl.Text="+"..fmt(gain).." strength/lift"
	multLbl.Text="Multiplier: "..string.format("%.2f",totalMult).."x"

	local nextRB=Config.REBIRTHS[rb+1]
	if nextRB then
		TweenService:Create(progFill,TweenInfo.new(0.12),{Size=UDim2.new(math.min(1,str/nextRB.reqStrength),0,1,0)}):Play()
	else progFill.Size=UDim2.new(1,0,1,0) end

	local autoUnlocked=rb>=1
	autoLiftBtn.Text=autoUnlocked and (autoOn and "AUTO: ✅ ON" or "AUTO: ❌ OFF") or "🔒 AUTO (1st Rebirth)"
	autoLiftBtn.BackgroundColor3=autoOn and Color3.fromRGB(0,100,40) or Color3.fromRGB(42,42,42)
	rebirthSideBtn.BackgroundColor3=(nextRB and str>=nextRB.reqStrength) and Color3.fromRGB(215,95,0) or Color3.fromRGB(80,45,18)
	local nextAsc=Config.ASCENSIONS[(asc or 0)+1]
	ascendSideBtn.BackgroundColor3=(nextAsc and rb>=nextAsc.reqRebirths) and Color3.fromRGB(125,48,210) or Color3.fromRGB(58,28,78)
	bossSideBtn.BackgroundColor3=bossInfo.active and Color3.fromRGB(190,28,28) or Color3.fromRGB(80,18,18)
end

-- ============================================================
-- LIFT LOGIC
-- ============================================================
local function doLift()
	if liftCD then return end
	liftCD=true
	if R.Lift then R.Lift:FireServer() end
	TweenService:Create(liftBtn,TweenInfo.new(0.05),{Size=UDim2.new(0,150,0,46)}):Play()
	task.delay(0.1,function() TweenService:Create(liftBtn,TweenInfo.new(0.1),{Size=UDim2.new(0,164,0,54)}):Play() end)
	task.delay(0.13,function() liftCD=false end)
end

liftBtn.MouseButton1Click:Connect(doLift)
autoLiftBtn.MouseButton1Click:Connect(function()
	if (localData.rebirths or 0)<1 then showNotif("⚡ Auto Lift unlocks at Rebirth 1!",Color3.fromRGB(255,150,0)); return end
	autoOn=not autoOn
	autoLiftBtn.Text=autoOn and "AUTO: ✅ ON" or "AUTO: ❌ OFF"
	autoLiftBtn.BackgroundColor3=autoOn and Color3.fromRGB(0,100,40) or Color3.fromRGB(42,42,42)
end)
RunService.Heartbeat:Connect(function(dt)
	if autoOn and (localData.rebirths or 0)>=1 then
		autoTimer=autoTimer+dt
		if autoTimer>=0.18 then autoTimer=0; if R.Lift then R.Lift:FireServer() end end
	end
end)
UserInputService.InputBegan:Connect(function(inp,gp)
	if gp then return end
	if inp.KeyCode==Enum.KeyCode.E or inp.KeyCode==Enum.KeyCode.Space then doLift() end
end)

-- ---- REBIRTH / ASCEND buttons ----
rebirthSideBtn.MouseButton1Click:Connect(function()
	local rb=localData.rebirths or 0; local nx=Config.REBIRTHS[rb+1]
	if not nx then showNotif("⚡ Max rebirths! Ascend now!",Color3.fromRGB(255,200,0)); return end
	rbInfoLbl.Text=string.format("Rebirth %d: %s\nRequires: %s Strength\nGain: x%.1f Mult\n\nStrength & weights reset.\nCoins / pets / titles kept.",rb+1,nx.name,fmt(nx.reqStrength),nx.mult)
	rbPop.Visible=true
end)
rbConfirm.MouseButton1Click:Connect(function() rbPop.Visible=false; if R.Rebirth then R.Rebirth:FireServer() end end)

ascendSideBtn.MouseButton1Click:Connect(function()
	local asc=localData.ascensions or 0; local nx=Config.ASCENSIONS[asc+1]
	if not nx then showNotif("❌ Maximum Ascensions reached!",Color3.fromRGB(255,50,50)); return end
	ascInfoLbl.Text=string.format("Ascension %d: %s\nRequires: %d Rebirths\nGain: x%d PERMANENT Mult\nAura: %s\n\nRebirths & strength reset.",asc+1,nx.name,nx.reqRebirths,nx.permMult,nx.aura)
	ascPop.Visible=true
end)
ascConfirm.MouseButton1Click:Connect(function() ascPop.Visible=false; if R.Ascend then R.Ascend:FireServer() end end)

bossSideBtn.MouseButton1Click:Connect(function()
	if bossInfo.active then showNotif("⚔️ Boss in the Arena — go fight!",Color3.fromRGB(255,80,80))
	else showNotif("😴 No boss right now. One spawns soon!",Color3.fromRGB(150,150,150)) end
end)

-- ============================================================
-- CONNECT REMOTES  (async — GUI is already fully visible above)
-- ============================================================
task.spawn(function()
	local names={"UpdateData","Lift","BuyWeight","BuyPet","EquipPet","BuyTitle","EquipTitle",
		"BuyMorph","EquipMorph","Rebirth","Ascend","BossUpdate","UpdateLeaderboard","Notification"}
	for _,n in ipairs(names) do
		local obj=ReplicatedStorage:WaitForChild(n, 30)
		if obj then R[n]=obj end
	end

	R.UpdateData.OnClientEvent:Connect(function(data)
		localData=data; updateHUD(); updateWeightModel()
		if shopF.Visible then populateShop(currentTab) end
		if lbF.Visible   then populateLB(currentLBTab)  end
	end)

	R.UpdateLeaderboard.OnClientEvent:Connect(function(sData,tData)
		lbStrength=sData or {}; lbTime=tData or {}
		if lbF.Visible then populateLB(currentLBTab) end
	end)

	R.BossUpdate.OnClientEvent:Connect(function(data)
		bossInfo=data
		if data.active then
			bossHud.Visible=true
			local pct=math.max(0,math.min(1,(data.hp or 0)/(data.maxHP or 1)))
			bossNameLbl.Text=(data.name or "BOSS").." ⚔️ — Click in Arena!"
			TweenService:Create(bossHPBar,TweenInfo.new(0.3),{Size=UDim2.new(pct,0,1,0)}):Play()
			bossHPTxt.Text=fmt(data.hp or 0).." / "..fmt(data.maxHP or 0)
			if data.hp==data.maxHP then showNotif("⚔️ "..(data.name or "Boss").." appeared! Head to the Boss Arena!",Color3.fromRGB(255,50,50)) end
		else
			bossHud.Visible=false
			if data.killed then showNotif("💀 "..(data.name or "Boss").." was defeated!",Color3.fromRGB(255,150,0)) end
		end
		updateHUD()
	end)

	R.Notification.OnClientEvent:Connect(function(text,col)
		showNotif(text,col)
	end)

	-- Ask server for our data now that remotes are ready
	if R.Lift then R.Lift:FireServer() end  -- harmless trigger that makes server send UpdateData
	showNotif("💪 Welcome to Lifting Simulator! Press E or click LIFT!",Color3.fromRGB(0,200,255))
end)

-- ============================================================
-- EQUIPPED WEIGHT VISUAL
-- ============================================================
local function updateWeightModel()
	local char = player.Character
	if not char then return end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand then return end
	for _, v in pairs(char:GetDescendants()) do
		if v:IsA("BasePart") and v.Name:sub(1,5) == "EqWt_" then v:Destroy() end
		if v:IsA("Weld")     and v.Name:sub(1,5) == "EqWt_" then v:Destroy() end
	end
	local idx   = localData.currentWeight or 1
	local wData = Config.WEIGHTS[idx]
	if not wData then return end
	local t  = (idx-1)/51
	local s  = 1 + t*14
	local col = wData.color
	local M  = Enum.Material.Metal
	local N  = Enum.Material.Neon
	local SP = Enum.Material.SmoothPlastic
	local W  = Enum.Material.Wood
	local GL = Enum.Material.Glass
	local GR = Enum.Material.Granite
	local SL = Enum.Material.Slate
	local MR = Enum.Material.Marble
	local CY = Enum.PartType.Cylinder
	local BA = Enum.PartType.Ball
	local V  = Vector3.new
	local CF = CFrame.new
	local CA = CFrame.Angles
	local Rd = math.rad
	local _n = 0
	local function P(size, c0, mat, col2, shape, trans)
		_n = _n+1
		local p = Instance.new("Part")
		if shape then p.Shape = shape end
		p.Name="EqWt_p".._n; p.Size=size; p.Color=col2 or col; p.Material=mat or M
		p.Anchored=false; p.CanCollide=false; p.CastShadow=false; p.Massless=true
		p.Transparency=trans or 0; p.Parent=char
		local w=Instance.new("Weld"); w.Name="EqWt_w".._n
		w.Part0=hand; w.Part1=p; w.C0=c0; w.C1=CF(); w.Parent=char
		return p
	end
	local Y = -0.55
	if idx==1 then
		P(V(s*.90,s*.90,s*.90),CF(0,Y,0),GL,Color3.fromRGB(210,210,210),BA)
		P(V(s*1.0,s*.08,s*1.0),CF(0,Y-s*.28,0),SP,Color3.fromRGB(180,180,180),CY)
		P(V(s*.08,s*.28,s*.28),CF(0,Y-s*.28,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(150,200,255),CY)
		P(V(s*.86,s*.05,s*.86),CF(0,Y+s*.06,0)*CA(0,0,0),SP,Color3.fromRGB(160,160,160),CY)
		P(V(s*.04,s*.20,s*.20),CF(0,Y-s*.30,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(80,60,60),CY)
	elseif idx==2 then
		P(V(s*1.4,s*.55,s*.55),CF(0,Y,0),SP,Color3.fromRGB(255,220,130))
		P(V(s*.12,s*.60,s*.60),CF(s*.68,Y,0),SP,Color3.fromRGB(255,180,80))
		P(V(s*.12,s*.60,s*.60),CF(-s*.68,Y,0),SP,Color3.fromRGB(255,180,80))
		P(V(s*.07,s*.62,s*.62),CF(s*.30,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,100,100),CY)
		P(V(s*.07,s*.62,s*.62),CF(-s*.30,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,100,100),CY)
		P(V(s*.07,s*.62,s*.62),CF(0,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(100,200,100),CY)
		P(V(s*.10,s*.10,s*.10),CF(0,Y+s*.28,s*.28),SP,Color3.fromRGB(255,150,50),BA)
		P(V(s*.10,s*.10,s*.10),CF(0,Y-s*.28,s*.28),SP,Color3.fromRGB(255,150,50),BA)
	elseif idx==3 then
		P(V(s*1.0,s*.15,s*.15),CF(0,Y,0),SP,Color3.fromRGB(100,180,255))
		P(V(s*.20,s*.65,s*.65),CF(s*.55,Y,0),SP,Color3.fromRGB(100,180,255))
		P(V(s*.20,s*.65,s*.65),CF(-s*.55,Y,0),SP,Color3.fromRGB(100,180,255))
		P(V(s*.20,s*.72,s*.35),CF(s*.55,Y,0)*CA(0,Rd(45),0),SP,Color3.fromRGB(80,160,235))
		P(V(s*.20,s*.72,s*.35),CF(-s*.55,Y,0)*CA(0,Rd(45),0),SP,Color3.fromRGB(80,160,235))
		P(V(s*.08,s*.18,s*.18),CF(s*.20,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,255,255),CY)
		P(V(s*.08,s*.18,s*.18),CF(-s*.20,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,255,255),CY)
		P(V(s*1.05,s*.06,s*.15),CF(0,Y+s*.11,0),SP,Color3.fromRGB(255,50,50))
	elseif idx==4 then
		P(V(s*.20,s*.80,s*.80),CF(s*.45,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(80,200,80),CY)
		P(V(s*.20,s*.80,s*.80),CF(-s*.45,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(80,200,80),CY)
		P(V(s*.16,s*.44,s*.44),CF(s*.45,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(120,120,120),CY)
		P(V(s*.16,s*.44,s*.44),CF(-s*.45,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(120,120,120),CY)
		P(V(s*.80,s*.12,s*.12),CF(0,Y,0),M,Color3.fromRGB(160,160,160))
		P(V(s*.08,s*.18,s*.18),CF(s*.34,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(80,80,80),CY)
		P(V(s*.08,s*.18,s*.18),CF(-s*.34,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(80,80,80),CY)
		P(V(s*.04,s*.52,s*.52),CF(s*.45,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(50,150,50),CY,.5)
		P(V(s*.04,s*.52,s*.52),CF(-s*.45,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(50,150,50),CY,.5)
	elseif idx==5 then
		P(V(s*.14,s*1.40,s*.14),CF(0,Y,0)*CA(0,0,Rd(90)),W,Color3.fromRGB(139,90,43),CY)
		P(V(s*.08,s*.18,s*.18),CF(s*.68,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(100,80,60),CY)
		P(V(s*.08,s*.18,s*.18),CF(-s*.68,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(100,80,60),CY)
		P(V(s*.08,s*.18,s*.18),CF(s*.30,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(80,60,40),CY)
		P(V(s*.10,s*.10,s*.10),CF(0,Y+s*.10,s*.10),W,Color3.fromRGB(110,70,30),BA)
		P(V(s*.08,s*.08,s*.08),CF(s*.25,Y-s*.10,s*.09),W,Color3.fromRGB(110,70,30),BA)
		P(V(s*.08,s*.08,s*.08),CF(-s*.20,Y+s*.10,s*.09),W,Color3.fromRGB(110,70,30),BA)
		P(V(s*1.40,s*.05,s*.16),CF(0,Y+s*.10,0),W,Color3.fromRGB(120,80,40))
		P(V(s*1.40,s*.05,s*.16),CF(0,Y-s*.10,0),W,Color3.fromRGB(100,65,30))
		P(V(s*.16,s*1.44,s*.16),CF(0,Y,0)*CA(0,0,Rd(90)),W,Color3.fromRGB(160,110,55),CY,.4)
	elseif idx==6 then
		P(V(s*1.80,s*.14,s*.14),CF(0,Y,0),M,Color3.fromRGB(160,160,170))
		P(V(s*.22,s*.80,s*.80),CF(s*.70,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(80,82,88),CY)
		P(V(s*.18,s*.65,s*.65),CF(s*.56,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(70,72,78),CY)
		P(V(s*.14,s*.50,s*.50),CF(s*.44,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(60,62,68),CY)
		P(V(s*.22,s*.80,s*.80),CF(-s*.70,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(80,82,88),CY)
		P(V(s*.18,s*.65,s*.65),CF(-s*.56,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(70,72,78),CY)
		P(V(s*.14,s*.50,s*.50),CF(-s*.44,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(60,62,68),CY)
		P(V(s*.10,s*.20,s*.20),CF(s*.33,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(40,40,40),CY)
		P(V(s*.10,s*.20,s*.20),CF(-s*.33,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(40,40,40),CY)
		P(V(s*.50,s*.17,s*.17),CF(0,Y,0),M,Color3.fromRGB(120,120,120))
		P(V(s*.08,s*.17,s*.17),CF(s*.86,Y,0),M,Color3.fromRGB(160,160,160),CY)
		P(V(s*.08,s*.17,s*.17),CF(-s*.86,Y,0),M,Color3.fromRGB(160,160,160),CY)
	elseif idx==7 then
		P(V(s*2.0,s*.13,s*.13),CF(0,Y,0),M,Color3.fromRGB(200,200,210))
		P(V(s*.26,s*.90,s*.90),CF(s*.80,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(160,162,170),CY)
		P(V(s*.20,s*.72,s*.72),CF(s*.64,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(150,152,160),CY)
		P(V(s*.16,s*.56,s*.56),CF(s*.50,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(140,142,150),CY)
		P(V(s*.12,s*.44,s*.44),CF(s*.38,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(130,132,140),CY)
		P(V(s*.26,s*.90,s*.90),CF(-s*.80,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(160,162,170),CY)
		P(V(s*.20,s*.72,s*.72),CF(-s*.64,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(150,152,160),CY)
		P(V(s*.16,s*.56,s*.56),CF(-s*.50,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(140,142,150),CY)
		P(V(s*.12,s*.44,s*.44),CF(-s*.38,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(130,132,140),CY)
		P(V(s*.10,s*.16,s*.16),CF(s*.96,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,200,50),CY)
		P(V(s*.10,s*.16,s*.16),CF(-s*.96,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,200,50),CY)
		P(V(s*.08,s*.16,s*.16),CF(s*1.04,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(200,200,210),CY)
		P(V(s*.08,s*.16,s*.16),CF(-s*1.04,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(200,200,210),CY)
		P(V(s*.50,s*.16,s*.16),CF(0,Y,0),SP,Color3.fromRGB(80,80,80))
		P(V(s*.22,s*.16,s*.16),CF(s*.25,Y,0),SP,Color3.fromRGB(80,80,80))
		P(V(s*.22,s*.16,s*.16),CF(-s*.25,Y,0),SP,Color3.fromRGB(80,80,80))
	elseif idx==8 then
		P(V(s*1.4,s*.65,s*.65),CF(0,Y,0),GR,Color3.fromRGB(155,150,140))
		P(V(s*.60,s*.30,s*.30),CF(s*.35,Y,0),GR,Color3.fromRGB(100,95,90))
		P(V(s*.60,s*.30,s*.30),CF(-s*.35,Y,0),GR,Color3.fromRGB(100,95,90))
		P(V(s*.05,s*.25,s*.05),CF(s*.70,Y+s*.34,0),M,Color3.fromRGB(180,80,60))
		P(V(s*.05,s*.25,s*.05),CF(-s*.70,Y+s*.34,0),M,Color3.fromRGB(180,80,60))
		P(V(s*.05,s*.25,s*.05),CF(s*.70,Y-s*.34,0),M,Color3.fromRGB(180,80,60))
		P(V(s*.05,s*.25,s*.05),CF(-s*.70,Y-s*.34,0),M,Color3.fromRGB(180,80,60))
		P(V(s*.14,s*.14,s*.14),CF(0,Y+s*.34,s*.34),GR,Color3.fromRGB(140,135,130),BA)
		P(V(s*.12,s*.12,s*.12),CF(s*.30,Y-s*.32,s*.32),GR,Color3.fromRGB(130,125,120),BA)
		P(V(s*.10,s*.10,s*.10),CF(-s*.25,Y+s*.30,s*.30),GR,Color3.fromRGB(135,130,125),BA)
		P(V(s*1.42,s*.04,s*.66),CF(0,Y+s*.34,0),GR,Color3.fromRGB(120,115,110))
		P(V(s*1.42,s*.04,s*.66),CF(0,Y-s*.34,0),GR,Color3.fromRGB(120,115,110))
	elseif idx==9 then
		P(V(s*.35,s*.90,s*.90),CF(0,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(30,30,30),CY)
		P(V(s*.26,s*.65,s*.65),CF(0,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(180,180,200),CY)
		P(V(s*.20,s*.36,s*.36),CF(0,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(200,200,220),CY)
		P(V(s*.28,s*.50,s*.50),CF(0,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(20,20,20),CY,.3)
		for _, a in pairs({0,45,90,135,180,225,270,315}) do
			P(V(s*.36,s*.10,s*.10),CF(0,Y,0)*CF(0,s*.44,0)*CA(Rd(a),0,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(40,40,40))
		end
		P(V(s*.08,s*.06,s*.06),CF(s*.14,Y+s*.33,0),M,Color3.fromRGB(150,150,150),CY)
		for _, a in pairs({0,72,144,216,288}) do
			P(V(s*.07,s*.07,s*.07),CF(s*.14,Y+math.sin(Rd(a))*s*.22,math.cos(Rd(a))*s*.22),M,Color3.fromRGB(200,200,200),BA)
		end
	elseif idx==10 then
		P(V(s*.88,s*.88,s*.88),CF(0,Y,0),GR,Color3.fromRGB(120,110,100),BA)
		P(V(s*.44,s*.44,s*.44),CF(s*.30,Y+s*.30,s*.20),GR,Color3.fromRGB(110,100,90),BA)
		P(V(s*.32,s*.32,s*.32),CF(-s*.28,Y+s*.28,s*.20),GR,Color3.fromRGB(115,105,95),BA)
		P(V(s*.24,s*.24,s*.24),CF(s*.20,Y-s*.30,s*.25),GR,Color3.fromRGB(105,95,85),BA)
		P(V(s*.18,s*.18,s*.18),CF(-s*.20,Y-s*.28,s*.20),GR,Color3.fromRGB(100,90,80),BA)
		P(V(s*.14,s*.14,s*.14),CF(s*.40,Y-s*.10,s*.20),GR,Color3.fromRGB(125,115,105),BA)
		P(V(s*.22,s*.06,s*.22),CF(0,Y+s*.45,0),SP,Color3.fromRGB(60,100,60),nil,.2)
		P(V(s*.16,s*.06,s*.16),CF(s*.22,Y+s*.38,s*.18),SP,Color3.fromRGB(50,90,50),nil,.2)
		P(V(s*.80,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(30)),SP,Color3.fromRGB(60,55,50))
		P(V(s*.50,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(80)),SP,Color3.fromRGB(60,55,50))
	elseif idx==11 then
		P(V(s*1.2,s*.16,s*.16),CF(0,Y,0),M,Color3.fromRGB(255,215,0))
		P(V(s*.18,s*.72,s*.72),CF(s*.58,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,200,0),CY)
		P(V(s*.14,s*.55,s*.55),CF(s*.52,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,215,0),CY)
		P(V(s*.18,s*.72,s*.72),CF(-s*.58,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,200,0),CY)
		P(V(s*.14,s*.55,s*.55),CF(-s*.52,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,215,0),CY)
		P(V(s*.06,s*.22,s*.22),CF(s*.30,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,80,80),CY)
		P(V(s*.06,s*.22,s*.22),CF(-s*.30,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(80,80,255),CY)
		P(V(s*.10,s*.10,s*.10),CF(s*.30,Y+s*.12,0),N,Color3.fromRGB(255,50,50),BA)
		P(V(s*.10,s*.10,s*.10),CF(-s*.30,Y+s*.12,0),N,Color3.fromRGB(50,50,255),BA)
		P(V(s*.10,s*.20,s*.20),CF(s*.70,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,230,100),CY)
		P(V(s*.10,s*.20,s*.20),CF(-s*.70,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,230,100),CY)
		P(V(s*.04,s*.18,s*.18),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,240,100),CY,.5)
	elseif idx==12 then
		P(V(s*1.1,s*.14,s*.14),CF(0,Y,0),GL,Color3.fromRGB(180,240,255))
		P(V(s*.20,s*.75,s*.75),CF(s*.56,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(200,245,255),CY)
		P(V(s*.20,s*.75,s*.75),CF(-s*.56,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(200,245,255),CY)
		P(V(s*.16,s*.72,s*.36),CF(s*.56,Y,0)*CA(0,0,Rd(90))*CA(0,Rd(45),0),GL,Color3.fromRGB(220,250,255))
		P(V(s*.16,s*.72,s*.36),CF(-s*.56,Y,0)*CA(0,0,Rd(90))*CA(0,Rd(45),0),GL,Color3.fromRGB(220,250,255))
		P(V(s*.16,s*.72,s*.36),CF(s*.56,Y,0)*CA(0,0,Rd(90))*CA(0,Rd(90),0),GL,Color3.fromRGB(210,248,255))
		P(V(s*.16,s*.72,s*.36),CF(-s*.56,Y,0)*CA(0,0,Rd(90))*CA(0,Rd(90),0),GL,Color3.fromRGB(210,248,255))
		P(V(s*.10,s*.10,s*.10),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA)
		P(V(s*.08,s*.80,s*.08),CF(s*.56,Y,0),N,Color3.fromRGB(200,230,255),nil,.6)
		P(V(s*.08,s*.08,s*.80),CF(s*.56,Y,0),N,Color3.fromRGB(200,230,255),nil,.6)
		P(V(s*.08,s*.80,s*.08),CF(-s*.56,Y,0),N,Color3.fromRGB(200,230,255),nil,.6)
		P(V(s*.12,s*.18,s*.18),CF(s*.70,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(255,255,255),CY)
	elseif idx==13 then
		P(V(s*.30,s*1.30,s*.30),CF(0,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(200,100,255))
		P(V(s*.22,s*.80,s*.22),CF(0,Y,0)*CA(Rd(20),0,Rd(90)),GL,Color3.fromRGB(180,80,240))
		P(V(s*.22,s*.80,s*.22),CF(0,Y,0)*CA(-Rd(20),0,Rd(90)),GL,Color3.fromRGB(190,90,245))
		P(V(s*.22,s*.80,s*.22),CF(0,Y,0)*CA(0,Rd(20),Rd(90)),GL,Color3.fromRGB(175,75,235))
		P(V(s*.22,s*.80,s*.22),CF(0,Y,0)*CA(0,-Rd(20),Rd(90)),GL,Color3.fromRGB(185,85,240))
		P(V(s*.60,s*.60,s*.60),CF(0,Y,0),N,Color3.fromRGB(200,50,255),BA,.4)
		P(V(s*.06,s*.50,s*.50),CF(0,Y,0)*CA(Rd(30),0,0),N,Color3.fromRGB(220,100,255),CY,.5)
		P(V(s*.06,s*.50,s*.50),CF(0,Y,0)*CA(0,Rd(60),0),N,Color3.fromRGB(180,60,255),CY,.5)
		P(V(s*.06,s*.50,s*.50),CF(0,Y,0),N,Color3.fromRGB(200,80,255),CY,.5)
		P(V(s*.12,s*.12,s*.12),CF(s*.50,Y+s*.25,0),N,Color3.fromRGB(255,100,255),BA)
		P(V(s*.10,s*.10,s*.10),CF(-s*.45,Y+s*.20,s*.15),N,Color3.fromRGB(220,80,255),BA)
		P(V(s*.08,s*.08,s*.08),CF(s*.20,Y-s*.40,s*.20),GL,Color3.fromRGB(200,100,255),BA)
	elseif idx==14 then
		P(V(s*.55,s*1.30,s*.30),CF(0,Y,0),SL,Color3.fromRGB(180,140,80))
		P(V(s*.70,s*.12,s*.40),CF(0,Y-s*.70,0),SL,Color3.fromRGB(160,120,60))
		P(V(s*.70,s*.08,s*.40),CF(0,Y-s*.62,0),SL,Color3.fromRGB(150,110,55))
		P(V(s*.10,s*.60,s*.02),CF(s*.28,Y,s*.16),N,Color3.fromRGB(255,200,50),nil,.3)
		P(V(s*.10,s*.60,s*.02),CF(-s*.10,Y,s*.16),N,Color3.fromRGB(255,200,50),nil,.3)
		P(V(s*.02,s*.80,s*.10),CF(s*.28,Y,s*.16),N,Color3.fromRGB(200,150,50),nil,.4)
		P(V(s*.02,s*.80,s*.10),CF(-s*.10,Y,s*.16),N,Color3.fromRGB(200,150,50),nil,.4)
		P(V(s*.55,s*.06,s*.30),CF(0,Y,0),SL,Color3.fromRGB(140,105,45))
		P(V(s*.55,s*.06,s*.30),CF(0,Y+s*.50,0),SL,Color3.fromRGB(140,105,45))
		P(V(s*.55,s*.06,s*.30),CF(0,Y-s*.50,0),SL,Color3.fromRGB(140,105,45))
	elseif idx==15 then
		P(V(s*.85,s*.80,s*.75),CF(0,Y,0),GR,Color3.fromRGB(255,120,50),BA)
		P(V(s*.50,s*.48,s*.46),CF(s*.22,Y+s*.20,s*.15),GR,Color3.fromRGB(240,100,40),BA)
		P(V(s*.36,s*.34,s*.32),CF(-s*.20,Y+s*.25,s*.18),GR,Color3.fromRGB(220,90,30),BA)
		P(V(s*.24,s*.22,s*.22),CF(s*.32,Y-s*.28,s*.20),GR,Color3.fromRGB(200,80,25),BA)
		P(V(s*.18,s*.18,s*.18),CF(s*.30,Y+s*.40,s*.20),SP,Color3.fromRGB(80,40,20),BA)
		P(V(s*.14,s*.14,s*.14),CF(-s*.25,Y+s*.38,s*.20),SP,Color3.fromRGB(60,30,15),BA)
		P(V(s*.80,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(25)),N,Color3.fromRGB(255,150,50))
		P(V(s*.60,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(-40)),N,Color3.fromRGB(255,100,30))
		P(V(s*.40,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(70)),N,Color3.fromRGB(255,200,50))
		P(V(s*.90,s*.90,s*.90),CF(0,Y,0),N,Color3.fromRGB(255,100,0),BA,.7)
	elseif idx==16 then
		P(V(s*.90,s*.88,s*.86),CF(0,Y,0),SL,Color3.fromRGB(40,25,20),BA)
		P(V(s*.54,s*.52,s*.50),CF(s*.18,Y+s*.18,s*.10),SL,Color3.fromRGB(50,30,25),BA)
		P(V(s*.38,s*.36,s*.34),CF(-s*.16,Y+s*.22,s*.14),SL,Color3.fromRGB(45,28,22),BA)
		P(V(s*.88,s*.05,s*.05),CF(0,Y,0)*CA(0,0,Rd(30)),N,Color3.fromRGB(255,80,0))
		P(V(s*.64,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(-50)),N,Color3.fromRGB(255,60,0))
		P(V(s*.44,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(80)),N,Color3.fromRGB(255,120,0))
		P(V(s*.30,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(10)),N,Color3.fromRGB(255,200,50))
		P(V(s*.92,s*.92,s*.92),CF(0,Y,0),N,Color3.fromRGB(255,50,0),BA,.75)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(255,100,0),BA,.88)
		P(V(s*.16,s*.04,s*.16),CF(0,Y+s*.47,0),SP,Color3.fromRGB(150,150,150),nil,.6)
	elseif idx==17 then
		P(V(s*1.20,s*.50,s*.42),CF(0,Y,0),GL,Color3.fromRGB(150,220,255))
		P(V(s*.90,s*.36,s*.30),CF(s*.20,Y+s*.04,s*.06),GL,Color3.fromRGB(160,230,255))
		P(V(s*.60,s*.24,s*.20),CF(-s*.15,Y+s*.08,s*.08),GL,Color3.fromRGB(170,235,255))
		P(V(s*.10,s*.36,s*.10),CF(s*.30,Y+s*.42,0)*CA(0,0,Rd(10)),GL,Color3.fromRGB(200,240,255))
		P(V(s*.08,s*.28,s*.08),CF(-s*.20,Y+s*.40,0)*CA(0,0,Rd(-8)),GL,Color3.fromRGB(210,245,255))
		P(V(s*.10,s*.32,s*.10),CF(0,Y+s*.41,s*.10)*CA(Rd(8),0,0),GL,Color3.fromRGB(195,235,255))
		P(V(s*.07,s*.24,s*.07),CF(s*.50,Y+s*.38,0)*CA(0,0,Rd(15)),GL,Color3.fromRGB(205,240,255))
		P(V(s*.12,s*.12,s*.12),CF(s*.20,Y+s*.10,0),N,Color3.fromRGB(255,255,255),BA,.5)
		P(V(s*.10,s*.10,s*.10),CF(-s*.15,Y-s*.05,s*.05),N,Color3.fromRGB(255,255,255),BA,.5)
		P(V(s*.08,s*.08,s*.08),CF(s*.40,Y-s*.08,s*.05),N,Color3.fromRGB(255,255,255),BA,.5)
		P(V(s*1.30,s*.56,s*.50),CF(0,Y,0),GL,Color3.fromRGB(200,240,255),nil,.7)
		P(V(s*1.40,s*.60,s*.55),CF(0,Y,0),N,Color3.fromRGB(150,220,255),BA,.88)
	elseif idx==18 then
		P(V(s*1.0,s*.35,s*.55),CF(0,Y,0),M,Color3.fromRGB(80,80,90))
		P(V(s*.55,s*.45,s*.45),CF(0,Y-s*.40,0),M,Color3.fromRGB(70,70,80))
		P(V(s*.80,s*.20,s*.55),CF(0,Y-s*.65,0),M,Color3.fromRGB(75,75,85))
		P(V(s*.35,s*.18,s*.18),CF(s*.68,Y+s*.06,0)*CA(0,0,Rd(-8)),M,Color3.fromRGB(80,80,90))
		P(V(s*.22,s*.25,s*.18),CF(s*.62,Y+s*.10,0),M,Color3.fromRGB(85,85,95))
		P(V(s*.26,s*.20,s*.55),CF(-s*.62,Y,0),M,Color3.fromRGB(72,72,82))
		P(V(s*.50,s*.05,s*.05),CF(0,Y+s*.24,s*.28)*CA(0,0,Rd(20)),N,Color3.fromRGB(255,255,50))
		P(V(s*.40,s*.05,s*.05),CF(0,Y+s*.24,s*.28)*CA(0,0,Rd(-15)),N,Color3.fromRGB(255,255,80))
		P(V(s*.30,s*.05,s*.05),CF(s*.20,Y+s*.24,s*.28)*CA(0,0,Rd(35)),N,Color3.fromRGB(255,200,50))
		P(V(s*1.10,s*.60,s*.65),CF(0,Y-s*.15,0),N,Color3.fromRGB(255,255,50),BA,.88)
		P(V(s*.08,s*.04,s*.08),CF(s*.22,Y+s*.18,s*.29),N,Color3.fromRGB(255,255,255))
	elseif idx==19 then
		P(V(s*.75,s*.75,s*.75),CF(0,Y,0),SP,Color3.fromRGB(5,0,10))
		P(V(s*.55,s*.04,s*.55),CF(0,Y+s*.38,0),SP,Color3.fromRGB(15,5,25))
		P(V(s*.55,s*.04,s*.55),CF(0,Y-s*.38,0),SP,Color3.fromRGB(15,5,25))
		P(V(s*.04,s*.55,s*.55),CF(s*.38,Y,0),SP,Color3.fromRGB(15,5,25))
		P(V(s*.04,s*.55,s*.55),CF(-s*.38,Y,0),SP,Color3.fromRGB(15,5,25))
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(80,0,150),CY,.5)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(60),0,0),N,Color3.fromRGB(60,0,120),CY,.5)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(120),0,0),N,Color3.fromRGB(70,0,130),CY,.5)
		P(V(s*.08,s*.08,s*.08),CF(s*.55,Y+s*.40,s*.20),N,Color3.fromRGB(100,0,200),BA,.3)
		P(V(s*.06,s*.06,s*.06),CF(-s*.50,Y+s*.35,s*.25),N,Color3.fromRGB(80,0,160),BA,.3)
		P(V(s*.07,s*.07,s*.07),CF(s*.45,Y-s*.38,s*.22),N,Color3.fromRGB(90,0,180),BA,.3)
	elseif idx==20 then
		P(V(s*.88,s*.88,s*.88),CF(0,Y,0),SP,Color3.fromRGB(10,0,20),BA)
		P(V(s*.66,s*.66,s*.66),CF(0,Y,0),N,Color3.fromRGB(60,0,100),BA,.6)
		P(V(s*.90,s*.05,s*.05),CF(0,Y,0)*CA(0,0,Rd(15)),N,Color3.fromRGB(150,0,255))
		P(V(s*.70,s*.05,s*.05),CF(0,Y,0)*CA(0,0,Rd(-35)),N,Color3.fromRGB(120,0,200))
		P(V(s*.50,s*.05,s*.05),CF(0,Y,0)*CA(0,0,Rd(65)),N,Color3.fromRGB(180,0,255))
		P(V(s*.30,s*.04,s*.04),CF(0,Y,0)*CA(0,Rd(30),Rd(45)),N,Color3.fromRGB(100,0,180))
		P(V(s*.30,s*.30,s*.04),CF(s*.50,Y,0),N,Color3.fromRGB(80,0,150),nil,.6)
		P(V(s*.24,s*.24,s*.04),CF(-s*.46,Y+s*.22,0)*CA(0,0,Rd(30)),N,Color3.fromRGB(60,0,120),nil,.6)
		P(V(s*.04,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(100,0,200),CY,.6)
		P(V(s*.04,s*1.20,s*1.20),CF(0,Y,0)*CA(Rd(50),0,0),N,Color3.fromRGB(80,0,160),CY,.6)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(50,0,100),BA,.85)
	elseif idx==21 then
		P(V(s*.82,s*.82,s*.82),CF(0,Y,0),MR,Color3.fromRGB(200,180,255),BA)
		P(V(s*.60,s*.60,s*.60),CF(0,Y,0),N,Color3.fromRGB(220,200,255),BA,.5)
		for _,dp in pairs({{s*.44,s*.10,0},{-s*.38,s*.30,0},{0,s*.44,s*.15},{s*.20,-s*.38,s*.20},{-s*.25,s*.15,s*.40}}) do
			P(V(s*.07,s*.07,s*.07),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,255,200),BA)
		end
		P(V(s*.60,s*.02,s*.02),CF(0,Y+s*.10,0)*CA(0,0,Rd(30)),N,Color3.fromRGB(200,180,255),nil,.5)
		P(V(s*.50,s*.02,s*.02),CF(0,Y,s*.20)*CA(Rd(40),0,0),N,Color3.fromRGB(200,180,255),nil,.5)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,180,255),CY,.4)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(45),0,0),N,Color3.fromRGB(180,160,255),CY,.4)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(90),0,0),N,Color3.fromRGB(220,200,255),CY,.4)
		P(V(s*1.10,s*1.10,s*1.10),CF(0,Y,0),N,Color3.fromRGB(200,180,255),BA,.88)
	elseif idx==22 then
		P(V(s*1.40,s*.13,s*.13),CF(0,Y,0),N,Color3.fromRGB(255,100,200))
		P(V(s*.24,s*.80,s*.80),CF(s*.65,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,80,180),CY,.2)
		P(V(s*.20,s*.60,s*.60),CF(s*.62,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,120,220),CY)
		P(V(s*.24,s*.80,s*.80),CF(-s*.65,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,80,180),CY,.2)
		P(V(s*.20,s*.60,s*.60),CF(-s*.62,Y,0)*CA(0,0,Rd(90)),SP,Color3.fromRGB(255,120,220),CY)
		for _,dp in pairs({{s*.65,s*.25,s*.15},{s*.65,-s*.20,s*.18},{s*.65,s*.08,-s*.25},{-s*.65,s*.22,s*.14},{-s*.65,-s*.18,s*.20}}) do
			P(V(s*.06,s*.06,s*.06),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,255,220),BA)
		end
		P(V(s*.12,s*.20,s*.20),CF(s*.76,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,255),CY)
		P(V(s*.12,s*.20,s*.20),CF(-s*.76,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,255),CY)
		P(V(s*1.50,s*.90,s*.90),CF(0,Y,0),N,Color3.fromRGB(255,80,200),BA,.88)
	elseif idx==23 then
		P(V(s*.75,s*.75,s*.75),CF(0,Y,0),N,Color3.fromRGB(255,255,200),BA)
		P(V(s*.55,s*.55,s*.55),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA,.4)
		for i=1,8 do
			local rlen=(i%2==0) and s*.55 or s*.38
			P(V(rlen,s*.06,s*.06),CF(0,Y,0)*CA(0,0,Rd(i*45)),N,Color3.fromRGB(255,220,100))
		end
		P(V(s*.05,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,50),CY,.3)
		P(V(s*.05,s*1.0,s*1.0),CF(0,Y,0)*CA(Rd(60),0,0),N,Color3.fromRGB(255,180,30),CY,.3)
		P(V(s*.05,s*.80,s*.80),CF(0,Y,0)*CA(Rd(120),0,0),N,Color3.fromRGB(255,160,20),CY,.4)
		P(V(s*.06,s*.06,s*.60),CF(0,Y,s*.65),N,Color3.fromRGB(255,100,50),nil,.3)
		P(V(s*.06,s*.06,s*.60),CF(0,Y,-s*.65),N,Color3.fromRGB(255,100,50),nil,.3)
		P(V(s*1.10,s*1.10,s*1.10),CF(0,Y,0),N,Color3.fromRGB(255,200,50),BA,.82)
	elseif idx==24 then
		P(V(s*.50,s*.50,s*.50),CF(0,Y,0),SP,Color3.fromRGB(0,0,0),BA)
		P(V(s*.08,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,50),CY,.1)
		P(V(s*.06,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,100),CY,.2)
		P(V(s*.05,s*.85,s*.85),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,100,50),CY,.3)
		P(V(s*.04,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(15),0,0),N,Color3.fromRGB(150,100,200),CY,.6)
		P(V(s*.04,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(35),0,0),N,Color3.fromRGB(100,50,150),CY,.7)
		P(V(s*.03,s*.56,s*.56),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,255),CY,.2)
		P(V(s*.05,s*.05,s*.80),CF(0,Y,s*.80),N,Color3.fromRGB(100,150,255),nil,.3)
		P(V(s*.05,s*.05,s*.80),CF(0,Y,-s*.80),N,Color3.fromRGB(100,150,255),nil,.3)
		P(V(s*.55,s*.55,s*.55),CF(0,Y,0),N,Color3.fromRGB(50,0,100),BA,.7)
	elseif idx==25 then
		P(V(s*.72,s*.72,s*.72),CF(0,Y,0),N,Color3.fromRGB(0,255,200))
		P(V(s*.70,s*.70,s*.70),CF(s*.12,Y+s*.08,s*.05),N,Color3.fromRGB(0,220,180),nil,.6)
		P(V(s*.70,s*.70,s*.70),CF(-s*.10,Y-s*.08,s*.06),N,Color3.fromRGB(0,240,190),nil,.7)
		P(V(s*.70,s*.70,s*.70),CF(s*.06,Y+s*.12,-s*.05),N,Color3.fromRGB(0,210,170),nil,.75)
		for _,dp in pairs({{s*.46,s*.30,0},{-s*.44,s*.25,s*.10},{0,-s*.44,s*.30},{s*.30,-s*.20,s*.40}}) do
			P(V(s*.08,s*.08,s*.08),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(100,255,220),BA)
		end
		P(V(s*.04,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,255,200),CY,.4)
		P(V(s*.04,s*.80,s*.80),CF(0,Y,0)*CA(Rd(45),0,0),N,Color3.fromRGB(50,255,180),CY,.5)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(0,255,200),BA,.88)
	elseif idx==26 then
		P(V(s*.78,s*.78,s*.78),CF(0,Y,0),N,Color3.fromRGB(255,0,100),BA)
		P(V(s*.58,s*.58,s*.58),CF(0,Y,0),N,Color3.fromRGB(255,100,150),BA,.4)
		P(V(s*.06,s*1.10,s*1.10),CF(0,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(150,150,200),CY,.1)
		P(V(s*.06,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(60),0,0),M,Color3.fromRGB(150,150,200),CY,.1)
		P(V(s*.06,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(120),0,0),M,Color3.fromRGB(150,150,200),CY,.1)
		P(V(s*.06,s*.06,s*1.20),CF(0,Y,0),M,Color3.fromRGB(180,180,220))
		P(V(s*1.20,s*.06,s*.06),CF(0,Y,0),M,Color3.fromRGB(180,180,220))
		P(V(s*.06,s*1.20,s*.06),CF(0,Y,0),M,Color3.fromRGB(180,180,220))
		P(V(s*1.10,s*1.10,s*1.10),CF(0,Y,0),N,Color3.fromRGB(255,50,100),BA,.80)
		P(V(s*1.30,s*1.30,s*1.30),CF(0,Y,0),N,Color3.fromRGB(255,0,80),BA,.90)
		for _,a in pairs({0,120,240}) do
			P(V(s*.03,s*.03,s*.50),CF(0,Y,0)*CA(0,Rd(a),0)*CF(0,s*.45,s*.60),N,Color3.fromRGB(255,100,150),nil,.4)
		end
	elseif idx==27 then
		P(V(s*1.30,s*.14,s*.14),CF(0,Y,0),N,Color3.fromRGB(255,150,0))
		for _,xp in pairs({s*.50,s*.20,-s*.20,-s*.50}) do
			P(V(s*.10,s*.22,s*.22),CF(xp,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(100,100,120),CY)
			P(V(s*.08,s*.26,s*.26),CF(xp,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,50),CY,.5)
		end
		P(V(s*.72,s*.72,s*.72),CF(s*.72,Y,0),N,Color3.fromRGB(255,100,0),BA)
		P(V(s*.50,s*.50,s*.50),CF(s*.72,Y,0),N,Color3.fromRGB(255,200,100),BA,.4)
		P(V(s*.72,s*.72,s*.72),CF(-s*.72,Y,0),N,Color3.fromRGB(255,100,0),BA)
		P(V(s*.50,s*.50,s*.50),CF(-s*.72,Y,0),N,Color3.fromRGB(255,200,100),BA,.4)
		P(V(s*.03,s*.03,s*.30),CF(s*.44,Y,0),N,Color3.fromRGB(255,220,50))
		P(V(s*.03,s*.03,s*.30),CF(-s*.44,Y,0),N,Color3.fromRGB(255,220,50))
		P(V(s*1.60,s*.80,s*.80),CF(0,Y,0),N,Color3.fromRGB(255,100,0),BA,.88)
	elseif idx==28 then
		P(V(s*.80,s*.80,s*.80),CF(0,Y,0),N,Color3.fromRGB(255,220,50),BA)
		P(V(s*.58,s*.58,s*.58),CF(0,Y,0),N,Color3.fromRGB(255,255,150),BA,.3)
		for i=1,12 do
			local fl=(i%3==0) and s*.60 or (i%3==1) and s*.42 or s*.30
			P(V(fl,s*.07,s*.07),CF(0,Y,0)*CA(0,0,Rd(i*30))*CF(s*.44,0,0),N,Color3.fromRGB(255,180,20))
		end
		P(V(s*1.0,s*.05,s*1.0),CF(0,Y-s*.45,0),N,Color3.fromRGB(255,100,0),nil,.3)
		P(V(s*.05,s*1.10,s*1.10),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,0),CY,.25)
		P(V(s*.05,s*1.30,s*1.30),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,0),CY,.4)
		P(V(s*.04,s*1.50,s*1.50),CF(0,Y,0)*CA(Rd(40),0,0),N,Color3.fromRGB(200,100,0),CY,.5)
		P(V(s*1.20,s*1.20,s*1.20),CF(0,Y,0),N,Color3.fromRGB(255,200,0),BA,.84)
	elseif idx==29 then
		P(V(s*.45,s*.45,s*.45),CF(0,Y,0),N,Color3.fromRGB(80,50,180),BA)
		P(V(s*.30,s*.30,s*.30),CF(0,Y,0),N,Color3.fromRGB(150,100,255),BA,.4)
		for arm=0,3 do
			local ba=Rd(arm*90)
			for seg=1,3 do
				local dist=s*(0.30+seg*0.18); local ang=ba+Rd(seg*25)
				local lx=math.sin(ang)*dist; local lz=math.cos(ang)*dist
				local asz=s*(0.18-seg*0.04)
				P(V(asz,asz*.4,asz),CF(lx,Y,lz),N,Color3.fromRGB(100+arm*20,50+arm*15,200-arm*10),BA,.2)
			end
		end
		for _,dp in pairs({{s*.50,s*.20,0},{-s*.55,0,s*.25},{0,-s*.15,s*.55},{s*.25,s*.40,s*.35}}) do
			P(V(s*.08,s*.08,s*.08),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,255,220),BA)
		end
		P(V(s*1.40,s*.12,s*1.40),CF(0,Y,0),N,Color3.fromRGB(80,30,150),nil,.7)
		P(V(s*1.40,s*1.40,s*1.40),CF(0,Y,0),N,Color3.fromRGB(60,20,120),BA,.90)
	elseif idx==30 then
		P(V(s*.84,s*.84,s*.84),CF(0,Y,0),MR,Color3.fromRGB(50,100,200),BA)
		P(V(s*.62,s*.62,s*.62),CF(0,Y,0),N,Color3.fromRGB(100,180,255),BA,.5)
		P(V(s*.05,s*1.10,s*1.10),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(50,150,255),CY,.3)
		P(V(s*.05,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(60),0,0),N,Color3.fromRGB(50,120,200),CY,.4)
		P(V(s*.05,s*1.10,s*1.10),CF(0,Y,0)*CA(Rd(120),0,0),N,Color3.fromRGB(50,100,180),CY,.4)
		for _,pr in pairs({{0,45},{45,90},{90,135},{135,180},{0,90},{45,135}}) do
			local a1,a2=Rd(pr[1]),Rd(pr[2])
			local x1,z1=math.sin(a1)*s*.55,math.cos(a1)*s*.55
			local x2,z2=math.sin(a2)*s*.55,math.cos(a2)*s*.55
			local dist=math.sqrt((x2-x1)^2+(z2-z1)^2)
			local fa=math.atan2(z2-z1,x2-x1)
			P(V(dist,s*.02,s*.02),CF((x1+x2)/2,Y,(z1+z2)/2)*CA(0,fa,0),N,Color3.fromRGB(80,160,255),nil,.4)
		end
		P(V(s*1.20,s*1.20,s*1.20),CF(0,Y,0),N,Color3.fromRGB(50,100,200),BA,.88)
	elseif idx==31 then
		P(V(s*.70,s*.70,s*.70),CF(0,Y,0),N,Color3.fromRGB(0,255,100))
		P(V(s*.44,s*.44,s*.44),CF(0,Y,0)*CA(Rd(22),Rd(22),Rd(22)),N,Color3.fromRGB(50,255,150),nil,.3)
		local hs=s*.22; local eCol=Color3.fromRGB(100,255,180)
		for _,e in pairs({
			{V(hs*2,s*.03,s*.03),CF(0,Y,hs)},{V(hs*2,s*.03,s*.03),CF(0,Y,-hs)},
			{V(hs*2,s*.03,s*.03),CF(0,Y+hs,0)},{V(hs*2,s*.03,s*.03),CF(0,Y-hs,0)},
			{V(s*.03,hs*2,s*.03),CF(hs,Y,0)},{V(s*.03,hs*2,s*.03),CF(-hs,Y,0)},
			{V(s*.03,s*.03,hs*2),CF(0,Y+hs,0)},
		}) do P(e[1],e[2],N,eCol) end
		P(V(s*.50,s*.02,s*.50),CF(0,Y+s*.36,0),N,Color3.fromRGB(0,200,80),nil,.6)
		P(V(s*.50,s*.02,s*.50),CF(0,Y-s*.36,0),N,Color3.fromRGB(0,200,80),nil,.6)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(0,255,100),BA,.90)
	elseif idx==32 then
		P(V(s*.80,s*.90,s*.70),CF(0,Y,0),SL,Color3.fromRGB(200,230,200))
		P(V(s*.76,s*.86,s*.66),CF(0,Y,0),SL,Color3.fromRGB(190,220,190),nil,.5)
		for i=1,12 do
			local a=Rd(i*30); local hx=math.sin(a)*s*.42; local hz=math.cos(a)*s*.42
			P(V(s*.05,s*.05,s*.12),CF(hx,Y,hz)*CA(0,a,0),N,Color3.fromRGB(200,255,200))
		end
		P(V(s*.35,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(30)),N,Color3.fromRGB(180,255,180))
		P(V(s*.50,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(-60)),N,Color3.fromRGB(220,255,220))
		P(V(s*.12,s*.04,s*.80),CF(0,Y,0)*CA(Rd(10),0,0),N,Color3.fromRGB(150,255,150),nil,.5)
		P(V(s*.80,s*.04,s*.12),CF(0,Y,0)*CA(0,Rd(10),0),N,Color3.fromRGB(150,255,150),nil,.5)
		P(V(s*.70,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(40)),N,Color3.fromRGB(200,255,200),nil,.4)
		P(V(s*.50,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(-70)),N,Color3.fromRGB(180,240,180),nil,.4)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(200,255,200),BA,.88)
	elseif idx==33 then
		P(V(s*1.1,s*.38,s*.60),CF(0,Y,0),M,Color3.fromRGB(255,100,255))
		P(V(s*.60,s*.50,s*.50),CF(0,Y-s*.44,0),M,Color3.fromRGB(230,80,230))
		P(V(s*.90,s*.22,s*.60),CF(0,Y-s*.72,0),M,Color3.fromRGB(220,70,220))
		P(V(s*.40,s*.20,s*.20),CF(s*.76,Y+s*.06,0)*CA(0,0,Rd(-8)),M,Color3.fromRGB(240,90,240))
		for _,dp in pairs({{s*.30,s*.46,s*.20},{-s*.25,s*.48,s*.18},{s*.15,s*.50,s*.30},{-s*.10,s*.44,s*.35}}) do
			P(V(s*.10,s*.10,s*.10),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,255,100),BA)
		end
		P(V(s*.05,s*.90,s*.90),CF(0,Y+s*.19,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,255),CY,.2)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y+s*.19,0)*CA(Rd(30),0,0),N,Color3.fromRGB(200,100,200),CY,.3)
		P(V(s*.04,s*1.30,s*1.30),CF(0,Y+s*.19,0)*CA(Rd(60),0,0),N,Color3.fromRGB(180,80,180),CY,.4)
		P(V(s*1.15,s*.04,s*.64),CF(0,Y+s*.20,0),N,Color3.fromRGB(255,100,255),nil,.6)
		P(V(s*1.20,s*.80,s*.70),CF(0,Y-s*.20,0),N,Color3.fromRGB(200,50,200),BA,.88)
	elseif idx==34 then
		P(V(s*.80,s*1.10,s*.55),CF(0,Y,0),N,Color3.fromRGB(255,255,255))
		P(V(s*.60,s*.85,s*.40),CF(s*.08,Y+s*.06,s*.06),GL,Color3.fromRGB(240,240,255),nil,.3)
		P(V(s*.44,s*.60,s*.28),CF(-s*.06,Y-s*.08,s*.08),GL,Color3.fromRGB(255,255,255),nil,.5)
		P(V(s*.02,s*1.10,s*.02),CF(s*.30,Y,s*.20),N,Color3.fromRGB(100,200,255),nil,.3)
		P(V(s*.80,s*.02,s*.02),CF(0,Y+s*.30,s*.25),N,Color3.fromRGB(100,255,200),nil,.3)
		P(V(s*.02,s*.80,s*.02),CF(-s*.28,Y,s*.22),N,Color3.fromRGB(200,100,255),nil,.3)
		P(V(s*.70,s*.02,s*.02),CF(0,Y-s*.30,s*.25),N,Color3.fromRGB(255,200,100),nil,.3)
		P(V(s*.02,s*.02,s*.50),CF(s*.42,Y+s*.20,s*.30)*CA(Rd(20),0,0),N,Color3.fromRGB(255,255,255),nil,.5)
		P(V(s*.02,s*.02,s*.40),CF(-s*.38,Y-s*.15,s*.28)*CA(-Rd(15),0,0),N,Color3.fromRGB(200,200,255),nil,.5)
		P(V(s*.02,s*.02,s*.35),CF(0,Y+s*.40,s*.25)*CA(Rd(30),0,0),N,Color3.fromRGB(255,255,200),nil,.5)
		P(V(s*1.20,s*1.40,s*1.0),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA,.85)
		P(V(s*.90,s*1.10,s*.75),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA,.60)
	elseif idx==35 then
		P(V(s*1.30,s*.18,s*.18),CF(0,Y,0),GL,Color3.fromRGB(200,240,255),nil,.35)
		P(V(s*.22,s*.78,s*.78),CF(s*.62,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(210,245,255),CY,.35)
		P(V(s*.22,s*.78,s*.78),CF(-s*.62,Y,0)*CA(0,0,Rd(90)),GL,Color3.fromRGB(210,245,255),CY,.35)
		P(V(s*.14,s*.56,s*.56),CF(s*.58,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,240,255),CY,.5)
		P(V(s*.14,s*.56,s*.56),CF(-s*.58,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,240,255),CY,.5)
		for _,dp in pairs({{s*.50,s*.35,s*.20},{-s*.48,s*.30,s*.18},{s*.20,-s*.42,s*.28},{-s*.22,s*.38,-s*.22},{0,s*.46,s*.30}}) do
			P(V(s*.14,s*.06,s*.14),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(200,240,255),nil,.6)
		end
		P(V(s*.04,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,240,255),CY,.6)
		P(V(s*.04,s*.80,s*.80),CF(0,Y,0)*CA(Rd(40),0,0),N,Color3.fromRGB(200,240,255),CY,.6)
		P(V(s*1.40,s*.90,s*.90),CF(0,Y,0),N,Color3.fromRGB(200,240,255),BA,.88)
	elseif idx==36 then
		P(V(s*1.70,s*.15,s*.15),CF(0,Y,0),N,Color3.fromRGB(255,230,100))
		P(V(s*.22,s*.85,s*.85),CF(s*.72,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,215,0),CY)
		P(V(s*.18,s*.68,s*.68),CF(s*.64,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,240,150),CY)
		P(V(s*.22,s*.85,s*.85),CF(-s*.72,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,215,0),CY)
		P(V(s*.18,s*.68,s*.68),CF(-s*.64,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,240,150),CY)
		for _,xp in pairs({s*.40,s*.15,-s*.15,-s*.40}) do
			P(V(s*.06,s*.20,s*.20),CF(xp,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,200),CY,.3)
		end
		for _,a in pairs({0,60,120,180,240,300}) do
			local hx=math.sin(Rd(a))*s*.50; local hz=math.cos(Rd(a))*s*.50
			P(V(s*.03,s*.30,s*.03),CF(hx,Y+s*.30,hz)*CA(0,0,Rd(a/60)),N,Color3.fromRGB(255,255,200),nil,.4)
		end
		P(V(s*.12,s*.18,s*.18),CF(s*.88,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,220,80),CY)
		P(V(s*.12,s*.18,s*.18),CF(-s*.88,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,220,80),CY)
		P(V(s*1.80,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(255,240,100),BA,.88)
	elseif idx==37 then
		P(V(s*.88,s*.84,s*.82),CF(0,Y,0),GR,Color3.fromRGB(240,200,255),BA)
		P(V(s*.64,s*.60,s*.58),CF(s*.12,Y+s*.14,s*.10),GR,Color3.fromRGB(230,190,245),BA)
		P(V(s*.42,s*.38,s*.36),CF(-s*.10,Y+s*.20,s*.14),GR,Color3.fromRGB(235,195,248),BA)
		P(V(s*.70,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(45)),N,Color3.fromRGB(255,180,255),nil,.3)
		P(V(s*.50,s*.03,s*.03),CF(0,Y,0)*CA(0,0,Rd(-55)),N,Color3.fromRGB(255,180,255),nil,.3)
		P(V(s*.35,s*.03,s*.03),CF(0,Y,0)*CA(Rd(40),0,0),N,Color3.fromRGB(255,180,255),nil,.3)
		P(V(s*.28,s*.03,s*.03),CF(0,Y,0)*CA(Rd(-60),0,0),N,Color3.fromRGB(255,180,255),nil,.3)
		P(V(s*.08,s*.30,s*.08),CF(0,Y+s*.48,s*.10)*CA(0,0,Rd(5)),SP,Color3.fromRGB(200,200,200),nil,.7)
		P(V(s*.06,s*.22,s*.06),CF(s*.20,Y+s*.50,s*.12)*CA(0,0,Rd(-8)),SP,Color3.fromRGB(200,200,200),nil,.7)
		P(V(s*.07,s*.28,s*.07),CF(-s*.15,Y+s*.46,s*.08)*CA(0,0,Rd(12)),SP,Color3.fromRGB(200,200,200),nil,.7)
		P(V(s*1.0,s*.98,s*.96),CF(0,Y,0),N,Color3.fromRGB(240,200,255),BA,.86)
	elseif idx==38 then
		P(V(s*1.80,s*.16,s*.16),CF(0,Y,0),M,Color3.fromRGB(255,245,200))
		for _,xp in pairs({s*.70,s*.38,s*.10,-s*.10,-s*.38,-s*.70}) do
			P(V(s*.08,s*.22,s*.22),CF(xp,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,180),CY,.2)
		end
		for side=-1,1,2 do
			for feather=-1,1 do
				P(V(s*.08,s*.36,s*.12),CF(side*s*.95,Y+feather*s*.15,s*.20)*CA(0,0,Rd(feather*Rd(25)+Rd(side*20))),M,Color3.fromRGB(255,250,230))
			end
		end
		P(V(s*1.82,s*.08,s*.18),CF(0,Y+s*.12,0),N,Color3.fromRGB(255,240,150),nil,.5)
		P(V(s*.12,s*.20,s*.20),CF(s*.96,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,245,200),CY)
		P(V(s*.12,s*.20,s*.20),CF(-s*.96,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,245,200),CY)
		P(V(s*1.90,s*.60,s*.60),CF(0,Y,0),N,Color3.fromRGB(255,240,150),BA,.88)
	elseif idx==39 then
		P(V(s*.30,s*.90,s*.90),CF(s*.54,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,255,220),CY)
		P(V(s*.30,s*.90,s*.90),CF(-s*.54,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(255,255,220),CY)
		P(V(s*.24,s*.72,s*.72),CF(s*.52,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,240),CY,.3)
		P(V(s*.24,s*.72,s*.72),CF(-s*.52,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,240),CY,.3)
		P(V(s*.80,s*.14,s*.14),CF(0,Y,0),M,Color3.fromRGB(255,250,220))
		for side=-1,1,2 do
			local xb=side*s*.54
			for tier=-1,1 do
				for feath=-1,1 do
					P(V(s*.04,s*.28,s*.08),CF(xb,Y+tier*s*.28,feath*s*.20)*CA(0,0,Rd(feath*10)),M,Color3.fromRGB(255,255,240))
				end
			end
		end
		P(V(s*.06,s*1.30,s*1.30),CF(0,Y+s*.60,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,180),CY,.1)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y+s*.60,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,255),CY,.3)
		P(V(s*1.10,s*1.0,s*1.10),CF(0,Y,0),N,Color3.fromRGB(255,255,200),BA,.88)
	elseif idx==40 then
		P(V(s*.55,s*.90,s*.35),CF(0,Y,0),N,Color3.fromRGB(255,200,150))
		P(V(s*.44,s*.72,s*.28),CF(0,Y,0),N,Color3.fromRGB(255,220,180),nil,.3)
		for pair=0,2 do
			local pa=pair*Rd(40)-Rd(40)
			for side=-1,1,2 do
				local wL=s*(0.55-pair*0.08); local wW=s*(0.20-pair*0.02)
				local wx=side*s*(0.30+pair*0.05)
				P(V(wL,s*.04,wW),CF(wx,Y+s*.20,0)*CA(0,0,pa+Rd(side*15)),M,Color3.fromRGB(255,210,170))
				P(V(wL*.80,s*.03,wW*.70),CF(wx,Y+s*.20,0)*CA(0,0,pa+Rd(side*25)),N,Color3.fromRGB(255,230,200),nil,.4)
			end
		end
		for _,a in pairs({0,72,144,216,288}) do
			local fx=math.sin(Rd(a))*s*.22; local fz=math.cos(Rd(a))*s*.22
			P(V(s*.06,s*.18,s*.06),CF(fx,Y+s*.54,fz),N,Color3.fromRGB(255,150,50))
		end
		P(V(s*.04,s*.22,s*.22),CF(s*.28,Y+s*.10,s*.18)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,100),CY,.2)
		P(V(s*.04,s*.22,s*.22),CF(-s*.28,Y+s*.10,s*.18)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,100),CY,.2)
		P(V(s*.60,s*1.0,s*.50),CF(0,Y,0),N,Color3.fromRGB(255,180,100),BA,.86)
	elseif idx==41 then
		P(V(s*.90,s*.95,s*.85),CF(0,Y,0),MR,Color3.fromRGB(255,170,0),BA)
		P(V(s*.66,s*.70,s*.62),CF(0,Y,0),N,Color3.fromRGB(255,200,50),BA,.5)
		P(V(s*.80,s*.05,s*.05),CF(0,Y,0),N,Color3.fromRGB(255,255,100))
		P(V(s*.05,s*.80,s*.05),CF(0,Y,0),N,Color3.fromRGB(255,255,100))
		P(V(s*.05,s*.05,s*.80),CF(0,Y,0),N,Color3.fromRGB(255,255,100))
		P(V(s*.60,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(45)),N,Color3.fromRGB(255,220,80),nil,.3)
		P(V(s*.60,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(-45)),N,Color3.fromRGB(255,220,80),nil,.3)
		P(V(s*.88,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(20)),N,Color3.fromRGB(255,255,50))
		P(V(s*.70,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(-30)),N,Color3.fromRGB(255,200,50))
		P(V(s*.06,s*1.40,s*1.40),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,50),CY,.15)
		P(V(s*.04,s*1.20,s*1.20),CF(0,Y,0)*CA(Rd(50),0,0),N,Color3.fromRGB(255,150,30),CY,.25)
		P(V(s*1.10,s*1.10,s*1.10),CF(0,Y,0),N,Color3.fromRGB(255,180,0),BA,.86)
	elseif idx==42 then
		P(V(s*.75,s*.75,s*.75),CF(0,Y,0),N,Color3.fromRGB(200,255,255))
		P(V(s*.55,s*.55,s*.55),CF(0,Y,0),N,Color3.fromRGB(255,255,255),nil,.3)
		P(V(s*.60,s*.04,s*.60),CF(0,Y+s*.40,0),N,Color3.fromRGB(220,255,255),nil,.2)
		P(V(s*.60,s*.04,s*.60),CF(0,Y-s*.40,0),N,Color3.fromRGB(220,255,255),nil,.2)
		P(V(s*.04,s*.60,s*.60),CF(s*.40,Y,0),N,Color3.fromRGB(220,255,255),nil,.2)
		P(V(s*.04,s*.60,s*.60),CF(-s*.40,Y,0),N,Color3.fromRGB(220,255,255),nil,.2)
		for _,e in pairs({
			{V(s*.78,s*.04,s*.04),CF(0,Y+s*.40,s*.40)},{V(s*.78,s*.04,s*.04),CF(0,Y-s*.40,s*.40)},
			{V(s*.04,s*.78,s*.04),CF(s*.40,Y,s*.40)},{V(s*.04,s*.78,s*.04),CF(-s*.40,Y,s*.40)},
			{V(s*.04,s*.04,s*.78),CF(s*.40,Y+s*.40,0)},{V(s*.04,s*.04,s*.78),CF(-s*.40,Y+s*.40,0)},
		}) do P(e[1],e[2],N,Color3.fromRGB(200,255,255)) end
		P(V(s*.05,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,255,255),CY,.3)
		P(V(s*.05,s*1.20,s*1.20),CF(0,Y,0)*CA(Rd(55),0,0),N,Color3.fromRGB(180,240,255),CY,.4)
		P(V(s*1.20,s*1.20,s*1.20),CF(0,Y,0),N,Color3.fromRGB(200,255,255),BA,.88)
	elseif idx==43 then
		P(V(s*1.90,s*.16,s*.16),CF(0,Y,0),N,Color3.fromRGB(150,0,255))
		P(V(s*.28,s*.88,s*.88),CF(s*.78,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(120,0,200),CY)
		P(V(s*.22,s*.68,s*.68),CF(s*.74,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(160,0,255),CY)
		P(V(s*.28,s*.88,s*.88),CF(-s*.78,Y,0)*CA(0,0,Rd(90)),M,Color3.fromRGB(120,0,200),CY)
		P(V(s*.22,s*.68,s*.68),CF(-s*.74,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(160,0,255),CY)
		P(V(s*.30,s*.70,s*.10),CF(s*.78,Y,0),N,Color3.fromRGB(180,0,255),nil,.4)
		P(V(s*.30,s*.70,s*.10),CF(-s*.78,Y,0),N,Color3.fromRGB(180,0,255),nil,.4)
		P(V(s*.14,s*.20,s*.20),CF(s*.96,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,0,255),CY)
		P(V(s*.14,s*.20,s*.20),CF(-s*.96,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,0,255),CY)
		for _,xp in pairs({s*.44,s*.18,-s*.18,-s*.44}) do
			P(V(s*.07,s*.20,s*.20),CF(xp,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,0,255),CY,.3)
		end
		P(V(s*2.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(150,0,255),BA,.86)
	elseif idx==44 then
		P(V(s*.85,s*.85,s*.85),CF(0,Y,0),N,Color3.fromRGB(255,50,50),BA)
		P(V(s*.60,s*.60,s*.60),CF(0,Y,0),N,Color3.fromRGB(255,150,100),BA,.35)
		P(V(s*.40,s*.40,s*.40),CF(0,Y,0),N,Color3.fromRGB(255,255,200),BA,.2)
		for i=0,11 do
			local a1,a2=Rd(i*30),Rd(i*15)
			local bl=(i%3==0) and s*.65 or s*.44
			P(V(bl,s*.07,s*.07),CF(0,Y,0)*CA(a1,a2,0),N,Color3.fromRGB(255,100,50))
		end
		P(V(s*.05,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,80,50),CY,.2)
		P(V(s*.05,s*1.20,s*1.20),CF(0,Y,0)*CA(Rd(45),0,0),N,Color3.fromRGB(255,60,30),CY,.3)
		P(V(s*.04,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(90),0,0),N,Color3.fromRGB(200,40,20),CY,.4)
		for _,dp in pairs({{s*.55,s*.30,s*.20},{-s*.50,s*.28,s*.22},{s*.25,-s*.50,s*.30},{-s*.20,s*.48,-s*.30}}) do
			P(V(s*.12,s*.12,s*.12),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,120,80),BA,.4)
		end
		P(V(s*1.40,s*1.40,s*1.40),CF(0,Y,0),N,Color3.fromRGB(255,50,50),BA,.88)
	elseif idx==45 then
		P(V(s*.16,s*.60,s*.60),CF(s*.36,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,200,255),CY)
		P(V(s*.16,s*.60,s*.60),CF(-s*.36,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,200,255),CY)
		P(V(s*.52,s*.14,s*.14),CF(0,Y+s*.30,0),N,Color3.fromRGB(0,200,255))
		P(V(s*.52,s*.14,s*.14),CF(0,Y-s*.30,0),N,Color3.fromRGB(0,200,255))
		P(V(s*.12,s*.50,s*.50),CF(s*.36,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(100,220,255),CY,.3)
		P(V(s*.12,s*.50,s*.50),CF(-s*.36,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(100,220,255),CY,.3)
		P(V(s*.14,s*.56,s*.56),CF(s*.36,Y+s*.06,s*.05)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,180,230),CY,.5)
		P(V(s*.14,s*.56,s*.56),CF(-s*.36,Y+s*.06,s*.05)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,180,230),CY,.5)
		P(V(s*.20,s*.08,s*.08),CF(0,Y,0)*CA(0,0,Rd(45)),N,Color3.fromRGB(100,255,255))
		P(V(s*.20,s*.08,s*.08),CF(0,Y,0)*CA(0,0,Rd(-45)),N,Color3.fromRGB(100,255,255))
		P(V(s*.04,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(0,200,255),CY,.4)
		P(V(s*.04,s*1.0,s*1.0),CF(0,Y,0)*CA(Rd(60),0,0),N,Color3.fromRGB(0,180,240),CY,.5)
		P(V(s*1.20,s*.70,s*.70),CF(0,Y,0),N,Color3.fromRGB(0,200,255),BA,.88)
	elseif idx==46 then
		P(V(s*.88,s*.92,s*.84),CF(0,Y,0),GR,Color3.fromRGB(100,255,100),BA)
		P(V(s*.64,s*.68,s*.60),CF(0,Y,0),N,Color3.fromRGB(150,255,150),BA,.5)
		for i,a in ipairs({10,35,60,85,110,140,165,200,235,270,305,340}) do
			P(V(s*(0.40+(i%3)*0.12),s*.02,s*.02),CF(0,Y,0)*CA(0,0,Rd(a)),N,Color3.fromRGB(80,230,80),nil,.3)
		end
		P(V(s*.05,s*1.0,s*1.0),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(100,255,100),CY,.2)
		P(V(s*.04,s*1.20,s*1.20),CF(0,Y,0)*CA(Rd(40),0,0),N,Color3.fromRGB(80,230,80),CY,.3)
		P(V(s*.04,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(80),0,0),N,Color3.fromRGB(60,200,60),CY,.4)
		P(V(s*.18,s*.06,s*.18),CF(0,Y+s*.46,s*.10),GR,Color3.fromRGB(60,180,60),nil,.2)
		P(V(s*.14,s*.06,s*.14),CF(s*.30,Y-s*.40,s*.12),GR,Color3.fromRGB(50,160,50),nil,.2)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(100,255,100),BA,.88)
	elseif idx==47 then
		P(V(s*.30,s*.90,s*.90),CF(s*.52,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,100,0),CY)
		P(V(s*.30,s*.90,s*.90),CF(-s*.52,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,100,0),CY)
		P(V(s*.22,s*.70,s*.70),CF(s*.50,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,50),CY,.3)
		P(V(s*.22,s*.70,s*.70),CF(-s*.50,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,150,50),CY,.3)
		P(V(s*.80,s*.15,s*.15),CF(0,Y,0),N,Color3.fromRGB(255,80,0))
		P(V(s*.32,s*.04,s*.80),CF(s*.52,Y,0),N,Color3.fromRGB(255,200,100),nil,.6)
		P(V(s*.32,s*.04,s*.80),CF(-s*.52,Y,0),N,Color3.fromRGB(255,200,100),nil,.6)
		P(V(s*.05,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,120,0),CY,.2)
		P(V(s*.05,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(45),0,0),N,Color3.fromRGB(255,100,0),CY,.3)
		P(V(s*.04,s*1.60,s*1.60),CF(0,Y,0)*CA(Rd(80),0,0),N,Color3.fromRGB(200,80,0),CY,.4)
		for _,dp in pairs({{s*.60,s*.44,s*.20},{-s*.58,s*.40,s*.22},{s*.25,-s*.55,s*.30},{-s*.22,s*.52,-s*.28},{0,s*.60,s*.38}}) do
			P(V(s*.09,s*.09,s*.09),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,200,50),BA)
		end
		P(V(s*1.20,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(255,100,0),BA,.88)
	elseif idx==48 then
		P(V(s*1.2,s*.40,s*.65),CF(0,Y,0),M,Color3.fromRGB(200,100,50))
		P(V(s*.65,s*.52,s*.55),CF(0,Y-s*.46,0),M,Color3.fromRGB(180,85,40))
		P(V(s*.95,s*.24,s*.65),CF(0,Y-s*.74,0),M,Color3.fromRGB(170,80,35))
		P(V(s*.44,s*.22,s*.22),CF(s*.82,Y+s*.06,0)*CA(0,0,Rd(-6)),M,Color3.fromRGB(200,100,50))
		for _,pl in pairs({
			{V(s*1.22,s*.04,s*.66),CF(0,Y+s*.21,0)},
			{V(s*.04,s*.40,s*.64),CF(s*.62,Y-s*.06,0)},
			{V(s*.04,s*.40,s*.64),CF(-s*.62,Y-s*.06,0)},
		}) do P(pl[1],pl[2],N,Color3.fromRGB(255,150,80),nil,.5) end
		for _,dp in pairs({{s*.40,s*.22,s*.34},{0,s*.22,s*.34},{-s*.40,s*.22,s*.34}}) do
			P(V(s*.16,s*.03,s*.16),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,180,80))
		end
		P(V(s*.05,s*1.30,s*1.30),CF(0,Y-s*.20,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(220,120,60),CY,.3)
		P(V(s*.04,s*1.10,s*1.10),CF(0,Y-s*.20,0)*CA(Rd(45),0,0),N,Color3.fromRGB(200,100,50),CY,.4)
		P(V(s*1.30,s*1.0,s*.80),CF(0,Y-s*.20,0),N,Color3.fromRGB(200,100,50),BA,.88)
	elseif idx==49 then
		P(V(s*.80,s*.80,s*.80),CF(0,Y,0),N,Color3.fromRGB(255,200,50),BA)
		P(V(s*.58,s*.58,s*.58),CF(0,Y,0),N,Color3.fromRGB(255,255,100),BA,.35)
		P(V(s*.40,s*.40,s*.40),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA,.15)
		for i=0,5 do
			local a=Rd(i*60); local sx2=math.sin(a)*s*.48; local sz2=math.cos(a)*s*.48
			P(V(s*.26,s*.36,s*.18),CF(sx2,Y,sz2)*CA(0,a,0),M,Color3.fromRGB(200,140,20))
			P(V(s*.22,s*.30,s*.14),CF(sx2,Y,sz2)*CA(0,a,0),N,Color3.fromRGB(255,200,50),nil,.3)
		end
		for _,a in pairs({0,60,120,180,240,300}) do
			local vx=math.sin(Rd(a))*s*.24; local vz=math.cos(Rd(a))*s*.24
			P(V(s*.04,s*.04,s*.50),CF(vx,Y,vz)*CA(0,Rd(a),0),N,Color3.fromRGB(255,220,50))
		end
		P(V(s*.06,s*1.0,s*1.0),CF(0,Y+s*.50,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,200,50),CY,.15)
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(255,180,30),BA,.86)
	elseif idx==50 then
		P(V(s*.80,s*.80,s*.80),CF(0,Y,0),N,Color3.fromRGB(255,50,150),BA)
		P(V(s*.58,s*.58,s*.58),CF(0,Y,0),N,Color3.fromRGB(255,150,200),BA,.35)
		P(V(s*.36,s*.36,s*.36),CF(0,Y,0),N,Color3.fromRGB(255,255,255),BA,.15)
		local orbs={Color3.fromRGB(255,0,0),Color3.fromRGB(255,128,0),Color3.fromRGB(255,255,0),Color3.fromRGB(0,255,0),Color3.fromRGB(0,255,255),Color3.fromRGB(0,0,255),Color3.fromRGB(128,0,255),Color3.fromRGB(255,0,255)}
		for i,oc in ipairs(orbs) do
			local a=Rd(i*45); local ox=math.sin(a)*s*.58; local oz=math.cos(a)*s*.58
			P(V(s*.18,s*.18,s*.18),CF(ox,Y,oz),N,oc,BA)
			P(V(s*.12,s*.12,s*.12),CF(ox,Y,oz),N,Color3.fromRGB(255,255,255),BA,.4)
		end
		for _,a in ipairs({0,30,60,90,120,150}) do
			P(V(s*1.30,s*.04,s*.04),CF(0,Y,0)*CA(0,0,Rd(a)),N,Color3.fromRGB(255,50,150))
		end
		P(V(s*.05,s*1.40,s*1.40),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,50,150),CY,.2)
		P(V(s*.05,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(90),0,0),N,Color3.fromRGB(200,0,120),CY,.2)
		P(V(s*.05,s*1.40,s*1.40),CF(0,Y,0)*CA(0,Rd(90),0),N,Color3.fromRGB(255,100,180),CY,.2)
		P(V(s*1.60,s*1.60,s*1.60),CF(0,Y,0),N,Color3.fromRGB(255,50,150),BA,.88)
	elseif idx==51 then
		P(V(s*.88,s*.88,s*.88),CF(0,Y,0),N,Color3.fromRGB(200,0,255),BA)
		P(V(s*.64,s*.64,s*.64),CF(0,Y,0),N,Color3.fromRGB(220,80,255),BA,.35)
		P(V(s*.42,s*.42,s*.42),CF(0,Y,0),N,Color3.fromRGB(255,200,255),BA,.15)
		for i=0,7 do
			local ca=Rd(i*45); local cx=math.sin(ca)*s*.38; local cz=math.cos(ca)*s*.38
			local ch=(i%2==0) and s*.36 or s*.24
			P(V(s*.08,ch,s*.08),CF(cx,Y+s*.44+ch/2,cz),N,Color3.fromRGB(200,0,255))
		end
		P(V(s*.88,s*.05,s*.05),CF(0,Y,0),N,Color3.fromRGB(255,100,255))
		P(V(s*.05,s*.88,s*.05),CF(0,Y,0),N,Color3.fromRGB(255,100,255))
		P(V(s*.05,s*.05,s*.88),CF(0,Y,0),N,Color3.fromRGB(255,100,255))
		P(V(s*.06,s*1.20,s*1.20),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(200,0,255),CY,.2)
		P(V(s*.05,s*1.40,s*1.40),CF(0,Y,0)*CA(Rd(45),0,0),N,Color3.fromRGB(180,0,240),CY,.25)
		P(V(s*.04,s*1.60,s*1.60),CF(0,Y,0)*CA(Rd(90),0,0),N,Color3.fromRGB(160,0,220),CY,.3)
		P(V(s*.04,s*1.80,s*1.80),CF(0,Y,0)*CA(Rd(135),0,0),N,Color3.fromRGB(140,0,200),CY,.35)
		P(V(s*1.60,s*1.60,s*1.60),CF(0,Y,0),N,Color3.fromRGB(200,0,255),BA,.88)
	else -- idx==52
		P(V(s*.88,s*.88,s*.88),CF(0,Y,0),SP,Color3.fromRGB(50,100,200),BA)
		P(V(s*.70,s*.70,s*.70),CF(0,Y,0),N,Color3.fromRGB(100,150,255),BA,.7)
		P(V(s*.32,s*.06,s*.42),CF(0,Y+s*.38,s*.22)*CA(-Rd(20),0,0),SP,Color3.fromRGB(50,120,50))
		P(V(s*.26,s*.06,s*.32),CF(s*.14,Y+s*.26,s*.34)*CA(Rd(15),Rd(20),0),SP,Color3.fromRGB(60,130,55))
		P(V(s*.20,s*.06,s*.28),CF(-s*.32,Y+s*.28,s*.28)*CA(Rd(5),-Rd(15),0),SP,Color3.fromRGB(180,120,50))
		P(V(s*.18,s*.06,s*.22),CF(-s*.36,Y+s*.08,s*.32)*CA(0,-Rd(25),0),SP,Color3.fromRGB(160,100,40))
		P(V(s*.14,s*.06,s*.18),CF(s*.36,Y-s*.22,s*.28)*CA(-Rd(10),Rd(30),0),SP,Color3.fromRGB(150,80,30))
		P(V(s*.36,s*.08,s*.36),CF(0,Y+s*.46,0),SP,Color3.fromRGB(240,248,255),CY)
		P(V(s*.28,s*.08,s*.28),CF(0,Y-s*.46,0),SP,Color3.fromRGB(240,248,255),CY)
		P(V(s*.06,s*1.40,s*1.40),CF(0,Y,0)*CA(0,0,Rd(90)),N,Color3.fromRGB(255,255,100),CY,.2)
		P(V(s*.05,s*1.60,s*1.60),CF(0,Y,0)*CA(Rd(35),0,0),N,Color3.fromRGB(200,200,80),CY,.25)
		P(V(s*.04,s*1.80,s*1.80),CF(0,Y,0)*CA(Rd(70),0,0),N,Color3.fromRGB(160,160,60),CY,.3)
		for i=0,3 do
			local ca=Rd(i*90); local cx=math.sin(ca)*s*.56; local cz=math.cos(ca)*s*.56
			P(V(s*.12,s*.30,s*.08),CF(cx,Y,cz)*CA(0,ca,0),M,Color3.fromRGB(100,80,60))
			P(V(s*.08,s*.08,s*.30),CF(cx,Y+s*.18,cz)*CA(0,ca,0),M,Color3.fromRGB(90,70,50))
		end
		for _,dp in pairs({{s*.70,s*.38,s*.24},{-s*.68,s*.34,s*.22},{s*.30,-s*.64,s*.28},{-s*.25,s*.60,-s*.30}}) do
			P(V(s*.10,s*.10,s*.10),CF(dp[1],Y+dp[2],dp[3]),N,Color3.fromRGB(255,255,100),BA)
		end
		P(V(s*1.0,s*1.0,s*1.0),CF(0,Y,0),N,Color3.fromRGB(100,150,255),BA,.7)
		P(V(s*1.80,s*1.80,s*1.80),CF(0,Y,0),N,Color3.fromRGB(255,255,100),BA,.92)
	end
end

player.CharacterAdded:Connect(function()
	task.wait(0.5)
	updateWeightModel()
end)

-- ============================================================
-- INIT HUD (runs immediately with defaults, updates when data arrives)
-- ============================================================
updateHUD()
print("💪 Lifting Client loaded!")
