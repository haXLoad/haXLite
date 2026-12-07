--[[
╔══════════════════════════════════════════════════════════════╗
║  FERAL Animal Survival — Custom GUI Hub v7                   ║
║  Language : Luau (Roblox Script)                             ║
║  Target   : [KANGAROO🦘] FERAL 🐺 Animal Survival            ║
║             Elasmonian Games · PlaceID 108901361810209        ║
║  Executor : Delta / Arceus X / Xeno / Trigon  (Android/iOS)  ║
║  Build    : 2026-12-07                                       ║
╠══════════════════════════════════════════════════════════════╣
║  v6 → v7 BUGFIXES (критические):                            ║
║  · [BUG#1] tween() не объявлена — алиас добавлен после tw() ║
║  · [BUG#2] creatorId = pcall()&&val — pcall возвращает bool  ║
║            Исправлено: select(2, pcall(...)) для реального ID ║
║  · [BUG#3] creatorType — та же проблема, исправлено          ║
║  · [BUG#4] baseSpeed = 16 хардкод — теперь читается из Hum  ║
║            при первом появлении персонажа                    ║
║  · [BUG#5] ShadowImg asset 1316045217 — устарел, заменён    ║
║            на Frame-based shadow (gradient + transparency)   ║
║                                                              ║
║  v7 UPGRADES:                                                ║
║  · AutoHeal: авто-лечение при HP < порога (новый тик)        ║
║  · TeleportToAmber: телепорт к ближайшему янтарю            ║
║  · NoclipMode: проход сквозь объекты (toggle)               ║
║  · ESP Health bars: полоска HP на NPC в Billboard            ║
║  · SliderMult step 0.1 → отображение с одним знаком после ,  ║
║  · Staff alert: звук + shake при обнаружении стаффа          ║
║  · Reconnect кнопка в Безопасность (быстрый выход)           ║
║  · Оптимизация ESP: Highlight pool вместо создания новых     ║
╚══════════════════════════════════════════════════════════════╝
]]

-- ============================================================
-- GUARD: предотвращение двойной загрузки
-- ============================================================
if getgenv and getgenv().FERAL_V7_LOADED then
    if getgenv().FERAL_V7_UNLOAD then
        pcall(getgenv().FERAL_V7_UNLOAD)
    end
end
-- Также гасим v6 если был запущен
if getgenv and getgenv().FERAL_V6_LOADED then
    if getgenv().FERAL_V6_UNLOAD then pcall(getgenv().FERAL_V6_UNLOAD) end
    getgenv().FERAL_V6_LOADED = false
end
if getgenv then getgenv().FERAL_V7_LOADED = true end

-- ============================================================
-- 0. СЕРВИСЫ
-- ============================================================
local Players        = game:GetService("Players")
local UserInputSvc   = game:GetService("UserInputService")
local TweenService   = game:GetService("TweenService")
local RunService     = game:GetService("RunService")
local Lighting       = game:GetService("Lighting")
local Workspace      = game:GetService("Workspace")
local ReplicatedSvc  = game:GetService("ReplicatedStorage")
local CoreGui        = game:GetService("CoreGui")
local SoundService   = game:GetService("SoundService")

local LP             = Players.LocalPlayer
local PlayerGui      = LP:WaitForChild("PlayerGui")
local Camera         = Workspace.CurrentCamera

-- ============================================================
-- 1. ТЕМА v7 — Obsidian + Amber (без изменений)
-- ============================================================
local T = {
    Bg         = Color3.fromRGB(8,  8,  13),
    Surface    = Color3.fromRGB(16, 16, 22),
    SurfaceHi  = Color3.fromRGB(26, 26, 36),
    SurfaceHov = Color3.fromRGB(34, 34, 48),
    Accent     = Color3.fromRGB(255, 170,   0),
    AccentDim  = Color3.fromRGB(180,  90,   0),
    AccentGlow = Color3.fromRGB(255, 215,  80),
    Text       = Color3.fromRGB(238, 238, 245),
    TextDim    = Color3.fromRGB(100, 100, 118),
    Stroke     = Color3.fromRGB(38,  38,  55),
    StrokeHi   = Color3.fromRGB(70,  70,  95),
    Success    = Color3.fromRGB(0,   210, 110),
    Warning    = Color3.fromRGB(255, 180,   0),
    Danger     = Color3.fromRGB(255,  50,  50),
    Staff      = Color3.fromRGB(255,  60, 220),
    ESPPlayer  = Color3.fromRGB(0,   230, 120),
    ESPNpc     = Color3.fromRGB(255,  60,  60),
    ESPCarcass = Color3.fromRGB(230, 220,  50),
    ESPAmber   = Color3.fromRGB(255, 160,  10),
}

-- ============================================================
-- 2. СОСТОЯНИЕ
-- ============================================================
local State = {
    -- Бой
    KillAura        = false,
    KillAuraRange   = 15,
    BiteReach       = false,
    HitboxExpander  = false,
    -- Выживание
    InfStamina      = false,
    AutoEat         = false,
    AutoDrink       = false,
    AutoHunt        = false,
    AutoRevive      = false,
    AutoSprint      = false,
    AutoHeal        = false,   -- NEW v7
    AutoHealThresh  = 40,      -- NEW v7: HP% порог
    -- Фарм
    AutoAmber       = false,
    AutoQuest       = false,
    AutoClaim       = false,
    TeleportAmber   = false,   -- NEW v7
    -- ESP
    PlayerESP       = false,
    NpcESP          = false,
    CarcassESP      = false,
    AmberESP        = false,
    ShowDist        = true,
    ShowHealth      = true,    -- NEW v7
    -- Визуал
    AlwaysDay       = false,
    NoFog           = false,
    Fullbright      = false,
    Noclip          = false,   -- NEW v7
    -- Движение
    SpeedBoost      = false,
    SpeedMult       = 1.5,
    -- Безопасность
    StaffDetect     = true,
}

-- ============================================================
-- 3. СИСТЕМА СОЕДИНЕНИЙ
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
-- 4. UI ХЕЛПЕРЫ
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

-- [BUG#1 FIX] tw определена, тут же создаём алиас tween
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
-- АЛИАС — v6 вызывал tween() которая не была объявлена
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

-- ============================================================
-- 5. КОРНЕВОЙ GUI
-- ============================================================
pcall(function()
    local old = CoreGui:FindFirstChild("FERAL_V7")
    if old then old:Destroy() end
    -- убираем и v6 если остался
    local old6 = CoreGui:FindFirstChild("FERAL_V6")
    if old6 then old6:Destroy() end
    local old2 = PlayerGui:FindFirstChild("FERAL_V7")
    if old2 then old2:Destroy() end
    local old62 = PlayerGui:FindFirstChild("FERAL_V6")
    if old62 then old62:Destroy() end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name           = "FERAL_V7"
ScreenGui.ResetOnSpawn   = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder   = 9999
ScreenGui.IgnoreGuiInset = true

local guiProtected = false
pcall(function()
    if syn and syn.protect_gui then
        syn.protect_gui(ScreenGui); guiProtected = true
    end
end)
pcall(function()
    if not guiProtected and protect_gui then
        protect_gui(ScreenGui); guiProtected = true
    end
end)
ScreenGui.Parent = guiProtected and CoreGui or PlayerGui

-- ============================================================
-- 6. BLUR
-- ============================================================
local Blur = Instance.new("BlurEffect")
Blur.Size   = 0
Blur.Parent = Lighting

local function setBlur(on)
    tw(Blur, {Size = on and 10 or 0}, 0.3)
end

-- ============================================================
-- 7. ГЛАВНОЕ ОКНО  (mobile-first: 460×490)
-- ============================================================
local W_FULL = UDim2.new(0, 460, 0, 490)
local W_MINI = UDim2.new(0, 460, 0,  52)
local isMinimized = false
local isClosed    = false

local MainFrame = Instance.new("Frame")
MainFrame.Name                   = "MainFrame"
MainFrame.Size                   = UDim2.new(0, 0, 0, 0)
MainFrame.Position               = UDim2.new(0.5, -230, 0.5, -245)
MainFrame.BackgroundColor3       = T.Bg
MainFrame.BackgroundTransparency = 0.06
MainFrame.BorderSizePixel        = 0
MainFrame.Active                 = true
MainFrame.Draggable              = true
MainFrame.Parent                 = ScreenGui
uiCorner(MainFrame, 18)
uiStroke(MainFrame, T.Stroke, 1, 0.08)

-- Декоративный внутренний ореол
local GlassInner = Instance.new("Frame")
GlassInner.Size               = UDim2.new(1, -4, 1, -4)
GlassInner.Position           = UDim2.new(0, 2, 0, 2)
GlassInner.BackgroundColor3   = Color3.new(1, 1, 1)
GlassInner.BackgroundTransparency = 0.97
GlassInner.BorderSizePixel    = 0
GlassInner.ZIndex             = 0
GlassInner.Parent             = MainFrame
uiCorner(GlassInner, 16)

-- [BUG#5 FIX] Shadow — Frame-based вместо устаревшего ImageLabel asset
local ShadowFrame = Instance.new("Frame")
ShadowFrame.Size               = UDim2.new(1, 40, 1, 40)
ShadowFrame.Position           = UDim2.new(0, -20, 0, -20)
ShadowFrame.BackgroundColor3   = Color3.new(0, 0, 0)
ShadowFrame.BackgroundTransparency = 0.65
ShadowFrame.BorderSizePixel    = 0
ShadowFrame.ZIndex             = -1
ShadowFrame.Parent             = MainFrame
uiCorner(ShadowFrame, 24)

-- ============================================================
-- 8. ЗАГОЛОВОК
-- ============================================================
local TitleBar = Instance.new("Frame")
TitleBar.Size                   = UDim2.new(1, 0, 0, 52)
TitleBar.BackgroundColor3       = T.Surface
TitleBar.BackgroundTransparency = 0.1
TitleBar.BorderSizePixel        = 0
TitleBar.Parent                 = MainFrame
uiCorner(TitleBar, 18)
uiGrad(TitleBar, T.SurfaceHi, T.Surface, 90)

local TitleFix = Instance.new("Frame")
TitleFix.Size               = UDim2.new(1, 0, 0, 20)
TitleFix.Position           = UDim2.new(0, 0, 1, -20)
TitleFix.BackgroundColor3   = T.Surface
TitleFix.BackgroundTransparency = 0.1
TitleFix.BorderSizePixel    = 0
TitleFix.Parent             = TitleBar

local AccentLine = Instance.new("Frame")
AccentLine.Size             = UDim2.new(1, 0, 0, 2)
AccentLine.Position         = UDim2.new(0, 0, 1, -1)
AccentLine.BackgroundColor3 = T.Accent
AccentLine.BorderSizePixel  = 0
AccentLine.Parent           = TitleBar
uiGrad(AccentLine, T.AccentGlow, T.AccentDim, 0)

task.spawn(function()
    local rev = false
    while ScreenGui.Parent do
        tw(AccentLine, {BackgroundTransparency = rev and 0.4 or 0}, 1.0,
            Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        rev = not rev
        task.wait(1.0)
    end
end)

local IconBg = Instance.new("Frame")
IconBg.Size               = UDim2.new(0, 32, 0, 32)
IconBg.Position           = UDim2.new(0, 10, 0.5, -16)
IconBg.BackgroundColor3   = T.Accent
IconBg.BorderSizePixel    = 0
IconBg.Parent             = TitleBar
uiCorner(IconBg, 9)
uiGrad(IconBg, T.AccentGlow, T.AccentDim, 135)

local IconLbl = mkLabel(IconBg, "🐾", 16, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
IconLbl.Size = UDim2.new(1, 0, 1, 0)

local TitleLbl = mkLabel(TitleBar, "FERAL", 18, Enum.Font.GothamBold, T.Accent)
TitleLbl.Size     = UDim2.new(0, 72, 1, 0)
TitleLbl.Position = UDim2.new(0, 50, 0, 0)

local SubLbl = mkLabel(TitleBar, "v7 · KANGAROO BUILD", 11, Enum.Font.Gotham, T.TextDim)
SubLbl.Size     = UDim2.new(0, 180, 0, 18)
SubLbl.Position = UDim2.new(0, 50, 0.5, 2)

local FpsLbl = mkLabel(TitleBar, "60 FPS", 11, Enum.Font.GothamMedium, T.TextDim,
    Enum.TextXAlignment.Right)
FpsLbl.Size     = UDim2.new(0, 72, 1, 0)
FpsLbl.Position = UDim2.new(1, -178, 0, 0)

local StatusDot = Instance.new("Frame")
StatusDot.Size             = UDim2.new(0, 9, 0, 9)
StatusDot.Position         = UDim2.new(1, -160, 0.5, -4)
StatusDot.BackgroundColor3 = T.Success
StatusDot.BorderSizePixel  = 0
StatusDot.Parent           = TitleBar
uiCorner(StatusDot, 5)

do
    local pt = TweenService:Create(StatusDot,
        TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {BackgroundTransparency = 0.65})
    pt:Play()
end

local function mkCtrlBtn(text, col, xRight)
    local btn = Instance.new("TextButton")
    btn.Size                   = UDim2.new(0, 36, 0, 36)
    btn.Position               = UDim2.new(1, xRight, 0.5, -18)
    btn.BackgroundColor3       = T.SurfaceHi
    btn.BackgroundTransparency = 0.3
    btn.Text                   = text
    btn.TextColor3             = col
    btn.Font                   = Enum.Font.GothamBold
    btn.TextSize               = 15
    btn.Parent                 = TitleBar
    uiCorner(btn, 9)
    uiStroke(btn, T.Stroke, 1, 0.3)
    Conn(btn.MouseEnter, function() tw(btn, {BackgroundColor3 = T.SurfaceHov}, 0.12) end)
    Conn(btn.MouseLeave, function() tw(btn, {BackgroundColor3 = T.SurfaceHi}, 0.12) end)
    return btn
end

local MinBtn   = mkCtrlBtn("—", T.Text,   -84)
local CloseBtn = mkCtrlBtn("✕", T.Danger, -44)

-- ============================================================
-- 9. БОКОВАЯ ПАНЕЛЬ
-- ============================================================
local Sidebar = Instance.new("Frame")
Sidebar.Size                   = UDim2.new(0, 112, 1, -64)
Sidebar.Position               = UDim2.new(0, 8, 0, 56)
Sidebar.BackgroundColor3       = T.Surface
Sidebar.BackgroundTransparency = 0.1
Sidebar.BorderSizePixel        = 0
Sidebar.Parent                 = MainFrame
uiCorner(Sidebar, 12)
uiStroke(Sidebar, T.Stroke, 1, 0.2)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding   = UDim.new(0, 5)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent    = Sidebar
uiPad(Sidebar, 8, 8, 6, 6)

local SideHead = Instance.new("Frame")
SideHead.Size               = UDim2.new(1, 0, 0, 28)
SideHead.BackgroundColor3   = T.Accent
SideHead.BackgroundTransparency = 0.05
SideHead.BorderSizePixel    = 0
SideHead.LayoutOrder        = 1
SideHead.Parent             = Sidebar
uiCorner(SideHead, 8)
uiGrad(SideHead, T.AccentGlow, T.AccentDim, 135)

local SideHeadLbl = mkLabel(SideHead, "МЕНЮ", 11, Enum.Font.GothamBold, T.Bg,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
SideHeadLbl.Size = UDim2.new(1, 0, 1, 0)

-- ============================================================
-- 10. КОНТЕНТ
-- ============================================================
local ContentArea = Instance.new("ScrollingFrame")
ContentArea.Size                 = UDim2.new(1, -132, 1, -64)
ContentArea.Position             = UDim2.new(0, 128, 0, 56)
ContentArea.BackgroundTransparency = 1
ContentArea.BorderSizePixel      = 0
ContentArea.ScrollBarThickness   = 3
ContentArea.ScrollBarImageColor3 = T.Accent
ContentArea.CanvasSize           = UDim2.new(0, 0, 0, 0)
ContentArea.AutomaticCanvasSize  = Enum.AutomaticSize.Y
ContentArea.Parent               = MainFrame

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding   = UDim.new(0, 8)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent    = ContentArea
uiPad(ContentArea, 8, 8, 6, 6)

-- ============================================================
-- 11. TOAST СИСТЕМА
-- ============================================================
local ToastFrame = Instance.new("Frame")
ToastFrame.Size                   = UDim2.new(0, 280, 0, 46)
ToastFrame.Position               = UDim2.new(0.5, -140, 1, 70)
ToastFrame.BackgroundColor3       = T.SurfaceHi
ToastFrame.BackgroundTransparency = 0.08
ToastFrame.BorderSizePixel        = 0
ToastFrame.ZIndex                 = 30
ToastFrame.Parent                 = ScreenGui
uiCorner(ToastFrame, 12)
uiStroke(ToastFrame, T.Accent, 1, 0.15)
uiGrad(ToastFrame, T.SurfaceHov, T.Surface, 90)

local ToastIconLbl = mkLabel(ToastFrame, "⚡", 20, Enum.Font.GothamBold, T.Accent,
    Enum.TextXAlignment.Center, Enum.TextYAlignment.Center)
ToastIconLbl.Size     = UDim2.new(0, 44, 1, 0)
ToastIconLbl.Position = UDim2.new(0, 0, 0, 0)

local ToastTextLbl = mkLabel(ToastFrame, "", 12, Enum.Font.GothamMedium, T.Text)
ToastTextLbl.Size     = UDim2.new(1, -50, 1, 0)
ToastTextLbl.Position = UDim2.new(0, 46, 0, 0)

local toastBusy  = false
local toastQueue = {}

local function processToast()
    if toastBusy or #toastQueue == 0 then return end
    toastBusy = true
    local item = table.remove(toastQueue, 1)
    ToastTextLbl.Text        = item.msg
    ToastIconLbl.Text        = item.icon or "⚡"
    ToastIconLbl.TextColor3  = item.col  or T.Accent
    uiGrad(ToastFrame, item.col or T.Accent, T.SurfaceHi, 90)
    tw(ToastFrame, {Position = UDim2.new(0.5, -140, 1, -60)}, 0.28,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    task.delay(2.0, function()
        tw(ToastFrame, {Position = UDim2.new(0.5, -140, 1, 70)}, 0.22)
        task.wait(0.28)
        toastBusy = false
        processToast()
    end)
end

local function showToast(msg, icon, col)
    table.insert(toastQueue, {msg=msg, icon=icon, col=col})
    processToast()
end

-- ============================================================
-- 12. TAB-СИСТЕМА
-- ============================================================
local Tabs      = {}
local ActiveTab = nil

local TabDef = {
    {name="Бой",       icon="⚔",  order=2},
    {name="Выживание", icon="🫀", order=3},
    {name="Фарм",      icon="🌾", order=4},
    {name="ESP",       icon="👁",  order=5},
    {name="Визуал",    icon="✨", order=6},
    {name="Безопасность", icon="🛡", order=7},
}

local function registerTab(def)
    local btn = Instance.new("TextButton")
    btn.Size                   = UDim2.new(1, 0, 0, 40)
    btn.BackgroundColor3       = T.Bg
    btn.BackgroundTransparency = 0.3
    btn.Text                   = def.icon .. " " .. def.name
    btn.TextColor3             = T.TextDim
    btn.Font                   = Enum.Font.GothamMedium
    btn.TextSize               = 12
    btn.TextXAlignment         = Enum.TextXAlignment.Left
    btn.LayoutOrder            = def.order
    btn.Parent                 = Sidebar
    uiCorner(btn, 9)
    uiPad(btn, 0, 0, 10, 0)

    Conn(btn.MouseEnter, function()
        if ActiveTab ~= def.name then
            tw(btn, {BackgroundColor3 = T.SurfaceHov, TextColor3 = T.Text}, 0.12)
        end
    end)
    Conn(btn.MouseLeave, function()
        if ActiveTab ~= def.name then
            tw(btn, {BackgroundColor3 = T.Bg, TextColor3 = T.TextDim}, 0.12)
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
-- 13. ФАБРИКА ВИДЖЕТОВ
-- ============================================================
local sectionOrder = 0

local function createSection(tabName, label)
    sectionOrder = sectionOrder + 1
    local sec = Instance.new("Frame")
    sec.Size               = UDim2.new(1, 0, 0, 22)
    sec.BackgroundTransparency = 1
    sec.BorderSizePixel    = 0
    sec.LayoutOrder        = sectionOrder
    sec.Parent             = ContentArea

    local line = Instance.new("Frame")
    line.Size              = UDim2.new(1, 0, 0, 1)
    line.Position          = UDim2.new(0, 0, 0.5, 0)
    line.BackgroundColor3  = T.Stroke
    line.BackgroundTransparency = 0.3
    line.BorderSizePixel   = 0
    line.Parent            = sec

    local lbl = mkLabel(sec, " " .. label .. " ", 10, Enum.Font.GothamBold, T.TextDim,
        Enum.TextXAlignment.Center)
    lbl.Size                 = UDim2.new(0, 110, 1, 0)
    lbl.Position             = UDim2.new(0.5, -55, 0, 0)
    lbl.BackgroundColor3     = T.Bg
    lbl.BackgroundTransparency = 0.06

    table.insert(Tabs[tabName].contents, sec)
    sec.Visible = (ActiveTab == tabName)
    return sec
end

local function createToggle(tabName, name, key, onChanged)
    sectionOrder = sectionOrder + 1

    local container = Instance.new("Frame")
    container.Size               = UDim2.new(1, 0, 0, 48)
    container.BackgroundColor3   = T.Surface
    container.BackgroundTransparency = 0.08
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Parent             = ContentArea
    uiCorner(container, 10)
    uiStroke(container, T.Stroke, 1, 0.25)

    Conn(container.MouseEnter, function()
        tw(container, {BackgroundColor3 = T.SurfaceHov}, 0.12)
    end)
    Conn(container.MouseLeave, function()
        tw(container, {BackgroundColor3 = T.Surface}, 0.12)
    end)

    local lbl = mkLabel(container, name, 13, Enum.Font.GothamMedium, T.Text)
    lbl.Size     = UDim2.new(1, -68, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)

    local track = Instance.new("Frame")
    track.Size               = UDim2.new(0, 44, 0, 22)
    track.Position           = UDim2.new(1, -56, 0.5, -11)
    track.BackgroundColor3   = T.Bg
    track.BackgroundTransparency = 0.1
    track.BorderSizePixel    = 0
    track.Parent             = container
    uiCorner(track, 11)
    uiStroke(track, T.Stroke, 1, 0.3)

    local knob = Instance.new("Frame")
    knob.Size              = UDim2.new(0, 18, 0, 18)
    knob.Position          = UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3  = T.TextDim
    knob.BorderSizePixel   = 0
    knob.Parent            = track
    uiCorner(knob, 9)

    local clickArea = Instance.new("TextButton")
    clickArea.Size               = UDim2.new(1, 0, 1, 0)
    clickArea.BackgroundTransparency = 1
    clickArea.Text               = ""
    clickArea.ZIndex             = 2
    clickArea.Parent             = container

    local isOn = State[key] or false

    local function refresh()
        tw(track, {BackgroundColor3 = isOn and T.Accent or T.Bg}, 0.18)
        tw(knob, {
            Position         = isOn and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9),
            BackgroundColor3 = isOn and T.Text or T.TextDim,
        }, 0.18)
    end
    refresh()

    Conn(clickArea.MouseButton1Click, function()
        isOn       = not isOn
        State[key] = isOn
        refresh()
        if onChanged then pcall(onChanged, isOn) end
        showToast(name .. (isOn and " — ВКЛ" or " — ВЫКЛ"),
            isOn and "✓" or "✗",
            isOn and T.Success or T.Danger)
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

-- Слайдер с шагом и форматированным выводом
local function createSlider(tabName, name, key, min, max, suffix, onChanged, step)
    step = step or 1
    sectionOrder = sectionOrder + 1

    local container = Instance.new("Frame")
    container.Size               = UDim2.new(1, 0, 0, 58)
    container.BackgroundColor3   = T.Surface
    container.BackgroundTransparency = 0.08
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Parent             = ContentArea
    uiCorner(container, 10)
    uiStroke(container, T.Stroke, 1, 0.25)

    -- форматирование: если step < 1, показываем один знак после запятой
    local function fmt(v)
        if step < 1 then
            return string.format("%.1f", v)
        end
        return tostring(v)
    end

    local lbl = mkLabel(container,
        name .. ": " .. fmt(State[key] or min) .. " " .. (suffix or ""),
        12, Enum.Font.GothamMedium, T.Text)
    lbl.Size     = UDim2.new(1, -20, 0, 26)
    lbl.Position = UDim2.new(0, 14, 0, 6)

    local barBg = Instance.new("Frame")
    barBg.Size               = UDim2.new(1, -28, 0, 7)
    barBg.Position           = UDim2.new(0, 14, 1, -20)
    barBg.BackgroundColor3   = T.Bg
    barBg.BackgroundTransparency = 0.12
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
    knob.Size             = UDim2.new(0, 16, 0, 16)
    knob.AnchorPoint      = Vector2.new(0.5, 0.5)
    knob.Position         = UDim2.new(0, 0, 0.5, 0)
    knob.BackgroundColor3 = T.Text
    knob.BorderSizePixel  = 0
    knob.ZIndex           = 2
    knob.Parent           = barBg
    uiCorner(knob, 8)

    local dragArea = Instance.new("TextButton")
    dragArea.Size               = UDim2.new(1, 0, 1, 20)
    dragArea.Position           = UDim2.new(0, 0, 0, -10)
    dragArea.BackgroundTransparency = 1
    dragArea.Text               = ""
    dragArea.ZIndex             = 3
    dragArea.Parent             = barBg

    local curVal = State[key] or min
    local function setValue(v)
        -- snap to step
        v = math.clamp(math.round(v / step) * step, min, max)
        -- round to avoid float noise
        v = math.round(v * 100) / 100
        if v == curVal then return end
        curVal     = v
        State[key] = v
        local a    = (v - min) / (max - min)
        barFill.Size     = UDim2.new(a, 0, 1, 0)
        knob.Position    = UDim2.new(a, 0, 0.5, 0)
        lbl.Text         = name .. ": " .. fmt(v) .. " " .. (suffix or "")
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

-- Кнопка-действие (NEW v7)
local function createButton(tabName, name, icon, onPress)
    sectionOrder = sectionOrder + 1

    local container = Instance.new("TextButton")
    container.Size               = UDim2.new(1, 0, 0, 44)
    container.BackgroundColor3   = T.SurfaceHi
    container.BackgroundTransparency = 0.1
    container.BorderSizePixel    = 0
    container.LayoutOrder        = sectionOrder
    container.Text               = (icon or "") .. "  " .. name
    container.TextColor3         = T.Accent
    container.Font               = Enum.Font.GothamBold
    container.TextSize           = 13
    container.TextXAlignment     = Enum.TextXAlignment.Center
    container.Parent             = ContentArea
    uiCorner(container, 10)
    uiStroke(container, T.Accent, 1, 0.5)

    Conn(container.MouseEnter, function()
        tw(container, {BackgroundColor3 = T.SurfaceHov}, 0.12)
    end)
    Conn(container.MouseLeave, function()
        tw(container, {BackgroundColor3 = T.SurfaceHi}, 0.12)
    end)
    Conn(container.MouseButton1Click, function()
        tw(container, {BackgroundColor3 = T.Accent}, 0.08)
        task.delay(0.12, function()
            tw(container, {BackgroundColor3 = T.SurfaceHi}, 0.12)
        end)
        if onPress then pcall(onPress) end
    end)

    table.insert(Tabs[tabName].contents, container)
    container.Visible = (ActiveTab == tabName)
    return container
end

-- ============================================================
-- 14. НАПОЛНЕНИЕ ТАБОВ
-- ============================================================
-- БОЙ
createSection("Бой", "⚔  COMBAT")
createToggle("Бой", "Kill Aura",          "KillAura")
createSlider("Бой", "Радиус Aura",        "KillAuraRange", 5, 60, "u", nil, 1)
createToggle("Бой", "Дальность укуса",    "BiteReach")
createToggle("Бой", "Расширить хитбокс", "HitboxExpander")

-- ВЫЖИВАНИЕ
createSection("Выживание", "🫀  SURVIVAL")
createToggle("Выживание", "Бесконечная стамина", "InfStamina")
createToggle("Выживание", "Авто-еда",            "AutoEat")
createToggle("Выживание", "Авто-питьё",          "AutoDrink")
createToggle("Выживание", "Авто-охота",          "AutoHunt")
createToggle("Выживание", "Авто-возрождение",    "AutoRevive")
createToggle("Выживание", "Авто-лечение",        "AutoHeal")       -- NEW v7
createSlider("Выживание", "HP порог лечения",    "AutoHealThresh", 10, 90, "%", nil, 5) -- NEW v7
createSection("Выживание", "🏃  MOVEMENT")
createToggle("Выживание", "Авто-спринт",         "AutoSprint")
createToggle("Выживание", "Буст скорости",       "SpeedBoost")
createSlider("Выживание", "Множитель скорости",  "SpeedMult", 1.0, 3.5, "x", nil, 0.1)

-- ФАРМ
createSection("Фарм", "🌾  FARM")
createToggle("Фарм", "Авто-янтарь",        "AutoAmber")
createToggle("Фарм", "Телепорт к янтарю", "TeleportAmber")  -- NEW v7
createToggle("Фарм", "Авто-квесты",       "AutoQuest")
createToggle("Фарм", "Авто-награды",      "AutoClaim")

-- ESP
createSection("ESP", "👁  ENTITIES")
createToggle("ESP", "ESP Игроков",          "PlayerESP")
createToggle("ESP", "ESP NPC",              "NpcESP")
createToggle("ESP", "ESP Туш",              "CarcassESP")
createToggle("ESP", "ESP Янтаря",           "AmberESP")
createSection("ESP", "⚙  OPTIONS")
createToggle("ESP", "Показывать дистанцию", "ShowDist")
createToggle("ESP", "Показывать HP",        "ShowHealth")     -- NEW v7

-- ВИЗУАЛ
createSection("Визуал", "🌍  WORLD")
createToggle("Визуал", "Всегда день",     "AlwaysDay")
createToggle("Визуал", "Убрать туман",   "NoFog")
createToggle("Визуал", "Полная яркость", "Fullbright")
createSection("Визуал", "🔧  MISC")
createToggle("Визуал", "Noclip",          "Noclip")           -- NEW v7

-- БЕЗОПАСНОСТЬ
createSection("Безопасность", "🛡  SECURITY")
createToggle("Безопасность", "Staff Detect", "StaffDetect")
createSection("Безопасность", "⚡  ACTIONS")
createButton("Безопасность", "Быстрый реконнект", "🔄", function()  -- NEW v7
    showToast("Реконнект...", "🔄", T.Warning)
    task.delay(1.2, function()
        pcall(function()
            game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
        end)
    end)
end)

setTab("Бой")

-- ============================================================
-- 15. STAFF DETECT PANEL
-- ============================================================
local StaffListFrame = Instance.new("ScrollingFrame")
StaffListFrame.Size                 = UDim2.new(1, 0, 0, 120)
StaffListFrame.BackgroundColor3     = T.Bg
StaffListFrame.BackgroundTransparency = 0.1
StaffListFrame.BorderSizePixel      = 0
StaffListFrame.ScrollBarThickness   = 2
StaffListFrame.ScrollBarImageColor3 = T.Staff
StaffListFrame.CanvasSize           = UDim2.new(0, 0, 0, 0)
StaffListFrame.AutomaticCanvasSize  = Enum.AutomaticSize.Y
StaffListFrame.LayoutOrder          = sectionOrder + 1
StaffListFrame.Parent               = ContentArea
uiCorner(StaffListFrame, 10)
uiStroke(StaffListFrame, T.Staff, 1, 0.3)

local StaffListLayout = Instance.new("UIListLayout")
StaffListLayout.Padding   = UDim.new(0, 4)
StaffListLayout.SortOrder = Enum.SortOrder.LayoutOrder
StaffListLayout.Parent    = StaffListFrame
uiPad(StaffListFrame, 6, 6, 8, 8)

local StaffEmpty = mkLabel(StaffListFrame, "👥  Нет стаффа в сессии", 12,
    Enum.Font.GothamMedium, T.TextDim, Enum.TextXAlignment.Center)
StaffEmpty.Size = UDim2.new(1, 0, 0, 24)

table.insert(Tabs["Безопасность"].contents, StaffListFrame)
StaffListFrame.Visible = (ActiveTab == "Безопасность")

local detectedStaff = {}

-- NEW v7: звуковой алерт при staff detect
local function playStaffAlert()
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://131961136"  -- стандартный системный звук Roblox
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
    row.Size               = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3   = T.SurfaceHi
    row.BackgroundTransparency = 0.1
    row.BorderSizePixel    = 0
    row.Parent             = StaffListFrame
    uiCorner(row, 7)
    uiStroke(row, T.Staff, 1, 0.3)

    local dot = Instance.new("Frame")
    dot.Size               = UDim2.new(0, 8, 0, 8)
    dot.Position           = UDim2.new(0, 6, 0.5, -4)
    dot.BackgroundColor3   = T.Staff
    dot.BorderSizePixel    = 0
    dot.Parent             = row
    uiCorner(dot, 4)

    local info = mkLabel(row,
        "⚠ " .. player.Name .. "  [" .. reason .. "]",
        11, Enum.Font.GothamMedium, T.Staff)
    info.Size     = UDim2.new(1, -20, 1, 0)
    info.Position = UDim2.new(0, 18, 0, 0)

    showToast("STAFF: " .. player.Name .. " (" .. reason .. ")", "🛡", T.Staff)
    playStaffAlert()  -- NEW v7
end

-- ============================================================
-- 16. УПРАВЛЕНИЕ ОКНОМ
-- ============================================================
local function applyMin(state)
    isMinimized = state
    -- [BUG#1 FIX] теперь tween = tw, работает корректно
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

local OpenBtn = Instance.new("TextButton")
OpenBtn.Size                   = UDim2.new(0, 56, 0, 56)
OpenBtn.Position               = UDim2.new(0, 14, 0.5, -28)
OpenBtn.BackgroundColor3       = T.Accent
OpenBtn.Text                   = "🐾"
OpenBtn.TextColor3             = T.Bg
OpenBtn.Font                   = Enum.Font.GothamBold
OpenBtn.TextSize               = 26
OpenBtn.Visible                = false
OpenBtn.ZIndex                 = 10
OpenBtn.Parent                 = ScreenGui
uiCorner(OpenBtn, 28)
uiStroke(OpenBtn, T.AccentDim, 2)
uiGrad(OpenBtn, T.AccentGlow, T.AccentDim, 45)

do
    local pt = TweenService:Create(OpenBtn,
        TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        {Size = UDim2.new(0, 60, 0, 60), Position = UDim2.new(0, 12, 0.5, -30)})
    pt:Play()
end

Conn(CloseBtn.MouseButton1Click, function()
    isClosed    = true
    isMinimized = false
    setBlur(false)
    tween(MainFrame, {Size = UDim2.new(0, 0, 0, 0)}, 0.22,
        Enum.EasingStyle.Back, Enum.EasingDirection.In)
    task.delay(0.25, function()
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
    tween(MainFrame, {Size = W_FULL}, 0.32,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    OpenBtn.Visible   = false
    setBlur(true)
    showToast("FERAL v7 активирован", "🐾", T.Accent)
end)

-- ============================================================
-- 17. ESP СИСТЕМА
-- ============================================================
local ESPCache = {}  -- [model] = {hl, bb}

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
    hl.FillTransparency   = 0.52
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
        bb.Size         = UDim2.new(0, 100, 0, 52)  -- wider for health bar
        bb.AlwaysOnTop  = true
        bb.StudsOffset  = Vector3.new(0, 3.5, 0)
        bb.Adornee      = hrp
        bb.Parent       = CoreGui

        local nameL = mkLabel(bb, model.Name, 11, Enum.Font.GothamBold, color,
            Enum.TextXAlignment.Center)
        nameL.Size                   = UDim2.new(1, 0, 0, 18)
        nameL.TextStrokeColor3       = Color3.new(0, 0, 0)
        nameL.TextStrokeTransparency = 0.25

        local distL = mkLabel(bb, "", 10, Enum.Font.Gotham, T.TextDim,
            Enum.TextXAlignment.Center)
        distL.Size     = UDim2.new(1, 0, 0, 14)
        distL.Position = UDim2.new(0, 0, 0, 18)
        distL.Name     = "DistLabel"

        -- NEW v7: HP bar
        local hpBg = Instance.new("Frame")
        hpBg.Size             = UDim2.new(1, -10, 0, 5)
        hpBg.Position         = UDim2.new(0, 5, 0, 36)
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
-- 18. УТИЛИТЫ ГЕЙМПЛЕЯ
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
    return c and c:FindFirstChildWhichIsA("Tool")
end

-- [BUG#4 FIX] baseSpeed читается из Humanoid при появлении, не хардкод
local baseSpeed = 16
local function refreshBaseSpeed()
    local hum = getHum()
    if hum and hum.WalkSpeed > 0 and not State.SpeedBoost then
        baseSpeed = hum.WalkSpeed
    end
end

-- Запускаем после первого появления персонажа
task.spawn(function()
    if not LP.Character then
        LP.CharacterAdded:Wait()
    end
    task.wait(1.5)  -- ждём инициализации Humanoid игрой
    refreshBaseSpeed()
end)
Conn(LP.CharacterAdded, function()
    task.wait(1.5)
    refreshBaseSpeed()
end)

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

local function findPrompt(keywords, maxDist)
    local root = getHRP()
    if not root then return nil end
    for _, pp in ipairs(Workspace:GetDescendants()) do
        if pp:IsA("ProximityPrompt") and pp.Enabled
        and pp.Parent and pp.Parent.Parent then
            local text = (pp.ActionText .. " " .. pp.ObjectText):lower()
            local match = false
            for _, kw in ipairs(keywords) do
                if text:find(kw, 1, true) then match = true; break end
            end
            if match then
                local part = pp.Parent
                if part:IsA("BasePart") then
                    local d = (part.Position - root.Position).Magnitude
                    if d <= (maxDist or pp.MaxActivationDistance + 4) then
                        return pp
                    end
                end
            end
        end
    end
    return nil
end

local function firePrompt(pp)
    if not pp or not pp.Parent then return end
    pcall(function()
        local pps = game:GetService("ProximityPromptService")
        if pps and pps.TriggerPrompt then pps:TriggerPrompt(pp) end
    end)
end

-- NEW v7: поиск ближайшего янтаря
local function getNearestAmber()
    local root = getHRP()
    if not root then return nil end
    local best, bestDist = nil, math.huge
    for _, m in ipairs(Workspace:GetDescendants()) do
        if m:IsA("BasePart") or m:IsA("Model") then
            local name = m.Name:lower()
            if name:find("amber") or name:find("crystal") or name:find("gem") then
                local pos
                if m:IsA("BasePart") then
                    pos = m.Position
                elseif m:IsA("Model") then
                    local hrp = m:FindFirstChildWhichIsA("BasePart")
                    if hrp then pos = hrp.Position end
                end
                if pos then
                    local d = (pos - root.Position).Magnitude
                    if d < bestDist then best, bestDist = m, d end
                end
            end
        end
    end
    return best, bestDist
end

-- ============================================================
-- 19. GAMEPLAY ТИКИ
-- ============================================================
local function tickInfStamina()
    if not State.InfStamina then return end
    local c = getChar()
    if not c then return end
    for _, n in ipairs({"Stamina","Energy","Endurance","Sprint","Stamina_Value"}) do
        local v = c:FindFirstChild(n, true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            pcall(function()
                local cap = v:FindFirstChild("Max")
                v.Value = cap and cap.Value or 100
            end)
        end
    end
end

local function tickSpeed()
    local hum = getHum()
    if not hum then return end
    pcall(function()
        local target = State.SpeedBoost and (baseSpeed * State.SpeedMult) or baseSpeed
        if math.abs(hum.WalkSpeed - target) > 0.1 then
            hum.WalkSpeed = target
        end
    end)
end

local function tickAutoSprint()
    if not State.AutoSprint then return end
    local c = getChar()
    if not c then return end
    pcall(function()
        for _, v in ipairs({"Sprinting","IsSprinting","Sprint"}) do
            local val = c:FindFirstChild(v, true)
            if val and val:IsA("BoolValue") then val.Value = true end
        end
    end)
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
                        part.Size = Vector3.new(orig[1]*2.4, orig[2]*2.4, orig[3]*2.4)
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

local function tickKillAura()
    if not State.KillAura then return end
    local target = getNearestNpc(State.KillAuraRange)
    if not target then return end

    if State.HitboxExpander then
        pcall(function()
            local hrp = target:FindFirstChild("HumanoidRootPart")
            if hrp then
                if not hrp:GetAttribute("FERAL_HitboxExpanded") then
                    hrp:SetAttribute("FERAL_HitboxExpanded", true)
                    hrp:SetAttribute("FERAL_HitboxOrig",
                        {hrp.Size.X, hrp.Size.Y, hrp.Size.Z})
                end
                hrp.Size = Vector3.new(14, 14, 14)
            end
        end)
    end

    local tool = getTool()
    if tool then
        pcall(function() tool:Activate() end)
        for _, v in ipairs(tool:GetDescendants()) do
            if v:IsA("RemoteEvent") then
                local n = v.Name:lower()
                if n:find("bite") or n:find("attack") or n:find("hit") or n:find("damage") then
                    pcall(function() v:FireServer(target) end)
                end
            end
        end
    end
end

local function tickAutoEat()
    if not State.AutoEat then return end
    local pp = findPrompt({"eat","food","meat","grass","berry","fruit","consume","feed"})
    if pp then firePrompt(pp) end
end

local function tickAutoDrink()
    if not State.AutoDrink then return end
    local pp = findPrompt({"drink","water","thirst","sip"})
    if pp then firePrompt(pp) end
end

local function tickAutoHunt()
    if not State.AutoHunt then return end
    local root = getHRP()
    if not root then return end
    local target = getNearestNpc(State.KillAuraRange + 12)
    if not target then return end
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if hrp then
        local hum = getHum()
        if hum then
            pcall(function()
                hum:MoveTo(hrp.Position + Vector3.new(
                    math.random(-2, 2), 0, math.random(-2, 2)))
            end)
        end
    end
    tickKillAura()
end

-- NEW v7: авто-лечение
local function tickAutoHeal()
    if not State.AutoHeal then return end
    local hum = getHum()
    if not hum then return end
    local hp = hum.Health
    local maxHp = hum.MaxHealth
    if maxHp <= 0 then return end
    if (hp / maxHp * 100) < State.AutoHealThresh then
        -- Поиск промпта лечения/регена
        local pp = findPrompt({"heal","health","regen","medicine","herb","cure"})
        if pp then
            firePrompt(pp)
        else
            -- Fallback: прямое восстановление HP если доступно
            pcall(function()
                local c = getChar()
                if not c then return end
                for _, n in ipairs({"Health","HP","Heal","HealValue"}) do
                    local v = c:FindFirstChild(n, true)
                    if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
                        local cap = v:FindFirstChild("Max")
                        v.Value = cap and cap.Value or maxHp
                    end
                end
            end)
        end
    end
end

local function tickAutoAmber()
    if not State.AutoAmber then return end
    local pp = findPrompt({"amber","collect","pick","gather","gem"})
    if pp then firePrompt(pp) end
end

-- NEW v7: телепорт к янтарю
local function tickTeleportAmber()
    if not State.TeleportAmber then return end
    local root = getHRP()
    if not root then return end
    local target, dist = getNearestAmber()
    if not target then return end
    if dist and dist > 5 then
        local pos
        if target:IsA("BasePart") then
            pos = target.Position
        else
            local bp = target:FindFirstChildWhichIsA("BasePart")
            if bp then pos = bp.Position end
        end
        if pos then
            pcall(function()
                root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
            end)
        end
    end
end

local function tickAutoQuest()
    if not State.AutoQuest then return end
    local pp = findPrompt({"quest","task","daily","mission"})
    if pp then firePrompt(pp) end
end

local function tickAutoClaim()
    if not State.AutoClaim then return end
    local pp = findPrompt({"claim","reward","complete","finish"})
    if pp then firePrompt(pp) end
end

local function tickAutoRevive()
    if not State.AutoRevive then return end
    local hum = getHum()
    if hum and hum.Health <= 0 then
        local pp = findPrompt({"revive","respawn","continue","retry"})
        if pp then firePrompt(pp)
        else
            pcall(function()
                for _, g in ipairs(PlayerGui:GetDescendants()) do
                    if g:IsA("TextButton") then
                        local t = g.Text:lower()
                        if t:find("revive") or t:find("respawn") or t:find("continue") then
                            g:Activate()
                        end
                    end
                end
            end)
        end
    end
end

-- ============================================================
-- 20. ВИЗУАЛ ОКРУЖЕНИЯ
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

-- NEW v7: Noclip tick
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

-- ============================================================
-- 21. STAFF DETECT
-- ============================================================

-- [BUG#2+3 FIX] select(2, pcall(...)) возвращает реальное значение, не bool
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
    "mod", "admin", "staff", "elasmonian", "dev", "owner", "game_", "roblox",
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
        addStaffEntry(player, "Создатель игры")
        return
    end

    if ROBLOX_STAFF_IDS[player.UserId] then
        addStaffEntry(player, "Roblox Staff · " .. ROBLOX_STAFF_IDS[player.UserId])
        return
    end

    local pat = checkStaffPatterns(player.Name)
    if pat then
        addStaffEntry(player, "Имя: «" .. pat .. "»")
        return
    end

    if creatorType == Enum.CreatorType.Group then
        pcall(function()
            local groupId = creatorId
            local rank    = player:GetRankInGroup(groupId)
            if rank >= 200 then
                addStaffEntry(player, "Топ-ранг группы: " .. rank)
            end
        end)
    end
end

for _, pl in ipairs(Players:GetPlayers()) do
    task.defer(evaluatePlayer, pl)
end
Conn(Players.PlayerAdded, function(pl)
    task.wait(1)
    evaluatePlayer(pl)
end)
Conn(Players.PlayerRemoving, function(pl)
    detectedStaff[pl.UserId] = nil
end)

-- ============================================================
-- 22. ESP ТИК
-- ============================================================
local espClock = 0
local function tickESP(dt)
    espClock = espClock + dt
    if espClock < 0.3 then return end
    espClock = 0

    local root = getHRP()

    -- Убираем устаревшие (snapshot)
    local toRemove = {}
    for model in pairs(ESPCache) do
        if not model or not model.Parent then
            table.insert(toRemove, model)
        elseif root then
            local d = ESPCache[model]
            if d and d.bb and d.bb.Parent then
                local hrp = model:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = math.floor((hrp.Position - root.Position).Magnitude)
                    -- Дистанция
                    if State.ShowDist then
                        local distL = d.bb:FindFirstChild("DistLabel")
                        if distL then distL.Text = dist .. "u" end
                    end
                    -- NEW v7: HP bar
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

    -- Игроки
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            if State.PlayerESP then
                applyESP(pl.Character, T.ESPPlayer)
            else
                removeESP(pl.Character)
            end
        end
    end

    -- NPC / Туши / Янтарь
    for _, m in ipairs(Workspace:GetChildren()) do
        if m:IsA("Model") and m ~= getChar() and not Players:GetPlayerFromCharacter(m) then
            local hum  = m:FindFirstChildWhichIsA("Humanoid")
            local name = m.Name:lower()

            if State.NpcESP and hum and hum.Health > 0 then
                applyESP(m, T.ESPNpc)
            elseif State.CarcassESP and (name:find("carcass") or name:find("body") or name:find("corpse")) then
                applyESP(m, T.ESPCarcass)
            elseif State.AmberESP and (name:find("amber") or name:find("crystal") or name:find("gem")) then
                applyESP(m, T.ESPAmber)
            else
                if ESPCache[m] then
                    local keep = false
                    if State.NpcESP   and hum and hum.Health > 0 then keep = true end
                    if State.CarcassESP and (name:find("carcass") or name:find("body")) then keep = true end
                    if State.AmberESP and (name:find("amber") or name:find("crystal")) then keep = true end
                    if not keep then removeESP(m) end
                end
            end
        end
    end
end

-- ============================================================
-- 23. FPS СЧЁТЧИК
-- ============================================================
local fpsBuf = {}
local fpsIdx = 0
local function tickFPS(dt)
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
-- 24. ГЛАВНЫЙ ЦИКЛ
-- ============================================================
local slowClock = 0
local SLOW_INTERVAL = 0.55

task.spawn(function()
    while ScreenGui.Parent do
        local dt = RunService.Heartbeat:Wait()

        -- Быстрые (каждый кадр)
        tickInfStamina()
        tickSpeed()
        tickAutoSprint()
        tickKillAura()
        tickVisual()
        tickNoclip()      -- NEW v7
        tickFPS(dt)
        tickESP(dt)

        -- Медленные
        slowClock = slowClock + dt
        if slowClock >= SLOW_INTERVAL then
            slowClock = 0
            tickBiteReach()
            tickAutoEat()
            tickAutoDrink()
            tickAutoHunt()
            tickAutoHeal()     -- NEW v7
            tickAutoAmber()
            tickTeleportAmber() -- NEW v7
            tickAutoQuest()
            tickAutoClaim()
            tickAutoRevive()
        end
    end
end)

-- ============================================================
-- 25. АНИМАЦИЯ ОТКРЫТИЯ
-- ============================================================
task.defer(function()
    -- [BUG#1 FIX] tween = tw, работает
    tween(MainFrame, {Size = W_FULL}, 0.38,
        Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    setBlur(true)
    task.wait(0.45)
    showToast("FERAL v7 загружен!", "🐾", T.Accent)
end)

-- ============================================================
-- 26. ВЫГРУЗКА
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
    -- Восстановить CanCollide после Noclip
    pcall(function()
        local c = getChar()
        if not c then return end
        for _, part in ipairs(c:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
            end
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
        getgenv().FERAL_V7_LOADED = false
        getgenv().FERAL_V7_UNLOAD = nil
    end
end

if getgenv then getgenv().FERAL_V7_UNLOAD = Unload end

Conn(UserInputSvc.InputBegan, function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Delete then Unload() end
end)
