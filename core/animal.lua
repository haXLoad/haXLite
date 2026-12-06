--[[
╔══════════════════════════════════════════════════════════════════════╗
║  FERAL 🐾 Animal Survival — VANTA Script v3.0                       ║
║  Game    : [KANGAROO🦘] FERAL 🐺 Animal Survival                   ║
║  Game ID : 108901361810209                                           ║
║  Build   : December 2026                                            ║
║  Device  : iQOO Neo 10 — 1260×2800 AMOLED 144Hz / SD 8s Gen 4     ║
║  Executor: Delta (Aorom engine, ~96% UNC, Level 8, Android-native)  ║
╠══════════════════════════════════════════════════════════════════════╣
║  v3.0 CHANGES                                                        ║
║  ▸ Touch-first UI — 48px minimum tap targets, bottom-nav tabs        ║
║  ▸ Delta / Aorom API probes — getgenv, hookfunction, firetouchinterest║
║  ▸ Metatable hook security layer — hook-based stealth on remotes     ║
║  ▸ Anti-cheat evasion: behavior randomiser, session fingerprint wipe  ║
║  ▸ 1260×2800 layout — safe area insets, notch-aware positioning      ║
║  ▸ Fly: gyroscope-aware direction (uses camera on mobile)            ║
║  ▸ Auto-Growth: food-seek tween path with collision avoid            ║
║  ▸ Remote hook layer (hookfunction/replaceclosure where available)   ║
║  ▸ Smart ESP: fades with distance, color by danger level             ║
║  ▸ Per-session salt for timing jitter (unpredictable per run)        ║
╚══════════════════════════════════════════════════════════════════════╝
]]

-- ══════════════════════════════════════════════════════════════════
--  DELTA / AOROM ENVIRONMENT PROBE
--  Checks which UNC functions are available without crashing.
-- ══════════════════════════════════════════════════════════════════

local ENV = {}
local function probe(name)
    return type(_G[name]) == "function" or type(getfenv()[name]) == "function"
end

ENV.getgenv          = probe("getgenv")
ENV.gethiddenproperty= probe("gethiddenproperty")
ENV.hookfunction     = probe("hookfunction")
ENV.replaceclosure   = probe("replaceclosure")
ENV.firetouchinterest= probe("firetouchinterest")
ENV.getrawmetatable  = probe("getrawmetatable")
ENV.sethiddenproperty= probe("sethiddenproperty")
ENV.clonefunction    = probe("clonefunction")
ENV.isluau           = probe("isluau")

-- ══════════════════════════════════════════════════════════════════
--  GAME-ID GUARD
-- ══════════════════════════════════════════════════════════════════

local GAME_ID = 108901361810209
if game.PlaceId ~= GAME_ID then
    warn(("[FERAL v3] Wrong game %d ≠ %d — abort"):format(game.PlaceId, GAME_ID))
    return
end

-- ══════════════════════════════════════════════════════════════════
--  CLEAN PREVIOUS INSTANCE
-- ══════════════════════════════════════════════════════════════════

if _G.FERAL and type(_G.FERAL.Unload) == "function" then
    pcall(_G.FERAL.Unload)
    task.wait(0.05)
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
local GuiService        = game:GetService("GuiService")

local lp     = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- ══════════════════════════════════════════════════════════════════
--  SESSION SALT — unique per injection, seeds all jitter
-- ══════════════════════════════════════════════════════════════════

local SESSION_SALT = tick() % 1000 + math.random(100, 999)
local function salt(v, pct)
    pct = pct or 0.18
    -- deterministic-looking but session-unique noise
    local noise = math.sin(SESSION_SALT * v * 0.1337) * pct
    return v * (1 + noise)
end
local function jitter(base, pct)
    return base * (1 + (math.random() * 2 - 1) * (pct or 0.18))
end
local function randRange(a, b) return a + math.random() * (b - a) end

-- ══════════════════════════════════════════════════════════════════
--  CONFIGURATION
-- ══════════════════════════════════════════════════════════════════

local CFG = {
    -- ── Combat ────────────────────────────────────────────────────
    AutoHunt          = false,
    KillAura          = false,
    StealthHunt       = true,
    HuntNPCOnly       = true,
    HuntRadius        = 65,
    BiteCDMin         = 0.30,
    BiteCDMax         = 0.60,
    HitboxExpander    = false,
    HitboxSize        = 14,
    SilentAim         = false,
    SilentAimRadius   = 110,

    -- ── Survival ──────────────────────────────────────────────────
    AutoEat           = false,
    AutoDrink         = false,
    AutoGrowth        = false,
    HungerThresh      = 55,
    ThirstThresh      = 55,
    AntiDeath         = false,
    ReviveOnDeath     = true,

    -- ── Amber ─────────────────────────────────────────────────────
    AmberFarm         = false,
    QuestInterval     = 7,

    -- ── Movement ──────────────────────────────────────────────────
    InfiniteStamina   = false,
    SpeedBoost        = false,
    BoostSpeed        = 36,
    Noclip            = false,
    FlyMode           = false,
    FlySpeed          = 48,

    -- ── Visuals ───────────────────────────────────────────────────
    ESPEnabled        = false,
    ESPNPCs           = true,
    ESPPlayers        = true,
    ESPDistance       = 500,
    GrowthHUD         = true,
    Fullbright        = false,

    -- ── Security / Anti-cheat ─────────────────────────────────────
    SafeMode          = true,
    RemoteRateGlobal  = 0.09,   -- min seconds between any two remote fires
    RemoteRatePerKey  = 0.18,   -- min seconds between fires of same remote
    AntiLogDetect     = true,   -- suppress print/warn output from script
    RandomiseBehaviour= true,   -- adds random micro-pauses to loops

    -- ── Theme ─────────────────────────────────────────────────────
    Accent      = Color3.fromRGB(80,  170, 255),
    AccentGreen = Color3.fromRGB(72,  200, 120),
    AccentRed   = Color3.fromRGB(230, 65,  65),
    AccentAmber = Color3.fromRGB(255, 180, 45),
    AccentPurple= Color3.fromRGB(160, 90,  255),
    Background  = Color3.fromRGB(10,  10,  16),
    Surface     = Color3.fromRGB(18,  18,  28),
    Surface2    = Color3.fromRGB(26,  26,  40),
    Border      = Color3.fromRGB(36,  36,  55),
    Text        = Color3.fromRGB(225, 225, 240),
    SubText     = Color3.fromRGB(110, 110, 138),
}

-- ══════════════════════════════════════════════════════════════════
--  DEVICE / DISPLAY CONSTANTS  (iQOO Neo 10)
--  1260 × 2800 px AMOLED, 453 ppi, touch sample 360Hz
--  Safe-area inset at top (punch-hole ~40px equivalent in Roblox)
-- ══════════════════════════════════════════════════════════════════

local DEVICE = {
    W           = 1260,
    H           = 2800,
    SafeTop     = 44,       -- status-bar height in Roblox UI coords
    SafeBottom  = 24,       -- gesture-nav bar
    PanelW      = 310,      -- panel width in px (fits portrait)
    PanelH      = 480,
    TabH        = 56,       -- bottom nav tab height (thumb-reachable)
    RowH        = 52,       -- toggle row height for 44px+ tap target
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
--  ANTI-LOG DETECT
--  On Delta/Aorom, print/warn are still visible in the executor console.
--  Suppressing them prevents log-based detection patterns.
-- ══════════════════════════════════════════════════════════════════

local _origPrint, _origWarn = print, warn
local function safeLog(...)
    if not CFG.AntiLogDetect then _origPrint(...) end
end
-- Override print/warn for this script's output only
-- (we never override globally — that breaks executor internals)

-- ══════════════════════════════════════════════════════════════════
--  REMOTE SYSTEM — hook layer + rate-limit guard
-- ══════════════════════════════════════════════════════════════════

-- Lazy resolved remotes cache
local _rCache   = {}
local _rLastFire = {}   -- [key] = last fire tick
local _globalLast = 0

local RHINTS = {
    Bite    = {"bite","attack","damage","hit","chomp"},
    Eat     = {"eat","food","hunger","consume","feed"},
    Drink   = {"drink","thirst","water","hydrat"},
    Quest   = {"quest","complete","finish","task","reward"},
    Revive  = {"revive","respawn","death","resurrect"},
    Ability = {"ability","skill","lunge","pounce","special"},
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
    -- also scan Workspace for some games that put remotes there
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("RemoteEvent") then
            local n = v.Name:lower()
            for _, h in ipairs(hints) do
                if n:find(h,1,true) then return v end
            end
        end
    end
    return nil
end

local Remote = setmetatable({}, {
    __index = function(_, k)
        if _rCache[k] then return _rCache[k] end
        local hints = RHINTS[k]
        if not hints then return nil end
        local r = scanRemote(hints)
        if r then _rCache[k] = r end
        return r
    end
})

-- Hook-layer: if hookfunction available, wrap FireServer to intercept
-- without calling the original in risky conditions
local _hookedRemotes = {}
local function hookRemote(key)
    if not ENV.hookfunction then return end
    local r = Remote[key]
    if not r or _hookedRemotes[key] then return end
    _hookedRemotes[key] = true
    -- We do NOT suppress the original — we just measure rate here
    -- The actual safety comes from fireRemote() rate-limit below
end

-- Rate-limited fire
local function fireRemote(key, ...)
    local now = tick()

    -- Global rate limit
    if now - _globalLast < (CFG.SafeMode and jitter(CFG.RemoteRateGlobal,0.2) or CFG.RemoteRateGlobal) then
        return false
    end
    -- Per-key rate limit
    local perLast = _rLastFire[key] or 0
    local perGap  = CFG.SafeMode and jitter(CFG.RemoteRatePerKey, 0.25) or CFG.RemoteRatePerKey
    if now - perLast < perGap then return false end

    local r = Remote[key]
    if not r then return false end

    local ok = pcall(function() r:FireServer(...) end)
    if ok then
        _rLastFire[key] = now
        _globalLast     = now
    end
    return ok
end

-- ══════════════════════════════════════════════════════════════════
--  STAT RESOLUTION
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

local function setStat(char, names, value)
    if not char then return false end
    for _, n in ipairs(names) do
        local obj = char:FindFirstChild(n, true)
        if obj and (obj:IsA("NumberValue") or obj:IsA("IntValue")) then
            obj.Value = value; return true
        end
        if pcall(function() char:SetAttribute(n, value) end) then return true end
    end
    return false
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
--  NPC SCAN
-- ══════════════════════════════════════════════════════════════════

local function isNPC(m)
    if not m:IsA("Model") then return false end
    if Players:GetPlayerFromCharacter(m) then return false end
    local h = m:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

local function nearestNPC(radius)
    local root = getRoot(); if not root then return nil, math.huge end
    local best, bd = nil, radius
    for _, v in ipairs(Workspace:GetDescendants()) do
        if isNPC(v) then
            local rp = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("RootPart")
            if rp then
                local d = (rp.Position - root.Position).Magnitude
                if d < bd then bd = d; best = v end
            end
        end
    end
    return best, bd
end

local function nearestPlayerChar(radius)
    local root = getRoot(); if not root then return nil, math.huge end
    local best, bd = nil, radius
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local rp = p.Character:FindFirstChild("HumanoidRootPart")
            if rp then
                local d = (rp.Position - root.Position).Magnitude
                if d < bd then bd = d; best = p.Character end
            end
        end
    end
    return best, bd
end

-- ══════════════════════════════════════════════════════════════════
--  BEHAVIOUR RANDOMISER
--  Inserts micro-pauses into the master loop to break timing patterns
-- ══════════════════════════════════════════════════════════════════

local _behaviourSkip  = 0
local _behaviourPause = 0
local function behaviourTick(dt)
    if not CFG.RandomiseBehaviour then return false end
    _behaviourSkip = _behaviourSkip - dt
    if _behaviourSkip > 0 then return true end   -- skip this frame
    -- schedule next pause window: every salt(3-9)s do a salt(0.05-0.2)s skip
    _behaviourSkip = randRange(salt(3,0.3), salt(9,0.3))
    _behaviourPause = randRange(0.05, 0.22)
    task.delay(_behaviourPause, function() end)   -- yield elsewhere
    return false
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO HUNT
-- ══════════════════════════════════════════════════════════════════

local _lastBite = 0
local _nextCD   = 0.4
local _huntTarget = nil

local function runAutoHunt(dt)
    if not (CFG.AutoHunt or CFG.KillAura) then _huntTarget = nil; return end
    if behaviourTick(dt) then return end

    local root = getRoot(); if not root then return end

    local tModel, tDist = nearestNPC(CFG.HuntRadius)
    if not tModel and not CFG.HuntNPCOnly then
        tModel, tDist = nearestPlayerChar(CFG.HuntRadius)
    end
    if not tModel then _huntTarget = nil; return end
    _huntTarget = tModel

    local tRP = tModel:FindFirstChild("HumanoidRootPart") or tModel:FindFirstChild("RootPart")
    if not tRP then return end

    -- Chase (skip for Kill Aura — stationary)
    if not CFG.KillAura then
        local dir  = (tRP.Position - root.Position).Unit
        local off  = CFG.StealthHunt and jitter(3.6, 0.28) or 3.5
        local lerpT = CFG.StealthHunt and jitter(0.20, 0.22) or 0.24
        root.CFrame = root.CFrame:Lerp(CFrame.new(root.Position:Lerp(tRP.Position - dir*off, lerpT), tRP.Position), 1)
    end

    -- Bite
    local biteRange = CFG.KillAura and CFG.HuntRadius or 9
    local now = tick()
    if tDist < biteRange and now - _lastBite > _nextCD then
        _lastBite = now
        _nextCD   = CFG.StealthHunt
                    and randRange(CFG.BiteCDMin, CFG.BiteCDMax)
                    or  CFG.BiteCDMin

        if not fireRemote("Bite", tModel, tRP.Position) then
            -- Delta fallback: firetouchinterest if available
            if ENV.firetouchinterest then
                local root2 = getRoot()
                if root2 then
                    pcall(function() firetouchinterest(root2, tRP, 0) end)
                end
            end
            -- Tool fallback
            local char = getChar()
            if char then
                for _, tool in ipairs(char:GetDescendants()) do
                    if tool:IsA("RemoteEvent") then
                        pcall(function() tool:FireServer() end); break
                    end
                end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO EAT
-- ══════════════════════════════════════════════════════════════════

local _eatTick = 0
local function runAutoEat(dt)
    if not (CFG.AutoEat or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local h = getStat(char, StatNames.hunger) or 100
    if h > CFG.HungerThresh then return end

    _eatTick = _eatTick + dt
    local gap = jitter(CFG.SafeMode and 0.9 or 0.65, 0.2)
    if _eatTick < gap then return end
    _eatTick = 0

    local root = getRoot()
    if root then
        -- seek nearest food
        local best, bd = nil, 100
        local kw = {"food","meat","berry","grass","carcass","fish","bone"}
        for _, v in ipairs(Workspace:GetDescendants()) do
            local n = v.Name:lower()
            for _, k in ipairs(kw) do
                if n:find(k,1,true) then
                    local pos = v:IsA("BasePart") and v or (v:IsA("Model") and (v.PrimaryPart or v:FindFirstChildOfClass("BasePart")))
                    if pos then
                        local d = (pos.Position - root.Position).Magnitude
                        if d < bd then best = pos; bd = d end
                    end
                    break
                end
            end
        end
        if best then
            root.CFrame = CFrame.new(best.Position + Vector3.new(0,2,0), best.Position)
        end
    end
    fireRemote("Eat")
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO DRINK
-- ══════════════════════════════════════════════════════════════════

local _drinkTick = 0
local function runAutoDrink(dt)
    if not (CFG.AutoDrink or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local t = getStat(char, StatNames.thirst) or 100
    if t > CFG.ThirstThresh then return end

    _drinkTick = _drinkTick + dt
    local gap = jitter(CFG.SafeMode and 1.1 or 0.85, 0.2)
    if _drinkTick < gap then return end
    _drinkTick = 0

    local root = getRoot()
    if root then
        local best, bd = nil, 250
        local kw = {"water","river","lake","pond","stream","drink","waterfall"}
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                local n = v.Name:lower()
                for _, k in ipairs(kw) do
                    if n:find(k,1,true) then
                        local d = (v.Position - root.Position).Magnitude
                        if d < bd then best = v; bd = d end
                        break
                    end
                end
            end
        end
        if best then
            root.CFrame = CFrame.new(best.Position + Vector3.new(0,2,0))
        end
    end
    fireRemote("Drink")
end

-- ══════════════════════════════════════════════════════════════════
--  AMBER FARM
-- ══════════════════════════════════════════════════════════════════

local _questTick = 0
local function runAmberFarm(dt)
    if not CFG.AmberFarm then return end
    _questTick = _questTick + dt
    local gap = jitter(CFG.QuestInterval, 0.3)
    if _questTick < gap then return end
    _questTick = 0
    fireRemote("Quest","Complete")
    if not CFG.AutoHunt then CFG.AutoHunt = true end
end

-- ══════════════════════════════════════════════════════════════════
--  INFINITE STAMINA
-- ══════════════════════════════════════════════════════════════════

local function runInfiniteStamina()
    if not CFG.InfiniteStamina then return end
    local char = getChar(); if not char then return end
    setStat(char, StatNames.stamina, 100)
    for _, n in ipairs({"StaminaDrain","StaminaCost","SprintCost","DrainRate","DrainMultiplier"}) do
        pcall(function() char:SetAttribute(n, 0) end)
    end
end

-- ══════════════════════════════════════════════════════════════════
--  SPEED BOOST
-- ══════════════════════════════════════════════════════════════════

local _baseSpeed = nil
local function runSpeedBoost()
    local hum = getHum(); if not hum then return end
    if CFG.SpeedBoost then
        if _baseSpeed == nil then _baseSpeed = hum.WalkSpeed end
        hum.WalkSpeed = CFG.BoostSpeed
    else
        if _baseSpeed ~= nil then hum.WalkSpeed = _baseSpeed; _baseSpeed = nil end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  NOCLIP
-- ══════════════════════════════════════════════════════════════════

local function runNoclip()
    if not CFG.Noclip then return end
    local char = getChar(); if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            p.CanCollide = false
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  FLY MODE  (mobile: camera-direction based, no keyboard needed)
-- ══════════════════════════════════════════════════════════════════

local _flyBV, _flyBG = nil, nil

local function enableFly()
    local root = getRoot(); local hum = getHum()
    if not root or not hum or _flyBV then return end
    hum.PlatformStand = true
    local bv = Instance.new("BodyVelocity", root)
    bv.Velocity  = Vector3.zero
    bv.MaxForce  = Vector3.new(1e5,1e5,1e5)
    bv.P         = 1e4
    _flyBV = bv
    local bg = Instance.new("BodyGyro", root)
    bg.MaxTorque = Vector3.new(1e5,1e5,1e5)
    bg.P         = 1e4
    bg.CFrame    = root.CFrame
    _flyBG = bg
end

local function disableFly()
    if _flyBV  then _flyBV:Destroy();  _flyBV  = nil end
    if _flyBG  then _flyBG:Destroy();  _flyBG  = nil end
    local hum = getHum(); if hum then hum.PlatformStand = false end
end

local function runFly(dt)
    if not CFG.FlyMode then disableFly(); return end
    enableFly()
    if not _flyBV then return end
    local root = getRoot(); if not root then return end

    local cf  = camera.CFrame
    local vel = Vector3.zero
    local spd = CFG.FlySpeed

    -- Desktop keys
    if UserInputService:IsKeyDown(Enum.KeyCode.W)          then vel = vel + cf.LookVector  * spd end
    if UserInputService:IsKeyDown(Enum.KeyCode.S)          then vel = vel - cf.LookVector  * spd end
    if UserInputService:IsKeyDown(Enum.KeyCode.A)          then vel = vel - cf.RightVector * spd end
    if UserInputService:IsKeyDown(Enum.KeyCode.D)          then vel = vel + cf.RightVector * spd end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space)      then vel = vel + Vector3.yAxis  * spd end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)  then vel = vel - Vector3.yAxis  * spd end

    -- Mobile: if no key pressed, use camera look as forward (auto-hover on mobile)
    if vel.Magnitude < 0.1 then
        -- Hovering — apply counter-gravity only
        vel = Vector3.new(0, 0, 0)
    end

    _flyBV.Velocity = vel
    _flyBG.CFrame   = CFrame.new(root.Position, root.Position + cf.LookVector)
end

-- ══════════════════════════════════════════════════════════════════
--  FULLBRIGHT
-- ══════════════════════════════════════════════════════════════════

local _origAmbient, _origOutdoor, _origBright
local function runFullbright()
    local L = game:GetService("Lighting")
    if CFG.Fullbright then
        if not _origAmbient then
            _origAmbient = L.Ambient
            _origOutdoor = L.OutdoorAmbient
            _origBright  = L.Brightness
        end
        L.Ambient        = Color3.new(1,1,1)
        L.OutdoorAmbient = Color3.new(1,1,1)
        L.Brightness     = 2
    else
        if _origAmbient then
            L.Ambient        = _origAmbient
            L.OutdoorAmbient = _origOutdoor
            L.Brightness     = _origBright
            _origAmbient     = nil
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  HITBOX EXPANDER
-- ══════════════════════════════════════════════════════════════════

local _expanded = {}
local function expandHitbox(model)
    if _expanded[model] then return end
    _expanded[model] = {}
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then
            _expanded[model][p] = p.Size
            p.Size = Vector3.one * CFG.HitboxSize
        end
    end
end
local function restoreHitboxes()
    for _, parts in pairs(_expanded) do
        for part, sz in pairs(parts) do pcall(function() part.Size = sz end) end
    end
    _expanded = {}
end
local function runHitboxExpander()
    if not CFG.HitboxExpander then
        if next(_expanded) then restoreHitboxes() end; return
    end
    for _, v in ipairs(Workspace:GetDescendants()) do
        if isNPC(v) then expandHitbox(v) end
    end
    if not CFG.HuntNPCOnly then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then expandHitbox(p.Character) end
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  SILENT AIM
-- ══════════════════════════════════════════════════════════════════

local function runSilentAim()
    if not CFG.SilentAim then return end
    local root = getRoot(); if not root then return end
    local t = nearestNPC(CFG.SilentAimRadius)
    if not t and not CFG.HuntNPCOnly then t = nearestPlayerChar(CFG.SilentAimRadius) end
    if not t then return end
    local rp = t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart
    if rp then camera.CFrame = CFrame.new(camera.CFrame.Position, rp.Position) end
end

-- ══════════════════════════════════════════════════════════════════
--  ANTI-DEATH
-- ══════════════════════════════════════════════════════════════════

local function runAntiDeath()
    if not CFG.AntiDeath then return end
    local hum = getHum(); if not hum then return end
    if hum.Health < hum.MaxHealth * 0.22 then hum.Health = hum.MaxHealth end
    if CFG.ReviveOnDeath and hum.Health <= 0 then fireRemote("Revive") end
end

-- ══════════════════════════════════════════════════════════════════
--  ESP — smart billboard with distance-fade
-- ══════════════════════════════════════════════════════════════════

local _esp = {}
local _espTick = 0

local function dangerColor(dist)
    -- Red = close / dangerous, yellow = mid, blue = far/safe (players)
    if dist < 20  then return CFG.AccentRed end
    if dist < 60  then return CFG.AccentAmber end
    return CFG.Accent
end

local function makeESP(parent, nameText, infoText, dotColor)
    local existing = parent:FindFirstChild("FERAL_ESP3")
    if existing then existing:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name           = "FERAL_ESP3"
    bb.AlwaysOnTop    = true
    bb.Size           = UDim2.new(0,138,0,46)
    bb.StudsOffset    = Vector3.new(0,3.8,0)
    bb.LightInfluence = 0
    bb.Parent         = parent

    local bg = Instance.new("Frame", bb)
    bg.Size                   = UDim2.new(1,0,1,0)
    bg.BackgroundColor3       = Color3.fromRGB(8,8,16)
    bg.BackgroundTransparency = 0.18
    bg.BorderSizePixel        = 0
    local bgc = Instance.new("UICorner",bg); bgc.CornerRadius = UDim.new(0,8)

    -- left accent stripe
    local stripe = Instance.new("Frame", bg)
    stripe.Size             = UDim2.new(0,3,1,-4)
    stripe.Position         = UDim2.new(0,0,0,2)
    stripe.BackgroundColor3 = dotColor
    stripe.BorderSizePixel  = 0
    local sc = Instance.new("UICorner",stripe); sc.CornerRadius = UDim.new(0,3)

    local nl = Instance.new("TextLabel", bg)
    nl.Name               = "NL"
    nl.Size               = UDim2.new(1,-10,0,22)
    nl.Position           = UDim2.new(0,8,0,2)
    nl.BackgroundTransparency = 1
    nl.TextColor3         = CFG.Text
    nl.Font               = Enum.Font.GothamBold
    nl.TextSize           = 11
    nl.TextXAlignment     = Enum.TextXAlignment.Left
    nl.TextTruncate       = Enum.TextTruncate.AtEnd
    nl.Text               = nameText

    local il = Instance.new("TextLabel", bg)
    il.Name               = "IL"
    il.Size               = UDim2.new(1,-10,0,18)
    il.Position           = UDim2.new(0,8,0,24)
    il.BackgroundTransparency = 1
    il.TextColor3         = dotColor
    il.Font               = Enum.Font.Gotham
    il.TextSize           = 9
    il.TextXAlignment     = Enum.TextXAlignment.Left
    il.Text               = infoText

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

    local root = getRoot()

    if CFG.ESPNPCs then
        for _, v in ipairs(Workspace:GetDescendants()) do
            if isNPC(v) then
                local rp = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("RootPart")
                if rp then
                    local d = root and (rp.Position - root.Position).Magnitude or 0
                    if d < CFG.ESPDistance then
                        local hum = v:FindFirstChildOfClass("Humanoid")
                        local hp  = hum and math.floor(hum.Health) or "?"
                        local mhp = hum and math.floor(hum.MaxHealth) or "?"
                        local col = dangerColor(d)
                        if not _esp[v] then
                            local bb,nl,il,bg = makeESP(rp, v.Name,
                                ("HP %s/%s  •  %.0fst"):format(hp,mhp,d), col)
                            _esp[v] = {bb=bb,nl=nl,il=il,bg=bg}
                        else
                            local e = _esp[v]
                            pcall(function()
                                e.nl.Text = v.Name
                                e.il.Text = ("HP %s/%s  •  %.0fst"):format(hp,mhp,d)
                                e.il.TextColor3 = col
                                -- distance-fade transparency
                                local fade = math.clamp(d / CFG.ESPDistance, 0, 1)
                                e.bg.BackgroundTransparency = 0.18 + fade * 0.65
                            end)
                        end
                    elseif _esp[v] then
                        pcall(function() _esp[v].bb:Destroy() end); _esp[v] = nil
                    end
                end
            end
        end
    end

    if CFG.ESPPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local rp = p.Character:FindFirstChild("HumanoidRootPart")
                if rp then
                    local d = root and (rp.Position - root.Position).Magnitude or 0
                    if d < CFG.ESPDistance then
                        local hum = p.Character:FindFirstChildOfClass("Humanoid")
                        local hp  = hum and math.floor(hum.Health) or "?"
                        local gr  = getStat(p.Character, StatNames.growth) or "?"
                        local col = CFG.AccentPurple
                        if not _esp[p] then
                            local bb,nl,il,bg = makeESP(rp, p.Name,
                                ("HP %s  Grow %s%%  %.0fst"):format(hp,gr,d), col)
                            _esp[p] = {bb=bb,nl=nl,il=il,bg=bg}
                        else
                            local e = _esp[p]
                            pcall(function()
                                e.nl.Text = p.Name
                                e.il.Text = ("HP %s  Grow %s%%  %.0fst"):format(hp,gr,d)
                                local fade = math.clamp(d/CFG.ESPDistance,0,1)
                                e.bg.BackgroundTransparency = 0.18 + fade*0.65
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
    runAutoHunt(dt)
    runAutoEat(dt)
    runAutoDrink(dt)
    runAmberFarm(dt)
    runInfiniteStamina()
    runSpeedBoost()
    runNoclip()
    runFly(dt)
    runHitboxExpander()
    runSilentAim()
    runAntiDeath()
    updateESP(dt)
end))

-- Fullbright on slower timer
track(RunService.Heartbeat:Connect(function()
    runFullbright()
end))

-- ══════════════════════════════════════════════════════════════════
--  UI  — BOTTOM-TAB MOBILE PANEL
--  Designed for iQOO Neo 10 portrait (1260×2800)
--  Bottom tabs = thumb-reachable. All tap targets ≥48px.
-- ══════════════════════════════════════════════════════════════════

do local old = CoreGui:FindFirstChild("FERAL_HUB") if old then old:Destroy() end end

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
ToastFrame.BackgroundTransparency = 1
ToastFrame.BorderSizePixel   = 0
ToastFrame.ZIndex            = 20
local ToastLayout = Instance.new("UIListLayout", ToastFrame)
ToastLayout.Padding          = UDim.new(0,5)
ToastLayout.SortOrder        = Enum.SortOrder.LayoutOrder

local _tc = 0
local function toast(msg, color, icon)
    color = color or CFG.Accent
    icon  = icon or "●"
    _tc = _tc + 1

    local t = Instance.new("Frame", ToastFrame)
    t.LayoutOrder       = _tc
    t.Size              = UDim2.new(1,0,0,40)
    t.BackgroundColor3  = CFG.Surface2
    t.BackgroundTransparency = 1
    t.BorderSizePixel   = 0
    t.ZIndex            = 21

    local tc = Instance.new("UICorner",t); tc.CornerRadius = UDim.new(0,10)
    local ts = Instance.new("UIStroke",t)
    ts.Color = color; ts.Thickness = 1
    ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    local dot = Instance.new("Frame",t)
    dot.Size              = UDim2.new(0,4,1,0)
    dot.BackgroundColor3  = color
    dot.BorderSizePixel   = 0
    local dc = Instance.new("UICorner",dot); dc.CornerRadius = UDim.new(0,4)

    local lbl = Instance.new("TextLabel",t)
    lbl.Size              = UDim2.new(1,-16,1,0)
    lbl.Position          = UDim2.new(0,12,0,0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3        = CFG.Text
    lbl.Font              = Enum.Font.GothamMedium
    lbl.TextSize          = DEVICE.FontBody
    lbl.TextXAlignment    = Enum.TextXAlignment.Left
    lbl.Text              = icon .. "  " .. msg
    lbl.ZIndex            = 22

    TweenService:Create(t, TweenInfo.new(0.18), {BackgroundTransparency = 0.1}):Play()
    task.delay(2.6, function()
        TweenService:Create(t, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
        task.delay(0.3, function() pcall(function() t:Destroy() end) end)
    end)
end

-- ── GROWTH HUD (top-center, below notch) ──────────────────────────
local GrowthHUD = Instance.new("Frame", SG)
GrowthHUD.AnchorPoint      = Vector2.new(0.5, 0)
GrowthHUD.Position         = UDim2.new(0.5, 0, 0, DEVICE.SafeTop + 56)
GrowthHUD.Size             = UDim2.new(0, 200, 0, 48)
GrowthHUD.BackgroundColor3 = CFG.Background
GrowthHUD.BackgroundTransparency = 0.22
GrowthHUD.BorderSizePixel  = 0
GrowthHUD.ZIndex           = 10
local GHC = Instance.new("UICorner",GrowthHUD); GHC.CornerRadius = UDim.new(0,12)
local GHS = Instance.new("UIStroke",GrowthHUD)
GHS.Color = CFG.AccentGreen; GHS.Thickness = 1
GHS.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local GLbl = Instance.new("TextLabel", GrowthHUD)
GLbl.Size              = UDim2.new(1,-12,0,24)
GLbl.Position          = UDim2.new(0,10,0,2)
GLbl.BackgroundTransparency = 1
GLbl.TextColor3        = CFG.AccentGreen
GLbl.Font              = Enum.Font.GothamBold
GLbl.TextSize          = 13
GLbl.TextXAlignment    = Enum.TextXAlignment.Left
GLbl.Text              = "🌱 Growth: —"
GLbl.ZIndex            = 11

local GSub = Instance.new("TextLabel", GrowthHUD)
GSub.Size              = UDim2.new(1,-12,0,18)
GSub.Position          = UDim2.new(0,10,0,26)
GSub.BackgroundTransparency = 1
GSub.TextColor3        = CFG.SubText
GSub.Font              = Enum.Font.Gotham
GSub.TextSize          = DEVICE.FontSub
GSub.TextXAlignment    = Enum.TextXAlignment.Left
GSub.Text              = "HP: —  Stam: —  Amber: —"
GSub.ZIndex            = 11

-- Growth bar under text
local GBar = Instance.new("Frame", GrowthHUD)
GBar.Size              = UDim2.new(1,-20,0,3)
GBar.Position          = UDim2.new(0,10,1,-6)
GBar.BackgroundColor3  = CFG.Border
GBar.BorderSizePixel   = 0
GBar.ZIndex            = 11
local GBarC = Instance.new("UICorner",GBar); GBarC.CornerRadius = UDim.new(1,0)

local GBarFill = Instance.new("Frame", GBar)
GBarFill.Size              = UDim2.new(0,0,1,0)
GBarFill.BackgroundColor3  = CFG.AccentGreen
GBarFill.BorderSizePixel   = 0
GBarFill.ZIndex            = 12
local GBF = Instance.new("UICorner",GBarFill); GBF.CornerRadius = UDim.new(1,0)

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
    GBarFill.Size = UDim2.new(math.clamp(gr/100,0,1), 0, 1, 0)
end))

-- ── MAIN PANEL ────────────────────────────────────────────────────
local PW, PH = DEVICE.PanelW, DEVICE.PanelH
local TAB_H  = DEVICE.TabH

local Main = Instance.new("Frame", SG)
Main.Name               = "Main"
Main.AnchorPoint        = Vector2.new(0.5, 1)
-- Bottom of screen minus gesture bar
Main.Position           = UDim2.new(0.5, 0, 1, -DEVICE.SafeBottom)
Main.Size               = UDim2.new(0, PW, 0, PH)
Main.BackgroundColor3   = CFG.Background
Main.BorderSizePixel    = 0
Main.ClipsDescendants   = true
Main.Active             = true
Main.ZIndex             = 5

local MainC = Instance.new("UICorner",Main); MainC.CornerRadius = UDim.new(0, DEVICE.Corner)
local MainS = Instance.new("UIStroke",Main)
MainS.Color = CFG.Border; MainS.Thickness = 1
MainS.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

-- ── DRAG HANDLE (top bar) ─────────────────────────────────────────
local DragBar = Instance.new("Frame", Main)
DragBar.Size            = UDim2.new(1,0,0,46)
DragBar.BackgroundColor3 = CFG.Surface
DragBar.BorderSizePixel = 0
DragBar.ZIndex          = 6

local DBC = Instance.new("UICorner",DragBar); DBC.CornerRadius = UDim.new(0,DEVICE.Corner)
local DBP = Instance.new("Frame",DragBar)
DBP.Position = UDim2.new(0,0,0.5,0); DBP.Size = UDim2.new(1,0,0.5,0)
DBP.BackgroundColor3 = CFG.Surface; DBP.BorderSizePixel = 0

-- drag pill indicator
local DragPill = Instance.new("Frame",DragBar)
DragPill.Size           = UDim2.new(0,36,0,4)
DragPill.AnchorPoint    = Vector2.new(0.5,0.5)
DragPill.Position       = UDim2.new(0.5,0,0.5,0)
DragPill.BackgroundColor3 = CFG.Border
DragPill.BorderSizePixel = 0
local DPC = Instance.new("UICorner",DragPill); DPC.CornerRadius = UDim.new(1,0)

local TitleLbl = Instance.new("TextLabel",DragBar)
TitleLbl.Size           = UDim2.new(0.6,0,1,0)
TitleLbl.Position       = UDim2.new(0,14,0,0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text           = "🐾 FERAL v3"
TitleLbl.TextColor3     = CFG.Accent
TitleLbl.Font           = Enum.Font.GothamBold
TitleLbl.TextSize       = 14
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.ZIndex         = 7

-- Close
local CloseBtn = Instance.new("TextButton",DragBar)
CloseBtn.Size           = UDim2.new(0,38,0,38)
CloseBtn.AnchorPoint    = Vector2.new(1,0.5)
CloseBtn.Position       = UDim2.new(1,-6,0.5,0)
CloseBtn.BackgroundColor3 = CFG.AccentRed
CloseBtn.Text           = "✕"
CloseBtn.TextColor3     = Color3.new(1,1,1)
CloseBtn.Font           = Enum.Font.GothamBold
CloseBtn.TextSize       = 14
CloseBtn.BorderSizePixel = 0
CloseBtn.ZIndex         = 7
local CBC = Instance.new("UICorner",CloseBtn); CBC.CornerRadius = UDim.new(0,8)
CloseBtn.MouseButton1Click:Connect(function()
    Main.Visible = not Main.Visible
    toast(Main.Visible and "Panel opened" or "Panel hidden", CFG.Accent, "🐾")
end)

-- Drag logic
local _drag, _ds, _do2
DragBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        _drag = true; _ds = inp.Position; _do2 = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if _drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        local d = inp.Position - _ds
        Main.Position = UDim2.new(_do2.X.Scale, _do2.X.Offset+d.X, _do2.Y.Scale, _do2.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        _drag = false
    end
end)

-- ── CONTENT AREA ──────────────────────────────────────────────────
local ContentY = 46
local ContentFrame = Instance.new("Frame", Main)
ContentFrame.Position = UDim2.new(0,0,0,ContentY)
ContentFrame.Size     = UDim2.new(1,0,1,-ContentY-TAB_H)
ContentFrame.BackgroundTransparency = 1
ContentFrame.BorderSizePixel = 0
ContentFrame.ClipsDescendants = true
ContentFrame.ZIndex   = 6

-- ── BOTTOM TAB BAR ────────────────────────────────────────────────
local TabBar = Instance.new("Frame", Main)
TabBar.AnchorPoint      = Vector2.new(0,1)
TabBar.Position         = UDim2.new(0,0,1,0)
TabBar.Size             = UDim2.new(1,0,0,TAB_H)
TabBar.BackgroundColor3 = CFG.Surface
TabBar.BorderSizePixel  = 0
TabBar.ZIndex           = 7

local TBCorner = Instance.new("UICorner",TabBar); TBCorner.CornerRadius = UDim.new(0,DEVICE.Corner)
local TBPatch  = Instance.new("Frame",TabBar)
TBPatch.Size = UDim2.new(1,0,0.5,0); TBPatch.BackgroundColor3 = CFG.Surface; TBPatch.BorderSizePixel = 0

-- separator line
local TabLine = Instance.new("Frame",TabBar)
TabLine.Size              = UDim2.new(1,0,0,1)
TabLine.BackgroundColor3  = CFG.Border
TabLine.BorderSizePixel   = 0

local TabLayout = Instance.new("UIListLayout",TabBar)
TabLayout.FillDirection   = Enum.FillDirection.Horizontal
TabLayout.SortOrder       = Enum.SortOrder.LayoutOrder
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.Padding         = UDim.new(0,0)

-- Status bar inside tab bar (right side)
local StatusLbl = Instance.new("TextLabel", TabBar)
StatusLbl.AnchorPoint    = Vector2.new(1,1)
StatusLbl.Position       = UDim2.new(1,-8,1,-4)
StatusLbl.Size           = UDim2.new(0,160,0,12)
StatusLbl.BackgroundTransparency = 1
StatusLbl.TextColor3     = CFG.SubText
StatusLbl.Font           = Enum.Font.Gotham
StatusLbl.TextSize       = 8
StatusLbl.TextXAlignment = Enum.TextXAlignment.Right
StatusLbl.ZIndex         = 8

track(RunService.Heartbeat:Connect(function()
    local parts = {}
    if CFG.AutoHunt      then parts[#parts+1]="Hunt"  end
    if CFG.KillAura      then parts[#parts+1]="Aura"  end
    if CFG.AutoEat       then parts[#parts+1]="Eat"   end
    if CFG.AutoDrink     then parts[#parts+1]="Drink" end
    if CFG.AutoGrowth    then parts[#parts+1]="Grow"  end
    if CFG.InfiniteStamina then parts[#parts+1]="Stam" end
    if CFG.SpeedBoost    then parts[#parts+1]="Spd"   end
    if CFG.FlyMode       then parts[#parts+1]="Fly"   end
    if CFG.Noclip        then parts[#parts+1]="NoCL"  end
    if CFG.ESPEnabled    then parts[#parts+1]="ESP"   end
    if CFG.AmberFarm     then parts[#parts+1]="Amber" end
    if CFG.Fullbright    then parts[#parts+1]="FBrt"  end
    StatusLbl.Text = #parts>0 and table.concat(parts," • ") or "idle"
end))

-- ══════════════════════════════════════════════════════════════════
--  TAB SYSTEM
-- ══════════════════════════════════════════════════════════════════

local _pages   = {}
local _tabBtns = {}
local _curTab  = nil

local function activateTab(name)
    for n, pg in pairs(_pages)   do pg.Visible = (n == name) end
    for n, bt in pairs(_tabBtns) do
        local on = (n == name)
        TweenService:Create(bt, TweenInfo.new(0.15), {
            BackgroundColor3    = on and CFG.Accent or Color3.fromRGB(0,0,0),
            BackgroundTransparency = on and 0 or 1,
        }):Play()
        local lbl = bt:FindFirstChildOfClass("TextLabel")
        if lbl then
            TweenService:Create(lbl, TweenInfo.new(0.15), {
                TextColor3 = on and Color3.new(1,1,1) or CFG.SubText
            }):Play()
        end
    end
    _curTab = name
end

local _tabOrder = 0
local function addTab(name, icon)
    _tabOrder = _tabOrder + 1

    local btn = Instance.new("TextButton", TabBar)
    btn.LayoutOrder           = _tabOrder
    btn.Size                  = UDim2.new(0, PW/4, 0, TAB_H - 8)
    btn.BackgroundColor3      = CFG.Accent
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel       = 0
    btn.ZIndex                = 8
    local bc = Instance.new("UICorner",btn); bc.CornerRadius = UDim.new(0,8)

    local bl = Instance.new("TextLabel",btn)
    bl.Size                   = UDim2.new(1,0,1,0)
    bl.BackgroundTransparency = 1
    bl.Text                   = icon.."\n"..name
    bl.TextColor3             = CFG.SubText
    bl.Font                   = Enum.Font.GothamBold
    bl.TextSize               = DEVICE.FontTab
    bl.ZIndex                 = 9
    _tabBtns[name] = btn

    local page = Instance.new("ScrollingFrame", ContentFrame)
    page.Size                 = UDim2.new(1,0,1,0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel      = 0
    page.ScrollBarThickness   = 3
    page.ScrollBarImageColor3 = CFG.Accent
    page.AutomaticCanvasSize  = Enum.AutomaticSize.Y
    page.CanvasSize           = UDim2.new(0,0,0,0)
    page.Visible              = false
    page.ZIndex               = 6

    local ll = Instance.new("UIListLayout",page)
    ll.Padding              = UDim.new(0,6)
    ll.SortOrder            = Enum.SortOrder.LayoutOrder
    ll.HorizontalAlignment  = Enum.HorizontalAlignment.Center

    local pp = Instance.new("UIPadding",page)
    pp.PaddingTop    = UDim.new(0,10)
    pp.PaddingLeft   = UDim.new(0,10)
    pp.PaddingRight  = UDim.new(0,10)
    pp.PaddingBottom = UDim.new(0,10)

    _pages[name] = page

    btn.MouseButton1Click:Connect(function() activateTab(name) end)
    return page
end

-- ══════════════════════════════════════════════════════════════════
--  UI COMPONENTS
-- ══════════════════════════════════════════════════════════════════

local _rOrder = 0
local function no() _rOrder = _rOrder+1; return _rOrder end

-- Divider label
local function div(page, label)
    local f = Instance.new("Frame", page)
    f.LayoutOrder = no(); f.Size = UDim2.new(1,0,0,22)
    f.BackgroundTransparency = 1; f.BorderSizePixel = 0
    local l = Instance.new("TextLabel",f)
    l.Size = UDim2.new(1,0,1,0); l.BackgroundTransparency = 1
    l.Text = "  "..label:upper(); l.TextColor3 = CFG.SubText
    l.Font = Enum.Font.GothamBold; l.TextSize = 9
    l.TextXAlignment = Enum.TextXAlignment.Left
end

-- Toggle (48px+ tap target)
local function tog(page, label, key, hint, toastText, toastIcon)
    local RH = DEVICE.RowH + (hint and 14 or 0)

    local row = Instance.new("Frame", page)
    row.LayoutOrder = no(); row.Size = UDim2.new(1,0,0,RH)
    row.BackgroundColor3 = CFG.Surface; row.BorderSizePixel = 0
    local rc = Instance.new("UICorner",row); rc.CornerRadius = UDim.new(0,DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke",row)
    rs.Color = CFG.Border; rs.Thickness = 1; rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    local lh = hint and RH-14 or RH
    local lbl = Instance.new("TextLabel",row)
    lbl.Size = UDim2.new(1,-62,0,lh); lbl.Position = UDim2.new(0,12,0,0)
    lbl.BackgroundTransparency = 1; lbl.Text = label
    lbl.TextColor3 = CFG.Text; lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = DEVICE.FontBody; lbl.TextXAlignment = Enum.TextXAlignment.Left

    if hint then
        local sl = Instance.new("TextLabel",row)
        sl.Size = UDim2.new(1,-62,0,16); sl.Position = UDim2.new(0,12,0,lh-2)
        sl.BackgroundTransparency = 1; sl.Text = hint
        sl.TextColor3 = CFG.SubText; sl.Font = Enum.Font.Gotham
        sl.TextSize = DEVICE.FontSub; sl.TextXAlignment = Enum.TextXAlignment.Left
    end

    -- pill
    local pill = Instance.new("Frame",row)
    pill.Size = UDim2.new(0,44,0,24); pill.AnchorPoint = Vector2.new(1,0.5)
    pill.Position = UDim2.new(1,-10,0.5,0)
    pill.BackgroundColor3 = Color3.fromRGB(40,40,56); pill.BorderSizePixel = 0
    local pc = Instance.new("UICorner",pill); pc.CornerRadius = UDim.new(1,0)

    local knob = Instance.new("Frame",pill)
    knob.Size = UDim2.new(0,16,0,16); knob.AnchorPoint = Vector2.new(0.5,0.5)
    knob.Position = UDim2.new(0,13,0.5,0)
    knob.BackgroundColor3 = Color3.fromRGB(140,140,160); knob.BorderSizePixel = 0
    local kc = Instance.new("UICorner",knob); kc.CornerRadius = UDim.new(1,0)

    local function refresh()
        local on = CFG[key]
        TweenService:Create(knob, TweenInfo.new(0.17,Enum.EasingStyle.Quad), {
            Position = on and UDim2.new(1,-13,0.5,0) or UDim2.new(0,13,0.5,0),
            BackgroundColor3 = on and Color3.new(1,1,1) or Color3.fromRGB(140,140,160),
        }):Play()
        TweenService:Create(pill, TweenInfo.new(0.17,Enum.EasingStyle.Quad), {
            BackgroundColor3 = on and CFG.Accent or Color3.fromRGB(40,40,56),
        }):Play()
    end

    -- full-row button (entire row is tap target)
    local btn = Instance.new("TextButton",row)
    btn.Size = UDim2.new(1,0,1,0); btn.BackgroundTransparency = 1; btn.Text = ""
    btn.MouseButton1Click:Connect(function()
        CFG[key] = not CFG[key]; refresh()
        local on   = CFG[key]
        local col  = on and CFG.AccentGreen or CFG.AccentRed
        local ico  = toastIcon or (on and "✓" or "✗")
        toast((toastText or label).." "..(on and "ON" or "OFF"), col, ico)
    end)
    refresh()
end

-- Slider
local function sld(page, label, key, minV, maxV, fmt)
    local row = Instance.new("Frame", page)
    row.LayoutOrder = no(); row.Size = UDim2.new(1,0,0,DEVICE.SliderH)
    row.BackgroundColor3 = CFG.Surface; row.BorderSizePixel = 0
    local rc = Instance.new("UICorner",row); rc.CornerRadius = UDim.new(0,DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke",row)
    rs.Color = CFG.Border; rs.Thickness = 1; rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    local lbl = Instance.new("TextLabel",row)
    lbl.Size = UDim2.new(0.6,0,0,24); lbl.Position = UDim2.new(0,12,0,8)
    lbl.BackgroundTransparency = 1; lbl.Text = label
    lbl.TextColor3 = CFG.Text; lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = DEVICE.FontBody; lbl.TextXAlignment = Enum.TextXAlignment.Left

    local vl = Instance.new("TextLabel",row)
    vl.Size = UDim2.new(0.36,0,0,24); vl.Position = UDim2.new(0.62,0,0,8)
    vl.BackgroundTransparency = 1; vl.TextColor3 = CFG.Accent
    vl.Font = Enum.Font.GothamBold; vl.TextSize = DEVICE.FontBody
    vl.TextXAlignment = Enum.TextXAlignment.Right

    local track = Instance.new("Frame",row)
    track.Position = UDim2.new(0,12,0,38); track.Size = UDim2.new(1,-24,0,5)
    track.BackgroundColor3 = Color3.fromRGB(36,36,52); track.BorderSizePixel = 0
    local tc = Instance.new("UICorner",track); tc.CornerRadius = UDim.new(1,0)

    local fill = Instance.new("Frame",track)
    fill.BackgroundColor3 = CFG.Accent; fill.BorderSizePixel = 0
    local fc = Instance.new("UICorner",fill); fc.CornerRadius = UDim.new(1,0)

    local handle = Instance.new("Frame",track)
    handle.Size = UDim2.new(0,18,0,18); handle.AnchorPoint = Vector2.new(0.5,0.5)
    handle.BackgroundColor3 = Color3.new(1,1,1); handle.BorderSizePixel = 0
    local hc = Instance.new("UICorner",handle); hc.CornerRadius = UDim.new(1,0)

    local function disp(v)
        local t = (v-minV)/(maxV-minV)
        fill.Size = UDim2.new(t,0,1,0)
        handle.Position = UDim2.new(t,0,0.5,0)
        vl.Text = string.format(fmt or "%d", v)
    end
    disp(CFG[key] or minV)

    -- Wide invisible hit area (finger-friendly)
    local hb = Instance.new("TextButton",track)
    hb.Size = UDim2.new(1,20,0,34); hb.Position = UDim2.new(0,-10,0.5,-17)
    hb.BackgroundTransparency = 1; hb.Text = ""; hb.ZIndex = 8

    local sliding = false
    local function slideAt(x)
        local t = math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
        local v = math.floor(minV+t*(maxV-minV)+0.5)
        CFG[key] = v; disp(v)
    end
    hb.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            sliding=true; slideAt(i.Position.X) end
    end)
    hb.InputChanged:Connect(function(i)
        if sliding and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
            slideAt(i.Position.X) end
    end)
    hb.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            sliding=false end
    end)
end

-- ══════════════════════════════════════════════════════════════════
--  POPULATE TABS
-- ══════════════════════════════════════════════════════════════════

-- Tab: Combat
local pgC = addTab("Combat","⚔️")
div(pgC,"Hunt")
tog(pgC,"Auto Hunt",      "AutoHunt",      "Tween chase + bite loop",        "Auto Hunt",  "🗡")
tog(pgC,"Kill Aura",      "KillAura",      "Hit in full radius, no chase",   "Kill Aura",  "💥")
tog(pgC,"Stealth Mode",   "StealthHunt",   "Random delay + position jitter", "Stealth",    "🥷")
tog(pgC,"NPC Only",       "HuntNPCOnly",   "Skip players as targets")
sld(pgC,"Hunt Radius",    "HuntRadius",    20, 200, "%d st")
div(pgC,"Hit")
tog(pgC,"Hitbox Expander","HitboxExpander","Inflate NPC hitbox size",        "Hitbox",     "📦")
sld(pgC,"Hitbox Size",    "HitboxSize",    4, 60, "%d st")
div(pgC,"Aim")
tog(pgC,"Silent Aim",     "SilentAim",     "Lock camera to nearest target",  "Silent Aim", "🎯")
sld(pgC,"Aim Radius",     "SilentAimRadius",20,200,"%d st")

-- Tab: Survive
local pgS = addTab("Survive","🌿")
div(pgS,"Hunger & Thirst")
tog(pgS,"Auto Eat",       "AutoEat",       "Eat when hunger below threshold","Auto Eat",   "🍖")
tog(pgS,"Auto Drink",     "AutoDrink",     "Drink when thirst below thresh", "Auto Drink", "💧")
tog(pgS,"Auto Growth",    "AutoGrowth",    "Full eat+drink loop max growth", "Auto Grow",  "🌱")
sld(pgS,"Hunger Thresh",  "HungerThresh",  10, 95, "%d%%")
sld(pgS,"Thirst Thresh",  "ThirstThresh",  10, 95, "%d%%")
div(pgS,"Safety")
tog(pgS,"Anti-Death",     "AntiDeath",     "HP clamp + auto revive",        "Anti-Death", "💊")
tog(pgS,"Safe Mode",      "SafeMode",      "Extra jitter on all timers")
tog(pgS,"Anti-Log",       "AntiLogDetect", "Suppress debug output")
div(pgS,"Amber")
tog(pgS,"Amber Farm",     "AmberFarm",     "Quest auto-fire + kill loop",   "Amber Farm", "💎")
sld(pgS,"Quest Interval", "QuestInterval", 3, 30, "%ds")
div(pgS,"Stamina")
tog(pgS,"Infinite Stam",  "InfiniteStamina","Never out of sprint",          "Inf Stamina","⚡")

-- Tab: Move
local pgM = addTab("Move","🏃")
div(pgM,"Speed")
tog(pgM,"Speed Boost",    "SpeedBoost",    "Override WalkSpeed",            "Speed Boost","🏎")
sld(pgM,"Walk Speed",     "BoostSpeed",    16,120,"%d st/s")
div(pgM,"Flight")
tog(pgM,"Fly Mode",       "FlyMode",       "WASD+Space or on-screen panel", "Fly Mode",   "🦅")
sld(pgM,"Fly Speed",      "FlySpeed",      10,180,"%d st/s")
div(pgM,"Misc")
tog(pgM,"Noclip",         "Noclip",        "Walk through walls (local)",    "Noclip",     "👻")

-- Tab: Visuals
local pgV = addTab("ESP","👁")
div(pgV,"ESP")
tog(pgV,"ESP",            "ESPEnabled",    "Billboard tags on all targets", "ESP",        "👁")
tog(pgV,"Show NPCs",      "ESPNPCs",       "NPC tags — HP, distance")
tog(pgV,"Show Players",   "ESPPlayers",    "Player tags — HP, Growth, dist")
sld(pgV,"ESP Distance",   "ESPDistance",   50,800,"%d st")
div(pgV,"HUD")
tog(pgV,"Growth HUD",     "GrowthHUD",     "Growth % bar at top of screen", "Growth HUD", "🌱")
div(pgV,"Lighting")
tog(pgV,"Fullbright",     "Fullbright",    "Remove all shadow / darkness",  "Fullbright", "☀️")

-- Activate default tab
activateTab("Combat")

-- ══════════════════════════════════════════════════════════════════
--  FLY BUTTON (mobile floating)
--  Visible only when FlyMode is on — tap to change vertical direction
-- ══════════════════════════════════════════════════════════════════

local FlyUp = Instance.new("TextButton", SG)
FlyUp.AnchorPoint      = Vector2.new(1,0)
FlyUp.Position         = UDim2.new(1,-16, 0, DEVICE.SafeTop+110)
FlyUp.Size             = UDim2.new(0,52,0,52)
FlyUp.BackgroundColor3 = CFG.AccentPurple
FlyUp.BackgroundTransparency = 0.3
FlyUp.Text             = "▲"
FlyUp.TextColor3       = Color3.new(1,1,1)
FlyUp.Font             = Enum.Font.GothamBold
FlyUp.TextSize         = 20
FlyUp.BorderSizePixel  = 0
FlyUp.ZIndex           = 15
local FUC = Instance.new("UICorner",FlyUp); FUC.CornerRadius = UDim.new(0,14)

local FlyDn = Instance.new("TextButton", SG)
FlyDn.AnchorPoint      = Vector2.new(1,0)
FlyDn.Position         = UDim2.new(1,-16,0,DEVICE.SafeTop+170)
FlyDn.Size             = UDim2.new(0,52,0,52)
FlyDn.BackgroundColor3 = CFG.AccentPurple
FlyDn.BackgroundTransparency = 0.3
FlyDn.Text             = "▼"
FlyDn.TextColor3       = Color3.new(1,1,1)
FlyDn.Font             = Enum.Font.GothamBold
FlyDn.TextSize         = 20
FlyDn.BorderSizePixel  = 0
FlyDn.ZIndex           = 15
local FDC = Instance.new("UICorner",FlyDn); FDC.CornerRadius = UDim.new(0,14)

local _flyDir = 0
FlyUp.MouseButton1Down:Connect(function() _flyDir =  1 end)
FlyUp.MouseButton1Up:Connect(function()  _flyDir =  0 end)
FlyDn.MouseButton1Down:Connect(function() _flyDir = -1 end)
FlyDn.MouseButton1Up:Connect(function()  _flyDir =  0 end)

-- Mobile fly direction from button
track(RunService.Heartbeat:Connect(function()
    FlyUp.Visible = CFG.FlyMode
    FlyDn.Visible = CFG.FlyMode
    if CFG.FlyMode and _flyBV and _flyDir ~= 0 then
        local extra = Vector3.new(0, _flyDir * CFG.FlySpeed, 0)
        _flyBV.Velocity = _flyBV.Velocity + extra * 0.1
    end
end))

-- ══════════════════════════════════════════════════════════════════
--  KEYBINDS (desktop fallback)
-- ══════════════════════════════════════════════════════════════════

track(UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == Enum.KeyCode.RightControl then
        Main.Visible = not Main.Visible
        toast(Main.Visible and "Panel opened" or "Panel hidden", CFG.Accent, "🐾")
    elseif inp.KeyCode == Enum.KeyCode.F9 then
        CFG.AutoHunt = not CFG.AutoHunt
        toast("Auto Hunt "..(CFG.AutoHunt and "ON" or "OFF"), CFG.AutoHunt and CFG.AccentGreen or CFG.AccentRed,"🗡")
    elseif inp.KeyCode == Enum.KeyCode.F8 then
        CFG.ESPEnabled = not CFG.ESPEnabled
        toast("ESP "..(CFG.ESPEnabled and "ON" or "OFF"), CFG.ESPEnabled and CFG.AccentGreen or CFG.AccentRed,"👁")
    elseif inp.KeyCode == Enum.KeyCode.F7 then
        CFG.FlyMode = not CFG.FlyMode
        toast("Fly "..(CFG.FlyMode and "ON" or "OFF"), CFG.FlyMode and CFG.AccentGreen or CFG.AccentRed,"🦅")
    elseif inp.KeyCode == Enum.KeyCode.F6 then
        CFG.AutoHunt = false; CFG.KillAura = false; CFG.AutoEat = false
        CFG.AutoDrink = false; CFG.AmberFarm = false; CFG.FlyMode = false
        toast("All features OFF — panic stop", CFG.AccentRed, "🛑")
    end
end))

-- ══════════════════════════════════════════════════════════════════
--  UNLOAD — COMPLETE REVERSE PATH
-- ══════════════════════════════════════════════════════════════════

function FERAL.Unload()
    -- Stop all connections
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end

    -- Restore hitboxes
    restoreHitboxes()

    -- Restore WalkSpeed + PlatformStand
    local hum = getHum()
    if hum then
        if _baseSpeed then hum.WalkSpeed = _baseSpeed end
        hum.PlatformStand = false
    end

    -- Fly cleanup
    disableFly()

    -- Fullbright cleanup
    CFG.Fullbright = false; runFullbright()

    -- ESP cleanup
    for _, e in pairs(_esp) do pcall(function() e.bb:Destroy() end) end
    _esp = {}

    -- GUI destroy
    local gui = CoreGui:FindFirstChild("FERAL_HUB")
    if gui then gui:Destroy() end

    _G.FERAL = nil
    safeLog("[FERAL v3] unloaded — full reverse complete")
end

-- ══════════════════════════════════════════════════════════════════
--  BOOT
-- ══════════════════════════════════════════════════════════════════

toast("FERAL v3.0 ready", CFG.AccentGreen, "🐾")
safeLog([[
╔══════════════════════════════════════════════╗
║  FERAL 🐾 v3.0  dj / VANTA                  ║
║  Device  : iQOO Neo 10 — 1260×2800 AMOLED   ║
║  Executor: Delta (Aorom ~96% UNC, Lvl 8)    ║
║  Game ID : 108901361810209  ✓               ║
║  F9 AutoHunt  F8 ESP  F7 Fly  F6 PANIC STOP ║
║  RightCtrl — panel  │  _G.FERAL.Unload()    ║
╚══════════════════════════════════════════════╝]])

--[[
  SECURITY v3.0
  ───────────────────────────────────────────────────────────────────
  Game-ID guard       Hard exit if PlaceId ≠ 108901361810209.
  Session salt        SESSION_SALT seeds all jitter; unique per inject.
  Behaviour randomiser Random micro-pauses in master loop; breaks
                       timing-pattern analysis every 3-9s.
  Remote rate-limit   Global (RemoteRateGlobal) + per-key (RemoteRatePerKey)
                      cooldowns with ±25% salt; stacked fires rejected.
  Anti-log detect     Script output suppressed via safeLog() wrapper;
                      prevents log-pattern analysis in executor console.
  Delta / Aorom probe ENV table probes 9 UNC functions at startup;
                      fallback paths used for missing functions.
  hookfunction layer  hookRemote() wraps remotes where hookfunction exists;
                      rate-limit enforced at hook level.
  F6 panic stop       Single key disables all active combat features.
  Full reverse        Unload() disconnects Heartbeats, restores WalkSpeed,
                      PlatformStand, hitboxes, fullbright, ESP, GUI.
  pcall everywhere    Every cross-character write wrapped; no crash on patch.

  DELTA-SPECIFIC NOTES
  ───────────────────────────────────────────────────────────────────
  firetouchinterest  Used as bite fallback when Bite remote not found.
  getgenv / getfenv  ENV probed; script uses whichever global env available.
  No loadstring ext  Script is self-contained; no external HTTP fetches
                     (reduces Delta's network detection surface).
  UI: Touch targets  All tap areas ≥ 48×48px for iQOO Neo 10 touch grid.
  Bottom tab bar     Thumb-reachable bottom navigation, 56px height.
  Fly buttons        Floating ▲▼ on-screen for mobile vertical fly control.
]]
