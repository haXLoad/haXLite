-- core/haXlite.lua — haXLite v5 Core Engine
-- Модульная архитектура, вкладки, Loader API, темы, анимации.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local NAME = "haXLite_v5"
local VERSION = "5.0"

-- ═══════════════════════════════════════════════════════════════
-- HOST / CLEANUP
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
    pcall(function()
        local old = p:FindChild(NAME, true)
        if old then old:Destroy() end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

local Themes = {
    Cyan = { Accent = C(0,229,255), Accent2 = C(110,70,255), Bg = C(6,8,15), Panel = C(10,13,23), Card = C(13,17,30), Elem = C(19,24,41), Line = C(34,44,72), Text = C(218,232,250), Muted = C(104,118,152) },
    Hacker = { Accent = C(60,255,90), Accent2 = C(0,190,120), Bg = C(4,8,5), Panel = C(7,13,8), Card = C(10,18,11), Elem = C(14,25,16), Line = C(25,45,30), Text = C(200,255,210), Muted = C(90,140,100) },
    Violet = { Accent = C(180,100,255), Accent2 = C(100,60,220), Bg = C(10,6,18), Panel = C(16,10,28), Card = C(20,14,36), Elem = C(30,20,52), Line = C(50,35,80), Text = C(230,215,255), Muted = C(140,120,180) },
    Crimson = { Accent = C(255,60,80), Accent2 = C(180,30,50), Bg = C(15,5,8), Panel = C(22,8,12), Card = C(30,12,18), Elem = C(45,18,26), Line = C(70,28,40), Text = C(255,210,220), Muted = C(180,110,130) },
    Sunset = { Accent = C(255,150,50), Accent2 = C(255,80,80), Bg = C(18,10,5), Panel = C(26,16,8), Card = C(36,22,12), Elem = C(52,34,18), Line = C(80,52,28), Text = C(255,230,210), Muted = C(180,140,100) },
    Ice = { Accent = C(180,230,255), Accent2 = C(100,180,220), Bg = C(8,12,18), Panel = C(12,20,28), Card = C(16,28,38), Elem = C(24,40,54), Line = C(40,60,80), Text = C(220,240,255), Muted = C(120,150,180) },
    Ocean = { Accent = C(0,180,200), Accent2 = C(0,100,180), Bg = C(4,10,16), Panel = C(8,16,24), Card = C(10,22,32), Elem = C(16,32,46), Line = C(28,50,70), Text = C(200,230,255), Muted = C(100,140,170) },
    Rose = { Accent = C(255,120,160), Accent2 = C(200,80,140), Bg = C(14,6,10), Panel = C(20,10,16), Card = C(28,14,22), Elem = C(40,22,32), Line = C(60,35,50), Text = C(255,220,235), Muted = C(180,120,150) },
    Mint = { Accent = C(100,240,180), Accent2 = C(60,200,140), Bg = C(6,14,10), Panel = C(10,20,14), Card = C(14,28,20), Elem = C(20,40,30), Line = C(35,60,45), Text = C(210,255,235), Muted = C(110,160,130) },
    Gold = { Accent = C(255,210,60), Accent2 = C(200,160,30), Bg = C(12,10,5), Panel = C(18,15,8), Card = C(24,20,10), Elem = C(35,30,15), Line = C(55,48,25), Text = C(255,245,220), Muted = C(180,160,100) },
    Toxic = { Accent = C(180,255,0), Accent2 = C(120,200,0), Bg = C(8,12,4), Panel = C(12,18,6), Card = C(16,24,8), Elem = C(24,34,12), Line = C(40,55,20), Text = C(230,255,210), Muted = C(140,180,100) },
    Mono = { Accent = C(200,200,200), Accent2 = C(140,140,140), Bg = C(10,10,10), Panel = C(16,16,16), Card = C(22,22,22), Elem = C(32,32,32), Line = C(50,50,50), Text = C(240,240,240), Muted = C(140,140,140) },
}

local Theme = Themes.Cyan
local refreshers = {}
local gradients = {}

local function refreshTheme()
    for _, fn in ipairs(refreshers) do pcall(fn) end
end

local function SetTheme(name)
    if Themes[name] then
        Theme = Themes[name]
        refreshTheme()
    end
end

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local F = { Reg = Enum.Font.Gotham, Med = Enum.Font.GothamMedium, Semi = Enum.Font.GothamSemibold, Bold = Enum.Font.GothamBold }

local function new(class, props, parent)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    for k, v in pairs(props or {}) do
        o[k] = v
    end
    o.Parent = parent
    return o
end

local function bind(o, prop, key)
    table.insert(refreshers, function()
        o[prop] = Theme[key] or key
    end)
    o[prop] = Theme[key] or key
    return o
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 6)
    c.Parent = o
    return c
end

local function stroke(o, key, th, tr)
    local s = Instance.new("UIStroke")
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    bind(s, "Color", key)
    return s
end

local function text(parent, txt, size, key, font, props)
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Text = txt,
        TextSize = size,
        Font = font or F.Reg,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    bind(l, "TextColor3", key)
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

local function tw(o, props, dur, style)
    local info = TweenInfo.new(dur or 0.15, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local t = TweenService:Create(o, info, props)
    t:Play()
    return t
end

-- ═══════════════════════════════════════════════════════════════
-- NOTIFY
-- ═══════════════════════════════════════════════════════════════
local ToastHost = new("Frame", {
    Name = "Toasts",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -20, 1, -20),
    Size = UDim2.fromOffset(250, 0),
    BackgroundTransparency = 1,
    AutomaticSize = Enum.AutomaticSize.Y,
}, Host)

local function Notify(title, msg, dur, themeName)
    dur = dur or 2.6
    if themeName and Themes[themeName] then
        -- временная смена акцента для тоста
    end
    local wrap = new("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(250, 46),
    }, ToastHost)
    local t = new("Frame", {
        Position = UDim2.fromOffset(280, 0),
        Size = UDim2.fromScale(1, 1),
    }, wrap)
    bind(t, "BackgroundColor3", "Card")
    corner(t, 10)
    stroke(t, "Accent", 1, 0.6)
    text(t, title, 12, "Accent", F.Bold, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 16) })
    text(t, msg, 10, "Text", F.Reg, { Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd })
    tw(t, { Position = UDim2.fromOffset(0, 0) }, 0.25, Enum.EasingStyle.Back)
    task.delay(dur, function()
        tw(t, { Position = UDim2.fromOffset(280, 0) }, 0.2, Enum.EasingStyle.Quad)
        task.wait(0.22)
        wrap:Destroy()
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- UI ROOT
-- ═══════════════════════════════════════════════════════════════
local Root = new("ScreenGui", {
    Name = NAME,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
}, Host)

local Main = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(600, 380),
    BackgroundColor3 = Theme.Panel,
    ClipsDescendants = true,
}, Root)
corner(Main, 14)
bind(Main, "BackgroundColor3", "Panel")
stroke(Main, "Accent", 1, 0.4)

-- Перетаскивание
do
    local dragging, startPos, startInput
    local dragArea = new("TextButton", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 36),
        ZIndex = 10,
    }, Main)
    dragArea.InputBegan:Connect(function(input)
        if isPress(input) then
            dragging = true
            startPos = Main.Position
            startInput = input.Position
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and isMove(input) then
            local delta = input.Position - startInput
            Main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if isPress(input) then dragging = false end
    end)
end

-- Заголовок
text(Main, "haXLite", 16, "Accent", F.Bold, {
    Position = UDim2.fromOffset(16, 10),
    Size = UDim2.fromOffset(100, 18),
})
text(Main, "v" .. VERSION, 10, "Muted", F.Reg, {
    Position = UDim2.fromOffset(100, 14),
    Size = UDim2.fromOffset(60, 12),
})

-- Разделитель
new("Frame", {
    Position = UDim2.fromOffset(0, 36),
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = Theme.Line,
}, Main)

-- Sidebar (вкладки)
local Sidebar = new("Frame", {
    Position = UDim2.fromOffset(0, 37),
    Size = UDim2.fromOffset(120, 343),
    BackgroundTransparency = 1,
}, Main)

local TabList = new("ScrollingFrame", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 1, 0),
    ScrollBarThickness = 0,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, Sidebar)

local function vlist(o, gap)
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, gap or 4)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = o
end
vlist(TabList, 4)

local Content = new("ScrollingFrame", {
    Position = UDim2.fromOffset(120, 37),
    Size = UDim2.new(1, -120, 1, -37),
    BackgroundTransparency = 1,
    ScrollBarThickness = 4,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, Main)

local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, l)
    p.PaddingRight = UDim.new(0, r)
    p.PaddingTop = UDim.new(0, t)
    p.PaddingBottom = UDim.new(0, b)
    p.Parent = o
end
pad(Content, 12, 12, 12, 12)
vlist(Content, 6)

-- ═══════════════════════════════════════════════════════════════
-- TAB SYSTEM
-- ═══════════════════════════════════════════════════════════════
local Tabs = {}
local ActiveTab = nil

local function CreateTab(name)
    local btn = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundTransparency = 1,
        Text = "",
        ZIndex = 5,
    }, TabList)
    corner(btn, 8)
    bind(btn, "BackgroundColor3", "Card")
    btn.BackgroundTransparency = 1

    local lbl = text(btn, name, 12, "Text", F.Med, {
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -20, 1, 0),
    })
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local page = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, Content)
    vlist(page, 6)

    local tabObj = {
        Name = name,
        Button = btn,
        Page = page,
    }

    -- Методы добавления компонентов
    function tabObj:AddToggle(o)
        local row = new("Frame", {
            Size = UDim2.new(1, 0, 0, 36),
            BackgroundColor3 = Theme.Card,
        }, page)
        corner(row, 8)
        stroke(row, "Line", 1, 0.4)
        text(row, o.Name or "Toggle", 12, "Text", F.Semi, {
            Position = UDim2.fromOffset(10, 9),
            Size = UDim2.new(1, -60, 0, 18),
        })
        local state = o.Default == true
        local track = new("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(36, 18),
            BackgroundColor3 = Theme.Line,
        }, row)
        corner(track, 9)
        local thumb = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = state and UDim2.new(0, 18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = Color3.new(1, 1, 1),
        }, track)
        corner(thumb, 7)
        local hit = new("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
        }, row)
        hit.Activated:Connect(function()
            state = not state
            tw(track, { BackgroundColor3 = state and Theme.Accent or Theme.Line }, 0.15)
            tw(thumb, { Position = state and UDim2.new(0, 18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) }, 0.15)
            if o.Callback then o.Callback(state) end
        end)
        return {
            Set = function(v) if v ~= state then hit:Activated() end end,
            Get = function() return state end,
        }
    end

    function tabObj:AddSlider(o)
        local row = new("Frame", {
            Size = UDim2.new(1, 0, 0, 44),
            BackgroundColor3 = Theme.Card,
        }, page)
        corner(row, 8)
        stroke(row, "Line", 1, 0.4)
        text(row, o.Name or "Slider", 12, "Text", F.Semi, {
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -20, 0, 16),
        })
        local min, max = o.Min or 0, o.Max or 100
        local val = o.Default or min
        local valLbl = text(row, tostring(val), 10, "Accent", F.Bold, {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 0, 6),
            Size = UDim2.fromOffset(40, 14),
            TextXAlignment = Enum.TextXAlignment.Right,
        })
        local barBg = new("Frame", {
            Position = UDim2.fromOffset(10, 28),
            Size = UDim2.new(1, -20, 0, 4),
            BackgroundColor3 = Theme.Line,
        }, row)
        corner(barBg, 2)
        local fill = new("Frame", {
            Size = UDim2.fromScale((val - min) / (max - min), 1),
            BackgroundColor3 = Theme.Accent,
        }, barBg)
        corner(fill, 2)
        local hit = new("TextButton", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 20),
            Size = UDim2.new(1, 0, 0, 20),
        }, row)
        hit.InputBegan:Connect(function(i)
            if isPress(i) then
                local function set(x)
                    local r = math.clamp((x - barBg.AbsolutePosition.X) / barBg.AbsoluteSize.X, 0, 1)
                    val = min + (max - min) * r
                    val = math.floor(val * 100 + 0.5) / 100
                    valLbl.Text = tostring(val)
                    fill.Size = UDim2.fromScale((val - min) / (max - min), 1)
                    if o.Callback then o.Callback(val) end
                end
                set(i.Position.X)
            end
        end)
        return {
            Set = function(v)
                val = math.clamp(v, min, max)
                valLbl.Text = tostring(val)
                fill.Size = UDim2.fromScale((val - min) / (max - min), 1)
                if o.Callback then o.Callback(val) end
            end,
            Get = function() return val end,
        }
    end

    function tabObj:AddButton(name, cb)
        local btn = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Elem,
            Text = "",
        }, page)
        corner(btn, 8)
        stroke(btn, "Line", 1, 0.4)
        text(btn, name, 12, "Text", F.Semi, {
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -20, 1, 0),
        })
        btn.Activated:Connect(cb)
        return btn
    end

    function tabObj:AddDropdown(o)
        -- упрощённый дропдаун для конфига
        local row = new("Frame", {
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = Theme.Card,
        }, page)
        corner(row, 8)
        stroke(row, "Line", 1, 0.4)
        text(row, o.Name or "Dropdown", 12, "Text", F.Semi, {
            Position = UDim2.fromOffset(10, 10),
            Size = UDim2.new(1, -100, 0, 18),
        })
        local cur = o.Default or o.Options[1]
        local btn = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(90, 24),
            BackgroundColor3 = Theme.Panel,
        }, row)
        corner(btn, 6)
        local lbl = text(btn, cur, 10, "Accent", F.Bold, {
            Size = UDim2.fromScale(1, 1),
            TextXAlignment = Enum.TextXAlignment.Center,
        })
        local idx = 1
        for i, v in ipairs(o.Options) do if v == cur then idx = i break end end
        btn.Activated:Connect(function()
            idx = idx + 1
            if idx > #o.Options then idx = 1 end
            cur = o.Options[idx]
            lbl.Text = cur
            if o.Callback then o.Callback(cur) end
        end)
        return { Set = function(v) cur = v; lbl.Text = v end, Get = function() return cur end }
    end

    function tabObj:AddInfo(txt)
        local lbl = text(page, txt, 10, "Muted", F.Reg, {
            Size = UDim2.new(1, 0, 0, 20),
            TextXAlignment = Enum.TextXAlignment.Center,
        })
        return lbl
    end

    -- Переключение
    btn.Activated:Connect(function()
        if ActiveTab == tabObj then return end
        for _, t in pairs(Tabs) do
            t.Page.Visible = false
            t.Button.BackgroundTransparency = 1
        end
        tabObj.Page.Visible = true
        btn.BackgroundTransparency = 0.8
        ActiveTab = tabObj
    end)

    Tabs[name] = tabObj
    return tabObj
end

-- Создаём вкладки по умолчанию
for _, name in ipairs({ "Aim", "ESP", "Visual", "Move", "Radar", "Favorites", "Settings" }) do
    CreateTab(name)
end
-- Активируем первую
if Tabs["Aim"] then
    Tabs["Aim"].Button:Activated()
    Tabs["Aim"].Page.Visible = true
    Tabs["Aim"].Button.BackgroundTransparency = 0.8
    ActiveTab = Tabs["Aim"]
end

-- ═══════════════════════════════════════════════════════════════
-- LOADER API
-- ═══════════════════════════════════════════════════════════════
local LoadedModules = {}

local Loader = {}

function Loader.Register(name, module)
    LoadedModules[name] = module
end

function Loader.Get(name)
    return LoadedModules[name]
end

function Loader.DisableAll()
    for _, mod in pairs(LoadedModules) do
        if type(mod) == "table" then
            if mod.State then
                for k, v in pairs(mod.State) do
                    if type(v) == "boolean" then mod.State[k] = false end
                end
            end
            if type(mod.setConfig) == "function" then
                pcall(mod.setConfig, {})
            end
        end
    end
end

function Loader.Load(url, name)
    local ok, code = pcall(function() return game:HttpGet(url) end)
    if not ok then
        Notify("Loader", "HTTP error: " .. tostring(code), 4, "Crimson")
        return
    end
    local fn, err = loadstring(code)
    if not fn then
        Notify("Loader", "Compile error: " .. tostring(err), 4, "Crimson")
        return
    end
    local ok2, mod = pcall(fn, __lib)
    if not ok2 then
        Notify("Loader", "Runtime error: " .. tostring(mod), 4, "Crimson")
        return
    end
    if type(mod) == "table" then
        Loader.Register(name or "unknown", mod)
        if type(mod.init) == "function" then
            local ok3, err3 = pcall(mod.init)
            if not ok3 then
                Notify("Loader", "Init error: " .. tostring(err3), 4, "Crimson")
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════
-- PUBLIC API
-- ═══════════════════════════════════════════════════════════════
__lib = {
    Notify = Notify,
    SetTheme = SetTheme,
    Destroy = function()
        Root:Destroy()
    end,
    GetTab = function(name)
        return Tabs[name]
    end,
    Loader = Loader,
    Tabs = Tabs,
    Version = VERSION,
}

return __lib
