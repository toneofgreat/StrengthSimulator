-- RockMusic.client.lua
-- Procedural rock music sequencer — "Forest Carnage"
-- Pure Lua: pitch-shifted tones + DistortionSoundEffect + EQ + Reverb

local SoundService = game:GetService("SoundService")

local BPM  = 148
local S16  = 60 / (BPM * 4)   -- seconds per 16th note (~0.101s)

-- Equal-temperament pitch ratios (A4 = 1.0 base playback speed)
local function p(semi) return 2 ^ (semi / 12) end

-- Note table
local N = {
    E2=p(-29), A2=p(-24), B2=p(-22), D3=p(-19),
    E3=p(-17), G3=p(-14), A3=p(-12), B3=p(-10),
    D4=p(-7),  E4=p(-5),  G4=p(-2),  A4=1.0,
    B4=p(2),   D5=p(5),   E5=p(7),   G5=p(10),
    B5=p(14),
}

-- ============================================================
-- SOUND BUILDER
-- ============================================================

local BASE = "rbxasset://sounds/electronicpingshort.wav"

local function mkSound(vol)
    local s = Instance.new("Sound")
    s.SoundId = BASE
    s.Volume  = vol
    s.Looped  = false
    s.Parent  = SoundService
    return s
end

local function addDist(s, lvl)
    local d = Instance.new("DistortionSoundEffect")
    d.Level = lvl; d.Parent = s
end
local function addEQ(s, lo, mid, hi)
    local e = Instance.new("EqualizerSoundEffect")
    e.LowGain = lo; e.MidGain = mid; e.HighGain = hi; e.Parent = s
end
local function addReverb(s, decay, density)
    local r = Instance.new("ReverbSoundEffect")
    r.DecayTime = decay; r.Density = density or 0.6; r.Diffusion = 0.75; r.Parent = s
end
local function addPitch(s, semi)
    local pt = Instance.new("PitchShiftSoundEffect")
    pt.Octave = 2^(semi/12); pt.Parent = s
end

-- Distorted guitar (4-voice polyphony for chords)
local gPool = {}
for i = 1, 4 do
    local s = mkSound(0.48)
    addDist(s, 0.92)
    addEQ(s, 5, 9, 4)
    addReverb(s, 0.18, 0.4)
    gPool[i] = s
end
local gIdx = 1

-- Bass guitar (2 voices, heavy low-end)
local bPool = {}
for i = 1, 2 do
    local s = mkSound(0.72)
    addDist(s, 0.38)
    addEQ(s, 16, 2, -12)
    addPitch(s, -12)   -- forced one octave down
    bPool[i] = s
end
local bIdx = 1

-- Lead melody (2 voices, high screaming lead)
local lPool = {}
for i = 1, 2 do
    local s = mkSound(0.38)
    addDist(s, 0.65)
    addEQ(s, -2, 12, 8)
    addReverb(s, 0.55, 0.7)
    addPitch(s, 12)    -- one octave up for screaming lead
    lPool[i] = s
end
local lIdx = 1

-- Kick drum (extreme bass boost + hard clip)
local kick = mkSound(1.1)
addDist(kick, 0.98)
addEQ(kick, 20, -8, -20)

-- Snare (mid punch + noise-like via distortion)
local snare = mkSound(0.75)
addDist(snare, 0.82)
addEQ(snare, -6, 14, 10)

-- Hi-hat (high pass, short)
local hat = mkSound(0.3)
addEQ(hat, -20, -8, 18)

-- Open hi-hat (longer, slight reverb)
local ohat = mkSound(0.22)
addEQ(ohat, -18, -2, 16)
addReverb(ohat, 0.9, 0.5)

-- Crash cymbal
local crash = mkSound(0.6)
addDist(crash, 0.45)
addEQ(crash, -10, 6, 14)
addReverb(crash, 1.5, 0.8)

-- ============================================================
-- PLAY HELPERS
-- ============================================================

local function playG(pitch)
    local s = gPool[gIdx]
    s.PlaybackSpeed = pitch; s:Stop(); s:Play()
    gIdx = (gIdx % #gPool) + 1
end
local function playB(pitch)
    local s = bPool[bIdx]
    s.PlaybackSpeed = pitch; s:Stop(); s:Play()
    bIdx = (bIdx % #bPool) + 1
end
local function playL(pitch)
    local s = lPool[lIdx]
    s.PlaybackSpeed = pitch; s:Stop(); s:Play()
    lIdx = (lIdx % #lPool) + 1
end
local function playKick()   kick.PlaybackSpeed=p(-24);  kick:Stop();  kick:Play()  end
local function playSnare()  snare.PlaybackSpeed=p(-6);  snare:Stop(); snare:Play() end
local function playHat()    hat.PlaybackSpeed=p(28);    hat:Stop();   hat:Play()   end
local function playOHat()   ohat.PlaybackSpeed=p(22);   ohat:Stop();  ohat:Play()  end
local function playCrash()  crash.PlaybackSpeed=p(18);  crash:Stop(); crash:Play() end

-- ============================================================
-- SONG PATTERNS  (16 steps = 1 measure at 148 BPM)
-- Each step: { guitar, bass, lead, kick, snare, hat, ohat, crash }
-- nil = rest
-- ============================================================

local _ = nil

-- ── RIFF A: Main verse riff (E minor pentatonic shred) ──────
local RIFF_A = {
    {N.E4, N.E3, _,    true,  _,     true,  _,     _    },  -- 1
    {_,    _,    _,    _,     _,     _,     _,     _    },  -- 2
    {N.E4, _,    _,    _,     _,     true,  _,     _    },  -- 3
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 4
    {N.E4, N.A3, _,    true,  true,  true,  _,     _    },  -- 5  (snare=beat2)
    {N.D4, _,    _,    _,     _,     _,     _,     _    },  -- 6
    {N.E4, _,    _,    _,     _,     true,  _,     _    },  -- 7
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 8
    {N.A4, N.E3, _,    true,  _,     true,  _,     _    },  -- 9
    {_,    _,    _,    _,     _,     _,     _,     _    },  -- 10
    {N.G4, _,    _,    _,     _,     true,  _,     _    },  -- 11
    {N.E4, _,    _,    _,     _,     _,     _,     _    },  -- 12
    {N.D4, N.B3, _,    true,  true,  true,  _,     _    },  -- 13 (snare=beat4)
    {N.E4, _,    _,    _,     _,     _,     _,     _    },  -- 14
    {N.G4, _,    _,    _,     _,     true,  _,     _    },  -- 15
    {N.A4, _,    _,    _,     _,     _,     _,     _    },  -- 16
}

-- ── RIFF B: Chorus (higher energy, lead melody over chords) ─
local RIFF_B = {
    {N.B4, N.E3, N.B5, true,  _,     true,  _,     true },  -- 1 (CRASH!)
    {N.A4, _,    _,    _,     _,     _,     _,     _    },  -- 2
    {N.G4, _,    N.G5, _,     _,     true,  _,     _    },  -- 3
    {N.E4, _,    _,    _,     _,     _,     _,     _    },  -- 4
    {N.G4, N.A3, N.G5, true,  true,  true,  _,     _    },  -- 5
    {N.A4, _,    N.A4, _,     _,     _,     _,     _    },  -- 6
    {N.B4, _,    _,    _,     _,     true,  _,     _    },  -- 7
    {_,    _,    N.B4, _,     _,     _,     _,     _    },  -- 8
    {N.E5, N.E3, N.E5, true,  _,     true,  _,     _    },  -- 9
    {N.D5, _,    _,    _,     _,     _,     _,     _    },  -- 10
    {N.B4, _,    N.B5, _,     _,     true,  _,     _    },  -- 11
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 12
    {N.A4, N.A3, N.A4, true,  true,  true,  _,     _    },  -- 13
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 14
    {N.E4, _,    N.E5, _,     _,     true,  _,     _    },  -- 15
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 16
}

-- ── RIFF C: Heavy breakdown (syncopated, brutal) ─────────────
local RIFF_C = {
    {N.E4, N.E3, _,    true,  _,     _,     _,     _    },  -- 1
    {N.E4, _,    _,    true,  _,     _,     _,     _    },  -- 2
    {N.E4, _,    _,    _,     _,     _,     _,     _    },  -- 3
    {N.D4, _,    _,    _,     true,  _,     _,     _    },  -- 4
    {N.E4, N.A3, _,    true,  _,     _,     _,     _    },  -- 5
    {N.E4, _,    _,    true,  _,     _,     _,     _    },  -- 6
    {N.G4, _,    _,    _,     _,     _,     _,     _    },  -- 7
    {N.A4, _,    _,    _,     true,  _,     _,     _    },  -- 8
    {N.B4, N.B3, _,    true,  _,     _,     _,     _    },  -- 9
    {N.B4, _,    _,    true,  _,     _,     _,     _    },  -- 10
    {N.A4, _,    _,    _,     _,     _,     _,     _    },  -- 11
    {N.G4, _,    _,    _,     true,  _,     _,     _    },  -- 12
    {N.E4, N.E3, _,    true,  _,     _,     _,     _    },  -- 13
    {N.G4, _,    _,    true,  _,     _,     _,     _    },  -- 14
    {N.A4, _,    _,    _,     _,     _,     _,     _    },  -- 15
    {N.B4, _,    _,    _,     true,  _,     _,     _    },  -- 16
}

-- ── RIFF D: Intro drums-only build ───────────────────────────
local RIFF_D = {
    {_,    _,    _,    true,  _,     _,     _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    _,    _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    _,    _,    true,  true,  true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    _,    _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    _,    _,    true,  _,     true,  _,     _    },
    {_,    _,    _,    true,  _,     _,     _,     _    },
    {_,    _,    _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    _,    _,    true,  true,  true,  _,     _    },
    {_,    _,    _,    true,  _,     _,     _,     _    },
    {_,    _,    _,    true,  _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
}

-- ── RIFF E: Bass+Drums intro (before guitar drops) ───────────
local RIFF_E = {
    {_,    N.E3, _,    true,  _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.E3, _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.A3, _,    true,  true,  true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.A3, _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.B3, _,    true,  _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.B3, _,    _,     _,     true,  _,     _    },
    {_,    _,    _,    _,     _,     _,     _,     _    },
    {_,    N.A3, _,    true,  true,  true,  _,     _    },
    {_,    _,    _,    true,  _,     _,     _,     _    },
    {_,    N.G3, _,    _,     _,     true,  _,     _    },
    {_,    N.E3, _,    _,     _,     _,     _,     _    },
}

-- ============================================================
-- SONG STRUCTURE
-- { pattern, measures, play_guitar, play_lead }
-- ============================================================

local STRUCTURE = {
    { RIFF_D, 1,  false, false },   -- Drum fill intro
    { RIFF_E, 2,  false, false },   -- Bass + drums build
    { RIFF_A, 4,  true,  false },   -- Verse (guitar drops in)
    { RIFF_B, 4,  true,  true  },   -- Chorus (FULL BAND + lead)
    { RIFF_A, 4,  true,  false },   -- Verse 2
    { RIFF_C, 2,  true,  false },   -- Breakdown
    { RIFF_C, 2,  true,  false },   -- Breakdown cont.
    { RIFF_B, 4,  true,  true  },   -- Chorus 2
    { RIFF_B, 2,  true,  true  },   -- Extended outro chorus
    { RIFF_A, 2,  true,  false },   -- Wind-down
}

-- ============================================================
-- SEQUENCER  (drift-corrected tick-based timing)
-- ============================================================

local function playStep(step, doGuitar, doLead)
    if step[1] and doGuitar then playG(step[1]) end
    if step[2]              then playB(step[2]) end
    if step[3] and doLead   then playL(step[3]) end
    if step[4]              then playKick()     end
    if step[5]              then playSnare()    end
    if step[6]              then playHat()      end
    if step[7]              then playOHat()     end
    if step[8]              then playCrash()    end
end

task.spawn(function()
    task.wait(2.5)   -- let the game fully load first

    while true do
        local nextTick = tick()
        for _, section in ipairs(STRUCTURE) do
            local pattern, measures, doG, doL = section[1], section[2], section[3], section[4]
            for _ = 1, measures do
                for step = 1, 16 do
                    local now = tick()
                    if now < nextTick then
                        task.wait(nextTick - now)
                    end
                    nextTick = nextTick + S16
                    playStep(pattern[step], doG, doL)
                end
            end
        end
    end
end)

print("[RockMusic] Forest Carnage — sequencer running at " .. BPM .. " BPM")
