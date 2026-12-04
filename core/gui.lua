--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v6.1 — CORE HARDENING                                       ║
║  Delta Executor · Android · Landscape / Wide layout              ║
║                                                                  ║
║  v6.1 CORE HARDENING:                                             ║
║    • Registry автоматически очищается при Destroy контролов       ║
║    • DependsOn поддерживает UnbindDependencies / unsubscribe      ║
║    • Flag / ID задаёт стабильный ключ конфигурации                ║
║    • Set API возвращает явный результат успеха / отказа          ║
║    • Input Numeric validation общая для UI и программного Set     ║
║    • Colors:Set проверяет входные значения                       ║
║    • Dropdown корректно хранит кнопки одноимённых опций           ║
║                                                                  ║
║  v6.0:                                                            ║
║    • Callback observers подключаются до создания контролов       ║
║    • DependsOn работает от UI и API Set()                         ║
║    • Stepper, Colors и Keybind включены в Config Registry         ║
║    • Добавлен нативный Keybind с capture / clear / callback       ║
║    • Все Tween отслеживаются и отменяются при Cleanup             ║
║    • Старые v4/v5 ScreenGui удаляются при обновлении              ║
║    • Масштабирование корректнее помещает окно на малых экранах     ║
║    • Camera replacement и config schema guard                    ║
║                                                                  ║
║  Базовые изменения v5.0:                                          ║
║    • Единый Destroy/Cleanup: все соединения в реестре,           ║
║      destroyed-флаг, идемпотентный вызов                        ║
║    • RGB reset: явный возврат темы при выключении каждого канала  ║
║    • Theme: обновляет градиенты независимо от Parent             ║
║    • Toast: атомичный счётчик, FIFO, очистка при Destroy         ║
║    • Slider/Stepper: конечные Min/Max/Step и snap по Step       ║
║    • Dropdown/MultiSelect: Set(), валидация, max-height scroll    ║
║    • Segment: guard пустого массива                              ║
║    • Colors: возвращает Get/Set                                  ║
║    • ColorPicker: Set(Color3)                                    ║
║    • MultiSelect.Get() — копия таблицы                           ║
║    • Все Callback обёрнуты в xpcall с warn traceback             ║
║    • Поиск: debounce 120ms, Label/Custom индексированы           ║
║    • Highlight при смене темы хранит роль, не Color3             ║
║    • Config Save/Load — проверка write/read и пользовательские  ║
║      данные через SetConfigData / GetConfigData                 ║
║    • Hotkey RightShift: игнорируется при фокусе TextBox          ║
║    • Ping: показывает "—" если недоступен                        ║
║    • FPS: EMA-сглаживание                                        ║
║    • Drag: clamped к границам экрана                             ║
║    • Header: drag-зона только левая часть (без кнопок/поиска)    ║
║    • Tooltip: clamped по всем четырём сторонам                   ║
║    • RGB Sidebar: обновляет только ActiveTab                     ║
║    • RGB Section: throttle 30Hz                                  ║
║    • Thumbnail: guard на живой Parent                            ║
║    • Component Destroy удаляет UI; глобальные соединения        ║
║      отключаются через общий Cleanup/Destroy                   ║
║    • Favorites: guard на отрицательный favCount                  ║
║    • __lib возвращает Tab, Notify, SetTheme, Destroy, +helpers   ║
╚══════════════════════════════════════════════════════════════════╝

Запуск (в начале любого внешнего скрипта):
    local lib = loadstring(game:HttpGet("URL/haXLite_v6_1.lua"))()
    local MyTab = lib.Tab("Combat", "⚔")
    local sec   = MyTab:Section("Aimbot", "Left")
    local tog   = sec:Toggle({ Name = "Silent Aim", Default = false, Callback = function(v) ... end })
]]

local __lib
local __stage = "init"
local __ok, __err = xpcall(function()

-- ═══════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService   = game:GetService("GuiService")
local CoreGui      = game:GetService("CoreGui")
local LP           = Players.LocalPlayer
local Camera       = workspace.CurrentCamera

local NAME    = "haXLite_v6"
local VERSION = "6.1"

-- ═══════════════════════════════════════════════════════════════
-- LIFECYCLE STATE
-- ═══════════════════════════════════════════════════════════════
local destroyed    = false
local connections  = {}   -- реестр всех RBXScriptConnection
local activeTweens = {}   -- активные Tween, включая декоративные циклы

local function reg(conn)
    if conn then table.insert(connections, conn) end
    return conn
end

local function Cleanup()
    if destroyed then return end
    destroyed = true
    for tween in pairs(activeTweens) do pcall(function() tween:Cancel() end) end
    activeTweens = {}
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    connections = {}
end

-- Если executor предоставляет общий environment, отключаем соединения
-- предыдущего экземпляра ещё до удаления его ScreenGui.
local SharedEnv
pcall(function()
    if type(getgenv) == "function" then
        SharedEnv = getgenv()
    else
        SharedEnv = _G
    end
end)
local cleanupToken = function() Cleanup() end
if type(SharedEnv) == "table" then
    pcall(function()
        local previous = rawget(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP")
        if type(previous) == "function" then pcall(previous) end
        rawset(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP", cleanupToken)
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- HOST / CLEANUP предыдущего инстанса
-- ═══════════════════════════════════════════════════════════════
local function getHost()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local ok2 = pcall(function() return CoreGui.Name end)
    if ok2 then return CoreGui end
    return LP:WaitForChild("PlayerGui")
end

local Host = getHost()
for _, p in ipairs({ Host, CoreGui, LP:FindFirstChild("PlayerGui") }) do
    if p then
        for _, guiName in ipairs({ NAME, "haXLite_v5", "haXLite_v4" }) do
            pcall(function()
                local old = p:FindFirstChild(guiName)
                if old then old:Destroy() end
            end)
        end
    end
end

-- ═══════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

local Themes = {
    Cyan    = { Accent = C(0,229,255),   Accent2 = C(110,70,255),  Bg = C(6,8,15),    Panel = C(10,13,23),  Card = C(13,17,30),  Elem = C(19,24,41),  Line = C(34,44,72),   Text = C(218,232,250), Muted = C(104,118,152) },
    Hacker  = { Accent = C(60,255,90),   Accent2 = C(0,190,120),   Bg = C(4,8,5),     Panel = C(7,13,8),    Card = C(10,18,11),  Elem = C(15,26,16),  Line = C(30,58,34),   Text = C(190,245,196), Muted = C(84,128,90) },
    Violet  = { Accent = C(206,92,255),  Accent2 = C(90,60,255),   Bg = C(8,5,15),    Panel = C(13,8,24),   Card = C(18,11,34),  Elem = C(26,16,48),  Line = C(52,34,92),   Text = C(236,220,255), Muted = C(128,104,170) },
    Crimson = { Accent = C(255,64,92),   Accent2 = C(255,130,40),  Bg = C(12,5,7),    Panel = C(20,8,12),   Card = C(27,11,16),  Elem = C(38,16,23),  Line = C(72,32,42),   Text = C(255,226,230), Muted = C(160,104,114) },
    Sunset  = { Accent = C(255,170,40),  Accent2 = C(255,80,120),  Bg = C(12,8,5),    Panel = C(20,13,8),   Card = C(27,18,11),  Elem = C(38,26,16),  Line = C(74,52,32),   Text = C(255,238,216), Muted = C(160,128,100) },
    Ice     = { Accent = C(130,200,255), Accent2 = C(190,140,255), Bg = C(7,10,16),   Panel = C(11,16,26),  Card = C(15,22,36),  Elem = C(22,31,50),  Line = C(40,56,86),   Text = C(228,238,252), Muted = C(120,138,170) },
    Ocean   = { Accent = C(50,150,255),  Accent2 = C(0,225,205),   Bg = C(5,9,18),    Panel = C(8,15,28),   Card = C(12,21,38),  Elem = C(18,30,54),  Line = C(34,58,98),   Text = C(220,234,252), Muted = C(104,130,170) },
    Rose    = { Accent = C(255,105,180), Accent2 = C(255,150,90),  Bg = C(14,6,11),   Panel = C(22,9,17),   Card = C(30,13,24),  Elem = C(42,19,34),  Line = C(80,38,64),   Text = C(255,226,240), Muted = C(168,110,140) },
    Mint    = { Accent = C(60,255,190),  Accent2 = C(60,170,255),  Bg = C(4,11,10),   Panel = C(7,18,16),   Card = C(10,25,22),  Elem = C(15,36,32),  Line = C(30,70,62),   Text = C(206,252,240), Muted = C(88,140,128) },
    Gold    = { Accent = C(255,205,70),  Accent2 = C(255,140,40),  Bg = C(11,9,4),    Panel = C(18,15,7),   Card = C(25,21,10),  Elem = C(36,30,15),  Line = C(72,62,30),   Text = C(255,244,214), Muted = C(156,140,96) },
    Toxic   = { Accent = C(190,255,40),  Accent2 = C(40,220,120),  Bg = C(7,10,3),    Panel = C(12,17,5),   Card = C(17,24,8),   Elem = C(25,35,12),  Line = C(52,72,26),   Text = C(236,252,200), Muted = C(118,138,80) },
    Mono    = { Accent = C(235,235,240), Accent2 = C(140,140,160), Bg = C(7,7,9),     Panel = C(12,12,15),  Card = C(17,17,21),  Elem = C(25,25,31),  Line = C(50,50,60),   Text = C(235,235,240), Muted = C(120,120,134) },
}
local ThemeOrder = { "Cyan","Hacker","Violet","Crimson","Sunset","Ice","Ocean","Rose","Mint","Gold","Toxic","Mono" }
local ThemeDesc  = {
    Cyan="Neon / Cyber", Hacker="Matrix", Violet="Cosmic", Crimson="Blood",
    Sunset="Warm", Ice="Frost", Ocean="Deep Sea", Rose="Soft Pink",
    Mint="Fresh", Gold="Luxury", Toxic="Acid", Mono="Minimal",
}

local Theme = {}
for k, v in pairs(Themes.Cyan) do Theme[k] = v end
local CurrentTheme = "Cyan"

-- bindings: { o, p, k }
-- gradients: { UIGradient, role } — role = "accent" (Accent→Accent2) | "mono" (однотон)
-- refreshers: функции, вызываемые при смене темы
local bindings, gradients, refreshers = {}, {}, {}

local function bind(o, prop, key)
    o[prop] = Theme[key]
    table.insert(bindings, { o = o, p = prop, k = key })
    return o
end

local function regGradient(g)
    table.insert(gradients, g)
    return g
end

-- ═══════════════════════════════════════════════════════════════
-- RGB STATE  (три независимых канала)
-- ═══════════════════════════════════════════════════════════════
local RGBState = { stroke = false, sidebar = false, dot = false }
local RGBSpeed = 0.3
local rgbDotClock = 0   -- throttle для dot-канала (30Hz)

local function hsvColor(t)
    return Color3.fromHSV((t * RGBSpeed) % 1, 1, 1)
end

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local F = {
    Reg  = Enum.Font.Gotham,
    Med  = Enum.Font.GothamMedium,
    Semi = Enum.Font.GothamSemibold,
    Bold = Enum.Font.GothamBold,
}

local function safe(fn, ...)
    local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end, ...)
    if not ok then warn("[haXLite] callback error:\n" .. tostring(err)) end
end

local function tw(o, props, t, style, dir)
    if not o or not o.Parent then return end
    if destroyed then return nil end
    local tween = TweenService:Create(o,
        TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    activeTweens[tween] = true
    local completed
    completed = tween.Completed:Connect(function()
        activeTweens[tween] = nil
        if completed then completed:Disconnect() end
    end)
    tween:Play()
    return tween
end

local function new(class, props, parent)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if class == "TextButton" then o.AutoButtonColor = false; o.Text = "" end
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = (typeof(r) == "UDim") and r or UDim.new(0, r or 8)
    c.Parent = o
    return c
end

local function stroke(o, key, th, tr)
    local s = Instance.new("UIStroke")
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    if key then bind(s, "Color", key) end
    return s
end

local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft, p.PaddingRight = UDim.new(0, l or 0), UDim.new(0, r or 0)
    p.PaddingTop, p.PaddingBottom = UDim.new(0, t or 0), UDim.new(0, b or 0)
    p.Parent = o
    return p
end

local function vlist(o, gap)
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, gap or 0)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = o
    return l
end

local function accentGrad(o, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
    g.Rotation = rot or 0
    g.Parent = o
    regGradient(g)
    return g
end

local function text(parent, txt, size, key, font, props)
    local l = new("TextLabel", {
        BackgroundTransparency = 1, Text = txt, TextSize = size,
        Font = font or F.Reg, TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    if typeof(key) == "Color3" then l.TextColor3 = key
    elseif key then bind(l, "TextColor3", key) end
    for k, v in pairs(props or {}) do l[k] = v end
    return l
end

local function hit(parent)
    return new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10 }, parent)
end

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch
end

-- Draggable с clamping к viewport
local function draggable(handle, target, onTap)
    local dragging, startIn, startPos, moved = false, nil, nil, 0
    reg(handle.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging, startIn, startPos, moved = true, i.Position, target.Position, 0
            reg(i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and moved < 6 then onTap() end
                end
            end))
        end
    end))
    reg(UIS.InputChanged:Connect(function(i)
        if not dragging or not isMove(i) then return end
        local d = i.Position - startIn
        moved = math.max(moved, d.Magnitude)
        local vp = Camera.ViewportSize
        local sz = target.AbsoluteSize
        local nx = math.clamp(startPos.X.Offset + d.X, 0, vp.X - sz.X)
        local ny = math.clamp(startPos.Y.Offset + d.Y, 0, vp.Y - sz.Y)
        target.Position = UDim2.new(0, nx, 0, ny)
    end))
end

-- ═══════════════════════════════════════════════════════════════
-- ROOT + MAIN WINDOW  (CanvasGroup Liquid Glass)
-- ═══════════════════════════════════════════════════════════════
local DW, DH = 820, 350
local HDR, SIDE, FOOT = 46, 156, 24

__stage = "root"
local Root = new("ScreenGui", {
    Name = NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
}, Host)

local Main = new("Frame", {
    Name = "Main", AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(DW, DH),
    BackgroundTransparency = 1,
}, Root)

-- CanvasGroup — frosted glass
local GlassGroup = new("CanvasGroup", {
    Name = "GlassGroup", Size = UDim2.fromScale(1, 1), GroupTransparency = 0,
}, Main)
bind(GlassGroup, "BackgroundColor3", "Bg")
corner(GlassGroup, 14)

local DepthGrad = Instance.new("UIGradient")
DepthGrad.Rotation = 90
DepthGrad.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0.08),
    NumberSequenceKeypoint.new(0.4, 0.18),
    NumberSequenceKeypoint.new(1, 0.32),
})
DepthGrad.Parent = GlassGroup

local MainStroke = stroke(GlassGroup, nil, 1.5, 0.12)
local StrokeGrad = Instance.new("UIGradient")
StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
StrokeGrad.Parent = MainStroke
regGradient(StrokeGrad)

local Body = new("Frame", { Name = "Body", BackgroundTransparency = 1, Size = UDim2.fromOffset(DW, DH) }, GlassGroup)
local Scale = Instance.new("UIScale"); Scale.Parent = Body

local userScale = 1
local function layout()
    if destroyed then return end
    Camera = workspace.CurrentCamera or Camera
    if not Camera then return end
    local vp = Camera.ViewportSize
    local base = math.min(vp.X * 0.72 / DW, vp.Y * 0.78 / DH, 1.4)
    local fit  = math.min(vp.X * 0.97 / DW, vp.Y * 0.95 / DH)
    local s = math.max(0.25, math.min(math.max(base, 0.25) * userScale, fit))
    Scale.Scale = s
    Main.Size = UDim2.fromOffset(DW * s, DH * s)
    -- Clamp позицию при изменении размера
    local vps = Camera.ViewportSize
    local sz = Main.AbsoluteSize
    local px = math.clamp(Main.Position.X.Offset, 0, math.max(0, vps.X - sz.X))
    local py = math.clamp(Main.Position.Y.Offset, 0, math.max(0, vps.Y - sz.Y))
    Main.Position = UDim2.fromOffset(px, py)
end
layout()

if Camera then reg(Camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)) end
reg(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    Camera = workspace.CurrentCamera
    if Camera then
        reg(Camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout))
        layout()
    end
end))

-- V6 RESIZE: gesture-based UIScale resizing, preserving the original responsive layout.
local ResizeGrip = new("TextButton", {
    Name = "ResizeGrip", AnchorPoint = Vector2.new(1,1),
    Position = UDim2.new(1,-5,1,-5), Size = UDim2.fromOffset(22,22),
    BackgroundTransparency = 1, Text = "◢", TextSize = 15,
    Font = Enum.Font.GothamBold, TextColor3 = Theme.Accent, ZIndex = 80,
}, Main)
local resizeActive, resizeStartX, resizeStartY, resizeBase = false, 0, 0, 1
reg(ResizeGrip.InputBegan:Connect(function(input)
    if isPress(input) then
        resizeActive = true
        resizeStartX, resizeStartY = input.Position.X, input.Position.Y
        resizeBase = userScale
        if input.Changed then
            reg(input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then resizeActive = false end
            end))
        end
    end
end))
reg(UIS.InputChanged:Connect(function(input)
    if resizeActive and isMove(input) then
        local delta = math.max(input.Position.X - resizeStartX, input.Position.Y - resizeStartY)
        userScale = math.clamp(resizeBase + delta / math.max(DW, DH), 0.65, 1.35)
        layout()
    end
end))


-- ═══════════════════════════════════════════════════════════════
-- HEADER
-- ═══════════════════════════════════════════════════════════════
__stage = "header"
local Header = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HDR) }, Body)

local hdrLine = new("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }, Header)
bind(hdrLine, "BackgroundColor3", "Line")

local AccentStripe = new("Frame", { Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Color3.new(1,1,1) }, Header)
accentGrad(AccentStripe, 0)

local LogoWrap = new("Frame", { Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.new(1,1,1) }, Header)
corner(LogoWrap, 8); accentGrad(LogoWrap, 45)
local LogoStroke = Instance.new("UIStroke")
LogoStroke.Thickness = 1.5; LogoStroke.Color = Theme.Accent; LogoStroke.Transparency = 0.4
LogoStroke.Parent = LogoWrap
local logoPulseTween = TweenService:Create(LogoStroke, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.85, Thickness = 2.5 })
activeTweens[logoPulseTween] = true
logoPulseTween:Play()
table.insert(refreshers, function() if LogoStroke.Parent then LogoStroke.Color = Theme.Accent end end)
text(LogoWrap, "hX", 13, Color3.new(1,1,1), F.Bold, { Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center })

text(Header, "haXLite", 15, "Text", F.Bold, { Position = UDim2.fromOffset(50, 5), Size = UDim2.fromOffset(80, 18) })
text(Header, "v" .. VERSION .. "  ·  Delta · Android", 9.5, "Muted", F.Med, { Position = UDim2.fromOffset(50, 24), Size = UDim2.fromOffset(190, 12) })

-- LIVE chip — сдвинут правее чтобы не пересекаться с заголовком
local Chip = new("Frame", { Position = UDim2.fromOffset(148, 10), Size = UDim2.fromOffset(36, 16), BackgroundTransparency = 0.8 }, Header)
bind(Chip, "BackgroundColor3", "Accent"); corner(Chip, 8)
text(Chip, "LIVE", 8, "Accent", F.Bold, { Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center })

-- Window buttons
local function winBtn(sym, xoff, hoverCol)
    local b = new("TextButton", { AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1, xoff, 0.5, 0), Size = UDim2.fromOffset(28, 28) }, Header)
    bind(b, "BackgroundColor3", "Elem"); corner(b, 8)
    local l = text(b, sym, 14, "Muted", F.Bold, { Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center })
    reg(b.MouseEnter:Connect(function() tw(l, { TextColor3 = hoverCol }, 0.15) end))
    reg(b.MouseLeave:Connect(function() tw(l, { TextColor3 = Theme.Muted }, 0.15) end))
    return b
end
local CloseBtn = winBtn("x", -10, C(255,80,96))
local MinBtn   = winBtn("−", -44, C(255,200,70))

-- Search
local SearchBox = new("Frame", {
    AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1, -84, 0.5, 0),
    Size = UDim2.fromOffset(192, 28),
}, Header)
bind(SearchBox, "BackgroundColor3", "Elem"); corner(SearchBox, 8)
local SearchStroke = stroke(SearchBox, "Line", 1, 0.2)
text(SearchBox, "⌕", 14, "Accent", F.Bold, {
    Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(18, 28),
    TextXAlignment = Enum.TextXAlignment.Center,
})
local SearchInput = new("TextBox", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0),
    Size = UDim2.new(1, -34, 1, 0), PlaceholderText = "Поиск...",
    Text = "", ClearTextOnFocus = false, Font = F.Med, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SearchBox)
bind(SearchInput, "TextColor3", "Text"); bind(SearchInput, "PlaceholderColor3", "Muted")
reg(SearchInput.Focused:Connect(function() SearchStroke.Color = Theme.Accent; tw(SearchStroke, { Transparency = 0 }, 0.15) end))
reg(SearchInput.FocusLost:Connect(function() SearchStroke.Color = Theme.Line; tw(SearchStroke, { Transparency = 0.2 }, 0.15) end))

-- Drag-зона — только левые 240px заголовка (не перекрывает поиск и кнопки)
local DragHandle = new("Frame", {
    BackgroundTransparency = 1, Size = UDim2.fromOffset(240, HDR), ZIndex = 1,
}, Header)

-- ═══════════════════════════════════════════════════════════════
-- SIDEBAR
-- ═══════════════════════════════════════════════════════════════
__stage = "sidebar"
local Sidebar = new("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, HDR),
    Size = UDim2.fromOffset(SIDE, DH - HDR - FOOT),
}, Body)
local sbLine = new("Frame", { AnchorPoint = Vector2.new(1,0), Position = UDim2.fromScale(1,0), Size = UDim2.new(0, 1, 1, 0) }, Sidebar)
bind(sbLine, "BackgroundColor3", "Line")

local TabList = new("ScrollingFrame", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(0,0),
    Size = UDim2.new(1,-1,1,-52), ScrollBarThickness = 0,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, Sidebar)
pad(TabList, 8, 8, 8, 14); vlist(TabList, 4)

-- Профиль
local Prof = new("Frame", { Position = UDim2.new(0, 8, 1, -46), Size = UDim2.new(1, -17, 0, 40) }, Sidebar)
bind(Prof, "BackgroundColor3", "Card"); corner(Prof, 10); stroke(Prof, "Line", 1, 0.3)
local Av = new("ImageLabel", {
    Position = UDim2.fromOffset(6,6), Size = UDim2.fromOffset(28,28), BackgroundTransparency = 0,
}, Prof)
bind(Av, "BackgroundColor3", "Elem"); corner(Av, 14)
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and img and Av.Parent then Av.Image = img end
end)
text(Prof, LP.DisplayName, 11, "Text", F.Semi, {
    Position = UDim2.fromOffset(40, 4), Size = UDim2.new(1,-46,0,14),
    TextTruncate = Enum.TextTruncate.AtEnd,
})
local ProfStatus = text(Prof, "FPS —  ·  —ms  ·  --:--", 8.5, "Accent", F.Med, {
    Position = UDim2.fromOffset(40, 20), Size = UDim2.new(1,-46,0,13),
})

-- ═══════════════════════════════════════════════════════════════
-- CONTENT + FOOTER
-- ═══════════════════════════════════════════════════════════════
local Content = new("Frame", {
    BackgroundTransparency = 1, ClipsDescendants = true,
    Position = UDim2.fromOffset(SIDE, HDR),
    Size = UDim2.fromOffset(DW - SIDE, DH - HDR - FOOT),
}, Body)

local Footer = new("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0,0,1,-FOOT), Size = UDim2.new(1,0,0,FOOT),
}, Body)
local ftLine = new("Frame", { Size = UDim2.new(1,0,0,1) }, Footer)
bind(ftLine, "BackgroundColor3", "Line")
text(Footer, "haXLite v" .. VERSION .. "  ·  RightShift — toggle", 9, "Muted", F.Med,
    { Position = UDim2.fromOffset(12,0), Size = UDim2.fromOffset(360, FOOT) })
local FpsLbl = text(Footer, "FPS —  ·  —ms  ·  --:--", 9, "Accent", F.Bold, {
    AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-12,0,0),
    Size = UDim2.fromOffset(220, FOOT), TextXAlignment = Enum.TextXAlignment.Right,
})

-- ═══════════════════════════════════════════════════════════════
-- TOASTS  — атомичный FIFO, max 4, guard при Destroy
-- ═══════════════════════════════════════════════════════════════
__stage = "toasts"
local ToastHost = new("CanvasGroup", {
    BackgroundTransparency = 1, AnchorPoint = Vector2.new(1,0),
    Position = UDim2.new(1,-12,0,12), Size = UDim2.fromOffset(260, 0),
    AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 0,
}, Root)
do
    local l = vlist(ToastHost, 6)
    l.HorizontalAlignment = Enum.HorizontalAlignment.Right
end

local toastQueue  = {}
local toastActive = 0
local MAX_TOASTS  = 4
local toastValid  = true   -- сбрасывается при Destroy

local function showOneToast(title, msg, dur, col)
    if not toastValid or destroyed then return end
    dur = tonumber(dur) or 2.6
    dur = math.max(0.1, dur)
    col = col or Theme.Accent

    local wrap = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(260, 50) }, ToastHost)
    local cg = new("CanvasGroup", { Size = UDim2.fromScale(1,1), GroupTransparency = 0.14 }, wrap)
    bind(cg, "BackgroundColor3", "Card"); corner(cg, 10)
    cg.Position = UDim2.fromOffset(290, 0)
    tw(cg, { Position = UDim2.fromOffset(0,0) }, 0.32, Enum.EasingStyle.Back)

    local leftBorder = new("Frame", {
        Position = UDim2.fromOffset(0,8), Size = UDim2.new(0, 5, 1, -16), BackgroundColor3 = col,
    }, cg)
    corner(leftBorder, 3)

    local cst = Instance.new("UIStroke")
    cst.Thickness = 1; cst.Color = col; cst.Transparency = 0.6; cst.Parent = cg

    text(cg, title, 11.5, "Text", F.Bold, {
        Position = UDim2.fromOffset(16,7), Size = UDim2.new(1,-24,0,16),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    text(cg, msg, 10, "Muted", F.Reg, {
        Position = UDim2.fromOffset(16,24), Size = UDim2.new(1,-24,0,16),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })

    local prog = new("Frame", {
        AnchorPoint = Vector2.new(0,1), Position = UDim2.fromScale(0,1),
        Size = UDim2.new(1,0,0,2), BackgroundColor3 = col, BackgroundTransparency = 0.5,
    }, cg)
    tw(prog, { Size = UDim2.new(0,0,0,2) }, dur, Enum.EasingStyle.Linear)

    task.delay(dur, function()
        if not wrap.Parent then
            toastActive = math.max(0, toastActive - 1)
            return
        end
        tw(cg, { Position = UDim2.fromOffset(290,0), GroupTransparency = 1 }, 0.22)
        task.wait(0.25)
        if wrap.Parent then wrap:Destroy() end
        toastActive = math.max(0, toastActive - 1)
        if toastValid and #toastQueue > 0 then
            local nxt = table.remove(toastQueue, 1)
            toastActive = toastActive + 1 -- резервируем освободившийся слот до запуска
            task.spawn(showOneToast, nxt[1], nxt[2], nxt[3], nxt[4])
        end
    end)
end

local function Notify(title, msg, dur, col)
    if not toastValid or destroyed then return end
    if toastActive < MAX_TOASTS then
        toastActive = toastActive + 1 -- резервируем синхронно до task.spawn
        task.spawn(showOneToast, title, msg, dur, col)
    else
        -- Ограничиваем очередь
        if #toastQueue < 20 then
            table.insert(toastQueue, { title, msg, dur, col })
        end
    end
end

-- ═══════════════════════════════════════════════════════════════
-- RIPPLE + TOOLTIP
-- ═══════════════════════════════════════════════════════════════
local function ripple(target, pos)
    if not target.Parent then return end
    local ab, sc = target.AbsolutePosition, math.max(Scale.Scale, 0.1)
    local d = math.max(target.AbsoluteSize.X, target.AbsoluteSize.Y) / sc * 2.2
    local r = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromOffset((pos.X - ab.X)/sc, (pos.Y - ab.Y)/sc),
        Size = UDim2.fromOffset(0,0), BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.7, ZIndex = 3,
    }, target)
    corner(r, UDim.new(0.5,0))
    tw(r, { Size = UDim2.fromOffset(d,d), BackgroundTransparency = 1 }, 0.55)
    task.delay(0.6, function() if r.Parent then r:Destroy() end end)
end

local TipF = new("Frame", {
    Visible = false, AutomaticSize = Enum.AutomaticSize.XY,
    Size = UDim2.fromOffset(0,0), AnchorPoint = Vector2.new(0.5,1), ZIndex = 60,
}, Root)
bind(TipF, "BackgroundColor3", "Card"); corner(TipF, 9); stroke(TipF, "Accent", 1, 0.3); pad(TipF, 10,10,6,6)
local TipL = text(TipF, "", 10.5, "Text", F.Med, {
    AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0,0),
    TextWrapped = true, ZIndex = 61,
})
do local c = Instance.new("UISizeConstraint"); c.MaxSize = Vector2.new(230, 1000); c.Parent = TipL end

local tipToken = 0
local function hideTip() tipToken = tipToken + 1; TipF.Visible = false end
local function showTip(txt, pos)
    tipToken = tipToken + 1; local id = tipToken
    TipL.Text = txt
    local vp = Camera.ViewportSize
    -- clamp по всем сторонам
    local tipW = math.min(230, vp.X - 20)
    local tipH = 60
    local cx = math.clamp(pos.X, tipW/2 + 10, vp.X - tipW/2 - 10)
    local cy = math.clamp(pos.Y - 16, tipH + 10, vp.Y - 10)
    TipF.Position = UDim2.fromOffset(cx, cy)
    TipF.BackgroundTransparency, TipL.TextTransparency = 1, 1
    TipF.Visible = true
    tw(TipF, { BackgroundTransparency = 0 }, 0.18)
    tw(TipL, { TextTransparency = 0 }, 0.18)
    task.delay(2.6, function() if id == tipToken then TipF.Visible = false end end)
end

local function attachTip(row, tip)
    if not tip or tip == "" then return end
    local hid, startP = 0, nil
    reg(row.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1; local id = hid; startP = i.Position
            task.delay(0.5, function()
                if id == hid and row.Parent then
                    row:SetAttribute("tipHold", true)
                    showTip(tip, startP)
                end
            end)
        elseif i.UserInputType == Enum.UserInputType.MouseMovement then
            hid = hid + 1; local id = hid
            task.delay(0.7, function()
                if id == hid and row.Parent then
                    showTip(tip, UIS:GetMouseLocation() - GuiService:GetGuiInset())
                end
            end)
        end
    end))
    reg(row.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch and startP
            and (i.Position - startP).Magnitude > 10 then
            hid = hid + 1
        end
    end))
    reg(row.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1
            task.delay(0.25, function() if row.Parent then row:SetAttribute("tipHold", nil) end end)
        elseif i.UserInputType == Enum.UserInputType.MouseMovement then
            hid = hid + 1; hideTip()
        end
    end))
end

local function bindBar(area, bar, scroller, onRatio)
    local dragging = false
    local function setX(x)
        onRatio(math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1))
    end
    reg(area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true
            if scroller then scroller.ScrollingEnabled = false end
            setX(i.Position.X)
            reg(i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if scroller then scroller.ScrollingEnabled = true end
                end
            end))
        end
    end))
    reg(UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then setX(i.Position.X) end
    end))
end

local FavHub   -- заполняется во вкладке Favorites

-- ═══════════════════════════════════════════════════════════════
-- SECTIONS / COMPONENTS
-- ═══════════════════════════════════════════════════════════════
__stage = "components"
local Sec = {}; Sec.__index = Sec
local allSections, allSectionDots, tabs = {}, {}, {}
local ActiveTab

local function badge(row, icon)
    local b = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5), Position = UDim2.new(0,8,0.5,0),
        Size = UDim2.fromOffset(24,24), BackgroundTransparency = 0.82,
    }, row)
    bind(b, "BackgroundColor3", "Accent"); corner(b, 7)
    text(b, icon, 10.5, "Accent", F.Bold, {
        Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
    })
    return b
end

function Sec:_row(h, name, desc, tip)
    local row = new("Frame", { Size = UDim2.new(1,0,0,h), ClipsDescendants = true }, self.card)
    bind(row, "BackgroundColor3", "Elem"); corner(row, 9)
    local st = stroke(row, "Line", 1, 0.5)
    reg(row.MouseEnter:Connect(function()
        tw(st, { Transparency = 0.0, Color = Theme.Accent }, 0.15)
    end))
    reg(row.MouseLeave:Connect(function()
        tw(st, { Transparency = 0.5, Color = Theme.Line }, 0.2)
    end))
    attachTip(row, tip)
    local key = string.lower((name or "") .. " " .. (desc or ""))
    table.insert(self.items, { row = row, key = key, role = "item" })
    row.LayoutOrder = #self.items
    return row
end

-- ─── Toggle ──────────────────────────────────────────────────
function Sec:Toggle(o)
    local h = o.Desc and 46 or 36
    local tip = o.Tip or (o.Desc and (o.Desc .. "\n(callback)")) or nil
    local row = self:_row(h, o.Name, o.Desc, tip)

    local leftBar = new("Frame", {
        Size = UDim2.fromOffset(3, h), BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 1,
    }, row)
    corner(leftBar, 1)
    table.insert(allSectionDots, leftBar)
    table.insert(refreshers, function()
        if leftBar.Parent then leftBar.BackgroundColor3 = Theme.Accent end
    end)

    badge(row, o.Icon or string.upper(string.sub(o.Name,1,1)))
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40, o.Desc and 6 or 0),
        Size = UDim2.new(1,-120,0,o.Desc and 17 or h),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    if o.Desc then
        text(row, o.Desc, 9.5, "Muted", F.Reg, {
            Position = UDim2.fromOffset(40,24), Size = UDim2.new(1,-120,0,14),
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end

    local track = new("Frame", {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-10,0.5,0),
        Size = UDim2.fromOffset(40,21),
    }, row)
    corner(track, 11)

    local thumb = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5), Position = UDim2.new(0,3,0.5,0),
        Size = UDim2.fromOffset(15,15), BackgroundColor3 = Color3.fromRGB(245,248,255),
    }, track)
    corner(thumb, 8)
    local thumbShadow = Instance.new("UIStroke")
    thumbShadow.Thickness = 1.5; thumbShadow.Color = Color3.fromRGB(255,255,255)
    thumbShadow.Transparency = 0.6; thumbShadow.Parent = thumb
    local thumbGlow = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(0.5,1,0.5,1),
        Size = UDim2.fromOffset(13,13), BackgroundColor3 = C(0,0,0),
        BackgroundTransparency = 0.7, ZIndex = thumb.ZIndex - 1,
    }, track)
    corner(thumbGlow, 7)

    -- Favourite diamond
    local star = new("TextButton", {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-56,0.5,0),
        Size = UDim2.fromOffset(26,26), BackgroundTransparency = 1, ZIndex = 12,
    }, row)
    local dia = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromOffset(9,9), Rotation = 45, BackgroundTransparency = 1, ZIndex = 12,
    }, star)
    local diaSt = Instance.new("UIStroke"); diaSt.Thickness = 1.5; diaSt.Parent = dia
    local starOn = o.StarOn == true
    local function paintStar()
        if not dia.Parent then return end
        tw(dia, { BackgroundTransparency = starOn and 0 or 1, BackgroundColor3 = Theme.Accent }, 0.15)
        tw(diaSt, { Color = starOn and Theme.Accent or Theme.Muted }, 0.15)
    end
    paintStar(); table.insert(refreshers, paintStar)

    local state = o.Default == true
    local obj = { Row = row, listeners = {} }

    local function paintToggle(anim)
        if not track.Parent then return end
        local d = anim and 0.18 or 0
        tw(track, { BackgroundColor3 = state and Theme.Accent or Theme.Line }, d)
        tw(thumb, { Position = state and UDim2.new(0,22,0.5,0) or UDim2.new(0,3,0.5,0) }, d, Enum.EasingStyle.Back)
        tw(leftBar, { BackgroundTransparency = state and 0 or 1 }, d)
    end
    paintToggle(false)
    table.insert(refreshers, function() paintToggle(true) end)

    local function apply(v, silent)
        v = v and true or false
        if v == state then return true end
        state = v; paintToggle(true)
        if not silent and o.Callback then safe(o.Callback, state) end
        for _, fn in pairs(obj.listeners) do safe(fn, state) end
        return true
    end
    obj.Set = apply
    obj.Get = function() return state end
    obj.Destroy = function() if row.Parent then row:Destroy() end end

    local favObj
    local function toggleFav()
        if not FavHub then return end
        if favObj then
            local fo = favObj; favObj = nil
            obj.listeners[fo] = nil
            FavHub.remove(fo)
            starOn = false
        else
            local fo = FavHub.add({
                Name = o.Name, Desc = o.Desc, Icon = o.Icon, Tip = tip,
                Default = state, StarOn = true,
                Callback = function(v) obj.Set(v) end,
                StarAction = function() toggleFav() end,
            })
            favObj = fo
            obj.listeners[fo] = function(v) fo.Set(v) end
            starOn = true
        end
        paintStar()
    end
    reg(star.Activated:Connect(function()
        if o.StarAction then o.StarAction() else toggleFav() end
    end))

    local b = hit(row)
    reg(b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end))
    reg(b.Activated:Connect(function()
        if row:GetAttribute("tipHold") then return end
        apply(not state)
    end))
    return obj
end

-- ─── Slider ──────────────────────────────────────────────────
function Sec:Slider(o)
    -- Валидация
    local min  = tonumber(o.Min) or 0
    local max  = tonumber(o.Max) or 100
    local step = tonumber(o.Step) or 1
    local function finiteNumber(v)
        return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
    end
    if not finiteNumber(min) then min = 0 end
    if not finiteNumber(max) or max <= min then max = min + 100 end
    if not finiteNumber(step) or step <= 0 then step = 1 end
    local function snapValue(v)
        v = math.clamp(tonumber(v) or min, min, max)
        return math.clamp(min + math.floor((v - min) / step + 0.5) * step, min, max)
    end
    local val = snapValue(o.Default)
    local row = self:_row(50, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10,5), Size = UDim2.new(1,-90,0,18) })
    local vb = new("Frame", {
        AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-8,0,6),
        Size = UDim2.fromOffset(60,20), BackgroundTransparency = 0.84,
    }, row)
    bind(vb, "BackgroundColor3", "Accent"); corner(vb, 6)
    local vl = text(vb, "", 10.5, "Accent", F.Bold, {
        Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
    })
    local bar = new("Frame", { Position = UDim2.new(0,10,0,36), Size = UDim2.new(1,-20,0,5) }, row)
    bind(bar, "BackgroundColor3", "Line"); corner(bar, 3)
    local fill = new("Frame", { Size = UDim2.fromScale(0,1), BackgroundColor3 = Color3.new(1,1,1) }, bar)
    corner(fill, 3); accentGrad(fill, 0)
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0,0.5),
        Size = UDim2.fromOffset(15,15), BackgroundColor3 = Color3.fromRGB(245,248,255),
    }, bar)
    corner(knob, 8); stroke(knob, "Accent", 2, 0)

    local function render(anim)
        local r = (val - min) / (max - min)
        local d = anim and 0.06 or 0
        tw(fill, { Size = UDim2.fromScale(r,1) }, d)
        tw(knob, { Position = UDim2.fromScale(r,0.5) }, d)
        vl.Text = tostring(math.floor(val*100+0.5)/100) .. (o.Suffix or "")
    end
    render(false)

    local function setFromX(x)
        local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local v = min + (max - min) * r
        v = math.clamp(math.floor((v - min)/step + 0.5)*step + min, min, max)
        if v ~= val then
            val = v; render(true)
            if o.Callback then safe(o.Callback, val) end
        end
    end

    local dragging = false
    local area = new("TextButton", {
        BackgroundTransparency = 1, Position = UDim2.new(0,0,0,22),
        Size = UDim2.new(1,0,0,28), ZIndex = 10,
    }, row)
    reg(area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true
            if self.page then self.page.ScrollingEnabled = false end
            setFromX(i.Position.X)
            tw(knob, { Size = UDim2.fromOffset(19,19) }, 0.12)
            reg(i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if self.page then self.page.ScrollingEnabled = true end
                    tw(knob, { Size = UDim2.fromOffset(15,15) }, 0.12)
                end
            end))
        end
    end))
    reg(UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then setFromX(i.Position.X) end
    end))

    local function Set(v, silent)
        v = snapValue(v)
        val = v; render(true)
        if not silent and o.Callback then safe(o.Callback, val) end
        return true
    end
    return { Row = row, Get = function() return val end, Set = Set, Destroy = function() if row.Parent then row:Destroy() end end }
end

-- ─── Dropdown ────────────────────────────────────────────────
function Sec:Dropdown(o)
    local opts = o.Options or {}
    if #opts == 0 then opts = { "—" } end
    local cur  = o.Default or opts[1]
    -- валидация Default
    local valid = false
    for _, v in ipairs(opts) do if v == cur then valid = true break end end
    if not valid then cur = opts[1] end

    local ROW_H   = 38
    local MAX_VIS = math.min(5, #opts)   -- max 5 видимых опций
    local LIST_H  = MAX_VIS * 28 + 4

    local row = self:_row(ROW_H, o.Name, nil, o.Tip)
    badge(row, o.Icon or "v")
    text(row, o.Name, 12.5, "Text", F.Semi, { Position = UDim2.fromOffset(40,0), Size = UDim2.new(1,-150,0,ROW_H) })

    local btn = new("TextButton", {
        AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-8,0,7),
        Size = UDim2.fromOffset(108,24), ZIndex = 5,
    }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, "Accent", 1, 0.55)
    local valL = text(btn, cur, 10.5, "Accent", F.Bold, {
        Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-28,1,0),
        ZIndex = 6, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local arrow = text(btn, "v", 10, "Accent", F.Bold, {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-6,0.5,0),
        Size = UDim2.fromOffset(14,14), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
    })

    -- ScrollingFrame для списка
    local listFrame = new("ScrollingFrame", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(8, ROW_H + 4),
        Size = UDim2.new(1,-16,0,LIST_H),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarImageTransparency = 0.3, Visible = false, ZIndex = 8,
    }, row)
    bind(listFrame, "ScrollBarImageColor3", "Accent")
    vlist(listFrame, 2)

    local optBtns = {}
    local open = false
    local expandH = ROW_H + LIST_H + 8

    local function paint()
        for _, b in ipairs(optBtns) do
            local on = (b.name == cur)
            if b.l.Parent then tw(b.l, { TextColor3 = on and Theme.Accent or Theme.Text }, 0.15) end
            if b.f.Parent then tw(b.f, { BackgroundTransparency = on and 0.85 or 1 }, 0.15) end
        end
        valL.Text = tostring(cur)
    end

    for _, name in ipairs(opts) do
        local f = new("TextButton", {
            Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1, ZIndex = 9,
        }, listFrame)
        bind(f, "BackgroundColor3", "Accent"); corner(f, 6)
        local l = text(f, name, 11, "Text", F.Med, {
            Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-10,1,0), ZIndex = 10,
        })
        table.insert(optBtns, { name = name, f = f, l = l })
        reg(f.Activated:Connect(function()
            cur = name; paint()
            open = false
            listFrame.Visible = false
            tw(row, { Size = UDim2.new(1,0,0,ROW_H) }, 0.22)
            tw(arrow, { Rotation = 0 }, 0.2)
            if o.Callback then safe(o.Callback, cur) end
        end))
    end
    paint(); table.insert(refreshers, paint)

    reg(btn.Activated:Connect(function()
        open = not open
        listFrame.Visible = open
        tw(row, { Size = UDim2.new(1,0,0,open and expandH or ROW_H) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end))

    local function Set(v, silent)
        for _, name in ipairs(opts) do
            if name == v then
                cur = v; paint()
                if not silent and o.Callback then safe(o.Callback, cur) end
                return true
            end
        end
        return false
    end
    return {
        Row = row,
        Get = function() return cur end,
        Set = Set,
        Destroy = function() if row.Parent then row:Destroy() end end,
    }
end

-- ─── Segment ─────────────────────────────────────────────────
function Sec:Segment(o)
    local opts = o.Options or {}
    if #opts < 2 then opts = #opts == 1 and { opts[1], opts[1] } or { "A", "B" } end
    local idx = 1
    for i, v in ipairs(opts) do if v == o.Default then idx = i end end
    local row = self:_row(56, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10,4), Size = UDim2.new(1,-20,0,18) })
    local track = new("Frame", { Position = UDim2.new(0,8,0,25), Size = UDim2.new(1,-16,0,25) }, row)
    bind(track, "BackgroundColor3", "Panel"); corner(track, 8)
    local n = #opts
    local pill = new("Frame", {
        Size = UDim2.new(1/n,-4,1,-4), Position = UDim2.new((idx-1)/n,2,0,2),
        BackgroundTransparency = 0.78,
    }, track)
    bind(pill, "BackgroundColor3", "Accent"); corner(pill, 6); stroke(pill, "Accent", 1, 0.4)
    local labels = {}
    for i, name in ipairs(opts) do
        local b = new("TextButton", {
            BackgroundTransparency = 1,
            Position = UDim2.fromScale((i-1)/n,0), Size = UDim2.fromScale(1/n,1), ZIndex = 5,
        }, track)
        labels[i] = text(b, name, 10.5, "Muted", F.Bold, {
            Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
        })
        reg(b.Activated:Connect(function()
            idx = i
            tw(pill, { Position = UDim2.new((i-1)/n,2,0,2) }, 0.22, Enum.EasingStyle.Back)
            for j, l in ipairs(labels) do
                if l.Parent then tw(l, { TextColor3 = (j==idx) and Theme.Accent or Theme.Muted }, 0.15) end
            end
            if o.Callback then safe(o.Callback, name) end
        end))
    end
    local function paint()
        for j, l in ipairs(labels) do
            if l.Parent then tw(l, { TextColor3 = (j==idx) and Theme.Accent or Theme.Muted }, 0.2) end
        end
    end
    paint(); table.insert(refreshers, paint)
    return {
        Row = row,
        Get = function() return opts[idx] end,
        Set = function(v, silent)
            for i, name in ipairs(opts) do
                if name == v then
                    idx = i
                    tw(pill, { Position = UDim2.new((i-1)/n,2,0,2) }, 0.22, Enum.EasingStyle.Back)
                    paint()
                    if not silent and o.Callback then safe(o.Callback, name) end
                    return true
                end
            end
            return false
        end,
        Destroy = function() if row.Parent then row:Destroy() end end,
    }
end

-- ─── Colors ──────────────────────────────────────────────────
function Sec:Colors(o)
    local colors = o.Colors or {}
    if #colors == 0 then colors = { Color3.new(1,0,0) } end
    local sel = math.clamp(tonumber(o.Default) or 1, 1, #colors)
    local row = self:_row(52, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10,4), Size = UDim2.new(1,-20,0,18) })
    local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10,26), Size = UDim2.new(1,-20,0,20) }, row)
    local ll = Instance.new("UIListLayout")
    ll.FillDirection = Enum.FillDirection.Horizontal; ll.Padding = UDim.new(0,8); ll.Parent = holder
    local ring = {}
    for i, col in ipairs(colors) do
        local s = new("TextButton", { Size = UDim2.fromOffset(20,20), BackgroundColor3 = col }, holder)
        corner(s, 10)
        local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.new(1,1,1)
        st.Transparency = (i == sel) and 0 or 1; st.Parent = s; ring[i] = st
        reg(s.Activated:Connect(function()
            sel = i
            for j, r in ipairs(ring) do if r.Parent then tw(r, { Transparency = (j==sel) and 0 or 1 }, 0.15) end end
            if o.Callback then safe(o.Callback, col) end
        end))
    end
    return {
        Row = row,
        Get = function() return colors[sel] end,
        Set = function(i, silent)
            i = tonumber(i)
            if not i or i ~= i or i == math.huge or i == -math.huge then return false end
            i = math.clamp(math.floor(i), 1, #colors)
            local changed = sel ~= i
            sel = i
            for j, r in ipairs(ring) do if r.Parent then tw(r, { Transparency = (j==sel) and 0 or 1 }, 0.15) end end
            if changed and not silent and o.Callback then safe(o.Callback, colors[sel]) end
            return true
        end,
        Destroy = function() if row.Parent then row:Destroy() end end,
    }
end

-- ─── Button ──────────────────────────────────────────────────
function Sec:Button(o)
    local row = self:_row(34, o.Name, nil, o.Tip)
    local col = o.Color
    local lbl = text(row, o.Name, 12, col or "Accent", F.Bold, {
        Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
    })
    local b = hit(row)
    reg(b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end))
    reg(b.Activated:Connect(function()
        row.BackgroundTransparency = 0.5
        tw(row, { BackgroundTransparency = 0 }, 0.35)
        if o.Callback then safe(o.Callback) end
    end))
    return { Label = lbl, Destroy = function() if row.Parent then row:Destroy() end end }
end

-- ─── Label ───────────────────────────────────────────────────
function Sec:Label(txt)
    local l = text(self.card, txt, 10, "Muted", F.Reg, {
        Size = UDim2.new(1,0,0,0), AutomaticSize = Enum.AutomaticSize.Y,
        TextWrapped = true,
    })
    l.LayoutOrder = #self.items + 1
    -- индексируем для поиска
    table.insert(self.items, { row = l, key = string.lower(txt or ""), role = "label" })
    return l
end

-- ─── Info ────────────────────────────────────────────────────
function Sec:Info(k, v)
    local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1,0,0,22) }, self.card)
    table.insert(self.items, { row = row, key = string.lower(k .. " " .. v), role = "item" })
    row.LayoutOrder = #self.items
    text(row, k, 10.5, "Muted", F.Semi, { Position = UDim2.fromOffset(4,0), Size = UDim2.new(0.45,0,1,0) })
    local val = text(row, v, 11, "Text", F.Bold, {
        AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-4,0,0),
        Size = UDim2.new(0.55,0,1,0), TextXAlignment = Enum.TextXAlignment.Right,
    })
    return val
end

-- ─── Custom ──────────────────────────────────────────────────
function Sec:Custom(h, builder, searchKey)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1,0,0,h) }, self.card)
    -- searchKey позволяет индексировать Custom-элементы
    table.insert(self.items, { row = f, key = string.lower(searchKey or ""), role = "custom" })
    f.LayoutOrder = #self.items
    builder(f)
    return f
end

-- ─── Input ───────────────────────────────────────────────────
function Sec:Input(o)
    local row = self:_row(40, o.Name, nil, o.Tip)
    badge(row, o.Icon or "T")
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40,0), Size = UDim2.new(0.4,-40,1,0),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local box = new("Frame", {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-8,0.5,0),
        Size = UDim2.new(0.6,-18,0,26),
    }, row)
    bind(box, "BackgroundColor3", "Panel"); corner(box, 7)
    local bs = stroke(box, "Line", 1, 0.2)
    local tb = new("TextBox", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(8,0),
        Size = UDim2.new(1,-16,1,0), Text = o.Default or "",
        PlaceholderText = o.Placeholder or "...", ClearTextOnFocus = false,
        Font = F.Bold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, box)
    bind(tb, "TextColor3", "Accent"); bind(tb, "PlaceholderColor3", "Muted")
    reg(tb.Focused:Connect(function() bs.Color = Theme.Accent; tw(bs, { Transparency = 0 }, 0.15) end))

    local function normalizeInput(value)
        local result = tostring(value == nil and "" or value)
        if not o.Numeric then return result, true end
        local number = tonumber(result)
        if not number or number ~= number or number == math.huge or number == -math.huge then
            local fallback = tostring(o.Default == nil and "" or o.Default)
            local fallbackNumber = tonumber(fallback)
            if not fallbackNumber then return fallback, false end
            number = fallbackNumber
        end
        if type(o.Min) == "number" then number = math.max(number, o.Min) end
        if type(o.Max) == "number" then number = math.min(number, o.Max) end
        return tostring(number), true
    end

    if o.Numeric then
        reg(tb:GetPropertyChangedSignal("Text"):Connect(function()
            -- Разрешаем промежуточный ввод: знак, цифры и одну десятичную точку.
            local t = tb.Text
            local clean = string.match(t, "^-?%d*%.?%d*") or ""
            if clean ~= t then
                local cp = tb.CursorPosition
                tb.Text = clean
                tb.CursorPosition = math.min(cp, #clean + 1)
            end
        end))
    end

    reg(tb.FocusLost:Connect(function()
        bs.Color = Theme.Line; tw(bs, { Transparency = 0.2 }, 0.15)
        local normalized = normalizeInput(tb.Text)
        tb.Text = normalized
        if o.Callback then safe(o.Callback, tb.Text) end
    end))

    local function Set(value, silent)
        local normalized, valid = normalizeInput(value)
        local changed = tb.Text ~= normalized
        tb.Text = normalized
        if changed and not silent and o.Callback then safe(o.Callback, tb.Text) end
        return valid
    end

    return {
        Row = row,
        Get = function() return tb.Text end,
        Set = Set,
        Destroy = function() if row.Parent then row:Destroy() end end,
    }
end

-- ─── Keybind ─────────────────────────────────────────────────
function Sec:Keybind(o)
    local function normalizeKey(value)
        if typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode then
            return value
        end
        if type(value) == "string" and value ~= "" then
            local ok, item = pcall(function() return Enum.KeyCode[value] end)
            if ok and item then return item end
        end
        return Enum.KeyCode.Unknown
    end

    local key = normalizeKey(o.Default)
    local capturing = false
    local row = self:_row(38, o.Name, o.Desc, o.Tip)
    badge(row, o.Icon or "K")
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40,0), Size = UDim2.new(1,-150,1,0),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local keyButton = new("TextButton", {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-8,0.5,0),
        Size = UDim2.fromOffset(94,26), Text = "", AutoButtonColor = false,
    }, row)
    bind(keyButton, "BackgroundColor3", "Panel"); corner(keyButton, 7)
    local keyStroke = stroke(keyButton, "Line", 1, 0.2)
    local keyLabel = text(keyButton, "", 10.5, "Accent", F.Bold, {
        Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
    })

    local function render()
        keyLabel.Text = capturing and "PRESS KEY..." or (key == Enum.KeyCode.Unknown and "NONE" or key.Name)
        keyStroke.Color = capturing and Theme.Accent or Theme.Line
    end
    render()

    local function Set(value, silent)
        key = normalizeKey(value)
        capturing = false
        render()
        if not silent and o.Callback then safe(o.Callback, key, false) end
        return true
    end

    reg(keyButton.Activated:Connect(function()
        if destroyed then return end
        capturing = true
        render()
    end))
    reg(UIS.InputBegan:Connect(function(input, processed)
        if destroyed then return end
        if capturing then
            if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
            if input.KeyCode == Enum.KeyCode.Unknown then return end
            key = (input.KeyCode == Enum.KeyCode.Escape) and Enum.KeyCode.Unknown or input.KeyCode
            capturing = false
            render()
            if o.Callback then safe(o.Callback, key, false) end
            return
        end
        if not processed and not UIS:GetFocusedTextBox()
            and key ~= Enum.KeyCode.Unknown and input.KeyCode == key then
            if o.Callback then safe(o.Callback, key, true) end
        end
    end))

    return {
        Row = row,
        Get = function() return key end,
        Set = Set,
        Destroy = function()
            capturing = false
            if row.Parent then row:Destroy() end
        end,
    }
end

-- ─── Stepper ─────────────────────────────────────────────────
function Sec:Stepper(o)
    local min  = tonumber(o.Min) or 0
    local max  = tonumber(o.Max) or 100
    local step = tonumber(o.Step) or 1
    local function finiteNumber(v)
        return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
    end
    if not finiteNumber(min) then min = 0 end
    if not finiteNumber(max) or max <= min then max = min + 100 end
    if not finiteNumber(step) or step <= 0 then step = 1 end
    local function snapValue(v)
        v = math.clamp(tonumber(v) or min, min, max)
        return math.clamp(min + math.floor((v - min) / step + 0.5) * step, min, max)
    end
    local val = snapValue(o.Default)

    local row = self:_row(36, o.Name, nil, o.Tip)
    badge(row, o.Icon or "#")
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40,0), Size = UDim2.new(1,-160,1,0),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local box = new("Frame", {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-8,0.5,0),
        Size = UDim2.fromOffset(108,26),
    }, row)
    bind(box, "BackgroundColor3", "Panel"); corner(box, 8)
    local vl = text(box, "", 11.5, "Accent", F.Bold, {
        Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
    })
    local function render() vl.Text = tostring(math.floor(val*100+0.5)/100) .. (o.Suffix or "") end
    render()

    local function mk(sym, x, d)
        local b = new("TextButton", {
            Position = UDim2.fromOffset(x,2), Size = UDim2.fromOffset(26,22),
            ZIndex = 5, ClipsDescendants = true,
        }, box)
        bind(b, "BackgroundColor3", "Elem"); corner(b, 6)
        text(b, sym, 15, "Text", F.Bold, {
            Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
        })
        reg(b.InputBegan:Connect(function(i) if isPress(i) then ripple(b, i.Position) end end))
        reg(b.Activated:Connect(function()
            val = snapValue(val + d*step); render()
            if o.Callback then safe(o.Callback, val) end
        end))
    end
    mk("-", 2, -1); mk("+", 80, 1)

    local function Set(v, silent)
        val = snapValue(v); render()
        if not silent and o.Callback then safe(o.Callback, val) end
        return true
    end
    return { Row = row, Get = function() return val end, Set = Set, Destroy = function() if row.Parent then row:Destroy() end end }
end

-- ─── MultiSelect ─────────────────────────────────────────────
function Sec:MultiSelect(o)
    local opts = o.Options or {}
    if #opts == 0 then opts = { "—" } end
    local sel = {}
    for _, v in ipairs(o.Default or {}) do
        -- только допустимые значения
        for _, opt in ipairs(opts) do
            if opt == v then sel[v] = true break end
        end
    end

    local ROW_H   = 38
    local MAX_VIS = math.min(5, #opts)
    local LIST_H  = MAX_VIS * 28 + 4

    local row = self:_row(ROW_H, o.Name, nil, o.Tip)
    badge(row, o.Icon or "MS")
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40,0), Size = UDim2.new(1,-165,0,ROW_H),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local btn = new("TextButton", {
        AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-8,0,7),
        Size = UDim2.fromOffset(114,24), ZIndex = 5,
    }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, "Accent", 1, 0.55)
    local valL = text(btn, "", 10.5, "Accent", F.Bold, {
        Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-28,1,0), ZIndex = 6,
    })
    local arrow = text(btn, "v", 10, "Accent", F.Bold, {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-6,0.5,0),
        Size = UDim2.fromOffset(14,14), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
    })

    local listFrame = new("ScrollingFrame", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(8, ROW_H + 4),
        Size = UDim2.new(1,-16,0,LIST_H),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarImageTransparency = 0.3, Visible = false, ZIndex = 8,
    }, row)
    bind(listFrame, "ScrollBarImageColor3", "Accent")
    vlist(listFrame, 2)

    local fills = {}
    local function paint()
        local n = 0
        for name, f in pairs(fills) do
            local on = sel[name] == true
            if on then n = n + 1 end
            if f.fill.Parent then tw(f.fill, { BackgroundTransparency = on and 0 or 1 }, 0.15) end
            if f.lbl.Parent  then tw(f.lbl,  { TextColor3 = on and Theme.Accent or Theme.Text }, 0.15) end
        end
        valL.Text = n .. " выбрано"
    end

    for _, name in ipairs(opts) do
        local f = new("TextButton", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1, ZIndex = 9 }, listFrame)
        local lbl = text(f, name, 11, "Text", F.Med, { Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-40,1,0), ZIndex = 10 })
        local cb = new("Frame", {
            AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-8,0.5,0),
            Size = UDim2.fromOffset(15,15), BackgroundTransparency = 1, ZIndex = 10,
        }, f)
        corner(cb, 5); stroke(cb, "Accent", 1.5, 0.1)
        local fill = new("Frame", {
            AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5),
            Size = UDim2.fromOffset(7,7), BackgroundTransparency = 1, ZIndex = 11,
        }, cb)
        bind(fill, "BackgroundColor3", "Accent"); corner(fill, 3)
        fills[name] = { fill = fill, lbl = lbl }
        reg(f.Activated:Connect(function()
            sel[name] = (not sel[name]) or nil
            paint()
            if o.Callback then
                -- передаём копию
                local copy = {}
                for k, v in pairs(sel) do copy[k] = v end
                safe(o.Callback, copy)
            end
        end))
    end
    paint(); table.insert(refreshers, paint)

    local open = false
    local expandH = ROW_H + LIST_H + 8
    reg(btn.Activated:Connect(function()
        open = not open
        listFrame.Visible = open
        tw(row, { Size = UDim2.new(1,0,0,open and expandH or ROW_H) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end))

    local function GetCopy()
        local copy = {}
        for k, v in pairs(sel) do copy[k] = v end
        return copy
    end
    local function Set(newSel, silent)
        sel = {}
        if type(newSel) == "table" then
            for k, v in pairs(newSel) do
                for _, opt in ipairs(opts) do
                    if opt == k and v then sel[k] = true break end
                end
            end
        end
        paint()
        if not silent and o.Callback then safe(o.Callback, GetCopy()) end
        return type(newSel) == "table"
    end
    return { Get = GetCopy, Set = Set, Destroy = function() if row.Parent then row:Destroy() end end }
end

-- ─── ColorPicker ─────────────────────────────────────────────
function Sec:ColorPicker(o)
    local h, s, v = Color3.toHSV(o.Default or Theme.Accent)
    h = math.clamp(h, 0, 0.999)
    local row = self:_row(104, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10,5), Size = UDim2.new(1,-130,0,18) })
    local hex = text(row, "", 10, "Muted", F.Bold, {
        AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-44,0,6),
        Size = UDim2.fromOffset(70,16), TextXAlignment = Enum.TextXAlignment.Right,
    })
    local sw = new("Frame", { AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-10,0,5), Size = UDim2.fromOffset(28,18) }, row)
    corner(sw, 5)
    local sws = Instance.new("UIStroke"); sws.Thickness = 1; sws.Color = Color3.new(1,1,1); sws.Transparency = 0.6; sws.Parent = sw
    local grads, knobs = {}, {}
    local rainbow = {}
    for i = 0, 6 do table.insert(rainbow, ColorSequenceKeypoint.new(i/6, Color3.fromHSV(i/6*0.999,1,1))) end

    local function render()
        local c = Color3.fromHSV(math.clamp(h,0,0.999), s, v)
        if sw.Parent then sw.BackgroundColor3 = c end
        if hex.Parent then
            hex.Text = string.format("#%02X%02X%02X",
                math.floor(c.R*255+0.5), math.floor(c.G*255+0.5), math.floor(c.B*255+0.5))
        end
        if grads[1] then grads[1].Color = ColorSequence.new(rainbow) end
        if grads[2] then grads[2].Color = ColorSequence.new(Color3.fromHSV(math.clamp(h,0,0.999),0,v), Color3.fromHSV(math.clamp(h,0,0.999),1,v)) end
        if grads[3] then grads[3].Color = ColorSequence.new(Color3.new(0,0,0), Color3.fromHSV(math.clamp(h,0,0.999),s,1)) end
        if knobs[1] then knobs[1].Position = UDim2.fromScale(h,0.5) end
        if knobs[2] then knobs[2].Position = UDim2.fromScale(s,0.5) end
        if knobs[3] then knobs[3].Position = UDim2.fromScale(v,0.5) end
        return c
    end

    local names = { "H","S","V" }
    for i = 1, 3 do
        local y = 32 + (i-1)*22
        text(row, names[i], 9.5, "Muted", F.Bold, { Position = UDim2.fromOffset(10,y-4), Size = UDim2.fromOffset(14,16) })
        local bar = new("Frame", {
            Position = UDim2.new(0,28,0,y), Size = UDim2.new(1,-40,0,8),
            BackgroundColor3 = Color3.new(1,1,1),
        }, row)
        corner(bar, 4)
        local g = Instance.new("UIGradient"); g.Parent = bar; grads[i] = g
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0,0.5),
            Size = UDim2.fromOffset(14,14), BackgroundColor3 = Color3.fromRGB(245,248,255), ZIndex = 4,
        }, bar)
        corner(knob, 7); stroke(knob, "Accent", 2, 0); knobs[i] = knob
        local area = new("TextButton", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0,28,0,y-8), Size = UDim2.new(1,-40,0,24), ZIndex = 10,
        }, row)
        bindBar(area, bar, self.page, function(r)
            if i == 1 then h = r elseif i == 2 then s = r else v = r end
            local c = render()
            if o.Callback then safe(o.Callback, c) end
        end)
    end
    render()

    local function Set(col, silent)
        if typeof(col) ~= "Color3" then return false end
        h, s, v = Color3.toHSV(col)
        h = math.clamp(h, 0, 0.999)
        local c = render()
        if not silent and o.Callback then safe(o.Callback, c) end
        return true
    end
    return {
        Row = row,
        Get = function() return Color3.fromHSV(math.clamp(h,0,0.999),s,v) end,
        Set = Set,
        Destroy = function() if row.Parent then row:Destroy() end end,
    }
end

-- ═══════════════════════════════════════════════════════════════
-- TABS
-- ═══════════════════════════════════════════════════════════════
local function animateTab(t)
    for i, sc in ipairs(t.sections) do
        sc.card.GroupTransparency = 1
        task.delay((i-1)*0.07, function()
            if sc.card.Parent then tw(sc.card, { GroupTransparency = 0 }, 0.4) end
        end)
    end
end

local function selectTab(t, instant)
    if ActiveTab == t then return end
    ActiveTab = t
    for _, x in ipairs(tabs) do
        local on = (x == t)
        if on then
            tw(x.btn, { BackgroundTransparency = 0 }, 0.2)
            if x.accentGradRef then x.accentGradRef.Parent = x.btn end
        else
            tw(x.btn, { BackgroundTransparency = 1 }, 0.2)
            if x.accentGradRef then x.accentGradRef.Parent = nil end
        end
        x.page.Visible = on
        tw(x.ind, { Size = UDim2.fromOffset(3, on and 20 or 0) }, 0.2)
        tw(x.lbl, { TextColor3 = on and Color3.new(1,1,1) or Theme.Muted, TextSize = on and 12.5 or 12 }, 0.2)
        tw(x.ico, {
            Size = UDim2.fromOffset(on and 28 or 24, on and 28 or 24),
            BackgroundTransparency = on and 0.6 or 0.9,
        }, 0.2)
    end
    if not instant then
        t.page.Position = UDim2.fromOffset(0,14)
        tw(t.page, { Position = UDim2.fromOffset(0,0) }, 0.35)
        animateTab(t)
    end
end

local function Tab(name, icon)
    local page = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1,1), Visible = false }, Content)
    local function column(xScale, xOff, padL, padR)
        local sc = new("ScrollingFrame", {
            BackgroundTransparency = 1, Position = UDim2.new(xScale,xOff,0,0),
            Size = UDim2.new(0.5,-5,1,0), ScrollBarThickness = 3,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarImageTransparency = 0.2,
            ElasticBehavior = Enum.ElasticBehavior.Always,
        }, page)
        bind(sc, "ScrollBarImageColor3", "Accent")
        pad(sc, padL, padR, 10, 18); vlist(sc, 10)
        return sc
    end
    local left  = column(0,0,10,8)
    local right = column(0.5,5,8,12)

    local btn = new("TextButton", {
        Size = UDim2.new(1,0,0,36), BackgroundTransparency = 1,
        LayoutOrder = #tabs+1, BackgroundColor3 = Color3.new(1,1,1),
    }, TabList)
    corner(btn, 9); btn.ClipsDescendants = true

    local tabGrad = Instance.new("UIGradient")
    tabGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
    tabGrad.Rotation = 90
    regGradient(tabGrad)
    tabGrad.Parent = nil

    reg(btn.InputBegan:Connect(function(i) if isPress(i) then ripple(btn, i.Position) end end))

    local ind = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5), Position = UDim2.new(0,0,0.5,0),
        Size = UDim2.fromOffset(3,0),
    }, btn)
    bind(ind, "BackgroundColor3", "Accent"); corner(ind, 2)

    local ico = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5), Position = UDim2.new(0,9,0.5,0),
        Size = UDim2.fromOffset(24,24), BackgroundTransparency = 0.9,
    }, btn)
    bind(ico, "BackgroundColor3", "Accent"); corner(ico, 7)
    text(ico, icon, 11, "Accent", F.Bold, { Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center })

    local lbl = text(btn, name, 12, "Muted", F.Semi, { Position = UDim2.fromOffset(40,0), Size = UDim2.new(1,-44,1,0) })

    local t = { name = name, page = page, btn = btn, ind = ind, lbl = lbl, ico = ico, sections = {}, accentGradRef = tabGrad }

    function t:Section(title, side)
        local col = (side == "Right") and right or left
        local card = new("CanvasGroup", { Size = UDim2.new(1,0,0,0), AutomaticSize = Enum.AutomaticSize.Y }, col)
        bind(card, "BackgroundColor3", "Card"); corner(card, 12)
        local cst = Instance.new("UIStroke")
        cst.Thickness = 1; cst.Color = Theme.Line; cst.Transparency = 0.3; cst.Parent = card
        table.insert(refreshers, function() if card.Parent then cst.Color = Theme.Line end end)
        pad(card, 8,8,8,10); vlist(card, 6)

        local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1,0,0,22), LayoutOrder = 0 }, card)
        local secBorder = new("Frame", { Size = UDim2.fromOffset(3,22), BackgroundColor3 = Theme.Accent }, head)
        corner(secBorder, 1)
        table.insert(allSectionDots, secBorder)
        table.insert(refreshers, function() if secBorder.Parent then secBorder.BackgroundColor3 = Theme.Accent end end)
        text(head, string.upper(title), 10.5, "Accent", F.Bold, { Position = UDim2.fromOffset(10,0), Size = UDim2.new(1,-10,1,0) })

        local s = setmetatable({ card = card, page = col, items = {}, tab = t, title = title }, Sec)
        table.insert(allSections, s); table.insert(t.sections, s)
        return s
    end

    reg(btn.Activated:Connect(function() selectTab(t) end))
    table.insert(refreshers, function()
        if lbl.Parent then tw(lbl, { TextColor3 = (ActiveTab == t) and Color3.new(1,1,1) or Theme.Muted }, 0.2) end
        if ActiveTab == t and tabGrad.Parent ~= btn then tabGrad.Parent = btn
        elseif ActiveTab ~= t and tabGrad.Parent == btn then tabGrad.Parent = nil end
    end)
    table.insert(tabs, t)
    return t
end

-- ═══════════════════════════════════════════════════════════════
-- ПОИСК  — debounce 120ms, подсветка хранит роль не Color3
-- ═══════════════════════════════════════════════════════════════
local searchHighlighted = {}   -- { lbl, role }  role = "Text"|"Accent"|...

local function clearHighlights()
    for _, h in ipairs(searchHighlighted) do
        pcall(function()
            if h.lbl.Parent then
                -- восстанавливаем семантический цвет по роли
                h.lbl.TextColor3 = Theme[h.role] or Theme.Text
            end
        end)
    end
    searchHighlighted = {}
end

local function applySearch(q)
    q = string.lower(q or "")
    clearHighlights()
    local counts = {}
    for _, s in ipairs(allSections) do
        local any = false
        for _, it in ipairs(s.items) do
            -- Custom с пустым key — видим всегда
            local m = (q == "") or (it.role == "custom" and it.key == "") or
                (it.key ~= "" and string.find(it.key, q, 1, true) ~= nil)
            if it.row.Parent then it.row.Visible = m end
            if m and q ~= "" then
                for _, child in ipairs(it.row:GetDescendants()) do
                    if child:IsA("TextLabel") and child.TextColor3 == Theme.Text then
                        table.insert(searchHighlighted, { lbl = child, role = "Text" })
                        child.TextColor3 = Theme.Accent
                    end
                end
            end
            if m then any = true end
        end
        if s.card.Parent then s.card.Visible = (q == "") or any end
        counts[s.tab] = (counts[s.tab] or 0) + (any and 1 or 0)
    end
    if q ~= "" and ActiveTab and (counts[ActiveTab] or 0) == 0 then
        for _, t in ipairs(tabs) do
            if (counts[t] or 0) > 0 then selectTab(t); break end
        end
    end
end

local searchDebounce
reg(SearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    if searchDebounce then task.cancel(searchDebounce) end
    searchDebounce = task.delay(0.12, function() applySearch(SearchInput.Text) end)
end))

-- ═══════════════════════════════════════════════════════════════
-- THEME APPLY  — обновляет все градиенты включая Parent=nil
-- ═══════════════════════════════════════════════════════════════
local function applyTheme(name)
    local t = Themes[name]
    if not t then return end
    CurrentTheme = name
    for k, vv in pairs(t) do Theme[k] = vv end
    for i = #bindings, 1, -1 do
        local b = bindings[i]
        if b.o.Parent then
            tw(b.o, { [b.p] = Theme[b.k] }, 0.35)
        else
            table.remove(bindings, i)
        end
    end
    -- обновляем ВСЕ градиенты (включая отсоединённые от Parent — не удалённые)
    for _, g in ipairs(gradients) do
        pcall(function()
            g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
        end)
    end
    -- RefreshERS
    for _, f in ipairs(refreshers) do pcall(f) end
    -- Явно возвращаем RGB-каналы если выключены
    if not RGBState.stroke then
        StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
    end
    -- Поиск: обновляем highlight-цвета
    clearHighlights()
    if SearchInput.Text ~= "" then
        task.defer(function() applySearch(SearchInput.Text) end)
    end
end

-- ═══════════════════════════════════════════════════════════════
-- CONFIG  — реальный Save/Load через writefile/readfile
-- ═══════════════════════════════════════════════════════════════
local configUserData = {}
local controlRegistry = {}
local controlKeyCounts = {}
local pendingControlState = {}

local function encodeControlValue(value)
    if typeof(value) == "Color3" then
        return { __haxType = "Color3", r = value.R, g = value.G, b = value.B }
    end
    return value
end

local function decodeControlValue(value)
    if type(value) == "table" and value.__haxType == "Color3"
        and type(value.r) == "number" and type(value.g) == "number" and type(value.b) == "number" then
        return Color3.new(math.clamp(value.r, 0, 1), math.clamp(value.g, 0, 1), math.clamp(value.b, 0, 1))
    end
    return value
end

local function collectControlState()
    local state = {}
    for key, entry in pairs(controlRegistry) do
        if entry.object and type(entry.object.Get) == "function" then
            local ok, value = pcall(entry.object.Get)
            if ok then state[key] = encodeControlValue(value) end
        end
    end
    return state
end

local function collectState()
    -- В конфиг входят все зарегистрированные контролы и пользовательские данные.
    local data = {
        version = VERSION,
        schema = 2,
        theme = CurrentTheme,
        rgbSpeed = RGBSpeed,
        rgbState = RGBState,
        controls = collectControlState(),
        userData = configUserData,
    }
    return game:GetService("HttpService"):JSONEncode(data)
end

local function restoreState(json)
    local ok, data = pcall(function() return game:GetService("HttpService"):JSONDecode(json) end)
    if not ok or type(data) ~= "table" then return false end
    if data.schema ~= nil and data.schema ~= 2 then
        warn("[haXLite] Unsupported config schema: " .. tostring(data.schema))
        return false
    end
    if type(data.theme) == "string" and Themes[data.theme] then applyTheme(data.theme) end
    if type(data.rgbSpeed) == "number" and data.rgbSpeed == data.rgbSpeed then
        RGBSpeed = math.clamp(data.rgbSpeed, 0.05, 1)
    end
    if type(data.rgbState) == "table" then
        for k, v in pairs(data.rgbState) do
            if RGBState[k] ~= nil and type(v) == "boolean" then RGBState[k] = v end
        end
    end
    if type(data.controls) == "table" then
        for key, value in pairs(data.controls) do
            local entry = controlRegistry[key]
            if entry and entry.object and type(entry.object.Set) == "function" then
                pcall(entry.object.Set, decodeControlValue(value), true)
            else
                pendingControlState[key] = value
            end
        end
    end
    if type(data.userData) == "table" then
        configUserData = data.userData
    else
        configUserData = {}
    end
    return true
end

local function cloneJsonValue(value)
    local http = game:GetService("HttpService")
    local okEncode, encoded = pcall(function() return http:JSONEncode(value) end)
    if not okEncode then return nil, false end
    local okDecode, decoded = pcall(function() return http:JSONDecode(encoded) end)
    if not okDecode then return nil, false end
    return decoded, true
end

local function setConfigData(key, value)
    if type(key) ~= "string" or key == "" then return false end
    local copy, ok = cloneJsonValue(value)
    if not ok then return false end
    configUserData[key] = copy
    return true
end

local function getConfigData(key)
    if key == nil then
        local copy, ok = cloneJsonValue(configUserData)
        return ok and copy or {}
    end
    local copy, ok = cloneJsonValue(configUserData[key])
    return ok and copy or nil
end

local function cfgPath(slot)
    local name = tostring(slot or "1")
    name = string.gsub(name, "[^%w_%-]", "_")
    if name == "" then name = "1" end
    return "haXLite_" .. string.sub(name, 1, 32) .. ".json"
end

local function saveConfig(slot)
    local path = cfgPath(slot)
    if type(writefile) ~= "function" then
        Notify("Config", "Executor не поддерживает writefile", 2, C(255,80,80))
        return false
    end
    local payload = collectState()
    local ok, err = pcall(function() writefile(path, payload) end)
    if ok and type(readfile) == "function" then
        local verifyOk, written = pcall(function() return readfile(path) end)
        if not verifyOk or written ~= payload then
            ok = false
            err = "не удалось проверить записанный файл"
        end
    end
    if ok then
        Notify("Config", "Слот " .. tostring(slot) .. " — сохранено ✓", 2, Theme.Accent)
        return true
    end
    Notify("Config", "Ошибка сохранения: " .. tostring(err), 3, C(255,80,80))
    return false
end

local function loadConfig(slot)
    local path = cfgPath(slot)
    if type(readfile) ~= "function" then
        Notify("Config", "Executor не поддерживает readfile", 2, C(255,80,80))
        return false
    end
    local ok, json = pcall(function() return readfile(path) end)
    if not ok or type(json) ~= "string" or json == "" then
        Notify("Config", "Слот " .. slot .. " — файл не найден или недоступен", 2, Theme.Muted)
        return false
    end
    if restoreState(json) then
        Notify("Config", "Слот " .. slot .. " — загружено ✓", 2, Theme.Accent)
        return true
    end
    Notify("Config", "Файл повреждён или имеет неверный формат", 2, C(255,80,80))
    return false
end

-- ═══════════════════════════════════════════════════════════════
-- V5 CONTROL REGISTRY + STABLE CONFIG KEYS
-- ═══════════════════════════════════════════════════════════════
local function unregisterControl(key, object)
    local entry = controlRegistry[key]
    if not entry or (object and entry.object ~= object) then return false end
    local target = entry.object
    if target then
        -- Remove every observer this control registered on source controls.
        for _, dependency in ipairs(target._haxDependencies or {}) do
            local source = dependency.source
            if source and source._haxWatchers then
                source._haxWatchers[dependency.update] = nil
            end
        end
        target._haxDependencies = {}

        -- A destroyed source must stop retaining callbacks from its dependents.
        target._haxWatchers = {}
        target._haxNotify = nil
        target._haxUnregister = nil
    end
    controlRegistry[key] = nil
    return true
end

local function registerControl(sec, methodName, options, object, watchers)
    if type(object) ~= "table" or type(object.Get) ~= "function" or type(object.Set) ~= "function" then
        return object
    end
    local tabName = (sec.tab and sec.tab.name) or "Tab"
    local sectionName = sec.title or "Section"
    local controlName = (type(options) == "table" and options.Name) or methodName
    local base = table.concat({ tabName, sectionName, tostring(controlName) }, "::")
    local explicitFlag = type(options) == "table" and (options.Flag or options.ID) or nil
    local key
    if type(explicitFlag) == "string" and explicitFlag ~= "" then
        key = "flag::" .. explicitFlag
        if controlRegistry[key] then
            warn("[haXLite] Duplicate control Flag '" .. explicitFlag .. "'; using generated key")
            key = nil
        end
    end
    if not key then
        controlKeyCounts[base] = (controlKeyCounts[base] or 0) + 1
        key = base .. "::" .. tostring(controlKeyCounts[base])
    end
    controlRegistry[key] = { key = key, object = object, tab = tabName, section = sectionName,
        name = tostring(controlName), kind = methodName, flag = explicitFlag }
    object.ConfigKey = key
    object._haxWatchers = watchers or object._haxWatchers or {}
    object._haxDependencies = {}

    local function notifyWatchers(value)
        for watcher in pairs(object._haxWatchers) do
            local ok, err = pcall(watcher, value)
            if not ok then warn("[haXLite] DependsOn observer: " .. tostring(err)) end
        end
    end
    object._haxNotify = notifyWatchers

    local originalSet = object.Set
    object.Set = function(value, silent, ...)
        local ok, result = pcall(originalSet, value, silent, ...)
        if not ok then
            warn("[haXLite] " .. tostring(methodName) .. ".Set: " .. tostring(result))
            return false
        end
        local getOk, current = pcall(object.Get)
        if getOk then notifyWatchers(current) end
        if result == false then return false end
        return true
    end

    local originalDestroy = object.Destroy
    object._haxUnregister = function() return unregisterControl(key, object) end
    object.Destroy = function(...)
        if object._haxDestroyed then return end
        object._haxDestroyed = true
        if type(originalDestroy) == "function" then
            pcall(originalDestroy, ...)
        elseif object.Row and object.Row.Parent then
            pcall(function() object.Row:Destroy() end)
        end
        unregisterControl(key, object)
    end

    function object:UnbindDependencies()
        for _, dependency in ipairs(self._haxDependencies or {}) do
            local source = dependency.source
            if source and source._haxWatchers then
                source._haxWatchers[dependency.update] = nil
            end
        end
        self._haxDependencies = {}
        return self
    end

    function object:DependsOn(source, predicate)
        if type(source) ~= "table" or type(source.Get) ~= "function" or not self.Row then
            return self
        end
        predicate = predicate or function(value) return value == true end
        local function update(value)
            if self._haxDestroyed then return end
            local ok, visible = pcall(predicate, value)
            if ok and self.Row and self.Row.Parent then self.Row.Visible = visible == true end
        end
        source._haxWatchers = source._haxWatchers or {}
        source._haxWatchers[update] = true
        table.insert(self._haxDependencies, { source = source, update = update })
        local ok, value = pcall(source.Get)
        if ok then update(value) end
        return self
    end

    if pendingControlState[key] ~= nil then
        local pending = pendingControlState[key]
        pendingControlState[key] = nil
        pcall(object.Set, decodeControlValue(pending), true)
    end
    return object
end

-- Callback is wrapped BEFORE component construction. In v5.0 it was replaced
-- after construction, after the component had already captured the old value.
for _, methodName in ipairs({ "Toggle", "Slider", "Dropdown", "Segment", "MultiSelect",
    "Input", "Keybind", "Stepper", "ColorPicker", "Colors" }) do
    local original = Sec[methodName]
    if type(original) == "function" then
        Sec[methodName] = function(self, options, ...)
            local opts = {}
            if type(options) == "table" then
                for k, v in pairs(options) do opts[k] = v end
            end
            local object
            local watchers = {}
            local userCallback = opts.Callback
            opts.Callback = function(...)
                if type(userCallback) == "function" then safe(userCallback, ...) end
                if object and type(object.Get) == "function" then
                    local ok, current = pcall(object.Get)
                    if ok then
                        for watcher in pairs(watchers) do
                            local watchOk, watchErr = pcall(watcher, current)
                            if not watchOk then warn("[haXLite] DependsOn observer: " .. tostring(watchErr)) end
                        end
                    end
                end
            end
            object = original(self, opts, ...)
            return registerControl(self, methodName, opts, object, watchers)
        end
    end
end

-- FAVORITES TAB
-- ═══════════════════════════════════════════════════════════════
__stage = "tab_fav"
local tFav = Tab("Favorites", "F")
local FavSec = tFav:Section("Избранное", "Left")
local FavEmpty = FavSec:Label("Пока пусто — нажми ◇ у тумблера чтобы добавить.")
local favCount = 0

FavHub = {
    add = function(o)
        local fo = FavSec:Toggle(o)
        favCount = favCount + 1
        if FavEmpty.Parent then FavEmpty.Visible = false end
        Notify("Избранное", "Добавлено: " .. o.Name, 1.8)
        return fo
    end,
    remove = function(fo)
        for i, it in ipairs(FavSec.items) do
            if it.row == fo.Row then table.remove(FavSec.items, i); break end
        end
        if fo.Row.Parent then fo.Row:Destroy() end
        favCount = math.max(0, favCount - 1)
        if favCount <= 0 and FavEmpty.Parent then FavEmpty.Visible = true end
    end,
}
do
    local info = tFav:Section("Как пользоваться", "Right")
    info:Label("• ◇ у тумблера — добавить / убрать из избранного\n• Удерживай элемент 0.5с — подсказка\n• Состояние синхронизировано с оригиналом")
end

-- ═══════════════════════════════════════════════════════════════
-- CONFIG TAB
-- ═══════════════════════════════════════════════════════════════
__stage = "tab_config"
local tCfg = Tab("Config", "C")
do
    -- Themes grid
    local a = tCfg:Section("Themes", "Left")
    local rows = math.ceil(#ThemeOrder / 2)
    a:Custom(rows*40 + (rows-1)*8, function(f)
        local g = Instance.new("UIGridLayout")
        g.CellSize = UDim2.new(0.5,-4,0,40); g.CellPadding = UDim2.fromOffset(8,8)
        g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = f
        local cards = {}
        for i, name in ipairs(ThemeOrder) do
            local th = Themes[name]
            local c = new("TextButton", { LayoutOrder = i, BackgroundColor3 = th.Elem }, f)
            corner(c, 9)
            local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Color = th.Accent; st.Transparency = 0.8; st.Parent = c
            local d1 = new("Frame", { Position = UDim2.fromOffset(8,8), Size = UDim2.fromOffset(10,24), BackgroundColor3 = th.Accent }, c); corner(d1, 4)
            local d2 = new("Frame", { Position = UDim2.fromOffset(21,8), Size = UDim2.fromOffset(10,24), BackgroundColor3 = th.Accent2 }, c); corner(d2, 4)
            text(c, name, 11, th.Text, F.Bold, { Position = UDim2.fromOffset(38,4), Size = UDim2.new(1,-40,0,18) })
            text(c, ThemeDesc[name], 8.5, th.Muted, F.Reg, { Position = UDim2.fromOffset(38,21), Size = UDim2.new(1,-40,0,14) })
            cards[name] = st
            reg(c.Activated:Connect(function()
                applyTheme(name)
                Notify("Тема", name .. " · " .. ThemeDesc[name], 2)
            end))
        end
        local function mark()
            for n, s2 in pairs(cards) do
                if s2.Parent then tw(s2, { Transparency = (n==CurrentTheme) and 0 or 0.8 }, 0.25) end
            end
        end
        mark(); table.insert(refreshers, mark)
    end, "themes")  -- searchKey для Custom

    -- Interface
    local b = tCfg:Section("Interface", "Left")
    b:Slider({ Name = "UI Scale", Min = 70, Max = 130, Step = 5, Default = 100, Suffix = "%",
        Callback = function(vv) userScale = vv/100; layout() end })
    b:Slider({ Name = "Opacity", Min = 40, Max = 100, Step = 5, Default = 100, Suffix = "%",
        Callback = function(vv) GlassGroup.GroupTransparency = 1 - vv/100 end })
    b:Toggle({ Name = "Animated Border", Icon = "AB", Desc = "Вращающаяся рамка окна", Default = true,
        Callback = function(vv) MainStroke.Enabled = vv end })
    b:Input({ Name = "Config Name", Icon = "CN", Placeholder = "Введи имя...", Default = "Default" })

    -- RGB Settings
    local rgb = tCfg:Section("RGB Settings", "Right")
    local rgbStrokeToggle = rgb:Toggle({ Name = "RGB Window Stroke", Icon = "R1", Desc = "Радужная рамка окна", Default = false,
        Callback = function(vv)
            RGBState.stroke = vv
            if not vv then
                StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
            end
        end })
    local rgbSidebarToggle = rgb:Toggle({ Name = "RGB Sidebar Tab", Icon = "R2", Desc = "Радужный активный таб", Default = false,
        Callback = function(vv)
            RGBState.sidebar = vv
            if not vv then
                for _, tabObj in ipairs(tabs) do
                    local grad = tabObj.accentGradRef
                    if grad then
                        pcall(function()
                            grad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
                        end)
                    end
                end
            end
        end })
    local rgbDotToggle = rgb:Toggle({ Name = "RGB Section Border", Icon = "R3", Desc = "Радужные бордеры секций", Default = false,
        Callback = function(vv)
            RGBState.dot = vv
            if not vv then
                for _, dot in ipairs(allSectionDots) do
                    if dot.Parent then dot.BackgroundColor3 = Theme.Accent end
                end
            end
        end })
    rgb:Slider({ Name = "RGB Speed", Min = 5, Max = 100, Step = 5, Default = 30, Suffix = "%",
        Callback = function(vv) RGBSpeed = vv / 100 end })

    -- Config Slots
    local cfg = tCfg:Section("Config Slots", "Right")
    local slotNames = { "Slot 1","Slot 2","Slot 3" }
    local slot = cfg:Segment({ Name = "Слот", Options = slotNames, Default = "Slot 1" })
    cfg:Button({ Name = "Save", Callback = function()
        local idx = 1
        local sv = slot.Get()
        for i, n in ipairs(slotNames) do if n == sv then idx = i break end end
        saveConfig(idx)
    end })
    cfg:Button({ Name = "Load", Callback = function()
        local idx = 1
        local sv = slot.Get()
        for i, n in ipairs(slotNames) do if n == sv then idx = i break end end
        loadConfig(idx)
    end })

    -- About
    local ab = tCfg:Section("About", "Right")
    ab:Info("Версия",    "v" .. VERSION)
    ab:Info("Платформа", "Delta · Android")
    ab:Info("Движок",    "haXLite GUI v6.0")
    ab:Button({ Name = "Unload UI", Color = C(255,80,96), Callback = function()
        Notify("haXLite", "Закрытие...", 1)
        task.delay(0.8, function()
            Cleanup()
            if Root and Root.Parent then Root:Destroy() end
        end)
    end })
end

-- ═══════════════════════════════════════════════════════════════
-- ORB + MINIMIZE + HOTKEY
-- ═══════════════════════════════════════════════════════════════
__stage = "orb"
local Orb = new("Frame", {
    Visible = false, Position = UDim2.fromOffset(24,90),
    Size = UDim2.fromOffset(46,46), BackgroundColor3 = Color3.new(1,1,1),
}, Root)
corner(Orb, UDim.new(0.5,0)); accentGrad(Orb, 45)
local OrbStroke = Instance.new("UIStroke")
OrbStroke.Thickness = 2; OrbStroke.Color = Color3.new(1,1,1); OrbStroke.Transparency = 0.6
OrbStroke.Parent = Orb
text(Orb, "hX", 15, Color3.new(1,1,1), F.Bold, {
    Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center,
})

local isOpen = true
local function setOpen(vv)
    if destroyed then return end
    isOpen = vv
    if vv then
        Orb.Visible = false
        Main.Visible = true
        Body.Position = UDim2.fromOffset(0,18)
        tw(Body, { Position = UDim2.fromOffset(0,0) }, 0.4, Enum.EasingStyle.Back)
    else
        Main.Visible = false
        Orb.Visible = true
        Orb.Size = UDim2.fromOffset(10,10)
        tw(Orb, { Size = UDim2.fromOffset(46,46) }, 0.35, Enum.EasingStyle.Back)
    end
end

draggable(Orb, Orb, function() setOpen(true) end)
reg(MinBtn.Activated:Connect(function() setOpen(false) end))
reg(CloseBtn.Activated:Connect(function()
    if type(SharedEnv) == "table" then
        pcall(function()
            if rawget(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP") == cleanupToken then
                rawset(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP", nil)
            end
        end)
    end
    Cleanup()
    if Root and Root.Parent then Root:Destroy() end
end))
draggable(DragHandle, Main)

reg(UIS.InputBegan:Connect(function(i, gp)
    if not gp
        and i.KeyCode == Enum.KeyCode.RightShift
        and not UIS:GetFocusedTextBox() then
        setOpen(not isOpen)
    end
end))

-- ═══════════════════════════════════════════════════════════════
-- RENDERSTEPPED  — RGB + FPS/Ping/Time
-- ═══════════════════════════════════════════════════════════════
local acc, frames, fpsEma = 0, 0, 60
local pingCache   = nil   -- nil = недоступен
local conn
conn = RunService.RenderStepped:Connect(function(dt)
    if destroyed or not Root.Parent then
        conn:Disconnect(); return
    end
    local t = os.clock()

    -- Вращение рамки
    StrokeGrad.Rotation = (t * 45) % 360

    -- RGB Window Stroke
    if RGBState.stroke then
        local col = hsvColor(t)
        StrokeGrad.Color = ColorSequence.new(col, col)
    end

    -- RGB Sidebar — только ActiveTab
    if RGBState.sidebar and ActiveTab then
        local x = ActiveTab
        if x.accentGradRef and x.accentGradRef.Parent then
            x.accentGradRef.Color = ColorSequence.new(hsvColor(t + 0.33), hsvColor(t + 0.5))
        end
    end

    -- RGB Section Border — throttle 30Hz
    rgbDotClock = rgbDotClock + dt
    if RGBState.dot and rgbDotClock >= 1/30 then
        rgbDotClock = 0
        local col = hsvColor(t + 0.66)
        for i = #allSectionDots, 1, -1 do
            local dot = allSectionDots[i]
            if dot.Parent then
                dot.BackgroundColor3 = col
            else
                table.remove(allSectionDots, i)
            end
        end
    end

    -- FPS (EMA) + Ping + Время — обновление раз в 0.5с
    acc = acc + dt; frames = frames + 1
    if acc >= 0.5 then
        local rawFps = frames / acc
        fpsEma = fpsEma * 0.6 + rawFps * 0.4
        local fps = math.floor(fpsEma + 0.5)

        pcall(function()
            local peer = LP:FindFirstChild("NetworkPeer")
            if peer and peer.GetPing then
                pingCache = math.floor(peer:GetPing())
            else
                pingCache = nil
            end
        end)

        local pingStr = pingCache and (tostring(pingCache) .. "ms") or "—ms"
        local timeStr = os.date("%H:%M")
        local statLine = string.format("FPS %d  ·  %s  ·  %s", fps, pingStr, timeStr)
        if FpsLbl.Parent    then FpsLbl.Text    = statLine end
        if ProfStatus.Parent then ProfStatus.Text = statLine end
        acc, frames = 0, 0
    end
end)
-- регистрируем соединение вручную (conn уже назначен выше)
table.insert(connections, conn)

-- ═══════════════════════════════════════════════════════════════
-- SPLASH
-- ═══════════════════════════════════════════════════════════════
__stage = "splash"
local Splash = new("CanvasGroup", {
    AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5),
    Size = UDim2.fromOffset(300,160), GroupTransparency = 1, ZIndex = 100,
}, Root)
bind(Splash, "BackgroundColor3", "Bg"); corner(Splash, 16)
local spSt = stroke(Splash, nil, 1.5, 0.1)
local spSg = Instance.new("UIGradient")
spSg.Color = ColorSequence.new(Theme.Accent, Theme.Accent2); spSg.Parent = spSt
regGradient(spSg)
local spLogo = new("Frame", {
    AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,18),
    Size = UDim2.fromOffset(44,44), BackgroundColor3 = Color3.new(1,1,1),
}, Splash)
corner(spLogo, 13); accentGrad(spLogo, 45)
text(spLogo, "hX", 18, Color3.new(1,1,1), F.Bold, { Size = UDim2.fromScale(1,1), TextXAlignment = Enum.TextXAlignment.Center })
local splashPulseTween = TweenService:Create(spLogo, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(50,50) })
activeTweens[splashPulseTween] = true
splashPulseTween:Play()
text(Splash, "haXLite", 16, "Text", F.Bold, { Position = UDim2.fromOffset(0,74), Size = UDim2.new(1,0,0,20), TextXAlignment = Enum.TextXAlignment.Center })
local spStatus = text(Splash, "Инициализация...", 10, "Muted", F.Med, { Position = UDim2.fromOffset(0,98), Size = UDim2.new(1,0,0,14), TextXAlignment = Enum.TextXAlignment.Center })
local spBar = new("Frame", { AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,126), Size = UDim2.fromOffset(220,5) }, Splash)
bind(spBar, "BackgroundColor3", "Line"); corner(spBar, 3)
local spFill = new("Frame", { Size = UDim2.fromScale(0,1), BackgroundColor3 = Color3.new(1,1,1) }, spBar)
corner(spFill, 3); accentGrad(spFill, 0)

task.spawn(function()
    tw(Splash, { GroupTransparency = 0 }, 0.35)
    local steps = { "Инициализация движка...", "Загрузка тем...", "Компоновка вкладок...", "Liquid Glass 2026 ✓", "Готово" }
    for i, st in ipairs(steps) do
        if not destroyed then spStatus.Text = st end
        tw(spFill, { Size = UDim2.fromScale(i/#steps,1) }, 0.3)
        task.wait(0.35)
    end
    if destroyed then return end
    tw(Splash, { GroupTransparency = 1 }, 0.3)
    task.wait(0.32)
    if Splash.Parent then Splash:Destroy() end
    setOpen(true)
    animateTab(ActiveTab)
    Notify("haXLite v" .. VERSION, "Движок загружен · Liquid Glass 2026", 3)
end)

-- ═══════════════════════════════════════════════════════════════
-- START
-- ═══════════════════════════════════════════════════════════════
__stage = "start"
selectTab(tFav, true)
for _, t in ipairs(tabs) do
    if t.lbl.Parent then
        t.lbl.TextColor3 = (t == ActiveTab) and Color3.new(1,1,1) or Theme.Muted
    end
end
Main.Visible = false

-- Центрируем окно при старте
do
    local vp = Camera.ViewportSize
    local sw = DW * Scale.Scale
    local sh = DH * Scale.Scale
    Main.Position = UDim2.fromOffset(
        math.floor((vp.X - sw) / 2),
        math.floor((vp.Y - sh) / 2)
    )
end

__stage = "done"

-- ═══════════════════════════════════════════════════════════════
-- PUBLIC API
-- ═══════════════════════════════════════════════════════════════
__lib = {
    -- Создание вкладки
    Tab      = Tab,
    -- Уведомление: Notify(title, msg, duration?, color?)
    Notify   = Notify,
    -- Смена темы: SetTheme("Ocean")
    SetTheme = applyTheme,
    -- Полное уничтожение GUI
    Destroy  = function()
        toastValid = false
        toastQueue = {}
        if searchDebounce then pcall(task.cancel, searchDebounce); searchDebounce = nil end
        Cleanup()
        if type(SharedEnv) == "table" then
            pcall(function()
                if rawget(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP") == cleanupToken then
                    rawset(SharedEnv, "__HAXLITE_ACTIVE_CLEANUP", nil)
                end
            end)
        end
        if Root and Root.Parent then Root:Destroy() end
    end,
    -- Вспомогательные функции для внешних скриптов
    _hax = {
        new = new, text = text, corner = corner, stroke = stroke,
        pad = pad, vlist = vlist, tw = tw, bind = bind,
        accentGrad = accentGrad, ripple = ripple, badge = badge, hit = hit,
        reg = reg,
    },
    _C     = C,
    _Theme = Theme,
    _F     = F,
    -- Сохранение / загрузка конфига вручную
    SaveConfig = saveConfig,
    LoadConfig = loadConfig,
    -- Дополнительные значения для конфигурации внешнего скрипта.
    SetConfigData = setConfigData,
    GetConfigData = getConfigData,
    -- V5: состояние всех контролов, пригодное для собственного Config UI.
    GetControls = function()
        local out = {}
        for key, entry in pairs(controlRegistry) do
            if entry.object and type(entry.object.Get) == "function" then
                local ok, value = pcall(entry.object.Get)
                if ok then
                    out[#out + 1] = { key = key, tab = entry.tab, section = entry.section,
                        name = entry.name, kind = entry.kind, flag = entry.flag, value = encodeControlValue(value) }
                end
            end
        end
        table.sort(out, function(a, b) return a.key < b.key end)
        return out
    end,
    SetControl = function(key, value, silent)
        local entry = controlRegistry[key]
        if not entry or not entry.object or type(entry.object.Set) ~= "function" then return false end
        local ok, result = pcall(entry.object.Set, decodeControlValue(value), silent == true)
        return ok and result ~= false
    end,
    UnregisterControl = function(key)
        return unregisterControl(key)
    end,
}

end, function(e) return debug.traceback(tostring(e), 2) end)

-- ═══════════════════════════════════════════════════════════════
-- ERROR SCREEN
-- ═══════════════════════════════════════════════════════════════
if not __ok then
    local msg = "haXLite ERROR [" .. tostring(__stage) .. "]\n" .. tostring(__err)
    warn(msg)
    pcall(function()
        local host
        local okH, h = pcall(function() return gethui and gethui() end)
        if okH and h then host = h else host = game:GetService("CoreGui") end
        local old = host:FindFirstChild("haXLite_error"); if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "haXLite_error"; g.ResetOnSpawn = false; g.IgnoreGuiInset = true; g.DisplayOrder = 1000
        local l = Instance.new("TextLabel")
        l.AnchorPoint = Vector2.new(0.5,0.5); l.Position = UDim2.fromScale(0.5,0.5); l.Size = UDim2.fromScale(0.8,0.6)
        l.BackgroundColor3 = Color3.fromRGB(40,8,12); l.BorderSizePixel = 0
        l.TextColor3 = Color3.fromRGB(255,200,205); l.TextSize = 13; l.Font = Enum.Font.Code
        l.TextWrapped = true; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = string.sub(msg, 1, 900); l.Parent = g
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,12); c.Parent = l
        local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0,12); p.PaddingTop = UDim.new(0,12); p.PaddingRight = UDim.new(0,12); p.Parent = l
        g.Parent = host
    end)
end

return __lib
