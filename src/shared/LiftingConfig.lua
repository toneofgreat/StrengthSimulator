local Config = {}

-- 52 weights: name, gain, coinReward, price, color, icon, description
Config.WEIGHTS = {
	{name="Paper Weight",       gain=1,       coinReward=1,      price=0,      color=Color3.fromRGB(210,210,210), icon="📄", desc="A 2 lb office paper weight from the supply closet. Embarrassing, but everyone starts here."},
	{name="Foam Block",         gain=2,       coinReward=2,      price=50,     color=Color3.fromRGB(255,220,130), icon="🟨", desc="5 lb physical therapy foam block. Bright colors, soft grip. Your grandma uses these."},
	{name="Plastic Dumbbell",   gain=4,       coinReward=4,      price=200,    color=Color3.fromRGB(100,180,255), icon="🏋️", desc="10 lb pink plastic dumbbell. Found at every garage sale. Classic beginner gear."},
	{name="Rubber Weight",      gain=7,       coinReward=6,      price=600,    color=Color3.fromRGB(80,200,80),   icon="🟢", desc="25 lb rubber bumper plate. Won't crack the floor when you inevitably drop it."},
	{name="Wooden Log",         gain=12,      coinReward=10,     price=1500,   color=Color3.fromRGB(139,90,43),   icon="🪵", desc="50 lb freshly-cut oak log, bark still on. Old-school strongman training. Splinters included."},
	{name="Iron Plate",         gain=20,      coinReward=17,     price=4000,   color=Color3.fromRGB(80,82,88),    icon="⚫", desc="45 lb classic cast iron plate. Smells like metal and ambition. The gym's bread and butter."},
	{name="Steel Barbell",      gain=35,      coinReward=28,     price=10000,  color=Color3.fromRGB(160,162,170), icon="🔩", desc="100 lb Olympic steel barbell. Standard 7-foot competition bar. The real deal."},
	{name="Concrete Block",     gain=60,      coinReward=48,     price=25000,  color=Color3.fromRGB(155,150,140), icon="🧱", desc="200 lb reinforced concrete cinder block. Construction sites fear your presence."},
	{name="Car Tire",           gain=100,     coinReward=80,     price=60000,  color=Color3.fromRGB(30,30,30),    icon="🔘", desc="400 lb big-rig truck tire. Flip it, roll it, deadlift it. The ultimate strongman tool."},
	{name="Boulder",            gain=170,     coinReward=136,    price=150000, color=Color3.fromRGB(120,110,100), icon="🪨", desc="700 lb rough granite boulder pulled from a quarry. Real strongmen lift these one-handed."},
	{name="Golden Dumbbell",    gain=290,     coinReward=232,    price=375000, color=Color3.fromRGB(255,215,0),   icon="🥇", desc="1,200 lb solid 24-karat gold dumbbell. Impractical, ostentatious, and absolutely perfect."},
	{name="Diamond Plate",      gain=490,     coinReward=392,    price=940000, color=Color3.fromRGB(180,240,255), icon="💎", desc="2,000 lb plate forged from compressed diamond. Sparkles magnificently under gym lighting."},
	{name="Crystal Shard",      gain=840,     coinReward=672,    price=2350000,color=Color3.fromRGB(200,100,255), icon="🔮", desc="3,500 lb massive shard of pure arcane crystal. Hums with mystical resonant energy."},
	{name="Ancient Stone",      gain=1430,    coinReward=1144,   price=5900000,color=Color3.fromRGB(180,140,80),  icon="🗿", desc="6,000 lb monolith carved by forgotten titans. Runes on its surface glow faintly when lifted."},
	{name="Meteor Fragment",    gain=2440,    coinReward=1952,   price=1.5e7,  color=Color3.fromRGB(255,120,50),  icon="☄️", desc="10,000 lb iron-nickel meteorite fragment. Still slightly warm from atmospheric reentry."},
	{name="Magma Rock",         gain=4150,    coinReward=3320,   price=3.7e7,  color=Color3.fromRGB(255,60,0),    icon="🌋", desc="17,000 lb volcanic basalt fresh from an active lava tube. Wear heat-resistant gloves."},
	{name="Frozen Glacier",     gain=7060,    coinReward=5650,   price=9.3e7,  color=Color3.fromRGB(150,220,255), icon="🧊", desc="30,000 lb compacted Arctic glacier ice. Absolute zero temperature. Do NOT lick it."},
	{name="Thunder Anvil",      gain=12000,   coinReward=9600,   price=2.3e8,  color=Color3.fromRGB(255,255,50),  icon="⚡", desc="50,000 lb blacksmith's anvil struck by lightning so many times it's permanently charged."},
	{name="Dark Matter Cube",   gain=20400,   coinReward=16320,  price=5.8e8,  color=Color3.fromRGB(20,0,40),     icon="🖤", desc="85,000 lb compressed dark matter cube. Bends space slightly. Nearby clocks run slow."},
	{name="Void Stone",         gain=34700,   coinReward=27760,  price=1.4e9,  color=Color3.fromRGB(40,0,80),     icon="🌑", desc="150,000 lb stone pulled from the void between worlds. Physics doesn't fully apply to it."},
	{name="Celestial Weight",   gain=59000,   coinReward=47200,  price=3.5e9,  color=Color3.fromRGB(200,180,255), icon="⭐", desc="250,000 lb astral body fragment. Blessed by the constellation spirits of seven star systems."},
	{name="Nebula Barbell",     gain=100000,  coinReward=80000,  price=8.8e9,  color=Color3.fromRGB(255,100,200), icon="🌸", desc="430,000 lb barbell forged inside a stellar nursery nebula over one million years."},
	{name="Star Core",          gain=170000,  coinReward=136000, price=2.2e10, color=Color3.fromRGB(255,255,150), icon="🌟", desc="750,000 lb compressed stellar core fragment. Still undergoing active fusion reactions."},
	{name="Black Hole Plate",   gain=290000,  coinReward=232000, price=5.5e10, color=Color3.fromRGB(10,10,10),    icon="🌀", desc="1.2M lb exotic matter plate with measurable gravitational pull. Objects orbit it slowly."},
	{name="Quantum Block",      gain=490000,  coinReward=392000, price=1.4e11, color=Color3.fromRGB(0,255,200),   icon="💫", desc="2.1M lb quantum-state block. Exists in multiple gyms simultaneously until observed."},
	{name="Antimatter Sphere",  gain=833000,  coinReward=666400, price=3.4e11, color=Color3.fromRGB(255,0,100),   icon="💥", desc="3.5M lb sphere of stable antimatter in a magnetic containment field. Do NOT drop."},
	{name="Plasma Dumbbell",    gain=1420000, coinReward=1136000,price=8.5e11, color=Color3.fromRGB(255,150,0),   icon="🔥", desc="6M lb dumbbell of magnetically-contained fourth-state-of-matter plasma. Scorching hot."},
	{name="Solar Flare Weight", gain=2410000, coinReward=1928000,price=2.1e12, color=Color3.fromRGB(255,200,0),   icon="☀️", desc="10M lb solidified solar ejection mass. Hotter than the sun's corona. Melts the floor."},
	{name="Galactic Titan",     gain=4100000, coinReward=3280000,price=5.3e12, color=Color3.fromRGB(100,50,200),  icon="🌌", desc="17M lb collapsed galactic core material. Weighs like a small moon. Visible from orbit."},
	{name="Universal Boulder",  gain=6970000, coinReward=5576000,price=1.3e13, color=Color3.fromRGB(50,150,255),  icon="🔵", desc="29M lb boulder condensed from universal background radiation. One per galaxy."},
	{name="Dimensional Cube",   gain=11900000,coinReward=9520000,price=3.3e13, color=Color3.fromRGB(0,255,100),   icon="🟦", desc="50M lb hypercube with 8 sides. You can only perceive 6 of them. The others perceive you."},
	{name="Temporal Stone",     gain=20200000,coinReward=1.62e7, price=8.2e13, color=Color3.fromRGB(200,255,200), icon="⏰", desc="85M lb stone from which time flows differently. Objects near it age a thousand years per lift."},
	{name="Cosmic Anvil",       gain=34300000,coinReward=2.74e7, price=2.0e14, color=Color3.fromRGB(255,100,255), icon="🌠", desc="145M lb anvil forged at the exact millisecond of the Big Bang. Oldest object in existence."},
	{name="Reality Shard",      gain=58400000,coinReward=4.67e7, price=5.1e14, color=Color3.fromRGB(255,255,255), icon="🔱", desc="250M lb fragment of raw reality itself. The universe patches itself after each lift."},
	{name="Ethereal Weight",    gain=99300000,coinReward=7.94e7, price=1.3e15, color=Color3.fromRGB(200,240,255), icon="👻", desc="420M lb weight that barely materializes. Translucent, ethereal, and impossibly heavy."},
	{name="Divine Barbell",     gain=1.69e8,  coinReward=1.35e8, price=3.2e15, color=Color3.fromRGB(255,230,100), icon="✨", desc="715M lb barbell handed down from divine beings. Smells faintly of ozone and destiny."},
	{name="Sacred Boulder",     gain=2.87e8,  coinReward=2.3e8,  price=7.9e15, color=Color3.fromRGB(240,200,255), icon="🏔️", desc="1.2B lb boulder worshipped by ancient monks for 10,000 years. Still warm from their prayers."},
	{name="Holy Titanium",      gain=4.88e8,  coinReward=3.9e8,  price=2.0e16, color=Color3.fromRGB(255,245,200), icon="😇", desc="2B lb bar of pure titanium individually blessed by one thousand celestial angels."},
	{name="Angelic Plate",      gain=8.30e8,  coinReward=6.64e8, price=4.9e16, color=Color3.fromRGB(255,255,220), icon="🪽", desc="3.4B lb celestial weight plate. Feather-light. Just kidding — 3.4 BILLION pounds."},
	{name="Seraphim Weight",    gain=1.41e9,  coinReward=1.13e9, price=1.2e17, color=Color3.fromRGB(255,200,150), icon="👼", desc="5.8B lb six-winged seraphim compressed into weight form. Its wings still occasionally flutter."},
	{name="Godly Stone",        gain=2.40e9,  coinReward=1.92e9, price=3.1e17, color=Color3.fromRGB(255,170,0),   icon="⚡", desc="10B lb training stone used by lesser gods on rest days. They use two hands. You use one."},
	{name="Transcendent Cube",  gain=4.08e9,  coinReward=3.26e9, price=7.6e17, color=Color3.fromRGB(200,255,255), icon="🔮", desc="17B lb metaphysical cube existing partly outside our universe. Impossible. Lifted anyway."},
	{name="Omega Barbell",      gain=6.94e9,  coinReward=5.55e9, price=1.9e18, color=Color3.fromRGB(150,0,255),   icon="🔚", desc="29B lb final-form barbell. The last weight anyone was supposed to need. You kept going."},
	{name="Alpha Sphere",       gain=1.18e10, coinReward=9.44e9, price=4.7e18, color=Color3.fromRGB(255,50,50),   icon="🔝", desc="50B lb primordial sphere from the first microsecond of the universe. Pre-dates matter itself."},
	{name="Infinity Weight",    gain=2.01e10, coinReward=1.61e10,price=1.2e19, color=Color3.fromRGB(0,200,255),   icon="♾️", desc="85B lb paradox weight. The closer to fully lifting it you get, the heavier it becomes."},
	{name="Eternity Stone",     gain=3.41e10, coinReward=2.73e10,price=2.9e19, color=Color3.fromRGB(100,255,100), icon="💠", desc="145B lb stone that has existed longer than the concept of time. It was here before everything."},
	{name="Beyond Plate",       gain=5.80e10, coinReward=4.64e10,price=7.3e19, color=Color3.fromRGB(255,100,0),   icon="🌐", desc="247B lb weight from outside observable existence. Physics refuses to acknowledge it."},
	{name="Mythical Anvil",     gain=9.86e10, coinReward=7.89e10,price=1.8e20, color=Color3.fromRGB(200,100,50),  icon="📖", desc="420B lb anvil mentioned only in myths older than written language. Destroyed civilizations."},
	{name="Legendary Core",     gain=1.68e11, coinReward=1.34e11,price=4.5e20, color=Color3.fromRGB(255,200,50),  icon="🐲", desc="715B lb core ripped from the chest of a legendary world-devouring beast. Still beating."},
	{name="ULTIMATE WEIGHT",    gain=2.85e11, coinReward=2.28e11,price=1.1e21, color=Color3.fromRGB(255,50,150),  icon="💯", desc="1.2T lbs. The culmination of all lifting knowledge. There was nothing supposed to be beyond this."},
	{name="Supreme God Weight", gain=4.85e11, coinReward=3.88e11,price=2.8e21, color=Color3.fromRGB(200,0,255),   icon="👑", desc="2T lbs. The personal training weight of the supreme deity of strength. Casually set down one day."},
	{name="Creation's Burden",  gain=8.24e11, coinReward=6.59e11,price=7.0e21, color=Color3.fromRGB(255,255,100), icon="🌍", desc="3.4T lbs. The combined weight of all creation, compressed and handed to you. Lift it. Carry it all."},
}

-- 20 rebirths
Config.REBIRTHS = {
	{name="Novice",       reqStrength=1e3,    mult=1.5,  color=Color3.fromRGB(150,200,150)},
	{name="Apprentice",   reqStrength=5e3,    mult=1.5,  color=Color3.fromRGB(100,200,100)},
	{name="Journeyman",   reqStrength=2e4,    mult=1.5,  color=Color3.fromRGB(50,200,50)},
	{name="Adept",        reqStrength=1e5,    mult=1.5,  color=Color3.fromRGB(50,200,100)},
	{name="Expert",       reqStrength=5e5,    mult=1.5,  color=Color3.fromRGB(50,180,150)},
	{name="Master",       reqStrength=2e6,    mult=1.5,  color=Color3.fromRGB(50,150,255)},
	{name="Grandmaster",  reqStrength=1e7,    mult=1.5,  color=Color3.fromRGB(0,100,255)},
	{name="Champion",     reqStrength=5e7,    mult=1.5,  color=Color3.fromRGB(100,0,255)},
	{name="Legend",       reqStrength=2.5e8,  mult=1.5,  color=Color3.fromRGB(200,0,255)},
	{name="Titan",        reqStrength=1e9,    mult=1.5,  color=Color3.fromRGB(255,150,0)},
	{name="Colossus",     reqStrength=5e9,    mult=1.5,  color=Color3.fromRGB(255,100,0)},
	{name="Behemoth",     reqStrength=2.5e10, mult=1.5,  color=Color3.fromRGB(255,50,0)},
	{name="Juggernaut",   reqStrength=1e11,   mult=1.5,  color=Color3.fromRGB(255,0,50)},
	{name="Warlord",      reqStrength=5e11,   mult=1.5,  color=Color3.fromRGB(255,0,100)},
	{name="Demigod",      reqStrength=2e12,   mult=2.0,  color=Color3.fromRGB(200,0,150)},
	{name="Deity",        reqStrength=1e13,   mult=2.0,  color=Color3.fromRGB(150,0,255)},
	{name="Elder God",    reqStrength=5e13,   mult=2.0,  color=Color3.fromRGB(100,0,200)},
	{name="Ancient One",  reqStrength=2.5e14, mult=2.0,  color=Color3.fromRGB(50,0,200)},
	{name="Primordial",   reqStrength=1e15,   mult=3.0,  color=Color3.fromRGB(0,0,200)},
	{name="The Absolute", reqStrength=5e15,   mult=5.0,  color=Color3.fromRGB(255,255,255)},
}

-- 3 ascensions
Config.ASCENSIONS = {
	{name="Ascended",    reqRebirths=20, permMult=10,   color=Color3.fromRGB(180,200,255), aura="Blue Ethereal Glow"},
	{name="Transcended", reqRebirths=20, permMult=100,  color=Color3.fromRGB(255,210,100), aura="Golden Flame Aura"},
	{name="Beyond",      reqRebirths=20, permMult=1000, color=Color3.fromRGB(255,100,255), aura="Reality Fracture Aura"},
}

-- 5 bosses
Config.BOSSES = {
	{name="Iron Golem",      hp=1e6,  reqStrength=1e4,  coinReward=5000,  petReward="Iron Heart",       color=Color3.fromRGB(80,82,88),   respawnTime=300, desc="A lumbering construct of living iron. Its fists hit like wrecking balls!"},
	{name="Thunder Dragon",  hp=1e9,  reqStrength=1e6,  coinReward=5e5,   petReward="Storm Scale",      color=Color3.fromRGB(100,140,255),respawnTime=300, desc="An ancient dragon whose roar summons actual thunderstorms. Lightning crackles from its scales!"},
	{name="Void Titan",      hp=1e12, reqStrength=1e9,  coinReward=5e8,   petReward="Void Crystal",     color=Color3.fromRGB(40,0,80),    respawnTime=300, desc="Born from nothing between the stars. Its mere presence warps local reality!"},
	{name="Celestial Angel", hp=1e15, reqStrength=1e12, coinReward=5e11,  petReward="Halo Fragment",    color=Color3.fromRGB(255,255,200),respawnTime=300, desc="A colossal fallen guardian of the cosmos. Its broken halo still blazes with divine light!"},
	{name="THE DESTROYER",   hp=1e18, reqStrength=1e15, coinReward=5e14,  petReward="Destroyer's Core", color=Color3.fromRGB(200,0,0),    respawnTime=300, desc="THE END OF ALL THINGS. An entity born solely to unmake the universe. You are its final obstacle."},
}

-- 8 morphs
Config.MORPHS = {
	{name="Default",    reqStrength=0,    price=0,    scale={x=1.0,y=1.0,z=1.0}, bodyColor=Color3.fromRGB(255,200,140), color=Color3.fromRGB(220,180,140), icon="👤", desc="Normal human form. 5'10\", 180 lbs, full of untapped potential."},
	{name="Buff",       reqStrength=1e4,  price=1e5,  scale={x=1.1,y=1.0,z=1.1}, bodyColor=Color3.fromRGB(220,170,120), color=Color3.fromRGB(210,160,110), icon="💪", desc="Visible muscle definition. Shirts are now tight. People notice you at the gym."},
	{name="Muscular",   reqStrength=1e6,  price=1e7,  scale={x=1.3,y=1.0,z=1.3}, bodyColor=Color3.fromRGB(200,150,100), color=Color3.fromRGB(220,100,50),  icon="🏋️", desc="Commanding physique. Veins visible. Strangers ask if you compete. 30% larger."},
	{name="Giant",      reqStrength=1e8,  price=1e9,  scale={x=1.6,y=1.3,z=1.6}, bodyColor=Color3.fromRGB(180,100,50),  color=Color3.fromRGB(255,100,50),  icon="🦾", desc="Towering 8-foot frame. You don't walk into rooms — you fill them. 60% larger."},
	{name="Titan",      reqStrength=1e10, price=1e11, scale={x=2.0,y=1.5,z=2.0}, bodyColor=Color3.fromRGB(160,80,80),   color=Color3.fromRGB(200,50,50),   icon="🌋", desc="The earth shakes underfoot. Standard doors are a suggestion. 2x human size."},
	{name="Demigod",    reqStrength=1e12, price=1e13, scale={x=2.5,y=1.8,z=2.5}, bodyColor=Color3.fromRGB(150,100,200), color=Color3.fromRGB(150,0,255),   icon="⚡", desc="Half god, half unstoppable force. Your form glows faintly with divine energy. 2.5x size."},
	{name="Deity",      reqStrength=1e14, price=1e15, scale={x=3.0,y=2.0,z=3.0}, bodyColor=Color3.fromRGB(255,200,50),  color=Color3.fromRGB(255,215,0),   icon="🌟", desc="A true god walks among mortals. Lesser beings cannot meet your gaze. 3x size."},
	{name="BEYOND GOD", reqStrength=1e16, price=1e17, scale={x=4.0,y=2.5,z=4.0}, bodyColor=Color3.fromRGB(255,100,255), color=Color3.fromRGB(255,100,255), icon="👑", desc="Existence bends before your form. Reality is a suggestion. 4x size. The final form."},
}

-- 13 pets
Config.PETS = {
	{name="Puppy",           price=1000,  mult=0.05, rarity="Common",    color=Color3.fromRGB(200,150,100), icon="🐶", shopOnly=true,  desc="A fluffy golden retriever pup that chases your dumbbells and cheers every rep. +5% str."},
	{name="Kitten",          price=1000,  mult=0.05, rarity="Common",    color=Color3.fromRGB(255,150,150), icon="🐱", shopOnly=true,  desc="A tabby kitten that sits on your gym bag and judges your form mercilessly. +5% str."},
	{name="Fire Fox",        price=50000, mult=0.15, rarity="Uncommon",  color=Color3.fromRGB(255,100,0),   icon="🦊", shopOnly=true,  desc="A supernatural fox wreathed in crimson flame. Burns away fatigue so you lift harder. +15%."},
	{name="Iron Heart",      price=0,     mult=0.10, rarity="Uncommon",  color=Color3.fromRGB(120,120,120), icon="❤️", bossOnly=true,  desc="A mechanical heart ripped from the Iron Golem. Pulses with iron-hard determination. +10%."},
	{name="Storm Scale",     price=0,     mult=0.20, rarity="Rare",      color=Color3.fromRGB(100,150,255), icon="🐉", bossOnly=true,  desc="A luminescent Thunder Dragon scale. Storm energy crackles through it into your lifts. +20%."},
	{name="Golden Dragon",   price=5e6,   mult=0.25, rarity="Rare",      color=Color3.fromRGB(255,215,0),   icon="🐲", shopOnly=true,  desc="A miniature gold dragon that coils around your arm. Ancient symbol of unstoppable power. +25%."},
	{name="Crystal Phoenix", price=5e7,   mult=0.30, rarity="Epic",      color=Color3.fromRGB(200,100,255), icon="🦅", shopOnly=true,  desc="A phoenix reborn from crystal shards instead of ash. Glows brighter with every lift. +30%."},
	{name="Void Crystal",    price=0,     mult=0.40, rarity="Epic",      color=Color3.fromRGB(80,0,150),    icon="💜", bossOnly=true,  desc="Pitch-black crystal from the heart of the Void Titan. Absorbs energy and channels raw strength. +40%."},
	{name="Celestial Bunny", price=5e9,   mult=0.50, rarity="Legendary", color=Color3.fromRGB(200,255,255), icon="🐰", shopOnly=true,  desc="A snow-white bunny with glowing star-shaped markings. Descended from the celestial plane. +50%."},
	{name="Halo Fragment",   price=0,     mult=0.60, rarity="Legendary", color=Color3.fromRGB(255,255,150), icon="😇", bossOnly=true,  desc="A shard of a fallen angel's halo. Still radiates divine blessing that amplifies every rep. +60%."},
	{name="Shadow Wolf",     price=5e11,  mult=0.75, rarity="Legendary", color=Color3.fromRGB(30,30,60),    icon="🐺", shopOnly=true,  desc="A wolf forged from living shadow. It hunts weakness in your muscles and tears it out. +75%."},
	{name="Cosmic Cat",      price=5e13,  mult=1.00, rarity="Mythic",    color=Color3.fromRGB(100,0,200),   icon="😸", shopOnly=true,  desc="A cat that has witnessed the birth and death of galaxies. Its purr resonates at cosmic frequency. +100%."},
	{name="Destroyer's Core",price=0,     mult=2.00, rarity="Mythic",    color=Color3.fromRGB(255,0,0),     icon="💀", bossOnly=true,  desc="The beating black heart of THE DESTROYER. Contains the strength of all it has ever annihilated. +200%."},
}

-- 10 titles
Config.TITLES = {
	{name="Newbie",          price=0,    reqStrength=0,    color=Color3.fromRGB(180,180,180), icon="🌱", desc="Your journey begins. The iron awaits. Nobody is born strong — you chose to start."},
	{name="Lifter",          price=500,  reqStrength=500,  color=Color3.fromRGB(100,200,100), icon="💪", desc="You actually lift. The iron respects you now. Calluses forming. Gains incoming."},
	{name="Strong",          price=5e3,  reqStrength=5e3,  color=Color3.fromRGB(50,200,50),   icon="🔥", desc="Noticeably above average. People move out of your way at the gym. Arms are a statement."},
	{name="Powerful",        price=5e4,  reqStrength=5e4,  color=Color3.fromRGB(50,150,255),  icon="⚡", desc="Raw power radiates from you. Your handshake is a warning. PR every session."},
	{name="Mighty",          price=5e5,  reqStrength=5e5,  color=Color3.fromRGB(0,100,255),   icon="🏔️", desc="Mighty beyond mortal measure. Mountains acknowledge you as geological peer."},
	{name="Titan",           price=5e6,  reqStrength=5e6,  color=Color3.fromRGB(180,0,255),   icon="🌋", desc="The earth trembles at your footsteps. Lesser lifters whisper your name in reverent awe."},
	{name="God of Strength", price=5e8,  reqStrength=5e7,  color=Color3.fromRGB(255,150,0),   icon="⚡", desc="Strength is not something you have. It is what you ARE. Mortals light candles in your name."},
	{name="Legend",          price=5e10, reqStrength=5e8,  color=Color3.fromRGB(255,100,0),   icon="📜", desc="Your deeds are permanently recorded in the ancient scrolls of lifting lore. Eternal."},
	{name="Transcendent",    price=5e12, reqStrength=5e9,  color=Color3.fromRGB(255,0,100),   icon="🌌", desc="You have shattered the limits of mortality. What you are now has no proper name."},
	{name="THE ABSOLUTE",    price=1e15, reqStrength=1e12, color=Color3.fromRGB(255,255,255), icon="👑", desc="There is no greater strength. You are the ceiling. The summit. THE ABSOLUTE peak of existence."},
}

return Config
