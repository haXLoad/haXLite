--[[
╔══════════════════════════════════════════════════════════════════════╗
║  haXLite v5.0  —  GUI ENGINE                                         ║
║  Platform : Project Delta · Android · Landscape                      ║
║  Style    : Liquid Glass · 2026 · RGB · Micro-animations             ║
║                                                                      ║
║  Загрузка (как Rayfield):                                            ║
║    local __lib = loadstring(game:HttpGet("URL/haXLite_v5_GUI.lua"))()║
║                                                                      ║
║  __lib API:                                                          ║
║    __lib.Tab(name, icon)       → tabObj                              ║
║    __lib.Notify(title,msg,dur,col,priority)                          ║
║    __lib.SetTheme(name)                                              ║
║    __lib.Destroy()                                                   ║
║    __lib._hax                  → shared state table                  ║
║    __lib._C(r,g,b)             → Color3.fromRGB                      ║
║    __lib._Theme                → активная тема                       ║
║    __lib._F                    → шрифты                              ║
║    __lib._Bind(obj,prop,key)   → theme binding                       ║
║    __lib._Tw(obj,props,t,s,d)  → tween helper                        ║
╚══════════════════════════════════════════════════════════════════════╝
]]

local __lib
local __stage = "init"
local __ok, __err = xpcall(function()

-- ═══════════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════════
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService   = game:GetService("GuiService")
local CoreGui      = game:GetService("CoreGui")
local HttpService  = game:GetService("HttpService")
local LP           = Players.LocalPlayer
local Camera       = workspace.CurrentCamera

local NAME    = "haXLite_v5"
local VERSION = "5.0"

-- ═══════════════════════════════════════════════════════════════════
-- HOST / CLEANUP
-- ═══════════════════════════════════════════════════════════════════
local function getHost()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local ok2 = pcall(function() return CoreGui.Name end)
    if ok2 then return CoreGui end
    return LP:WaitForChild("PlayerGui")
end
local Host = getHost()
for _, p in ipairs({ Host, CoreGui, LP:FindFirstChild("PlayerGui") }) do
    pcall(function()
        local old = p:FindFirstChild(NAME)
        if old then old:Destroy() end
    end)
end

-- ═══════════════════════════════════════════════════════════════════
-- УТИЛИТЫ
-- ═══════════════════════════════════════════════════════════════════
local function C(r,g,b) return Color3.fromRGB(r,g,b) end

local F = {
    Reg  = Enum.Font.Gotham,
    Med  = Enum.Font.GothamMedium,
    Semi = Enum.Font.GothamSemibold,
    Bold = Enum.Font.GothamBold,
}

local function tw(o, props, t, style, dir)
    if not o or not o.Parent then return end
    local ok, tween = pcall(function()
        return TweenService:Create(o,
            TweenInfo.new(t or 0.2,
                style or Enum.EasingStyle.Quint,
                dir   or Enum.EasingDirection.Out), props)
    end)
    if ok and tween then tween:Play() end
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
    c.Parent = o; return c
end

local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft   = UDim.new(0, l or 0)
    p.PaddingRight  = UDim.new(0, r or 0)
    p.PaddingTop    = UDim.new(0, t or 0)
    p.PaddingBottom = UDim.new(0, b or 0)
    p.Parent = o; return p
end

local function vlist(o, gap)
    local l = Instance.new("UIListLayout")
    l.Padding    = UDim.new(0, gap or 0)
    l.SortOrder  = Enum.SortOrder.LayoutOrder
    l.Parent     = o; return l
end

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch
end

-- ═══════════════════════════════════════════════════════════════════
-- ТЕМЫ  (Liquid Glass palette — 2026)
-- ═══════════════════════════════════════════════════════════════════
local Themes = {
    Cyber   = { Accent=C(0,220,255),   Accent2=C(120,60,255),  Glow=C(0,180,255),
                Bg=C(4,6,14),    Panel=C(8,11,22),  Card=C(11,15,28),
                Elem=C(16,21,38),  Glass=C(14,20,40),
                Line=C(28,38,70),  Text=C(215,230,252), Muted=C(90,110,155) },

    Matrix  = { Accent=C(50,255,80),   Accent2=C(0,200,100),   Glow=C(30,220,60),
                Bg=C(3,7,4),     Panel=C(6,12,7),   Card=C(9,17,10),
                Elem=C(13,25,15),  Glass=C(10,22,12),
                Line=C(26,55,30),  Text=C(185,248,192), Muted=C(74,128,82) },

    Void    = { Accent=C(210,80,255),  Accent2=C(80,50,255),   Glow=C(180,60,255),
                Bg=C(6,4,14),    Panel=C(11,7,22),  Card=C(16,10,32),
                Elem=C(23,15,46),  Glass=C(18,12,38),
                Line=C(48,28,88),  Text=C(234,218,255), Muted=C(122,96,168) },

    Blood   = { Accent=C(255,50,80),   Accent2=C(255,120,30),  Glow=C(255,30,60),
                Bg=C(10,4,6),    Panel=C(18,7,10),  Card=C(25,10,15),
                Elem=C(36,14,21),  Glass=C(28,10,16),
                Line=C(68,28,38),  Text=C(255,224,228), Muted=C(155,98,110) },

    Solar   = { Accent=C(255,180,30),  Accent2=C(255,70,110),  Glow=C(255,160,0),
                Bg=C(10,7,3),    Panel=C(18,12,6),  Card=C(24,17,9),
                Elem=C(35,24,13),  Glass=C(26,18,8),
                Line=C(70,48,28),  Text=C(255,240,210), Muted=C(155,124,90) },

    Frost   = { Accent=C(120,195,255), Accent2=C(185,130,255), Glow=C(100,180,255),
                Bg=C(5,9,16),    Panel=C(9,15,26),  Card=C(13,21,36),
                Elem=C(20,30,50),  Glass=C(14,24,42),
                Line=C(36,54,84),  Text=C(226,238,254), Muted=C(112,135,172) },

    Abyss   = { Accent=C(40,140,255),  Accent2=C(0,220,200),   Glow=C(20,120,255),
                Bg=C(3,8,18),    Panel=C(6,14,28),  Card=C(10,20,38),
                Elem=C(16,28,54),  Glass=C(10,22,42),
                Line=C(30,54,96),  Text=C(218,232,254), Muted=C(96,124,170) },

    Sakura  = { Accent=C(255,100,175), Accent2=C(255,145,80),  Glow=C(255,80,160),
                Bg=C(13,5,10),   Panel=C(21,8,16),  Card=C(29,12,22),
                Elem=C(40,17,32),  Glass=C(32,12,24),
                Line=C(76,34,60),  Text=C(255,224,238), Muted=C(165,105,138) },

    Mint    = { Accent=C(50,255,180),  Accent2=C(50,165,255),  Glow=C(30,235,160),
                Bg=C(3,10,9),    Panel=C(6,17,15),  Card=C(9,24,21),
                Elem=C(14,34,30),  Glass=C(8,26,22),
                Line=C(26,66,58),  Text=C(200,252,236), Muted=C(80,138,122) },

    Gold    = { Accent=C(255,208,60),  Accent2=C(255,138,35),  Glow=C(255,190,0),
                Bg=C(10,8,3),    Panel=C(17,14,6),  Card=C(24,20,9),
                Elem=C(34,28,13),  Glass=C(24,20,8),
                Line=C(68,58,26),  Text=C(255,244,210), Muted=C(152,136,88) },

    Acid    = { Accent=C(185,255,35),  Accent2=C(35,220,115),  Glow=C(160,255,0),
                Bg=C(6,9,2),     Panel=C(11,16,4),  Card=C(16,23,7),
                Elem=C(23,34,11),  Glass=C(14,24,6),
                Line=C(48,70,22),  Text=C(234,254,196), Muted=C(112,138,74) },

    Mono    = { Accent=C(230,230,238), Accent2=C(135,135,158), Glow=C(200,200,220),
                Bg=C(6,6,8),     Panel=C(11,11,14), Card=C(16,16,20),
                Elem=C(23,23,29),  Glass=C(14,14,18),
                Line=C(46,46,56),  Text=C(230,230,238), Muted=C(115,115,132) },
}

local ThemeOrder = {
    "Cyber","Matrix","Void","Blood","Solar","Frost",
    "Abyss","Sakura","Mint","Gold","Acid","Mono"
}
local ThemeDesc = {
    Cyber="Neon · Cyber", Matrix="Digital · Green", Void="Cosmic · Purple",
    Blood="Dark · Crimson", Solar="Warm · Energy", Frost="Ice · Crystal",
    Abyss="Deep · Ocean", Sakura="Soft · Pink", Mint="Fresh · Teal",
    Gold="Luxury · Gold", Acid="Toxic · Green", Mono="Minimal · Grey"
}

local Theme = {}
for k,v in pairs(Themes.Cyber) do Theme[k] = v end
local CurrentTheme = "Cyber"

-- binding system
local bindings, gradients, refreshers = {}, {}, {}

local function bind(o, prop, key)
    o[prop] = Theme[key]
    table.insert(bindings, { o=o, p=prop, k=key })
    return o
end

local function accentGrad(o, rot)
    local g = Instance.new("UIGradient")
    g.Color    = ColorSequence.new(Theme.Accent, Theme.Accent2)
    g.Rotation = rot or 0
    g.Parent   = o
    table.insert(gradients, g)
    return g
end

-- glass layer: полупрозрачный фрейм с тонкой границей — имитация liquid glass
local function glassLayer(parent, transparency, col)
    local f = new("Frame", {
        Size = UDim2.fromScale(1,1),
        BackgroundColor3 = col or Theme.Glass,
        BackgroundTransparency = transparency or 0.55,
        ZIndex = 0,
    }, parent)
    if not col then bind(f, "BackgroundColor3", "Glass") end
    corner(f, 12)
    return f
end

-- ═══════════════════════════════════════════════════════════════════
-- SHARED STATE
-- ═══════════════════════════════════════════════════════════════════
local _hax = {}

-- ═══════════════════════════════════════════════════════════════════
-- ROOT
-- ═══════════════════════════════════════════════════════════════════
__stage = "root"

local DW, DH     = 820, 360
local HDR, SIDE, FOOT = 46, 158, 26

local Root = new("ScreenGui", {
    Name = NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
}, Host)

-- фоновый glow-ореол (имитация depth)
local GlowBg = new("Frame", {
    Name = "GlowBg",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position    = UDim2.fromScale(0.5,0.5),
    Size        = UDim2.fromOffset(DW+60, DH+60),
    BackgroundTransparency = 1,
    ZIndex = 0,
}, Root)
do
    local gg = Instance.new("UIGradient")
    gg.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Accent),
        ColorSequenceKeypoint.new(0.5, Theme.Accent2),
        ColorSequenceKeypoint.new(1, Theme.Accent),
    })
    gg.Rotation = 45
    gg.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.88),
        NumberSequenceKeypoint.new(0.5, 0.78),
        NumberSequenceKeypoint.new(1, 0.88),
    })
    gg.Parent = GlowBg
    table.insert(gradients, gg)
    corner(GlowBg, 24)
end

local Main = new("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position    = UDim2.fromScale(0.5,0.5),
    Size        = UDim2.fromOffset(DW, DH),
    ZIndex      = 1,
}, Root)
bind(Main, "BackgroundColor3", "Bg")
corner(Main, 16)

-- внешняя RGB рамка
local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 1.6
MainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
MainStroke.Parent = Main
local StrokeGrad = Instance.new("UIGradient")
StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
StrokeGrad.Parent = MainStroke
table.insert(gradients, StrokeGrad)

-- внутренний glass-слой на Main
do
    local g = new("Frame", {
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 0.96,
        BackgroundColor3 = Color3.new(1,1,1),
        ZIndex = 0,
    }, Main)
    corner(g, 16)
    local ug = Instance.new("UIGradient")
    ug.Rotation = 110
    ug.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.4, 0.4),
        NumberSequenceKeypoint.new(1, 0.9),
    })
    ug.Parent = g
end

local Body = new("Frame", {
    Name = "Body", BackgroundTransparency = 1,
    Size = UDim2.fromOffset(DW, DH),
}, Main)
local Scale = Instance.new("UIScale"); Scale.Parent = Body

local userScale = 1
local function layout()
    local vp  = Camera.ViewportSize
    local base = math.min(vp.X * 0.74 / DW, vp.Y * 0.80 / DH, 1.4)
    local fit  = math.min(vp.X * 0.97 / DW, vp.Y * 0.96 / DH)
    local s    = math.max(0.5, math.min(base * userScale, fit))
    Scale.Scale = s
    Main.Size   = UDim2.fromOffset(DW * s, DH * s)
    GlowBg.Size = UDim2.fromOffset((DW+60)*s, (DH+60)*s)
end
layout()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

-- ═══════════════════════════════════════════════════════════════════
-- HEADER
-- ═══════════════════════════════════════════════════════════════════
__stage = "header"
local Header = new("Frame", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1,0,0,HDR),
}, Body)

-- нижняя линия хедера — gradient
local HdrLine = new("Frame", {
    Position = UDim2.new(0,0,1,-1),
    Size     = UDim2.new(1,0,0,1),
}, Header)
do
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Accent),
        ColorSequenceKeypoint.new(0.5, Theme.Accent2),
        ColorSequenceKeypoint.new(1, Theme.Accent),
    })
    g.Parent = HdrLine
    table.insert(gradients, g)
    HdrLine.BackgroundColor3 = Color3.new(1,1,1)
end

-- логотип с glow
local Logo = new("Frame", {
    Position = UDim2.fromOffset(14, 9),
    Size     = UDim2.fromOffset(28, 28),
    BackgroundColor3 = Color3.new(1,1,1),
}, Header)
corner(Logo, 9); accentGrad(Logo, 135)
local LogoLbl = new("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1,1),
    Text = "hX", TextSize = 13,
    Font = F.Bold, TextColor3 = Color3.new(1,1,1),
    TextXAlignment = Enum.TextXAlignment.Center,
}, Logo)

-- glow под логотипом
local LogoGlow = new("Frame", {
    AnchorPoint = Vector2.new(0.5,0.5),
    Position    = UDim2.fromOffset(28, 23),
    Size        = UDim2.fromOffset(44,44),
    BackgroundTransparency = 1,
    ZIndex = 0,
}, Header)
do
    local gg = Instance.new("UIGradient")
    gg.Color = ColorSequence.new(Theme.Glow, Theme.Glow)
    gg.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 1),
    })
    gg.Parent = LogoGlow
    table.insert(gradients, gg)
    corner(LogoGlow, UDim.new(0.5,0))
    LogoGlow.BackgroundColor3 = Theme.Glow
    LogoGlow.BackgroundTransparency = 0.7
    bind(LogoGlow, "BackgroundColor3", "Glow")
end

-- title / subtitle
local function hdrText(txt, size, key, font, px, py, w, h)
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(px, py),
        Size     = UDim2.fromOffset(w, h),
        Text     = txt, TextSize = size,
        Font     = font or F.Med,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Header)
    if typeof(key) == "Color3" then l.TextColor3 = key
    else bind(l, "TextColor3", key) end
    return l
end
hdrText("haXLite", 15, "Text", F.Bold, 52, 7, 90, 18)
hdrText("Project Delta  ·  v"..VERSION, 9, "Muted", F.Med, 52, 25, 170, 13)

-- chip версии
local Chip = new("Frame", {
    Position = UDim2.fromOffset(128, 10),
    Size     = UDim2.fromOffset(36, 16),
    BackgroundTransparency = 0.78,
}, Header)
bind(Chip, "BackgroundColor3", "Accent"); corner(Chip, 8)
local ChipL = new("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1,1),
    Text = "v"..VERSION, TextSize = 9,
    Font = F.Bold, TextXAlignment = Enum.TextXAlignment.Center,
}, Chip)
bind(ChipL, "TextColor3", "Accent")

-- поиск
local SearchBox = new("Frame", {
    AnchorPoint = Vector2.new(1,0.5),
    Position    = UDim2.new(1,-84,0.5,0),
    Size        = UDim2.fromOffset(188,28),
}, Header)
bind(SearchBox, "BackgroundColor3", "Elem"); corner(SearchBox, 9)
local SearchStroke = Instance.new("UIStroke")
SearchStroke.Thickness = 1; SearchStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
SearchStroke.Parent = SearchBox
bind(SearchStroke, "Color", "Line")

local SearchIco = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(9,0), Size = UDim2.fromOffset(14,28),
    Text = "⌕", TextSize = 14, Font = F.Bold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, SearchBox)
bind(SearchIco, "TextColor3", "Accent")

local SearchInput = new("TextBox", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(27,0), Size = UDim2.new(1,-33,1,0),
    PlaceholderText = "Поиск...", Text = "",
    ClearTextOnFocus = false, Font = F.Med, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SearchBox)
bind(SearchInput, "TextColor3", "Text")
bind(SearchInput, "PlaceholderColor3", "Muted")
SearchInput.Focused:Connect(function()
    SearchStroke.Color = Theme.Accent
    tw(SearchStroke, { Transparency = 0 }, 0.15)
end)
SearchInput.FocusLost:Connect(function()
    SearchStroke.Color = Theme.Line
    tw(SearchStroke, { Transparency = 0 }, 0.2)
end)

-- кнопки окна
local function winBtn(sym, xoff, hCol)
    local b = new("TextButton", {
        AnchorPoint = Vector2.new(1,0.5),
        Position    = UDim2.new(1,xoff,0.5,0),
        Size        = UDim2.fromOffset(28,28),
    }, Header)
    bind(b, "BackgroundColor3", "Elem"); corner(b, 9)
    local l = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1,1),
        Text = sym, TextSize = 14, Font = F.Bold,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, b)
    bind(l, "TextColor3", "Muted")
    b.MouseEnter:Connect(function() tw(l, { TextColor3 = hCol }, 0.15) end)
    b.MouseLeave:Connect(function() tw(l, { TextColor3 = Theme.Muted }, 0.15) end)
    b.InputBegan:Connect(function(i)
        if isPress(i) then
            tw(b, { BackgroundTransparency = 0.5 }, 0.08)
            task.delay(0.15, function() tw(b, { BackgroundTransparency = 0 }, 0.15) end)
        end
    end)
    return b
end
local CloseBtn = winBtn("✕", -10, C(255,70,90))
local MinBtn   = winBtn("−", -44, C(255,200,60))

-- ═══════════════════════════════════════════════════════════════════
-- SIDEBAR
-- ═══════════════════════════════════════════════════════════════════
__stage = "sidebar"
local Sidebar = new("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, HDR),
    Size     = UDim2.fromOffset(SIDE, DH - HDR - FOOT),
}, Body)

-- стеклянный фон сайдбара
do
    local sbGlass = new("Frame", {
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 0.7,
        ZIndex = 0,
    }, Sidebar)
    bind(sbGlass, "BackgroundColor3", "Panel")
    local line = new("Frame", {
        AnchorPoint = Vector2.new(1,0),
        Position    = UDim2.fromScale(1,0),
        Size        = UDim2.new(0,1,1,0),
        BackgroundTransparency = 0,
    }, Sidebar)
    bind(line, "BackgroundColor3", "Line")
end

local TabList = new("ScrollingFrame", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1,-1,1,-52),
    ScrollBarThickness = 0,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, Sidebar)
pad(TabList, 8,8,10,12); vlist(TabList, 3)

-- профиль
local Prof = new("Frame", {
    Position = UDim2.new(0,8,1,-46),
    Size     = UDim2.new(1,-17,0,40),
    BackgroundTransparency = 0.5,
}, Sidebar)
bind(Prof, "BackgroundColor3", "Card"); corner(Prof, 11)
local ProfStroke = Instance.new("UIStroke")
ProfStroke.Thickness = 1; ProfStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ProfStroke.Parent = Prof
bind(ProfStroke, "Color", "Line")

local Av = new("ImageLabel", {
    Position = UDim2.fromOffset(6,6),
    Size     = UDim2.fromOffset(28,28),
    BackgroundTransparency = 0,
}, Prof)
bind(Av, "BackgroundColor3", "Elem"); corner(Av, 14)
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LP.UserId,
            Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and img then Av.Image = img end
end)

local ProfName = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(40,5),
    Size     = UDim2.new(1,-46,0,16),
    Text     = LP.DisplayName, TextSize = 11,
    Font     = F.Semi, TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, Prof)
bind(ProfName, "TextColor3", "Text")

local ProfStatus = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(40,21),
    Size     = UDim2.new(1,-46,0,12),
    Text     = "● online", TextSize = 9,
    Font     = F.Med, TextXAlignment = Enum.TextXAlignment.Left,
}, Prof)
bind(ProfStatus, "TextColor3", "Accent")

-- ═══════════════════════════════════════════════════════════════════
-- CONTENT / FOOTER
-- ═══════════════════════════════════════════════════════════════════
local Content = new("Frame", {
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Position = UDim2.fromOffset(SIDE, HDR),
    Size     = UDim2.fromOffset(DW-SIDE, DH-HDR-FOOT),
}, Body)

local Footer = new("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0,0,1,-FOOT),
    Size     = UDim2.new(1,0,0,FOOT),
}, Body)
do
    local ftLine = new("Frame", { Size=UDim2.new(1,0,0,1) }, Footer)
    local fg = Instance.new("UIGradient")
    fg.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Accent),
        ColorSequenceKeypoint.new(1, Theme.Accent2),
    })
    fg.Parent = ftLine; table.insert(gradients, fg)
    ftLine.BackgroundColor3 = Color3.new(1,1,1)
end

local FtrLeft = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(14,0),
    Size     = UDim2.fromOffset(360, FOOT),
    Text     = "haXLite v"..VERSION.."  ·  RightShift — показать/скрыть",
    TextSize = 9, Font = F.Med, TextXAlignment = Enum.TextXAlignment.Left,
}, Footer)
bind(FtrLeft, "TextColor3", "Muted")

local FpsLbl = new("TextLabel", {
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(1,0),
    Position    = UDim2.new(1,-12,0,0),
    Size        = UDim2.fromOffset(200, FOOT),
    Text        = "FPS 60  ·  00:00  ·  Ping —",
    TextSize    = 9, Font = F.Bold,
    TextXAlignment = Enum.TextXAlignment.Right,
}, Footer)
bind(FpsLbl, "TextColor3", "Accent")

-- ═══════════════════════════════════════════════════════════════════
-- DRAG
-- ═══════════════════════════════════════════════════════════════════
local function draggable(handle, target, onTap)
    local dragging, startIn, startPos, moved = false, nil, nil, 0
    handle.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true; startIn = i.Position
            startPos = target.Position; moved = 0
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and moved < 6 then onTap() end
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then
            local d = i.Position - startIn
            moved = math.max(moved, d.Magnitude)
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end
draggable(Header, Main)

-- ═══════════════════════════════════════════════════════════════════
-- RIPPLE + TOOLTIP
-- ═══════════════════════════════════════════════════════════════════
local function ripple(target, pos)
    local ab  = target.AbsolutePosition
    local sc  = math.max(Scale.Scale, 0.1)
    local d   = math.max(target.AbsoluteSize.X, target.AbsoluteSize.Y) / sc * 2.4
    local r = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5),
        Position    = UDim2.fromOffset((pos.X-ab.X)/sc, (pos.Y-ab.Y)/sc),
        Size        = UDim2.fromOffset(0,0),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.65,
        ZIndex = 10,
    }, target)
    corner(r, UDim.new(0.5,0))
    tw(r, { Size=UDim2.fromOffset(d,d), BackgroundTransparency=1 }, 0.5)
    task.delay(0.55, function() r:Destroy() end)
end

-- tooltip
local TipF = new("Frame", {
    Visible = false, AutomaticSize = Enum.AutomaticSize.XY,
    Size = UDim2.fromOffset(0,0), AnchorPoint = Vector2.new(0.5,1),
    ZIndex = 60, BackgroundTransparency = 0.1,
}, Root)
bind(TipF, "BackgroundColor3", "Card"); corner(TipF, 10)
local TipStroke = Instance.new("UIStroke")
TipStroke.Thickness = 1; TipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
TipStroke.Parent = TipF
bind(TipStroke, "Color", "Accent")
pad(TipF, 10,10,6,6)

local TipL = new("TextLabel", {
    BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY,
    Size = UDim2.fromOffset(0,0), Text = "",
    TextSize = 10.5, Font = F.Med, TextWrapped = true,
    ZIndex = 61,
}, TipF)
bind(TipL, "TextColor3", "Text")
do local c = Instance.new("UISizeConstraint"); c.MaxSize=Vector2.new(230,1000); c.Parent=TipL end

local tipToken = 0
local function hideTip() tipToken = tipToken+1; TipF.Visible = false end
local function showTip(txt, pos)
    tipToken = tipToken+1; local id = tipToken
    TipL.Text = txt
    local vp = Camera.ViewportSize
    TipF.Position = UDim2.fromOffset(
        math.clamp(pos.X, 130, vp.X-130),
        math.max(pos.Y-16, 70))
    TipF.BackgroundTransparency = 1; TipL.TextTransparency = 1
    TipF.Visible = true
    tw(TipF, { BackgroundTransparency = 0.1 }, 0.18)
    tw(TipL, { TextTransparency = 0 }, 0.18)
    task.delay(2.8, function() if id==tipToken then TipF.Visible=false end end)
end

local function attachTip(row, tip)
    if not tip or tip=="" then return end
    local hid, startP = 0, nil
    row.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid=hid+1; local id=hid; startP=i.Position
            task.delay(0.5, function()
                if id==hid and row.Parent then
                    row:SetAttribute("tipHold",true); showTip(tip,startP)
                end
            end)
        elseif i.UserInputType == Enum.UserInputType.MouseMovement then
            hid=hid+1; local id=hid
            task.delay(0.6, function()
                if id==hid and row.Parent then
                    showTip(tip, UIS:GetMouseLocation()-GuiService:GetGuiInset())
                end
            end)
        end
    end)
    row.InputChanged:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch and startP
        and (i.Position-startP).Magnitude>10 then hid=hid+1 end
    end)
    row.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then
            hid=hid+1
            task.delay(0.25, function()
                if row.Parent then row:SetAttribute("tipHold",nil) end
            end)
        elseif i.UserInputType==Enum.UserInputType.MouseMovement then
            hid=hid+1; hideTip()
        end
    end)
end

-- bindBar helper
local function bindBar(area, bar, scroller, onRatio)
    local dragging = false
    local function setX(x)
        onRatio(math.clamp((x-bar.AbsolutePosition.X)/math.max(bar.AbsoluteSize.X,1), 0, 1))
    end
    area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging=true; if scroller then scroller.ScrollingEnabled=false end
            setX(i.Position.X)
            i.Changed:Connect(function()
                if i.UserInputState==Enum.UserInputState.End then
                    dragging=false
                    if scroller then scroller.ScrollingEnabled=true end
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i) if dragging and isMove(i) then setX(i.Position.X) end end)
end

-- ═══════════════════════════════════════════════════════════════════
-- NOTIFICATION SYSTEM (очередь + приоритет)
-- ═══════════════════════════════════════════════════════════════════
__stage = "toasts"
local ToastHost = new("Frame", {
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(1,0),
    Position    = UDim2.new(1,-12,0,10),
    Size        = UDim2.fromOffset(260,0),
    AutomaticSize = Enum.AutomaticSize.Y,
}, Root)
local tl = vlist(ToastHost, 6)
tl.HorizontalAlignment = Enum.HorizontalAlignment.Right

local notifyQueue  = {}
local notifyActive = 0
local MAX_NOTIFY   = 4

local function Notify(title, msg, dur, col, priority)
    dur      = dur or 2.8
    col      = col or Theme.Accent
    priority = priority or 0  -- 0=normal, 1=high, 2=critical

    -- critical — вставляем в начало очереди
    local entry = { title=title, msg=msg, dur=dur, col=col, priority=priority }
    if priority >= 2 then
        table.insert(notifyQueue, 1, entry)
    else
        table.insert(notifyQueue, entry)
    end

    if notifyActive >= MAX_NOTIFY then return end

    task.spawn(function()
        notifyActive = notifyActive + 1
        local e = table.remove(notifyQueue, 1)
        if not e then notifyActive=notifyActive-1; return end

        local wrap = new("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(260, 52),
        }, ToastHost)

        local t = new("Frame", {
            Position = UDim2.fromOffset(290,0),
            Size     = UDim2.fromScale(1,1),
            BackgroundTransparency = 0.12,
        }, wrap)
        bind(t, "BackgroundColor3", "Card"); corner(t, 12)

        -- цветная полоска слева
        local bar = new("Frame", {
            Position = UDim2.fromOffset(0,8),
            Size     = UDim2.new(0,3,1,-16),
            BackgroundColor3 = e.col,
        }, t); corner(bar, 2)

        -- приоритет — иконка
        local icon = e.priority >= 2 and "⚠" or (e.priority == 1 and "▲" or "●")
        local ico = new("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14,8), Size = UDim2.fromOffset(16,16),
            Text = icon, TextSize = 11, Font = F.Bold,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextColor3 = e.col,
        }, t)

        local ttl = new("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(32,6), Size = UDim2.new(1,-42,0,16),
            Text = e.title, TextSize = 11.5, Font = F.Bold,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, t); bind(ttl, "TextColor3", "Text")

        local sub = new("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14,24), Size = UDim2.new(1,-22,0,16),
            Text = e.msg, TextSize = 10, Font = F.Med,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, t); bind(sub, "TextColor3", "Muted")

        -- progress bar
        local prog = new("Frame", {
            AnchorPoint = Vector2.new(0,1),
            Position    = UDim2.fromScale(0,1),
            Size        = UDim2.new(1,0,0,2),
            BackgroundColor3 = e.col,
            BackgroundTransparency = 0.3,
        }, t)

        -- glass border
        local ns = Instance.new("UIStroke")
        ns.Thickness = 1; ns.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ns.Color = e.col; ns.Transparency = 0.6; ns.Parent = t

        tw(t, { Position=UDim2.fromOffset(0,0) }, 0.38, Enum.EasingStyle.Back)
        tw(prog, { Size=UDim2.new(0,0,0,2) }, e.dur, Enum.EasingStyle.Linear)

        task.delay(e.dur, function()
            if not wrap.Parent then return end
            tw(t, { Position=UDim2.fromOffset(290,0), BackgroundTransparency=1 }, 0.28)
            task.wait(0.3); wrap:Destroy()
            notifyActive = notifyActive - 1
            -- обработать следующий в очереди
            if #notifyQueue > 0 then
                Notify(table.unpack and table.unpack({}) or nil)
                local nx = notifyQueue[1]
                if nx then Notify(nx.title, nx.msg, nx.dur, nx.col, nx.priority) end
            end
        end)
    end)
end

-- ═══════════════════════════════════════════════════════════════════
-- COMPONENTS
-- ═══════════════════════════════════════════════════════════════════
__stage = "components"
local Sec = {}; Sec.__index = Sec
local allSections, tabs, ActiveTab = {}, {}, nil

local function badge(row, icon)
    local b = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5),
        Position    = UDim2.new(0,8,0.5,0),
        Size        = UDim2.fromOffset(24,24),
        BackgroundTransparency = 0.80,
    }, row)
    bind(b, "BackgroundColor3", "Accent"); corner(b, 7)
    local bl = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1,1),
        Text = icon, TextSize = 10.5, Font = F.Bold,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, b); bind(bl, "TextColor3", "Accent")
    return b
end

function Sec:_row(h, name, tip)
    local row = new("Frame", {
        Size = UDim2.new(1,0,0,h),
        ClipsDescendants = true,
    }, self.card)
    bind(row, "BackgroundColor3", "Elem"); corner(row, 10)

    local rs = Instance.new("UIStroke")
    rs.Thickness = 1; rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    rs.Parent = row
    bind(rs, "Color", "Line")

    -- hover glow
    row.MouseEnter:Connect(function()
        tw(rs, { Transparency=0, Color=Theme.Accent }, 0.15)
        tw(row, { BackgroundColor3=Theme.Elem }, 0.1)
    end)
    row.MouseLeave:Connect(function()
        tw(rs, { Transparency=0, Color=Theme.Line }, 0.2)
        tw(row, { BackgroundColor3=Theme.Elem }, 0.2)
    end)

    attachTip(row, tip)
    table.insert(self.items, { row=row, key=string.lower((name or "").." ") })
    row.LayoutOrder = #self.items
    return row
end

-- ── TOGGLE ──────────────────────────────────────────────────────────
function Sec:Toggle(o)
    local h = o.Desc and 48 or 38
    local row = self:_row(h, o.Name, o.Tip or o.Desc)

    -- левый accent bar
    local lbar = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5),
        Position    = UDim2.new(0,0,0.5,0),
        Size        = UDim2.fromOffset(3,0),
        BackgroundColor3 = Theme.Accent,
    }, row); corner(lbar, 2)

    badge(row, o.Icon or string.upper(string.sub(o.Name,1,1)))

    local nl = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(40, o.Desc and 7 or 0),
        Size     = UDim2.new(1,-115, 0, o.Desc and 18 or h),
        Text     = o.Name, TextSize = 12.5, Font = F.Semi,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row); bind(nl, "TextColor3", "Text")

    if o.Desc then
        local dl = new("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(40,25), Size = UDim2.new(1,-115,0,14),
            Text = o.Desc, TextSize = 9.5, Font = F.Reg,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row); bind(dl, "TextColor3", "Muted")
    end

    -- track
    local track = new("Frame", {
        AnchorPoint = Vector2.new(1,0.5),
        Position    = UDim2.new(1,-10,0.5,0),
        Size        = UDim2.fromOffset(42,22),
    }, row)
    corner(track, 11)
    local trackStroke = Instance.new("UIStroke")
    trackStroke.Thickness = 1; trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    trackStroke.Parent = track

    -- thumb
    local thumb = new("Frame", {
        AnchorPoint = Vector2.new(0,0.5),
        Position    = UDim2.new(0,3,0.5,0),
        Size        = UDim2.fromOffset(16,16),
        BackgroundColor3 = Color3.fromRGB(245,248,255),
    }, track); corner(thumb, 8)

    -- thumb glow
    local tglow = new("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5),
        Position    = UDim2.fromScale(0.5,0.5),
        Size        = UDim2.fromOffset(22,22),
        BackgroundTransparency = 1,
    }, thumb); corner(tglow, UDim.new(0.5,0))

    local state = o.Default == true
    local obj   = { Row=row, listeners={} }

    local function paint(anim)
        local d = anim and 0.2 or 0
        tw(track, { BackgroundColor3 = state and Theme.Accent or Theme.Line }, d)
        tw(trackStroke, { Color = state and Theme.Accent or Theme.Line }, d)
        tw(thumb, {
            Position = state and UDim2.new(0,23,0.5,0) or UDim2.new(0,3,0.5,0)
        }, d, Enum.EasingStyle.Back)
        tw(lbar, {
            Size = UDim2.fromOffset(3, state and 22 or 0),
            BackgroundColor3 = Theme.Accent,
        }, d)
        -- thumb glow при включении
        if state and anim then
            tglow.BackgroundColor3 = Theme.Accent
            tglow.BackgroundTransparency = 0.6
            tw(tglow, { BackgroundTransparency=1, Size=UDim2.fromOffset(32,32) }, 0.4)
        end
    end
    paint(false)
    table.insert(refreshers, function() paint(true) end)

    local function apply(v)
        v = v and true or false
        if v == state then return end
        state = v; paint(true)
        if o.Callback then o.Callback(state) end
        for _, fn in pairs(obj.listeners) do fn(state) end
    end
    obj.Set = apply
    obj.Get = function() return state end

    local b = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1,1), ZIndex=10,
    }, row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row,i.Position) end end)
    b.Activated:Connect(function()
        if row:GetAttribute("tipHold") then return end
        apply(not state)
    end)
    return obj
end

-- ── SLIDER ──────────────────────────────────────────────────────────
function Sec:Slider(o)
    local min, max = o.Min, o.Max
    local step = o.Step or 1
    local val  = o.Default or min
    local row  = self:_row(52, o.Name, o.Tip)

    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(10,5), Size=UDim2.new(1,-90,0,18),
        Text=o.Name, TextSize=12.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, row); bind(nl,"TextColor3","Text")

    -- value bubble
    local vb = new("Frame", {
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-8,0,6),
        Size=UDim2.fromOffset(60,20),
        BackgroundTransparency=0.80,
    }, row); bind(vb,"BackgroundColor3","Accent"); corner(vb,7)
    local vl = new("TextLabel", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
        TextSize=10.5, Font=F.Bold, TextXAlignment=Enum.TextXAlignment.Center,
    }, vb); bind(vl,"TextColor3","Accent")

    -- track
    local bar = new("Frame", {
        Position=UDim2.new(0,10,0,38), Size=UDim2.new(1,-20,0,5),
    }, row); bind(bar,"BackgroundColor3","Line"); corner(bar,3)

    -- fill с gradient
    local fill = new("Frame", { Size=UDim2.fromScale(0,1) }, bar)
    corner(fill,3); accentGrad(fill,0)

    -- knob
    local knob = new("Frame", {
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(0,0.5),
        Size=UDim2.fromOffset(16,16),
        BackgroundColor3=Color3.fromRGB(245,248,255),
    }, bar); corner(knob,8)
    local ks = Instance.new("UIStroke"); ks.Thickness=2
    ks.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; ks.Parent=knob
    bind(ks,"Color","Accent")

    local function render(anim)
        local r = (val-min)/(max-min)
        local d = anim and 0.07 or 0
        tw(fill, { Size=UDim2.fromScale(r,1) }, d)
        tw(knob, { Position=UDim2.fromScale(r,0.5) }, d)
        local display = math.floor(val*100+0.5)/100
        vl.Text = tostring(display)..(o.Suffix or "")
    end
    render(false)

    local function setFromX(x)
        local r = math.clamp((x-bar.AbsolutePosition.X)/math.max(bar.AbsoluteSize.X,1), 0, 1)
        local v = min + (max-min)*r
        v = math.clamp(math.floor((v-min)/step+0.5)*step+min, min, max)
        if v ~= val then val=v; render(true); if o.Callback then o.Callback(val) end end
    end

    local area = new("TextButton", {
        BackgroundTransparency=1,
        Position=UDim2.new(0,0,0,24), Size=UDim2.new(1,0,0,28), ZIndex=10,
    }, row)
    area.InputBegan:Connect(function(i)
        if isPress(i) then
            if self.page then self.page.ScrollingEnabled=false end
            setFromX(i.Position.X)
            tw(knob,{ Size=UDim2.fromOffset(20,20) },0.12)
            i.Changed:Connect(function()
                if i.UserInputState==Enum.UserInputState.End then
                    if self.page then self.page.ScrollingEnabled=true end
                    tw(knob,{ Size=UDim2.fromOffset(16,16) },0.12)
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i) if isMove(i) then setFromX(i.Position.X) end end)
    return { Set=function(v) val=math.clamp(v,min,max); render(true) end, Get=function() return val end }
end

-- ── DROPDOWN ────────────────────────────────────────────────────────
function Sec:Dropdown(o)
    local opts, cur = o.Options, o.Default or o.Options[1]
    local row = self:_row(40, o.Name, o.Tip)
    badge(row, o.Icon or "▾")

    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-155,0,40),
        Text=o.Name, TextSize=12.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,
    }, row); bind(nl,"TextColor3","Text")

    local btn = new("TextButton", {
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-8,0,8), Size=UDim2.fromOffset(112,24), ZIndex=5,
    }, row)
    bind(btn,"BackgroundColor3","Panel"); corner(btn,8)
    local bs = Instance.new("UIStroke"); bs.Thickness=1
    bs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; bs.Parent=btn
    bind(bs,"Color","Accent"); bs.Transparency=0.5

    local valL = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-28,1,0),
        TextSize=10.5, Font=F.Bold, TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=6, TextTruncate=Enum.TextTruncate.AtEnd,
        Text=cur,
    }, btn); bind(valL,"TextColor3","Accent")

    local arrow = new("TextLabel", {
        BackgroundTransparency=1,
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-6,0.5,0), Size=UDim2.fromOffset(14,14),
        Text="▾", TextSize=11, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6,
    }, btn); bind(arrow,"TextColor3","Accent")

    local list = new("Frame", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(8,44), Size=UDim2.new(1,-16,0,#opts*28),
    }, row); vlist(list,2)

    local optBtns = {}; local open=false
    local fullH = 40 + #opts*28 + 8

    local function paint()
        for name, b in pairs(optBtns) do
            local on = (name==cur)
            tw(b.l, { TextColor3=on and Theme.Accent or Theme.Text }, 0.15)
            tw(b.f, { BackgroundTransparency=on and 0.82 or 1 }, 0.15)
        end
        valL.Text = cur
    end
    for _, name in ipairs(opts) do
        local f = new("TextButton", {
            Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, ZIndex=5,
        }, list)
        bind(f,"BackgroundColor3","Accent"); corner(f,7)
        local l = new("TextLabel", {
            BackgroundTransparency=1,
            Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-10,1,0),
            Text=name, TextSize=11, Font=F.Med,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=6,
        }, f); bind(l,"TextColor3","Text")
        optBtns[name] = { f=f, l=l }
        f.Activated:Connect(function()
            cur=name; paint(); open=false
            tw(row,{ Size=UDim2.new(1,0,0,40) },0.22)
            tw(arrow,{ Rotation=0 },0.2)
            if o.Callback then o.Callback(cur) end
        end)
    end
    paint(); table.insert(refreshers, paint)
    btn.Activated:Connect(function()
        open=not open
        tw(row,{ Size=UDim2.new(1,0,0,open and fullH or 40) },0.22)
        tw(arrow,{ Rotation=open and 180 or 0 },0.2)
    end)
    return { Get=function() return cur end }
end

-- ── SEGMENT ─────────────────────────────────────────────────────────
function Sec:Segment(o)
    local opts, idx = o.Options, 1
    for i,v in ipairs(opts) do if v==o.Default then idx=i end end
    local row = self:_row(58, o.Name, o.Tip)

    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(10,4), Size=UDim2.new(1,-20,0,18),
        Text=o.Name, TextSize=12, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, row); bind(nl,"TextColor3","Text")

    local track = new("Frame", {
        Position=UDim2.new(0,8,0,27), Size=UDim2.new(1,-16,0,26),
    }, row); bind(track,"BackgroundColor3","Panel"); corner(track,9)

    local n = #opts
    local pill = new("Frame", {
        Size=UDim2.new(1/n,-4,1,-4),
        Position=UDim2.new((idx-1)/n,2,0,2),
        BackgroundTransparency=0.75,
    }, track)
    bind(pill,"BackgroundColor3","Accent"); corner(pill,7)
    local ps = Instance.new("UIStroke"); ps.Thickness=1
    ps.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; ps.Parent=pill
    bind(ps,"Color","Accent"); ps.Transparency=0.3

    local labels = {}
    for i,name in ipairs(opts) do
        local b = new("TextButton", {
            BackgroundTransparency=1,
            Position=UDim2.fromScale((i-1)/n,0),
            Size=UDim2.fromScale(1/n,1), ZIndex=5,
        }, track)
        labels[i] = new("TextLabel", {
            BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
            Text=name, TextSize=10.5, Font=F.Bold,
            TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6,
        }, b); bind(labels[i],"TextColor3","Muted")
        b.Activated:Connect(function()
            idx=i
            tw(pill,{ Position=UDim2.new((i-1)/n,2,0,2) },0.22,Enum.EasingStyle.Back)
            for j,l in ipairs(labels) do
                tw(l,{ TextColor3=(j==idx) and Theme.Accent or Theme.Muted },0.15)
            end
            if o.Callback then o.Callback(name) end
        end)
    end
    local function paint()
        for j,l in ipairs(labels) do
            tw(l,{ TextColor3=(j==idx) and Theme.Accent or Theme.Muted },0.2)
        end
    end
    paint(); table.insert(refreshers,paint)
    return { Get=function() return opts[idx] end }
end

-- ── COLORPICKER ─────────────────────────────────────────────────────
function Sec:ColorPicker(o)
    local h,s,v = Color3.toHSV(o.Default or Theme.Accent)
    local row = self:_row(108, o.Name, o.Tip)

    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(10,5), Size=UDim2.new(1,-130,0,18),
        Text=o.Name, TextSize=12, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, row); bind(nl,"TextColor3","Text")

    local sw = new("Frame", {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-42,0,6),
        Size=UDim2.fromOffset(28,20),
    }, row); corner(sw,6)
    local ss = Instance.new("UIStroke"); ss.Thickness=1
    ss.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; ss.Parent=sw
    bind(ss,"Color","Accent")

    local hex = new("TextLabel", {
        BackgroundTransparency=1,
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-74,0,8),
        Size=UDim2.fromOffset(60,14), Text="",
        TextSize=9.5, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Right,
    }, row); bind(hex,"TextColor3","Muted")

    local grads, knobs = {}, {}
    local rainbow = {}
    for i=0,6 do
        table.insert(rainbow, ColorSequenceKeypoint.new(i/6, Color3.fromHSV(i/6*0.999,1,1)))
    end

    local function render()
        local c = Color3.fromHSV(math.clamp(h,0,0.999), s, v)
        sw.BackgroundColor3 = c
        hex.Text = string.format("#%02X%02X%02X",
            math.floor(c.R*255+0.5), math.floor(c.G*255+0.5), math.floor(c.B*255+0.5))
        grads[1].Color = ColorSequence.new(rainbow)
        grads[2].Color = ColorSequence.new(
            Color3.fromHSV(math.clamp(h,0,0.999),0,v),
            Color3.fromHSV(math.clamp(h,0,0.999),1,v))
        grads[3].Color = ColorSequence.new(
            Color3.new(0,0,0),
            Color3.fromHSV(math.clamp(h,0,0.999),s,1))
        knobs[1].Position = UDim2.fromScale(h,0.5)
        knobs[2].Position = UDim2.fromScale(s,0.5)
        knobs[3].Position = UDim2.fromScale(v,0.5)
        return c
    end

    local names = {"H","S","V"}
    for i=1,3 do
        local y = 34+(i-1)*24
        new("TextLabel", {
            BackgroundTransparency=1,
            Position=UDim2.fromOffset(10,y-4), Size=UDim2.fromOffset(14,16),
            Text=names[i], TextSize=9.5, Font=F.Bold,
            TextXAlignment=Enum.TextXAlignment.Left,
            TextColor3=Theme.Muted,
        }, row)
        local bar = new("Frame", {
            Position=UDim2.new(0,28,0,y), Size=UDim2.new(1,-42,0,8),
            BackgroundColor3=Color3.new(1,1,1),
        }, row); corner(bar,4)
        local g = Instance.new("UIGradient"); g.Parent=bar; grads[i]=g
        local knob = new("Frame", {
            AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0,0.5),
            Size=UDim2.fromOffset(14,14),
            BackgroundColor3=Color3.fromRGB(245,248,255), ZIndex=4,
        }, bar); corner(knob,7)
        local ks=Instance.new("UIStroke"); ks.Thickness=2
        ks.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; ks.Parent=knob
        bind(ks,"Color","Accent"); knobs[i]=knob
        local area = new("TextButton", {
            BackgroundTransparency=1,
            Position=UDim2.new(0,28,0,y-8), Size=UDim2.new(1,-42,0,24), ZIndex=10,
        }, row)
        bindBar(area, bar, self.page, function(r)
            if i==1 then h=r elseif i==2 then s=r else v=r end
            local c=render()
            if o.Callback then o.Callback(c) end
        end)
    end
    render()
    return { Get=function() return Color3.fromHSV(math.clamp(h,0,0.999),s,v) end }
end

-- ── BUTTON ──────────────────────────────────────────────────────────
function Sec:Button(o)
    local row = self:_row(36, o.Name, o.Tip)
    local col = o.Color
    local lbl = new("TextLabel", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
        Text=o.Name, TextSize=12, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Center,
    }, row)
    if col then lbl.TextColor3=col else bind(lbl,"TextColor3","Accent") end

    -- gradient на кнопке
    do
        local bg = new("Frame", {
            Size=UDim2.fromScale(1,1),
            BackgroundTransparency=0.88,
            ZIndex=0,
        }, row)
        bind(bg,"BackgroundColor3","Accent"); corner(bg,10)
        accentGrad(bg,0)
    end

    local b = new("TextButton", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1), ZIndex=10,
    }, row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row,i.Position) end end)
    b.Activated:Connect(function()
        tw(row,{ BackgroundTransparency=0.4 },0.08)
        tw(row,{ BackgroundTransparency=0 },0.3)
        if o.Callback then o.Callback() end
    end)
    return lbl
end

-- ── MULTISELECT ─────────────────────────────────────────────────────
function Sec:MultiSelect(o)
    local opts, sel = o.Options, {}
    for _, v in ipairs(o.Default or {}) do sel[v]=true end
    local row = self:_row(40, o.Name, o.Tip)
    badge(row, o.Icon or "☰")

    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-165,0,40),
        Text=o.Name, TextSize=12.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,
    }, row); bind(nl,"TextColor3","Text")

    local btn = new("TextButton", {
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-8,0,8), Size=UDim2.fromOffset(116,24), ZIndex=5,
    }, row)
    bind(btn,"BackgroundColor3","Panel"); corner(btn,8)
    local bs=Instance.new("UIStroke"); bs.Thickness=1
    bs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; bs.Parent=btn
    bind(bs,"Color","Accent"); bs.Transparency=0.5

    local valL = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-28,1,0),
        TextSize=10.5, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=6,
    }, btn); bind(valL,"TextColor3","Accent")
    local arrow = new("TextLabel", {
        BackgroundTransparency=1, AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-6,0.5,0), Size=UDim2.fromOffset(14,14),
        Text="▾", TextSize=11, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6,
    }, btn); bind(arrow,"TextColor3","Accent")

    local list = new("Frame", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(8,44), Size=UDim2.new(1,-16,0,#opts*28),
    }, row); vlist(list,2)

    local fills = {}
    local function paint()
        local n=0
        for name,f in pairs(fills) do
            local on=sel[name]==true
            if on then n=n+1 end
            tw(f.fill,{ BackgroundTransparency=on and 0 or 1 },0.15)
            tw(f.lbl,{ TextColor3=on and Theme.Accent or Theme.Text },0.15)
        end
        valL.Text = n.." выбрано"
    end
    for _,name in ipairs(opts) do
        local f = new("TextButton", {
            Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, ZIndex=5,
        }, list)
        local lbl2 = new("TextLabel", {
            BackgroundTransparency=1,
            Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-40,1,0),
            Text=name, TextSize=11, Font=F.Med,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=6,
        }, f); bind(lbl2,"TextColor3","Text")
        local cb = new("Frame", {
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-8,0.5,0), Size=UDim2.fromOffset(15,15),
            BackgroundTransparency=1, ZIndex=6,
        }, f); corner(cb,5)
        local cbs=Instance.new("UIStroke"); cbs.Thickness=1.5
        cbs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; cbs.Parent=cb
        bind(cbs,"Color","Accent")
        local fill = new("Frame", {
            AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0.5,0.5),
            Size=UDim2.fromOffset(7,7), BackgroundTransparency=1, ZIndex=7,
        }, cb); bind(fill,"BackgroundColor3","Accent"); corner(fill,3)
        fills[name]={fill=fill,lbl=lbl2}
        f.Activated:Connect(function()
            sel[name]=(not sel[name]) or nil
            paint(); if o.Callback then o.Callback(sel) end
        end)
    end
    paint(); table.insert(refreshers,paint)
    local open,fullH = false, 40+#opts*28+8
    btn.Activated:Connect(function()
        open=not open
        tw(row,{ Size=UDim2.new(1,0,0,open and fullH or 40) },0.22)
        tw(arrow,{ Rotation=open and 180 or 0 },0.2)
    end)
    return { Get=function() return sel end }
end

-- ── INFO / LABEL / INPUT / STEPPER ──────────────────────────────────
function Sec:Info(k, v)
    local row = new("Frame", {
        BackgroundTransparency=1, Size=UDim2.new(1,0,0,22),
    }, self.card)
    table.insert(self.items,{ row=row, key=string.lower(k.." "..v) })
    row.LayoutOrder = #self.items
    local kl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(4,0), Size=UDim2.new(0.5,0,1,0),
        Text=k, TextSize=10.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, row); bind(kl,"TextColor3","Muted")
    local vl = new("TextLabel", {
        BackgroundTransparency=1,
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-4,0,0), Size=UDim2.new(0.55,0,1,0),
        Text=v, TextSize=11, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Right,
    }, row); bind(vl,"TextColor3","Text")
    return vl
end

function Sec:Label(txt)
    local l = new("TextLabel", {
        BackgroundTransparency=1, Size=UDim2.new(1,0,0,0),
        AutomaticSize=Enum.AutomaticSize.Y,
        Text=txt, TextSize=10, Font=F.Reg, TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, self.card)
    bind(l,"TextColor3","Muted")
    l.LayoutOrder = #self.items+1
    return l
end

function Sec:Input(o)
    local row = self:_row(42, o.Name, o.Tip)
    badge(row, o.Icon or "T")
    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(40,0), Size=UDim2.new(0.4,-40,1,0),
        Text=o.Name, TextSize=12.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,
    }, row); bind(nl,"TextColor3","Text")
    local box = new("Frame", {
        AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-8,0.5,0),
        Size=UDim2.new(0.6,-18,0,27),
    }, row); bind(box,"BackgroundColor3","Panel"); corner(box,8)
    local bs=Instance.new("UIStroke"); bs.Thickness=1
    bs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; bs.Parent=box
    bind(bs,"Color","Line")
    local tb = new("TextBox", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(8,0), Size=UDim2.new(1,-16,1,0),
        Text=o.Default or "", PlaceholderText=o.Placeholder or "...",
        ClearTextOnFocus=false, Font=F.Bold, TextSize=11,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, box)
    bind(tb,"TextColor3","Accent"); bind(tb,"PlaceholderColor3","Muted")
    tb.Focused:Connect(function() bs.Color=Theme.Accent; tw(bs,{Transparency=0},0.15) end)
    tb.FocusLost:Connect(function()
        bs.Color=Theme.Line; tw(bs,{Transparency=0},0.15)
        if o.Callback then o.Callback(tb.Text) end
    end)
    return { Get=function() return tb.Text end, Set=function(v) tb.Text=tostring(v) end }
end

function Sec:Stepper(o)
    local min,max,step,val = o.Min,o.Max,o.Step or 1,o.Default or o.Min
    local row = self:_row(38, o.Name, o.Tip)
    badge(row, o.Icon or "#")
    local nl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-165,1,0),
        Text=o.Name, TextSize=12.5, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,
    }, row); bind(nl,"TextColor3","Text")
    local box = new("Frame", {
        AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-8,0.5,0),
        Size=UDim2.fromOffset(110,26),
    }, row); bind(box,"BackgroundColor3","Panel"); corner(box,9)
    local vl = new("TextLabel", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
        TextSize=11.5, Font=F.Bold, TextXAlignment=Enum.TextXAlignment.Center,
    }, box); bind(vl,"TextColor3","Accent")
    local function render() vl.Text=tostring(math.floor(val*100+0.5)/100)..(o.Suffix or "") end
    render()
    local function mk(sym, x, d)
        local b = new("TextButton", {
            Position=UDim2.fromOffset(x,2), Size=UDim2.fromOffset(27,22),
            ZIndex=5, ClipsDescendants=true,
        }, box)
        bind(b,"BackgroundColor3","Elem"); corner(b,7)
        local sl = new("TextLabel", {
            BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
            Text=sym, TextSize=16, Font=F.Bold,
            TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6,
        }, b); bind(sl,"TextColor3","Text")
        b.InputBegan:Connect(function(i) if isPress(i) then ripple(b,i.Position) end end)
        b.Activated:Connect(function()
            val=math.clamp(val+d*step,min,max); render()
            if o.Callback then o.Callback(val) end
        end)
    end
    mk("−",2,-1); mk("+",81,1)
    return { Get=function() return val end }
end

function Sec:Custom(h, builder)
    local f = new("Frame", { BackgroundTransparency=1, Size=UDim2.new(1,0,0,h) }, self.card)
    table.insert(self.items,{ row=f, key="" })
    f.LayoutOrder = #self.items
    builder(f)
    return f
end

-- ═══════════════════════════════════════════════════════════════════
-- TAB SYSTEM
-- ═══════════════════════════════════════════════════════════════════
local function animateTab(t)
    for i,sc in ipairs(t.sections) do
        sc.card.GroupTransparency = 1
        task.delay((i-1)*0.065, function()
            if sc.card.Parent then tw(sc.card,{ GroupTransparency=0 },0.38) end
        end)
    end
end

local function selectTab(t, instant)
    if ActiveTab == t then return end
    ActiveTab = t
    for _, x in ipairs(tabs) do
        local on = (x==t)
        x.page.Visible = on
        tw(x.btn,{ BackgroundTransparency=on and 0.82 or 1 },0.2)
        tw(x.ind,{ Size=UDim2.fromOffset(3, on and 20 or 0) },0.2)
        tw(x.lbl,{ TextColor3=on and Theme.Accent or Theme.Muted },0.2)
        tw(x.ico,{ BackgroundTransparency=on and 0.72 or 0.90 },0.2)
        -- accent gradient на иконке активного таба
        if on then
            tw(x.ico,{ BackgroundColor3=Theme.Accent },0.2)
        else
            tw(x.ico,{ BackgroundColor3=Theme.Accent },0.2)
        end
    end
    if not instant then
        t.page.Position = UDim2.fromOffset(0,16)
        tw(t.page,{ Position=UDim2.fromOffset(0,0) },0.3,Enum.EasingStyle.Quint)
        animateTab(t)
    end
end

local function Tab(name, icon)
    local page = new("Frame", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Visible=false,
    }, Content)

    local function column(xScale, xOff, padL, padR)
        local sc = new("ScrollingFrame", {
            BackgroundTransparency=1,
            Position=UDim2.new(xScale,xOff,0,0),
            Size=UDim2.new(0.5,-5,1,0),
            ScrollBarThickness=3,
            CanvasSize=UDim2.new(),
            AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollingDirection=Enum.ScrollingDirection.Y,
            ScrollBarImageTransparency=0.25,
            ElasticBehavior=Enum.ElasticBehavior.Always,
        }, page)
        bind(sc,"ScrollBarImageColor3","Accent")
        pad(sc, padL, padR, 10, 18); vlist(sc, 10)
        return sc
    end
    local left  = column(0,   0, 10, 8)
    local right = column(0.5, 5,  8, 12)

    -- tab button
    local btn = new("TextButton", {
        Size=UDim2.new(1,0,0,36),
        BackgroundTransparency=1,
        LayoutOrder=#tabs+1,
        ClipsDescendants=true,
    }, TabList)
    bind(btn,"BackgroundColor3","Accent"); corner(btn,10)
    btn.InputBegan:Connect(function(i) if isPress(i) then ripple(btn,i.Position) end end)

    -- left indicator bar
    local ind = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,0,0.5,0),
        Size=UDim2.fromOffset(3,0),
    }, btn); bind(ind,"BackgroundColor3","Accent"); corner(ind,2)

    -- icon
    local ico = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,10,0.5,0),
        Size=UDim2.fromOffset(24,24),
        BackgroundTransparency=0.90,
    }, btn)
    bind(ico,"BackgroundColor3","Accent"); corner(ico,8)
    local icol = new("TextLabel", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
        Text=icon, TextSize=11, Font=F.Bold,
        TextXAlignment=Enum.TextXAlignment.Center,
    }, ico); bind(icol,"TextColor3","Accent")

    -- label
    local lbl = new("TextLabel", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-46,1,0),
        Text=name, TextSize=12, Font=F.Semi,
        TextXAlignment=Enum.TextXAlignment.Left,
    }, btn); bind(lbl,"TextColor3","Muted")

    local t = { name=name, page=page, btn=btn, ind=ind, lbl=lbl, ico=ico, sections={} }

    function t:Section(title, side)
        local col = (side=="Right") and right or left
        local card = new("CanvasGroup", {
            Size=UDim2.new(1,0,0,0),
            AutomaticSize=Enum.AutomaticSize.Y,
        }, col)
        bind(card,"BackgroundColor3","Card"); corner(card,13)

        -- glass border на card
        local cs = Instance.new("UIStroke")
        cs.Thickness=1; cs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
        cs.Parent=card
        bind(cs,"Color","Line"); cs.Transparency=0.25

        -- glass inner highlight
        do
            local gl = new("Frame", {
                Size=UDim2.new(1,0,0,1),
                BackgroundTransparency=0.6,
            }, card)
            bind(gl,"BackgroundColor3","Accent")
        end

        pad(card,8,8,8,10); vlist(card,6)

        -- section header
        local head = new("Frame", {
            BackgroundTransparency=1,
            Size=UDim2.new(1,0,0,22), LayoutOrder=0,
        }, card)
        -- accent dot
        local dot = new("Frame", {
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,4,0.5,0),
            Size=UDim2.fromOffset(6,6),
        }, head); bind(dot,"BackgroundColor3","Accent"); corner(dot,3)

        -- accent line рядом с dot
        local dline = new("Frame", {
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,14,0.5,0),
            Size=UDim2.fromOffset(0,1),
        }, head); bind(dline,"BackgroundColor3","Accent")

        local htitle = new("TextLabel", {
            BackgroundTransparency=1,
            Position=UDim2.fromOffset(16,0),
            Size=UDim2.new(1,-16,1,0),
            Text=string.upper(title), TextSize=10.5, Font=F.Bold,
            TextXAlignment=Enum.TextXAlignment.Left,
        }, head); bind(htitle,"TextColor3","Accent")

        -- animate header line to full width
        task.delay(0.1, function()
            if dline and dline.Parent then
                tw(dline,{ Size=UDim2.fromOffset(60,1) },0.5,Enum.EasingStyle.Quint)
            end
        end)

        local s = setmetatable({ card=card, page=col, items={}, tab=t }, Sec)
        table.insert(allSections, s); table.insert(t.sections, s)
        return s
    end

    btn.Activated:Connect(function() selectTab(t) end)
    table.insert(refreshers, function()
        tw(lbl,{ TextColor3=(ActiveTab==t) and Theme.Accent or Theme.Muted },0.2)
    end)
    table.insert(tabs, t)
    return t
end

-- ═══════════════════════════════════════════════════════════════════
-- ПОИСК
-- ═══════════════════════════════════════════════════════════════════
local function applySearch(q)
    q = string.lower(q or "")
    local counts = {}
    for _, s in ipairs(allSections) do
        local any = false
        for _, it in ipairs(s.items) do
            local m = (q=="") or (it.key~="" and string.find(it.key,q,1,true)~=nil)
            it.row.Visible = m
            if m then any=true end
        end
        s.card.Visible = (q=="") or any
        counts[s.tab] = (counts[s.tab] or 0)+(any and 1 or 0)
    end
    if q~="" and ActiveTab and (counts[ActiveTab] or 0)==0 then
        for _,t in ipairs(tabs) do
            if (counts[t] or 0)>0 then selectTab(t); break end
        end
    end
end
SearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    applySearch(SearchInput.Text)
end)

-- ═══════════════════════════════════════════════════════════════════
-- THEME APPLY
-- ═══════════════════════════════════════════════════════════════════
local function applyTheme(name)
    local t = Themes[name]; if not t then return end
    CurrentTheme = name
    for k,v in pairs(t) do Theme[k]=v end
    for i=#bindings,1,-1 do
        local b=bindings[i]
        if b.o.Parent then tw(b.o,{ [b.p]=Theme[b.k] },0.32)
        else table.remove(bindings,i) end
    end
    for _,g in ipairs(gradients) do
        if g.Parent then g.Color=ColorSequence.new(Theme.Accent,Theme.Accent2) end
    end
    for _,f in ipairs(refreshers) do pcall(f) end
    -- glow update
    if LogoGlow and LogoGlow.Parent then
        tw(LogoGlow,{ BackgroundColor3=Theme.Glow },0.3)
    end
end

-- ═══════════════════════════════════════════════════════════════════
-- CONFIG TAB (встроенный — темы + настройки интерфейса)
-- ═══════════════════════════════════════════════════════════════════
__stage = "tab_config"
local tCfg = Tab("Config", "⚙")

do
    -- темы
    local thSec = tCfg:Section("Themes", "Left")
    local rows = math.ceil(#ThemeOrder/2)
    thSec:Custom(rows*44+(rows-1)*8, function(f)
        local g = Instance.new("UIGridLayout")
        g.CellSize=UDim2.new(0.5,-4,0,44)
        g.CellPadding=UDim2.fromOffset(8,8)
        g.SortOrder=Enum.SortOrder.LayoutOrder
        g.Parent=f
        local cards={}
        for i,name in ipairs(ThemeOrder) do
            local th=Themes[name]
            local c=new("TextButton",{ LayoutOrder=i, BackgroundColor3=th.Card },f)
            corner(c,10)
            -- glass stroke
            local cs=Instance.new("UIStroke"); cs.Thickness=1.5
            cs.Color=th.Accent; cs.Transparency=0.75
            cs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; cs.Parent=c
            -- accent swatches
            local d1=new("Frame",{ Position=UDim2.fromOffset(8,8), Size=UDim2.fromOffset(10,28), BackgroundColor3=th.Accent },c); corner(d1,4)
            local d2=new("Frame",{ Position=UDim2.fromOffset(21,8), Size=UDim2.fromOffset(10,28), BackgroundColor3=th.Accent2 },c); corner(d2,4)
            -- name
            new("TextLabel",{
                BackgroundTransparency=1,
                Position=UDim2.fromOffset(38,5), Size=UDim2.new(1,-42,0,18),
                Text=name, TextSize=11, Font=F.Bold,
                TextColor3=th.Text, TextXAlignment=Enum.TextXAlignment.Left,
            },c)
            new("TextLabel",{
                BackgroundTransparency=1,
                Position=UDim2.fromOffset(38,22), Size=UDim2.new(1,-42,0,14),
                Text=ThemeDesc[name], TextSize=8.5, Font=F.Reg,
                TextColor3=th.Muted, TextXAlignment=Enum.TextXAlignment.Left,
            },c)
            cards[name]=cs
            c.Activated:Connect(function()
                applyTheme(name)
                Notify("Тема",name.." · "..ThemeDesc[name],2,Theme.Accent)
            end)
        end
        local function mark()
            for n,st in pairs(cards) do
                tw(st,{ Transparency=(n==CurrentTheme) and 0 or 0.75 },0.25)
            end
        end
        mark(); table.insert(refreshers,mark)
    end)

    -- интерфейс
    local iSec = tCfg:Section("Interface", "Left")
    iSec:Slider({ Name="UI Scale", Min=70, Max=130, Step=5, Default=100, Suffix="%",
        Callback=function(v) userScale=v/100; layout() end })
    iSec:Slider({ Name="Opacity", Min=40, Max=100, Step=5, Default=100, Suffix="%",
        Callback=function(v) Main.BackgroundTransparency=1-v/100 end })
    iSec:Toggle({ Name="Animated Border", Default=true,
        Callback=function(v) MainStroke.Enabled=v end })

    -- RGB настройки
    local rgbSec = tCfg:Section("RGB", "Right")
    local rgbEnabled = false
    local rgbSpeed   = 0.4
    local rgbSat     = 1

    rgbSec:Toggle({ Name="RGB Border", Default=false,
        Callback=function(v) rgbEnabled=v end,
        Tip="Анимированный RGB на рамке окна" })
    rgbSec:Slider({ Name="RGB Speed", Min=0.05, Max=2, Step=0.05, Default=0.4, Suffix="x",
        Callback=function(v) rgbSpeed=v end })
    rgbSec:Slider({ Name="RGB Saturation", Min=0.3, Max=1, Step=0.05, Default=1, Suffix="",
        Callback=function(v) rgbSat=v end })
    rgbSec:Segment({ Name="RGB Mode",
        Options={"Gradient","Solid","Pulse"},
        Default="Gradient" })

    -- about
    local aboutSec = tCfg:Section("About", "Right")
    aboutSec:Info("Версия","v"..VERSION)
    aboutSec:Info("Платформа","Delta · Android")
    aboutSec:Info("Автор","haXLoad")
    aboutSec:Info("Tabs API","Tab / Section / Components")
    aboutSec:Button({ Name="Unload haXLite", Color=C(255,70,90),
        Callback=function()
            Notify("haXLite","Выгрузка...","1",C(255,70,90),2)
            task.delay(0.9, function() if Root then Root:Destroy() end end)
        end })

    -- expose rgb state для анимации
    _hax._rgb = function() return rgbEnabled end
    _hax._rgbSpeed = function() return rgbSpeed end
    _hax._rgbSat   = function() return rgbSat   end
end

-- ═══════════════════════════════════════════════════════════════════
-- ORB (свернуть)
-- ═══════════════════════════════════════════════════════════════════
__stage = "orb"
local Orb = new("Frame", {
    Visible=false, Position=UDim2.fromOffset(22,88),
    Size=UDim2.fromOffset(48,48),
    BackgroundColor3=Color3.new(1,1,1),
}, Root)
corner(Orb, UDim.new(0.5,0)); accentGrad(Orb,45)
local OrbStroke = Instance.new("UIStroke")
OrbStroke.Thickness=2; OrbStroke.Color=Color3.new(1,1,1)
OrbStroke.Transparency=0.5; OrbStroke.Parent=Orb
local OrbSG = Instance.new("UIGradient")
OrbSG.Color=ColorSequence.new(Theme.Accent,Theme.Accent2)
OrbSG.Parent=OrbStroke; table.insert(gradients,OrbSG)

new("TextLabel",{
    BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
    Text="hX", TextSize=15, Font=F.Bold,
    TextColor3=Color3.new(1,1,1),
    TextXAlignment=Enum.TextXAlignment.Center,
}, Orb)

local isOpen = true
local function setOpen(v)
    isOpen = v
    if v then
        Orb.Visible=false; Main.Visible=true; GlowBg.Visible=true
        Body.Position=UDim2.fromOffset(0,20)
        tw(Body,{ Position=UDim2.fromOffset(0,0) },0.4,Enum.EasingStyle.Back)
    else
        Main.Visible=false; GlowBg.Visible=false
        Orb.Visible=true
        Orb.Size=UDim2.fromOffset(10,10)
        tw(Orb,{ Size=UDim2.fromOffset(48,48) },0.35,Enum.EasingStyle.Back)
    end
end
draggable(Orb, Orb, function() setOpen(true) end)
MinBtn.Activated:Connect(function() setOpen(false) end)
CloseBtn.Activated:Connect(function() Root:Destroy() end)
UIS.InputBegan:Connect(function(i,gp)
    if not gp and i.KeyCode==Enum.KeyCode.RightShift then setOpen(not isOpen) end
end)

-- ═══════════════════════════════════════════════════════════════════
-- АНИМАЦИИ — render loop
-- ═══════════════════════════════════════════════════════════════════
local rgbHue   = 0
local acc, frames = 0, 0
local pingAcc, pingVal = 0, 0

-- ping estimation через HttpService timestamp delta
task.spawn(function()
    while Root.Parent do
        local t0 = tick()
        pcall(function() game:GetService("RunService").Heartbeat:Wait() end)
        pingVal = math.floor((tick()-t0)*1000+0.5)
        task.wait(2)
    end
end)

local conn
conn = RunService.RenderStepped:Connect(function(dt)
    if not Root.Parent then conn:Disconnect(); return end

    local t = os.clock()

    -- вращение рамки (всегда)
    StrokeGrad.Rotation = (t*50) % 360

    -- RGB режим
    if _hax._rgb and _hax._rgb() then
        rgbHue = (rgbHue + dt*(_hax._rgbSpeed and _hax._rgbSpeed() or 0.4)) % 1
        local c1 = Color3.fromHSV(rgbHue, _hax._rgbSat and _hax._rgbSat() or 1, 1)
        local c2 = Color3.fromHSV((rgbHue+0.33)%1, _hax._rgbSat and _hax._rgbSat() or 1, 1)
        StrokeGrad.Color = ColorSequence.new(c1, c2)
    else
        StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
    end

    -- glow пульс
    local pulse = math.sin(t*2)*0.08
    if GlowBg.Parent then
        GlowBg.BackgroundTransparency = 1  -- glow живёт через UIGradient
    end

    -- логотип пульс
    if Logo.Parent then
        local s = 28 + math.sin(t*1.4)*1.5
        Logo.Size = UDim2.fromOffset(s, s)
    end

    -- FPS / ping
    acc    = acc + dt
    frames = frames + 1
    if acc >= 0.5 then
        local fps  = math.floor(frames/acc+0.5)
        local ping = pingVal > 0 and (pingVal.."ms") or "—"
        FpsLbl.Text = string.format("FPS %d  ·  %s  ·  Ping %s",
            fps, os.date("%H:%M"), ping)
        acc, frames = 0, 0
    end
end)

-- ═══════════════════════════════════════════════════════════════════
-- SPLASH
-- ═══════════════════════════════════════════════════════════════════
__stage = "splash"
local function firstTab()
    if tabs[1] then selectTab(tabs[1], true) end
end

local Splash = new("CanvasGroup", {
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(310,164),
    GroupTransparency=1, ZIndex=100,
}, Root)
bind(Splash,"BackgroundColor3","Bg"); corner(Splash,18)

local spSt=Instance.new("UIStroke"); spSt.Thickness=1.5
spSt.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; spSt.Parent=Splash
local spSG=Instance.new("UIGradient")
spSG.Color=ColorSequence.new(Theme.Accent,Theme.Accent2); spSG.Parent=spSt
table.insert(gradients,spSG)

-- shimmer на splash
do
    local shim = new("Frame", {
        Size=UDim2.fromOffset(60,164),
        BackgroundTransparency=0.75,
        BackgroundColor3=Color3.new(1,1,1),
        ZIndex=99,
    }, Splash)
    local sg=Instance.new("UIGradient")
    sg.Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(1,1,1)),
        ColorSequenceKeypoint.new(0.5, Theme.Accent),
        ColorSequenceKeypoint.new(1, Color3.new(1,1,1)),
    })
    sg.Rotation=90; sg.Parent=shim
    table.insert(gradients,sg)
    task.spawn(function()
        while Splash.Parent do
            shim.Position=UDim2.fromOffset(-60,0)
            tw(shim,{ Position=UDim2.fromOffset(370,0) },1.4,Enum.EasingStyle.Quad)
            task.wait(2.2)
        end
    end)
end

local spLogo=new("Frame", {
    AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,0,16),
    Size=UDim2.fromOffset(48,48), BackgroundColor3=Color3.new(1,1,1),
}, Splash); corner(spLogo,14); accentGrad(spLogo,135)
new("TextLabel",{
    BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
    Text="hX", TextSize=18, Font=F.Bold, TextColor3=Color3.new(1,1,1),
    TextXAlignment=Enum.TextXAlignment.Center,
},spLogo)
TweenService:Create(spLogo, TweenInfo.new(0.8,Enum.EasingStyle.Sine,
    Enum.EasingDirection.InOut,-1,true),{ Size=UDim2.fromOffset(54,54) }):Play()

local spTitle=new("TextLabel",{
    BackgroundTransparency=1,
    Position=UDim2.fromOffset(0,76), Size=UDim2.new(1,0,0,20),
    Text="haXLite", TextSize=17, Font=F.Bold,
    TextXAlignment=Enum.TextXAlignment.Center,
},Splash); bind(spTitle,"TextColor3","Text")

local spSub=new("TextLabel",{
    BackgroundTransparency=1,
    Position=UDim2.fromOffset(0,96), Size=UDim2.new(1,0,0,14),
    Text="v"..VERSION.."  ·  Project Delta  ·  Android",
    TextSize=9.5, Font=F.Med, TextXAlignment=Enum.TextXAlignment.Center,
},Splash); bind(spSub,"TextColor3","Muted")

local spStatus=new("TextLabel",{
    BackgroundTransparency=1,
    Position=UDim2.fromOffset(0,112), Size=UDim2.new(1,0,0,13),
    Text="Инициализация...", TextSize=10, Font=F.Med,
    TextXAlignment=Enum.TextXAlignment.Center,
},Splash); bind(spStatus,"TextColor3","Accent")

local spBar=new("Frame",{
    AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,0,132),
    Size=UDim2.fromOffset(230,5),
},Splash); bind(spBar,"BackgroundColor3","Line"); corner(spBar,3)
local spFill=new("Frame",{ Size=UDim2.fromScale(0,1) },spBar)
corner(spFill,3); accentGrad(spFill,0)

task.spawn(function()
    tw(Splash,{ GroupTransparency=0 },0.38)
    local steps={
        "Загрузка системы тем...",
        "Инициализация компонентов...",
        "Сборка интерфейса...",
        "Подключение API...",
        "Готово"
    }
    for i,st in ipairs(steps) do
        spStatus.Text=st
        tw(spFill,{ Size=UDim2.fromScale(i/#steps,1) },0.28)
        task.wait(0.36)
    end
    task.wait(0.1)
    spSG.Rotation = (os.clock()*180)%360
    tw(Splash,{ GroupTransparency=1 },0.3)
    task.wait(0.33)
    if Splash.Parent then Splash:Destroy() end
    setOpen(true)
    firstTab()
    Notify("haXLite v"..VERSION,"GUI загружен · "..CurrentTheme.." theme",3,Theme.Accent)
end)

-- ═══════════════════════════════════════════════════════════════════
-- __lib  — публичный API
-- ═══════════════════════════════════════════════════════════════════
__stage = "done"
__lib = {
    -- создать вкладку
    Tab    = Tab,

    -- уведомление
    Notify = Notify,

    -- сменить тему
    SetTheme = applyTheme,

    -- уничтожить GUI
    Destroy = function() if Root then Root:Destroy() end end,

    -- shared state
    _hax   = _hax,

    -- цвет
    _C     = C,

    -- активная тема
    _Theme = Theme,

    -- шрифты
    _F     = F,

    -- bind объект к теме
    _Bind  = bind,

    -- tween helper
    _Tw    = tw,

    -- текущее имя темы
    _ThemeName = function() return CurrentTheme end,

    -- список доступных тем
    _Themes = ThemeOrder,
}

end, function(e) return debug.traceback(tostring(e), 2) end)

-- ═══════════════════════════════════════════════════════════════════
-- ERROR HANDLER
-- ═══════════════════════════════════════════════════════════════════
if not __ok then
    local msg = "haXLite v5.0 ERROR ["..tostring(__stage).."]\n"..tostring(__err)
    warn(msg)
    pcall(function()
        local host
        local okH,h = pcall(function() return gethui and gethui() end)
        if okH and h then host=h else host=game:GetService("CoreGui") end
        local old=host:FindFirstChild("haXLite_error"); if old then old:Destroy() end
        local g=Instance.new("ScreenGui")
        g.Name="haXLite_error"; g.ResetOnSpawn=false
        g.IgnoreGuiInset=true; g.DisplayOrder=1000
        local l=Instance.new("TextLabel")
        l.AnchorPoint=Vector2.new(0.5,0.5); l.Position=UDim2.fromScale(0.5,0.5)
        l.Size=UDim2.fromScale(0.85,0.65)
        l.BackgroundColor3=Color3.fromRGB(38,8,12); l.BorderSizePixel=0
        l.TextColor3=Color3.fromRGB(255,196,200); l.TextSize=12; l.Font=Enum.Font.Code
        l.TextWrapped=true; l.TextXAlignment=Enum.TextXAlignment.Left
        l.TextYAlignment=Enum.TextYAlignment.Top
        l.Text=string.sub(msg,1,900); l.Parent=g
        local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,14); c.Parent=l
        local p=Instance.new("UIPadding"); p.PaddingLeft=UDim.new(0,12)
        p.PaddingTop=UDim.new(0,12); p.PaddingRight=UDim.new(0,12); p.Parent=l
        g.Parent=host
    end)
end

return __lib
