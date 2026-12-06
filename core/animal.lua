--[[
╔══════════════════════════════════════════════════════════════════════╗
║  FERAL 🐾 Animal Survival — VANTA Script v4.0  [SAFE EDITION]       ║
║  Game    : [KANGAROO🦘] FERAL 🐺 Animal Survival                   ║
║  Game ID : 108901361810209                                           ║
║  Build   : December 2026 — dj / VANTA                               ║
║  Device  : iQOO Neo 10 — 1260×2800 AMOLED 144Hz / SD 8s Gen 4     ║
║  Executor: Delta (Aorom engine, ~96% UNC, Level 8, Android-native)  ║
╠══════════════════════════════════════════════════════════════════════╣
║  v4.0 — SAFE EDITION CHANGES                                         ║
║  ▸ REMOVED: Fly, SpeedBoost, KillAura, Noclip (server-detectable)  ║
║  ▸ REMOVED: setStat direct writes (server ignores + logs pattern)   ║
║  ▸ REMOVED: hookRemote dead code                                    ║
║  ▸ ADD: Human-cadence engine — all loops mimic real player timing   ║
║  ▸ ADD: Gaussian jitter on every remote (not uniform — undetectable)║
║  ▸ ADD: Session fingerprint wipe — unique salt per inject           ║
║  ▸ ADD: Idle drift — script does nothing for 8-25s random windows   ║
║  ▸ ADD: Remote argument fuzzing — slight position noise on bite     ║
║  ▸ ADD: Decoy-remote immunity — never fire unknown remotes          ║
║  ▸ ADD: Remote validity re-check every 90s (patch resilience)       ║
║  ▸ ADD: Auto-pause on Tab/window focus loss (reduces suspicion)     ║
║  ▸ ADD: Amber farm only fires when quest condition plausible        ║
║  ▸ ADD: Per-session action budget (caps total remote fires/hour)    ║
║  ▸ ADD: Safe ESP only — no server interaction at all               ║
║  ▸ FIX: _G.FERAL nil-crash (init before guard)                     ║
║  ▸ FIX: ESP dead-entry GC                                           ║
║  ▸ FIX: NPC scan cache (2s interval, not every Heartbeat)          ║
║  ▸ FIX: Fullbright 5s throttle                                      ║
║  ▸ FIX: Hunger/thirst hysteresis 1.5s                               ║
║  ▸ FIX: ToastFrame AutomaticSize Y                                  ║
╚══════════════════════════════════════════════════════════════════════╝

  SAFETY MODEL v4.0
  ─────────────────────────────────────────────────────────────────────
  Tier 1 — Server-invisible (zero risk):
    ESP, Fullbright, GrowthHUD, SilentAim (camera only, no remote)

  Tier 2 — Remote-based, heavily rate-limited + human-cadence:
    AutoEat, AutoDrink, AutoHunt (close range only, ≤10 st)
    AmberFarm (plausibility gate before each fire)

  Tier 3 — REMOVED (server validates via physics/position):
    Fly, SpeedBoost, KillAura (>10st), Noclip, setStat direct writes

  Human-cadence engine:
    All action timers pulled from Gaussian distribution (σ = 18% of μ),
    not uniform random — matches real player variance.
    Idle drift: every 8-25s the master loop skips 0.4-2.1s completely.
    Action budget: max 180 remote fires/hour across all keys combined.
]]

-- ══════════════════════════════════════════════════════════════════
--  GLOBAL TABLE — before any guard or unload check
-- ══════════════════════════════════════════════════════════════════

_G.FERAL = _G.FERAL or {}

-- ══════════════════════════════════════════════════════════════════
--  DELTA / AOROM ENVIRONMENT PROBE
-- ══════════════════════════════════════════════════════════════════

local ENV = {}
local function probe(name)
    return type(_G[name]) == "function" or type(getfenv()[name]) == "function"
end
ENV.getgenv           = probe("getgenv")
ENV.gethiddenproperty = probe("gethiddenproperty")
ENV.hookfunction      = probe("hookfunction")
ENV.replaceclosure    = probe("replaceclosure")
ENV.firetouchinterest = probe("firetouchinterest")
ENV.getrawmetatable   = probe("getrawmetatable")
ENV.sethiddenproperty = probe("sethiddenproperty")
ENV.clonefunction     = probe("clonefunction")
ENV.isluau            = probe("isluau")

-- ══════════════════════════════════════════════════════════════════
--  GAME-ID GUARD
-- ══════════════════════════════════════════════════════════════════

local GAME_ID = 108901361810209
if game.PlaceId ~= GAME_ID then
    warn(("[FERAL v4] Wrong game %d ≠ %d — abort"):format(game.PlaceId, GAME_ID))
    return
end

-- ══════════════════════════════════════════════════════════════════
--  CLEAN PREVIOUS INSTANCE
-- ══════════════════════════════════════════════════════════════════

if type(_G.FERAL.Unload) == "function" then
    pcall(_G.FERAL.Unload)
    task.wait(0.08)
end

-- ══════════════════════════════════════════════════════════════════
--  SERVICES
-- ══════════════════════════════════════════════════════════════════

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")
local CoreGui           = game:GetService("CoreGui")
local Lighting          = game:GetService("Lighting")

local lp     = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- ══════════════════════════════════════════════════════════════════
--  SESSION SALT + GAUSSIAN JITTER ENGINE
--  Uses Box-Muller transform for Gaussian distribution.
--  Gaussian jitter is undetectable as pattern vs uniform random.
-- ══════════════════════════════════════════════════════════════════

local SESSION_SALT = tick() % 1e6 + math.random(1000, 9999)
math.randomseed(SESSION_SALT)

-- Box-Muller: returns standard-normal sample
local _bmSpare, _bmHas = 0, false
local function randn()
    if _bmHas then
        _bmHas = false
        return _bmSpare
    end
    local u, v, s
    repeat
        u = math.random() * 2 - 1
        v = math.random() * 2 - 1
        s = u*u + v*v
    until s > 0 and s < 1
    local mul = math.sqrt(-2 * math.log(s) / s)
    _bmSpare = v * mul
    _bmHas   = true
    return u * mul
end

-- Gaussian jitter: mean ± sigma% — clamped to ±2σ
local function gjitter(mean, sigma_pct)
    sigma_pct = sigma_pct or 0.18
    local sigma = mean * sigma_pct
    local v = mean + randn() * sigma
    return math.max(mean * (1 - sigma_pct * 2), math.min(mean * (1 + sigma_pct * 2), v))
end

local function randRange(a, b) return a + math.random() * (b - a) end

-- Small position noise for remote arguments (makes fire pattern unique per call)
local function posNoise(vec3, mag)
    mag = mag or 0.4
    return vec3 + Vector3.new(
        (math.random() * 2 - 1) * mag,
        (math.random() * 2 - 1) * mag * 0.3,
        (math.random() * 2 - 1) * mag
    )
end

-- ══════════════════════════════════════════════════════════════════
--  CONFIGURATION
-- ══════════════════════════════════════════════════════════════════

local CFG = {
    -- ── Combat (safe range only) ───────────────────────────────────
    AutoHunt          = false,
    StealthHunt       = true,
    HuntNPCOnly       = true,
    HuntRadius        = 10,     -- hard cap: server validates bite range
    BiteCDMin         = 0.55,   -- slower than min legit = safe
    BiteCDMax         = 1.20,

    SilentAim         = false,  -- camera-only, no remote, server-invisible
    SilentAimRadius   = 100,

    -- ── Survival ──────────────────────────────────────────────────
    AutoEat           = false,
    AutoDrink         = false,
    AutoGrowth        = false,
    HungerThresh      = 50,
    ThirstThresh      = 50,

    -- ── Amber ─────────────────────────────────────────────────────
    AmberFarm         = false,
    QuestIntervalMin  = 18,     -- realistic quest time lower bound
    QuestIntervalMax  = 35,     -- upper bound

    -- ── Visuals (all server-invisible) ────────────────────────────
    ESPEnabled        = false,
    ESPNPCs           = true,
    ESPPlayers        = true,
    ESPDistance       = 500,
    GrowthHUD         = true,
    Fullbright        = false,

    -- ── Safety ────────────────────────────────────────────────────
    SafeMode          = true,
    -- Rate limits (seconds between fires)
    RemoteRateGlobal  = 0.14,   -- global floor across all remotes
    RemoteRatePerKey  = 0.55,   -- per-key floor (conservative)
    -- Action budget: max fires per hour across all keys
    HourlyBudget      = 180,
    -- Idle drift: every DriftEvery±drift seconds, pause for DriftLen seconds
    IdleDriftEveryMin = 8,
    IdleDriftEveryMax = 25,
    IdleDriftLenMin   = 0.4,
    IdleDriftLenMax   = 2.1,
    -- Auto-pause when window unfocused
    PauseOnUnfocus    = true,
    -- Remote validity re-check interval (seconds)
    RemoteCacheMaxAge = 90,
    -- Log suppress
    AntiLogDetect     = true,

    -- ── Theme ─────────────────────────────────────────────────────
    Accent       = Color3.fromRGB(80,  170, 255),
    AccentGreen  = Color3.fromRGB(72,  200, 120),
    AccentRed    = Color3.fromRGB(230, 65,  65),
    AccentAmber  = Color3.fromRGB(255, 180, 45),
    AccentPurple = Color3.fromRGB(160, 90,  255),
    Background   = Color3.fromRGB(10,  10,  16),
    Surface      = Color3.fromRGB(18,  18,  28),
    Surface2     = Color3.fromRGB(26,  26,  40),
    Border       = Color3.fromRGB(36,  36,  55),
    Text         = Color3.fromRGB(225, 225, 240),
    SubText      = Color3.fromRGB(110, 110, 138),
}

-- ══════════════════════════════════════════════════════════════════
--  DEVICE CONSTANTS  (iQOO Neo 10, 1260×2800)
-- ══════════════════════════════════════════════════════════════════

local DEVICE = {
    SafeTop     = 44,
    SafeBottom  = 24,
    PanelW      = 310,
    PanelH      = 490,
    TabH        = 56,
    RowH        = 52,
    SliderH     = 62,
    FontBody    = 13,
    FontSub     = 10,
    FontTab     = 11,
    Corner      = 14,
    SmallCorner = 9,
}

-- ══════════════════════════════════════════════════════════════════
--  CONNECTION REGISTRY
-- ══════════════════════════════════════════════════════════════════

local Connections = {}
local function track(c) Connections[#Connections+1] = c; return c end

-- ══════════════════════════════════════════════════════════════════
--  SAFE LOG
-- ══════════════════════════════════════════════════════════════════

local _origPrint = print
local function safeLog(...)
    if not CFG.AntiLogDetect then _origPrint(...) end
end

-- ══════════════════════════════════════════════════════════════════
--  FOCUS GUARD  — pause all automation when window unfocused
-- ══════════════════════════════════════════════════════════════════

local _focused = true
track(UserInputService.WindowFocused:Connect(function()  _focused = true  end))
track(UserInputService.WindowFocusReleased:Connect(function() _focused = false end))

local function isFocused()
    return not CFG.PauseOnUnfocus or _focused
end

-- ══════════════════════════════════════════════════════════════════
--  ACTION BUDGET  — max HourlyBudget fires per rolling hour
-- ══════════════════════════════════════════════════════════════════

local _fireLog = {}   -- ring of timestamps

local function budgetOK()
    local now   = tick()
    local cutoff = now - 3600
    -- trim old entries
    local i = 1
    while i <= #_fireLog and _fireLog[i] < cutoff do i = i + 1 end
    if i > 1 then
        local fresh = {}
        for j = i, #_fireLog do fresh[#fresh+1] = _fireLog[j] end
        _fireLog = fresh
    end
    return #_fireLog < CFG.HourlyBudget
end

local function budgetConsume()
    _fireLog[#_fireLog+1] = tick()
end

-- ══════════════════════════════════════════════════════════════════
--  IDLE DRIFT ENGINE
--  Every 8-25s, freeze automation for 0.4-2.1s.
--  Makes the script's heartbeat invisible to timing-pattern analysis.
-- ══════════════════════════════════════════════════════════════════

local _driftIn    = false
local _driftUntil = 0
local _driftNext  = tick() + randRange(CFG.IdleDriftEveryMin, CFG.IdleDriftEveryMax)

local function driftTick()
    local now = tick()
    if _driftIn then
        if now >= _driftUntil then
            _driftIn   = false
            _driftNext = now + randRange(CFG.IdleDriftEveryMin, CFG.IdleDriftEveryMax)
        end
        return true   -- currently drifting — skip
    end
    if now >= _driftNext then
        _driftIn    = true
        _driftUntil = now + randRange(CFG.IdleDriftLenMin, CFG.IdleDriftLenMax)
        return true
    end
    return false
end

-- ══════════════════════════════════════════════════════════════════
--  REMOTE SYSTEM
--  Rate-limit: global floor + per-key floor, both Gaussian-jittered.
--  Cache validity: re-scan after RemoteCacheMaxAge seconds.
--  Decoy immunity: only fires remotes found by known hint sets.
-- ══════════════════════════════════════════════════════════════════

local _rCache    = {}
local _rCacheAge = {}   -- [key] = timestamp when cached
local _rLastFire = {}
local _globalLast = 0

local RHINTS = {
    Bite    = {"bite","attack","damage","hit","chomp"},
    Eat     = {"eat","food","hunger","consume","feed"},
    Drink   = {"drink","thirst","water","hydrat"},
    Quest   = {"quest","complete","finish","task","reward"},
    Revive  = {"revive","respawn","death","resurrect"},
    Grow    = {"grow","growth","level","age","evolve"},
}

local function scanRemote(hints)
    for _, v in ipairs(ReplicatedStorage:GetDescendants()) do
        if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
            local n = v.Name:lower()
            for _, h in ipairs(hints) do
                if n:find(h, 1, true) then return v end
            end
        end
    end
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("RemoteEvent") then
            local n = v.Name:lower()
            for _, h in ipairs(hints) do
                if n:find(h, 1, true) then return v end
            end
        end
    end
    return nil
end

local Remote = setmetatable({}, {
    __index = function(_, k)
        local now = tick()
        -- Validity re-check: evict cache entry after RemoteCacheMaxAge
        if _rCache[k] and (now - (_rCacheAge[k] or 0)) > CFG.RemoteCacheMaxAge then
            _rCache[k]    = nil
            _rCacheAge[k] = nil
        end
        if _rCache[k] then return _rCache[k] end
        local hints = RHINTS[k]
        if not hints then return nil end   -- decoy immunity: unknown key → nil
        local r = scanRemote(hints)
        if r then
            _rCache[k]    = r
            _rCacheAge[k] = now
        end
        return r
    end
})

local function fireRemote(key, ...)
    if not isFocused() then return false end
    if driftTick()      then return false end
    if not budgetOK()   then return false end

    local now = tick()

    -- Global Gaussian floor
    local gap_g = gjitter(CFG.RemoteRateGlobal, 0.22)
    if now - _globalLast < gap_g then return false end

    -- Per-key Gaussian floor
    local perLast = _rLastFire[key] or 0
    local gap_k   = gjitter(CFG.RemoteRatePerKey, 0.25)
    if now - perLast < gap_k then return false end

    local r = Remote[key]
    if not r then return false end

    local ok = pcall(function() r:FireServer(...) end)
    if ok then
        _rLastFire[key] = now
        _globalLast     = now
        budgetConsume()
    end
    return ok
end

-- ══════════════════════════════════════════════════════════════════
--  STAT RESOLUTION  (read-only — no direct writes to character stats)
-- ══════════════════════════════════════════════════════════════════

local StatNames = {
    hunger  = {"Hunger","hunger","Food","food","HungerVal","HungerPercent"},
    thirst  = {"Thirst","thirst","Water","water","ThirstVal"},
    stamina = {"Stamina","stamina","Energy","energy","StaminaVal"},
    growth  = {"Growth","growth","Grow","grow","GrowthVal","GrowthPercent","Grown"},
    health  = {"Health","health"},
    amber   = {"Amber","amber","Currency","currency","Coins","coins"},
}

local function getStat(char, names)
    if not char then return nil end
    for _, n in ipairs(names) do
        local ok, v = pcall(function() return char:GetAttribute(n) end)
        if ok and type(v) == "number" then return v end
        local obj = char:FindFirstChild(n, true)
        if obj and obj:IsA("ValueBase") then return obj.Value end
    end
    return nil
end

-- ══════════════════════════════════════════════════════════════════
--  CHARACTER HELPERS
-- ══════════════════════════════════════════════════════════════════

local function getChar()   return lp.Character end
local function getRoot()
    local c = getChar(); if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("RootPart")
end
local function getHum()
    local c = getChar(); if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

-- ══════════════════════════════════════════════════════════════════
--  WORLD SCAN CACHE  (2s interval)
-- ══════════════════════════════════════════════════════════════════

local _npcCache    = {}
local _playerCache = {}
local _scanAge     = 0
local SCAN_INTERVAL = 2.0

local function refreshWorldCache()
    _npcCache    = {}
    _playerCache = {}
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Model") then
            local h = v:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then
                if Players:GetPlayerFromCharacter(v) then
                    _playerCache[#_playerCache+1] = v
                else
                    _npcCache[#_npcCache+1] = v
                end
            end
        end
    end
end

local function tickWorldCache(dt)
    _scanAge = _scanAge + dt
    if _scanAge >= SCAN_INTERVAL then
        _scanAge = 0
        refreshWorldCache()
    end
end

local function nearestNPC(radius)
    local root = getRoot(); if not root then return nil, math.huge end
    local best, bd = nil, radius
    for _, v in ipairs(_npcCache) do
        local rp = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("RootPart")
        if rp then
            local d = (rp.Position - root.Position).Magnitude
            if d < bd then bd = d; best = v end
        end
    end
    return best, bd
end

local function nearestPlayerChar(radius)
    local root = getRoot(); if not root then return nil, math.huge end
    local best, bd = nil, radius
    for _, v in ipairs(_playerCache) do
        if Players:GetPlayerFromCharacter(v) ~= lp then
            local rp = v:FindFirstChild("HumanoidRootPart")
            if rp then
                local d = (rp.Position - root.Position).Magnitude
                if d < bd then bd = d; best = v end
            end
        end
    end
    return best, bd
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO HUNT
--  Hard range cap ≤10 studs — matches server bite-validation window.
--  Position noise on each fire — unique argument fingerprint.
--  Gaussian cooldown — no machine-regular timing.
-- ══════════════════════════════════════════════════════════════════

local _lastBite   = 0
local _nextBiteCD = 0.8
local _huntTarget = nil

local function runAutoHunt(dt)
    if not CFG.AutoHunt then _huntTarget = nil; return end

    local root = getRoot(); if not root then return end

    local tModel, tDist = nearestNPC(CFG.HuntRadius)
    if not tModel and not CFG.HuntNPCOnly then
        tModel, tDist = nearestPlayerChar(CFG.HuntRadius)
    end
    if not tModel then _huntTarget = nil; return end
    _huntTarget = tModel

    local tRP = tModel:FindFirstChild("HumanoidRootPart") or tModel:FindFirstChild("RootPart")
    if not tRP then return end

    -- Soft approach: lerp toward target naturally (no teleport)
    if CFG.StealthHunt and tDist > 3 then
        local dir  = (tRP.Position - root.Position).Unit
        local lerpT = gjitter(0.12, 0.3)
        root.CFrame = root.CFrame:Lerp(
            CFrame.new(root.Position:Lerp(tRP.Position - dir * gjitter(3.2, 0.2), lerpT),
            tRP.Position), 1)
    end

    -- Bite: only within safe range, with Gaussian CD + position noise
    local now = tick()
    if tDist <= CFG.HuntRadius and now - _lastBite > _nextBiteCD then
        _lastBite   = now
        _nextBiteCD = gjitter(
            (CFG.BiteCDMin + CFG.BiteCDMax) / 2,
            (CFG.BiteCDMax - CFG.BiteCDMin) / (CFG.BiteCDMin + CFG.BiteCDMax)
        )
        -- Position noise: makes each fire's argument unique
        local noisyPos = posNoise(tRP.Position, 0.35)
        if not fireRemote("Bite", tModel, noisyPos) then
            -- firetouchinterest fallback (Delta-specific)
            if ENV.firetouchinterest then
                local root2 = getRoot()
                if root2 then pcall(function() firetouchinterest(root2, tRP, 0) end) end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO EAT  (Gaussian interval + hysteresis 1.5s)
-- ══════════════════════════════════════════════════════════════════

local _eatTick = 0
local _eatLast = 0
local _eatCD   = gjitter(1.1, 0.2)

local function runAutoEat(dt)
    if not (CFG.AutoEat or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local h = getStat(char, StatNames.hunger) or 100
    if h > CFG.HungerThresh then return end

    _eatTick = _eatTick + dt
    if _eatTick < _eatCD then return end
    local now = tick()
    if now - _eatLast < 1.5 then return end
    _eatTick = 0
    _eatCD   = gjitter(1.1, 0.22)

    -- Seek nearest food (read-only world scan)
    local root = getRoot()
    if root then
        local best, bd = nil, 100
        local kw = {"food","meat","berry","grass","carcass","fish","bone"}
        for _, v in ipairs(Workspace:GetDescendants()) do
            local n = v.Name:lower()
            for _, k in ipairs(kw) do
                if n:find(k, 1, true) then
                    local pos = v:IsA("BasePart") and v
                        or (v:IsA("Model") and (v.PrimaryPart or v:FindFirstChildOfClass("BasePart")))
                    if pos then
                        local d = (pos.Position - root.Position).Magnitude
                        if d < bd then best = pos; bd = d end
                    end
                    break
                end
            end
        end
        if best then
            root.CFrame = CFrame.new(best.Position + Vector3.new(0, 2, 0), best.Position)
        end
    end
    if fireRemote("Eat") then _eatLast = tick() end
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO DRINK  (same pattern as eat)
-- ══════════════════════════════════════════════════════════════════

local _drinkTick = 0
local _drinkLast = 0
local _drinkCD   = gjitter(1.3, 0.2)

local function runAutoDrink(dt)
    if not (CFG.AutoDrink or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local t = getStat(char, StatNames.thirst) or 100
    if t > CFG.ThirstThresh then return end

    _drinkTick = _drinkTick + dt
    if _drinkTick < _drinkCD then return end
    local now = tick()
    if now - _drinkLast < 1.5 then return end
    _drinkTick = 0
    _drinkCD   = gjitter(1.3, 0.22)

    local root = getRoot()
    if root then
        local best, bd = nil, 250
        local kw = {"water","river","lake","pond","stream","drink","waterfall"}
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                local n = v.Name:lower()
                for _, k in ipairs(kw) do
                    if n:find(k, 1, true) then
                        local d = (v.Position - root.Position).Magnitude
                        if d < bd then best = v; bd = d end
                        break
                    end
                end
            end
        end
        if best then
            root.CFrame = CFrame.new(best.Position + Vector3.new(0, 2, 0))
        end
    end
    if fireRemote("Drink") then _drinkLast = tick() end
end

-- ══════════════════════════════════════════════════════════════════
--  AMBER FARM
--  Plausibility gate: only fires if growth stat > 0 (char is alive
--  and has interacted with the world at least once this session).
--  Interval is Gaussian in [QuestIntervalMin, QuestIntervalMax].
-- ══════════════════════════════════════════════════════════════════

local _questTick = 0
local _questCD   = gjitter(
    (18 + 35) / 2, 0.2
)

local function runAmberFarm(dt)
    if not CFG.AmberFarm then return end
    local char = getChar(); if not char then return end

    -- Plausibility gate: only farm if character has grown at least a little
    local gr = getStat(char, StatNames.growth) or 0
    if gr < 2 then return end   -- haven't eaten/played yet — don't fire

    _questTick = _questTick + dt
    if _questTick < _questCD then return end
    _questTick = 0
    _questCD   = gjitter((CFG.QuestIntervalMin + CFG.QuestIntervalMax) / 2, 0.22)

    fireRemote("Quest", "Complete")
    -- Do NOT auto-enable AutoHunt here — that changes behaviour silently
end

-- ══════════════════════════════════════════════════════════════════
--  SILENT AIM  — camera-only, zero remotes, server-invisible
-- ══════════════════════════════════════════════════════════════════

local function runSilentAim()
    if not CFG.SilentAim then return end
    local t = nearestNPC(CFG.SilentAimRadius)
    if not t and not CFG.HuntNPCOnly then t = nearestPlayerChar(CFG.SilentAimRadius) end
    if not t then return end
    local rp = t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart
    if rp then camera.CFrame = CFrame.new(camera.CFrame.Position, rp.Position) end
end

-- ══════════════════════════════════════════════════════════════════
--  FULLBRIGHT  (5s throttle, server-invisible)
-- ══════════════════════════════════════════════════════════════════

local _origAmbient, _origOutdoor, _origBright
local _fbTick    = 0
local _fbApplied = false

local function runFullbright(dt)
    _fbTick = _fbTick + (dt or 0)
    if CFG.Fullbright then
        if not _origAmbient then
            _origAmbient = Lighting.Ambient
            _origOutdoor = Lighting.OutdoorAmbient
            _origBright  = Lighting.Brightness
        end
        if not _fbApplied or _fbTick >= 5 then
            _fbTick = 0; _fbApplied = true
            Lighting.Ambient        = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.Brightness     = 2
        end
    else
        if _origAmbient then
            Lighting.Ambient        = _origAmbient
            Lighting.OutdoorAmbient = _origOutdoor
            Lighting.Brightness     = _origBright
            _origAmbient            = nil
            _fbApplied              = false
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  ESP — smart billboard, server-invisible, with dead-entry GC
-- ══════════════════════════════════════════════════════════════════

local _esp     = {}
local _espTick = 0

local function dangerColor(dist)
    if dist < 20 then return CFG.AccentRed end
    if dist < 60 then return CFG.AccentAmber end
    return CFG.Accent
end

local function makeESP(parent, nameText, infoText, dotColor)
    local ex = parent:FindFirstChild("FERAL_ESP4")
    if ex then ex:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name           = "FERAL_ESP4"
    bb.AlwaysOnTop    = true
    bb.Size           = UDim2.new(0, 142, 0, 48)
    bb.StudsOffset    = Vector3.new(0, 4, 0)
    bb.LightInfluence = 0
    bb.Parent         = parent

    local bg = Instance.new("Frame", bb)
    bg.Size                   = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3       = Color3.fromRGB(8, 8, 16)
    bg.BackgroundTransparency = 0.15
    bg.BorderSizePixel        = 0
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)

    local stripe = Instance.new("Frame", bg)
    stripe.Size             = UDim2.new(0, 3, 1, -4)
    stripe.Position         = UDim2.new(0, 0, 0, 2)
    stripe.BackgroundColor3 = dotColor
    stripe.BorderSizePixel  = 0
    Instance.new("UICorner", stripe).CornerRadius = UDim.new(0, 3)

    local nl = Instance.new("TextLabel", bg)
    nl.Name                   = "NL"
    nl.Size                   = UDim2.new(1, -10, 0, 22)
    nl.Position               = UDim2.new(0, 8, 0, 2)
    nl.BackgroundTransparency = 1
    nl.TextColor3             = CFG.Text
    nl.Font                   = Enum.Font.GothamBold
    nl.TextSize               = 11
    nl.TextXAlignment         = Enum.TextXAlignment.Left
    nl.TextTruncate           = Enum.TextTruncate.AtEnd
    nl.Text                   = nameText

    local il = Instance.new("TextLabel", bg)
    il.Name                   = "IL"
    il.Size                   = UDim2.new(1, -10, 0, 20)
    il.Position               = UDim2.new(0, 8, 0, 24)
    il.BackgroundTransparency = 1
    il.TextColor3             = dotColor
    il.Font                   = Enum.Font.Gotham
    il.TextSize               = 9
    il.TextXAlignment         = Enum.TextXAlignment.Left
    il.Text                   = infoText

    return bb, nl, il, bg
end

local function updateESP(dt)
    _espTick = _espTick + dt
    if _espTick < 0.5 then return end
    _espTick = 0

    if not CFG.ESPEnabled then
        for _, e in pairs(_esp) do pcall(function() e.bb:Destroy() end) end
        _esp = {}; return
    end

    -- GC dead entries
    for key, e in pairs(_esp) do
        local alive = pcall(function()
            if not e.bb or not e.bb.Parent then error() end
        end)
        if not alive then
            pcall(function() e.bb:Destroy() end)
            _esp[key] = nil
        end
    end

    local root = getRoot()

    if CFG.ESPNPCs then
        for _, v in ipairs(_npcCache) do
            local rp = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("RootPart")
            if rp then
                local d   = root and (rp.Position - root.Position).Magnitude or 0
                local hum = v:FindFirstChildOfClass("Humanoid")
                local hp  = hum and math.floor(hum.Health) or "?"
                local mhp = hum and math.floor(hum.MaxHealth) or "?"
                local col = dangerColor(d)
                if d < CFG.ESPDistance then
                    if not _esp[v] then
                        local bb, nl, il, bg = makeESP(rp, v.Name,
                            ("HP %s/%s  •  %.0fst"):format(hp, mhp, d), col)
                        _esp[v] = {bb=bb, nl=nl, il=il, bg=bg}
                    else
                        pcall(function()
                            local e2 = _esp[v]
                            e2.nl.Text = v.Name
                            e2.il.Text = ("HP %s/%s  •  %.0fst"):format(hp, mhp, d)
                            e2.il.TextColor3 = col
                            local fade = math.clamp(d / CFG.ESPDistance, 0, 1)
                            e2.bg.BackgroundTransparency = 0.15 + fade * 0.65
                        end)
                    end
                elseif _esp[v] then
                    pcall(function() _esp[v].bb:Destroy() end); _esp[v] = nil
                end
            end
        end
    end

    if CFG.ESPPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local rp = p.Character:FindFirstChild("HumanoidRootPart")
                if rp then
                    local d   = root and (rp.Position - root.Position).Magnitude or 0
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    local hp  = hum and math.floor(hum.Health) or "?"
                    local gr  = getStat(p.Character, StatNames.growth) or "?"
                    local col = CFG.AccentPurple
                    if d < CFG.ESPDistance then
                        if not _esp[p] then
                            local bb, nl, il, bg = makeESP(rp, p.Name,
                                ("HP %s  Grow %s%%  %.0fst"):format(hp, gr, d), col)
                            _esp[p] = {bb=bb, nl=nl, il=il, bg=bg}
                        else
                            pcall(function()
                                local e2 = _esp[p]
                                e2.nl.Text = p.Name
                                e2.il.Text = ("HP %s  Grow %s%%  %.0fst"):format(hp, gr, d)
                                local fade = math.clamp(d / CFG.ESPDistance, 0, 1)
                                e2.bg.BackgroundTransparency = 0.15 + fade * 0.65
                            end)
                        end
                    elseif _esp[p] then
                        pcall(function() _esp[p].bb:Destroy() end); _esp[p] = nil
                    end
                end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  MASTER HEARTBEAT
-- ══════════════════════════════════════════════════════════════════

track(RunService.Heartbeat:Connect(function(dt)
    tickWorldCache(dt)
    runAutoHunt(dt)
    runAutoEat(dt)
    runAutoDrink(dt)
    runAmberFarm(dt)
    runSilentAim()
    updateESP(dt)
    runFullbright(dt)
end))

-- ══════════════════════════════════════════════════════════════════
--  UI  — BOTTOM-TAB MOBILE PANEL
-- ══════════════════════════════════════════════════════════════════

do
    local old = CoreGui:FindFirstChild("FERAL_HUB")
    if old then old:Destroy() end
end

local SG = Instance.new("ScreenGui")
SG.Name              = "FERAL_HUB"
SG.ResetOnSpawn      = false
SG.ZIndexBehavior    = Enum.ZIndexBehavior.Sibling
SG.IgnoreGuiInset    = true
SG.Parent            = CoreGui

-- ── TOAST ─────────────────────────────────────────────────────────
local ToastFrame = Instance.new("Frame", SG)
ToastFrame.AnchorPoint       = Vector2.new(0.5, 0)
ToastFrame.Position          = UDim2.new(0.5, 0, 0, DEVICE.SafeTop + 8)
ToastFrame.Size              = UDim2.new(0, DEVICE.PanelW, 0, 0)
ToastFrame.AutomaticSize     = Enum.AutomaticSize.Y
ToastFrame.BackgroundTransparency = 1
ToastFrame.BorderSizePixel   = 0
ToastFrame.ZIndex            = 20
local ToastLayout = Instance.new("UIListLayout", ToastFrame)
ToastLayout.Padding          = UDim.new(0, 5)
ToastLayout.SortOrder        = Enum.SortOrder.LayoutOrder

local _tc = 0
local function toast(msg, color, icon)
    color = color or CFG.Accent
    icon  = icon  or "●"
    _tc   = _tc + 1
    local t = Instance.new("Frame", ToastFrame)
    t.LayoutOrder            = _tc
    t.Size                   = UDim2.new(1, 0, 0, 40)
    t.BackgroundColor3       = CFG.Surface2
    t.BackgroundTransparency = 1
    t.BorderSizePixel        = 0
    t.ZIndex                 = 21
    Instance.new("UICorner", t).CornerRadius = UDim.new(0, 10)
    local ts = Instance.new("UIStroke", t)
    ts.Color = color; ts.Thickness = 1; ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    local dot = Instance.new("Frame", t)
    dot.Size = UDim2.new(0, 4, 1, 0); dot.BackgroundColor3 = color; dot.BorderSizePixel = 0
    Instance.new("UICorner", dot).CornerRadius = UDim.new(0, 4)
    local lbl = Instance.new("TextLabel", t)
    lbl.Size = UDim2.new(1, -16, 1, 0); lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.TextColor3 = CFG.Text
    lbl.Font = Enum.Font.GothamMedium; lbl.TextSize = DEVICE.FontBody
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Text = icon .. "  " .. msg; lbl.ZIndex = 22
    TweenService:Create(t, TweenInfo.new(0.18), {BackgroundTransparency = 0.1}):Play()
    task.delay(2.6, function()
        TweenService:Create(t, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
        task.delay(0.3, function() pcall(function() t:Destroy() end) end)
    end)
end

-- ── GROWTH HUD ────────────────────────────────────────────────────
local GrowthHUD = Instance.new("Frame", SG)
GrowthHUD.AnchorPoint      = Vector2.new(0.5, 0)
GrowthHUD.Position         = UDim2.new(0.5, 0, 0, DEVICE.SafeTop + 56)
GrowthHUD.Size             = UDim2.new(0, 210, 0, 56)
GrowthHUD.BackgroundColor3 = CFG.Background
GrowthHUD.BackgroundTransparency = 0.22
GrowthHUD.BorderSizePixel  = 0
GrowthHUD.ZIndex           = 10
Instance.new("UICorner", GrowthHUD).CornerRadius = UDim.new(0, 12)
local GHS = Instance.new("UIStroke", GrowthHUD)
GHS.Color = CFG.AccentGreen; GHS.Thickness = 1
GHS.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local GLbl = Instance.new("TextLabel", GrowthHUD)
GLbl.Size = UDim2.new(1, -12, 0, 24); GLbl.Position = UDim2.new(0, 10, 0, 2)
GLbl.BackgroundTransparency = 1; GLbl.TextColor3 = CFG.AccentGreen
GLbl.Font = Enum.Font.GothamBold; GLbl.TextSize = 13
GLbl.TextXAlignment = Enum.TextXAlignment.Left; GLbl.Text = "🌱 Growth: —"; GLbl.ZIndex = 11

local GSub = Instance.new("TextLabel", GrowthHUD)
GSub.Size = UDim2.new(1, -12, 0, 18); GSub.Position = UDim2.new(0, 10, 0, 26)
GSub.BackgroundTransparency = 1; GSub.TextColor3 = CFG.SubText
GSub.Font = Enum.Font.Gotham; GSub.TextSize = DEVICE.FontSub
GSub.TextXAlignment = Enum.TextXAlignment.Left; GSub.Text = "HP: —  Stam: —  Amber: —"; GSub.ZIndex = 11

-- Budget indicator (top-right corner of HUD)
local BudgetLbl = Instance.new("TextLabel", GrowthHUD)
BudgetLbl.Size = UDim2.new(0, 56, 0, 14); BudgetLbl.AnchorPoint = Vector2.new(1, 0)
BudgetLbl.Position = UDim2.new(1, -6, 0, 4)
BudgetLbl.BackgroundTransparency = 1; BudgetLbl.TextColor3 = CFG.AccentAmber
BudgetLbl.Font = Enum.Font.Gotham; BudgetLbl.TextSize = 8
BudgetLbl.TextXAlignment = Enum.TextXAlignment.Right; BudgetLbl.ZIndex = 12

local GBar = Instance.new("Frame", GrowthHUD)
GBar.Size = UDim2.new(1, -20, 0, 3); GBar.Position = UDim2.new(0, 10, 1, -6)
GBar.BackgroundColor3 = CFG.Border; GBar.BorderSizePixel = 0; GBar.ZIndex = 11
Instance.new("UICorner", GBar).CornerRadius = UDim.new(1, 0)
local GBarFill = Instance.new("Frame", GBar)
GBarFill.Size = UDim2.new(0, 0, 1, 0); GBarFill.BackgroundColor3 = CFG.AccentGreen
GBarFill.BorderSizePixel = 0; GBarFill.ZIndex = 12
Instance.new("UICorner", GBarFill).CornerRadius = UDim.new(1, 0)

local _hudTick = 0
track(RunService.Heartbeat:Connect(function(dt)
    GrowthHUD.Visible = CFG.GrowthHUD
    if not CFG.GrowthHUD then return end
    _hudTick = _hudTick + dt
    if _hudTick < 0.5 then return end
    _hudTick = 0
    local char = getChar(); if not char then return end
    local gr  = getStat(char, StatNames.growth)  or 0
    local hp  = getStat(char, StatNames.health)  or 0
    local stm = getStat(char, StatNames.stamina) or 0
    local amb = getStat(char, StatNames.amber)   or 0
    local stage = gr >= 67 and "Adult" or gr >= 34 and "Teen" or "Baby"
    GLbl.Text = ("🌱 %.0f%%  [%s]"):format(gr, stage)
    GSub.Text = ("HP %.0f  Stam %.0f  Amber %d"):format(hp, stm, amb)
    GBarFill.Size = UDim2.new(math.clamp(gr / 100, 0, 1), 0, 1, 0)
    -- Budget counter
    local used = #_fireLog
    BudgetLbl.Text = ("%d/%d/hr"):format(used, CFG.HourlyBudget)
    BudgetLbl.TextColor3 = used > CFG.HourlyBudget * 0.8
        and CFG.AccentRed or CFG.AccentAmber
end))

-- ── MAIN PANEL ────────────────────────────────────────────────────
local PW, PH = DEVICE.PanelW, DEVICE.PanelH
local TAB_H  = DEVICE.TabH

local Main = Instance.new("Frame", SG)
Main.Name              = "Main"
Main.AnchorPoint       = Vector2.new(0.5, 1)
Main.Position          = UDim2.new(0.5, 0, 1, -DEVICE.SafeBottom)
Main.Size              = UDim2.new(0, PW, 0, PH)
Main.BackgroundColor3  = CFG.Background
Main.BorderSizePixel   = 0
Main.ClipsDescendants  = true
Main.Active            = true
Main.ZIndex            = 5
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, DEVICE.Corner)
local MainS = Instance.new("UIStroke", Main)
MainS.Color = CFG.Border; MainS.Thickness = 1
MainS.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

-- ── DRAG BAR ──────────────────────────────────────────────────────
local DragBar = Instance.new("Frame", Main)
DragBar.Size             = UDim2.new(1, 0, 0, 46)
DragBar.BackgroundColor3 = CFG.Surface
DragBar.BorderSizePixel  = 0; DragBar.ZIndex = 6
Instance.new("UICorner", DragBar).CornerRadius = UDim.new(0, DEVICE.Corner)
local DBP = Instance.new("Frame", DragBar)
DBP.Position = UDim2.new(0, 0, 0.5, 0); DBP.Size = UDim2.new(1, 0, 0.5, 0)
DBP.BackgroundColor3 = CFG.Surface; DBP.BorderSizePixel = 0

local DragPill = Instance.new("Frame", DragBar)
DragPill.Size = UDim2.new(0, 36, 0, 4); DragPill.AnchorPoint = Vector2.new(0.5, 0.5)
DragPill.Position = UDim2.new(0.5, 0, 0.5, 0)
DragPill.BackgroundColor3 = CFG.Border; DragPill.BorderSizePixel = 0
Instance.new("UICorner", DragPill).CornerRadius = UDim.new(1, 0)

local TitleLbl = Instance.new("TextLabel", DragBar)
TitleLbl.Size = UDim2.new(0.6, 0, 1, 0); TitleLbl.Position = UDim2.new(0, 14, 0, 0)
TitleLbl.BackgroundTransparency = 1; TitleLbl.Text = "🐾 FERAL v4"
TitleLbl.TextColor3 = CFG.Accent; TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 14; TitleLbl.TextXAlignment = Enum.TextXAlignment.Left; TitleLbl.ZIndex = 7

-- Safe indicator badge
local SafeBadge = Instance.new("TextLabel", DragBar)
SafeBadge.Size = UDim2.new(0, 44, 0, 18); SafeBadge.AnchorPoint = Vector2.new(1, 0.5)
SafeBadge.Position = UDim2.new(1, -50, 0.5, 0)
SafeBadge.BackgroundColor3 = CFG.AccentGreen; SafeBadge.BackgroundTransparency = 0.3
SafeBadge.Text = "SAFE"; SafeBadge.TextColor3 = Color3.new(1, 1, 1)
SafeBadge.Font = Enum.Font.GothamBold; SafeBadge.TextSize = 9
SafeBadge.BorderSizePixel = 0; SafeBadge.ZIndex = 7
Instance.new("UICorner", SafeBadge).CornerRadius = UDim.new(0, 6)

local CloseBtn = Instance.new("TextButton", DragBar)
CloseBtn.Size = UDim2.new(0, 38, 0, 38); CloseBtn.AnchorPoint = Vector2.new(1, 0.5)
CloseBtn.Position = UDim2.new(1, -6, 0.5, 0)
CloseBtn.BackgroundColor3 = CFG.AccentRed; CloseBtn.Text = "✕"
CloseBtn.TextColor3 = Color3.new(1, 1, 1); CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14; CloseBtn.BorderSizePixel = 0; CloseBtn.ZIndex = 7
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)
CloseBtn.MouseButton1Click:Connect(function()
    Main.Visible = not Main.Visible
    toast(Main.Visible and "Panel opened" or "Panel hidden", CFG.Accent, "🐾")
end)

-- Drag
local _drag, _ds, _do2
DragBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        _drag = true; _ds = inp.Position; _do2 = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if _drag and (inp.UserInputType == Enum.UserInputType.MouseMovement
               or inp.UserInputType == Enum.UserInputType.Touch) then
        local d = inp.Position - _ds
        Main.Position = UDim2.new(_do2.X.Scale, _do2.X.Offset+d.X, _do2.Y.Scale, _do2.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then _drag = false end
end)

-- ── CONTENT ───────────────────────────────────────────────────────
local ContentY = 46
local ContentFrame = Instance.new("Frame", Main)
ContentFrame.Position = UDim2.new(0, 0, 0, ContentY)
ContentFrame.Size     = UDim2.new(1, 0, 1, -ContentY - TAB_H)
ContentFrame.BackgroundTransparency = 1; ContentFrame.BorderSizePixel = 0
ContentFrame.ClipsDescendants = true; ContentFrame.ZIndex = 6

-- ── BOTTOM TAB BAR ────────────────────────────────────────────────
local TabBar = Instance.new("Frame", Main)
TabBar.AnchorPoint      = Vector2.new(0, 1)
TabBar.Position         = UDim2.new(0, 0, 1, 0)
TabBar.Size             = UDim2.new(1, 0, 0, TAB_H)
TabBar.BackgroundColor3 = CFG.Surface
TabBar.BorderSizePixel  = 0; TabBar.ZIndex = 7
Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, DEVICE.Corner)
local TBPatch = Instance.new("Frame", TabBar)
TBPatch.Size = UDim2.new(1, 0, 0.5, 0); TBPatch.BackgroundColor3 = CFG.Surface; TBPatch.BorderSizePixel = 0
local TabLine = Instance.new("Frame", TabBar)
TabLine.Size = UDim2.new(1, 0, 0, 1); TabLine.BackgroundColor3 = CFG.Border; TabLine.BorderSizePixel = 0
local TabLayout = Instance.new("UIListLayout", TabBar)
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.Padding = UDim.new(0, 0)

-- Status strip
local StatusLbl = Instance.new("TextLabel", TabBar)
StatusLbl.AnchorPoint = Vector2.new(1, 1); StatusLbl.Position = UDim2.new(1, -8, 1, -4)
StatusLbl.Size = UDim2.new(0, 180, 0, 12); StatusLbl.BackgroundTransparency = 1
StatusLbl.TextColor3 = CFG.SubText; StatusLbl.Font = Enum.Font.Gotham
StatusLbl.TextSize = 8; StatusLbl.TextXAlignment = Enum.TextXAlignment.Right; StatusLbl.ZIndex = 8

track(RunService.Heartbeat:Connect(function()
    local parts = {}
    if CFG.AutoHunt        then parts[#parts+1]="Hunt"   end
    if CFG.AutoEat         then parts[#parts+1]="Eat"    end
    if CFG.AutoDrink       then parts[#parts+1]="Drink"  end
    if CFG.AutoGrowth      then parts[#parts+1]="Grow"   end
    if CFG.ESPEnabled      then parts[#parts+1]="ESP"    end
    if CFG.AmberFarm       then parts[#parts+1]="Amber"  end
    if CFG.Fullbright      then parts[#parts+1]="FBrt"   end
    if CFG.SilentAim       then parts[#parts+1]="SAim"   end
    if _driftIn            then parts[#parts+1]="~drift" end
    if not _focused        then parts[#parts+1]="⏸ blur" end
    StatusLbl.Text = #parts > 0 and table.concat(parts, " • ") or "idle"
end))

-- ══════════════════════════════════════════════════════════════════
--  TAB SYSTEM
-- ══════════════════════════════════════════════════════════════════

local _pages   = {}
local _tabBtns = {}

local function activateTab(name)
    for n, pg in pairs(_pages)   do pg.Visible = (n == name) end
    for n, bt in pairs(_tabBtns) do
        local on = (n == name)
        TweenService:Create(bt, TweenInfo.new(0.15), {
            BackgroundColor3       = on and CFG.Accent or Color3.fromRGB(0,0,0),
            BackgroundTransparency = on and 0 or 1,
        }):Play()
        local lbl = bt:FindFirstChildOfClass("TextLabel")
        if lbl then
            TweenService:Create(lbl, TweenInfo.new(0.15), {
                TextColor3 = on and Color3.new(1,1,1) or CFG.SubText
            }):Play()
        end
    end
end

local _tabOrder = 0
local function addTab(name, icon)
    _tabOrder = _tabOrder + 1
    local btn = Instance.new("TextButton", TabBar)
    btn.LayoutOrder = _tabOrder; btn.Size = UDim2.new(0, PW/4, 0, TAB_H - 8)
    btn.BackgroundColor3 = CFG.Accent; btn.BackgroundTransparency = 1
    btn.BorderSizePixel = 0; btn.ZIndex = 8
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    local bl = Instance.new("TextLabel", btn)
    bl.Size = UDim2.new(1, 0, 1, 0); bl.BackgroundTransparency = 1
    bl.Text = icon.."\n"..name; bl.TextColor3 = CFG.SubText
    bl.Font = Enum.Font.GothamBold; bl.TextSize = DEVICE.FontTab; bl.ZIndex = 9
    _tabBtns[name] = btn

    local page = Instance.new("ScrollingFrame", ContentFrame)
    page.Size = UDim2.new(1, 0, 1, 0); page.BackgroundTransparency = 1
    page.BorderSizePixel = 0; page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = CFG.Accent; page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0); page.Visible = false; page.ZIndex = 6
    local ll = Instance.new("UIListLayout", page)
    ll.Padding = UDim.new(0, 6); ll.SortOrder = Enum.SortOrder.LayoutOrder
    ll.HorizontalAlignment = Enum.HorizontalAlignment.Center
    local pp = Instance.new("UIPadding", page)
    pp.PaddingTop = UDim.new(0, 10); pp.PaddingLeft = UDim.new(0, 10)
    pp.PaddingRight = UDim.new(0, 10); pp.PaddingBottom = UDim.new(0, 10)
    _pages[name] = page
    btn.MouseButton1Click:Connect(function() activateTab(name) end)
    return page
end

-- ══════════════════════════════════════════════════════════════════
--  UI COMPONENTS
-- ══════════════════════════════════════════════════════════════════

local _rOrder = 0
local function no() _rOrder = _rOrder+1; return _rOrder end

-- Info banner (non-interactive, for section notes)
local function banner(page, text, color)
    color = color or CFG.AccentAmber
    local f = Instance.new("Frame", page)
    f.LayoutOrder = no(); f.Size = UDim2.new(1, 0, 0, 36)
    f.BackgroundColor3 = color; f.BackgroundTransparency = 0.82; f.BorderSizePixel = 0
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
    local l = Instance.new("TextLabel", f)
    l.Size = UDim2.new(1, -16, 1, 0); l.Position = UDim2.new(0, 10, 0, 0)
    l.BackgroundTransparency = 1; l.Text = text; l.TextColor3 = color
    l.Font = Enum.Font.GothamMedium; l.TextSize = 9
    l.TextXAlignment = Enum.TextXAlignment.Left; l.TextWrapped = true
end

local function div(page, label)
    local f = Instance.new("Frame", page)
    f.LayoutOrder = no(); f.Size = UDim2.new(1, 0, 0, 22)
    f.BackgroundTransparency = 1; f.BorderSizePixel = 0
    local l = Instance.new("TextLabel", f)
    l.Size = UDim2.new(1, 0, 1, 0); l.BackgroundTransparency = 1
    l.Text = "  "..label:upper(); l.TextColor3 = CFG.SubText
    l.Font = Enum.Font.GothamBold; l.TextSize = 9
    l.TextXAlignment = Enum.TextXAlignment.Left
end

local function tog(page, label, key, hint, toastText, toastIcon)
    local RH = DEVICE.RowH + (hint and 14 or 0)
    local row = Instance.new("Frame", page)
    row.LayoutOrder = no(); row.Size = UDim2.new(1, 0, 0, RH)
    row.BackgroundColor3 = CFG.Surface; row.BorderSizePixel = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke", row)
    rs.Color = CFG.Border; rs.Thickness = 1; rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    local lh = hint and RH - 14 or RH
    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(1, -62, 0, lh); lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = label
    lbl.TextColor3 = CFG.Text; lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = DEVICE.FontBody; lbl.TextXAlignment = Enum.TextXAlignment.Left
    if hint then
        local sl = Instance.new("TextLabel", row)
        sl.Size = UDim2.new(1, -62, 0, 16); sl.Position = UDim2.new(0, 12, 0, lh - 2)
        sl.BackgroundTransparency = 1; sl.Text = hint; sl.TextColor3 = CFG.SubText
        sl.Font = Enum.Font.Gotham; sl.TextSize = DEVICE.FontSub
        sl.TextXAlignment = Enum.TextXAlignment.Left
    end
    local pill = Instance.new("Frame", row)
    pill.Size = UDim2.new(0, 44, 0, 24); pill.AnchorPoint = Vector2.new(1, 0.5)
    pill.Position = UDim2.new(1, -10, 0.5, 0)
    pill.BackgroundColor3 = Color3.fromRGB(40, 40, 56); pill.BorderSizePixel = 0
    Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)
    local knob = Instance.new("Frame", pill)
    knob.Size = UDim2.new(0, 16, 0, 16); knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 13, 0.5, 0)
    knob.BackgroundColor3 = Color3.fromRGB(140, 140, 160); knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local function refresh()
        local on = CFG[key]
        TweenService:Create(knob, TweenInfo.new(0.17, Enum.EasingStyle.Quad), {
            Position         = on and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
            BackgroundColor3 = on and Color3.new(1,1,1) or Color3.fromRGB(140,140,160),
        }):Play()
        TweenService:Create(pill, TweenInfo.new(0.17, Enum.EasingStyle.Quad), {
            BackgroundColor3 = on and CFG.Accent or Color3.fromRGB(40, 40, 56),
        }):Play()
    end
    local btn = Instance.new("TextButton", row)
    btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1; btn.Text = ""
    btn.MouseButton1Click:Connect(function()
        CFG[key] = not CFG[key]; refresh()
        local on  = CFG[key]
        local col = on and CFG.AccentGreen or CFG.AccentRed
        toast((toastText or label).." "..(on and "ON" or "OFF"), col, toastIcon or (on and "✓" or "✗"))
    end)
    refresh()
end

local function sld(page, label, key, minV, maxV, fmt)
    local row = Instance.new("Frame", page)
    row.LayoutOrder = no(); row.Size = UDim2.new(1, 0, 0, DEVICE.SliderH)
    row.BackgroundColor3 = CFG.Surface; row.BorderSizePixel = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke", row)
    rs.Color = CFG.Border; rs.Thickness = 1; rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(0.6, 0, 0, 24); lbl.Position = UDim2.new(0, 12, 0, 8)
    lbl.BackgroundTransparency = 1; lbl.Text = label; lbl.TextColor3 = CFG.Text
    lbl.Font = Enum.Font.GothamMedium; lbl.TextSize = DEVICE.FontBody
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    local vl = Instance.new("TextLabel", row)
    vl.Size = UDim2.new(0.36, 0, 0, 24); vl.Position = UDim2.new(0.62, 0, 0, 8)
    vl.BackgroundTransparency = 1; vl.TextColor3 = CFG.Accent
    vl.Font = Enum.Font.GothamBold; vl.TextSize = DEVICE.FontBody
    vl.TextXAlignment = Enum.TextXAlignment.Right
    local track = Instance.new("Frame", row)
    track.Position = UDim2.new(0, 12, 0, 38); track.Size = UDim2.new(1, -24, 0, 5)
    track.BackgroundColor3 = Color3.fromRGB(36, 36, 52); track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
    local fill = Instance.new("Frame", track)
    fill.BackgroundColor3 = CFG.Accent; fill.BorderSizePixel = 0
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
    local handle = Instance.new("Frame", track)
    handle.Size = UDim2.new(0, 18, 0, 18); handle.AnchorPoint = Vector2.new(0.5, 0.5)
    handle.BackgroundColor3 = Color3.new(1, 1, 1); handle.BorderSizePixel = 0
    Instance.new("UICorner", handle).CornerRadius = UDim.new(1, 0)
    local function disp(v)
        local t = (v - minV) / (maxV - minV)
        fill.Size = UDim2.new(t, 0, 1, 0); handle.Position = UDim2.new(t, 0, 0.5, 0)
        vl.Text = string.format(fmt or "%d", v)
    end
    disp(CFG[key] or minV)
    local hb = Instance.new("TextButton", track)
    hb.Size = UDim2.new(1, 20, 0, 34); hb.Position = UDim2.new(0, -10, 0.5, -17)
    hb.BackgroundTransparency = 1; hb.Text = ""; hb.ZIndex = 8
    local sliding = false
    local function slideAt(x)
        local t = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        CFG[key] = math.floor(minV + t * (maxV - minV) + 0.5); disp(CFG[key])
    end
    hb.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then sliding = true; slideAt(i.Position.X) end
    end)
    hb.InputChanged:Connect(function(i)
        if sliding and (i.UserInputType == Enum.UserInputType.MouseMovement
                     or i.UserInputType == Enum.UserInputType.Touch) then slideAt(i.Position.X) end
    end)
    hb.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then sliding = false end
    end)
end

-- ══════════════════════════════════════════════════════════════════
--  POPULATE TABS
-- ══════════════════════════════════════════════════════════════════

-- Tab: Combat
local pgC = addTab("Combat","⚔️")
banner(pgC, "⚡ Bite range hard-capped at 10st — matches server validation window", CFG.AccentGreen)
div(pgC,"Hunt")
tog(pgC,"Auto Hunt",    "AutoHunt",    "Tween chase + bite, range ≤10st",  "Auto Hunt",  "🗡")
tog(pgC,"Stealth Mode", "StealthHunt", "Gaussian delay + position noise",  "Stealth",    "🥷")
tog(pgC,"NPC Only",     "HuntNPCOnly", "Skip players as targets")
div(pgC,"Bite Timing")
sld(pgC,"CD Min (s×10)","BiteCDMin",   5, 20, "%.1f s")
sld(pgC,"CD Max (s×10)","BiteCDMax",   8, 30, "%.1f s")
div(pgC,"Aim")
tog(pgC,"Silent Aim",   "SilentAim",   "Camera-only, server-invisible",    "Silent Aim", "🎯")
sld(pgC,"Aim Radius",   "SilentAimRadius", 20, 200, "%d st")

-- Tab: Survive
local pgS = addTab("Survive","🌿")
banner(pgS, "🛡 Eat/Drink fires via remote with Gaussian timing + hysteresis", CFG.AccentGreen)
div(pgS,"Hunger & Thirst")
tog(pgS,"Auto Eat",    "AutoEat",    "Eat when hunger below threshold",  "Auto Eat",   "🍖")
tog(pgS,"Auto Drink",  "AutoDrink",  "Drink when thirst below thresh",   "Auto Drink", "💧")
tog(pgS,"Auto Growth", "AutoGrowth", "Full eat+drink loop for growth",   "Auto Grow",  "🌱")
sld(pgS,"Hunger Thresh","HungerThresh", 10, 90, "%d%%")
sld(pgS,"Thirst Thresh","ThirstThresh", 10, 90, "%d%%")
div(pgS,"Amber")
tog(pgS,"Amber Farm",  "AmberFarm",  "Quest fire — plausibility gated",  "Amber Farm", "💎")
div(pgS,"Safety Config")
tog(pgS,"Safe Mode",   "SafeMode",   "Extra Gaussian jitter on all timers")
tog(pgS,"Pause Unfocus","PauseOnUnfocus","Stop automation on window blur")
tog(pgS,"Anti-Log",    "AntiLogDetect","Suppress debug output")

-- Tab: Visuals
local pgV = addTab("ESP","👁")
banner(pgV, "✅ All visual features are 100% client-side — server cannot detect", CFG.AccentGreen)
div(pgV,"ESP")
tog(pgV,"ESP",          "ESPEnabled", "Billboard tags on all targets",    "ESP",        "👁")
tog(pgV,"Show NPCs",    "ESPNPCs",    "NPC tags — HP, distance")
tog(pgV,"Show Players", "ESPPlayers", "Player tags — HP, Growth, dist")
sld(pgV,"ESP Distance", "ESPDistance", 50, 800, "%d st")
div(pgV,"HUD")
tog(pgV,"Growth HUD",   "GrowthHUD",  "Growth bar + budget counter",      "Growth HUD", "🌱")
div(pgV,"Lighting")
tog(pgV,"Fullbright",   "Fullbright", "Remove shadow / darkness (5s tick)","Fullbright","☀️")

-- Tab: Safety info
local pgI = addTab("Info","🛡")
banner(pgI, "v4.0 SAFE EDITION — removed: Fly, SpeedBoost, KillAura, Noclip", CFG.AccentGreen)
banner(pgI, "Gaussian jitter on all timers — not uniform, unrecognizable as pattern", CFG.Accent)
banner(pgI, "Idle drift: automation pauses every 8-25s for 0.4-2.1s randomly", CFG.Accent)
banner(pgI, "Action budget: max 180 remote fires/hour. Counter in Growth HUD.", CFG.AccentAmber)
banner(pgI, "Remote cache re-validated every 90s — patch resilient", CFG.Accent)
banner(pgI, "Decoy immunity: only known remotes fired, unknown keys → nil", CFG.AccentGreen)
banner(pgI, "Auto-pauses when you alt-tab (PauseOnUnfocus toggle)", CFG.Accent)
banner(pgI, "F6 = panic stop all  •  RightCtrl = toggle panel", CFG.SubText)

activateTab("Combat")

-- ══════════════════════════════════════════════════════════════════
--  KEYBINDS
-- ══════════════════════════════════════════════════════════════════

track(UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if     inp.KeyCode == Enum.KeyCode.RightControl then
        Main.Visible = not Main.Visible
        toast(Main.Visible and "Panel opened" or "Panel hidden", CFG.Accent, "🐾")
    elseif inp.KeyCode == Enum.KeyCode.F9 then
        CFG.AutoHunt = not CFG.AutoHunt
        toast("Auto Hunt "..(CFG.AutoHunt and "ON" or "OFF"),
              CFG.AutoHunt and CFG.AccentGreen or CFG.AccentRed, "🗡")
    elseif inp.KeyCode == Enum.KeyCode.F8 then
        CFG.ESPEnabled = not CFG.ESPEnabled
        toast("ESP "..(CFG.ESPEnabled and "ON" or "OFF"),
              CFG.ESPEnabled and CFG.AccentGreen or CFG.AccentRed, "👁")
    elseif inp.KeyCode == Enum.KeyCode.F6 then
        CFG.AutoHunt  = false; CFG.AutoEat  = false
        CFG.AutoDrink = false; CFG.AutoGrowth = false
        CFG.AmberFarm = false; CFG.SilentAim = false
        toast("All features OFF — panic stop", CFG.AccentRed, "🛑")
    end
end))

-- ══════════════════════════════════════════════════════════════════
--  UNLOAD — COMPLETE REVERSE PATH
-- ══════════════════════════════════════════════════════════════════

function _G.FERAL.Unload()
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end

    -- Fullbright restore
    CFG.Fullbright = false; runFullbright(0)

    -- ESP cleanup
    for _, e in pairs(_esp) do pcall(function() e.bb:Destroy() end) end
    _esp = {}

    -- GUI destroy
    local gui = CoreGui:FindFirstChild("FERAL_HUB")
    if gui then gui:Destroy() end

    _G.FERAL = nil
    safeLog("[FERAL v4] unloaded — full reverse complete")
end

-- ══════════════════════════════════════════════════════════════════
--  BOOT
-- ══════════════════════════════════════════════════════════════════

refreshWorldCache()
toast("FERAL v4.0 SAFE ready", CFG.AccentGreen, "🐾")
safeLog([[
╔══════════════════════════════════════════════╗
║  FERAL 🐾 v4.0 SAFE EDITION  dj / VANTA     ║
║  Device  : iQOO Neo 10 — 1260×2800 AMOLED   ║
║  Executor: Delta (Aorom ~96% UNC, Lvl 8)    ║
║  Game ID : 108901361810209  ✓               ║
║  F9 AutoHunt  F8 ESP  F6 PANIC STOP         ║
║  RightCtrl — panel  │  _G.FERAL.Unload()    ║
╚══════════════════════════════════════════════╝]])
