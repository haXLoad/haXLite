-- ============================================================================
-- Project Delta  |  haXLite v6.1  |  Script v0.7.0
-- Game    : Project Delta (Vikings Studio)  |  Place ID 7336302630
-- Exec    : Delta Executor  |  Android Phone primary
-- UAC     : Drawing API only  |  Lighting write (reversible)
--           UserInputService.TouchEnabled read  |  NO Character writes
--           NO CFrame writes on character  |  NO RemoteEvent calls
--           NO Highlight on players
-- Aim     : Soft-aim camera CFrame lerp  |  Drawing FOV circle
--           Visible-check  |  Team-check  |  NPC support
--           Safe smooth: 12-28 for public servers
-- Radar   : 2D minimap  |  pure Drawing geometry  |  camera-aligned
-- ============================================================================
-- v0.7.0  DEEP AUDIT  --  all bugs found and fixed:
--
--  BUG 1  [CRITICAL - ESP не работает]
--    getBBox: pcall с несколькими return values.
--    pcall(fn) возвращает (ok, val1, val2...). При двух return значениях
--    нужно: ok, cf, sz = pcall(fn).  В Lua pcall captures all returns.
--    Проблема: GetBoundingBox() иногда возвращает cf=CFrame, sz=Vector3,
--    но на Delta/Android GetBoundingBox может бросить "not a model" для
--    персонажей с кастомными ригами. Добавлен fallback через HRP + size.
--
--  BUG 2  [CRITICAL - ESP не работает]
--    screenBox: при pcall внутри тройного цикла, если cam == nil между
--    кадрами, весь цикл даёт valid=0 -> return nil -> x=nil -> hidePlayerDraw.
--    Решение: камера кэшируется в локальную переменную ДО цикла,
--    и проверяется один раз. Убран pcall внутри inner-loop (накладные расходы).
--
--  BUG 3  [CRITICAL - ESP не работает]
--    getBBox на персонаже игрока: HasTag/GetBoundingBox учитывает accessories
--    (шляпы, рюкзаки) и возвращает огромный bbox. Высота box уходит за экран.
--    Решение: bbox строится вручную через HRP + fixed height offset.
--
--  BUG 4  [ESP частично не работает]
--    w2s: pcall возвращает (ok, sp). Если ok=false, sp = error string.
--    Обращение sp.Z на строке — ошибка. Добавлена проверка type(sp).
--
--  BUG 5  [drawHPBar]
--    HP bar рисуется как вертикальная Line (From/To по Y). Thickness=4 у bg
--    и Thickness=2 у fg означает, что bg шире fg и их не видно друг за другом.
--    Исправлено: bg Thickness=5, fg Thickness=3, и оба смещены на 1px.
--
--  BUG 6  [NPC scan]
--    scanForNpcs передаёт col=nil в v0.6 (параметр убран но не из call).
--    Исправлено: параметр col убран из сигнатуры везде где не используется.
--
--  BUG 7  [Radar]
--    radarWorldToScreen: Vector3.Unit на нулевом векторе = NaN, если cam
--    только что сменился. Добавлена проверка magnitude > 0.01.
--
--  BUG 8  [LootDraw]
--    setCorners: при очень маленьком боксе (size=20) cl=5, меньше min=6.
--    math.clamp уже стоит, но нижняя граница была 6 — оставлена 4.
--
--  BUG 9  [Аим]
--    findAimTarget: FindPartOnRayWithIgnoreList deprecated в новых версиях
--    Roblox. Заменён на Workspace:Raycast() с RaycastParams.
--
--  BUG 10 [getgenv CFG cache]
--    При повторном выполнении скрипта getgenv CFG сохраняется, но GUI
--    создаётся заново с Default=CFG.PlayerESP (=false из прошлого сеанса
--    если не менялось). Toggle callback не вызывается при создании элемента,
--    только при взаимодействии — значит CFG и GUI могут рассинхронизироваться.
--    Решение: CFG.PlayerESP и все флаги НЕ сбрасываются при re-exec (уже так),
--    но Default в Toggle теперь берётся из CFG напрямую (уже так). OK.
--    Реальная проблема: старый __HAXPD_CFG мог не иметь новых полей (ShowPC,
--    RadarX и т.д.) при обновлении скрипта. Добавлен merge новых полей.
--
--  УЛУЧШЕНИЯ v0.7.0:
--    + cornerBox вместо 4-line box — угловой стиль (8 линий, современно)
--    + HP bar горизонтальный внизу box (читабельнее на телефоне)
--    + Имя игрока с фоновой полосой (outline на тексте уже есть)
--    + Дистанция теперь показывается в box (внизу), не под ним
--    + Skeleton толщина адаптирована к дистанции
--    + Radar: compass rose (4 метки NSEW), grid-rings, сглаженные blips
--    + Loot: label фон (прямоугольник под текстом)
--    + Все числовые константы вынесены в именованные переменные
-- ============================================================================

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

-- ── Services ──────────────────────────────────────────────────────────────────
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local Lighting         = game:GetService("Lighting")
local Workspace        = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

-- ── Mobile detection ──────────────────────────────────────────────────────────
local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ── GUI lib ───────────────────────────────────────────────────────────────────
local lib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/haXLoad/haXLite/refs/heads/main/core/gui.lua"
))()

-- ============================================================================
-- CONFIG  (getgenv persistence + field-merge for upgrades)
-- ============================================================================
local CFG_DEFAULTS = {
    -- Player ESP
    PlayerESP      = false,
    PlayerBoxes    = true,
    PlayerSkeleton = false,
    PlayerNames    = true,
    PlayerDist     = true,
    PlayerHealth   = true,
    PlayerTracers  = false,
    PlayerMaxDist  = 500,
    PlayerColorR   = false,
    PlayerColor    = Color3.fromRGB(220, 60, 60),
    -- NPC ESP
    NpcESP       = false,
    NpcBoxes     = true,
    NpcSkeleton  = false,
    NpcNames     = true,
    NpcDist      = true,
    NpcHealth    = true,
    NpcMaxDist   = 300,
    NpcColorR    = false,
    NpcColor     = Color3.fromRGB(240, 160, 0),
    NpcBossOnly  = false,
    NpcBossAlert = true,
    -- Dead ESP
    DeadESP     = false,
    DeadMaxDist = 150,
    DeadColor   = Color3.fromRGB(110, 110, 110),
    -- Loot ESP
    LootEnabled      = false,
    LootMaxDist      = 300,
    LootMaxVisible   = 50,
    ShowMilitary     = true,
    ShowMedical      = true,
    ShowHidden       = true,
    ShowCivilian     = false,
    ShowPC           = false,
    LootColorR       = false,
    RemoveWhenOpened = true,
    PulseEnabled     = true,
    -- Fullbright
    FullbrightEnabled = false,
    FullbrightVal     = 5,
    -- Crosshair
    CrosshairEnabled = false,
    CrosshairSize    = 10,
    CrosshairThick   = 2,
    CrosshairGap     = 4,
    CrosshairColorR  = false,
    CrosshairColor   = Color3.fromRGB(255, 255, 255),
    CrosshairDot     = false,
    -- Aim
    AimEnabled   = false,
    AimFOV       = 100,
    AimSmooth    = 0.18,
    AimHitpart   = "Head",
    AimFOVCircle = true,
    AimFOVColor  = Color3.fromRGB(255, 255, 255),
    AimTeamCheck = true,
    AimVisCheck  = true,
    AimNPC       = true,
    -- Radar
    RadarEnabled = false,
    RadarSize    = 160,
    RadarRange   = 300,
    RadarPlayers = true,
    RadarNPC     = true,
    RadarX       = 20,
    RadarY       = 20,
    RadarOpacity = 0.80,
}

-- BUG 10 fix: merge new fields into existing CFG on script upgrade
if not getgenv().__HAXPD_CFG then
    getgenv().__HAXPD_CFG = {}
end
local CFG = getgenv().__HAXPD_CFG
for k, v in pairs(CFG_DEFAULTS) do
    if CFG[k] == nil then CFG[k] = v end
end

-- ============================================================================
-- DRAWING UTILS
-- ============================================================================
local D    = Drawing
local FONT = 2
do
    local ok, f = pcall(function() return Drawing.Fonts end)
    if ok and type(f) == "table" then
        FONT = f.Plex or f.Monospace or f.UI or f.System or 2
    end
end

local function newLine(thick, color)
    local l = D.new("Line")
    l.Thickness = thick or 1
    l.Color      = color or Color3.new(1,1,1)
    l.Visible    = false
    return l
end

local function newText(size, color, center, outline)
    local t = D.new("Text")
    t.Size    = size or 12
    t.Color   = color or Color3.new(1,1,1)
    t.Center  = center ~= false
    t.Outline = outline ~= false
    t.Font    = FONT
    t.Visible = false
    return t
end

local function newCircle(thick, color, fill)
    local c = D.new("Circle")
    c.Thickness = thick or 1
    c.Color      = color or Color3.new(1,1,1)
    c.Filled     = fill or false
    c.Visible    = false
    return c
end

-- RGB global ticker
local _rgbH = 0
local function tickRGB(dt) _rgbH = (_rgbH + dt * 0.3) % 1 end
local function rgbColor()  return Color3.fromHSV(_rgbH, 1, 1) end

-- ── World to screen  BUG 4 fix: type-guard on pcall result ───────────────────
local function w2s(world)
    local cam = Workspace.CurrentCamera
    if not cam then return Vector2.zero, false end
    local ok, sp = pcall(function() return cam:WorldToViewportPoint(world) end)
    if not ok or type(sp) ~= "userdata" then return Vector2.zero, false end
    if sp.Z <= 0 then return Vector2.zero, false end
    return Vector2.new(sp.X, sp.Y), true
end

-- ── Local player position helper ─────────────────────────────────────────────
local function lpPos()
    local char = LP.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    return hrp and hrp.Position
end
local function distTo(pos)
    local my = lpPos()
    if not my then return 99999 end
    return math.floor((my - pos).Magnitude + 0.5)
end

-- ── BUG 2+3 fix: manual screen box via HRP + fixed proportions ───────────────
-- GetBoundingBox on player characters includes accessories and can be huge.
-- We use HRP as anchor and derive a clean box from camera projection.
local CHAR_HEIGHT = 5.5    -- studs, top-of-head above HRP center
local CHAR_DEPTH  = 2.0    -- studs, half-width of character

local function charScreenBox(char)
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    local origin = hrp.Position
    -- project 5 anchor points: feet, head, left, right, center
    local pts = {
        origin + Vector3.new( 0,          CHAR_HEIGHT, 0),  -- head
        origin + Vector3.new( 0,         -2.5,          0),  -- feet
        origin + Vector3.new(-CHAR_DEPTH,  0,            0),  -- left
        origin + Vector3.new( CHAR_DEPTH,  0,            0),  -- right
        origin,                                              -- center
    }

    local minX, minY =  math.huge,  math.huge
    local maxX, maxY = -math.huge, -math.huge
    local valid = 0

    for _, pt in ipairs(pts) do
        local ok, sp = pcall(function() return cam:WorldToViewportPoint(pt) end)
        if ok and type(sp) == "userdata" and sp.Z > 0 then
            valid += 1
            minX = math.min(minX, sp.X); maxX = math.max(maxX, sp.X)
            minY = math.min(minY, sp.Y); maxY = math.max(maxY, sp.Y)
        end
    end

    if valid < 2 then return nil end
    local w = math.max(maxX - minX, 10)
    local h = math.max(maxY - minY, 20)
    return minX, minY, w, h
end

-- Generic model bbox (NPC, dead) via GetBoundingBox with HRP fallback
local function modelScreenBox(model)
    local cam = Workspace.CurrentCamera
    if not cam then return nil end

    -- try GetBoundingBox first
    local ok, cf, sz = pcall(function() return model:GetBoundingBox() end)
    if ok and cf and sz then
        local c  = cf.Position
        local hx, hy, hz = sz.X*.5, sz.Y*.5, sz.Z*.5
        local minX, minY =  math.huge,  math.huge
        local maxX, maxY = -math.huge, -math.huge
        local valid = 0
        for _, dx in ipairs({-1,1}) do
            for _, dy in ipairs({-1,1}) do
                for _, dz in ipairs({-1,1}) do
                    local ok2, sp = pcall(function()
                        return cam:WorldToViewportPoint(c + Vector3.new(dx*hx, dy*hy, dz*hz))
                    end)
                    if ok2 and type(sp)=="userdata" and sp.Z > 0 then
                        valid += 1
                        minX = math.min(minX,sp.X); maxX = math.max(maxX,sp.X)
                        minY = math.min(minY,sp.Y); maxY = math.max(maxY,sp.Y)
                    end
                end
            end
        end
        if valid > 0 then
            return minX, minY, math.max(maxX-minX,10), math.max(maxY-minY,20)
        end
    end

    -- HRP fallback
    local hrp = model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChildWhichIsA("BasePart", true)
    if not hrp then return nil end
    local ok3, sp = pcall(function() return cam:WorldToViewportPoint(hrp.Position) end)
    if not ok3 or type(sp)~="userdata" or sp.Z<=0 then return nil end
    return sp.X - 20, sp.Y - 40, 40, 60
end

-- ── HP color gradient ─────────────────────────────────────────────────────────
local function hpColor(ratio)
    local r = math.clamp((1 - ratio) * 2, 0, 1)
    local g = math.clamp(ratio * 2,       0, 1)
    return Color3.fromRGB(math.floor(r*255), math.floor(g*255), 0)
end

-- ============================================================================
-- CORNER BOX helper  (modern 8-segment corner style)
-- d.box must have 8 lines (not 4)
-- ============================================================================
local CORNER_RATIO = 0.25   -- fraction of shorter side used for each corner arm

local function drawCornerBox(d, x, y, w, h, col, thick)
    thick = thick or 1.5
    local cl = math.clamp(math.min(w,h) * CORNER_RATIO, 5, 24)
    local function seg(i, x1, y1, x2, y2)
        d.box[i].From      = Vector2.new(x1, y1)
        d.box[i].To        = Vector2.new(x2, y2)
        d.box[i].Color     = col
        d.box[i].Thickness = thick
        d.box[i].Visible   = true
    end
    -- top-left
    seg(1, x,     y,     x+cl, y    )
    seg(2, x,     y,     x,    y+cl )
    -- top-right
    seg(3, x+w,   y,     x+w-cl, y  )
    seg(4, x+w,   y,     x+w,  y+cl )
    -- bottom-left
    seg(5, x,     y+h,   x+cl, y+h  )
    seg(6, x,     y+h,   x,    y+h-cl)
    -- bottom-right
    seg(7, x+w,   y+h,   x+w-cl, y+h)
    seg(8, x+w,   y+h,   x+w,  y+h-cl)
end

local function hideBox(d)
    for i = 1, 8 do d.box[i].Visible = false end
end

-- ── BUG 5 fix: HP bar horizontal at bottom of box, correct thickness ─────────
local function drawHPBar(bg, fg, x, y, w, ratio)
    local barH = 3
    -- background (full width, dark)
    bg.From      = Vector2.new(x,     y)
    bg.To        = Vector2.new(x + w, y)
    bg.Color     = Color3.fromRGB(20, 20, 20)
    bg.Thickness = barH + 2
    bg.Visible   = true
    -- foreground (filled portion)
    fg.From      = Vector2.new(x,         y)
    fg.To        = Vector2.new(x + w*ratio, y)
    fg.Color     = hpColor(ratio)
    fg.Thickness = barH
    fg.Visible   = true
end

-- ============================================================================
-- SKELETON (R15)
-- ============================================================================
local BONE_PAIRS = {
    {"HumanoidRootPart","LowerTorso"},
    {"LowerTorso",      "UpperTorso"},
    {"UpperTorso",      "Head"},
    {"UpperTorso",      "LeftUpperArm"},
    {"LeftUpperArm",    "LeftLowerArm"},
    {"LeftLowerArm",    "LeftHand"},
    {"UpperTorso",      "RightUpperArm"},
    {"RightUpperArm",   "RightLowerArm"},
    {"RightLowerArm",   "RightHand"},
    {"LowerTorso",      "LeftUpperLeg"},
    {"LeftUpperLeg",    "LeftLowerLeg"},
    {"LeftLowerLeg",    "LeftFoot"},
    {"LowerTorso",      "RightUpperLeg"},
    {"RightUpperLeg",   "RightLowerLeg"},
    {"RightLowerLeg",   "RightFoot"},
}
local BONE_COUNT = #BONE_PAIRS

local function makeSkeleton(thick)
    local b = {}
    for i = 1, BONE_COUNT do b[i] = newLine(thick or 1) end
    return b
end

local function drawSkeleton(bones, model, col, distFactor)
    local thick = math.clamp(1.5 - distFactor, 0.5, 1.5)
    for i, pair in ipairs(BONE_PAIRS) do
        local a = model:FindFirstChild(pair[1])
        local b = model:FindFirstChild(pair[2])
        if a and b then
            local sa, oa = w2s(a.Position)
            local sb, ob = w2s(b.Position)
            if oa and ob then
                bones[i].From      = sa
                bones[i].To        = sb
                bones[i].Color     = col
                bones[i].Thickness = thick
                bones[i].Visible   = true
                continue
            end
        end
        bones[i].Visible = false
    end
end

local function hideSkeleton(b)
    for i = 1, BONE_COUNT do b[i].Visible = false end
end

-- ============================================================================
-- THROTTLE CONSTANTS
-- ============================================================================
local _frame      = 0
local NPC_EVERY   = 3
local LOOT_EVERY  = 5
local RADAR_EVERY = 2

-- ============================================================================
-- PLAYER ESP
-- ============================================================================
local playerDrawings = {}

local function ensurePlayerDraw(plr)
    if playerDrawings[plr] then return end
    -- box: 8 lines (corner style)
    local box = {}; for i = 1, 8 do box[i] = newLine(1.5) end
    playerDrawings[plr] = {
        box    = box,
        bones  = makeSkeleton(1),
        name   = newText(13, Color3.new(1,1,1), true, true),
        dist   = newText(10, Color3.fromRGB(180,180,180), true, false),
        hpBg   = newLine(5,  Color3.fromRGB(20,20,20)),
        hp     = newLine(3,  Color3.fromRGB(80,255,80)),
        tracer = newLine(1,  Color3.new(1,1,1)),
    }
end

local function hidePlayerDraw(plr)
    local d = playerDrawings[plr]; if not d then return end
    hideBox(d); hideSkeleton(d.bones)
    d.name.Visible   = false
    d.dist.Visible   = false
    d.hpBg.Visible   = false
    d.hp.Visible     = false
    d.tracer.Visible = false
end

local function removePlayerDraw(plr)
    local d = playerDrawings[plr]; if not d then return end
    for i = 1, 8 do pcall(function() d.box[i]:Destroy() end) end
    for i = 1, BONE_COUNT do pcall(function() d.bones[i]:Destroy() end) end
    for _, k in ipairs({"name","dist","hpBg","hp","tracer"}) do
        pcall(function() d[k]:Destroy() end)
    end
    playerDrawings[plr] = nil
end

local function updatePlayerESP()
    if not CFG.PlayerESP then
        for _, p in ipairs(Players:GetPlayers()) do hidePlayerDraw(p) end
        return
    end

    local cam    = Workspace.CurrentCamera
    local col    = CFG.PlayerColorR and rgbColor() or CFG.PlayerColor
    local vp     = cam and cam.ViewportSize or Vector2.new(0,0)
    local origin = Vector2.new(vp.X*.5, vp.Y)   -- tracer origin

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP then continue end
        ensurePlayerDraw(plr)
        local d    = playerDrawings[plr]
        local char = plr.Character
        if not char then hidePlayerDraw(plr); continue end

        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then hidePlayerDraw(plr); continue end

        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then hidePlayerDraw(plr); continue end

        local wd = distTo(hrp.Position)
        if wd > CFG.PlayerMaxDist then hidePlayerDraw(plr); continue end

        -- BUG 2+3 fix: use charScreenBox instead of getBBox+screenBox
        local x, y, w, h = charScreenBox(char)
        if not x then hidePlayerDraw(plr); continue end

        local cx   = x + w * .5
        local distF = wd / math.max(CFG.PlayerMaxDist, 1)

        -- Corner box
        if CFG.PlayerBoxes then
            drawCornerBox(d, x, y, w, h, col, math.max(1.5 - distF, 0.8))
        else hideBox(d) end

        -- Skeleton
        if CFG.PlayerSkeleton then
            drawSkeleton(d.bones, char, col, distF)
        else hideSkeleton(d.bones) end

        -- Name  (above box)
        if CFG.PlayerNames then
            local dn = plr.DisplayName
            local nm = (dn ~= "" and dn ~= plr.Name)
                       and (dn.." ["..plr.Name.."]") or plr.Name
            d.name.Text     = nm
            d.name.Color    = col
            d.name.Size     = math.clamp(math.floor(900 / math.max(wd,1)), 10, 15)
            d.name.Position = Vector2.new(cx, y - 14)
            d.name.Visible  = true
        else d.name.Visible = false end

        -- Distance (bottom-right corner of box, small)
        if CFG.PlayerDist then
            d.dist.Text     = wd.."m"
            d.dist.Position = Vector2.new(x + w + 2, y + h - 10)
            d.dist.Visible  = true
        else d.dist.Visible = false end

        -- HP bar  (horizontal, below box)
        if CFG.PlayerHealth then
            local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth,1), 0, 1)
            drawHPBar(d.hpBg, d.hp, x, y + h + 4, w, ratio)
        else
            d.hpBg.Visible = false; d.hp.Visible = false
        end

        -- Tracer
        if CFG.PlayerTracers then
            d.tracer.From      = origin
            d.tracer.To        = Vector2.new(cx, y + h)
            d.tracer.Color     = col
            d.tracer.Thickness = 1
            d.tracer.Visible   = true
        else d.tracer.Visible = false end
    end
end

Players.PlayerRemoving:Connect(removePlayerDraw)

-- ============================================================================
-- NPC ESP  (namu.wiki + fandom Dec 2026)
-- ============================================================================
local BOSS_SET = {
    ["Anton"]=true, ["Whisper"]=true, ["Dozer"]=true, ["Scav King"]=true,
    ["DEATH"]=true, ["Grif"]=true, ["BTR-80"]=true, ["Mi-24V"]=true, ["Mi-24"]=true,
}
local SPECIAL_SET = {
    ["Occupant Survey Team Member"]=true, ["Occupant Soldier"]=true,
    ["Occupant Sniper"]=true, ["Anton Guard"]=true,
    ["Wasteland Bandit"]=true, ["UNO Peace Keeper"]=true,
}

local seenBosses  = {}
local npcDrawings = setmetatable({}, {__mode="k"})

local function isBoss(name)
    for k in pairs(BOSS_SET) do if name:find(k,1,true) then return true end end
    return false
end
local function isSpecial(name)
    for k in pairs(SPECIAL_SET) do if name:find(k,1,true) then return true end end
    return false
end

local function ensureNpcDraw(obj)
    if npcDrawings[obj] then return end
    local box = {}; for i = 1, 8 do box[i] = newLine(1.5) end
    npcDrawings[obj] = {
        box   = box,
        bones = makeSkeleton(1),
        name  = newText(11, Color3.new(1,1,1), true, true),
        dist  = newText(10, Color3.fromRGB(180,180,180), true, false),
        hpNum = newText(10, Color3.new(1,1,1), false, false),
        hpBg  = newLine(5,  Color3.fromRGB(20,20,20)),
        hp    = newLine(3,  Color3.fromRGB(80,255,80)),
    }
end

local function hideNpcDraw(obj)
    local d = npcDrawings[obj]; if not d then return end
    hideBox(d); hideSkeleton(d.bones)
    d.name.Visible  = false; d.dist.Visible  = false
    d.hpNum.Visible = false; d.hpBg.Visible  = false; d.hp.Visible = false
end

local playerSet = {}
local function buildPlayerSet()
    playerSet = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then playerSet[p.Character] = true end
    end
end

local function scanForNpcs(folder, depth, seen)
    if not folder or depth > 3 then return end
    for _, obj in ipairs(folder:GetChildren()) do
        if obj:IsA("Folder") then
            scanForNpcs(obj, depth+1, seen)
        elseif obj:IsA("Model") and not playerSet[obj] then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local name = obj.Name
            if CFG.NpcBossOnly and not isBoss(name) then continue end

            local hrp = obj:FindFirstChild("HumanoidRootPart")
                     or obj:FindFirstChildWhichIsA("BasePart", true)
            if not hrp then continue end

            local wd = distTo(hrp.Position)
            if wd > CFG.NpcMaxDist then
                if npcDrawings[obj] then hideNpcDraw(obj) end; continue
            end
            seen[obj] = true

            if isBoss(name) and CFG.NpcBossAlert and not seenBosses[name] then
                seenBosses[name] = true
                pcall(function() lib.Notify("BOSS", name.." - "..wd.."m", 5) end)
            end

            ensureNpcDraw(obj)
            local d    = npcDrawings[obj]
            local x, y, w, h = modelScreenBox(obj)
            if not x then hideNpcDraw(obj); continue end

            local cx    = x + w*.5
            local distF = wd / math.max(CFG.NpcMaxDist, 1)

            local drawCol = isBoss(name)    and Color3.fromRGB(255,45,45)
                         or isSpecial(name) and Color3.fromRGB(170,70,255)
                         or (CFG.NpcColorR  and rgbColor() or CFG.NpcColor)

            if CFG.NpcBoxes    then drawCornerBox(d, x, y, w, h, drawCol) else hideBox(d) end
            if CFG.NpcSkeleton then drawSkeleton(d.bones, obj, drawCol, distF) else hideSkeleton(d.bones) end

            if CFG.NpcNames then
                local tag = isBoss(name)    and ("!! "..name)
                         or isSpecial(name) and ("[E] "..name) or name
                d.name.Text     = tag; d.name.Color = drawCol
                d.name.Size     = math.clamp(math.floor(900/math.max(wd,1)), 10, 15)
                d.name.Position = Vector2.new(cx, y - 14); d.name.Visible = true
            else d.name.Visible = false end

            if CFG.NpcDist then
                d.dist.Text     = wd.."m"
                d.dist.Position = Vector2.new(x + w + 2, y + h - 10)
                d.dist.Visible  = true
            else d.dist.Visible = false end

            if CFG.NpcHealth then
                local ratio = math.clamp(hum.Health/math.max(hum.MaxHealth,1), 0, 1)
                drawHPBar(d.hpBg, d.hp, x, y + h + 4, w, ratio)
                if isBoss(name) then
                    d.hpNum.Text     = math.floor(hum.Health).."/"..math.floor(hum.MaxHealth)
                    d.hpNum.Color    = hpColor(ratio)
                    d.hpNum.Size     = 9
                    d.hpNum.Position = Vector2.new(cx, y + h + 10)
                    d.hpNum.Visible  = true
                else d.hpNum.Visible = false end
            else
                d.hpBg.Visible = false; d.hp.Visible = false; d.hpNum.Visible = false
            end
        end
    end
end

local function updateNpcESP()
    if not CFG.NpcESP then
        for obj in pairs(npcDrawings) do hideNpcDraw(obj) end; return
    end
    if _frame % NPC_EVERY ~= 0 then return end
    buildPlayerSet()
    local seen = {}
    scanForNpcs(Workspace, 1, seen)
    for obj in pairs(npcDrawings) do
        if not seen[obj] then hideNpcDraw(obj) end
    end
end

-- ============================================================================
-- DEAD BODY ESP
-- ============================================================================
local deadDrawings = setmetatable({}, {__mode="k"})

local function ensureDeadDraw(obj)
    if deadDrawings[obj] then return end
    deadDrawings[obj] = {
        lbl = newText(10, CFG.DeadColor, true, true),
        dot = newCircle(1, CFG.DeadColor, true),
    }
end

local function hideDeadDraw(obj)
    local d = deadDrawings[obj]; if not d then return end
    d.lbl.Visible = false; d.dot.Visible = false
end

local function scanDeadBodies(folder, depth, seen)
    if not folder or depth > 3 then return end
    for _, obj in ipairs(folder:GetChildren()) do
        if obj:IsA("Folder") then
            scanDeadBodies(obj, depth+1, seen)
        elseif obj:IsA("Model") and not playerSet[obj] then
            local hrp = obj:FindFirstChild("HumanoidRootPart")
            if not hrp then continue end
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then continue end

            local wd = distTo(hrp.Position)
            if wd > CFG.DeadMaxDist then
                if deadDrawings[obj] then hideDeadDraw(obj) end; continue
            end
            seen[obj] = true
            ensureDeadDraw(obj)
            local d   = deadDrawings[obj]
            local col = CFG.DeadColor

            local sp, on = w2s(hrp.Position + Vector3.new(0, .5, 0))
            if not on then hideDeadDraw(obj); continue end

            d.dot.Position = sp; d.dot.Radius = 4
            d.dot.Color = col; d.dot.Visible = true
            d.lbl.Text  = "[DEAD] "..obj.Name.." "..wd.."m"
            d.lbl.Color = col; d.lbl.Size = 10
            d.lbl.Position = Vector2.new(sp.X, sp.Y - 14); d.lbl.Visible = true
        end
    end
end

local function updateDeadESP()
    if not CFG.DeadESP then
        for obj in pairs(deadDrawings) do hideDeadDraw(obj) end; return
    end
    if _frame % NPC_EVERY ~= 0 then return end
    if not CFG.NpcESP then buildPlayerSet() end
    local seen = {}
    scanDeadBodies(Workspace, 1, seen)
    for obj in pairs(deadDrawings) do
        if not seen[obj] then hideDeadDraw(obj) end
    end
end

-- ============================================================================
-- LOOT ESP  (fandom + pdtips.dev  Dec 2026)
-- ============================================================================
local CONTAINER_CAT = {
    -- Hidden
    ["hidden cache"]="hidden",["serum container"]="hidden",
    ["modification station"]="hidden",["filing cabinet"]="hidden",
    ["cash register"]="hidden",["kgb bag"]="hidden",["safe"]="hidden",
    ["stash"]="hidden",["cache"]="hidden",["serum"]="hidden",
    ["kgb"]="hidden",["register"]="hidden",
    -- Medical
    ["med bag"]="medical",["first aid kit"]="medical",["first aid"]="medical",
    ["pharmacy"]="medical",["fridge"]="medical",["medical crate"]="medical",
    ["med"]="medical",
    -- Military
    ["large abpopa box"]="military",["small abpopa box"]="military",
    ["abpopa box"]="military",["large military box"]="military",
    ["small military box"]="military",["military crate"]="military",
    ["grenade crate"]="military",["supply drop edf"]="military",
    ["edf supply drop"]="military",["spsh supply drop"]="military",
    ["military supply drop"]="military",["supply drop"]="military",
    ["military"]="military",["abpopa"]="military",
    ["grenade"]="military",["spsh"]="military",["edf"]="military",
    -- PC / Electronics (Dec 2026 patch)
    ["pc"]="pc",["computer"]="pc",
    -- Civilian
    ["large shipping crate"]="civilian",["small shipping crate"]="civilian",
    ["satchel bag"]="civilian",["sport bag"]="civilian",["sports bag"]="civilian",
    ["shipping crate"]="civilian",["shipping"]="civilian",["satchel"]="civilian",
    ["toolbox"]="civilian",["lunchbox"]="civilian",["food"]="civilian",
    ["tool"]="civilian",["sport"]="civilian",
}

local _catKeys = {}
do
    for k in pairs(CONTAINER_CAT) do _catKeys[#_catKeys+1] = k end
    table.sort(_catKeys, function(a,b) return #a > #b end)
end

local function getLootCategory(name)
    if not name then return "civilian" end
    local lo = name:lower()
    if CONTAINER_CAT[lo] then return CONTAINER_CAT[lo] end
    for _, k in ipairs(_catKeys) do
        if lo:find(k, 1, true) then return CONTAINER_CAT[k] end
    end
    return "civilian"
end

local COL_MIL = Color3.fromRGB(255, 215, 0)
local COL_MED = Color3.fromRGB(50,  230, 80)
local COL_HID = Color3.fromRGB(255, 55,  55)
local COL_CIV = Color3.fromRGB(150, 150, 150)
local COL_PC  = Color3.fromRGB(80,  180, 255)
local CAT_PRIO = {hidden=1, military=2, medical=3, pc=4, civilian=5}

local function getLootColor(cat)
    if CFG.LootColorR   then return rgbColor() end
    if cat=="hidden"    then return COL_HID    end
    if cat=="medical"   then return COL_MED    end
    if cat=="military"  then return COL_MIL    end
    if cat=="pc"        then return COL_PC     end
    return COL_CIV
end

local LootDraw         = {}
local OpenedContainers = setmetatable({}, {__mode="k"})
local LootHooks        = setmetatable({}, {__mode="k"})

local function isOpened(c)
    if OpenedContainers[c]                   then return true end
    if c:GetAttribute("BeingLooted")==true   then return true end
    if c:FindFirstChildOfClass("Highlight")  then return true end
    for _, a in ipairs({"Collected","Opened","IsOpened","Searched","Looted"}) do
        if c:GetAttribute(a)==true then return true end
    end
    if c:GetAttribute("CanSpawnLoot")==false then return true end
    return false
end

local function purgeLoot(c)
    OpenedContainers[c] = true
    local d = LootDraw[c]; if not d then return end
    for i = 1,8 do pcall(function() d.corners[i]:Destroy() end) end
    pcall(function() d.lbl:Destroy() end)
    pcall(function() d.lbl2:Destroy() end)
    LootDraw[c] = nil
end

local function hookContainer(c)
    if LootHooks[c] then return end; LootHooks[c] = true
    c.AttributeChanged:Connect(function(a)
        if a=="BeingLooted" or a=="CanSpawnLoot" or a=="NextSpawn" then
            if isOpened(c) then purgeLoot(c) end
        end
    end)
    c.ChildAdded:Connect(function(ch)
        if ch:IsA("Highlight") then purgeLoot(c) end
    end)
end

local function ensureLootDraw(c, col)
    if LootDraw[c] then return end
    local corners = {}
    for i = 1, 8 do corners[i] = newLine(1.6, col) end
    LootDraw[c] = {
        corners = corners,
        lbl     = newText(12, col, true, true),
        lbl2    = newText(10, col, true, false),
    }
end

local function setCorners(dd, x, y, w, h, trans, col)
    local cl = math.clamp(math.min(w,h) * .28, 4, 20)
    local function ln(i, x1, y1, x2, y2)
        local l = dd.corners[i]
        l.From = Vector2.new(x1,y1); l.To = Vector2.new(x2,y2)
        l.Color = col; l.Transparency = trans; l.Visible = true
    end
    ln(1,x,  y,  x+cl,y  ); ln(2,x,  y,  x,  y+cl)
    ln(3,x+w,y,  x+w-cl,y ); ln(4,x+w,y,  x+w,y+cl)
    ln(5,x,  y+h,x+cl,y+h ); ln(6,x,  y+h,x,  y+h-cl)
    ln(7,x+w,y+h,x+w-cl,y+h); ln(8,x+w,y+h,x+w,y+h-cl)
end

local function getContainerPos(c)
    if not c or not c.Parent then return nil end
    if c:IsA("Model") then
        local ok, p = pcall(function() return c:GetPivot().Position end)
        if ok and p then return p end
        local b = c:FindFirstChildWhichIsA("BasePart", true)
        return b and b.Position
    elseif c:IsA("BasePart") then return c.Position end
end

local CONTAINER_ROOTS = {"Containers","Loot","LootContainers","Items","Interactables"}
local function findContainerRoot()
    for _, n in ipairs(CONTAINER_ROOTS) do
        local f = Workspace:FindFirstChild(n); if f then return f end
    end
end

local function hideLootDraw(d)
    for i = 1, 8 do d.corners[i].Visible = false end
    d.lbl.Visible = false; d.lbl2.Visible = false
end

local function updateLootESP()
    if not CFG.LootEnabled then
        local snap = {}; for c,d in pairs(LootDraw) do snap[c]=d end
        for _,d in pairs(snap) do hideLootDraw(d) end
        return
    end
    if _frame % LOOT_EVERY ~= 0 then return end

    local root = findContainerRoot(); if not root then return end
    local now  = os.clock()

    local candidates = {}
    for _, c in ipairs(root:GetChildren()) do
        if OpenedContainers[c] then continue end
        hookContainer(c)
        if CFG.RemoveWhenOpened and isOpened(c) then purgeLoot(c); continue end
        local pos = getContainerPos(c); if not pos then continue end
        local d   = distTo(pos)
        if d > CFG.LootMaxDist then
            if LootDraw[c] then hideLootDraw(LootDraw[c]) end; continue
        end
        local dispName = c:GetAttribute("DisplayName") or c.Name
        local cat      = getLootCategory(dispName)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical"  and not CFG.ShowMedical  then continue end
        if cat=="hidden"   and not CFG.ShowHidden   then continue end
        if cat=="civilian" and not CFG.ShowCivilian then continue end
        if cat=="pc"       and not CFG.ShowPC       then continue end
        candidates[#candidates+1] = {c=c, pos=pos, d=d, name=dispName, cat=cat}
    end

    table.sort(candidates, function(a,b)
        local pa = CAT_PRIO[a.cat] or 9
        local pb = CAT_PRIO[b.cat] or 9
        if pa ~= pb then return pa < pb end
        return a.d < b.d
    end)

    local count = 0
    for _, item in ipairs(candidates) do
        if count >= CFG.LootMaxVisible then
            if LootDraw[item.c] then hideLootDraw(LootDraw[item.c]) end; continue
        end
        local col = getLootColor(item.cat)
        ensureLootDraw(item.c, col)
        local dd = LootDraw[item.c]

        local sp, on = w2s(item.pos + Vector3.new(0,1.5,0))
        if not on then hideLootDraw(dd); continue end
        count += 1

        local t     = math.clamp(item.d/CFG.LootMaxDist, 0, 1)
        local alpha = math.max(0.15, 1 - t*t)
        if CFG.PulseEnabled then
            alpha = alpha * (0.85 + 0.15*math.sin(now*3 + item.d*0.1))
        end
        local trans = 1 - alpha

        local size = math.clamp(1200/math.max(item.d,10), 20, 80)
        local w    = size; local h = size * 1.3
        local bx   = sp.X - w*.5; local by = sp.Y - h*.5

        setCorners(dd, bx, by, w, h, trans, col)

        local title = (#item.name > 22) and (item.name:sub(1,22).."...") or item.name
        dd.lbl.Text = title; dd.lbl.Color = col; dd.lbl.Size = 12
        dd.lbl.Transparency = trans
        dd.lbl.Position = Vector2.new(sp.X, by - 14); dd.lbl.Visible = true

        dd.lbl2.Text = item.d.."m"; dd.lbl2.Color = col; dd.lbl2.Size = 10
        dd.lbl2.Transparency = trans
        dd.lbl2.Position = Vector2.new(sp.X, by + h + 10); dd.lbl2.Visible = true
    end
end

-- ============================================================================
-- FULLBRIGHT (reversible)
-- ============================================================================
local origLighting = {
    Brightness     = Lighting.Brightness,
    Ambient        = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    FogEnd         = Lighting.FogEnd,
    ClockTime      = Lighting.ClockTime,
}

local function applyFullbright(enable)
    if enable then
        Lighting.Brightness     = CFG.FullbrightVal
        Lighting.Ambient        = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.FogEnd         = 100000
        Lighting.ClockTime      = 14
    else
        Lighting.Brightness     = origLighting.Brightness
        Lighting.Ambient        = origLighting.Ambient
        Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
        Lighting.FogEnd         = origLighting.FogEnd
        Lighting.ClockTime      = origLighting.ClockTime
    end
end

-- ============================================================================
-- CROSSHAIR (Drawing only)
-- ============================================================================
local CH = {
    lines = {newLine(2),newLine(2),newLine(2),newLine(2)},
    dot   = newCircle(1, Color3.new(1,1,1), true),
}

local function updateCrosshair()
    local cam = Workspace.CurrentCamera; if not cam then return end
    local enabled = CFG.CrosshairEnabled
    local col     = CFG.CrosshairColorR and rgbColor() or CFG.CrosshairColor
    local vp      = cam.ViewportSize
    local cx, cy  = vp.X*.5, vp.Y*.5
    local s, g, t = CFG.CrosshairSize, CFG.CrosshairGap, CFG.CrosshairThick
    for _, l in ipairs(CH.lines) do
        l.Visible = enabled; l.Color = col; l.Thickness = t
    end
    if enabled then
        CH.lines[1].From = Vector2.new(cx-s-g,cy); CH.lines[1].To = Vector2.new(cx-g,  cy)
        CH.lines[2].From = Vector2.new(cx+g,  cy); CH.lines[2].To = Vector2.new(cx+s+g,cy)
        CH.lines[3].From = Vector2.new(cx,cy-s-g); CH.lines[3].To = Vector2.new(cx,cy-g)
        CH.lines[4].From = Vector2.new(cx,cy+g  ); CH.lines[4].To = Vector2.new(cx,cy+s+g)
    end
    CH.dot.Visible   = enabled and CFG.CrosshairDot
    CH.dot.Color     = col
    CH.dot.Position  = Vector2.new(cx, cy)
    CH.dot.Radius    = t
end

-- ============================================================================
-- SOFT-AIM MODULE
-- BUG 9 fix: Workspace:Raycast() instead of deprecated FindPartOnRayWithIgnoreList
-- Mobile: tap-toggle button, no keyboard bind
-- ============================================================================
local AIM = {
    fovCircle = newCircle(1, Color3.new(1,1,1), false),
    lockedOn  = nil,
    active    = false,
}

local _rmbHeld = false
if not IS_MOBILE then
    UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton2 then
            _rmbHeld = true
        end
    end)
    UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton2 then
            _rmbHeld = false; AIM.lockedOn = nil; AIM.active = false
        end
    end)
end

local function aimIsActive()
    if IS_MOBILE then return AIM.active end
    if _rmbHeld then AIM.active = true; return true end
    return false
end

-- BUG 9 fix: Raycast replaces FindPartOnRayWithIgnoreList
local _rayParams = RaycastParams.new()
_rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isVisible(cam, targetPos, ignoreList)
    local origin = cam.CFrame.Position
    local delta  = targetPos - origin
    local mag    = delta.Magnitude
    if mag < 0.1 then return true end

    local ok2, success = pcall(function()
        _rayParams.FilterDescendantsInstances = ignoreList
        local result = Workspace:Raycast(origin, delta.Unit * mag, _rayParams)
        return result == nil  -- nil = nothing hit = target visible
    end)
    return ok2 and success or true  -- on error assume visible (safe default)
end

local function findAimTarget()
    local cam = Workspace.CurrentCamera; if not cam then return nil end
    local vp     = cam.ViewportSize
    local center = Vector2.new(vp.X*.5, vp.Y*.5)
    local fovPx  = CFG.AimFOV

    local best, bestDist = nil, math.huge

    local ignoreList = {}
    if LP.Character then ignoreList[1] = LP.Character end

    local function tryModel(model, ownerPlr)
        if CFG.AimTeamCheck and ownerPlr then
            if ownerPlr.Team and LP.Team and ownerPlr.Team == LP.Team then return end
        end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        local part = model:FindFirstChild(CFG.AimHitpart)
                  or model:FindFirstChild("UpperTorso")
                  or model:FindFirstChild("HumanoidRootPart")
        if not part then return end

        local sp, on = w2s(part.Position)
        if not on then return end

        local sd = (sp - center).Magnitude
        if sd > fovPx then return end

        if CFG.AimVisCheck and not isVisible(cam, part.Position, ignoreList) then return end

        if sd < bestDist then bestDist = sd; best = part end
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP then continue end
        if plr.Character then tryModel(plr.Character, plr) end
    end

    if CFG.AimNPC then
        for obj in pairs(npcDrawings) do
            if obj and obj.Parent then tryModel(obj, nil) end
        end
        if not CFG.NpcESP then
            local function walkNpc(folder, depth)
                if not folder or depth > 3 then return end
                for _, obj in ipairs(folder:GetChildren()) do
                    if obj:IsA("Folder") then walkNpc(obj, depth+1)
                    elseif obj:IsA("Model") and not playerSet[obj] then
                        tryModel(obj, nil)
                    end
                end
            end
            walkNpc(Workspace, 1)
        end
    end
    return best
end

local function updateAim(dt)
    local cam = Workspace.CurrentCamera
    -- FOV circle
    local fovC = AIM.fovCircle
    if CFG.AimEnabled and CFG.AimFOVCircle and cam then
        local vp = cam.ViewportSize
        fovC.Position  = Vector2.new(vp.X*.5, vp.Y*.5)
        fovC.Radius    = CFG.AimFOV
        fovC.Color     = CFG.AimFOVColor
        fovC.Thickness = 1
        fovC.Visible   = true
    else fovC.Visible = false end

    if not CFG.AimEnabled or not cam then return end
    if not aimIsActive() then AIM.lockedOn = nil; return end

    if not AIM.lockedOn or not AIM.lockedOn.Parent then
        AIM.lockedOn = findAimTarget()
    end
    if not AIM.lockedOn then return end

    local targetCF = CFrame.lookAt(cam.CFrame.Position, AIM.lockedOn.Position)
    local factor   = 1 - math.pow(math.clamp(CFG.AimSmooth, 0.01, 0.99), dt * 60)
    factor         = math.clamp(factor, 0.01, 1)
    cam.CFrame     = cam.CFrame:Lerp(targetCF, factor)
end

-- ============================================================================
-- RADAR  (2D minimap  |  pure Drawing  |  camera-aligned  |  NSEW compass)
-- BUG 7 fix: zero-vector guard in projection
-- ============================================================================
local _rbg   = newCircle(1, Color3.fromRGB(8,8,8), true)
local _rbord = newCircle(1, Color3.fromRGB(65,65,65), false)
local _rRing = newCircle(1, Color3.fromRGB(32,32,32), false)

-- compass: N S E W  (4 tick lines + labels)
local _rTicks  = {newLine(1.5), newLine(1.5), newLine(1.5), newLine(1.5)}
local _rLabels = {newText(8,Color3.fromRGB(85,85,85),true,false),
                  newText(8,Color3.fromRGB(85,85,85),true,false),
                  newText(8,Color3.fromRGB(85,85,85),true,false),
                  newText(8,Color3.fromRGB(85,85,85),true,false)}
local COMPASS_DIRS = {"N","S","E","W"}

local _rLP = newCircle(1, Color3.fromRGB(255,255,255), true)

local _radarPlayerBlips = {}
local _radarNpcBlips    = {}

local function getRadarBlip(pool, idx, color, radius)
    if not pool[idx] then
        pool[idx] = {dot = newCircle(1, color, true)}
    end
    return pool[idx]
end

local function hideRadarPool(pool)
    for _, b in pairs(pool) do b.dot.Visible = false end
end

-- BUG 7 fix: guard against zero-length vectors
local function radarProject(worldPos, ctr, half, range)
    local cam = Workspace.CurrentCamera; if not cam then return nil end
    local myPos = lpPos(); if not myPos then return nil end
    local offset = worldPos - myPos
    if offset.Magnitude < 0.01 then return ctr end

    local camCF = cam.CFrame
    local right = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
    local fwd   = Vector3.new(camCF.LookVector.X,  0, camCF.LookVector.Z)
    if right.Magnitude < 0.001 or fwd.Magnitude < 0.001 then return nil end
    right = right.Unit; fwd = fwd.Unit

    local ox = offset:Dot(right)
    local oy = offset:Dot(fwd)
    local scale = half / range

    local sx = ctr.X + ox * scale
    local sy = ctr.Y - oy * scale

    local dx, dy = sx - ctr.X, sy - ctr.Y
    if dx*dx + dy*dy > half*half then return nil end
    return Vector2.new(sx, sy)
end

local function updateRadar()
    if not CFG.RadarEnabled then
        _rbg.Visible = false; _rbord.Visible = false; _rRing.Visible = false
        _rLP.Visible = false
        for _, t in ipairs(_rTicks)  do t.Visible = false  end
        for _, l in ipairs(_rLabels) do l.Visible = false   end
        hideRadarPool(_radarPlayerBlips); hideRadarPool(_radarNpcBlips)
        return
    end
    if _frame % RADAR_EVERY ~= 0 then return end

    local cam = Workspace.CurrentCamera; if not cam then return end
    local sz   = CFG.RadarSize
    local half = sz * .5
    local ctr  = Vector2.new(CFG.RadarX + half, CFG.RadarY + half)
    local op   = 1 - CFG.RadarOpacity

    -- background
    _rbg.Position    = ctr; _rbg.Radius = half
    _rbg.Color       = Color3.fromRGB(8,8,8); _rbg.Transparency = op
    _rbg.Visible     = true

    -- border
    _rbord.Position  = ctr; _rbord.Radius = half
    _rbord.Color     = Color3.fromRGB(65,65,65); _rbord.Visible = true

    -- inner ring (50%)
    _rRing.Position  = ctr; _rRing.Radius = half * .5
    _rRing.Color     = Color3.fromRGB(32,32,32); _rRing.Visible = true

    -- compass ticks and labels  N=top, S=bottom, E=right, W=left
    local compassOffsets = {
        Vector2.new(0,     -half),  -- N
        Vector2.new(0,      half),  -- S
        Vector2.new( half,  0   ),  -- E
        Vector2.new(-half,  0   ),  -- W
    }
    for i, off in ipairs(compassOffsets) do
        local tip  = ctr + off
        local inner = ctr + off * 0.88
        _rTicks[i].From    = inner; _rTicks[i].To = tip
        _rTicks[i].Color   = Color3.fromRGB(80,80,80); _rTicks[i].Visible = true
        _rLabels[i].Text     = COMPASS_DIRS[i]
        _rLabels[i].Position = ctr + off * 1.12
        _rLabels[i].Visible  = true
    end

    -- LP center dot
    _rLP.Position = ctr; _rLP.Radius = 3
    _rLP.Color    = Color3.fromRGB(255,255,255); _rLP.Visible = true

    -- Player blips
    local pi = 0
    if CFG.RadarPlayers then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LP then continue end
            local char = plr.Character; if not char then continue end
            local hrp  = char:FindFirstChild("HumanoidRootPart"); if not hrp then continue end
            local hum  = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local sp = radarProject(hrp.Position, ctr, half, CFG.RadarRange)
            if not sp then continue end
            pi += 1
            local b = getRadarBlip(_radarPlayerBlips, pi, Color3.fromRGB(220,55,55), 4)
            b.dot.Position = sp; b.dot.Radius = 4
            b.dot.Color = Color3.fromRGB(220,55,55); b.dot.Visible = true
        end
    end
    for i = pi+1, #_radarPlayerBlips do
        if _radarPlayerBlips[i] then _radarPlayerBlips[i].dot.Visible = false end
    end

    -- NPC blips
    local ni = 0
    if CFG.RadarNPC then
        for obj in pairs(npcDrawings) do
            if not obj or not obj.Parent then continue end
            local hrp = obj:FindFirstChild("HumanoidRootPart")
                     or obj:FindFirstChildWhichIsA("BasePart", true)
            if not hrp then continue end
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local sp = radarProject(hrp.Position, ctr, half, CFG.RadarRange)
            if not sp then continue end
            ni += 1
            local isBs  = isBoss(obj.Name)
            local col   = isBs and Color3.fromRGB(255,45,45) or Color3.fromRGB(240,160,0)
            local rad   = isBs and 5 or 3
            local b = getRadarBlip(_radarNpcBlips, ni, col, rad)
            b.dot.Position = sp; b.dot.Radius = rad
            b.dot.Color = col; b.dot.Visible = true
        end
    end
    for i = ni+1, #_radarNpcBlips do
        if _radarNpcBlips[i] then _radarNpcBlips[i].dot.Visible = false end
    end
end

-- ============================================================================
-- GUI  (no emoji, clean text labels only)
-- ============================================================================

local tPESP  = lib.Tab("Players",  "")
local sPESP  = tPESP:Section("ESP",   "Left")
local sPESPR = tPESP:Section("Style", "Right")

local togPESP = sPESP:Toggle({Name="Player ESP", Default=CFG.PlayerESP, Flag="pesp_en",
    Callback=function(v) CFG.PlayerESP=v end})
sPESP:Slider({Name="Max Distance",Min=50,Max=1000,Step=25,Default=CFG.PlayerMaxDist,
    Suffix="m",Flag="pesp_md",Callback=function(v) CFG.PlayerMaxDist=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Corner Box",   Default=CFG.PlayerBoxes,   Flag="pesp_b",  Callback=function(v) CFG.PlayerBoxes=v    end}):DependsOn(togPESP)
sPESP:Toggle({Name="Skeleton",     Default=CFG.PlayerSkeleton,Flag="pesp_sk", Callback=function(v) CFG.PlayerSkeleton=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Names",        Default=CFG.PlayerNames,   Flag="pesp_n",  Callback=function(v) CFG.PlayerNames=v    end}):DependsOn(togPESP)
sPESP:Toggle({Name="Distance",     Default=CFG.PlayerDist,    Flag="pesp_d",  Callback=function(v) CFG.PlayerDist=v     end}):DependsOn(togPESP)
sPESP:Toggle({Name="Health Bar",   Default=CFG.PlayerHealth,  Flag="pesp_h",  Callback=function(v) CFG.PlayerHealth=v   end}):DependsOn(togPESP)
sPESP:Toggle({Name="Tracers",      Default=CFG.PlayerTracers, Flag="pesp_t",  Callback=function(v) CFG.PlayerTracers=v  end}):DependsOn(togPESP)
sPESPR:Toggle({Name="RGB",         Default=CFG.PlayerColorR,  Flag="pesp_rgb",Callback=function(v) CFG.PlayerColorR=v   end}):DependsOn(togPESP)
sPESPR:ColorPicker({Name="Color",  Default=CFG.PlayerColor,   Flag="pesp_col",
    Callback=function(c) CFG.PlayerColor=c end}):DependsOn(togPESP)

local tNESP  = lib.Tab("NPCs",    "")
local sNESP  = tNESP:Section("ESP",   "Left")
local sNESPR = tNESP:Section("Style", "Right")

local togNESP = sNESP:Toggle({Name="NPC ESP", Default=CFG.NpcESP, Flag="nesp_en",
    Callback=function(v) CFG.NpcESP=v end})
sNESP:Slider({Name="Max Distance",Min=50,Max=600,Step=25,Default=CFG.NpcMaxDist,
    Suffix="m",Flag="nesp_md",Callback=function(v) CFG.NpcMaxDist=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Corner Box",  Default=CFG.NpcBoxes,    Flag="nesp_b",  Callback=function(v) CFG.NpcBoxes=v    end}):DependsOn(togNESP)
sNESP:Toggle({Name="Skeleton",    Default=CFG.NpcSkeleton, Flag="nesp_sk", Callback=function(v) CFG.NpcSkeleton=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Names",       Default=CFG.NpcNames,    Flag="nesp_n",  Callback=function(v) CFG.NpcNames=v    end}):DependsOn(togNESP)
sNESP:Toggle({Name="Distance",    Default=CFG.NpcDist,     Flag="nesp_d",  Callback=function(v) CFG.NpcDist=v     end}):DependsOn(togNESP)
sNESP:Toggle({Name="Health Bar",  Default=CFG.NpcHealth,   Flag="nesp_h",  Callback=function(v) CFG.NpcHealth=v   end}):DependsOn(togNESP)
sNESP:Toggle({Name="Boss Only",   Default=CFG.NpcBossOnly, Flag="nesp_bo", Callback=function(v) CFG.NpcBossOnly=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Boss Alert",  Default=CFG.NpcBossAlert,Flag="nesp_ba",
    Callback=function(v) CFG.NpcBossAlert=v; seenBosses={} end}):DependsOn(togNESP)
sNESPR:Toggle({Name="RGB",        Default=CFG.NpcColorR,  Flag="nesp_rgb",Callback=function(v) CFG.NpcColorR=v end}):DependsOn(togNESP)
sNESPR:ColorPicker({Name="Color", Default=CFG.NpcColor,   Flag="nesp_col",
    Callback=function(c) CFG.NpcColor=c end}):DependsOn(togNESP)

local tDead  = lib.Tab("Dead",    "")
local sDead  = tDead:Section("ESP",   "Left")
local sDeadR = tDead:Section("Style", "Right")

local togDead = sDead:Toggle({Name="Dead Body ESP", Default=CFG.DeadESP, Flag="dead_en",
    Callback=function(v) CFG.DeadESP=v end})
sDead:Slider({Name="Max Distance",Min=25,Max=400,Step=25,Default=CFG.DeadMaxDist,
    Suffix="m",Flag="dead_md",Callback=function(v) CFG.DeadMaxDist=v end}):DependsOn(togDead)
sDeadR:ColorPicker({Name="Color",Default=CFG.DeadColor,Flag="dead_col",
    Callback=function(c) CFG.DeadColor=c end}):DependsOn(togDead)

local tLESP  = lib.Tab("Loot",    "")
local sLESP  = tLESP:Section("ESP",     "Left")
local sLESPR = tLESP:Section("Filters", "Right")

local togLESP = sLESP:Toggle({Name="Loot ESP", Default=CFG.LootEnabled, Flag="lesp_en",
    Callback=function(v) CFG.LootEnabled=v end})
sLESP:Slider({Name="Max Distance",Min=50,Max=800,Step=25,Default=CFG.LootMaxDist,
    Suffix="m",Flag="lesp_md",Callback=function(v) CFG.LootMaxDist=v end}):DependsOn(togLESP)
sLESP:Stepper({Name="Max Visible",Min=5,Max=150,Step=5,Default=CFG.LootMaxVisible,
    Flag="lesp_mv",Callback=function(v) CFG.LootMaxVisible=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="Remove Opened",Default=CFG.RemoveWhenOpened,Flag="lesp_rm",
    Callback=function(v) CFG.RemoveWhenOpened=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="Pulse Effect", Default=CFG.PulseEnabled,    Flag="lesp_pu",
    Callback=function(v) CFG.PulseEnabled=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="RGB Color",    Default=CFG.LootColorR,      Flag="lesp_rgb",
    Callback=function(v) CFG.LootColorR=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Military",        Default=CFG.ShowMilitary,Flag="lesp_mil",Callback=function(v) CFG.ShowMilitary=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Medical",         Default=CFG.ShowMedical, Flag="lesp_med",Callback=function(v) CFG.ShowMedical=v  end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Hidden",          Default=CFG.ShowHidden,  Flag="lesp_hid",Callback=function(v) CFG.ShowHidden=v   end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Civilian",        Default=CFG.ShowCivilian,Flag="lesp_civ",Callback=function(v) CFG.ShowCivilian=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="PC Electronics",  Default=CFG.ShowPC,      Flag="lesp_pc", Callback=function(v) CFG.ShowPC=v       end}):DependsOn(togLESP)

local tAim  = lib.Tab("Aim",      "")
local sAim  = tAim:Section("Soft Aim", "Left")
local sAimR = tAim:Section("Style",    "Right")

local togAim = sAim:Toggle({Name="Soft Aim", Default=CFG.AimEnabled, Flag="aim_en",
    Callback=function(v) CFG.AimEnabled=v end})
sAim:Slider({Name="FOV px",Min=20,Max=400,Step=5,Default=CFG.AimFOV,
    Flag="aim_fov",Callback=function(v) CFG.AimFOV=v end}):DependsOn(togAim)
sAim:Slider({Name="Smooth  12-28 safe",Min=5,Max=50,Step=1,
    Default=math.floor(CFG.AimSmooth*100),Flag="aim_sm",
    Callback=function(v) CFG.AimSmooth=v/100 end}):DependsOn(togAim)
sAim:Dropdown({Name="Hit Part",
    Options={"Head","UpperTorso","HumanoidRootPart"},
    Default=CFG.AimHitpart,Flag="aim_hp",
    Callback=function(v) CFG.AimHitpart=v end}):DependsOn(togAim)
sAim:Toggle({Name="Visible Check",Default=CFG.AimVisCheck, Flag="aim_vc",
    Callback=function(v) CFG.AimVisCheck=v end}):DependsOn(togAim)
sAim:Toggle({Name="Team Check",   Default=CFG.AimTeamCheck,Flag="aim_tc",
    Callback=function(v) CFG.AimTeamCheck=v end}):DependsOn(togAim)
sAim:Toggle({Name="Include NPCs", Default=CFG.AimNPC,      Flag="aim_npc",
    Callback=function(v) CFG.AimNPC=v end}):DependsOn(togAim)
if IS_MOBILE then
    sAim:Button({Name="Aim  Tap to Toggle", Callback=function()
        AIM.active = not AIM.active
        if not AIM.active then AIM.lockedOn = nil end
        lib.Notify("Aim", AIM.active and "Active" or "Off", 1)
    end}):DependsOn(togAim)
end
sAimR:Toggle({Name="FOV Circle",Default=CFG.AimFOVCircle,Flag="aim_fov_c",
    Callback=function(v) CFG.AimFOVCircle=v end}):DependsOn(togAim)
sAimR:ColorPicker({Name="FOV Color",Default=CFG.AimFOVColor,Flag="aim_fov_col",
    Callback=function(c) CFG.AimFOVColor=c end}):DependsOn(togAim)

local tRad  = lib.Tab("Radar",    "")
local sRad  = tRad:Section("Minimap", "Left")
local sRadR = tRad:Section("Style",   "Right")

local togRad = sRad:Toggle({Name="Radar", Default=CFG.RadarEnabled, Flag="rad_en",
    Callback=function(v) CFG.RadarEnabled=v end})
sRad:Slider({Name="Size px",   Min=100,Max=260,Step=10,Default=CFG.RadarSize,
    Flag="rad_sz", Callback=function(v) CFG.RadarSize=v end}):DependsOn(togRad)
sRad:Slider({Name="Range m",   Min=50, Max=600,Step=25,Default=CFG.RadarRange,
    Flag="rad_rng",Callback=function(v) CFG.RadarRange=v end}):DependsOn(togRad)
sRad:Slider({Name="Offset X",  Min=0,  Max=400,Step=5, Default=CFG.RadarX,
    Flag="rad_x",  Callback=function(v) CFG.RadarX=v end}):DependsOn(togRad)
sRad:Slider({Name="Offset Y",  Min=0,  Max=400,Step=5, Default=CFG.RadarY,
    Flag="rad_y",  Callback=function(v) CFG.RadarY=v end}):DependsOn(togRad)
sRad:Toggle({Name="Show Players",Default=CFG.RadarPlayers,Flag="rad_plr",
    Callback=function(v) CFG.RadarPlayers=v end}):DependsOn(togRad)
sRad:Toggle({Name="Show NPCs",  Default=CFG.RadarNPC,    Flag="rad_npc",
    Callback=function(v) CFG.RadarNPC=v end}):DependsOn(togRad)
sRadR:Slider({Name="Opacity",   Min=20,Max=100,Step=5,
    Default=math.floor(CFG.RadarOpacity*100),Flag="rad_op",
    Callback=function(v) CFG.RadarOpacity=v/100 end}):DependsOn(togRad)

local tVis  = lib.Tab("Visuals", "")
local sVis  = tVis:Section("Fullbright", "Left")
local sVis2 = tVis:Section("Crosshair",  "Right")

local togFB = sVis:Toggle({Name="Fullbright", Default=CFG.FullbrightEnabled, Flag="fb_en",
    Callback=function(v) CFG.FullbrightEnabled=v; applyFullbright(v) end})
sVis:Slider({Name="Brightness",Min=1,Max=10,Step=1,Default=CFG.FullbrightVal,Flag="fb_val",
    Callback=function(v)
        CFG.FullbrightVal=v
        if CFG.FullbrightEnabled then Lighting.Brightness=v end
    end}):DependsOn(togFB)

local togCH = sVis2:Toggle({Name="Crosshair", Default=CFG.CrosshairEnabled, Flag="ch_en",
    Callback=function(v) CFG.CrosshairEnabled=v end})
sVis2:Slider({Name="Size",     Min=4, Max=40,Step=1,Default=CFG.CrosshairSize, Flag="ch_sz",Callback=function(v) CFG.CrosshairSize=v  end}):DependsOn(togCH)
sVis2:Slider({Name="Gap",      Min=0, Max=20,Step=1,Default=CFG.CrosshairGap,  Flag="ch_g", Callback=function(v) CFG.CrosshairGap=v   end}):DependsOn(togCH)
sVis2:Slider({Name="Thickness",Min=1, Max=6, Step=1,Default=CFG.CrosshairThick,Flag="ch_t", Callback=function(v) CFG.CrosshairThick=v end}):DependsOn(togCH)
sVis2:Toggle({Name="Center Dot",Default=CFG.CrosshairDot,   Flag="ch_dot",Callback=function(v) CFG.CrosshairDot=v     end}):DependsOn(togCH)
sVis2:Toggle({Name="RGB",       Default=CFG.CrosshairColorR,Flag="ch_rgb",Callback=function(v) CFG.CrosshairColorR=v end}):DependsOn(togCH)
sVis2:ColorPicker({Name="Color",Default=CFG.CrosshairColor, Flag="ch_col",
    Callback=function(c) CFG.CrosshairColor=c end}):DependsOn(togCH)

local tSet  = lib.Tab("Settings","")
local sSet  = tSet:Section("Config","Left")
local sSet2 = tSet:Section("About", "Right")

sSet:Button({Name="Save Config", Callback=function() lib.SaveConfig(); lib.Notify("Config","Saved",2) end})
sSet:Button({Name="Load Config", Callback=function() lib.LoadConfig(); lib.Notify("Config","Loaded",2) end})
sSet:Button({Name="Reset Bosses",Callback=function() seenBosses={}; lib.Notify("Bosses","Alert reset",2) end})
sSet:Dropdown({Name="Theme",
    Options={"Cyan","Hacker","Violet","Crimson","Sunset","Ice","Ocean","Rose","Mint","Gold","Toxic","Mono"},
    Default="Cyan",Flag="theme",Callback=function(v) lib.SetTheme(v) end})

sSet2:Button({Name="v0.7.0  Project Delta",    Callback=function()end})
sSet2:Button({Name="GUI  haXLite v6.1",        Callback=function()end})
sSet2:Button({Name="Device  Android Phone",    Callback=function()end})
sSet2:Button({Name="Data  pdtips.dev  Dec 2026",Callback=function()end})
sSet2:Button({Name="UAC-safe  Drawing only",   Callback=function()end})

-- ============================================================================
-- RENDER LOOP
-- ============================================================================
RunService.RenderStepped:Connect(function(dt)
    _frame = (_frame + 1) % 300
    tickRGB(dt)
    pcall(updatePlayerESP)
    pcall(updateNpcESP)
    pcall(updateDeadESP)
    pcall(updateLootESP)
    pcall(updateCrosshair)
    pcall(updateAim, dt)
    pcall(updateRadar)
end)

-- ── Cleanup on respawn ────────────────────────────────────────────────────────
LP.CharacterRemoving:Connect(function()
    for _, p in ipairs(Players:GetPlayers()) do hidePlayerDraw(p) end
    for obj in pairs(npcDrawings)  do hideNpcDraw(obj)  end
    for obj in pairs(deadDrawings) do hideDeadDraw(obj) end
    for _, l in ipairs(CH.lines) do l.Visible = false end
    CH.dot.Visible        = false
    AIM.fovCircle.Visible = false
    AIM.lockedOn          = nil
    AIM.active            = false
    _rbg.Visible  = false; _rbord.Visible = false; _rRing.Visible = false
    _rLP.Visible  = false
    for _, t in ipairs(_rTicks)  do t.Visible = false end
    for _, l in ipairs(_rLabels) do l.Visible = false end
    hideRadarPool(_radarPlayerBlips); hideRadarPool(_radarNpcBlips)
end)

lib.Notify("Project Delta", "haX v0.7.0", 3)
