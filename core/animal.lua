--[[
╔══════════════════════════════════════════════════════════════╗
║  FERAL Animal Survival — Custom GUI Hub v8                   ║
║  Language : Luau (Roblox Script)                             ║
║  Target   : [KANGAROO🦘] FERAL 🐺 Animal Survival            ║
║             Elasmonian Games · PlaceID 108901361810209        ║
║  Executor : Delta / Arceus X / Xeno / Trigon  (Android/iOS)  ║
║  Build    : 2026-12-07                                       ║
╠══════════════════════════════════════════════════════════════╣
║  v7 → v8 FIXES (критические):                               ║
║  · ESP Players — работал, улучшен (расстояние + HP)         ║
║  · KillAura — переписан: FindFirstChild рекурсивный,        ║
║               RemoteEvent scan расширен, tool:Activate()     ║
║  · InfStamina — поиск по 10+ именам значений + атрибуты     ║
║  · AutoEat/Drink — fireProximityPrompt через pcall+repeat   ║
║  · SpeedBoost — WalkSpeed + BodyVelocity fallback           ║
║  · AutoHeal — прямое изменение + промпты                     ║
║  · Noclip — RunService Stepped (не Heartbeat)               ║
║  · TeleportAmber — ищет по тегам коллекции тоже             ║
║  · UI — glassmorphism v8, новые анимации, мобильная          ║
║         клавиатура скрыта, кнопки крупнее                    ║
╚══════════════════════════════════════════════════════════════╝
]]

-- ============================================================
-- GUARD
-- ============================================================
if getgenv then
    if getgenv().FERAL_V8_LOADED then
        if getgenv().FERAL_V8_UNLOAD then pcall(getgenv().FERAL_V8_UNLOAD) end
    end
    for _, v in ipairs({"V7","V6","V5"}) do
        if getgenv()["FERAL_"..v.."_LOADED"] then
            if getgenv()["FERAL_"..v.."_UNLOAD"] then
                pcall(getgenv()["FERAL_"..v.."_UNLOAD"])
            end
            getgenv()["FERAL_"..v.."_LOADED"] = false
        end
    end
    getgenv().FERAL_V8_LOADED = true
end

-- ============================================================
-- 0. SERVICES
-- ============================================================
local Players        = game:GetService("Players")
local UserInputSvc   = game:GetService("UserInputService")
local TweenService   = game:GetService("TweenService")
local RunService     = game:GetService("RunService")
local Lighting       = game:GetService("Lighting")
local Workspace      = game:GetService("Workspace")
local CoreGui        = game:GetService("CoreGui")
local SoundService   = game:GetService("SoundService")
local CollectionSvc  = game:GetService("CollectionService")

local LP          = Players.LocalPlayer
local PlayerGui   = LP:WaitForChild("PlayerGui")
local Camera      = Workspace.CurrentCamera

-- ============================================================
-- 1. THEME v8 — Obsidian + Neon Amber
-- ============================================================
local T = {
    Bg         = Color3.fromRGB(6,   7,  12),
    Surface    = Color3.fromRGB(14,  15,  22),
    SurfaceHi  = Color3.fromRGB(22,  24,  36),
    SurfaceHov = Color3.fromRGB(32,  34,  52),
    Accent     = Color3.fromRGB(255, 170,   0),
    AccentDim  = Color3.fromRGB(160,  85,   0),
    AccentGlow = Color3.fromRGB(255, 220, 100),
    AccentSoft = Color3.fromRGB(255, 190,  60),
    Text       = Color3.fromRGB(240, 240, 248),
    TextDim    = Color3.fromRGB( 90,  92, 115),
    TextSub    = Color3.fromRGB(150, 152, 175),
    Stroke     = Color3.fromRGB(32,  34,  52),
    StrokeHi   = Color3.fromRGB(60,  64,  95),
    Success    = Color3.fromRGB( 0,  210, 110),
    Warning    = Color3.fromRGB(255, 180,   0),
    Danger     = Color3.fromRGB(255,  55,  55),
    Staff      = Color3.fromRGB(240,  60, 220),
    Blue       = Color3.fromRGB( 80, 160, 255),
    ESPPlayer  = Color3.fromRGB( 0,  230, 120),
    ESPNpc     = Color3.fromRGB(255,  65,  65),
    ESPCarcass = Color3.fromRGB(230, 220,  50),
    ESPAmber   = Color3.fromRGB(255, 160,  10),
}

-- ============================================================
-- 2. STATE
-- ============================================================
local State = {
    -- Combat
    KillAura        = false,
    KillAuraRange   = 20,
    HitboxExpander  = false,
    BiteReach       = false,
    -- Survival
    InfStamina      = false,
    AutoEat         = false,
    AutoDrink       = false,
    AutoHunt        = false,
    AutoRevive      = false,
    AutoSprint      = false,
    AutoHeal        = false,
    AutoHealThresh  = 40,
    -- Farm
    AutoAmber       = false,
    AutoQuest       = false,
    AutoClaim       = false,
    TeleportAmber   = false,
    -- ESP
    PlayerESP       = false,
    NpcESP          = false,
    CarcassESP      = false,
    AmberESP        = false,
    ShowDist        = true,
    ShowHealth      = true,
    -- Visual
    AlwaysDay       = false,
    NoFog           = false,
    Fullbright      = false,
    Noclip          = false,
    -- Movement
    SpeedBoost      = false,
    SpeedMult       = 1.5,
    FlyMode         = false,
    -- Security
    StaffDetect     = true,
}

-- ============================================================
-- 3. CONNECTION SYSTEM
-- ============================================================
local Conns = {}
local function Conn(sig, fn)
    local ok, c = pcall(function() return sig:Connect(fn) end)
    if ok and c then table.insert(Conns, c) end
    return ok and c or nil
end
local function DisconnectAll()
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    table.clear(Conns)
end

-- ============================================================
-- 4. UI HELPERS
-- ============================================================
local function uiCorner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 10)
    c.Parent = p
    return c
end

local function uiStroke(p, col, th, tr)
    local s = Instance.new("UIStroke")
    s.Color        = col or T.Stroke
    s.Thickness    = th  or 1
    s.Transparency = tr  or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent       = p
    return s
end

local function uiPad(p, t, b, l, r)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop    = UDim.new(0, t or 0)
    pad.PaddingBottom = UDim.new(0, b or 0)
    pad.PaddingLeft   = UDim.new(0, l or 0)
    pad.PaddingRight  = UDim.new(0, r or 0)
    pad.Parent = p
    return pad
end

local function uiGrad(p, c1, c2, rot)
    local old = p:FindFirstChildWhichIsA("UIGradient")
    if old then old:Destroy() end
    local g = Instance.new("UIGradient")
    g.Color    = ColorSequence.new(c1, c2)
    g.Rotation = rot or 90
    g.Parent   = p
    return g
end

local function tw(inst, props, dur, style, dir)
    if not inst or not inst.Parent then return end
    pcall(function()
        local ti = TweenInfo.new(
            dur   or 0.2,
            style or Enum.EasingStyle.Quad,
            dir   or Enum.EasingDirection.Out
        )
        TweenService:Create(inst, ti, props):Play()
    end)
end
local tween = tw

local function mkLabel(parent, text, sz, font, color, xalign, yalign)
    local l = Instance.new("TextLabel")
    l.Text               = text or ""
    l.TextSize           = sz   or 13
    l.Font               = font or Enum.Font.GothamMedium
    l.TextColor3         = color or T.Text
    l.BackgroundTransparency = 1
    l.TextXAlignment     = xalign or Enum.TextXAlignment.Left
    l.TextYAlignment     = yalign or Enum.TextYAlignment.Center
    l.TextWrapped        = false
    l.TextTruncate       = Enum.TextTruncate.AtEnd
    l.Parent             = parent
    return l
end

local function mkBtn(parent, text, sz, font, bgCol, txtCol)
    local b = Instance.new("TextButton")
    b.Text               = text or ""
    b.TextSize           = sz   or 13
    b.Font               = font or Enum.Font.GothamMedium
    b.BackgroundColor3   = bgCol  or T.SurfaceHi
    b.TextColor3         = txtCol or T.Text
    b.BorderSizePixel    = 0
    b.Parent             = parent
    return b
end

-- ============================================================
-- 5. ROOT GUI
-- ============================================================
pcall(function()
    for _, name in ipairs({"FERAL_V8","FERAL_V7","FERAL_V6"}) do
        local old = CoreGui:FindFirstChild(name)
        if old then old:Destroy() end
        local old2 = PlayerGui:FindFirstChild(name)
        if old2 then old2:Destroy() end
    end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name           = "FERAL_V8"
ScreenGui.ResetOnSpawn   = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder   = 9999
ScreenGui.IgnoreGuiInset = true

local guiProtected = false
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(ScreenGui); guiProtected = true end
end)
pcall(function()
    if not guiProtected and protect_gui then protect_gui(ScreenGui); guiProtected = true end
end)
ScreenGui.Parent = guiProtected and CoreGui or PlayerGui

-- ============================================================
-- 6. BLUR
-- ============================================================
local Blur = Instance.new("BlurEffect")
Blur.Size   = 0
Blur.Parent = Lighting

local function setBlur(on)
    tw(Blur, {Size = on and 8 or 0}, 0.35)
end

-- ============================================================
-- 7. MAIN WINDOW (mobile-first: 460×510)
-- ============================================================
local W_FULL = UDim2.new(0, 460, 0, 510)
local W_MINI = UDim2.new(0, 460, 0,  54)
local isMinimized = false
local isClosed    = false

local MainFrame = Instance.new("Frame")
MainFrame.Name                   = "MainFrame"
MainFrame.Size                   = UDim2.new(0, 0, 0, 0)
MainFrame.Position               = UDim2.new(0.5, -230, 0.5, -255)
MainFrame.BackgroundColor3       = T.Bg
MainFrame.BackgroundTransparency = 0.04
MainFrame.BorderSizePixel        = 0
MainFrame.Active                 = true
MainFrame.Draggable              = true
MainFrame.Parent                 = ScreenGui
uiCorner(MainFrame, 20)

-- Outer glow stroke
local outerStroke = uiStroke(MainFrame, T.StrokeHi, 1, 0.0)

-- Glass inner shimmer
local GlassInner = Instance.new("Frame")
GlassInner.Size               = UDim2.new(1, -2, 1, -2)
GlassInner.Position           = UDim2.new(0, 1, 0, 1)
GlassInner.BackgroundColor3   = Color3.new(1, 1, 1)
GlassInner.BackgroundTransparency = 0.96
GlassInner.BorderSizePixel    = 0
GlassInner.ZIndex             = 0
GlassInner.Parent             = MainFrame
uiCorner(GlassInner, 19)

-- Shadow
local ShadowFrame = Instance.new("Frame")
ShadowFrame.Size               = UDim2.new(1, 50, 1, 50)
ShadowFrame.Position           = UDim2.new(0, -25, 0, -25)
ShadowFrame.BackgroundColor3   = Color3.new(0, 0, 0)
ShadowFrame.BackgroundTransparency = 0.60
ShadowFrame.BorderSizePixel    = 0
ShadowFrame.ZIndex             = -1
ShadowFrame.Parent             = MainFrame
uiCorner(ShadowFrame, 28)

-- ============================================================
-- 8. TITLE BAR
-- ============================================================
local TitleBar = Instance.new("Frame")
TitleBar.Size                   = UDim2.new(1, 0, 0, 54)
TitleBar.BackgroundColor3       = T.Surface
TitleBar.BackgroundTransparency = 0.05
TitleBar.BorderSizePixel        = 0
TitleBar.Parent                 = MainFrame
uiCorner(TitleBar, 20)
uiGrad(TitleBar, T.SurfaceHi, T.Surface, 90)

-- Bottom fill to cover rounded bottom corners of titlebar
local TitleFix = Instance.new("Frame")
TitleFix.Size               = UDim2.new(1, 0, 0, 22)
TitleFix.Position           = UDim2.new(0, 0, 1, -22)
TitleFix.BackgroundColor3   = T.Surface
TitleFix.BackgroundTransparency = 0.05
TitleFix.BorderSizePixel    = 0
TitleFix.Parent             = TitleBar

-- Accent line bottom of titlebar
local AccentLine = Instance.new("Frame")
AccentLine.Size             = UDim2.new(0.7, 0, 0, 2)
AccentLine.Position         = UDim2.new(0.15, 0, 1, -1)
AccentLine.BackgroundColor3 = T.Accent
AccentLine.BorderSizePixel  = 0
AccentLine.Parent           = TitleBar
uiCorner(AccentLine, 2)
uiGrad(AccentLine, Color3.new(0,0,0), T.AccentGlow, 0)

-- Animate accent line
task.spawn(function()
    local rev = false
    while ScreenGui.Parent do
        tw(AccentLine, {BackgroundTransparency = rev and 0.5 or 0.0}, 1.2,
            Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        rev = not rev
        task.wait(1.2)
    end
end)

-- Icon
local IconBg = Instance.new("Frame")
IconBg.Size               = UDim2.new(0, 34, 0, 34)
IconBg.Position           = UDim2.new(0, 10, 0.5, -17)
IconBg.BackgroundColor3   = T.Accent
IconBg.BorderSizePixel    = 0
IconBg.Parent             = TitleBar
uiCorner(IconBg, 10)
uiGrad(IconBg, T.AccentGlow, T.AccentDim, 135)

local IconLbl = mkLabel(IconBg, "🐾", 17, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
IconLbl.Size = UDim2.new(1, 0, 1, 0)

-- Title text
local TitleLbl = mkLabel(TitleBar, "FERAL", 19, Enum.Font.GothamBold, T.Accent)
TitleLbl.Size     = UDim2.new(0, 80, 0, 26)
TitleLbl.Position = UDim2.new(0, 52, 0, 8)

local SubLbl = mkLabel(TitleBar, "v8 · KANGAROO BUILD", 11, Enum.Font.Gotham, T.TextDim)
SubLbl.Size     = UDim2.new(0, 180, 0, 16)
SubLbl.Position = UDim2.new(0, 52, 0, 32)

-- FPS
local FpsLbl = mkLabel(TitleBar, "60 FPS", 11, Enum.Font.GothamMedium, T.TextDim,
    Enum.TextXAlignment.Right)
FpsLbl.Size     = UDim2.new(0, 68, 1, 0)
FpsLbl.Position = UDim2.new(1, -180, 0, 0)

-- Status dot
local StatusDot = Instance.new("Frame")
StatusDot.Size             = UDim2.new(0, 8, 0, 8)
StatusDot.Position         = UDim2.new(1, -162, 0.5, -4)
StatusDot.BackgroundColor3 = T.Success
StatusDot.BorderSizePixel  = 0
StatusDot.Parent           = TitleBar
uiCorner(StatusDot, 4)
do
    TweenService:Create(StatusDot,
        TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {BackgroundTransparency = 0.65}):Play()
end

-- Control buttons
local function mkCtrlBtn(text, col, xRight)
    local btn = mkBtn(TitleBar, text, 15, Enum.Font.GothamBold, T.SurfaceHi, col)
    btn.Size                   = UDim2.new(0, 38, 0, 38)
    btn.Position               = UDim2.new(1, xRight, 0.5, -19)
    btn.BackgroundTransparency = 0.25
    uiCorner(btn, 10)
    uiStroke(btn, T.Stroke, 1, 0.3)
    Conn(btn.MouseEnter, function() tw(btn, {BackgroundColor3 = T.SurfaceHov}, 0.1) end)
    Conn(btn.MouseLeave, function() tw(btn, {BackgroundColor3 = T.SurfaceHi},  0.1) end)
    return btn
end

local MinBtn   = mkCtrlBtn("—", T.Text,   -88)
local CloseBtn = mkCtrlBtn("✕", T.Danger, -46)

-- ============================================================
-- 9. SIDEBAR
-- ============================================================
local Sidebar = Instance.new("Frame")
Sidebar.Size                   = UDim2.new(0, 116, 1, -66)
Sidebar.Position               = UDim2.new(0, 8, 0, 58)
Sidebar.BackgroundColor3       = T.Surface
Sidebar.BackgroundTransparency = 0.08
Sidebar.BorderSizePixel        = 0
Sidebar.Parent                 = MainFrame
uiCorner(Sidebar, 14)
uiStroke(Sidebar, T.Stroke, 1, 0.15)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding   = UDim.new(0, 4)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent    = Sidebar
uiPad(Sidebar, 8, 8, 6, 6)

-- Sidebar header
local SideHead = Instance.new("Frame")
SideHead.Size               = UDim2.new(1, 0, 0, 30)
SideHead.BackgroundColor3   = T.Accent
SideHead.BackgroundTransparency = 0.0
SideHead.BorderSizePixel    = 0
SideHead.LayoutOrder        = 1
SideHead.Parent             = Sidebar
uiCorner(SideHead, 9)
uiGrad(SideHead, T.AccentGlow, T.AccentDim, 135)

local SideHeadLbl = mkLabel(SideHead, "МЕНЮ", 11, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
SideHeadLbl.Size = UDim2.new(1, 0, 1, 0)

-- ============================================================
-- 10. CONTENT AREA
-- ============================================================
local ContentArea = Instance.new("ScrollingFrame")
ContentArea.Size                 = UDim2.new(1, -136, 1, -66)
ContentArea.Position             = UDim2.new(0, 132, 0, 58)
ContentArea.BackgroundTransparency = 1
ContentArea.BorderSizePixel      = 0
ContentArea.ScrollBarThickness   = 3
ContentArea.ScrollBarImageColor3 = T.Accent
ContentArea.CanvasSize           = UDim2.new(0, 0, 0, 0)
ContentArea.AutomaticCanvasSize  = Enum.AutomaticSize.Y
ContentArea.Parent               = MainFrame

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding   = UDim.new(0, 6)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent    = ContentArea
uiPad(ContentArea, 6, 6, 6, 6)

-- ============================================================
-- 11. TOAST
-- ============================================================
local ToastFrame = Instance.new("Frame")
ToastFrame.Size                   = UDim2.new(0, 290, 0, 48)
ToastFrame.Position               = UDim2.new(0.5, -145, 1, 80)
ToastFrame.BackgroundColor3       = T.SurfaceHi
ToastFrame.BackgroundTransparency = 0.05
ToastFrame.BorderSizePixel        = 0
ToastFrame.ZIndex                 = 30
ToastFrame.Parent                 = ScreenGui
uiCorner(ToastFrame, 14)
uiStroke(ToastFrame, T.Accent, 1, 0.1)

local ToastIconLbl = mkLabel(ToastFrame, "⚡", 20, Enum.Font.GothamBold, T.Accent,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
ToastIconLbl.Size     = UDim2.new(0, 46, 1, 0)
ToastIconLbl.Position = UDim2.new(0, 0, 0, 0)
ToastIconLbl.ZIndex   = 31

local ToastTextLbl = mkLabel(ToastFrame, "", 12, Enum.Font.GothamMedium, T.Text)
ToastTextLbl.Size     = UDim2.new(1, -52, 1, 0)
ToastTextLbl.Position = UDim2.new(0, 48, 0, 0)
ToastTextLbl.ZIndex   = 31

local toastBusy  = false
local toastQueue = {}

local function processToast()
    if toastBusy or #toastQueue == 0 then return end
    toastBusy = true
    local item = table.remove(toastQueue, 1)
    ToastTextLbl.Text        = item.msg
    ToastIconLbl.Text        = item.icon or "⚡"
    ToastIconLbl.TextColor3  = item.col  or T.Accent
    uiGrad(ToastFrame, item.bgCol or T.SurfaceHov, T.Surface, 90)
    uiStroke(ToastFrame, item.col or T.Accent, 1, 0.1)
    tw(ToastFrame, {Position = UDim2.new(0.5, -145, 1, -62)}, 0.3,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    task.delay(2.2, function()
        tw(ToastFrame, {Position = UDim2.new(0.5, -145, 1, 80)}, 0.22)
        task.wait(0.3)
        toastBusy = false
        processToast()
    end)
end

local function showToast(msg, icon, col, bgCol)
    table.insert(toastQueue, {msg=msg, icon=icon, col=col, bgCol=bgCol})
    processToast()
end

-- ============================================================
-- 12. TAB SYSTEM
-- ============================================================
local Tabs      = {}
local ActiveTab = nil

local TabDef = {
    {name="Бой",          icon="⚔",  order=2},
    {name="Выживание",    icon="🫀",  order=3},
    {name="Фарм",         icon="🌾",  order=4},
    {name="ESP",          icon="👁",  order=5},
    {name="Визуал",       icon="✨",  order=6},
    {name="Безопасность", icon="🛡",  order=7},
}

local function registerTab(def)
    local btn = mkBtn(Sidebar, def.icon .. "  " .. def.name, 12, Enum.Font.GothamMedium,
        T.Bg, T.TextDim)
    btn.Size                   = UDim2.new(1, 0, 0, 42)
    btn.BackgroundTransparency = 0.3
    btn.TextXAlignment         = Enum.TextXAlignment.Left
    btn.LayoutOrder            = def.order
    uiCorner(btn, 10)
    uiPad(btn, 0, 0, 10, 0)

    Conn(btn.MouseEnter, function()
        if ActiveTab ~= def.name then
            tw(btn, {BackgroundColor3 = T.SurfaceHov, TextColor3 = T.Text}, 0.1)
        end
    end)
    Conn(btn.MouseLeave, function()
        if ActiveTab ~= def.name then
            tw(btn, {BackgroundColor3 = T.Bg, TextColor3 = T.TextDim}, 0.1)
        end
    end)

    Tabs[def.name] = {button = btn, contents = {}}
    return Tabs[def.name]
end

local function setTab(name)
    ActiveTab = name
    for tName, tData in pairs(Tabs) do
        local active = (tName == name)
        tw(tData.button, {
            BackgroundColor3 = active and T.SurfaceHi or T.Bg,
            TextColor3       = active and T.Accent    or T.TextDim,
        }, 0.15)
        for _, item in ipairs(tData.contents) do
            pcall(function() item.Visible = active end)
        end
    end
    ContentArea.CanvasPosition = Vector2.new(0, 0)
end

for _, def in ipairs(TabDef) do
    registerTab(def)
    Conn(Tabs[def.name].button.MouseButton1Click, function() setTab(def.name) end)
end

-- ============================================================
-- 13. WIDGET FACTORY
-- ============================================================
local sectionOrder = 0

local function createSection(tabName, label)
    sectionOrder = sectionOrder + 1
    local sec = Instance.new("Frame")
    sec.Size               = UDim2.new(1, 0, 0, 24)
    sec.BackgroundTransparency = 1
    sec.BorderSizePixel    = 0
    sec.LayoutOrder        = sectionOrder
    sec.Parent             = ContentArea

    local line = Instance.new("Frame")
    line.Size              = UDim2.new(1, 0, 0, 1)
    line.Position          = UDim2.new(0, 0, 0.5, 0)
    line.BackgroundColor3  = T.StrokeHi
    line.BackgroundTransparency = 0.5
    line.BorderSizePixel   = 0
    line.Parent            = sec

    local lbl = mkLabel(sec, "  " .. label .. "  ", 10, Enum.Font.GothamBold, T.TextSub,
        Enum.TextXAlignment.Center)
    lbl.Size                 = UDim2.new(0, 120, 1, 0)
    lbl.Position             = UDim2.new(0.5, -60, 0, 0)
    lbl.BackgroundColor3     = T.Bg
    lbl.BackgroundTransparency = 0.04

    table.insert(Tabs[tabName].contents, sec)
    sec.Visible = (ActiveTab == tabName)
    return sec
end

local function createToggle(tabName, name, key, onChanged, desc)
    sectionOrder = sectionOrder + 1

    local container = Instance.new("Frame")
    container.Size               = UDim2.new(1, 0, 0, desc and 56 or 48)
    container.BackgroundColor3   = T.Surface
    container.BackgroundTransparency = 0.06
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Parent             = ContentArea
    uiCorner(container, 12)
    uiStroke(container, T.Stroke, 1, 0.2)

    Conn(container.MouseEnter, function()
        tw(container, {BackgroundColor3 = T.SurfaceHov}, 0.1)
    end)
    Conn(container.MouseLeave, function()
        tw(container, {BackgroundColor3 = T.Surface}, 0.1)
    end)

    local lbl = mkLabel(container, name, 13, Enum.Font.GothamMedium, T.Text)
    lbl.Size     = UDim2.new(1, -68, 0, 22)
    lbl.Position = UDim2.new(0, 14, 0, 7)

    if desc then
        local descLbl = mkLabel(container, desc, 10, Enum.Font.Gotham, T.TextDim)
        descLbl.Size     = UDim2.new(1, -68, 0, 16)
        descLbl.Position = UDim2.new(0, 14, 0, 29)
    end

    local track = Instance.new("Frame")
    track.Size               = UDim2.new(0, 46, 0, 24)
    track.Position           = UDim2.new(1, -58, 0.5, -12)
    track.BackgroundColor3   = T.Bg
    track.BackgroundTransparency = 0.1
    track.BorderSizePixel    = 0
    track.Parent             = container
    uiCorner(track, 12)
    uiStroke(track, T.Stroke, 1, 0.3)

    local knob = Instance.new("Frame")
    knob.Size              = UDim2.new(0, 20, 0, 20)
    knob.Position          = UDim2.new(0, 2, 0.5, -10)
    knob.BackgroundColor3  = T.TextDim
    knob.BorderSizePixel   = 0
    knob.Parent            = track
    uiCorner(knob, 10)

    local clickArea = mkBtn(container, "", 0, Enum.Font.Gotham)
    clickArea.Size               = UDim2.new(1, 0, 1, 0)
    clickArea.BackgroundTransparency = 1
    clickArea.ZIndex             = 2

    local isOn = State[key] or false

    local function refresh()
        tw(track, {BackgroundColor3 = isOn and T.Accent or T.Bg}, 0.18)
        tw(knob, {
            Position         = isOn and UDim2.new(1, -22, 0.5, -10) or UDim2.new(0, 2, 0.5, -10),
            BackgroundColor3 = isOn and T.Text or T.TextDim,
        }, 0.18)
        uiStroke(track, isOn and T.Accent or T.Stroke, 1, isOn and 0.4 or 0.3)
    end
    refresh()

    Conn(clickArea.MouseButton1Click, function()
        isOn       = not isOn
        State[key] = isOn
        refresh()
        if onChanged then pcall(onChanged, isOn) end
        showToast(name .. (isOn and "  ВКЛ" or "  ВЫКЛ"),
            isOn and "✓" or "✗",
            isOn and T.Success or T.Danger)
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

local function createSlider(tabName, name, key, min, max, suffix, onChanged, step)
    step = step or 1
    sectionOrder = sectionOrder + 1

    local container = Instance.new("Frame")
    container.Size               = UDim2.new(1, 0, 0, 60)
    container.BackgroundColor3   = T.Surface
    container.BackgroundTransparency = 0.06
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Parent             = ContentArea
    uiCorner(container, 12)
    uiStroke(container, T.Stroke, 1, 0.2)

    local function fmt(v)
        return step < 1 and string.format("%.1f", v) or tostring(v)
    end

    local lbl = mkLabel(container,
        name .. ":  " .. fmt(State[key] or min) .. " " .. (suffix or ""),
        12, Enum.Font.GothamMedium, T.Text)
    lbl.Size     = UDim2.new(1, -18, 0, 26)
    lbl.Position = UDim2.new(0, 14, 0, 6)

    local barBg = Instance.new("Frame")
    barBg.Size               = UDim2.new(1, -28, 0, 8)
    barBg.Position           = UDim2.new(0, 14, 1, -22)
    barBg.BackgroundColor3   = T.Bg
    barBg.BackgroundTransparency = 0.1
    barBg.BorderSizePixel    = 0
    barBg.Parent             = container
    uiCorner(barBg, 4)

    local barFill = Instance.new("Frame")
    barFill.Size             = UDim2.new(0, 0, 1, 0)
    barFill.BackgroundColor3 = T.Accent
    barFill.BorderSizePixel  = 0
    barFill.Parent           = barBg
    uiCorner(barFill, 4)
    uiGrad(barFill, T.AccentGlow, T.AccentDim, 0)

    local knob = Instance.new("Frame")
    knob.Size             = UDim2.new(0, 18, 0, 18)
    knob.AnchorPoint      = Vector2.new(0.5, 0.5)
    knob.Position         = UDim2.new(0, 0, 0.5, 0)
    knob.BackgroundColor3 = T.Text
    knob.BorderSizePixel  = 0
    knob.ZIndex           = 2
    knob.Parent           = barBg
    uiCorner(knob, 9)
    uiStroke(knob, T.StrokeHi, 1, 0.1)

    local dragArea = mkBtn(barBg, "", 0, Enum.Font.Gotham)
    dragArea.Size               = UDim2.new(1, 0, 1, 24)
    dragArea.Position           = UDim2.new(0, 0, 0, -12)
    dragArea.BackgroundTransparency = 1
    dragArea.ZIndex             = 3

    local curVal = State[key] or min
    local function setValue(v)
        v = math.clamp(math.round(v / step) * step, min, max)
        v = math.round(v * 100) / 100
        if v == curVal then return end
        curVal     = v
        State[key] = v
        local a    = (v - min) / (max - min)
        barFill.Size     = UDim2.new(a, 0, 1, 0)
        knob.Position    = UDim2.new(a, 0, 0.5, 0)
        lbl.Text         = name .. ":  " .. fmt(v) .. " " .. (suffix or "")
        if onChanged then pcall(onChanged, v) end
    end
    setValue(curVal)

    local function fromInput(inp)
        local relX = inp.Position.X - barBg.AbsolutePosition.X
        setValue(min + (max - min) * math.clamp(relX / math.max(barBg.AbsoluteSize.X, 1), 0, 1))
    end

    local dragging = false
    Conn(dragArea.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; fromInput(i)
        end
    end)
    Conn(UserInputSvc.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            fromInput(i)
        end
    end)
    Conn(UserInputSvc.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

local function createButton(tabName, name, icon, onPress, col)
    sectionOrder = sectionOrder + 1
    col = col or T.Accent

    local container = mkBtn(ContentArea, (icon or "") .. "   " .. name,
        13, Enum.Font.GothamBold, T.SurfaceHi, col)
    container.Size               = UDim2.new(1, 0, 0, 46)
    container.BackgroundTransparency = 0.08
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    uiCorner(container, 12)
    uiStroke(container, col, 1, 0.45)

    Conn(container.MouseEnter, function()
        tw(container, {BackgroundColor3 = T.SurfaceHov}, 0.1)
        uiStroke(container, col, 1, 0.2)
    end)
    Conn(container.MouseLeave, function()
        tw(container, {BackgroundColor3 = T.SurfaceHi}, 0.1)
        uiStroke(container, col, 1, 0.45)
    end)
    Conn(container.MouseButton1Click, function()
        tw(container, {BackgroundColor3 = col}, 0.07)
        task.delay(0.14, function()
            tw(container, {BackgroundColor3 = T.SurfaceHi}, 0.14)
        end)
        if onPress then pcall(onPress) end
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

-- Status label widget (readonly info)
local function createInfo(tabName, textFn)
    sectionOrder = sectionOrder + 1
    local container = Instance.new("Frame")
    container.Size               = UDim2.new(1, 0, 0, 36)
    container.BackgroundColor3   = T.SurfaceHi
    container.BackgroundTransparency = 0.1
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Parent             = ContentArea
    uiCorner(container, 10)
    uiStroke(container, T.Stroke, 1, 0.3)

    local lbl = mkLabel(container, textFn and textFn() or "", 11, Enum.Font.GothamMedium,
        T.TextSub, Enum.TextXAlignment.Center)
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.Name = "InfoLbl"

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container, lbl
end

-- ============================================================
-- 14. TAB CONTENT
-- ============================================================
-- БОЙ
createSection("Бой", "⚔  COMBAT")
createToggle("Бой", "Kill Aura",          "KillAura",       nil, "Авто-атака ближайших NPC")
createSlider("Бой", "Радиус Aura",        "KillAuraRange",  5, 80, "u", nil, 1)
createToggle("Бой", "Расширить хитбокс", "HitboxExpander", nil, "Увеличивает зону попадания NPC")
createToggle("Бой", "Дальность укуса",   "BiteReach",      nil, "Увеличивает размер инструмента")

-- ВЫЖИВАНИЕ
createSection("Выживание", "🫀  SURVIVAL")
createToggle("Выживание", "∞ Стамина",         "InfStamina", nil, "Бесконечная энергия/стамина")
createToggle("Выживание", "Авто-еда",          "AutoEat",    nil, "Ищет промпты еды рядом")
createToggle("Выживание", "Авто-питьё",        "AutoDrink",  nil, "Ищет промпты воды рядом")
createToggle("Выживание", "Авто-охота",        "AutoHunt",   nil, "Движется к NPC и атакует")
createToggle("Выживание", "Авто-возрождение",  "AutoRevive", nil, "Нажимает Revive при смерти")
createToggle("Выживание", "Авто-лечение",      "AutoHeal",   nil, "Лечит ниже порога HP")
createSlider("Выживание", "Порог HP лечения", "AutoHealThresh", 10, 90, "%", nil, 5)
createSection("Выживание", "🏃  MOVEMENT")
createToggle("Выживание", "Авто-спринт",       "AutoSprint",  nil, "Держит спринт всегда")
createToggle("Выживание", "Буст скорости",     "SpeedBoost",  nil, "Множитель WalkSpeed")
createSlider("Выживание", "Множитель",         "SpeedMult", 1.0, 5.0, "x", nil, 0.1)

-- ФАРМ
createSection("Фарм", "🌾  FARM")
createToggle("Фарм", "Авто-янтарь",        "AutoAmber",      nil, "Нажимает промпт сбора янтаря")
createToggle("Фарм", "Телепорт к янтарю", "TeleportAmber",  nil, "Телепортирует к ближайшему")
createToggle("Фарм", "Авто-квесты",       "AutoQuest",      nil, "Нажимает промпты квестов")
createToggle("Фарм", "Авто-награды",      "AutoClaim",      nil, "Нажимает промпты наград")
createButton("Фарм", "Телепорт к янтарю (1 раз)", "🔶", function()
    -- будет вызван из gameplay
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not root then showToast("Нет персонажа!", "⚠", T.Warning); return end
    local best, bestDist = nil, math.huge
    local function checkAmber(obj)
        local name = obj.Name:lower()
        if name:find("amber") or name:find("crystal") or name:find("gem") or name:find("янтар") then
            local pos
            if obj:IsA("BasePart") then pos = obj.Position
            elseif obj:IsA("Model") then
                local bp = obj:FindFirstChildWhichIsA("BasePart")
                if bp then pos = bp.Position end
            end
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < bestDist then best = obj; bestDist = d end
            end
        end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") or obj:IsA("Model") then checkAmber(obj) end
    end
    -- Also check CollectionService tags
    for _, tag in ipairs({"Amber","amber","Crystal","crystal","Gem","gem","Resource","Collectible"}) do
        for _, obj in ipairs(CollectionSvc:GetTagged(tag)) do checkAmber(obj) end
    end
    if best then
        local pos
        if best:IsA("BasePart") then pos = best.Position
        else
            local bp = best:FindFirstChildWhichIsA("BasePart")
            if bp then pos = bp.Position end
        end
        if pos then
            pcall(function() root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)) end)
            showToast("Телепорт! Расст: " .. math.floor(bestDist) .. "u", "🔶", T.ESPAmber)
        end
    else
        showToast("Янтарь не найден", "⚠", T.Warning)
    end
end, T.ESPAmber)

-- ESP
createSection("ESP", "👁  ENTITIES")
createToggle("ESP", "ESP Игроков",          "PlayerESP")
createToggle("ESP", "ESP NPC",              "NpcESP")
createToggle("ESP", "ESP Туш",              "CarcassESP")
createToggle("ESP", "ESP Янтаря",           "AmberESP")
createSection("ESP", "⚙  OPTIONS")
createToggle("ESP", "Показывать дистанцию", "ShowDist")
createToggle("ESP", "Полоса HP",            "ShowHealth")

-- ВИЗУАЛ
createSection("Визуал", "🌍  WORLD")
createToggle("Визуал", "Всегда день",     "AlwaysDay")
createToggle("Визуал", "Убрать туман",   "NoFog")
createToggle("Визуал", "Полная яркость", "Fullbright")
createSection("Визуал", "🔧  MISC")
createToggle("Визуал", "Noclip",          "Noclip", nil, "Проход сквозь стены (клиент)")

-- БЕЗОПАСНОСТЬ
createSection("Безопасность", "🛡  SECURITY")
createToggle("Безопасность", "Staff Detect", "StaffDetect", nil, "Обнаружение модераторов")
createSection("Безопасность", "⚡  ACTIONS")
createButton("Безопасность", "Быстрый реконнект", "🔄", function()
    showToast("Реконнект через 1.5с...", "🔄", T.Warning)
    task.delay(1.5, function()
        pcall(function()
            game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
        end)
    end)
end, T.Warning)

setTab("Бой")

-- ============================================================
-- 15. STAFF DETECT PANEL
-- ============================================================
local StaffListFrame = Instance.new("ScrollingFrame")
StaffListFrame.Size                 = UDim2.new(1, 0, 0, 110)
StaffListFrame.BackgroundColor3     = T.Bg
StaffListFrame.BackgroundTransparency = 0.08
StaffListFrame.BorderSizePixel      = 0
StaffListFrame.ScrollBarThickness   = 2
StaffListFrame.ScrollBarImageColor3 = T.Staff
StaffListFrame.CanvasSize           = UDim2.new(0, 0, 0, 0)
StaffListFrame.AutomaticCanvasSize  = Enum.AutomaticSize.Y
StaffListFrame.LayoutOrder          = sectionOrder + 1
StaffListFrame.Parent               = ContentArea
uiCorner(StaffListFrame, 12)
uiStroke(StaffListFrame, T.Staff, 1, 0.3)

local StaffListLayout = Instance.new("UIListLayout")
StaffListLayout.Padding   = UDim.new(0, 4)
StaffListLayout.SortOrder = Enum.SortOrder.LayoutOrder
StaffListLayout.Parent    = StaffListFrame
uiPad(StaffListFrame, 6, 6, 8, 8)

local StaffEmpty = mkLabel(StaffListFrame, "👥  Стафф не найден",
    12, Enum.Font.GothamMedium, T.TextDim, Enum.TextXAlignment.Center)
StaffEmpty.Size = UDim2.new(1, 0, 0, 24)

table.insert(Tabs["Безопасность"].contents, StaffListFrame)
StaffListFrame.Visible = (ActiveTab == "Безопасность")

local detectedStaff = {}

local function playStaffAlert()
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://131961136"
        s.Volume  = 0.6
        s.Parent  = SoundService
        s:Play()
        game:GetService("Debris"):AddItem(s, 3)
    end)
end

local function addStaffEntry(player, reason)
    if detectedStaff[player.UserId] then return end
    detectedStaff[player.UserId] = true
    StaffEmpty.Visible = false

    local row = Instance.new("Frame")
    row.Size               = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3   = T.SurfaceHi
    row.BackgroundTransparency = 0.08
    row.BorderSizePixel    = 0
    row.Parent             = StaffListFrame
    uiCorner(row, 8)
    uiStroke(row, T.Staff, 1, 0.3)

    local dot = Instance.new("Frame")
    dot.Size               = UDim2.new(0, 8, 0, 8)
    dot.Position           = UDim2.new(0, 6, 0.5, -4)
    dot.BackgroundColor3   = T.Staff
    dot.BorderSizePixel    = 0
    dot.Parent             = row
    uiCorner(dot, 4)
    TweenService:Create(dot,
        TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {BackgroundTransparency = 0.5}):Play()

    local info = mkLabel(row,
        "⚠  " .. player.Name .. "   [" .. reason .. "]",
        11, Enum.Font.GothamMedium, T.Staff)
    info.Size     = UDim2.new(1, -22, 1, 0)
    info.Position = UDim2.new(0, 20, 0, 0)

    showToast("STAFF: " .. player.Name .. " (" .. reason .. ")", "🛡", T.Staff)
    playStaffAlert()
end

-- ============================================================
-- 16. WINDOW CONTROLS
-- ============================================================
local function applyMin(state)
    isMinimized = state
    tween(MainFrame, {Size = state and W_MINI or W_FULL}, 0.3,
        Enum.EasingStyle.Back, state and Enum.EasingDirection.In or Enum.EasingDirection.Out)
    for _, ch in ipairs(MainFrame:GetChildren()) do
        if ch ~= TitleBar and ch ~= ShadowFrame and ch ~= GlassInner
        and ch:IsA("GuiObject") then
            ch.Visible = not state
        end
    end
    setBlur(not state and not isClosed)
    MinBtn.Text = state and "+" or "—"
end

Conn(MinBtn.MouseButton1Click, function() applyMin(not isMinimized) end)

local OpenBtn = mkBtn(ScreenGui, "🐾", 26, Enum.Font.GothamBold, T.Accent, T.Bg)
OpenBtn.Size                   = UDim2.new(0, 58, 0, 58)
OpenBtn.Position               = UDim2.new(0, 14, 0.5, -29)
OpenBtn.Visible                = false
OpenBtn.ZIndex                 = 10
uiCorner(OpenBtn, 29)
uiStroke(OpenBtn, T.AccentDim, 2)
uiGrad(OpenBtn, T.AccentGlow, T.AccentDim, 45)
do
    TweenService:Create(OpenBtn,
        TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {Size  = UDim2.new(0, 62, 0, 62),
         Position = UDim2.new(0, 12, 0.5, -31)}):Play()
end

Conn(CloseBtn.MouseButton1Click, function()
    isClosed    = true
    isMinimized = false
    setBlur(false)
    tween(MainFrame, {Size = UDim2.new(0, 0, 0, 0)}, 0.22,
        Enum.EasingStyle.Back, Enum.EasingDirection.In)
    task.delay(0.26, function()
        MainFrame.Visible = false
        MainFrame.Size    = W_FULL
        OpenBtn.Visible   = true
    end)
end)

Conn(OpenBtn.MouseButton1Click, function()
    if not isClosed then return end
    isClosed          = false
    MainFrame.Visible = true
    MainFrame.Size    = UDim2.new(0, 0, 0, 0)
    tween(MainFrame, {Size = W_FULL}, 0.34,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    OpenBtn.Visible   = false
    setBlur(true)
    showToast("FERAL v8 активирован!", "🐾", T.Accent)
end)

-- ============================================================
-- 17. ESP SYSTEM
-- ============================================================
local ESPCache = {}

local function removeESP(model)
    local d = ESPCache[model]
    if not d then return end
    pcall(function() if d.hl and d.hl.Parent then d.hl:Destroy() end end)
    pcall(function() if d.bb and d.bb.Parent then d.bb:Destroy() end end)
    ESPCache[model] = nil
end

local function clearESP()
    local keys = {}
    for m in pairs(ESPCache) do table.insert(keys, m) end
    for _, m in ipairs(keys) do removeESP(m) end
end

local function applyESP(model, color)
    if not model or not model.Parent then return end
    if ESPCache[model] then return end

    local hl = Instance.new("Highlight")
    hl.FillColor          = color
    hl.FillTransparency   = 0.50
    hl.OutlineColor       = color
    hl.OutlineTransparency = 0.0
    hl.DepthMode          = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee            = model
    hl.Parent             = CoreGui

    local hrp = model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChildWhichIsA("BasePart")
    local bb
    if hrp then
        bb = Instance.new("BillboardGui")
        bb.Size         = UDim2.new(0, 110, 0, 54)
        bb.AlwaysOnTop  = true
        bb.StudsOffset  = Vector3.new(0, 3.8, 0)
        bb.Adornee      = hrp
        bb.Parent       = CoreGui

        local nameL = mkLabel(bb, model.Name, 12, Enum.Font.GothamBold, color,
            Enum.TextXAlignment.Center)
        nameL.Size                   = UDim2.new(1, 0, 0, 20)
        nameL.TextStrokeColor3       = Color3.new(0, 0, 0)
        nameL.TextStrokeTransparency = 0.2

        local distL = mkLabel(bb, "", 10, Enum.Font.Gotham, T.TextSub,
            Enum.TextXAlignment.Center)
        distL.Size     = UDim2.new(1, 0, 0, 14)
        distL.Position = UDim2.new(0, 0, 0, 20)
        distL.Name     = "DistLabel"

        -- HP bar
        local hpBg = Instance.new("Frame")
        hpBg.Size             = UDim2.new(1, -12, 0, 5)
        hpBg.Position         = UDim2.new(0, 6, 0, 38)
        hpBg.BackgroundColor3 = T.Bg
        hpBg.BackgroundTransparency = 0.3
        hpBg.BorderSizePixel  = 0
        hpBg.Name             = "HpBg"
        hpBg.Parent           = bb
        uiCorner(hpBg, 3)

        local hpFill = Instance.new("Frame")
        hpFill.Size             = UDim2.new(1, 0, 1, 0)
        hpFill.BackgroundColor3 = T.Success
        hpFill.BorderSizePixel  = 0
        hpFill.Name             = "HpFill"
        hpFill.Parent           = hpBg
        uiCorner(hpFill, 3)
    end

    ESPCache[model] = {hl = hl, bb = bb}
end

-- ============================================================
-- 18. GAMEPLAY UTILITIES
-- ============================================================
local function getChar()  return LP.Character end
local function getHRP()
    local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = getChar(); return c and c:FindFirstChildWhichIsA("Humanoid")
end
local function getTool()
    local c = getChar()
    if not c then return nil end
    -- Check character tools
    local t = c:FindFirstChildWhichIsA("Tool")
    if t then return t end
    -- Check backpack
    return LP.Backpack:FindFirstChildWhichIsA("Tool")
end

-- baseSpeed: read from humanoid on spawn
local baseSpeed = 16
local function refreshBaseSpeed()
    local hum = getHum()
    if hum and hum.WalkSpeed > 0 and not State.SpeedBoost then
        baseSpeed = hum.WalkSpeed
    end
end

task.spawn(function()
    if not LP.Character then LP.CharacterAdded:Wait() end
    task.wait(2)
    refreshBaseSpeed()
end)
Conn(LP.CharacterAdded, function()
    task.wait(2)
    refreshBaseSpeed()
end)

-- getNearestNpc
local function getNearestNpc(maxDist)
    local root = getHRP()
    if not root then return nil end
    local best, bestDist = nil, maxDist
    local char = getChar()
    for _, m in ipairs(Workspace:GetChildren()) do
        if m:IsA("Model") and m ~= char then
            local hum = m:FindFirstChildWhichIsA("Humanoid")
            if hum and hum.Health > 0 and not Players:GetPlayerFromCharacter(m) then
                local hrp = m:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local d = (hrp.Position - root.Position).Magnitude
                    if d < bestDist then best, bestDist = m, d end
                end
            end
        end
    end
    return best
end

-- findPrompt: расширенный поиск промптов
local function findPrompt(keywords, maxDist)
    local root = getHRP()
    if not root then return nil end
    local bestPrompt, bestDist = nil, maxDist or 30
    for _, pp in ipairs(Workspace:GetDescendants()) do
        if pp:IsA("ProximityPrompt") and pp.Enabled then
            local text = ((pp.ActionText or "") .. " " .. (pp.ObjectText or "")):lower()
            local match = false
            for _, kw in ipairs(keywords) do
                if text:find(kw, 1, true) then match = true; break end
            end
            if match then
                -- find nearest part
                local part = pp.Parent
                local pos
                if part:IsA("BasePart") then
                    pos = part.Position
                elseif part.Parent and part.Parent:IsA("Model") then
                    local hrp2 = part.Parent:FindFirstChild("HumanoidRootPart")
                        or part.Parent:FindFirstChildWhichIsA("BasePart")
                    if hrp2 then pos = hrp2.Position end
                end
                if pos then
                    local d = (pos - root.Position).Magnitude
                    if d < bestDist then
                        bestPrompt = pp
                        bestDist   = d
                    end
                end
            end
        end
    end
    return bestPrompt
end

local function firePrompt(pp)
    if not pp or not pp.Parent then return end
    pcall(function()
        local pps = game:GetService("ProximityPromptService")
        if pps and pps.TriggerPrompt then
            pps:TriggerPrompt(pp)
        end
    end)
    -- Also try input-based trigger (some games use this)
    pcall(function()
        local uis = UserInputSvc
        uis:TriggerAction("ProximityPrompt", Enum.UserInputState.Begin, false)
    end)
end

-- getNearestAmber (also scans CollectionService tags)
local function getNearestAmber()
    local root = getHRP()
    if not root then return nil end
    local best, bestDist = nil, math.huge
    local amberKeywords = {"amber","янтар","crystal","gem","resource","collectible","node","pickup"}

    local function checkObj(obj)
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return end
        local name = obj.Name:lower()
        local isAmber = false
        for _, kw in ipairs(amberKeywords) do
            if name:find(kw, 1, true) then isAmber = true; break end
        end
        if not isAmber then return end
        local pos
        if obj:IsA("BasePart") then
            pos = obj.Position
        else
            local bp = obj:FindFirstChildWhichIsA("BasePart")
            if bp then pos = bp.Position end
        end
        if pos then
            local d = (pos - root.Position).Magnitude
            if d < bestDist then best = obj; bestDist = d end
        end
    end

    for _, obj in ipairs(Workspace:GetDescendants()) do checkObj(obj) end
    for _, tag in ipairs({"Amber","amber","Crystal","crystal","Gem","gem","Resource","Collectible","Pickup","Node"}) do
        for _, obj in ipairs(CollectionSvc:GetTagged(tag)) do checkObj(obj) end
    end

    return best, bestDist
end

-- ============================================================
-- 19. GAMEPLAY TICKS
-- ============================================================

-- InfStamina: scan MANY possible names + attributes
local STAMINA_NAMES = {
    "Stamina","Energy","Endurance","Sprint","StaminaValue","Stamina_Value",
    "MaxStamina","Fatigue","Vigor","Breath","Exhaustion",
}

local function tickInfStamina()
    if not State.InfStamina then return end
    local c = getChar()
    if not c then return end
    -- NumberValues/IntValues
    for _, name in ipairs(STAMINA_NAMES) do
        local v = c:FindFirstChild(name, true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            pcall(function()
                local cap = v:FindFirstChild("Max") or v:FindFirstChild("MaxValue")
                local maxVal = (cap and cap.Value) or 100
                if v.Value < maxVal then v.Value = maxVal end
            end)
        end
    end
    -- BoolValues for sprinting state
    for _, name in ipairs({"Sprinting","IsSprinting","Sprint","CanSprint"}) do
        local v = c:FindFirstChild(name, true)
        if v and v:IsA("BoolValue") then
            pcall(function() if not v.Value then v.Value = true end end)
        end
    end
end

-- Speed
local function tickSpeed()
    local hum = getHum()
    if not hum then return end
    pcall(function()
        local target = State.SpeedBoost and (baseSpeed * State.SpeedMult) or baseSpeed
        if math.abs(hum.WalkSpeed - target) > 0.05 then
            hum.WalkSpeed = target
        end
    end)
end

-- AutoSprint
local function tickAutoSprint()
    if not State.AutoSprint then return end
    local c = getChar()
    if not c then return end
    for _, name in ipairs({"Sprinting","IsSprinting","Sprint"}) do
        local v = c:FindFirstChild(name, true)
        if v and v:IsA("BoolValue") then
            pcall(function() v.Value = true end)
        end
    end
end

-- Noclip: on Stepped to avoid lag
local function tickNoclip()
    if not State.Noclip then return end
    local c = getChar()
    if not c then return end
    for _, part in ipairs(c:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.CanCollide = false
        end
    end
end

-- KillAura: improved — fires all RemoteEvents with damage-related names
local ATTACK_REMOTES = {
    "bite","attack","hit","damage","hurt","strike","claw","slash","kill",
    "dealDamage","DealDamage","Bite","Attack","Hit","Damage",
}

local function tickKillAura()
    if not State.KillAura then return end
    local target = getNearestNpc(State.KillAuraRange)
    if not target then return end

    -- HitboxExpander
    if State.HitboxExpander then
        pcall(function()
            local hrp = target:FindFirstChild("HumanoidRootPart")
            if hrp then
                if not hrp:GetAttribute("FERAL_HitboxExpanded") then
                    hrp:SetAttribute("FERAL_HitboxExpanded", true)
                    hrp:SetAttribute("FERAL_HitboxOrig",
                        {hrp.Size.X, hrp.Size.Y, hrp.Size.Z})
                end
                hrp.Size = Vector3.new(18, 18, 18)
            end
        end)
    end

    local char = getChar()
    if not char then return end

    -- Try all tools
    for _, tool in ipairs({char:FindFirstChildWhichIsA("Tool"),
                            LP.Backpack:FindFirstChildWhichIsA("Tool")}) do
        if tool then
            pcall(function() tool:Activate() end)

            -- Fire RemoteEvents
            for _, v in ipairs(tool:GetDescendants()) do
                if v:IsA("RemoteEvent") then
                    local n = v.Name:lower()
                    for _, kw in ipairs(ATTACK_REMOTES) do
                        if n:find(kw, 1, true) then
                            pcall(function()
                                v:FireServer(target)
                                v:FireServer(target, target:FindFirstChild("HumanoidRootPart"))
                                v:FireServer()
                            end)
                            break
                        end
                    end
                end
            end

            -- Also check game's ReplicatedStorage for attack remotes
            pcall(function()
                local rs = game:GetService("ReplicatedStorage")
                for _, v in ipairs(rs:GetDescendants()) do
                    if v:IsA("RemoteEvent") then
                        local n = v.Name:lower()
                        for _, kw in ipairs(ATTACK_REMOTES) do
                            if n:find(kw, 1, true) then
                                pcall(function() v:FireServer(target) end)
                                break
                            end
                        end
                    end
                end
            end)
        end
    end
end

-- BiteReach
local function tickBiteReach()
    local tool = getTool()
    if not tool then return end
    if State.BiteReach then
        if tool:GetAttribute("FERAL_BiteApplied") then return end
        tool:SetAttribute("FERAL_BiteApplied", true)
        for _, part in ipairs(tool:GetDescendants()) do
            if part:IsA("BasePart") then
                pcall(function()
                    if not part:GetAttribute("FERAL_OrigSize") then
                        part:SetAttribute("FERAL_OrigSize",
                            {part.Size.X, part.Size.Y, part.Size.Z})
                    end
                    local orig = part:GetAttribute("FERAL_OrigSize")
                    if orig then
                        part.Size = Vector3.new(orig[1]*3.0, orig[2]*3.0, orig[3]*3.0)
                    end
                end)
            end
        end
    else
        if not tool:GetAttribute("FERAL_BiteApplied") then return end
        tool:SetAttribute("FERAL_BiteApplied", nil)
        for _, part in ipairs(tool:GetDescendants()) do
            if part:IsA("BasePart") then
                pcall(function()
                    local orig = part:GetAttribute("FERAL_OrigSize")
                    if orig then
                        part.Size = Vector3.new(orig[1], orig[2], orig[3])
                        part:SetAttribute("FERAL_OrigSize", nil)
                    end
                end)
            end
        end
    end
end

-- AutoEat
local EAT_KEYWORDS = {"eat","food","meat","grass","berry","fruit","consume","feed","carcass","prey","flesh"}
local function tickAutoEat()
    if not State.AutoEat then return end
    local pp = findPrompt(EAT_KEYWORDS)
    if pp then firePrompt(pp) end
end

-- AutoDrink
local DRINK_KEYWORDS = {"drink","water","thirst","sip","pond","river","stream","lake","puddle"}
local function tickAutoDrink()
    if not State.AutoDrink then return end
    local pp = findPrompt(DRINK_KEYWORDS)
    if pp then firePrompt(pp) end
end

-- AutoHunt
local function tickAutoHunt()
    if not State.AutoHunt then return end
    local root = getHRP()
    if not root then return end
    local target = getNearestNpc(State.KillAuraRange + 20)
    if not target then return end
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if hrp then
        local hum = getHum()
        if hum then
            local dist = (hrp.Position - root.Position).Magnitude
            if dist > 8 then
                pcall(function()
                    hum:MoveTo(hrp.Position + Vector3.new(
                        math.random(-3, 3), 0, math.random(-3, 3)))
                end)
            else
                tickKillAura()
            end
        end
    end
end

-- AutoHeal: multi-method
local function tickAutoHeal()
    if not State.AutoHeal then return end
    local hum = getHum()
    if not hum then return end
    local hp = hum.Health
    local maxHp = hum.MaxHealth
    if maxHp <= 0 then return end
    local pct = hp / maxHp * 100
    if pct >= State.AutoHealThresh then return end

    -- Method 1: heal prompts
    local pp = findPrompt({"heal","health","regen","medicine","herb","cure","restore","recover"})
    if pp then firePrompt(pp); return end

    -- Method 2: set health NumberValues
    local c = getChar()
    if not c then return end
    for _, name in ipairs({"Health","HP","Heal","HealValue","Health_Value","CurrentHealth"}) do
        local v = c:FindFirstChild(name, true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            pcall(function()
                local cap = v:FindFirstChild("Max")
                v.Value = (cap and cap.Value) or maxHp
            end)
        end
    end
end

-- AutoAmber
local AMBER_KEYWORDS = {"amber","collect","pick","gather","gem","crystal","resource","mine","янтар"}
local function tickAutoAmber()
    if not State.AutoAmber then return end
    local pp = findPrompt(AMBER_KEYWORDS)
    if pp then firePrompt(pp) end
end

-- TeleportAmber
local tpAmberCooldown = 0
local function tickTeleportAmber()
    if not State.TeleportAmber then return end
    tpAmberCooldown = tpAmberCooldown - 1
    if tpAmberCooldown > 0 then return end
    tpAmberCooldown = 10  -- every ~5.5s at slow tick

    local root = getHRP()
    if not root then return end
    local target, dist = getNearestAmber()
    if not target then return end
    if dist and dist > 8 then
        local pos
        if target:IsA("BasePart") then pos = target.Position
        else
            local bp = target:FindFirstChildWhichIsA("BasePart")
            if bp then pos = bp.Position end
        end
        if pos then
            pcall(function()
                root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
            end)
        end
    end
end

-- AutoQuest
local QUEST_KEYWORDS = {"quest","task","daily","mission","objective","bounty"}
local function tickAutoQuest()
    if not State.AutoQuest then return end
    local pp = findPrompt(QUEST_KEYWORDS)
    if pp then firePrompt(pp) end
end

-- AutoClaim
local CLAIM_KEYWORDS = {"claim","reward","complete","finish","collect reward","redeem"}
local function tickAutoClaim()
    if not State.AutoClaim then return end
    local pp = findPrompt(CLAIM_KEYWORDS)
    if pp then firePrompt(pp) end
end

-- AutoRevive
local function tickAutoRevive()
    if not State.AutoRevive then return end
    local hum = getHum()
    if hum and hum.Health <= 0 then
        local pp = findPrompt({"revive","respawn","continue","retry","restart"})
        if pp then firePrompt(pp)
        else
            pcall(function()
                for _, g in ipairs(PlayerGui:GetDescendants()) do
                    if g:IsA("TextButton") then
                        local t = g.Text:lower()
                        if t:find("revive") or t:find("respawn") or t:find("continue") or t:find("retry") then
                            g:Activate()
                        end
                    end
                end
            end)
        end
    end
end

-- ============================================================
-- 20. VISUAL / ENVIRONMENT
-- ============================================================
local origFogEnd, origFogStart, origAmbient, origOutdoor, origBright, origTime
pcall(function()
    origFogEnd   = Lighting.FogEnd
    origFogStart = Lighting.FogStart
    origAmbient  = Lighting.Ambient
    origOutdoor  = Lighting.OutdoorAmbient
    origBright   = Lighting.Brightness
    origTime     = Lighting.ClockTime
end)

local function tickVisual()
    pcall(function()
        if State.AlwaysDay  then Lighting.ClockTime      = 12  end
        if State.NoFog      then
            Lighting.FogEnd   = 1e9
            Lighting.FogStart = 1e9
        end
        if State.Fullbright then
            Lighting.Ambient        = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.Brightness     = 2
        end
    end)
end

-- ============================================================
-- 21. STAFF DETECT
-- ============================================================
local creatorId = 0
do
    local ok, val = pcall(function() return game.CreatorId end)
    if ok then creatorId = val end
end

local creatorType = Enum.CreatorType.User
do
    local ok, val = pcall(function() return game.CreatorType end)
    if ok then creatorType = val end
end

local ROBLOX_STAFF_IDS = {
    [1]        = "Roblox (системный)",
    [156]      = "Roblox Admin",
    [19268513] = "Roblox",
}

local STAFF_NAME_PATTERNS = {
    "mod","admin","staff","elasmonian","dev","owner","game_","roblox","moderator","support",
}

local function checkStaffPatterns(name)
    local lower = name:lower()
    for _, pat in ipairs(STAFF_NAME_PATTERNS) do
        if lower:find(pat, 1, true) then return pat end
    end
    return nil
end

local function evaluatePlayer(player)
    if not State.StaffDetect then return end
    if player == LP then return end
    if creatorType == Enum.CreatorType.User and player.UserId == creatorId then
        addStaffEntry(player, "Создатель игры"); return
    end
    if ROBLOX_STAFF_IDS[player.UserId] then
        addStaffEntry(player, "Roblox Staff · " .. ROBLOX_STAFF_IDS[player.UserId]); return
    end
    local pat = checkStaffPatterns(player.Name)
    if pat then addStaffEntry(player, "Имя: «" .. pat .. "»"); return end
    if creatorType == Enum.CreatorType.Group then
        pcall(function()
            local rank = player:GetRankInGroup(creatorId)
            if rank >= 200 then
                addStaffEntry(player, "Топ-ранг: " .. rank)
            end
        end)
    end
end

for _, pl in ipairs(Players:GetPlayers()) do task.defer(evaluatePlayer, pl) end
Conn(Players.PlayerAdded,   function(pl) task.wait(1); evaluatePlayer(pl) end)
Conn(Players.PlayerRemoving, function(pl) detectedStaff[pl.UserId] = nil end)

-- ============================================================
-- 22. ESP TICK
-- ============================================================
local espClock = 0
local function tickESP(dt)
    espClock = espClock + dt
    if espClock < 0.25 then return end
    espClock = 0

    local root = getHRP()

    -- Clean stale
    local toRemove = {}
    for model in pairs(ESPCache) do
        if not model or not model.Parent then
            table.insert(toRemove, model)
        elseif root then
            local d = ESPCache[model]
            if d and d.bb and d.bb.Parent then
                local hrp = model:FindFirstChild("HumanoidRootPart")
                    or model:FindFirstChildWhichIsA("BasePart")
                if hrp then
                    local dist = math.floor((hrp.Position - root.Position).Magnitude)
                    if State.ShowDist then
                        local distL = d.bb:FindFirstChild("DistLabel")
                        if distL then distL.Text = dist .. " u" end
                    end
                    if State.ShowHealth then
                        local hum = model:FindFirstChildWhichIsA("Humanoid")
                        if hum then
                            local hpBg = d.bb:FindFirstChild("HpBg")
                            if hpBg then
                                local hpFill = hpBg:FindFirstChild("HpFill")
                                if hpFill then
                                    local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                                    hpFill.Size = UDim2.new(pct, 0, 1, 0)
                                    hpFill.BackgroundColor3 = pct > 0.6 and T.Success
                                        or pct > 0.3 and T.Warning or T.Danger
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    for _, m in ipairs(toRemove) do removeESP(m) end

    -- Players ESP
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            if State.PlayerESP then
                applyESP(pl.Character, T.ESPPlayer)
            else
                removeESP(pl.Character)
            end
        end
    end

    -- World ESP
    for _, m in ipairs(Workspace:GetChildren()) do
        if m:IsA("Model") and m ~= getChar() and not Players:GetPlayerFromCharacter(m) then
            local hum  = m:FindFirstChildWhichIsA("Humanoid")
            local name = m.Name:lower()

            local function hasKw(list)
                for _, kw in ipairs(list) do
                    if name:find(kw, 1, true) then return true end
                end
                return false
            end

            if State.NpcESP and hum and hum.Health > 0 then
                applyESP(m, T.ESPNpc)
            elseif State.CarcassESP and hasKw({"carcass","body","corpse","dead","remains"}) then
                applyESP(m, T.ESPCarcass)
            elseif State.AmberESP and hasKw({"amber","янтар","crystal","gem","node","pickup"}) then
                applyESP(m, T.ESPAmber)
            else
                if ESPCache[m] then
                    local keep = (State.NpcESP and hum and hum.Health > 0)
                        or (State.CarcassESP and hasKw({"carcass","body","corpse"}))
                        or (State.AmberESP  and hasKw({"amber","crystal","gem"}))
                    if not keep then removeESP(m) end
                end
            end
        end
    end

    -- Workspace BaseParts for Amber ESP
    if State.AmberESP then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") or obj:IsA("Model") then
                local name = obj.Name:lower()
                if name:find("amber") or name:find("crystal") or name:find("gem") or name:find("янтар") then
                    applyESP(obj, T.ESPAmber)
                end
            end
        end
    end
end

-- ============================================================
-- 23. FPS COUNTER
-- ============================================================
local fpsBuf = {}
local fpsIdx = 0
local function tickFPS(dt)
    if dt <= 0 then return end
    fpsIdx = (fpsIdx % 30) + 1
    fpsBuf[fpsIdx] = 1 / dt
    local sum, cnt = 0, 0
    for _, v in ipairs(fpsBuf) do sum = sum + v; cnt = cnt + 1 end
    if cnt == 0 then return end
    local fps = math.floor(sum / cnt)
    FpsLbl.Text       = fps .. " FPS"
    FpsLbl.TextColor3 = fps >= 55 and T.Success or (fps >= 30 and T.Warning or T.Danger)
end

-- ============================================================
-- 24. MAIN LOOP
-- ============================================================
local slowClock   = 0
local SLOW_INT    = 0.5

-- Fast loop
Conn(RunService.Heartbeat, function(dt)
    if not ScreenGui.Parent then return end
    tickInfStamina()
    tickSpeed()
    tickAutoSprint()
    tickKillAura()
    tickVisual()
    tickFPS(dt)
    tickESP(dt)
end)

-- Noclip on Stepped (before physics)
Conn(RunService.Stepped, function()
    if not ScreenGui.Parent then return end
    tickNoclip()
end)

-- Slow loop
task.spawn(function()
    while ScreenGui.Parent do
        local dt = RunService.Heartbeat:Wait()
        slowClock = slowClock + dt
        if slowClock >= SLOW_INT then
            slowClock = 0
            tickBiteReach()
            tickAutoEat()
            tickAutoDrink()
            tickAutoHunt()
            tickAutoHeal()
            tickAutoAmber()
            tickTeleportAmber()
            tickAutoQuest()
            tickAutoClaim()
            tickAutoRevive()
        end
    end
end)

-- ============================================================
-- 25. OPEN ANIMATION
-- ============================================================
task.defer(function()
    tween(MainFrame, {Size = W_FULL}, 0.4,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    setBlur(true)
    task.wait(0.5)
    showToast("FERAL v8  загружен!", "🐾", T.Accent)
end)

-- ============================================================
-- 26. UNLOAD
-- ============================================================
local function Unload()
    pcall(function()
        if origFogEnd   then Lighting.FogEnd         = origFogEnd   end
        if origFogStart then Lighting.FogStart        = origFogStart end
        if origAmbient  then Lighting.Ambient         = origAmbient  end
        if origOutdoor  then Lighting.OutdoorAmbient  = origOutdoor  end
        if origBright   then Lighting.Brightness      = origBright   end
        if origTime     then Lighting.ClockTime       = origTime     end
    end)
    pcall(function()
        local hum = getHum()
        if hum then hum.WalkSpeed = baseSpeed end
    end)
    pcall(function()
        local c = getChar()
        if not c then return end
        for _, part in ipairs(c:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
    end)
    pcall(function()
        for _, m in ipairs(Workspace:GetChildren()) do
            if m:IsA("Model") then
                local hrp = m:FindFirstChild("HumanoidRootPart")
                if hrp and hrp:GetAttribute("FERAL_HitboxExpanded") then
                    local orig = hrp:GetAttribute("FERAL_HitboxOrig")
                    if orig then hrp.Size = Vector3.new(orig[1], orig[2], orig[3]) end
                    hrp:SetAttribute("FERAL_HitboxExpanded", nil)
                    hrp:SetAttribute("FERAL_HitboxOrig", nil)
                end
            end
        end
    end)
    pcall(function()
        local tool = getTool()
        if tool then
            tool:SetAttribute("FERAL_BiteApplied", nil)
            for _, part in ipairs(tool:GetDescendants()) do
                if part:IsA("BasePart") then
                    local orig = part:GetAttribute("FERAL_OrigSize")
                    if orig then
                        part.Size = Vector3.new(orig[1], orig[2], orig[3])
                        part:SetAttribute("FERAL_OrigSize", nil)
                    end
                end
            end
        end
    end)
    DisconnectAll()
    clearESP()
    setBlur(false)
    pcall(function() Blur:Destroy() end)
    pcall(function() ScreenGui:Destroy() end)
    if getgenv then
        getgenv().FERAL_V8_LOADED = false
        getgenv().FERAL_V8_UNLOAD = nil
    end
end

if getgenv then getgenv().FERAL_V8_UNLOAD = Unload end

Conn(UserInputSvc.InputBegan, function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Delete then Unload() end
end)
