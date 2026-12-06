--[[
╔══════════════════════════════════════════════════════════════════════╗
║  FERAL 🐾 Animal Survival — VANTA Script v5.0  [REMASTERED]         ║
║  Game    : [KANGAROO🦘] FERAL 🐺 Animal Survival                   ║
║  Build   : December 2026 — dj / VANTA                              ║
╠══════════════════════════════════════════════════════════════════════╣
║  v5.0 REMASTER:                                                     ║
║  ▸ Full UI redesign — glassmorphism, smooth spring animations       ║
║  ▸ Tab indicator pill with spring slide                             ║
║  ▸ Animated toggle with glow pulse on change                        ║
║  ▸ Slider with live thumb glow + fill gradient                      ║
║  ▸ Toast system: slide-in from top, fade-out with blur sim          ║
║  ▸ Growth HUD: multi-bar (hunger/thirst/stamina), animated          ║
║  ▸ Header: animated status dot, budget ring, build badge            ║
║  ▸ ESP: health bar strips, fade by distance, smooth color lerp      ║
║  ▸ All v4.1 logic preserved — only UI/UX upgraded                  ║
╚══════════════════════════════════════════════════════════════════════╝
]]

-- ══════════════════════════════════════════════════════════════════
--  GLOBAL TABLE
-- ══════════════════════════════════════════════════════════════════

_G.FERAL = _G.FERAL or {}

-- ══════════════════════════════════════════════════════════════════
--  ENV PROBE
-- ══════════════════════════════════════════════════════════════════

local ENV = {}
local function probe(name)
    if type(_G[name]) == "function" then return true end
    local ok, env = pcall(getfenv)
    if ok and env and type(env[name]) == "function" then return true end
    return false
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
--  CLEAN PREVIOUS INSTANCE
-- ══════════════════════════════════════════════════════════════════

if type(_G.FERAL.Unload) == "function" then
    pcall(_G.FERAL.Unload)
    task.wait(0.12)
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

local function getHost()
    local ok1, fn = pcall(function() return gethui end)
    if ok1 and type(fn) == "function" then
        local ok2, h = pcall(fn)
        if ok2 and h and typeof(h) == "Instance" then return h end
    end
    return CoreGui
end
local HOST = getHost()

-- ══════════════════════════════════════════════════════════════════
--  SESSION SALT + GAUSSIAN JITTER
-- ══════════════════════════════════════════════════════════════════

local SESSION_SALT = tick() % 1e6 + math.random(1000, 9999)
math.randomseed(SESSION_SALT)

local _bmSpare, _bmHas = 0, false
local function randn()
    if _bmHas then _bmHas = false; return _bmSpare end
    local u, v, s
    repeat
        u = math.random() * 2 - 1
        v = math.random() * 2 - 1
        s = u*u + v*v
    until s > 0 and s < 1
    local mul = math.sqrt(-2 * math.log(s) / s)
    _bmSpare = v * mul; _bmHas = true
    return u * mul
end

local function gjitter(mean, sigma_pct)
    sigma_pct = sigma_pct or 0.18
    local sigma = mean * sigma_pct
    local v = mean + randn() * sigma
    return math.max(mean * (1 - sigma_pct * 2), math.min(mean * (1 + sigma_pct * 2), v))
end
local function randRange(a, b) return a + math.random() * (b - a) end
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
    AutoHunt          = false, StealthHunt       = true,  HuntNPCOnly       = true,
    HuntRadius        = 10,    BiteCDMin         = 0.55,  BiteCDMax         = 1.20,
    SilentAim         = false, SilentAimRadius   = 100,
    AutoEat           = false, AutoDrink         = false, AutoGrowth        = false,
    HungerThresh      = 50,    ThirstThresh      = 50,
    AmberFarm         = false, QuestIntervalMin  = 18,    QuestIntervalMax  = 35,
    ESPEnabled        = false, ESPNPCs           = true,  ESPPlayers        = true,
    ESPDistance       = 500,   GrowthHUD         = true,  Fullbright        = false,
    SafeMode          = true,  RemoteRateGlobal  = 0.14,  RemoteRatePerKey  = 0.55,
    HourlyBudget      = 180,   IdleDriftEveryMin = 8,     IdleDriftEveryMax = 25,
    IdleDriftLenMin   = 0.4,   IdleDriftLenMax   = 2.1,   PauseOnUnfocus    = true,
    RemoteCacheMaxAge = 90,    AntiLogDetect     = true,

    -- Palette v5 — глубже и контрастнее
    Accent       = Color3.fromRGB(90,  175, 255),
    AccentGlow   = Color3.fromRGB(90,  175, 255),
    AccentGreen  = Color3.fromRGB(68,  210, 115),
    AccentRed    = Color3.fromRGB(240, 65,  65),
    AccentAmber  = Color3.fromRGB(255, 185, 45),
    AccentPurple = Color3.fromRGB(165, 95,  255),
    Background   = Color3.fromRGB(8,   8,   14),
    Surface      = Color3.fromRGB(16,  16,  26),
    Surface2     = Color3.fromRGB(22,  22,  36),
    Surface3     = Color3.fromRGB(30,  30,  48),
    Border       = Color3.fromRGB(38,  38,  60),
    BorderLight  = Color3.fromRGB(55,  55,  85),
    Text         = Color3.fromRGB(230, 230, 245),
    SubText      = Color3.fromRGB(105, 105, 135),
    Muted        = Color3.fromRGB(55,  55,  75),
}

local DEVICE = {
    SafeTop    = 44,  SafeBottom = 24,
    PanelW     = 318, PanelH     = 510,
    TabH       = 60,  RowH       = 54,  SliderH = 66,
    FontBody   = 13,  FontSub    = 10,  FontTab = 10,
    Corner     = 18,  SmallCorner= 10,
    HeaderH    = 52,
}

-- ══════════════════════════════════════════════════════════════════
--  CONNECTION REGISTRY
-- ══════════════════════════════════════════════════════════════════

local Connections = {}
local function track(c) Connections[#Connections+1] = c; return c end

-- ══════════════════════════════════════════════════════════════════
--  TWEEN HELPERS
-- ══════════════════════════════════════════════════════════════════

local EaseOut   = TweenInfo.new(0.22, Enum.EasingStyle.Quad,   Enum.EasingDirection.Out)
local EaseOutF  = TweenInfo.new(0.14, Enum.EasingStyle.Quad,   Enum.EasingDirection.Out)
local Spring    = TweenInfo.new(0.35, Enum.EasingStyle.Back,   Enum.EasingDirection.Out)
local SpringF   = TweenInfo.new(0.28, Enum.EasingStyle.Back,   Enum.EasingDirection.Out)
local Linear    = TweenInfo.new(0.18, Enum.EasingStyle.Linear)

local function tw(obj, ti, props)
    if not obj or not obj.Parent then return end
    pcall(function() TweenService:Create(obj, ti, props):Play() end)
end
local function safeTween(obj, props, t)
    tw(obj, TweenInfo.new(t or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
end

-- Color lerp utility
local function lerpColor(a, b, t)
    return Color3.new(
        a.R + (b.R - a.R) * t,
        a.G + (b.G - a.G) * t,
        a.B + (b.B - a.B) * t
    )
end

-- ══════════════════════════════════════════════════════════════════
--  FOCUS GUARD
-- ══════════════════════════════════════════════════════════════════

local _focused = true
track(UserInputService.WindowFocused:Connect(function()      _focused = true  end))
track(UserInputService.WindowFocusReleased:Connect(function() _focused = false end))
local function isFocused() return not CFG.PauseOnUnfocus or _focused end

-- ══════════════════════════════════════════════════════════════════
--  ACTION BUDGET
-- ══════════════════════════════════════════════════════════════════

local _fireLog = {}
local function budgetOK()
    local now = tick(); local cutoff = now - 3600
    local i = 1
    while i <= #_fireLog and _fireLog[i] < cutoff do i = i + 1 end
    if i > 1 then
        local fresh = {}
        for j = i, #_fireLog do fresh[#fresh+1] = _fireLog[j] end
        _fireLog = fresh
    end
    return #_fireLog < CFG.HourlyBudget
end
local function budgetConsume() _fireLog[#_fireLog+1] = tick() end
local function budgetPct() return math.clamp(#_fireLog / CFG.HourlyBudget, 0, 1) end

-- ══════════════════════════════════════════════════════════════════
--  IDLE DRIFT
-- ══════════════════════════════════════════════════════════════════

local _driftIn, _driftUntil = false, 0
local _driftNext = tick() + randRange(CFG.IdleDriftEveryMin, CFG.IdleDriftEveryMax)
local function driftTick()
    local now = tick()
    if _driftIn then
        if now >= _driftUntil then
            _driftIn   = false
            _driftNext = now + randRange(CFG.IdleDriftEveryMin, CFG.IdleDriftEveryMax)
        end
        return true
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
-- ══════════════════════════════════════════════════════════════════

local _rCache, _rCacheAge, _rLastFire = {}, {}, {}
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
        if _rCache[k] and (now - (_rCacheAge[k] or 0)) > CFG.RemoteCacheMaxAge then
            _rCache[k] = nil; _rCacheAge[k] = nil
        end
        if _rCache[k] then return _rCache[k] end
        local hints = RHINTS[k]; if not hints then return nil end
        local r = scanRemote(hints)
        if r then _rCache[k] = r; _rCacheAge[k] = now end
        return r
    end
})

local function fireRemote(key, ...)
    if not isFocused() then return false end
    if driftTick() then return false end
    if not budgetOK() then return false end
    local now = tick()
    local gap_g = gjitter(CFG.RemoteRateGlobal, 0.22)
    if now - _globalLast < gap_g then return false end
    local perLast = _rLastFire[key] or 0
    local gap_k = gjitter(CFG.RemoteRatePerKey, 0.25)
    if now - perLast < gap_k then return false end
    local r = Remote[key]; if not r then return false end
    local ok = pcall(function() r:FireServer(...) end)
    if ok then
        _rLastFire[key] = now; _globalLast = now; budgetConsume()
    end
    return ok
end

-- ══════════════════════════════════════════════════════════════════
--  STATS + HELPERS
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

local function getChar() return lp.Character end
local function getRoot()
    local c = getChar(); if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("RootPart")
end

-- ══════════════════════════════════════════════════════════════════
--  WORLD CACHE
-- ══════════════════════════════════════════════════════════════════

local _npcCache, _playerCache = {}, {}
local _scanAge = 0
local SCAN_INTERVAL = 2.0

local function refreshWorldCache()
    _npcCache, _playerCache = {}, {}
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
    if _scanAge >= SCAN_INTERVAL then _scanAge = 0; refreshWorldCache() end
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
-- ══════════════════════════════════════════════════════════════════

local _lastBite, _nextBiteCD, _huntTarget = 0, 0.8, nil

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
    if CFG.StealthHunt and tDist > 3 then
        local dir = (tRP.Position - root.Position).Unit
        local lerpT = gjitter(0.12, 0.3)
        root.CFrame = root.CFrame:Lerp(
            CFrame.new(root.Position:Lerp(tRP.Position - dir * gjitter(3.2, 0.2), lerpT),
            tRP.Position), 1)
    end
    local now = tick()
    if tDist <= CFG.HuntRadius and now - _lastBite > _nextBiteCD then
        _lastBite = now
        _nextBiteCD = gjitter(
            (CFG.BiteCDMin + CFG.BiteCDMax) / 2,
            (CFG.BiteCDMax - CFG.BiteCDMin) / (CFG.BiteCDMin + CFG.BiteCDMax)
        )
        local noisyPos = posNoise(tRP.Position, 0.35)
        if not fireRemote("Bite", tModel, noisyPos) then
            if ENV.firetouchinterest then
                local root2 = getRoot()
                if root2 then pcall(function() firetouchinterest(root2, tRP, 0) end) end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  AUTO EAT / DRINK / AMBER
-- ══════════════════════════════════════════════════════════════════

local _eatTick, _eatLast, _eatCD = 0, 0, gjitter(1.1, 0.2)
local function runAutoEat(dt)
    if not (CFG.AutoEat or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local h = getStat(char, StatNames.hunger) or 100
    if h > CFG.HungerThresh then return end
    _eatTick = _eatTick + dt
    if _eatTick < _eatCD then return end
    local now = tick()
    if now - _eatLast < 1.5 then return end
    _eatTick = 0; _eatCD = gjitter(1.1, 0.22)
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
        if best then root.CFrame = CFrame.new(best.Position + Vector3.new(0, 2, 0), best.Position) end
    end
    if fireRemote("Eat") then _eatLast = tick() end
end

local _drinkTick, _drinkLast, _drinkCD = 0, 0, gjitter(1.3, 0.2)
local function runAutoDrink(dt)
    if not (CFG.AutoDrink or CFG.AutoGrowth) then return end
    local char = getChar(); if not char then return end
    local t = getStat(char, StatNames.thirst) or 100
    if t > CFG.ThirstThresh then return end
    _drinkTick = _drinkTick + dt
    if _drinkTick < _drinkCD then return end
    local now = tick()
    if now - _drinkLast < 1.5 then return end
    _drinkTick = 0; _drinkCD = gjitter(1.3, 0.22)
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
        if best then root.CFrame = CFrame.new(best.Position + Vector3.new(0, 2, 0)) end
    end
    if fireRemote("Drink") then _drinkLast = tick() end
end

local _questTick = 0
local _questCD = gjitter((18 + 35) / 2, 0.2)
local function runAmberFarm(dt)
    if not CFG.AmberFarm then return end
    local char = getChar(); if not char then return end
    local gr = getStat(char, StatNames.growth) or 0
    if gr < 2 then return end
    _questTick = _questTick + dt
    if _questTick < _questCD then return end
    _questTick = 0
    _questCD = gjitter((CFG.QuestIntervalMin + CFG.QuestIntervalMax) / 2, 0.22)
    fireRemote("Quest", "Complete")
end

-- ══════════════════════════════════════════════════════════════════
--  SILENT AIM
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
--  FULLBRIGHT
-- ══════════════════════════════════════════════════════════════════

local _origAmbient, _origOutdoor, _origBright
local _fbTick, _fbApplied = 0, false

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
            _origAmbient = nil; _fbApplied = false
        end
    end
end

-- ══════════════════════════════════════════════════════════════════
--  ESP v5 — health bar + gradient stripe + smooth fade
-- ══════════════════════════════════════════════════════════════════

local _esp, _espTick = {}, 0

local function dangerColor(dist)
    if dist < 20 then return CFG.AccentRed end
    if dist < 60 then return CFG.AccentAmber end
    return CFG.Accent
end

local function makeESP(parent, nameText, infoText, dotColor, hpPct)
    local ex = parent:FindFirstChild("FERAL_ESP5")
    if ex then ex:Destroy() end

    local bb = Instance.new("BillboardGui")
    bb.Name = "FERAL_ESP5"
    bb.AlwaysOnTop = true
    bb.Size = UDim2.new(0, 160, 0, 60)
    bb.StudsOffset = Vector3.new(0, 4.5, 0)
    bb.LightInfluence = 0
    bb.Parent = parent

    -- Background with glass-tint
    local bg = Instance.new("Frame", bb)
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Color3.fromRGB(8, 8, 18)
    bg.BackgroundTransparency = 0.12
    bg.BorderSizePixel = 0
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 10)
    local bgStroke = Instance.new("UIStroke", bg)
    bgStroke.Color = dotColor; bgStroke.Thickness = 1
    bgStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    bgStroke.Transparency = 0.4

    -- Left accent stripe
    local stripe = Instance.new("Frame", bg)
    stripe.Name = "Stripe"
    stripe.Size = UDim2.new(0, 3, 1, -6)
    stripe.Position = UDim2.new(0, 2, 0, 3)
    stripe.BackgroundColor3 = dotColor
    stripe.BorderSizePixel = 0
    Instance.new("UICorner", stripe).CornerRadius = UDim.new(1, 0)

    -- Name label
    local nl = Instance.new("TextLabel", bg)
    nl.Name = "NL"
    nl.Size = UDim2.new(1, -14, 0, 22)
    nl.Position = UDim2.new(0, 10, 0, 2)
    nl.BackgroundTransparency = 1
    nl.TextColor3 = CFG.Text
    nl.Font = Enum.Font.GothamBold
    nl.TextSize = 11
    nl.TextXAlignment = Enum.TextXAlignment.Left
    nl.TextTruncate = Enum.TextTruncate.AtEnd
    nl.Text = nameText

    -- Info label
    local il = Instance.new("TextLabel", bg)
    il.Name = "IL"
    il.Size = UDim2.new(1, -14, 0, 16)
    il.Position = UDim2.new(0, 10, 0, 23)
    il.BackgroundTransparency = 1
    il.TextColor3 = dotColor
    il.Font = Enum.Font.Gotham
    il.TextSize = 9
    il.TextXAlignment = Enum.TextXAlignment.Left
    il.Text = infoText

    -- HP bar track
    local hpTrack = Instance.new("Frame", bg)
    hpTrack.Name = "HPT"
    hpTrack.Size = UDim2.new(1, -14, 0, 4)
    hpTrack.Position = UDim2.new(0, 10, 1, -8)
    hpTrack.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
    hpTrack.BorderSizePixel = 0
    Instance.new("UICorner", hpTrack).CornerRadius = UDim.new(1, 0)

    local hpFill = Instance.new("Frame", hpTrack)
    hpFill.Name = "HPF"
    hpFill.Size = UDim2.new(math.clamp(hpPct or 1, 0, 1), 0, 1, 0)
    hpFill.BackgroundColor3 = hpPct and lerpColor(CFG.AccentRed, CFG.AccentGreen, hpPct) or CFG.AccentGreen
    hpFill.BorderSizePixel = 0
    Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)

    return bb, nl, il, bg, stripe, hpFill
end

local function updateESP(dt)
    _espTick = _espTick + dt
    if _espTick < 0.5 then return end
    _espTick = 0
    if not CFG.ESPEnabled then
        for _, e in pairs(_esp) do pcall(function() e.bb:Destroy() end) end
        _esp = {}; return
    end
    for key, e in pairs(_esp) do
        local alive = pcall(function()
            if not e.bb or not e.bb.Parent then error() end
        end)
        if not alive then
            pcall(function() e.bb:Destroy() end); _esp[key] = nil
        end
    end
    local root = getRoot()
    if CFG.ESPNPCs then
        for _, v in ipairs(_npcCache) do
            local rp = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("RootPart")
            if rp then
                local d = root and (rp.Position - root.Position).Magnitude or 0
                local hum = v:FindFirstChildOfClass("Humanoid")
                local hp  = hum and math.floor(hum.Health) or 0
                local mhp = hum and math.floor(hum.MaxHealth) or 100
                local hpPct = mhp > 0 and (hp / mhp) or 1
                local col = dangerColor(d)
                if d < CFG.ESPDistance then
                    local fade = math.clamp(d / CFG.ESPDistance, 0, 1)
                    local bgTr = 0.12 + fade * 0.6
                    if not _esp[v] then
                        local bb, nl, il, bg, stripe, hpFill = makeESP(rp, v.Name,
                            ("HP %d/%d  ·  %.0f st"):format(hp, mhp, d), col, hpPct)
                        _esp[v] = {bb=bb, nl=nl, il=il, bg=bg, stripe=stripe, hpFill=hpFill}
                    else
                        pcall(function()
                            local e2 = _esp[v]
                            e2.nl.Text  = v.Name
                            e2.il.Text  = ("HP %d/%d  ·  %.0f st"):format(hp, mhp, d)
                            e2.il.TextColor3 = col
                            e2.stripe.BackgroundColor3 = col
                            e2.bg.BackgroundTransparency = bgTr
                            -- smooth HP fill
                            tw(e2.hpFill, EaseOut, {
                                Size = UDim2.new(math.clamp(hpPct, 0, 1), 0, 1, 0),
                                BackgroundColor3 = lerpColor(CFG.AccentRed, CFG.AccentGreen, hpPct),
                            })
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
                    local hp  = hum and math.floor(hum.Health) or 0
                    local mhp = hum and math.floor(hum.MaxHealth) or 100
                    local hpPct = mhp > 0 and (hp / mhp) or 1
                    local gr  = getStat(p.Character, StatNames.growth) or 0
                    local col = CFG.AccentPurple
                    if d < CFG.ESPDistance then
                        local fade = math.clamp(d / CFG.ESPDistance, 0, 1)
                        local bgTr = 0.12 + fade * 0.6
                        if not _esp[p] then
                            local bb, nl, il, bg, stripe, hpFill = makeESP(rp, p.Name,
                                ("HP %d  Grow %.0f%%  %.0f st"):format(hp, gr, d), col, hpPct)
                            _esp[p] = {bb=bb, nl=nl, il=il, bg=bg, stripe=stripe, hpFill=hpFill}
                        else
                            pcall(function()
                                local e2 = _esp[p]
                                e2.nl.Text = p.Name
                                e2.il.Text = ("HP %d  Grow %.0f%%  %.0f st"):format(hp, gr, d)
                                e2.bg.BackgroundTransparency = bgTr
                                tw(e2.hpFill, EaseOut, {
                                    Size = UDim2.new(math.clamp(hpPct, 0, 1), 0, 1, 0),
                                    BackgroundColor3 = lerpColor(CFG.AccentRed, CFG.AccentGreen, hpPct),
                                })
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
--  UI v5.0
-- ══════════════════════════════════════════════════════════════════

local old = HOST:FindFirstChild("FERAL_HUB")
if old then old:Destroy() end

local SG = Instance.new("ScreenGui")
SG.Name              = "FERAL_HUB"
SG.ResetOnSpawn      = false
SG.ZIndexBehavior    = Enum.ZIndexBehavior.Sibling
SG.IgnoreGuiInset    = true
SG.DisplayOrder      = 999
SG.Parent            = HOST

-- ══════════════════════════════════════════════════════════════════
--  TOAST v5 — slide down from top + glow strip
-- ══════════════════════════════════════════════════════════════════

local ToastStack = Instance.new("Frame", SG)
ToastStack.AnchorPoint      = Vector2.new(0.5, 0)
ToastStack.Position         = UDim2.new(0.5, 0, 0, DEVICE.SafeTop + 8)
ToastStack.Size             = UDim2.new(0, DEVICE.PanelW, 0, 0)
ToastStack.AutomaticSize    = Enum.AutomaticSize.Y
ToastStack.BackgroundTransparency = 1
ToastStack.BorderSizePixel  = 0
ToastStack.ZIndex            = 20
local ToastLayout = Instance.new("UIListLayout", ToastStack)
ToastLayout.Padding      = UDim.new(0, 6)
ToastLayout.SortOrder    = Enum.SortOrder.LayoutOrder

local _tc = 0
local function toast(msg, color, icon)
    color = color or CFG.Accent
    icon  = icon  or "●"
    _tc   = _tc + 1
    local t = Instance.new("Frame", ToastStack)
    t.LayoutOrder         = _tc
    t.Size                = UDim2.new(1, 0, 0, 44)
    t.BackgroundColor3    = CFG.Surface2
    t.BackgroundTransparency = 1
    t.BorderSizePixel     = 0
    t.ZIndex              = 21
    t.Position            = UDim2.new(0, 0, 0, -20)   -- starts above
    Instance.new("UICorner", t).CornerRadius = UDim.new(0, 12)

    -- Subtle border
    local ts = Instance.new("UIStroke", t)
    ts.Color             = color
    ts.Thickness         = 1
    ts.ApplyStrokeMode   = Enum.ApplyStrokeMode.Border
    ts.Transparency      = 0.55

    -- Left glow strip
    local strip = Instance.new("Frame", t)
    strip.Size             = UDim2.new(0, 3, 0.65, 0)
    strip.Position         = UDim2.new(0, 0, 0.175, 0)
    strip.BackgroundColor3 = color
    strip.BorderSizePixel  = 0
    Instance.new("UICorner", strip).CornerRadius = UDim.new(1, 0)

    -- Icon dot
    local dot = Instance.new("TextLabel", t)
    dot.Size               = UDim2.new(0, 28, 1, 0)
    dot.Position           = UDim2.new(0, 8, 0, 0)
    dot.BackgroundTransparency = 1
    dot.TextColor3         = color
    dot.Font               = Enum.Font.GothamBold
    dot.TextSize           = 15
    dot.Text               = icon
    dot.ZIndex             = 22

    -- Message
    local lbl = Instance.new("TextLabel", t)
    lbl.Size               = UDim2.new(1, -48, 1, 0)
    lbl.Position           = UDim2.new(0, 40, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3         = CFG.Text
    lbl.Font               = Enum.Font.GothamMedium
    lbl.TextSize           = DEVICE.FontBody
    lbl.TextXAlignment     = Enum.TextXAlignment.Left
    lbl.Text               = msg
    lbl.ZIndex             = 22

    -- Slide in + fade in
    tw(t, SpringF, { BackgroundTransparency = 0.08, Position = UDim2.new(0, 0, 0, 0) })

    -- Fade out + destroy
    task.delay(2.8, function()
        tw(t, EaseOut, { BackgroundTransparency = 1 })
        pcall(function() ts.Transparency = 1 end)
        task.delay(0.28, function() pcall(function() t:Destroy() end) end)
    end)
end

-- ══════════════════════════════════════════════════════════════════
--  GROWTH HUD v5 — multi-stat bars, animated
-- ══════════════════════════════════════════════════════════════════

local GrowthHUD = Instance.new("Frame", SG)
GrowthHUD.AnchorPoint      = Vector2.new(0.5, 0)
GrowthHUD.Position         = UDim2.new(0.5, 0, 0, DEVICE.SafeTop + 58)
GrowthHUD.Size             = UDim2.new(0, 234, 0, 72)
GrowthHUD.BackgroundColor3 = CFG.Background
GrowthHUD.BackgroundTransparency = 0.14
GrowthHUD.BorderSizePixel  = 0
GrowthHUD.ZIndex           = 10
Instance.new("UICorner", GrowthHUD).CornerRadius = UDim.new(0, 14)
local GHS = Instance.new("UIStroke", GrowthHUD)
GHS.Color          = CFG.AccentGreen
GHS.Thickness      = 1
GHS.Transparency   = 0.4
GHS.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

-- Title row
local GLbl = Instance.new("TextLabel", GrowthHUD)
GLbl.Size              = UDim2.new(0.65, 0, 0, 22)
GLbl.Position          = UDim2.new(0, 10, 0, 4)
GLbl.BackgroundTransparency = 1
GLbl.TextColor3        = CFG.AccentGreen
GLbl.Font              = Enum.Font.GothamBold
GLbl.TextSize          = 13
GLbl.TextXAlignment    = Enum.TextXAlignment.Left
GLbl.Text              = "🌱 Growth: —"
GLbl.ZIndex            = 11

local GStage = Instance.new("TextLabel", GrowthHUD)
GStage.Size            = UDim2.new(0.32, 0, 0, 22)
GStage.Position        = UDim2.new(0.66, 0, 0, 4)
GStage.BackgroundTransparency = 1
GStage.TextColor3      = CFG.SubText
GStage.Font            = Enum.Font.GothamBold
GStage.TextSize        = 10
GStage.TextXAlignment  = Enum.TextXAlignment.Right
GStage.Text            = "Baby"
GStage.ZIndex          = 11

-- Growth bar
local GBar = Instance.new("Frame", GrowthHUD)
GBar.Size              = UDim2.new(1, -20, 0, 4)
GBar.Position          = UDim2.new(0, 10, 0, 28)
GBar.BackgroundColor3  = CFG.Muted
GBar.BorderSizePixel   = 0
GBar.ZIndex            = 11
Instance.new("UICorner", GBar).CornerRadius = UDim.new(1, 0)
local GBarFill = Instance.new("Frame", GBar)
GBarFill.Size          = UDim2.new(0, 0, 1, 0)
GBarFill.BackgroundColor3 = CFG.AccentGreen
GBarFill.BorderSizePixel = 0
GBarFill.ZIndex        = 12
Instance.new("UICorner", GBarFill).CornerRadius = UDim.new(1, 0)

-- HP bar
local HPLabel = Instance.new("TextLabel", GrowthHUD)
HPLabel.Size           = UDim2.new(0.14, 0, 0, 14)
HPLabel.Position       = UDim2.new(0, 10, 0, 38)
HPLabel.BackgroundTransparency = 1
HPLabel.TextColor3     = CFG.AccentRed
HPLabel.Font           = Enum.Font.GothamBold
HPLabel.TextSize       = 9
HPLabel.TextXAlignment = Enum.TextXAlignment.Left
HPLabel.Text           = "HP"
HPLabel.ZIndex         = 11

local HPBar = Instance.new("Frame", GrowthHUD)
HPBar.Size             = UDim2.new(0.26, 0, 0, 3)
HPBar.Position         = UDim2.new(0.14, 0, 0, 42)
HPBar.BackgroundColor3 = CFG.Muted
HPBar.BorderSizePixel  = 0; HPBar.ZIndex = 11
Instance.new("UICorner", HPBar).CornerRadius = UDim.new(1, 0)
local HPFill = Instance.new("Frame", HPBar)
HPFill.Size = UDim2.new(1, 0, 1, 0); HPFill.BackgroundColor3 = CFG.AccentRed
HPFill.BorderSizePixel = 0; HPFill.ZIndex = 12
Instance.new("UICorner", HPFill).CornerRadius = UDim.new(1, 0)

-- Hunger bar
local HunLabel = Instance.new("TextLabel", GrowthHUD)
HunLabel.Size          = UDim2.new(0.14, 0, 0, 14)
HunLabel.Position      = UDim2.new(0.42, 0, 0, 38)
HunLabel.BackgroundTransparency = 1
HunLabel.TextColor3    = CFG.AccentAmber
HunLabel.Font          = Enum.Font.GothamBold; HunLabel.TextSize = 9
HunLabel.TextXAlignment = Enum.TextXAlignment.Left
HunLabel.Text          = "🍖"
HunLabel.ZIndex        = 11

local HunBar = Instance.new("Frame", GrowthHUD)
HunBar.Size            = UDim2.new(0.14, 0, 0, 3)
HunBar.Position        = UDim2.new(0.56, 0, 0, 42)
HunBar.BackgroundColor3 = CFG.Muted; HunBar.BorderSizePixel = 0; HunBar.ZIndex = 11
Instance.new("UICorner", HunBar).CornerRadius = UDim.new(1, 0)
local HunFill = Instance.new("Frame", HunBar)
HunFill.Size = UDim2.new(1, 0, 1, 0); HunFill.BackgroundColor3 = CFG.AccentAmber
HunFill.BorderSizePixel = 0; HunFill.ZIndex = 12
Instance.new("UICorner", HunFill).CornerRadius = UDim.new(1, 0)

-- Thirst bar
local ThrLabel = Instance.new("TextLabel", GrowthHUD)
ThrLabel.Size          = UDim2.new(0.1, 0, 0, 14)
ThrLabel.Position      = UDim2.new(0.72, 0, 0, 38)
ThrLabel.BackgroundTransparency = 1
ThrLabel.TextColor3    = CFG.Accent
ThrLabel.Font          = Enum.Font.GothamBold; ThrLabel.TextSize = 9
ThrLabel.TextXAlignment = Enum.TextXAlignment.Left
ThrLabel.Text          = "💧"
ThrLabel.ZIndex        = 11

local ThrBar = Instance.new("Frame", GrowthHUD)
ThrBar.Size            = UDim2.new(0.14, 0, 0, 3)
ThrBar.Position        = UDim2.new(0.84, 0, 0, 42)
ThrBar.BackgroundColor3 = CFG.Muted; ThrBar.BorderSizePixel = 0; ThrBar.ZIndex = 11
Instance.new("UICorner", ThrBar).CornerRadius = UDim.new(1, 0)
local ThrFill = Instance.new("Frame", ThrBar)
ThrFill.Size = UDim2.new(1, 0, 1, 0); ThrFill.BackgroundColor3 = CFG.Accent
ThrFill.BorderSizePixel = 0; ThrFill.ZIndex = 12
Instance.new("UICorner", ThrFill).CornerRadius = UDim.new(1, 0)

-- Amber + budget row
local GAmbRow = Instance.new("TextLabel", GrowthHUD)
GAmbRow.Size           = UDim2.new(1, -20, 0, 16)
GAmbRow.Position       = UDim2.new(0, 10, 1, -18)
GAmbRow.BackgroundTransparency = 1
GAmbRow.TextColor3     = CFG.SubText
GAmbRow.Font           = Enum.Font.Gotham; GAmbRow.TextSize = 9
GAmbRow.TextXAlignment = Enum.TextXAlignment.Left
GAmbRow.Text           = "Amber: —  ·  Budget: 0/180"
GAmbRow.ZIndex         = 11

local _hudTick = 0
track(RunService.Heartbeat:Connect(function(dt)
    GrowthHUD.Visible = CFG.GrowthHUD
    if not CFG.GrowthHUD then return end
    _hudTick = _hudTick + dt
    if _hudTick < 0.5 then return end
    _hudTick = 0
    local char = getChar(); if not char then return end
    local gr  = getStat(char, StatNames.growth)  or 0
    local hp  = getStat(char, StatNames.health)   or 0
    local mhp = 100
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then mhp = math.max(1, hum.MaxHealth) end
    local hun = getStat(char, StatNames.hunger)  or 100
    local thr = getStat(char, StatNames.thirst)  or 100
    local amb = getStat(char, StatNames.amber)   or 0
    local stage = gr >= 67 and "Adult" or gr >= 34 and "Teen" or "Baby"
    GLbl.Text   = ("🌱 %.0f%%"):format(gr)
    GStage.Text = stage
    tw(GBarFill, EaseOut, { Size = UDim2.new(math.clamp(gr/100, 0, 1), 0, 1, 0) })
    tw(HPFill,   EaseOut, { Size = UDim2.new(math.clamp(hp/mhp, 0, 1), 0, 1, 0) })
    tw(HunFill,  EaseOut, { Size = UDim2.new(math.clamp(hun/100, 0, 1), 0, 1, 0) })
    tw(ThrFill,  EaseOut, { Size = UDim2.new(math.clamp(thr/100, 0, 1), 0, 1, 0) })
    GAmbRow.Text = ("Amber: %d  ·  Budget: %d/%d"):format(amb, #_fireLog, CFG.HourlyBudget)
end))

-- ══════════════════════════════════════════════════════════════════
--  MAIN PANEL v5
-- ══════════════════════════════════════════════════════════════════

local PW, PH   = DEVICE.PanelW, DEVICE.PanelH
local TAB_H    = DEVICE.TabH
local HEADER_H = DEVICE.HeaderH

local Main = Instance.new("Frame", SG)
Main.Name               = "Main"
Main.AnchorPoint        = Vector2.new(0.5, 1)
Main.Position           = UDim2.new(0.5, 0, 1, -DEVICE.SafeBottom)
Main.Size               = UDim2.new(0, PW, 0, PH)
Main.BackgroundColor3   = CFG.Background
Main.BorderSizePixel    = 0
Main.ClipsDescendants   = true
Main.Active             = true
Main.ZIndex             = 5
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, DEVICE.Corner)
local MainStroke = Instance.new("UIStroke", Main)
MainStroke.Color          = CFG.Border
MainStroke.Thickness      = 1
MainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

-- ── HEADER ───────────────────────────────────────────────────────

local Header = Instance.new("Frame", Main)
Header.Size            = UDim2.new(1, 0, 0, HEADER_H)
Header.BackgroundColor3 = CFG.Surface
Header.BorderSizePixel = 0
Header.ZIndex          = 6
-- top corners only via patch
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, DEVICE.Corner)
local HdrPatch = Instance.new("Frame", Header)
HdrPatch.Position      = UDim2.new(0, 0, 0.5, 0)
HdrPatch.Size          = UDim2.new(1, 0, 0.5, 0)
HdrPatch.BackgroundColor3 = CFG.Surface
HdrPatch.BorderSizePixel = 0

-- Status dot (animated)
local StatusDot = Instance.new("Frame", Header)
StatusDot.Size          = UDim2.new(0, 8, 0, 8)
StatusDot.AnchorPoint   = Vector2.new(0, 0.5)
StatusDot.Position      = UDim2.new(0, 14, 0.5, 0)
StatusDot.BackgroundColor3 = CFG.AccentGreen
StatusDot.BorderSizePixel  = 0
StatusDot.ZIndex        = 7
Instance.new("UICorner", StatusDot).CornerRadius = UDim.new(1, 0)

-- Pulse the status dot
local _dotPing = 0
track(RunService.Heartbeat:Connect(function(dt)
    _dotPing = _dotPing + dt
    if _dotPing > 1.8 then
        _dotPing = 0
        local activeAny = CFG.AutoHunt or CFG.AutoEat or CFG.AutoDrink or CFG.AmberFarm or CFG.SilentAim
        local col = activeAny and CFG.AccentGreen or CFG.SubText
        tw(StatusDot, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = col,
            Size = UDim2.new(0, 10, 0, 10)
        })
        task.delay(0.15, function()
            tw(StatusDot, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.new(0, 8, 0, 8)
            })
        end)
    end
end))

-- Title
local TitleLbl = Instance.new("TextLabel", Header)
TitleLbl.Size           = UDim2.new(0.55, 0, 1, 0)
TitleLbl.Position       = UDim2.new(0, 28, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text           = "FERAL"
TitleLbl.TextColor3     = CFG.Text
TitleLbl.Font           = Enum.Font.GothamBold
TitleLbl.TextSize       = 15
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.ZIndex         = 7

local VersionBadge = Instance.new("TextLabel", Header)
VersionBadge.Size          = UDim2.new(0, 34, 0, 16)
VersionBadge.AnchorPoint   = Vector2.new(0, 0.5)
VersionBadge.Position      = UDim2.new(0, 72, 0.5, 1)
VersionBadge.BackgroundColor3 = CFG.Surface3
VersionBadge.BackgroundTransparency = 0
VersionBadge.Text          = "v5.0"
VersionBadge.TextColor3    = CFG.SubText
VersionBadge.Font          = Enum.Font.GothamBold
VersionBadge.TextSize      = 9
VersionBadge.BorderSizePixel = 0
VersionBadge.ZIndex        = 8
Instance.new("UICorner", VersionBadge).CornerRadius = UDim.new(0, 5)

-- SAFE badge
local SafeBadge = Instance.new("TextLabel", Header)
SafeBadge.Size          = UDim2.new(0, 40, 0, 18)
SafeBadge.AnchorPoint   = Vector2.new(1, 0.5)
SafeBadge.Position      = UDim2.new(1, -50, 0.5, 0)
SafeBadge.BackgroundColor3 = CFG.AccentGreen
SafeBadge.BackgroundTransparency = 0.25
SafeBadge.Text          = "SAFE"
SafeBadge.TextColor3    = Color3.new(1, 1, 1)
SafeBadge.Font          = Enum.Font.GothamBold
SafeBadge.TextSize      = 9
SafeBadge.BorderSizePixel = 0
SafeBadge.ZIndex        = 7
Instance.new("UICorner", SafeBadge).CornerRadius = UDim.new(0, 6)

-- Close button
local CloseBtn = Instance.new("TextButton", Header)
CloseBtn.Size           = UDim2.new(0, 34, 0, 34)
CloseBtn.AnchorPoint    = Vector2.new(1, 0.5)
CloseBtn.Position       = UDim2.new(1, -8, 0.5, 0)
CloseBtn.BackgroundColor3 = CFG.Surface3
CloseBtn.Text           = "✕"
CloseBtn.TextColor3     = CFG.SubText
CloseBtn.Font           = Enum.Font.GothamBold
CloseBtn.TextSize       = 13
CloseBtn.BorderSizePixel = 0
CloseBtn.ZIndex         = 7
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 10)
CloseBtn.MouseButton1Click:Connect(function()
    Main.Visible = not Main.Visible
    toast(Main.Visible and "Panel opened" or "Panel hidden", CFG.Accent, "🐾")
end)
CloseBtn.MouseEnter:Connect(function()
    tw(CloseBtn, EaseOutF, { BackgroundColor3 = CFG.AccentRed, TextColor3 = Color3.new(1,1,1) })
end)
CloseBtn.MouseLeave:Connect(function()
    tw(CloseBtn, EaseOutF, { BackgroundColor3 = CFG.Surface3, TextColor3 = CFG.SubText })
end)

-- Header drag pill
local DragPill = Instance.new("Frame", Header)
DragPill.Size          = UDim2.new(0, 32, 0, 3)
DragPill.AnchorPoint   = Vector2.new(0.5, 1)
DragPill.Position      = UDim2.new(0.5, 0, 1, -2)
DragPill.BackgroundColor3 = CFG.Border
DragPill.BorderSizePixel = 0
DragPill.ZIndex        = 7
Instance.new("UICorner", DragPill).CornerRadius = UDim.new(1, 0)

-- ── DRAG ─────────────────────────────────────────────────────────
local _drag, _ds, _do2
Header.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        _drag = true; _ds = inp.Position; _do2 = Main.Position
    end
end)
track(UserInputService.InputChanged:Connect(function(inp)
    if _drag and (inp.UserInputType == Enum.UserInputType.MouseMovement
               or inp.UserInputType == Enum.UserInputType.Touch) then
        local d = inp.Position - _ds
        Main.Position = UDim2.new(_do2.X.Scale, _do2.X.Offset+d.X, _do2.Y.Scale, _do2.Y.Offset+d.Y)
    end
end))
track(UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then _drag = false end
end))

-- ── CONTENT FRAME ─────────────────────────────────────────────────
local ContentFrame = Instance.new("Frame", Main)
ContentFrame.Position        = UDim2.new(0, 0, 0, HEADER_H)
ContentFrame.Size            = UDim2.new(1, 0, 1, -HEADER_H - TAB_H)
ContentFrame.BackgroundTransparency = 1
ContentFrame.BorderSizePixel = 0
ContentFrame.ClipsDescendants = true
ContentFrame.ZIndex          = 6

-- ── TAB BAR v5 — pill indicator ───────────────────────────────────
local TabBar = Instance.new("Frame", Main)
TabBar.AnchorPoint     = Vector2.new(0, 1)
TabBar.Position        = UDim2.new(0, 0, 1, 0)
TabBar.Size            = UDim2.new(1, 0, 0, TAB_H)
TabBar.BackgroundColor3 = CFG.Surface
TabBar.BorderSizePixel = 0
TabBar.ZIndex          = 7
Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, DEVICE.Corner)
-- top-corner patch
local TBPatch = Instance.new("Frame", TabBar)
TBPatch.Size           = UDim2.new(1, 0, 0.5, 0)
TBPatch.BackgroundColor3 = CFG.Surface
TBPatch.BorderSizePixel = 0

-- Top separator line
local TabLine = Instance.new("Frame", TabBar)
TabLine.Size           = UDim2.new(1, 0, 0, 1)
TabLine.BackgroundColor3 = CFG.Border
TabLine.BorderSizePixel = 0
TabLine.ZIndex         = 7

local TabLayout = Instance.new("UIListLayout", TabBar)
TabLayout.FillDirection        = Enum.FillDirection.Horizontal
TabLayout.SortOrder            = Enum.SortOrder.LayoutOrder
TabLayout.VerticalAlignment    = Enum.VerticalAlignment.Center
TabLayout.HorizontalAlignment  = Enum.HorizontalAlignment.Center
TabLayout.Padding              = UDim.new(0, 0)

-- Sliding indicator pill
local TabIndicator = Instance.new("Frame", TabBar)
TabIndicator.Size           = UDim2.new(0, PW/4 - 12, 0, 36)
TabIndicator.AnchorPoint    = Vector2.new(0, 0.5)
TabIndicator.Position       = UDim2.new(0, 6, 0.5, 0)
TabIndicator.BackgroundColor3 = CFG.Surface3
TabIndicator.BorderSizePixel = 0
TabIndicator.ZIndex         = 8
Instance.new("UICorner", TabIndicator).CornerRadius = UDim.new(0, 10)
-- top glow line on indicator
local IndGlow = Instance.new("Frame", TabIndicator)
IndGlow.Size           = UDim2.new(0.5, 0, 0, 2)
IndGlow.AnchorPoint    = Vector2.new(0.5, 0)
IndGlow.Position       = UDim2.new(0.5, 0, 0, 0)
IndGlow.BackgroundColor3 = CFG.Accent
IndGlow.BorderSizePixel  = 0
Instance.new("UICorner", IndGlow).CornerRadius = UDim.new(1, 0)

-- ── TAB SYSTEM ────────────────────────────────────────────────────
local _pages, _tabBtns, _tabOrder = {}, {}, 0
local _tabList = {}   -- ordered list for indicator position

local function activateTab(name)
    -- find index for indicator slide
    local idx = 0
    for i, n in ipairs(_tabList) do if n == name then idx = i - 1; break end end
    local slotW = PW / 4
    tw(TabIndicator, Spring, {
        Position = UDim2.new(0, idx * slotW + 6, 0.5, 0)
    })
    for n, pg in pairs(_pages) do pg.Visible = (n == name) end
    for n, bt in pairs(_tabBtns) do
        local on = (n == name)
        local lbl = bt:FindFirstChildOfClass("TextLabel")
        if lbl then
            tw(lbl, EaseOut, {
                TextColor3 = on and CFG.Text or CFG.SubText,
                TextTransparency = on and 0 or 0.2,
            })
        end
    end
end

local function addTab(name, icon)
    _tabOrder = _tabOrder + 1
    _tabList[#_tabList+1] = name
    local btn = Instance.new("TextButton", TabBar)
    btn.LayoutOrder           = _tabOrder
    btn.Size                  = UDim2.new(0, PW/4, 0, TAB_H - 4)
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel       = 0
    btn.ZIndex                = 9
    btn.Text                  = ""
    local bl = Instance.new("TextLabel", btn)
    bl.Size               = UDim2.new(1, 0, 1, 0)
    bl.BackgroundTransparency = 1
    bl.Text               = icon.."\n"..name
    bl.TextColor3         = CFG.SubText
    bl.Font               = Enum.Font.GothamBold
    bl.TextSize           = DEVICE.FontTab
    bl.ZIndex             = 10
    _tabBtns[name] = btn
    local page = Instance.new("ScrollingFrame", ContentFrame)
    page.Size                  = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel       = 0
    page.ScrollBarThickness    = 2
    page.ScrollBarImageColor3  = CFG.Accent
    page.AutomaticCanvasSize   = Enum.AutomaticSize.Y
    page.CanvasSize            = UDim2.new(0, 0, 0, 0)
    page.Visible               = false
    page.ZIndex                = 6
    local ll = Instance.new("UIListLayout", page)
    ll.Padding              = UDim.new(0, 6)
    ll.SortOrder            = Enum.SortOrder.LayoutOrder
    ll.HorizontalAlignment  = Enum.HorizontalAlignment.Center
    local pp = Instance.new("UIPadding", page)
    pp.PaddingTop    = UDim.new(0, 10)
    pp.PaddingLeft   = UDim.new(0, 10)
    pp.PaddingRight  = UDim.new(0, 10)
    pp.PaddingBottom = UDim.new(0, 12)
    _pages[name] = page
    btn.MouseButton1Click:Connect(function() activateTab(name) end)
    return page
end

-- ── UI COMPONENTS v5 ─────────────────────────────────────────────
local _rOrder = 0
local function no() _rOrder = _rOrder+1; return _rOrder end

-- Banner (info strip)
local function banner(page, text, color)
    color = color or CFG.AccentAmber
    local f = Instance.new("Frame", page)
    f.LayoutOrder          = no()
    f.Size                 = UDim2.new(1, 0, 0, 38)
    f.BackgroundColor3     = color
    f.BackgroundTransparency = 0.86
    f.BorderSizePixel      = 0
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
    local accent = Instance.new("Frame", f)
    accent.Size            = UDim2.new(0, 3, 0.65, 0)
    accent.Position        = UDim2.new(0, 0, 0.175, 0)
    accent.BackgroundColor3 = color
    accent.BorderSizePixel = 0
    Instance.new("UICorner", accent).CornerRadius = UDim.new(1, 0)
    local l = Instance.new("TextLabel", f)
    l.Size                 = UDim2.new(1, -18, 1, 0)
    l.Position             = UDim2.new(0, 12, 0, 0)
    l.BackgroundTransparency = 1
    l.Text                 = text
    l.TextColor3           = color
    l.Font                 = Enum.Font.GothamMedium
    l.TextSize             = 9
    l.TextXAlignment       = Enum.TextXAlignment.Left
    l.TextWrapped          = true
end

-- Section divider
local function div(page, label)
    local f = Instance.new("Frame", page)
    f.LayoutOrder          = no()
    f.Size                 = UDim2.new(1, 0, 0, 24)
    f.BackgroundTransparency = 1
    f.BorderSizePixel      = 0
    -- left line
    local line = Instance.new("Frame", f)
    line.Size              = UDim2.new(1, 0, 0, 1)
    line.Position          = UDim2.new(0, 0, 0.5, 0)
    line.BackgroundColor3  = CFG.Border
    line.BorderSizePixel   = 0
    local bg = Instance.new("Frame", f)
    bg.Size                = UDim2.new(0, 0, 1, 0)
    bg.BackgroundTransparency = 1
    bg.AutomaticSize       = Enum.AutomaticSize.X
    local l = Instance.new("TextLabel", bg)
    l.Size                 = UDim2.new(0, 0, 1, 0)
    l.AutomaticSize        = Enum.AutomaticSize.X
    l.BackgroundColor3     = CFG.Background
    l.BackgroundTransparency = 0
    l.Text                 = "  "..label:upper().."  "
    l.TextColor3           = CFG.SubText
    l.Font                 = Enum.Font.GothamBold
    l.TextSize             = 9
    l.TextXAlignment       = Enum.TextXAlignment.Left
    l.BorderSizePixel      = 0
end

-- Toggle row v5 — glow on change
local function tog(page, label, key, hint, toastText, toastIcon)
    local RH = DEVICE.RowH + (hint and 14 or 0)
    local row = Instance.new("Frame", page)
    row.LayoutOrder        = no()
    row.Size               = UDim2.new(1, 0, 0, RH)
    row.BackgroundColor3   = CFG.Surface
    row.BorderSizePixel    = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke", row)
    rs.Color               = CFG.Border
    rs.Thickness           = 1
    rs.ApplyStrokeMode     = Enum.ApplyStrokeMode.Border

    local lh = hint and RH - 14 or RH
    local lbl = Instance.new("TextLabel", row)
    lbl.Size               = UDim2.new(1, -68, 0, lh)
    lbl.Position           = UDim2.new(0, 14, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text               = label
    lbl.TextColor3         = CFG.Text
    lbl.Font               = Enum.Font.GothamMedium
    lbl.TextSize           = DEVICE.FontBody
    lbl.TextXAlignment     = Enum.TextXAlignment.Left

    if hint then
        local sl = Instance.new("TextLabel", row)
        sl.Size            = UDim2.new(1, -68, 0, 16)
        sl.Position        = UDim2.new(0, 14, 0, lh - 2)
        sl.BackgroundTransparency = 1
        sl.Text            = hint
        sl.TextColor3      = CFG.SubText
        sl.Font            = Enum.Font.Gotham
        sl.TextSize        = DEVICE.FontSub
        sl.TextXAlignment  = Enum.TextXAlignment.Left
    end

    -- Toggle pill
    local pill = Instance.new("Frame", row)
    pill.Size              = UDim2.new(0, 46, 0, 26)
    pill.AnchorPoint       = Vector2.new(1, 0.5)
    pill.Position          = UDim2.new(1, -12, 0.5, 0)
    pill.BackgroundColor3  = CFG.Muted
    pill.BorderSizePixel   = 0
    Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

    -- Pill glow stroke
    local pillGlow = Instance.new("UIStroke", pill)
    pillGlow.Color         = CFG.Accent
    pillGlow.Thickness     = 1.5
    pillGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    pillGlow.Transparency  = 1  -- hidden by default

    local knob = Instance.new("Frame", pill)
    knob.Size              = UDim2.new(0, 18, 0, 18)
    knob.AnchorPoint       = Vector2.new(0.5, 0.5)
    knob.Position          = UDim2.new(0, 14, 0.5, 0)
    knob.BackgroundColor3  = CFG.SubText
    knob.BorderSizePixel   = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function refresh(animate)
        local on = CFG[key]
        local ti = animate and Spring or Linear
        tw(knob, ti, {
            Position          = on and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 14, 0.5, 0),
            BackgroundColor3  = on and Color3.new(1, 1, 1) or CFG.SubText,
            Size              = on and UDim2.new(0, 20, 0, 20) or UDim2.new(0, 18, 0, 18),
        })
        tw(pill, EaseOut, {
            BackgroundColor3 = on and CFG.Accent or CFG.Muted,
        })
        -- glow flash
        if animate then
            pillGlow.Color       = on and CFG.AccentGreen or CFG.AccentRed
            pillGlow.Transparency = 0
            task.delay(0.4, function()
                tw(pillGlow, EaseOut, { Transparency = 1 })
            end)
        else
            pillGlow.Transparency = 1
        end
        -- border flash on row
        if animate then
            rs.Color = on and CFG.AccentGreen or CFG.AccentRed
            task.delay(0.5, function()
                pcall(function() tw(rs, EaseOut, { Color = CFG.Border }) end)
            end)
        end
    end

    local btn = Instance.new("TextButton", row)
    btn.Size               = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text               = ""
    btn.MouseButton1Click:Connect(function()
        CFG[key] = not CFG[key]
        refresh(true)
        local on = CFG[key]
        toast(
            (toastText or label).." "..(on and "ON" or "OFF"),
            on and CFG.AccentGreen or CFG.AccentRed,
            toastIcon or (on and "✓" or "✗")
        )
    end)
    -- hover
    btn.MouseEnter:Connect(function()
        tw(row, EaseOutF, { BackgroundColor3 = CFG.Surface2 })
    end)
    btn.MouseLeave:Connect(function()
        tw(row, EaseOutF, { BackgroundColor3 = CFG.Surface })
    end)
    refresh(false)
end

-- Slider row v5 — handle glow on drag
local function sld(page, label, key, minV, maxV, fmt)
    local row = Instance.new("Frame", page)
    row.LayoutOrder        = no()
    row.Size               = UDim2.new(1, 0, 0, DEVICE.SliderH)
    row.BackgroundColor3   = CFG.Surface
    row.BorderSizePixel    = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, DEVICE.SmallCorner)
    local rs = Instance.new("UIStroke", row)
    rs.Color               = CFG.Border
    rs.Thickness           = 1
    rs.ApplyStrokeMode     = Enum.ApplyStrokeMode.Border

    local lbl = Instance.new("TextLabel", row)
    lbl.Size               = UDim2.new(0.6, 0, 0, 24)
    lbl.Position           = UDim2.new(0, 14, 0, 8)
    lbl.BackgroundTransparency = 1
    lbl.Text               = label
    lbl.TextColor3         = CFG.Text
    lbl.Font               = Enum.Font.GothamMedium
    lbl.TextSize           = DEVICE.FontBody
    lbl.TextXAlignment     = Enum.TextXAlignment.Left

    local vl = Instance.new("TextLabel", row)
    vl.Size                = UDim2.new(0.36, 0, 0, 24)
    vl.Position            = UDim2.new(0.62, 0, 0, 8)
    vl.BackgroundTransparency = 1
    vl.TextColor3          = CFG.Accent
    vl.Font                = Enum.Font.GothamBold
    vl.TextSize            = DEVICE.FontBody
    vl.TextXAlignment      = Enum.TextXAlignment.Right

    -- Track
    local trackBg = Instance.new("Frame", row)
    trackBg.Position       = UDim2.new(0, 14, 0, 40)
    trackBg.Size           = UDim2.new(1, -28, 0, 5)
    trackBg.BackgroundColor3 = CFG.Muted
    trackBg.BorderSizePixel = 0
    Instance.new("UICorner", trackBg).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame", trackBg)
    fill.BackgroundColor3  = CFG.Accent
    fill.BorderSizePixel   = 0
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    -- Handle
    local handle = Instance.new("Frame", trackBg)
    handle.Size            = UDim2.new(0, 18, 0, 18)
    handle.AnchorPoint     = Vector2.new(0.5, 0.5)
    handle.BackgroundColor3 = Color3.new(1, 1, 1)
    handle.BorderSizePixel = 0
    Instance.new("UICorner", handle).CornerRadius = UDim.new(1, 0)
    -- Handle shadow ring
    local hRing = Instance.new("UIStroke", handle)
    hRing.Color            = CFG.Accent
    hRing.Thickness        = 2
    hRing.ApplyStrokeMode  = Enum.ApplyStrokeMode.Border
    hRing.Transparency     = 1

    local function disp(v)
        local t = (v - minV) / (maxV - minV)
        fill.Size          = UDim2.new(t, 0, 1, 0)
        handle.Position    = UDim2.new(t, 0, 0.5, 0)
        vl.Text            = string.format(fmt or "%d", v)
        fill.BackgroundColor3 = lerpColor(CFG.AccentGreen, CFG.Accent, t)
    end
    disp(CFG[key] or minV)

    local hb = Instance.new("TextButton", trackBg)
    hb.Size                = UDim2.new(1, 24, 0, 36)
    hb.Position            = UDim2.new(0, -12, 0.5, -18)
    hb.BackgroundTransparency = 1
    hb.Text                = ""
    hb.ZIndex              = 8

    local sliding = false
    local function slideAt(x)
        local t = math.clamp((x - trackBg.AbsolutePosition.X) / trackBg.AbsoluteSize.X, 0, 1)
        CFG[key] = math.floor(minV + t * (maxV - minV) + 0.5)
        disp(CFG[key])
    end

    hb.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            sliding = true
            slideAt(i.Position.X)
            -- handle glow on
            tw(handle, SpringF, { Size = UDim2.new(0, 22, 0, 22) })
            tw(hRing, EaseOutF, { Transparency = 0.2 })
            tw(row, EaseOutF, { BackgroundColor3 = CFG.Surface2 })
        end
    end)
    hb.InputChanged:Connect(function(i)
        if sliding and (i.UserInputType == Enum.UserInputType.MouseMovement
                     or i.UserInputType == Enum.UserInputType.Touch) then
            slideAt(i.Position.X)
        end
    end)
    hb.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            sliding = false
            tw(handle, Spring, { Size = UDim2.new(0, 18, 0, 18) })
            tw(hRing, EaseOut, { Transparency = 1 })
            tw(row, EaseOutF, { BackgroundColor3 = CFG.Surface })
        end
    end)
end

-- ══════════════════════════════════════════════════════════════════
--  POPULATE TABS
-- ══════════════════════════════════════════════════════════════════

local pgC = addTab("Combat","⚔️")
banner(pgC, "⚡ Bite range hard-capped at 10st — matches server validation window", CFG.AccentGreen)
div(pgC,"Hunt")
tog(pgC,"Auto Hunt",    "AutoHunt",    "Tween chase + bite, range ≤10st",  "Auto Hunt",  "🗡")
tog(pgC,"Stealth Mode", "StealthHunt", "Gaussian delay + position noise",  "Stealth",    "🥷")
tog(pgC,"NPC Only",     "HuntNPCOnly", "Skip players as targets")
div(pgC,"Bite Timing")
sld(pgC,"CD Min (s)",   "BiteCDMin",   5, 20, "%.1f s")
sld(pgC,"CD Max (s)",   "BiteCDMax",   8, 30, "%.1f s")
div(pgC,"Aim")
tog(pgC,"Silent Aim",   "SilentAim",   "Camera-only, server-invisible",    "Silent Aim", "🎯")
sld(pgC,"Aim Radius",   "SilentAimRadius", 20, 200, "%d st")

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
div(pgS,"Safety")
tog(pgS,"Safe Mode",    "SafeMode",        "Extra Gaussian jitter on all timers")
tog(pgS,"Pause Unfocus","PauseOnUnfocus",  "Stop automation on window blur")
tog(pgS,"Anti-Log",     "AntiLogDetect",   "Suppress debug output")

local pgV = addTab("ESP","👁")
banner(pgV, "✅ All visual features are 100% client-side — server cannot detect", CFG.AccentGreen)
div(pgV,"ESP")
tog(pgV,"ESP",          "ESPEnabled", "Billboard tags on all targets",    "ESP",        "👁")
tog(pgV,"Show NPCs",    "ESPNPCs",    "NPC tags — HP bar, distance")
tog(pgV,"Show Players", "ESPPlayers", "Player tags — HP, Growth, dist")
sld(pgV,"ESP Distance", "ESPDistance", 50, 800, "%d st")
div(pgV,"HUD")
tog(pgV,"Growth HUD",   "GrowthHUD",  "Multi-stat bars + budget counter", "Growth HUD", "🌱")
div(pgV,"Lighting")
tog(pgV,"Fullbright",   "Fullbright", "Remove shadow / darkness (5s tick)","Fullbright","☀️")

local pgI = addTab("Info","🛡")
banner(pgI, "v5.0 REMASTER — full UI redesign, all v4.1 logic preserved", CFG.AccentGreen)
banner(pgI, "Gaussian jitter on all timers — no recognizable timing pattern", CFG.Accent)
banner(pgI, "Idle drift pauses automation every 8–25s for 0.4–2.1s randomly", CFG.Accent)
banner(pgI, "Action budget: max 180 remote fires/hour. HUD shows live count.", CFG.AccentAmber)
banner(pgI, "F6 = panic stop all  ·  RightCtrl = toggle panel  ·  F9 = hunt  ·  F8 = ESP", CFG.SubText)

activateTab("Combat")

-- ══════════════════════════════════════════════════════════════════
--  KEYBINDS
-- ══════════════════════════════════════════════════════════════════

track(UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == Enum.KeyCode.RightControl then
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
        CFG.AutoHunt   = false; CFG.AutoEat    = false
        CFG.AutoDrink  = false; CFG.AutoGrowth = false
        CFG.AmberFarm  = false; CFG.SilentAim  = false
        toast("All features OFF — panic stop", CFG.AccentRed, "🛑")
    end
end))

-- ══════════════════════════════════════════════════════════════════
--  UNLOAD
-- ══════════════════════════════════════════════════════════════════

function _G.FERAL.Unload()
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    CFG.Fullbright = false; runFullbright(0)
    for _, e in pairs(_esp) do pcall(function() e.bb:Destroy() end) end
    _esp = {}
    local gui = HOST:FindFirstChild("FERAL_HUB")
    if gui then gui:Destroy() end
    _G.FERAL = nil
end

-- ══════════════════════════════════════════════════════════════════
--  BOOT
-- ══════════════════════════════════════════════════════════════════

refreshWorldCache()
toast("FERAL v5.0 — remastered & ready", CFG.AccentGreen, "🐾")
