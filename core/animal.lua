--[[
╔══════════════════════════════════════════════════════════════╗
║  FERAL Animal Survival — Custom GUI Hub v9.2                 ║
║  Language : Luau (Roblox Script)                             ║
║  Target   : [KANGAROO🦘] FERAL 🐺 Animal Survival           ║
║             Elasmonian Games · PlaceID 108901361810209       ║
║  Executor : Delta / Arceus X / Xeno / Trigon (Android/iOS)  ║
║  Build    : 2026-12-08                                       ║
╠══════════════════════════════════════════════════════════════╣
║  v9.1 → v9.2 HOTFIX (Delta / attempt to call nil, Line 1):  ║
║  · getgenv — поддержка обоих форматов: функция И таблица    ║
║    (Delta держит env как таблицу, не как функцию)            ║
║  · getrenv fallback для экзекьюторов без getgenv             ║
║  · PlayerGui — WaitForChild(8s) + FindFirstChildOfClass      ║
║    fallback, никогда не крашит при nil                       ║
║  · LP nil guard — warn + return без краша                    ║
║  · Весь guard/init без единого голого вызова снаружи pcall   ║
╠══════════════════════════════════════════════════════════════╣
║  v8 → v9 CHANGES:                                           ║
║  · KillAura — WolfActions("Bite", tick()) + LinearVelocity  ║
║  · FlyMode — LinearVelocity + Raycast slope handling        ║
║  · AutoAmber — FeralAmberChunks + FeralAmber remote         ║
║  · AutoClaim — FeralRewards() без аргументов                 ║
║  · Remote-кэш, ESP 4 Гц, SlowLoop 0.3 с                    ║
╚══════════════════════════════════════════════════════════════╝
]]

-- ============================================================
-- DELTA-SAFE BOOTSTRAP
-- Весь критичный старт обёрнут в один большой pcall.
-- Delta/Arceus/Xeno/Trigon — ни одна строка не крашит снаружи.
-- ============================================================

-- Шаг 1: получаем глобальный env (Delta держит его как таблицу ИЛИ как функцию)
local _genv = nil
do
    -- Вариант A: getgenv — функция (Synapse X, Xeno, Trigon)
    local ok1, r1 = pcall(function()
        local g = getgenv  -- не вызываем, просто читаем
        if type(g) == "function" then return g() end
        if type(g) == "table"    then return g    end   -- Delta: getgenv уже таблица
        return nil
    end)
    if ok1 and type(r1) == "table" then _genv = r1 end

    -- Вариант B: getrenv (некоторые экзекьюторы)
    if not _genv then
        local ok2, r2 = pcall(function()
            local g = getrenv
            if type(g) == "function" then return g() end
            if type(g) == "table"    then return g    end
            return nil
        end)
        if ok2 and type(r2) == "table" then _genv = r2 end
    end
end

-- Шаг 2: Guard — чистим старые версии
if _genv then
    for _, ver in ipairs({"V9","V8","V7","V6","V5"}) do
        local k = "FERAL_"..ver
        local ok, loaded = pcall(function() return _genv[k.."_LOADED"] end)
        if ok and loaded then
            local ok2, unloadFn = pcall(function() return _genv[k.."_UNLOAD"] end)
            if ok2 and type(unloadFn) == "function" then pcall(unloadFn) end
            pcall(function() _genv[k.."_LOADED"] = false end)
            pcall(function() _genv[k.."_UNLOAD"] = nil   end)
        end
    end
    pcall(function() _genv.FERAL_V9_LOADED = true end)
end

-- ============================================================
-- SERVICES
-- ============================================================
local function getS(name)
    local ok, s = pcall(function() return game:GetService(name) end)
    return (ok and s) or nil
end

local Players            = getS("Players")
local UserInputSvc       = getS("UserInputService")
local TweenService       = getS("TweenService")
local RunService         = getS("RunService")
local Lighting           = getS("Lighting")
local Workspace          = game.Workspace
local CoreGui            = getS("CoreGui")
local SoundService       = getS("SoundService")
local CollectionSvc      = getS("CollectionService")
local ReplicatedStorage  = getS("ReplicatedStorage")
local ProximityPromptSvc = getS("ProximityPromptService")
local TeleportService    = getS("TeleportService")
local Debris             = getS("Debris")

-- Если критичный сервис недоступен — выходим без краша
if not Players or not RunService or not TweenService then
    warn("[FERAL v9] Critical service unavailable — aborting")
    return
end

local LP = Players.LocalPlayer
if not LP then
    warn("[FERAL v9] LocalPlayer nil — aborting")
    return
end

-- PlayerGui: WaitForChild с timeout, fallback на FindFirstChild
local PlayerGui = nil
do
    local ok, r = pcall(function() return LP:WaitForChild("PlayerGui", 8) end)
    if ok and r then
        PlayerGui = r
    else
        PlayerGui = LP:FindFirstChildOfClass("PlayerGui") or LP:FindFirstChild("PlayerGui")
    end
end
if not PlayerGui then
    warn("[FERAL v9] PlayerGui nil — aborting")
    return
end

local Camera = Workspace.CurrentCamera

-- ============================================================
-- THEME — Obsidian + Neon Amber (unchanged from v8)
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
    Success    = Color3.fromRGB(  0, 210, 110),
    Warning    = Color3.fromRGB(255, 180,   0),
    Danger     = Color3.fromRGB(255,  55,  55),
    Staff      = Color3.fromRGB(240,  60, 220),
    Blue       = Color3.fromRGB( 80, 160, 255),
    ESPPlayer  = Color3.fromRGB(  0, 230, 120),
    ESPNpc     = Color3.fromRGB(255,  65,  65),
    ESPCarcass = Color3.fromRGB(230, 220,  50),
    ESPAmber   = Color3.fromRGB(255, 160,  10),
}

-- ============================================================
-- STATE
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
    FlyFast         = false,   -- true = 120, false = 60
    -- Security
    StaffDetect     = true,
}

-- ============================================================
-- CONNECTION SYSTEM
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
-- UI HELPERS
-- ============================================================
local function uiCorner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 10)
    c.Parent = p; return c
end
local function uiStroke(p, col, th, tr)
    local s = Instance.new("UIStroke")
    s.Color = col or T.Stroke; s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = p; return s
end
local function uiPad(p, t, b, l, r)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop    = UDim.new(0, t or 0)
    pad.PaddingBottom = UDim.new(0, b or 0)
    pad.PaddingLeft   = UDim.new(0, l or 0)
    pad.PaddingRight  = UDim.new(0, r or 0)
    pad.Parent = p; return pad
end
local function uiGrad(p, c1, c2, rot)
    local old = p:FindFirstChildWhichIsA("UIGradient")
    if old then old:Destroy() end
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1, c2)
    g.Rotation = rot or 90; g.Parent = p; return g
end
local function tw(inst, props, dur, style, dir)
    if not inst or not inst.Parent then return end
    pcall(function()
        TweenService:Create(inst,
            TweenInfo.new(dur or 0.2, style or Enum.EasingStyle.Quad,
                dir or Enum.EasingDirection.Out), props):Play()
    end)
end
local tween = tw
local function mkLabel(parent, text, sz, font, color, xalign, yalign)
    local l = Instance.new("TextLabel")
    l.Text = text or ""; l.TextSize = sz or 13
    l.Font = font or Enum.Font.GothamMedium
    l.TextColor3 = color or T.Text
    l.BackgroundTransparency = 1
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextYAlignment = yalign or Enum.TextYAlignment.Center
    l.TextWrapped = false; l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Parent = parent; return l
end
local function mkBtn(parent, text, sz, font, bgCol, txtCol)
    local b = Instance.new("TextButton")
    b.Text = text or ""; b.TextSize = sz or 13
    b.Font = font or Enum.Font.GothamMedium
    b.BackgroundColor3 = bgCol  or T.SurfaceHi
    b.TextColor3       = txtCol or T.Text
    b.BorderSizePixel  = 0; b.Parent = parent; return b
end

-- ============================================================
-- ROOT GUI
-- ============================================================
pcall(function()
    for _, name in ipairs({"FERAL_V9","FERAL_V8","FERAL_V7","FERAL_V6"}) do
        local old = CoreGui:FindFirstChild(name)
        if old then old:Destroy() end
        local old2 = PlayerGui:FindFirstChild(name)
        if old2 then old2:Destroy() end
    end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name           = "FERAL_V9"
ScreenGui.ResetOnSpawn   = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder   = 9999
ScreenGui.IgnoreGuiInset = true

local guiProtected = false
-- syn.protect_gui (Synapse / Xeno)
pcall(function()
    if type(syn) == "table" and type(syn.protect_gui) == "function" then
        syn.protect_gui(ScreenGui); guiProtected = true
    end
end)
-- protect_gui (Arceus X, некоторые билды Delta)
if not guiProtected then
    pcall(function()
        if type(protect_gui) == "function" then
            protect_gui(ScreenGui); guiProtected = true
        end
    end)
end
-- gethui (Delta, Trigon)
if not guiProtected then
    pcall(function()
        if type(gethui) == "function" then
            ScreenGui.Parent = gethui(); guiProtected = true
        end
    end)
end
if not guiProtected then
    -- CoreGui fallback (работает в большинстве экзекьюторов без protect)
    pcall(function() ScreenGui.Parent = CoreGui; guiProtected = true end)
end
if not guiProtected then
    ScreenGui.Parent = PlayerGui
end

-- ============================================================
-- BLUR
-- ============================================================
local Blur = Instance.new("BlurEffect")
Blur.Size = 0; Blur.Parent = Lighting
local function setBlur(on) tw(Blur, {Size = on and 8 or 0}, 0.35) end

-- ============================================================
-- MAIN WINDOW
-- ============================================================
local W_FULL = UDim2.new(0, 460, 0, 530)
local W_MINI = UDim2.new(0, 460, 0,  54)
local isMinimized = false
local isClosed    = false

local MainFrame = Instance.new("Frame")
MainFrame.Name                   = "MainFrame"
MainFrame.Size                   = UDim2.new(0, 0, 0, 0)
MainFrame.Position               = UDim2.new(0.5, -230, 0.5, -265)
MainFrame.BackgroundColor3       = T.Bg
MainFrame.BackgroundTransparency = 0.04
MainFrame.BorderSizePixel        = 0
MainFrame.Active                 = true
MainFrame.Draggable              = true
MainFrame.Parent                 = ScreenGui
uiCorner(MainFrame, 20)
uiStroke(MainFrame, T.StrokeHi, 1, 0.0)

local GlassInner = Instance.new("Frame")
GlassInner.Size               = UDim2.new(1, -2, 1, -2)
GlassInner.Position           = UDim2.new(0, 1, 0, 1)
GlassInner.BackgroundColor3   = Color3.new(1,1,1)
GlassInner.BackgroundTransparency = 0.96
GlassInner.BorderSizePixel    = 0
GlassInner.ZIndex             = 0
GlassInner.Parent             = MainFrame
uiCorner(GlassInner, 19)

local ShadowFrame = Instance.new("Frame")
ShadowFrame.Size               = UDim2.new(1, 50, 1, 50)
ShadowFrame.Position           = UDim2.new(0, -25, 0, -25)
ShadowFrame.BackgroundColor3   = Color3.new(0,0,0)
ShadowFrame.BackgroundTransparency = 0.60
ShadowFrame.BorderSizePixel    = 0
ShadowFrame.ZIndex             = -1
ShadowFrame.Parent             = MainFrame
uiCorner(ShadowFrame, 28)

-- ============================================================
-- TITLE BAR
-- ============================================================
local TitleBar = Instance.new("Frame")
TitleBar.Size                   = UDim2.new(1, 0, 0, 54)
TitleBar.BackgroundColor3       = T.Surface
TitleBar.BackgroundTransparency = 0.05
TitleBar.BorderSizePixel        = 0
TitleBar.Parent                 = MainFrame
uiCorner(TitleBar, 20)
uiGrad(TitleBar, T.SurfaceHi, T.Surface, 90)

local TitleFix = Instance.new("Frame")
TitleFix.Size               = UDim2.new(1, 0, 0, 22)
TitleFix.Position           = UDim2.new(0, 0, 1, -22)
TitleFix.BackgroundColor3   = T.Surface
TitleFix.BackgroundTransparency = 0.05
TitleFix.BorderSizePixel    = 0
TitleFix.Parent             = TitleBar

local AccentLine = Instance.new("Frame")
AccentLine.Size             = UDim2.new(0.7, 0, 0, 2)
AccentLine.Position         = UDim2.new(0.15, 0, 1, -1)
AccentLine.BackgroundColor3 = T.Accent
AccentLine.BorderSizePixel  = 0
AccentLine.Parent           = TitleBar
uiCorner(AccentLine, 2)
uiGrad(AccentLine, Color3.new(0,0,0), T.AccentGlow, 0)

task.spawn(function()
    local rev = false
    while ScreenGui.Parent do
        tw(AccentLine, {BackgroundTransparency = rev and 0.5 or 0.0}, 1.2,
            Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        rev = not rev; task.wait(1.2)
    end
end)

local IconBg = Instance.new("Frame")
IconBg.Size             = UDim2.new(0, 34, 0, 34)
IconBg.Position         = UDim2.new(0, 10, 0.5, -17)
IconBg.BackgroundColor3 = T.Accent
IconBg.BorderSizePixel  = 0
IconBg.Parent           = TitleBar
uiCorner(IconBg, 10)
uiGrad(IconBg, T.AccentGlow, T.AccentDim, 135)

local IconLbl = mkLabel(IconBg, "🐾", 17, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
IconLbl.Size = UDim2.new(1, 0, 1, 0)

local TitleLbl = mkLabel(TitleBar, "FERAL", 19, Enum.Font.GothamBold, T.Accent)
TitleLbl.Size = UDim2.new(0, 80, 0, 26); TitleLbl.Position = UDim2.new(0, 52, 0, 8)

local SubLbl = mkLabel(TitleBar, "v9 · KANGAROO BUILD", 11, Enum.Font.Gotham, T.TextDim)
SubLbl.Size = UDim2.new(0, 180, 0, 16); SubLbl.Position = UDim2.new(0, 52, 0, 32)

local FpsLbl = mkLabel(TitleBar, "60 FPS", 11, Enum.Font.GothamMedium, T.TextDim,
    Enum.TextXAlignment.Right)
FpsLbl.Size = UDim2.new(0, 68, 1, 0); FpsLbl.Position = UDim2.new(1, -180, 0, 0)

local StatusDot = Instance.new("Frame")
StatusDot.Size             = UDim2.new(0, 8, 0, 8)
StatusDot.Position         = UDim2.new(1, -162, 0.5, -4)
StatusDot.BackgroundColor3 = T.Success
StatusDot.BorderSizePixel  = 0
StatusDot.Parent           = TitleBar
uiCorner(StatusDot, 4)
TweenService:Create(StatusDot,
    TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
    {BackgroundTransparency = 0.65}):Play()

local function mkCtrlBtn(text, col, xRight)
    local btn = mkBtn(TitleBar, text, 15, Enum.Font.GothamBold, T.SurfaceHi, col)
    btn.Size = UDim2.new(0, 38, 0, 38)
    btn.Position = UDim2.new(1, xRight, 0.5, -19)
    btn.BackgroundTransparency = 0.25
    uiCorner(btn, 10); uiStroke(btn, T.Stroke, 1, 0.3)
    Conn(btn.MouseEnter, function() tw(btn, {BackgroundColor3 = T.SurfaceHov}, 0.1) end)
    Conn(btn.MouseLeave, function() tw(btn, {BackgroundColor3 = T.SurfaceHi}, 0.1) end)
    return btn
end

local MinBtn   = mkCtrlBtn("—", T.Text,   -88)
local CloseBtn = mkCtrlBtn("✕", T.Danger, -46)

-- ============================================================
-- SIDEBAR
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

local SideHead = Instance.new("Frame")
SideHead.Size               = UDim2.new(1, 0, 0, 30)
SideHead.BackgroundColor3   = T.Accent
SideHead.BackgroundTransparency = 0
SideHead.BorderSizePixel    = 0
SideHead.LayoutOrder        = 1
SideHead.Parent             = Sidebar
uiCorner(SideHead, 9)
uiGrad(SideHead, T.AccentGlow, T.AccentDim, 135)

local SideHeadLbl = mkLabel(SideHead, "МЕНЮ", 11, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
SideHeadLbl.Size = UDim2.new(1, 0, 1, 0)

-- ============================================================
-- CONTENT AREA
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
-- TOAST
-- ============================================================
local ToastFrame = Instance.new("Frame")
ToastFrame.Size                   = UDim2.new(0, 300, 0, 48)
ToastFrame.Position               = UDim2.new(0.5, -150, 1, 80)
ToastFrame.BackgroundColor3       = T.SurfaceHi
ToastFrame.BackgroundTransparency = 0.05
ToastFrame.BorderSizePixel        = 0
ToastFrame.ZIndex                 = 30
ToastFrame.Parent                 = ScreenGui
uiCorner(ToastFrame, 14)
uiStroke(ToastFrame, T.Accent, 1, 0.1)

local ToastIconLbl = mkLabel(ToastFrame, "⚡", 20, Enum.Font.GothamBold, T.Accent,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
ToastIconLbl.Size = UDim2.new(0, 46, 1, 0); ToastIconLbl.ZIndex = 31

local ToastTextLbl = mkLabel(ToastFrame, "", 12, Enum.Font.GothamMedium, T.Text)
ToastTextLbl.Size = UDim2.new(1, -52, 1, 0)
ToastTextLbl.Position = UDim2.new(0, 48, 0, 0); ToastTextLbl.ZIndex = 31

local toastBusy  = false
local toastQueue = {}
local function processToast()
    if toastBusy or #toastQueue == 0 then return end
    toastBusy = true
    local item = table.remove(toastQueue, 1)
    ToastTextLbl.Text       = item.msg
    ToastIconLbl.Text       = item.icon or "⚡"
    ToastIconLbl.TextColor3 = item.col  or T.Accent
    uiGrad(ToastFrame, item.bgCol or T.SurfaceHov, T.Surface, 90)
    uiStroke(ToastFrame, item.col or T.Accent, 1, 0.1)
    tw(ToastFrame, {Position = UDim2.new(0.5, -150, 1, -62)}, 0.3,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    task.delay(2.2, function()
        tw(ToastFrame, {Position = UDim2.new(0.5, -150, 1, 80)}, 0.22)
        task.wait(0.3); toastBusy = false; processToast()
    end)
end
local function showToast(msg, icon, col, bgCol)
    if #toastQueue > 4 then return end   -- cap queue
    table.insert(toastQueue, {msg=msg, icon=icon, col=col, bgCol=bgCol})
    processToast()
end

-- ============================================================
-- TAB SYSTEM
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
    btn.Size = UDim2.new(1, 0, 0, 42)
    btn.BackgroundTransparency = 0.3
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.LayoutOrder = def.order
    uiCorner(btn, 10); uiPad(btn, 0, 0, 10, 0)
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
-- WIDGET FACTORY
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
    line.Size             = UDim2.new(1, 0, 0, 1)
    line.Position         = UDim2.new(0, 0, 0.5, 0)
    line.BackgroundColor3 = T.StrokeHi
    line.BackgroundTransparency = 0.5
    line.BorderSizePixel  = 0
    line.Parent           = sec

    local lbl = mkLabel(sec, "  " .. label .. "  ", 10, Enum.Font.GothamBold, T.TextSub,
        Enum.TextXAlignment.Center)
    lbl.Size                 = UDim2.new(0, 130, 1, 0)
    lbl.Position             = UDim2.new(0.5, -65, 0, 0)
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

    Conn(container.MouseEnter, function() tw(container, {BackgroundColor3 = T.SurfaceHov}, 0.1) end)
    Conn(container.MouseLeave, function() tw(container, {BackgroundColor3 = T.Surface}, 0.1) end)

    local lbl = mkLabel(container, name, 13, Enum.Font.GothamMedium, T.Text)
    lbl.Size = UDim2.new(1, -68, 0, 22); lbl.Position = UDim2.new(0, 14, 0, 7)

    if desc then
        local descLbl = mkLabel(container, desc, 10, Enum.Font.Gotham, T.TextDim)
        descLbl.Size = UDim2.new(1, -68, 0, 16); descLbl.Position = UDim2.new(0, 14, 0, 29)
    end

    local track = Instance.new("Frame")
    track.Size             = UDim2.new(0, 46, 0, 24)
    track.Position         = UDim2.new(1, -58, 0.5, -12)
    track.BackgroundColor3 = T.Bg
    track.BackgroundTransparency = 0.1
    track.BorderSizePixel  = 0
    track.Parent           = container
    uiCorner(track, 12)
    uiStroke(track, T.Stroke, 1, 0.3)

    local knob = Instance.new("Frame")
    knob.Size             = UDim2.new(0, 20, 0, 20)
    knob.Position         = UDim2.new(0, 2, 0.5, -10)
    knob.BackgroundColor3 = T.TextDim
    knob.BorderSizePixel  = 0
    knob.Parent           = track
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
        isOn = not isOn; State[key] = isOn; refresh()
        if onChanged then pcall(onChanged, isOn) end
        showToast(name .. (isOn and "  ВКЛ" or "  ВЫКЛ"),
            isOn and "✓" or "✗", isOn and T.Success or T.Danger)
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
    lbl.Size = UDim2.new(1, -18, 0, 26); lbl.Position = UDim2.new(0, 14, 0, 6)

    local barBg = Instance.new("Frame")
    barBg.Size             = UDim2.new(1, -28, 0, 8)
    barBg.Position         = UDim2.new(0, 14, 1, -22)
    barBg.BackgroundColor3 = T.Bg
    barBg.BackgroundTransparency = 0.1
    barBg.BorderSizePixel  = 0
    barBg.Parent           = container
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
        curVal = v; State[key] = v
        local a = (v - min) / (max - min)
        barFill.Size  = UDim2.new(a, 0, 1, 0)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        lbl.Text      = name .. ":  " .. fmt(v) .. " " .. (suffix or "")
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
            or i.UserInputType == Enum.UserInputType.Touch) then fromInput(i) end
    end)
    Conn(UserInputSvc.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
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
        task.delay(0.14, function() tw(container, {BackgroundColor3 = T.SurfaceHi}, 0.14) end)
        if onPress then pcall(onPress) end
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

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
    lbl.Size = UDim2.new(1, 0, 1, 0); lbl.Name = "InfoLbl"

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container, lbl
end

-- ============================================================
-- REMOTE CACHE  (сканируется один раз при загрузке)
-- ============================================================
local Remote = {}

local function scanRemotes()
    local function walk(parent)
        if not parent then return end
        local ok, desc = pcall(function() return parent:GetDescendants() end)
        if not ok or not desc then return end
        for _, v in ipairs(desc) do
            pcall(function()
                if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
                    if not Remote[v.Name] then Remote[v.Name] = v end
                end
            end)
        end
    end
    if ReplicatedStorage then walk(ReplicatedStorage) end
    walk(Workspace)
    -- Прямой поиск по имени (резервный путь)
    local targets = {
        "WolfActions","FeralLunge","FeralHit","FeralGrabV2","FeralDoubleKick",
        "FeralClimb","FeralAmber","FeralForageSync","FeralRewards",
        "FeralSniff","FeralSettingsRemote","FeralQuests",
    }
    for _, name in ipairs(targets) do
        if not Remote[name] and ReplicatedStorage then
            pcall(function()
                local v = ReplicatedStorage:FindFirstChild(name, true)
                if v then Remote[name] = v end
            end)
        end
    end
end

task.defer(scanRemotes)

local function fireRemote(name, ...)
    local r = Remote[name]
    if not r then scanRemotes(); r = Remote[name] end
    if r then pcall(function() r:FireServer(...) end) end
end

-- ============================================================
-- TAB CONTENT
-- ============================================================

-- БОЙ
createSection("Бой", "⚔  COMBAT")
createToggle("Бой", "Kill Aura",          "KillAura",       nil, "WolfActions Bite к ближайшему NPC")
createSlider("Бой", "Радиус Aura",        "KillAuraRange",  5, 80, "u", nil, 1)
createToggle("Бой", "Расширить хитбокс", "HitboxExpander", nil, "Увеличивает зону NPC до 18 ст.")
createToggle("Бой", "Дальность укуса",   "BiteReach",      nil, "Увеличивает размер инструмента x3")
createButton("Бой", "FeralSniff (подсветка)", "👃", function()
    fireRemote("FeralSniff")
    showToast("FeralSniff отправлен", "👃", T.Blue)
end, T.Blue)

-- ВЫЖИВАНИЕ
createSection("Выживание", "🫀  SURVIVAL")
createToggle("Выживание", "∞ Стамина",         "InfStamina",  nil, "Бесконечная стамина/энергия")
createToggle("Выживание", "Авто-еда",          "AutoEat",     nil, "Ищет промпты еды рядом")
createToggle("Выживание", "Авто-питьё",        "AutoDrink",   nil, "Ищет промпты воды рядом")
createToggle("Выживание", "Авто-охота",        "AutoHunt",    nil, "Движется к NPC и атакует")
createToggle("Выживание", "Авто-возрождение",  "AutoRevive",  nil, "Нажимает Revive при смерти")
createToggle("Выживание", "Авто-лечение",      "AutoHeal",    nil, "Лечит ниже порога HP")
createSlider("Выживание", "Порог HP лечения", "AutoHealThresh", 10, 90, "%", nil, 5)

createSection("Выживание", "🏃  MOVEMENT")
createToggle("Выживание", "Авто-спринт",   "AutoSprint", nil, "Держит спринт всегда")
createToggle("Выживание", "Буст скорости", "SpeedBoost", nil, "Множитель WalkSpeed")
createSlider("Выживание", "Множитель",     "SpeedMult", 1.0, 5.0, "x", nil, 0.1)
createToggle("Выживание", "FlyMode",       "FlyMode",   nil, "LinearVelocity полёт (60/120 ст/с)")
createToggle("Выживание", "Быстрый полёт", "FlyFast",   nil, "120 ст/с — риск rubberband")

-- ФАРМ
createSection("Фарм", "🌾  FARM")
createToggle("Фарм", "Авто-янтарь",        "AutoAmber",     nil, "FeralAmber + промпт сбора")
createToggle("Фарм", "Телепорт к янтарю", "TeleportAmber", nil, "Телепортирует к ближайшему")
createToggle("Фарм", "Авто-квесты",       "AutoQuest",     nil, "Нажимает промпты квестов")
createToggle("Фарм", "Авто-награды",      "AutoClaim",     nil, "FeralRewards() автоматически")
createButton("Фарм", "Телепорт к янтарю (1 раз)", "🔶", function()
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not root then showToast("Нет персонажа!", "⚠", T.Warning); return end
    local best, bestDist = nil, math.huge
    local amberKeywords = {"amber","янтар","crystal","gem","node","pickup","feralamber"}

    local function checkAmber(obj)
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return end
        local name = obj.Name:lower()
        for _, kw in ipairs(amberKeywords) do
            if name:find(kw, 1, true) then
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
                break
            end
        end
    end

    -- Приоритет: FeralAmberChunks контейнер
    local chunksFolder = Workspace:FindFirstChild("FeralAmberChunks")
    if chunksFolder then
        for _, obj in ipairs(chunksFolder:GetChildren()) do checkAmber(obj) end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do checkAmber(obj) end
    for _, tag in ipairs({"Amber","amber","Crystal","crystal","Gem","gem","Resource","Collectible","Pickup"}) do
        for _, obj in ipairs(CollectionSvc:GetTagged(tag)) do checkAmber(obj) end
    end

    if best then
        local pos
        if best:IsA("BasePart") then pos = best.Position
        else local bp = best:FindFirstChildWhichIsA("BasePart"); if bp then pos = bp.Position end end
        if pos then
            pcall(function() root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)) end)
            showToast("Телепорт! " .. math.floor(bestDist) .. " u", "🔶", T.ESPAmber)
        end
    else
        showToast("Янтарь не найден", "⚠", T.Warning)
    end
end, T.ESPAmber)

createButton("Фарм", "FeralRewards (забрать)", "🎁", function()
    fireRemote("FeralRewards")
    showToast("FeralRewards отправлен", "🎁", T.Success)
end, T.Success)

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
            if TeleportService then
                TeleportService:Teleport(game.PlaceId, LP)
            end
        end)
    end)
end, T.Warning)

setTab("Бой")

-- ============================================================
-- STAFF DETECT PANEL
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
StaffListLayout.Padding = UDim.new(0, 4)
StaffListLayout.SortOrder = Enum.SortOrder.LayoutOrder
StaffListLayout.Parent = StaffListFrame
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
        s.Parent  = SoundService or Workspace
        s:Play()
        if Debris then Debris:AddItem(s, 3) end
    end)
end

local function addStaffEntry(player, reason)
    if detectedStaff[player.UserId] then return end
    detectedStaff[player.UserId] = true
    StaffEmpty.Visible = false

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3 = T.SurfaceHi
    row.BackgroundTransparency = 0.08
    row.BorderSizePixel = 0
    row.Parent = StaffListFrame
    uiCorner(row, 8); uiStroke(row, T.Staff, 1, 0.3)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 8, 0, 8); dot.Position = UDim2.new(0, 6, 0.5, -4)
    dot.BackgroundColor3 = T.Staff; dot.BorderSizePixel = 0; dot.Parent = row
    uiCorner(dot, 4)
    TweenService:Create(dot,
        TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {BackgroundTransparency = 0.5}):Play()

    local info = mkLabel(row, "⚠  " .. player.Name .. "   [" .. reason .. "]",
        11, Enum.Font.GothamMedium, T.Staff)
    info.Size = UDim2.new(1, -22, 1, 0); info.Position = UDim2.new(0, 20, 0, 0)

    showToast("STAFF: " .. player.Name .. " (" .. reason .. ")", "🛡", T.Staff)
    playStaffAlert()
end

-- ============================================================
-- WINDOW CONTROLS
-- ============================================================
local function applyMin(state)
    isMinimized = state
    tween(MainFrame, {Size = state and W_MINI or W_FULL}, 0.3,
        Enum.EasingStyle.Back, state and Enum.EasingDirection.In or Enum.EasingDirection.Out)
    for _, ch in ipairs(MainFrame:GetChildren()) do
        if ch ~= TitleBar and ch ~= ShadowFrame and ch ~= GlassInner
        and ch:IsA("GuiObject") then ch.Visible = not state end
    end
    setBlur(not state and not isClosed)
    MinBtn.Text = state and "+" or "—"
end

Conn(MinBtn.MouseButton1Click, function() applyMin(not isMinimized) end)

local OpenBtn = mkBtn(ScreenGui, "🐾", 26, Enum.Font.GothamBold, T.Accent, T.Bg)
OpenBtn.Size     = UDim2.new(0, 58, 0, 58)
OpenBtn.Position = UDim2.new(0, 14, 0.5, -29)
OpenBtn.Visible  = false; OpenBtn.ZIndex = 10
uiCorner(OpenBtn, 29); uiStroke(OpenBtn, T.AccentDim, 2)
uiGrad(OpenBtn, T.AccentGlow, T.AccentDim, 45)
TweenService:Create(OpenBtn,
    TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
    {Size = UDim2.new(0, 62, 0, 62), Position = UDim2.new(0, 12, 0.5, -31)}):Play()

Conn(CloseBtn.MouseButton1Click, function()
    isClosed = true; isMinimized = false; setBlur(false)
    tween(MainFrame, {Size = UDim2.new(0,0,0,0)}, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In)
    task.delay(0.26, function()
        MainFrame.Visible = false; MainFrame.Size = W_FULL; OpenBtn.Visible = true
    end)
end)

Conn(OpenBtn.MouseButton1Click, function()
    if not isClosed then return end
    isClosed = false; MainFrame.Visible = true; MainFrame.Size = UDim2.new(0,0,0,0)
    tween(MainFrame, {Size = W_FULL}, 0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    OpenBtn.Visible = false; setBlur(true)
    showToast("FERAL v9 активирован!", "🐾", T.Accent)
end)

-- ============================================================
-- ESP SYSTEM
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
        bb.Size          = UDim2.new(0, 80, 0, 36)
        bb.AlwaysOnTop   = true
        bb.StudsOffset   = Vector3.new(0, 3, 0)
        bb.Adornee       = hrp
        bb.Parent        = CoreGui

        local distL = mkLabel(bb, "?", 10, Enum.Font.GothamBold, color,
            Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
        distL.Name = "DistLabel"
        distL.Size = UDim2.new(1, 0, 0, 14)
        distL.Position = UDim2.new(0, 0, 0, 2)
        distL.BackgroundTransparency = 1

        local hpBg = Instance.new("Frame")
        hpBg.Name = "HpBg"; hpBg.Size = UDim2.new(1, -6, 0, 5)
        hpBg.Position = UDim2.new(0, 3, 1, -8)
        hpBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
        hpBg.BackgroundTransparency = 0.3
        hpBg.BorderSizePixel = 0; hpBg.Parent = bb
        uiCorner(hpBg, 3)

        local hpFill = Instance.new("Frame")
        hpFill.Name = "HpFill"; hpFill.Size = UDim2.new(1, 0, 1, 0)
        hpFill.BackgroundColor3 = T.Success
        hpFill.BorderSizePixel = 0; hpFill.Parent = hpBg
        uiCorner(hpFill, 3)
    end

    ESPCache[model] = {hl = hl, bb = bb}
end

-- ============================================================
-- GAMEPLAY UTILITIES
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
    local t = c:FindFirstChildWhichIsA("Tool")
    if t then return t end
    return LP.Backpack:FindFirstChildWhichIsA("Tool")
end

local baseSpeed = 16
local function refreshBaseSpeed()
    local hum = getHum()
    if hum and hum.WalkSpeed > 0 and not State.SpeedBoost then
        baseSpeed = hum.WalkSpeed
    end
end

task.spawn(function()
    if not LP.Character then LP.CharacterAdded:Wait() end
    task.wait(2); refreshBaseSpeed()
end)
Conn(LP.CharacterAdded, function()
    task.wait(2); refreshBaseSpeed()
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

-- findPrompt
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
                local part = pp.Parent
                local pos
                if part:IsA("BasePart") then
                    pos = part.Position
                elseif part.Parent and part.Parent:IsA("Model") then
                    local h2 = part.Parent:FindFirstChild("HumanoidRootPart")
                        or part.Parent:FindFirstChildWhichIsA("BasePart")
                    if h2 then pos = h2.Position end
                end
                if pos then
                    local d = (pos - root.Position).Magnitude
                    if d < bestDist then bestPrompt = pp; bestDist = d end
                end
            end
        end
    end
    return bestPrompt
end

local function firePrompt(pp)
    if not pp or not pp.Parent then return end
    -- Method 1: ProximityPromptService:TriggerPrompt (Synapse/Xeno)
    local fired = false
    pcall(function()
        if ProximityPromptSvc and type(ProximityPromptSvc.TriggerPrompt) == "function" then
            ProximityPromptSvc:TriggerPrompt(pp)
            fired = true
        end
    end)
    if fired then return end
    -- Method 2: fireproximityprompt (Delta / Arceus X executor global)
    pcall(function()
        if type(fireproximityprompt) == "function" then
            fireproximityprompt(pp); fired = true
        end
    end)
    if fired then return end
    -- Method 3: InputObject simulation (универсальный fallback)
    pcall(function()
        local part = pp.Parent
        if part and part:IsA("BasePart") then
            -- Имитируем Triggered через RemoteEvent если доступно
            local re = part:FindFirstChildWhichIsA("RemoteEvent")
            if re then re:FireServer() end
        end
    end)
end

-- getNearestAmber — приоритет FeralAmberChunks
local AMBER_KW = {"amber","янтар","crystal","gem","node","pickup","feralamber","amberchunk"}

local function getNearestAmber()
    local root = getHRP()
    if not root then return nil end
    local best, bestDist = nil, math.huge

    local function tryObj(obj)
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return end
        local name = obj.Name:lower()
        local match = false
        for _, kw in ipairs(AMBER_KW) do
            if name:find(kw, 1, true) then match = true; break end
        end
        if not match then return end
        local pos
        if obj:IsA("BasePart") then pos = obj.Position
        else local bp = obj:FindFirstChildWhichIsA("BasePart"); if bp then pos = bp.Position end end
        if pos then
            local d = (pos - root.Position).Magnitude
            if d < bestDist then best = obj; bestDist = d end
        end
    end

    local chunksFolder = Workspace:FindFirstChild("FeralAmberChunks")
    if chunksFolder then
        for _, obj in ipairs(chunksFolder:GetChildren()) do tryObj(obj) end
        for _, obj in ipairs(chunksFolder:GetDescendants()) do tryObj(obj) end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do tryObj(obj) end
    for _, tag in ipairs({"Amber","amber","Crystal","gem","Resource","Collectible","Pickup"}) do
        for _, obj in ipairs(CollectionSvc:GetTagged(tag)) do tryObj(obj) end
    end

    return best, bestDist
end

-- ============================================================
-- FLY SYSTEM  — LinearVelocity + Attachment на HRP
-- ============================================================
local flyAtt  = nil
local flyLV   = nil
local flyConn = nil

-- Определяем какой физический объект доступен в этом экзекьюторе
local FLY_MODE = "none"  -- "lv" | "bv" | "none"
pcall(function()
    local test = Instance.new("LinearVelocity")
    test:Destroy()
    FLY_MODE = "lv"
end)
if FLY_MODE == "none" then
    pcall(function()
        local test = Instance.new("BodyVelocity")
        test:Destroy()
        FLY_MODE = "bv"
    end)
end

local function setFlyVelocity(vel)
    if not flyLV then return end
    pcall(function()
        if FLY_MODE == "lv" then
            flyLV.VectorVelocity = vel
        elseif FLY_MODE == "bv" then
            flyLV.Velocity = vel
        end
    end)
end

local function setupFly(hrp)
    pcall(function() if flyAtt  then flyAtt:Destroy()       end end)
    pcall(function() if flyLV   then flyLV:Destroy()        end end)
    pcall(function() if flyConn then flyConn:Disconnect()   end end)
    flyAtt = nil; flyLV = nil; flyConn = nil

    if FLY_MODE == "lv" then
        pcall(function()
            flyAtt = Instance.new("Attachment", hrp)
            flyLV  = Instance.new("LinearVelocity")
            flyLV.MaxForce       = math.huge
            flyLV.Attachment0    = flyAtt
            flyLV.RelativeTo     = Enum.ActuatorRelativeTo.World
            flyLV.VectorVelocity = Vector3.zero
            flyLV.Parent         = hrp
        end)
    elseif FLY_MODE == "bv" then
        pcall(function()
            flyLV = Instance.new("BodyVelocity")
            flyLV.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            flyLV.Velocity = Vector3.zero
            flyLV.Parent   = hrp
        end)
    end

    if not flyLV then return end  -- ни один метод не сработал

    local cam = Workspace.CurrentCamera
    flyConn = RunService.RenderStepped:Connect(function()
        if not State.FlyMode or not hrp or not hrp.Parent then
            setFlyVelocity(Vector3.zero); return
        end

        local spd = State.FlyFast and 120 or 60
        local cf  = cam.CFrame
        local dir = Vector3.zero
        local fw  = cf.LookVector
        local rt  = cf.RightVector
        local up  = Vector3.new(0, 1, 0)

        pcall(function()
            if UserInputSvc:IsKeyDown(Enum.KeyCode.W) then dir = dir + fw end
            if UserInputSvc:IsKeyDown(Enum.KeyCode.S) then dir = dir - fw end
            if UserInputSvc:IsKeyDown(Enum.KeyCode.A) then dir = dir - rt end
            if UserInputSvc:IsKeyDown(Enum.KeyCode.D) then dir = dir + rt end
            if UserInputSvc:IsKeyDown(Enum.KeyCode.Space) or UserInputSvc:IsKeyDown(Enum.KeyCode.Q) then
                dir = dir + up
            end
            if UserInputSvc:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputSvc:IsKeyDown(Enum.KeyCode.E) then
                dir = dir - up
            end
        end)

        if dir.Magnitude > 0 then
            dir = dir.Unit
            -- Raycast: обход склонов Y = земля+8
            pcall(function()
                local origin = hrp.Position
                local rp = RaycastParams.new()
                local result = Workspace:Raycast(origin, Vector3.new(0, -50, 0), rp)
                if result then
                    local groundY = result.Position.Y + 8
                    if origin.Y < groundY and dir.Y <= 0 then
                        local lift = math.clamp((groundY - origin.Y) / 8, 0, 1)
                        local ld = Vector3.new(dir.X, lift, dir.Z)
                        if ld.Magnitude > 0 then dir = ld.Unit end
                    end
                end
            end)
            setFlyVelocity(dir * spd)
        else
            setFlyVelocity(Vector3.zero)
        end
    end)
end

local function teardownFly()
    pcall(function() if flyConn then flyConn:Disconnect() end end); flyConn = nil
    pcall(function() if flyLV   then flyLV:Destroy()      end end); flyLV   = nil
    pcall(function() if flyAtt  then flyAtt:Destroy()     end end); flyAtt  = nil
end

-- FlyMode state watcher
local flyWasOn = false
Conn(RunService.Heartbeat, function()
    local now = State.FlyMode
    if now == flyWasOn then return end
    flyWasOn = now
    if now then
        local hrp = getHRP()
        if hrp then setupFly(hrp) end
    else
        teardownFly()
    end
end)

-- Re-setup fly on character respawn
Conn(LP.CharacterAdded, function(char)
    flyWasOn = false
    if State.FlyMode then
        pcall(function() char:WaitForChild("HumanoidRootPart", 10) end)
        task.wait(0.5)
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then setupFly(hrp); flyWasOn = true end
    end
end)

-- ============================================================
-- GAMEPLAY TICKS
-- ============================================================

-- InfStamina
local STAMINA_NAMES = {
    "Stamina","Energy","Endurance","Sprint","StaminaValue","Stamina_Value",
    "MaxStamina","Fatigue","Vigor","Breath","Exhaustion",
}
local function tickInfStamina()
    if not State.InfStamina then return end
    local c = getChar(); if not c then return end
    for _, name in ipairs(STAMINA_NAMES) do
        local v = c:FindFirstChild(name, true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            pcall(function()
                local cap = v:FindFirstChild("Max") or v:FindFirstChild("MaxValue")
                local maxVal = (cap and cap.Value) or 100
                if v.Value < maxVal * 0.98 then v.Value = maxVal end
            end)
        end
    end
    for _, name in ipairs({"Sprinting","IsSprinting","Sprint","CanSprint"}) do
        local v = c:FindFirstChild(name, true)
        if v and v:IsA("BoolValue") then
            pcall(function() if not v.Value then v.Value = true end end)
        end
    end
end

-- Speed
local function tickSpeed()
    local hum = getHum(); if not hum then return end
    pcall(function()
        local target = State.SpeedBoost and (baseSpeed * State.SpeedMult) or baseSpeed
        if math.abs(hum.WalkSpeed - target) > 0.05 then hum.WalkSpeed = target end
    end)
end

-- AutoSprint
local function tickAutoSprint()
    if not State.AutoSprint then return end
    local c = getChar(); if not c then return end
    for _, name in ipairs({"Sprinting","IsSprinting","Sprint"}) do
        local v = c:FindFirstChild(name, true)
        if v and v:IsA("BoolValue") then pcall(function() v.Value = true end) end
    end
end

-- Noclip
local function tickNoclip()
    if not State.Noclip then return end
    local c = getChar(); if not c then return end
    for _, part in ipairs(c:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
    end
end

-- ============================================================
-- KILLAURA — реальный ремоут WolfActions("Bite", tick())
-- Камера Scriptable, направление к цели, LinearVelocity сближение
-- ============================================================
local lastBite      = 0
local BITE_COOLDOWN = 0.30   -- 300 мс минимум между ударами
local BITE_DIST     = 6      -- максимальная дистанция удара (ст.)
local SAFE_APPROACH_SPD = 60 -- ст/с сближение (rubberbanding safe)

-- Attachment + LinearVelocity для KillAura движения (отдельно от Fly)
local kaAtt = nil
local kaLV  = nil

local function setKaVelocity(vel)
    if not kaLV then return end
    pcall(function()
        if FLY_MODE == "lv" then
            kaLV.VectorVelocity = vel
        elseif FLY_MODE == "bv" then
            kaLV.Velocity = vel
        end
    end)
end

local function ensureKaPhysics(hrp)
    if kaLV and kaLV.Parent then return end
    pcall(function() if kaAtt then kaAtt:Destroy() end end)
    pcall(function() if kaLV  then kaLV:Destroy()  end end)
    kaAtt = nil; kaLV = nil

    if FLY_MODE == "lv" then
        pcall(function()
            kaAtt = Instance.new("Attachment", hrp)
            kaLV  = Instance.new("LinearVelocity")
            kaLV.MaxForce       = math.huge
            kaLV.Attachment0    = kaAtt
            kaLV.RelativeTo     = Enum.ActuatorRelativeTo.World
            kaLV.VectorVelocity = Vector3.zero
            kaLV.Parent         = hrp
        end)
    elseif FLY_MODE == "bv" then
        pcall(function()
            kaLV = Instance.new("BodyVelocity")
            kaLV.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            kaLV.Velocity = Vector3.zero
            kaLV.Parent   = hrp
        end)
    end
end

local function tickKillAura()
    if not State.KillAura then
        setKaVelocity(Vector3.zero)
        return
    end

    local root = getHRP(); if not root then return end
    local char = getChar(); if not char then return end
    local target = getNearestNpc(State.KillAuraRange)
    if not target then
        setKaVelocity(Vector3.zero)
        return
    end

    local targetHRP = target:FindFirstChild("HumanoidRootPart")
    if not targetHRP then return end

    local targetPos = targetHRP.Position
    local myPos     = root.Position
    local dist      = (targetPos - myPos).Magnitude

    -- Hитбокс расширение
    if State.HitboxExpander then
        pcall(function()
            if not targetHRP:GetAttribute("FERAL_HitboxExpanded") then
                targetHRP:SetAttribute("FERAL_HitboxExpanded", true)
                targetHRP:SetAttribute("FERAL_HitboxOrig",
                    {targetHRP.Size.X, targetHRP.Size.Y, targetHRP.Size.Z})
            end
            targetHRP.Size = Vector3.new(18, 18, 18)
        end)
    end

    -- Физика сближения
    if not State.FlyMode then
        -- Только если FlyMode выключен (иначе fly управляет sLV)
        ensureKaPhysics(root)
        if dist > BITE_DIST then
            local dir = (targetPos - myPos)
            if dir.Magnitude > 0 then
                setKaVelocity(dir.Unit * SAFE_APPROACH_SPD)
            end
        else
            setKaVelocity(Vector3.zero)
        end
    end

    -- Поворот персонажа и камеры к цели
    pcall(function()
        root.CFrame = CFrame.new(myPos, Vector3.new(targetPos.X, myPos.Y, targetPos.Z))
    end)

    -- Камера Scriptable для прохождения серверной проверки направления
    local cam = Workspace.CurrentCamera
    if cam.CameraType ~= Enum.CameraType.Scriptable then
        cam.CameraType = Enum.CameraType.Scriptable
    end
    pcall(function()
        cam.CFrame = CFrame.new(myPos + Vector3.new(0, 5, 0), targetPos)
    end)

    -- Удар через WolfActions("Bite", tick())
    if dist <= BITE_DIST then
        local now = tick()
        if now - lastBite >= BITE_COOLDOWN then
            lastBite = now
            fireRemote("WolfActions", "Bite", now)
            -- Fallback: tool:Activate() если ремоут не нашёлся
            if not Remote["WolfActions"] then
                pcall(function()
                    local tool = char:FindFirstChildWhichIsA("Tool")
                    if tool then tool:Activate() end
                end)
            end
        end
    end
end

-- Восстановление камеры при выключении KillAura
local kaWasOn = false
Conn(RunService.Heartbeat, function()
    local now = State.KillAura
    if now == kaWasOn then return end
    kaWasOn = now
    if not now then
        setKaVelocity(Vector3.zero)
        pcall(function()
            local cam = Workspace.CurrentCamera
            if cam.CameraType == Enum.CameraType.Scriptable then
                cam.CameraType = Enum.CameraType.Custom
            end
        end)
    end
end)

-- BiteReach
local function tickBiteReach()
    local tool = getTool(); if not tool then return end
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
                    if orig then part.Size = Vector3.new(orig[1]*3, orig[2]*3, orig[3]*3) end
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

-- AutoEat / AutoDrink
local EAT_KEYWORDS   = {"eat","food","meat","grass","berry","fruit","consume","feed","carcass","prey","flesh"}
local DRINK_KEYWORDS = {"drink","water","thirst","sip","pond","river","stream","lake","puddle"}

local function tickAutoEat()
    if not State.AutoEat then return end
    local pp = findPrompt(EAT_KEYWORDS); if pp then firePrompt(pp) end
end
local function tickAutoDrink()
    if not State.AutoDrink then return end
    local pp = findPrompt(DRINK_KEYWORDS); if pp then firePrompt(pp) end
end

-- AutoHunt: движение к NPC + KillAura
local function tickAutoHunt()
    if not State.AutoHunt then return end
    local root = getHRP(); if not root then return end
    local target = getNearestNpc(State.KillAuraRange + 20)
    if not target then return end
    local hrp = target:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local hum = getHum(); if not hum then return end
    local dist = (hrp.Position - root.Position).Magnitude
    if dist > 8 then
        pcall(function()
            hum:MoveTo(hrp.Position + Vector3.new(math.random(-3,3), 0, math.random(-3,3)))
        end)
    else
        tickKillAura()
    end
end

-- AutoHeal
local function tickAutoHeal()
    if not State.AutoHeal then return end
    local hum = getHum(); if not hum then return end
    local hp = hum.Health; local maxHp = hum.MaxHealth
    if maxHp <= 0 then return end
    local pct = hp / maxHp * 100
    if pct >= State.AutoHealThresh then return end
    local pp = findPrompt({"heal","health","regen","medicine","herb","cure","restore","recover"})
    if pp then firePrompt(pp); return end
    local c = getChar(); if not c then return end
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

-- AutoAmber — FeralAmber(chunk) + промпт fallback
local AMBER_PP_KW = {"amber","collect","pick","gather","gem","crystal","resource","mine","янтар"}

local function tickAutoAmber()
    if not State.AutoAmber then return end

    -- 1) FeralAmber через ближайший chunk
    local best, dist = getNearestAmber()
    if best and dist and dist < 8 then
        -- Нашли chunk в зоне досягаемости — fire remote
        fireRemote("FeralAmber", best)
    end

    -- 2) ProximityPrompt fallback (всегда)
    local pp = findPrompt(AMBER_PP_KW)
    if pp then firePrompt(pp) end
end

-- TeleportAmber
local tpAmberCooldown = 0
local function tickTeleportAmber()
    if not State.TeleportAmber then return end
    tpAmberCooldown = tpAmberCooldown - 1
    if tpAmberCooldown > 0 then return end
    tpAmberCooldown = 6  -- ~1.8 с при 0.3 с slow tick

    local root = getHRP(); if not root then return end
    local target, dist = getNearestAmber()
    if not target then return end
    if dist and dist > 6 then
        local pos
        if target:IsA("BasePart") then pos = target.Position
        else local bp = target:FindFirstChildWhichIsA("BasePart"); if bp then pos = bp.Position end end
        if pos then
            pcall(function() root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)) end)
        end
    end
end

-- AutoQuest
local QUEST_KW = {"quest","task","daily","mission","objective","bounty"}
local function tickAutoQuest()
    if not State.AutoQuest then return end
    local pp = findPrompt(QUEST_KW); if pp then firePrompt(pp) end
end

-- AutoClaim — FeralRewards() без аргументов (из дампа: работает стабильно)
local claimCooldown = 0
local function tickAutoClaim()
    if not State.AutoClaim then return end
    claimCooldown = claimCooldown - 1
    if claimCooldown > 0 then return end
    claimCooldown = 20  -- ~6 с
    fireRemote("FeralRewards")
    local pp = findPrompt({"claim","reward","complete","finish","collect reward","redeem"})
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
-- VISUAL / ENVIRONMENT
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
        if State.AlwaysDay  then Lighting.ClockTime = 12 end
        if State.NoFog      then Lighting.FogEnd = 1e9; Lighting.FogStart = 1e9 end
        if State.Fullbright then
            Lighting.Ambient        = Color3.new(1,1,1)
            Lighting.OutdoorAmbient = Color3.new(1,1,1)
            Lighting.Brightness     = 2
        end
    end)
end

-- ============================================================
-- STAFF DETECT
-- ============================================================
local creatorId   = 0
local creatorType = Enum.CreatorType.User
pcall(function() creatorId   = game.CreatorId   end)
pcall(function() creatorType = game.CreatorType  end)

local ROBLOX_STAFF_IDS = {
    [1]        = "Roblox (системный)",
    [156]      = "Roblox Admin",
    [19268513] = "Roblox",
}

local STAFF_PATTERNS = {
    "mod","admin","staff","elasmonian","dev","owner","game_","roblox","moderator","support",
}

local function checkStaffPatterns(name)
    local lower = name:lower()
    for _, pat in ipairs(STAFF_PATTERNS) do
        if lower:find(pat, 1, true) then return pat end
    end
end

local function evaluatePlayer(player)
    if not State.StaffDetect or player == LP then return end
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
            if rank >= 200 then addStaffEntry(player, "Топ-ранг: " .. rank) end
        end)
    end
end

for _, pl in ipairs(Players:GetPlayers()) do task.defer(evaluatePlayer, pl) end
Conn(Players.PlayerAdded,    function(pl) task.wait(1); evaluatePlayer(pl) end)
Conn(Players.PlayerRemoving, function(pl) detectedStaff[pl.UserId] = nil end)

-- ============================================================
-- ESP TICK  (рефреш 4 Гц = 0.25 с)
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
                            local hpBg   = d.bb:FindFirstChild("HpBg")
                            local hpFill = hpBg and hpBg:FindFirstChild("HpFill")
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
    for _, m in ipairs(toRemove) do removeESP(m) end

    -- Players
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            if State.PlayerESP then applyESP(pl.Character, T.ESPPlayer)
            else removeESP(pl.Character) end
        end
    end

    -- World
    local char = getChar()
    for _, m in ipairs(Workspace:GetChildren()) do
        if m:IsA("Model") and m ~= char and not Players:GetPlayerFromCharacter(m) then
            local hum  = m:FindFirstChildWhichIsA("Humanoid")
            local name = m.Name:lower()
            local function hasKw(list)
                for _, kw in ipairs(list) do
                    if name:find(kw, 1, true) then return true end
                end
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

    -- Amber ESP в workspace
    if State.AmberESP then
        local chunksFolder = Workspace:FindFirstChild("FeralAmberChunks")
        if chunksFolder then
            for _, obj in ipairs(chunksFolder:GetChildren()) do
                applyESP(obj, T.ESPAmber)
            end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") or obj:IsA("BasePart") then
                local n = obj.Name:lower()
                if n:find("amber") or n:find("crystal") or n:find("gem") or n:find("янтар") then
                    applyESP(obj, T.ESPAmber)
                end
            end
        end
    end
end

-- ============================================================
-- FPS COUNTER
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
-- MAIN LOOP
-- ============================================================
local slowClock = 0
local SLOW_INT  = 0.3   -- 0.3 с вместо 0.5

-- Fast loop (Heartbeat)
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

-- Noclip на Stepped (до физики)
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
-- OPEN ANIMATION
-- ============================================================
task.defer(function()
    tween(MainFrame, {Size = W_FULL}, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    setBlur(true)
    task.wait(0.5)
    showToast("FERAL v9  загружен!", "🐾", T.Accent)
end)

-- ============================================================
-- UNLOAD
-- ============================================================
local function Unload()
    -- Восстановление освещения
    pcall(function()
        if origFogEnd   then Lighting.FogEnd         = origFogEnd   end
        if origFogStart then Lighting.FogStart        = origFogStart end
        if origAmbient  then Lighting.Ambient         = origAmbient  end
        if origOutdoor  then Lighting.OutdoorAmbient  = origOutdoor  end
        if origBright   then Lighting.Brightness      = origBright   end
        if origTime     then Lighting.ClockTime       = origTime     end
    end)
    -- Восстановление скорости
    pcall(function()
        local hum = getHum()
        if hum then hum.WalkSpeed = baseSpeed end
    end)
    -- Восстановление коллизий
    pcall(function()
        local c = getChar(); if not c then return end
        for _, part in ipairs(c:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
    end)
    -- Восстановление хитбоксов NPC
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
    -- Восстановление BiteReach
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
    -- Восстановление камеры
    pcall(function()
        local cam = Workspace.CurrentCamera
        if cam.CameraType == Enum.CameraType.Scriptable then
            cam.CameraType = Enum.CameraType.Custom
        end
    end)
    -- Fly teardown
    teardownFly()
    -- KillAura physics teardown
    setKaVelocity(Vector3.zero)
    pcall(function() if kaLV  then kaLV:Destroy()  end end)
    pcall(function() if kaAtt then kaAtt:Destroy() end end)

    DisconnectAll()
    clearESP()
    setBlur(false)
    pcall(function() Blur:Destroy() end)
    pcall(function() ScreenGui:Destroy() end)
    pcall(function()
        if _genv then
            _genv.FERAL_V9_LOADED = false
            _genv.FERAL_V9_UNLOAD = nil
        end
    end)
end

pcall(function() if _genv then _genv.FERAL_V9_UNLOAD = Unload end end)

Conn(UserInputSvc.InputBegan, function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Delete then Unload() end
end)
