--[[
  haXLite v5.0 — gui.lua
  Core Engine + Module Loader
  Platform: Project Delta · Android · Landscape · Luau
  Запуск: loadstring(game:HttpGet("RAW_URL/core/gui.lua"))()
]]

-- ═══════════════════════════════════════════════════════════════
-- GUARD
-- ═══════════════════════════════════════════════════════════════
if _G.__haXLite_running then
    warn("[haXLite] already running")
    return _G.__haXLite_lib
end
_G.__haXLite_running = true

-- ═══════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════
local RAW_BASE = "https://raw.githubusercontent.com/haXLoad/haXLite/refs/heads/main/core/"
local MODULES  = { "aim", "esp", "misc" }
local VERSION  = "5.0"
local NAME     = "haXLite_v5"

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

-- ═══════════════════════════════════════════════════════════════
-- HOST + CLEANUP
-- ═══════════════════════════════════════════════════════════════
local function getHost()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    return CoreGui
end
local Host = getHost()

-- убираем старые копии
for _, container in ipairs({ Host, CoreGui }) do
    pcall(function()
        local old = container:FindFirstChild(NAME)
        if old then old:Destroy() end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- SHARED STATE
-- ═══════════════════════════════════════════════════════════════
local _hax = {}
_G._hax    = _hax

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local function C(r,g,b) return Color3.fromRGB(r,g,b) end
local F = {
    Reg  = Enum.Font.Gotham,
    Med  = Enum.Font.GothamMedium,
    Semi = Enum.Font.GothamSemibold,
    Bold = Enum.Font.GothamBold,
}

local function tw(o, props, t, style, dir)
    TweenService:Create(o,
        TweenInfo.new(t or 0.2,
            style or Enum.EasingStyle.Quint,
            dir   or Enum.EasingDirection.Out),
        props):Play()
end

local function new(class, props, parent)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if class == "TextButton" then
        o.AutoButtonColor = false
        o.Text = ""
    end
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

local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke")
    s.Color = col
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    return s
end

local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft   = UDim.new(0, l or 0)
    p.PaddingRight  = UDim.new(0, r or 0)
    p.PaddingTop    = UDim.new(0, t or 0)
    p.PaddingBottom = UDim.new(0, b or 0)
    p.Parent = o
end

local function vlist(o, gap)
    local l = Instance.new("UIListLayout")
    l.Padding   = UDim.new(0, gap or 0)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent    = o
    return l
end

local function lbl(parent, txt, size, col, font, props)
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Text  = txt,
        TextSize = size,
        Font  = font or F.Reg,
        TextColor3 = col,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    for k, v in pairs(props or {}) do l[k] = v end
    return l
end

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch
end

-- ═══════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════
local Themes = {
    Cyan    = { Accent=C(0,229,255),  Accent2=C(110,70,255), Bg=C(6,8,15),   Panel=C(10,13,23), Card=C(13,17,30),  Elem=C(19,24,41),  Line=C(34,44,72),  Text=C(218,232,250), Muted=C(104,118,152) },
    Hacker  = { Accent=C(60,255,90),  Accent2=C(0,190,120),  Bg=C(4,8,5),    Panel=C(7,13,8),   Card=C(10,18,11),  Elem=C(15,26,16),  Line=C(30,58,34),  Text=C(190,245,196), Muted=C(84,128,90)   },
    Violet  = { Accent=C(206,92,255), Accent2=C(90,60,255),  Bg=C(8,5,15),   Panel=C(13,8,24),  Card=C(18,11,34),  Elem=C(26,16,48),  Line=C(52,34,92),  Text=C(236,220,255), Muted=C(128,104,170) },
    Crimson = { Accent=C(255,64,92),  Accent2=C(255,130,40), Bg=C(12,5,7),   Panel=C(20,8,12),  Card=C(27,11,16),  Elem=C(38,16,23),  Line=C(72,32,42),  Text=C(255,226,230), Muted=C(160,104,114) },
}
local ThemeOrder = { "Cyan", "Hacker", "Violet", "Crimson" }

local T = {}  -- активная тема
for k, v in pairs(Themes.Cyan) do T[k] = v end
local CurrentTheme = "Cyan"

-- список для перекраски при смене темы
local bindings   = {}  -- {obj, prop, key}
local gradients  = {}  -- UIGradient objects
local refreshers = {}  -- функции для перекраски сложных элементов

local function bind(o, prop, key)
    o[prop] = T[key]
    table.insert(bindings, { o=o, p=prop, k=key })
    return o
end

local function accentGrad(o, rot)
    local g = Instance.new("UIGradient")
    g.Color    = ColorSequence.new(T.Accent, T.Accent2)
    g.Rotation = rot or 0
    g.Parent   = o
    table.insert(gradients, g)
    return g
end

local function applyTheme(name)
    local th = Themes[name]
    if not th then return end
    CurrentTheme = name
    for k, v in pairs(th) do T[k] = v end
    for i = #bindings, 1, -1 do
        local b = bindings[i]
        if b.o.Parent then
            tw(b.o, { [b.p] = T[b.k] }, 0.3)
        else
            table.remove(bindings, i)
        end
    end
    for _, g in ipairs(gradients) do
        if g.Parent then
            g.Color = ColorSequence.new(T.Accent, T.Accent2)
        end
    end
    for _, fn in ipairs(refreshers) do pcall(fn) end
end

-- ═══════════════════════════════════════════════════════════════
-- ROOT WINDOW
-- ═══════════════════════════════════════════════════════════════
local DW, DH   = 820, 350
local HDR, SIDE, FOOT = 44, 158, 24

local Root = new("ScreenGui", {
    Name             = NAME,
    ResetOnSpawn     = false,
    IgnoreGuiInset   = true,
    ZIndexBehavior   = Enum.ZIndexBehavior.Sibling,
    DisplayOrder     = 999,
}, Host)

local Main = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position    = UDim2.fromScale(0.5, 0.5),
    Size        = UDim2.fromOffset(DW, DH),
    Visible     = false,
}, Root)
bind(Main, "BackgroundColor3", "Bg")
corner(Main, 14)

local MainStroke = stroke(Main, T.Accent, 1.5, 0.15)
local StrokeGrad = Instance.new("UIGradient")
StrokeGrad.Color  = ColorSequence.new(T.Accent, T.Accent2)
StrokeGrad.Parent = MainStroke
table.insert(gradients, StrokeGrad)

local Body  = new("Frame", { BackgroundTransparency=1, Size=UDim2.fromOffset(DW,DH) }, Main)
local Scale = Instance.new("UIScale"); Scale.Parent = Body

local userScale = 1
local function layout()
    local vp  = Camera.ViewportSize
    local base = math.min(vp.X*0.72/DW, vp.Y*0.78/DH, 1.4)
    local fit  = math.min(vp.X*0.97/DW, vp.Y*0.95/DH)
    local s    = math.max(0.5, math.min(base * userScale, fit))
    Scale.Scale = s
    Main.Size   = UDim2.fromOffset(DW*s, DH*s)
end
layout()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

-- ── HEADER ────────────────────────────────────────────────────
local Header = new("Frame", { BackgroundTransparency=1, Size=UDim2.new(1,0,0,HDR) }, Body)
local hLine  = new("Frame", { Position=UDim2.new(0,0,1,-1), Size=UDim2.new(1,0,0,1) }, Header)
bind(hLine, "BackgroundColor3", "Line")

-- лого
local LogoF = new("Frame", { Position=UDim2.fromOffset(12,8), Size=UDim2.fromOffset(28,28) }, Header)
corner(LogoF, 8); accentGrad(LogoF, 45)
lbl(LogoF, "hX", 13, Color3.new(1,1,1), F.Bold,
    { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })

lbl(Header, "haXLite", 15, T.Text, F.Bold,
    { Position=UDim2.fromOffset(50,6), Size=UDim2.fromOffset(90,18) })
local SubL = lbl(Header, "Project Delta  ·  v"..VERSION, 9.5, T.Muted, F.Med,
    { Position=UDim2.fromOffset(50,24), Size=UDim2.fromOffset(200,12) })
table.insert(bindings, { o=SubL, p="TextColor3", k="Muted" })

local Chip = new("Frame", { Position=UDim2.fromOffset(128,10), Size=UDim2.fromOffset(36,16), BackgroundTransparency=0.8 }, Header)
bind(Chip, "BackgroundColor3", "Accent"); corner(Chip, 8)
lbl(Chip, "v"..VERSION, 9, T.Accent, F.Bold,
    { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })

-- пульс
local Pulse = new("Frame", { Position=UDim2.fromOffset(174,19), Size=UDim2.fromOffset(6,6) }, Header)
bind(Pulse, "BackgroundColor3", "Accent"); corner(Pulse, 3)
task.spawn(function()
    while Pulse.Parent do
        tw(Pulse, { Size=UDim2.fromOffset(9,9), BackgroundTransparency=0.4 }, 0.5, Enum.EasingStyle.Sine)
        task.wait(0.52)
        tw(Pulse, { Size=UDim2.fromOffset(6,6), BackgroundTransparency=0 }, 0.5, Enum.EasingStyle.Sine)
        task.wait(0.52)
    end
end)

-- кнопки окна
local function winBtn(sym, xoff, hcol)
    local b = new("TextButton", {
        AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,xoff,0.5,0),
        Size=UDim2.fromOffset(28,28),
    }, Header)
    bind(b, "BackgroundColor3", "Elem"); corner(b, 8)
    local l = lbl(b, sym, 14, T.Muted, F.Bold,
        { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })
    b.MouseEnter:Connect(function() tw(l, { TextColor3=hcol }, 0.15) end)
    b.MouseLeave:Connect(function() tw(l, { TextColor3=T.Muted }, 0.15) end)
    return b
end
local CloseBtn = winBtn("x", -10, C(255,80,96))
local MinBtn   = winBtn("-", -44, C(255,200,70))

-- поиск
local SearchBox = new("Frame", {
    AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-82,0.5,0),
    Size=UDim2.fromOffset(196,28),
}, Header)
bind(SearchBox, "BackgroundColor3", "Elem"); corner(SearchBox, 8)
local SearchStroke = stroke(SearchBox, T.Line, 1, 0.2)
lbl(SearchBox, "?", 12, T.Accent, F.Bold,
    { Position=UDim2.fromOffset(9,0), Size=UDim2.fromOffset(14,28), TextXAlignment=Enum.TextXAlignment.Center })
local SearchInput = new("TextBox", {
    BackgroundTransparency=1, Position=UDim2.fromOffset(28,0),
    Size=UDim2.new(1,-34,1,0), PlaceholderText="Поиск...",
    Text="", ClearTextOnFocus=false,
    Font=F.Med, TextSize=11,
    TextXAlignment=Enum.TextXAlignment.Left,
}, SearchBox)
bind(SearchInput, "TextColor3", "Text")
bind(SearchInput, "PlaceholderColor3", "Muted")
SearchInput.Focused:Connect(function()
    SearchStroke.Color = T.Accent; tw(SearchStroke, { Transparency=0 }, 0.15)
end)
SearchInput.FocusLost:Connect(function()
    SearchStroke.Color = T.Line; tw(SearchStroke, { Transparency=0.2 }, 0.15)
end)

-- ── SIDEBAR ───────────────────────────────────────────────────
local Sidebar = new("Frame", {
    BackgroundTransparency=1,
    Position=UDim2.fromOffset(0, HDR),
    Size=UDim2.fromOffset(SIDE, DH-HDR-FOOT),
}, Body)
local sbLine = new("Frame", {
    AnchorPoint=Vector2.new(1,0), Position=UDim2.fromScale(1,0),
    Size=UDim2.new(0,1,1,0),
}, Sidebar)
bind(sbLine, "BackgroundColor3", "Line")

local TabList = new("ScrollingFrame", {
    BackgroundTransparency=1,
    Position=UDim2.fromOffset(0,0),
    Size=UDim2.new(1,-1,1,-52),
    ScrollBarThickness=0,
    CanvasSize=UDim2.new(),
    AutomaticCanvasSize=Enum.AutomaticSize.Y,
}, Sidebar)
pad(TabList, 8,8,8,14); vlist(TabList, 4)

-- профиль
local Prof = new("Frame", {
    Position=UDim2.new(0,8,1,-46),
    Size=UDim2.new(1,-17,0,40),
}, Sidebar)
bind(Prof, "BackgroundColor3", "Card"); corner(Prof, 10)
stroke(Prof, T.Line, 1, 0.3)
local Av = new("ImageLabel", {
    Position=UDim2.fromOffset(6,6), Size=UDim2.fromOffset(28,28),
    BackgroundTransparency=0,
}, Prof)
bind(Av, "BackgroundColor3", "Elem"); corner(Av, 14)
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LP.UserId,
            Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and img then Av.Image = img end
end)
lbl(Prof, LP.DisplayName, 11, T.Text, F.Semi,
    { Position=UDim2.fromOffset(40,5), Size=UDim2.new(1,-46,0,16),
      TextTruncate=Enum.TextTruncate.AtEnd })
lbl(Prof, "● online", 9, T.Accent, F.Med,
    { Position=UDim2.fromOffset(40,21), Size=UDim2.new(1,-46,0,12) })

-- ── CONTENT ───────────────────────────────────────────────────
local Content = new("Frame", {
    BackgroundTransparency=1, ClipsDescendants=true,
    Position=UDim2.fromOffset(SIDE, HDR),
    Size=UDim2.fromOffset(DW-SIDE, DH-HDR-FOOT),
}, Body)

-- ── FOOTER ────────────────────────────────────────────────────
local Footer = new("Frame", {
    BackgroundTransparency=1,
    Position=UDim2.new(0,0,1,-FOOT),
    Size=UDim2.new(1,0,0,FOOT),
}, Body)
local ftLine = new("Frame", { Size=UDim2.new(1,0,0,1) }, Footer)
bind(ftLine, "BackgroundColor3", "Line")
lbl(Footer, "haXLite v"..VERSION.."  ·  RightShift — скрыть / показать",
    9, T.Muted, F.Med, { Position=UDim2.fromOffset(12,0), Size=UDim2.fromOffset(400,FOOT) })
local FpsLbl = lbl(Footer, "FPS 60  ·  00:00", 9, T.Accent, F.Bold, {
    AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-12,0,0),
    Size=UDim2.fromOffset(160,FOOT), TextXAlignment=Enum.TextXAlignment.Right,
})

-- ── TOASTS ────────────────────────────────────────────────────
local ToastHost = new("Frame", {
    BackgroundTransparency=1,
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,12),
    Size=UDim2.fromOffset(260,0),
    AutomaticSize=Enum.AutomaticSize.Y,
}, Root)
do
    local l = vlist(ToastHost, 6)
    l.HorizontalAlignment = Enum.HorizontalAlignment.Right
end

local function Notify(title, msg, dur, col)
    dur = dur or 2.6
    local wrap = new("Frame", { BackgroundTransparency=1, Size=UDim2.fromOffset(260,50) }, ToastHost)
    local t    = new("Frame", { Position=UDim2.fromOffset(290,0), Size=UDim2.fromScale(1,1) }, wrap)
    bind(t, "BackgroundColor3", "Card"); corner(t, 10)
    stroke(t, T.Line, 1, 0.2)
    local bar = new("Frame", {
        Position=UDim2.fromOffset(0,10), Size=UDim2.new(0,3,1,-20),
        BackgroundColor3=col or T.Accent,
    }, t); corner(bar, 2)
    lbl(t, title, 11.5, T.Text, F.Bold,
        { Position=UDim2.fromOffset(14,7), Size=UDim2.new(1,-22,0,16),
          TextTruncate=Enum.TextTruncate.AtEnd })
    lbl(t, msg, 10, T.Muted, F.Reg,
        { Position=UDim2.fromOffset(14,25), Size=UDim2.new(1,-22,0,16),
          TextTruncate=Enum.TextTruncate.AtEnd })
    local prog = new("Frame", {
        AnchorPoint=Vector2.new(0,1), Position=UDim2.fromScale(0,1),
        Size=UDim2.new(1,0,0,2),
        BackgroundColor3=col or T.Accent, BackgroundTransparency=0.4,
    }, t)
    tw(t,    { Position=UDim2.fromOffset(0,0) }, 0.35, Enum.EasingStyle.Back)
    tw(prog, { Size=UDim2.new(0,0,0,2) },        dur,  Enum.EasingStyle.Linear)
    task.delay(dur, function()
        if not wrap.Parent then return end
        tw(t, { Position=UDim2.fromOffset(290,0) }, 0.25)
        task.wait(0.27); wrap:Destroy()
    end)
end

-- ── TOOLTIP ───────────────────────────────────────────────────
local TipF = new("Frame", {
    Visible=false, AutomaticSize=Enum.AutomaticSize.XY,
    Size=UDim2.fromOffset(0,0), AnchorPoint=Vector2.new(0.5,1), ZIndex=60,
}, Root)
bind(TipF, "BackgroundColor3", "Card"); corner(TipF, 9)
stroke(TipF, T.Accent, 1, 0.3); pad(TipF, 10,10,6,6)
local TipL = lbl(TipF, "", 10.5, T.Text, F.Med, {
    AutomaticSize=Enum.AutomaticSize.XY, Size=UDim2.fromOffset(0,0),
    TextWrapped=true, ZIndex=61,
})
do local c = Instance.new("UISizeConstraint"); c.MaxSize=Vector2.new(230,1000); c.Parent=TipL end

local tipId = 0
local function showTip(txt, pos)
    tipId = tipId + 1; local id = tipId
    TipL.Text = txt
    local vp = Camera.ViewportSize
    TipF.Position = UDim2.fromOffset(
        math.clamp(pos.X, 130, vp.X-130),
        math.max(pos.Y-16, 70))
    TipF.BackgroundTransparency = 1; TipL.TextTransparency = 1
    TipF.Visible = true
    tw(TipF, { BackgroundTransparency=0 }, 0.18)
    tw(TipL, { TextTransparency=0 }, 0.18)
    task.delay(2.6, function() if id == tipId then TipF.Visible = false end end)
end

local function attachTip(row, tip)
    if not tip or tip == "" then return end
    local hid, startP = 0, nil
    row.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1; local id = hid; startP = i.Position
            task.delay(0.5, function()
                if id == hid and row.Parent then showTip(tip, startP) end
            end)
        end
    end)
    row.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch
        and startP and (i.Position-startP).Magnitude > 10 then
            hid = hid + 1
        end
    end)
    row.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1
        end
    end)
end

-- ── RIPPLE ────────────────────────────────────────────────────
local function ripple(target, pos)
    local ab = target.AbsolutePosition
    local sc = math.max(Scale.Scale, 0.1)
    local d  = math.max(target.AbsoluteSize.X, target.AbsoluteSize.Y) / sc * 2.2
    local r  = new("Frame", {
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset((pos.X-ab.X)/sc, (pos.Y-ab.Y)/sc),
        Size=UDim2.fromOffset(0,0),
        BackgroundColor3=T.Accent,
        BackgroundTransparency=0.7, ZIndex=3,
    }, target)
    corner(r, UDim.new(0.5,0))
    tw(r, { Size=UDim2.fromOffset(d,d), BackgroundTransparency=1 }, 0.55)
    task.delay(0.6, function() r:Destroy() end)
end

-- ── DRAGGABLE ─────────────────────────────────────────────────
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

-- ═══════════════════════════════════════════════════════════════
-- COMPONENTS ENGINE
-- ═══════════════════════════════════════════════════════════════
local Sec = {}; Sec.__index = Sec
local allSections = {}
local tabs        = {}
local ActiveTab   = nil

local function hit(parent)
    return new("TextButton", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1), ZIndex=10,
    }, parent)
end

local function badge(row, icon)
    local b = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,8,0.5,0),
        Size=UDim2.fromOffset(24,24),
        BackgroundTransparency=0.82,
    }, row)
    bind(b, "BackgroundColor3", "Accent"); corner(b, 7)
    lbl(b, tostring(icon):sub(1,2), 10.5, T.Accent, F.Bold,
        { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })
    return b
end

function Sec:_row(h, name, tip)
    local row = new("Frame", { Size=UDim2.new(1,0,0,h), ClipsDescendants=true }, self.card)
    bind(row, "BackgroundColor3", "Elem"); corner(row, 9)
    local st = stroke(row, T.Line, 1, 0.45)
    row.MouseEnter:Connect(function() tw(st, { Transparency=0.05 }, 0.15) end)
    row.MouseLeave:Connect(function() tw(st, { Transparency=0.45 }, 0.2) end)
    attachTip(row, tip)
    local item = { row=row, key=string.lower(name or "") }
    table.insert(self.items, item)
    row.LayoutOrder = #self.items
    return row
end

function Sec:Toggle(o)
    local h   = o.Desc and 46 or 36
    local row = self:_row(h, o.Name, o.Tip)
    local bar = new("Frame", { AnchorPoint=Vector2.new(0,0.5), Position=UDim2.new(0,0,0.5,0), Size=UDim2.fromOffset(3,0) }, row)
    corner(bar, 2)
    badge(row, o.Icon or o.Name:sub(1,1):upper())
    lbl(row, o.Name, 12.5, T.Text, F.Semi, {
        Position=UDim2.fromOffset(40, o.Desc and 6 or 0),
        Size=UDim2.new(1,-90,0, o.Desc and 17 or h),
        TextTruncate=Enum.TextTruncate.AtEnd,
    })
    if o.Desc then
        lbl(row, o.Desc, 9.5, T.Muted, F.Reg, {
            Position=UDim2.fromOffset(40,24), Size=UDim2.new(1,-90,0,14),
            TextTruncate=Enum.TextTruncate.AtEnd,
        })
    end
    local track = new("Frame", {
        AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-10,0.5,0),
        Size=UDim2.fromOffset(40,21),
    }, row)
    corner(track, 11)
    local thumb = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5), Position=UDim2.new(0,3,0.5,0),
        Size=UDim2.fromOffset(15,15), BackgroundColor3=Color3.fromRGB(245,248,255),
    }, track); corner(thumb, 8)

    local state = o.Default == true
    local function paint(anim)
        local d = anim and 0.18 or 0
        tw(track, { BackgroundColor3 = state and T.Accent or T.Line }, d)
        tw(thumb, { Position = state and UDim2.new(0,22,0.5,0) or UDim2.new(0,3,0.5,0) }, d, Enum.EasingStyle.Back)
        tw(bar,   { Size=UDim2.fromOffset(3, state and 20 or 0), BackgroundColor3=T.Accent }, d)
    end
    paint(false)
    table.insert(refreshers, function() paint(true) end)

    local obj = { listeners={} }
    local function apply(v)
        v = v and true or false
        if v == state then return end
        state = v; paint(true)
        if o.Callback then o.Callback(state) end
    end
    obj.Set = apply; obj.Get = function() return state end

    local b = hit(row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end)
    b.Activated:Connect(function() apply(not state) end)
    return obj
end

function Sec:Slider(o)
    local min, max, step = o.Min, o.Max, o.Step or 1
    local val = o.Default or min
    local row = self:_row(50, o.Name, o.Tip)
    lbl(row, o.Name, 12, T.Text, F.Semi,
        { Position=UDim2.fromOffset(10,5), Size=UDim2.new(1,-90,0,18) })
    local vbox = new("Frame", {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-8,0,6),
        Size=UDim2.fromOffset(56,20), BackgroundTransparency=0.84,
    }, row)
    bind(vbox, "BackgroundColor3", "Accent"); corner(vbox, 6)
    local vl = lbl(vbox, "", 10.5, T.Accent, F.Bold,
        { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })
    local bar = new("Frame", { Position=UDim2.new(0,10,0,36), Size=UDim2.new(1,-20,0,5) }, row)
    bind(bar, "BackgroundColor3", "Line"); corner(bar, 3)
    local fill = new("Frame", { Size=UDim2.fromScale(0,1), BackgroundColor3=Color3.new(1,1,1) }, bar)
    corner(fill, 3); accentGrad(fill, 0)
    local knob = new("Frame", {
        AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0,0.5),
        Size=UDim2.fromOffset(15,15), BackgroundColor3=Color3.fromRGB(245,248,255),
    }, bar); corner(knob, 8); stroke(knob, T.Accent, 2, 0)

    local function render(anim)
        local r = (val-min) / (max-min)
        local d = anim and 0.06 or 0
        tw(fill, { Size=UDim2.fromScale(r,1) }, d)
        tw(knob, { Position=UDim2.fromScale(r,0.5) }, d)
        vl.Text = tostring(math.floor(val*100+0.5)/100) .. (o.Suffix or "")
    end
    render(false)

    local dragging = false
    local function setX(x)
        local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X,1), 0, 1)
        local v = min + (max-min)*r
        v = math.clamp(math.floor((v-min)/step+0.5)*step+min, min, max)
        if v ~= val then val=v; render(true); if o.Callback then o.Callback(val) end end
    end
    local area = new("TextButton", {
        BackgroundTransparency=1,
        Position=UDim2.new(0,0,0,22), Size=UDim2.new(1,0,0,28), ZIndex=10,
    }, row)
    area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true; self.page.ScrollingEnabled = false; setX(i.Position.X)
            tw(knob, { Size=UDim2.fromOffset(19,19) }, 0.12)
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false; self.page.ScrollingEnabled = true
                    tw(knob, { Size=UDim2.fromOffset(15,15) }, 0.12)
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then setX(i.Position.X) end
    end)
    return { Set=function(v) val=math.clamp(v,min,max); render(true) end, Get=function() return val end }
end

function Sec:Dropdown(o)
    local opts, cur = o.Options, o.Default or o.Options[1]
    local row = self:_row(38, o.Name, o.Tip)
    badge(row, o.Icon or "v")
    lbl(row, o.Name, 12.5, T.Text, F.Semi,
        { Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-150,0,38) })
    local btn = new("TextButton", {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-8,0,7),
        Size=UDim2.fromOffset(108,24), ZIndex=5,
    }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, T.Accent, 1, 0.55)
    local valL = lbl(btn, cur, 10.5, T.Accent, F.Bold,
        { Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-28,1,0), ZIndex=6,
          TextTruncate=Enum.TextTruncate.AtEnd })
    local arrow = lbl(btn, "v", 10, T.Accent, F.Bold,
        { AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-6,0.5,0),
          Size=UDim2.fromOffset(14,14), TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6 })
    local listF = new("Frame", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(8,42),
        Size=UDim2.new(1,-16,0,#opts*28),
    }, row)
    vlist(listF, 2)
    local optBtns = {}
    local open = false
    local fullH = 38 + #opts*28 + 8
    local function paintDrop()
        for name, b in pairs(optBtns) do
            local on = (name == cur)
            tw(b.l, { TextColor3 = on and T.Accent or T.Text }, 0.15)
            tw(b.f, { BackgroundTransparency = on and 0.85 or 1 }, 0.15)
        end
        valL.Text = cur
    end
    for _, name in ipairs(opts) do
        local f = new("TextButton", {
            Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, ZIndex=5,
        }, listF)
        bind(f, "BackgroundColor3", "Accent"); corner(f, 6)
        local l = lbl(f, name, 11, T.Text, F.Med,
            { Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-10,1,0), ZIndex=6 })
        optBtns[name] = { f=f, l=l }
        f.Activated:Connect(function()
            cur = name; paintDrop(); open = false
            tw(row,   { Size=UDim2.new(1,0,0,38) }, 0.22)
            tw(arrow, { Rotation=0 }, 0.2)
            if o.Callback then o.Callback(cur) end
        end)
    end
    paintDrop()
    btn.Activated:Connect(function()
        open = not open
        tw(row,   { Size=UDim2.new(1,0,0, open and fullH or 38) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end)
    return { Get=function() return cur end }
end

function Sec:Segment(o)
    local opts, idx = o.Options, 1
    for i, v in ipairs(opts) do if v == o.Default then idx = i end end
    local row = self:_row(56, o.Name, o.Tip)
    lbl(row, o.Name, 12, T.Text, F.Semi,
        { Position=UDim2.fromOffset(10,4), Size=UDim2.new(1,-20,0,18) })
    local track = new("Frame", {
        Position=UDim2.new(0,8,0,25), Size=UDim2.new(1,-16,0,25),
    }, row)
    bind(track, "BackgroundColor3", "Panel"); corner(track, 8)
    local n    = #opts
    local pill = new("Frame", {
        Size=UDim2.new(1/n,-4,1,-4),
        Position=UDim2.new((idx-1)/n,2,0,2),
        BackgroundTransparency=0.78,
    }, track)
    bind(pill, "BackgroundColor3", "Accent"); corner(pill, 6)
    stroke(pill, T.Accent, 1, 0.4)
    local labels = {}
    for i, name in ipairs(opts) do
        local b = new("TextButton", {
            BackgroundTransparency=1,
            Position=UDim2.fromScale((i-1)/n, 0),
            Size=UDim2.fromScale(1/n, 1), ZIndex=5,
        }, track)
        labels[i] = lbl(b, name, 10.5, T.Muted, F.Bold,
            { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6 })
        b.Activated:Connect(function()
            idx = i
            tw(pill, { Position=UDim2.new((i-1)/n,2,0,2) }, 0.22, Enum.EasingStyle.Back)
            for j, l in ipairs(labels) do
                tw(l, { TextColor3 = (j==idx) and T.Accent or T.Muted }, 0.15)
            end
            if o.Callback then o.Callback(name) end
        end)
    end
    local function paintSeg()
        for j, l in ipairs(labels) do
            tw(l, { TextColor3 = (j==idx) and T.Accent or T.Muted }, 0.2)
        end
    end
    paintSeg(); table.insert(refreshers, paintSeg)
    return { Get=function() return opts[idx] end }
end

function Sec:ColorPicker(o)
    local h, s, v = Color3.toHSV(o.Default or T.Accent)
    local row = self:_row(104, o.Name, o.Tip)
    lbl(row, o.Name, 12, T.Text, F.Semi,
        { Position=UDim2.fromOffset(10,5), Size=UDim2.new(1,-130,0,18) })
    local sw = new("Frame", {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-8,0,4),
        Size=UDim2.fromOffset(28,28),
    }, row); corner(sw, 8); stroke(sw, T.Line, 1, 0.2)
    local hexL = lbl(row, "", 10, T.Muted, F.Bold, {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-44,0,6),
        Size=UDim2.fromOffset(70,16), TextXAlignment=Enum.TextXAlignment.Right,
    })
    local grads, knobs = {}, {}
    local rainbow = {}
    for i = 0, 6 do
        table.insert(rainbow, ColorSequenceKeypoint.new(i/6, Color3.fromHSV(i/6*0.999,1,1)))
    end
    local function renderCP()
        local c = Color3.fromHSV(math.clamp(h,0,0.999), s, v)
        sw.BackgroundColor3 = c
        hexL.Text = string.format("#%02X%02X%02X",
            math.floor(c.R*255+0.5), math.floor(c.G*255+0.5), math.floor(c.B*255+0.5))
        if grads[1] then grads[1].Color = ColorSequence.new(rainbow) end
        if grads[2] then grads[2].Color = ColorSequence.new(
            Color3.fromHSV(math.clamp(h,0,0.999),0,v),
            Color3.fromHSV(math.clamp(h,0,0.999),1,v)) end
        if grads[3] then grads[3].Color = ColorSequence.new(
            Color3.new(0,0,0), Color3.fromHSV(math.clamp(h,0,0.999),s,1)) end
        if knobs[1] then knobs[1].Position = UDim2.fromScale(h,0.5) end
        if knobs[2] then knobs[2].Position = UDim2.fromScale(s,0.5) end
        if knobs[3] then knobs[3].Position = UDim2.fromScale(v,0.5) end
        return c
    end
    for i = 1, 3 do
        local y    = 32+(i-1)*22
        local names = {"H","S","V"}
        lbl(row, names[i], 9.5, T.Muted, F.Bold,
            { Position=UDim2.fromOffset(10,y-4), Size=UDim2.fromOffset(14,16) })
        local bar = new("Frame", {
            Position=UDim2.new(0,28,0,y), Size=UDim2.new(1,-40,0,8),
            BackgroundColor3=Color3.new(1,1,1),
        }, row); corner(bar, 4)
        local g = Instance.new("UIGradient"); g.Parent=bar; grads[i]=g
        local knob = new("Frame", {
            AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0,0.5),
            Size=UDim2.fromOffset(14,14), BackgroundColor3=Color3.fromRGB(245,248,255), ZIndex=4,
        }, bar); corner(knob, 7); stroke(knob, T.Accent, 2, 0); knobs[i]=knob
        local area = new("TextButton", {
            BackgroundTransparency=1,
            Position=UDim2.new(0,28,0,y-8), Size=UDim2.new(1,-40,0,24), ZIndex=10,
        }, row)
        local dragging = false
        local function setR(x)
            local r = math.clamp((x-bar.AbsolutePosition.X)/math.max(bar.AbsoluteSize.X,1),0,1)
            if i==1 then h=r elseif i==2 then s=r else v=r end
            local c = renderCP(); if o.Callback then o.Callback(c) end
        end
        area.InputBegan:Connect(function(inp)
            if isPress(inp) then
                dragging=true; self.page.ScrollingEnabled=false; setR(inp.Position.X)
                inp.Changed:Connect(function()
                    if inp.UserInputState==Enum.UserInputState.End then
                        dragging=false; self.page.ScrollingEnabled=true
                    end
                end)
            end
        end)
        UIS.InputChanged:Connect(function(inp)
            if dragging and isMove(inp) then setR(inp.Position.X) end
        end)
    end
    renderCP()
    return { Get=function() return Color3.fromHSV(math.clamp(h,0,0.999),s,v) end }
end

function Sec:MultiSelect(o)
    local opts, sel = o.Options, {}
    for _, v in ipairs(o.Default or {}) do sel[v] = true end
    local row = self:_row(38, o.Name, o.Tip)
    badge(row, o.Icon or "MS")
    lbl(row, o.Name, 12.5, T.Text, F.Semi,
        { Position=UDim2.fromOffset(40,0), Size=UDim2.new(1,-165,0,38),
          TextTruncate=Enum.TextTruncate.AtEnd })
    local btn = new("TextButton", {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-8,0,7),
        Size=UDim2.fromOffset(114,24), ZIndex=5,
    }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, T.Accent, 1, 0.55)
    local valL = lbl(btn, "0 выбрано", 10.5, T.Accent, F.Bold,
        { Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-28,1,0), ZIndex=6 })
    local arrow = lbl(btn, "v", 10, T.Accent, F.Bold,
        { AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-6,0.5,0),
          Size=UDim2.fromOffset(14,14), TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6 })
    local listF = new("Frame", {
        BackgroundTransparency=1,
        Position=UDim2.fromOffset(8,42),
        Size=UDim2.new(1,-16,0,#opts*28),
    }, row); vlist(listF, 2)
    local fills = {}
    local function paintMS()
        local n = 0
        for name, f in pairs(fills) do
            local on = sel[name] == true; if on then n=n+1 end
            tw(f.fill, { BackgroundTransparency = on and 0 or 1 }, 0.15)
            tw(f.lbl,  { TextColor3 = on and T.Accent or T.Text }, 0.15)
        end
        valL.Text = n.." выбрано"
    end
    for _, name in ipairs(opts) do
        local f = new("TextButton", {
            Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, ZIndex=5,
        }, listF)
        local l = lbl(f, name, 11, T.Text, F.Med,
            { Position=UDim2.fromOffset(10,0), Size=UDim2.new(1,-40,1,0), ZIndex=6 })
        local cb   = new("Frame", {
            AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-8,0.5,0),
            Size=UDim2.fromOffset(15,15), BackgroundTransparency=1, ZIndex=6,
        }, f); corner(cb, 5); stroke(cb, T.Accent, 1.5, 0.1)
        local fill = new("Frame", {
            AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0.5,0.5),
            Size=UDim2.fromOffset(7,7), BackgroundTransparency=1, ZIndex=7,
        }, cb); bind(fill, "BackgroundColor3", "Accent"); corner(fill, 3)
        fills[name] = { fill=fill, lbl=l }
        f.Activated:Connect(function()
            sel[name] = (not sel[name]) or nil
            paintMS(); if o.Callback then o.Callback(sel) end
        end)
    end
    paintMS()
    local open, fullH = false, 38+#opts*28+8
    btn.Activated:Connect(function()
        open = not open
        tw(row,   { Size=UDim2.new(1,0,0, open and fullH or 38) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end)
    return { Get=function() return sel end }
end

function Sec:Info(k, v)
    local row = new("Frame", { BackgroundTransparency=1, Size=UDim2.new(1,0,0,22) }, self.card)
    table.insert(self.items, { row=row, key=string.lower(k.." "..v) })
    row.LayoutOrder = #self.items
    lbl(row, k, 10.5, T.Muted, F.Semi,
        { Position=UDim2.fromOffset(4,0), Size=UDim2.new(0.45,0,1,0) })
    local val = lbl(row, v, 11, T.Text, F.Bold, {
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-4,0,0),
        Size=UDim2.new(0.55,0,1,0), TextXAlignment=Enum.TextXAlignment.Right,
    })
    return val
end

function Sec:Label(txt)
    local l = lbl(self.card, txt, 10, T.Muted, F.Reg, {
        Size=UDim2.new(1,0,0,0), AutomaticSize=Enum.AutomaticSize.Y,
        TextWrapped=true,
    })
    l.LayoutOrder = #self.items + 1
    return l
end

function Sec:Button(o)
    local row = self:_row(34, o.Name, o.Tip)
    local col = o.Color or T.Accent
    lbl(row, o.Name, 12, col, F.Bold,
        { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })
    local b = hit(row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end)
    b.Activated:Connect(function()
        row.BackgroundTransparency = 0.5
        tw(row, { BackgroundTransparency=0 }, 0.35)
        if o.Callback then o.Callback() end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- TAB ENGINE
-- ═══════════════════════════════════════════════════════════════
local function selectTab(t, instant)
    if ActiveTab == t then return end
    ActiveTab = t
    for _, x in ipairs(tabs) do
        local on = (x == t)
        x.page.Visible = on
        tw(x.btn, { BackgroundTransparency = on and 0.86 or 1 }, 0.2)
        tw(x.ind, { Size=UDim2.fromOffset(3, on and 18 or 0) }, 0.2)
        tw(x.lbl, { TextColor3 = on and T.Accent or T.Muted }, 0.2)
        tw(x.ico, { BackgroundTransparency = on and 0.75 or 0.92 }, 0.2)
    end
    if not instant then
        t.page.Position = UDim2.fromOffset(0, 14)
        tw(t.page, { Position=UDim2.fromOffset(0,0) }, 0.35)
    end
end

local function Tab(name, icon)
    -- поиск существующей вкладки по имени
    for _, t in ipairs(tabs) do
        if t.name == name then return t end
    end

    local page = new("Frame", {
        BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Visible=false,
    }, Content)

    local function column(xScale, xOff, padL, padR)
        local sc = new("ScrollingFrame", {
            BackgroundTransparency=1,
            Position=UDim2.new(xScale, xOff, 0, 0),
            Size=UDim2.new(0.5, -5, 1, 0),
            ScrollBarThickness=3,
            CanvasSize=UDim2.new(),
            AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollingDirection=Enum.ScrollingDirection.Y,
            ScrollBarImageTransparency=0.2,
            ElasticBehavior=Enum.ElasticBehavior.Always,
        }, page)
        bind(sc, "ScrollBarImageColor3", "Accent")
        pad(sc, padL, padR, 10, 18); vlist(sc, 10)
        return sc
    end
    local left  = column(0,   0,  10, 8)
    local right = column(0.5, 5,  8, 12)

    local btn = new("TextButton", {
        Size=UDim2.new(1,0,0,34),
        BackgroundTransparency=1,
        LayoutOrder=#tabs+1,
    }, TabList)
    bind(btn, "BackgroundColor3", "Accent"); corner(btn, 9)
    btn.ClipsDescendants = true
    btn.InputBegan:Connect(function(i)
        if isPress(i) then ripple(btn, i.Position) end
    end)

    local ind = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,0,0.5,0),
        Size=UDim2.fromOffset(3,0),
    }, btn)
    bind(ind, "BackgroundColor3", "Accent"); corner(ind, 2)

    local ico = new("Frame", {
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,9,0.5,0),
        Size=UDim2.fromOffset(22,22),
        BackgroundTransparency=0.92,
    }, btn)
    bind(ico, "BackgroundColor3", "Accent"); corner(ico, 7)
    lbl(ico, tostring(icon):sub(1,2), 10, T.Accent, F.Bold,
        { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })

    local lblEl = lbl(btn, name, 12, T.Muted, F.Semi,
        { Position=UDim2.fromOffset(38,0), Size=UDim2.new(1,-44,1,0) })

    local t = {
        name=name, page=page, btn=btn, ind=ind, lbl=lblEl, ico=ico, sections={},
    }
    function t:Section(title, side)
        local col = (side == "Right") and right or left
        local card = new("CanvasGroup", {
            Size=UDim2.new(1,0,0,0), AutomaticSize=Enum.AutomaticSize.Y,
        }, col)
        bind(card, "BackgroundColor3", "Card"); corner(card, 12)
        stroke(card, T.Line, 1, 0.3)
        pad(card, 8,8,8,10); vlist(card, 6)
        -- заголовок секции
        local head = new("Frame", {
            BackgroundTransparency=1, Size=UDim2.new(1,0,0,20), LayoutOrder=0,
        }, card)
        local dot = new("Frame", {
            AnchorPoint=Vector2.new(0,0.5), Position=UDim2.new(0,4,0.5,0),
            Size=UDim2.fromOffset(6,6),
        }, head)
        bind(dot, "BackgroundColor3", "Accent"); corner(dot, 3)
        lbl(head, string.upper(title), 10.5, T.Accent, F.Bold,
            { Position=UDim2.fromOffset(16,0), Size=UDim2.new(1,-16,1,0) })
        local s = setmetatable({ card=card, page=col, items={}, tab=t }, Sec)
        table.insert(allSections, s)
        table.insert(t.sections, s)
        return s
    end

    btn.Activated:Connect(function() selectTab(t) end)
    table.insert(tabs, t)
    return t
end

-- поиск
local function applySearch(q)
    q = string.lower(q or "")
    for _, s in ipairs(allSections) do
        local any = false
        for _, it in ipairs(s.items) do
            local m = (q == "") or string.find(it.key, q, 1, true) ~= nil
            it.row.Visible = m
            if m then any = true end
        end
        s.card.Visible = (q == "") or any
    end
end
SearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    applySearch(SearchInput.Text)
end)

-- ═══════════════════════════════════════════════════════════════
-- СИСТЕМНЫЕ ВКЛАДКИ
-- ═══════════════════════════════════════════════════════════════
local tFav = Tab("Favorites", "F")
do
    local s = tFav:Section("Избранное", "Left")
    s:Label("Нажми ◆ рядом с тумблером — он появится здесь.")
    local info = tFav:Section("Как использовать", "Right")
    info:Label("• ◆ у тумблера — добавить/убрать\n• Удержи 0.5с — подсказка\n• Состояние синхронизируется")
end

local tCfg = Tab("Config", "C")
do
    local a = tCfg:Section("Themes", "Left")
    for _, name in ipairs(ThemeOrder) do
        local th = Themes[name]
        a:Button({
            Name = name,
            Callback = function()
                applyTheme(name)
                Notify("Тема", name, 2)
            end,
        })
    end
    local b = tCfg:Section("Interface", "Left")
    b:Slider({ Name="UI Scale", Min=70, Max=130, Step=5, Default=100, Suffix="%",
        Callback=function(v) userScale=v/100; layout() end })
    local d = tCfg:Section("About", "Right")
    d:Info("Версия",   "v"..VERSION)
    d:Info("Platform", "Delta · Android")
    d:Button({ Name="Unload", Color=C(255,80,96), Callback=function()
        Notify("haXLite","Выгрузка...",1)
        task.delay(0.8, function() Root:Destroy(); _G.__haXLite_running=nil end)
    end })
end

-- ═══════════════════════════════════════════════════════════════
-- ORB + СВОРАЧИВАНИЕ
-- ═══════════════════════════════════════════════════════════════
local Orb = new("Frame", {
    Visible=false, Position=UDim2.fromOffset(24,90),
    Size=UDim2.fromOffset(46,46), BackgroundColor3=Color3.new(1,1,1),
}, Root)
corner(Orb, UDim.new(0.5,0)); accentGrad(Orb, 45)
lbl(Orb, "hX", 15, Color3.new(1,1,1), F.Bold,
    { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })

local isOpen = true
local function setOpen(v)
    isOpen = v
    if v then
        Orb.Visible=false; Main.Visible=true
        Body.Position = UDim2.fromOffset(0,18)
        tw(Body, { Position=UDim2.fromOffset(0,0) }, 0.4, Enum.EasingStyle.Back)
    else
        Main.Visible=false; Orb.Visible=true
        Orb.Size = UDim2.fromOffset(10,10)
        tw(Orb, { Size=UDim2.fromOffset(46,46) }, 0.35, Enum.EasingStyle.Back)
    end
end

draggable(Orb, Orb, function() setOpen(true) end)
draggable(Header, Main)
MinBtn.Activated:Connect(function() setOpen(false) end)
CloseBtn.Activated:Connect(function()
    _G.__haXLite_running = nil; Root:Destroy()
end)
UIS.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightShift then
        setOpen(not isOpen)
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- FPS / TIME TICK
-- ═══════════════════════════════════════════════════════════════
local acc, frames = 0, 0
local tickConn
tickConn = RunService.RenderStepped:Connect(function(dt)
    if not Root.Parent then tickConn:Disconnect(); return end
    StrokeGrad.Rotation = (os.clock()*45) % 360
    acc = acc + dt; frames = frames + 1
    if acc >= 0.5 then
        FpsLbl.Text = string.format("FPS %d  ·  %s",
            math.floor(frames/acc+0.5), os.date("%H:%M"))
        acc, frames = 0, 0
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- __lib  — публичный API для модулей
-- ═══════════════════════════════════════════════════════════════
local __lib = {
    Tab      = Tab,
    Notify   = Notify,
    SetTheme = applyTheme,
    GetTheme = function() return CurrentTheme end,
    _hax     = _hax,
    _C       = C,
    _Theme   = T,
    _F       = F,
    _new     = new,
    _tw      = tw,
    _corner  = corner,
    _stroke  = stroke,
    _pad     = pad,
    _bind    = bind,
    _accentGrad = accentGrad,
    Destroy  = function()
        _G.__haXLite_running = nil
        Root:Destroy()
    end,
}
_G.__haXLite_lib = __lib

-- ═══════════════════════════════════════════════════════════════
-- MODULE LOADER
-- ═══════════════════════════════════════════════════════════════
local loadedCount = 0

local function loadModule(name)
    local url = RAW_BASE .. name .. ".lua"
    local ok, err = pcall(function()
        local src = game:HttpGet(url, true)
        if not src or src == "" then
            error("пустой ответ от сервера")
        end
        local fn, lerr = loadstring(src)
        if not fn then
            error("parse error: " .. tostring(lerr))
        end
        fn(__lib)
    end)
    if ok then
        loadedCount = loadedCount + 1
        warn("[haXLite] ✓ " .. name)
    else
        warn("[haXLite] ✗ " .. name .. ": " .. tostring(err))
        Notify("❌ " .. name, tostring(err):sub(1, 72), 7, C(255, 80, 96))
    end
end

-- ═══════════════════════════════════════════════════════════════
-- SPLASH + ЗАГРУЗКА
-- ═══════════════════════════════════════════════════════════════
local Splash = new("CanvasGroup", {
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(300,160),
    GroupTransparency=1, ZIndex=100,
}, Root)
bind(Splash, "BackgroundColor3", "Bg"); corner(Splash, 16)
local spSt = stroke(Splash, T.Accent, 1.5, 0.1)
local spGrad = Instance.new("UIGradient")
spGrad.Color = ColorSequence.new(T.Accent, T.Accent2); spGrad.Parent = spSt

local spLogo = new("Frame", {
    AnchorPoint=Vector2.new(0.5,0),
    Position=UDim2.new(0.5,0,0,18),
    Size=UDim2.fromOffset(46,46),
}, Splash); corner(spLogo, 13); accentGrad(spLogo, 45)
lbl(spLogo, "hX", 18, Color3.new(1,1,1), F.Bold,
    { Size=UDim2.fromScale(1,1), TextXAlignment=Enum.TextXAlignment.Center })
TweenService:Create(spLogo, TweenInfo.new(0.7,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
    { Size=UDim2.fromOffset(52,52) }):Play()

lbl(Splash, "haXLite", 16, T.Text, F.Bold,
    { Position=UDim2.fromOffset(0,76), Size=UDim2.new(1,0,0,20),
      TextXAlignment=Enum.TextXAlignment.Center })
local spStatus = lbl(Splash, "Инициализация...", 10, T.Muted, F.Med, {
    Position=UDim2.fromOffset(0,100), Size=UDim2.new(1,0,0,14),
    TextXAlignment=Enum.TextXAlignment.Center,
})
local spBar = new("Frame", {
    AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,0,128),
    Size=UDim2.fromOffset(220,5),
}, Splash)
bind(spBar, "BackgroundColor3", "Line"); corner(spBar, 3)
local spFill = new("Frame", {
    Size=UDim2.fromScale(0,1), BackgroundColor3=Color3.new(1,1,1),
}, spBar); corner(spFill, 3); accentGrad(spFill, 0)

task.spawn(function()
    tw(Splash, { GroupTransparency=0 }, 0.35)
    task.wait(0.4)

    local total = #MODULES
    for i, name in ipairs(MODULES) do
        spStatus.Text = "Загрузка " .. name .. ".lua..."
        loadModule(name)
        tw(spFill, { Size=UDim2.fromScale(i/total, 1) }, 0.25)
        task.wait(0.08)
    end

    spStatus.Text = string.format("Готово (%d/%d модулей)", loadedCount, total)
    tw(spFill, { Size=UDim2.fromScale(1,1) }, 0.2)
    task.wait(0.5)

    tw(Splash, { GroupTransparency=1 }, 0.3)
    task.wait(0.35)
    pcall(function() Splash:Destroy() end)

    -- выбираем первую контентную вкладку
    local chosen = nil
    for _, t in ipairs(tabs) do
        if t ~= tFav and t ~= tCfg then chosen = t; break end
    end
    -- если модули не загрузились — открываем Config
    selectTab(chosen or tCfg, true)
    setOpen(true)

    Notify("haXLite v"..VERSION,
        string.format("Загружено %d/%d модулей", loadedCount, total), 3)
end)

return __lib
