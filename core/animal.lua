-- Feral Animal: Custom UI Ultimate (v3.0)
-- Собственный интерфейс, без сторонних библиотек.

local rs = game:GetService("ReplicatedStorage")
local players = game:GetService("Players")
local lp = players.LocalPlayer
local uis = game:GetService("UserInputService")
local runService = game:GetService("RunService")
local tweenService = game:GetService("TweenService")

-- ==========================================
-- КОНФИГУРАЦИЯ
-- ==========================================
local config = {
    autoEat = false, autoDrink = false, autoBite = false,
    killAura = false, auraRange = 15,
    autoQuest = false, terrSpam = false,
    espPlayers = false, espAmber = false,
    speedHack = false, speedVal = 50
}

local errors = {}

-- ==========================================
-- ХЕЛПЕРЫ
-- ==========================================
local function getRemote(name)
    return rs:FindFirstChild(name, true)
end

local function fire(remote, ...)
    if not remote then return end
    local ok, err = pcall(function(...) remote:FireServer(...) end, ...)
    if not ok then
        table.insert(errors, "[" .. remote.Name .. "] " .. tostring(err))
    end
end

local function logErr(src, msg)
    table.insert(errors, "[" .. src .. "] " .. tostring(msg))
    warn("[ERROR] " .. src .. ": " .. tostring(msg))
end

-- ==========================================
-- UI КОМПОНЕНТЫ (С НУЛЯ)
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "FeralCustomUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = lp:WaitForChild("PlayerGui")

-- Тумблер (Toggle)
local function CreateToggle(parent, text, default, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 40)
    btn.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -50, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(220, 220, 220)
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 14
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = btn

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 40, 0, 20)
    indicator.Position = UDim2.new(1, -50, 0.5, -10)
    indicator.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
    indicator.Parent = btn
    local indCorner = Instance.new("UICorner")
    indCorner.CornerRadius = UDim.new(1, 0)
    indCorner.Parent = indicator

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 16, 0, 16)
    dot.Position = UDim2.new(0, 2, 0.5, -8)
    dot.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
    dot.Parent = indicator
    local dotCorner = Instance.new("UICorner")
    dotCorner.CornerRadius = UDim.new(1, 0)
    dotCorner.Parent = dot

    local state = default
    local function update()
        local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad)
        if state then
            tweenService:Create(indicator, tweenInfo, {BackgroundColor3 = Color3.fromRGB(0, 200, 100)}):Play()
            tweenService:Create(dot, tweenInfo, {Position = UDim2.new(1, -18, 0.5, -8), BackgroundColor3 = Color3.fromRGB(255,255,255)}):Play()
        else
            tweenService:Create(indicator, tweenInfo, {BackgroundColor3 = Color3.fromRGB(50, 50, 55)}):Play()
            tweenService:Create(dot, tweenInfo, {Position = UDim2.new(0, 2, 0.5, -8), BackgroundColor3 = Color3.fromRGB(150,150,150)}):Play()
        end
        callback(state)
    end

    btn.MouseButton1Click:Connect(function()
        state = not state
        update()
    end)
end

-- Слайдер (Slider)
local function CreateSlider(parent, text, min, max, default, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 50)
    frame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    frame.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, 20)
    label.Position = UDim2.new(0, 10, 0, 5)
    label.BackgroundTransparency = 1
    label.Text = text .. ": " .. default
    label.TextColor3 = Color3.fromRGB(220, 220, 220)
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = frame

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -20, 0, 6)
    bar.Position = UDim2.new(0, 10, 0, 30)
    bar.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
    bar.Parent = frame
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = bar

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(0, 200, 100)
    fill.Parent = bar
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = fill

    local function updateFromInput(input)
        local pos = math.clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local val = math.floor(min + (max - min) * pos)
        fill.Size = UDim2.new(pos, 0, 1, 0)
        label.Text = text .. ": " .. val
        callback(val)
    end

    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            updateFromInput(input)
        end
    end)
end

-- ==========================================
-- ОСНОВНОЕ ОКНО
-- ==========================================
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 320, 0, 450)
MainFrame.Position = UDim2.new(0.5, -160, 0.5, -225)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
MainFrame.BorderSizePixel = 0
MainFrame.Parent = ScreenGui
MainFrame.Active = true
MainFrame.Draggable = true

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 10)
mainCorner.Parent = MainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(60, 60, 70)
mainStroke.Thickness = 1
mainStroke.Parent = MainFrame

-- Заголовок
local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 40)
TitleBar.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
TitleBar.Parent = MainFrame
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = TitleBar

local TitleText = Instance.new("TextLabel")
TitleText.Size = UDim2.new(1, 0, 1, 0)
TitleText.BackgroundTransparency = 1
TitleText.Text = "  Feral Animal | Ultimate"
TitleText.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleText.Font = Enum.Font.GothamBold
TitleText.TextSize = 16
TitleText.TextXAlignment = Enum.TextXAlignment.Left
TitleText.Parent = TitleBar

-- Контейнер вкладок
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 35)
TabBar.Position = UDim2.new(0, 10, 0, 50)
TabBar.BackgroundTransparency = 1
TabBar.Parent = MainFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)
tabLayout.Parent = TabBar

-- Содержимое
local ContentFrame = Instance.new("ScrollingFrame")
ContentFrame.Size = UDim2.new(1, -20, 1, -100)
ContentFrame.Position = UDim2.new(0, 10, 0, 95)
ContentFrame.BackgroundTransparency = 1
ContentFrame.ScrollBarThickness = 2
ContentFrame.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
ContentFrame.Parent = MainFrame

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.Parent = ContentFrame

-- ==========================================
-- НАПОЛНЕНИЕ ВКЛАДОК
-- ==========================================
local currentTab = nil

local function clearContent()
    for _, child in ipairs(ContentFrame:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextButton") then
            child:Destroy()
        end
    end
end

local function createTabBtn(text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 90, 1, 0)
    btn.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(150, 150, 150)
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 13
    btn.Parent = TabBar
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = btn
    
    btn.MouseButton1Click:Connect(function()
        callback()
        for _, b in ipairs(TabBar:GetChildren()) do
            if b:IsA("TextButton") then
                b.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
                b.TextColor3 = Color3.fromRGB(150, 150, 150)
            end
        end
        btn.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    end)
    return btn
end

-- Вкладка: Бой
createTabBtn("Бой", function()
    clearContent()
    CreateToggle(ContentFrame, "Kill Aura (ближний)", config.killAura, function(v) config.killAura = v end)
    CreateSlider(ContentFrame, "Радиус ауры", 5, 30, config.auraRange, function(v) config.auraRange = v end)
    CreateToggle(ContentFrame, "Авто-кус", config.autoBite, function(v) config.autoBite = v end)
    CreateToggle(ContentFrame, "Авто-еда", config.autoEat, function(v) config.autoEat = v end)
    CreateToggle(ContentFrame, "Авто-питье", config.autoDrink, function(v) config.autoDrink = v end)
end)

-- Вкладка: Автоматизация
createTabBtn("Авто", function()
    clearContent()
    CreateToggle(ContentFrame, "Авто-квесты", config.autoQuest, function(v) config.autoQuest = v end)
    
    local terrBtn = Instance.new("TextButton")
    terrBtn.Size = UDim2.new(1, 0, 0, 40)
    terrBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 100)
    terrBtn.Text = "Спам территорий"
    terrBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    terrBtn.Font = Enum.Font.GothamMedium
    terrBtn.Parent = ContentFrame
    Instance.new("UICorner", terrBtn).CornerRadius = UDim.new(0, 6)
    
    terrBtn.MouseButton1Click:Connect(function()
        local terr = getRemote("FeralTerritoryFx")
        if terr then
            for _, h in ipairs({"H5_6", "H5_8", "H6_4", "H6_8", "H7_4"}) do
                fire(terr, "stolen", h)
                task.wait(0.2)
            end
        end
    end)
end)

-- Вкладка: Визуал
createTabBtn("Визуал", function()
    clearContent()
    CreateToggle(ContentFrame, "ESP Игроки", config.espPlayers, function(v) config.espPlayers = v end)
    CreateToggle(ContentFrame, "ESP Янтарь", config.espAmber, function(v) config.espAmber = v end)
    CreateToggle(ContentFrame, "Скорость 50", config.speedHack, function(v)
        config.speedHack = v
        local char = lp.Character
        if char and char:FindFirstChild("Humanoid") then
            char.Humanoid.WalkSpeed = v and config.speedVal or 16
        end
    end)
end)

-- Вкладка: Диагностика
createTabBtn("Логи", function()
    clearContent()
    local logLabel = Instance.new("TextLabel")
    logLabel.Size = UDim2.new(1, 0, 0, 200)
    logLabel.BackgroundTransparency = 1
    logLabel.Text = #errors > 0 and table.concat(errors, "\n") or "Ошибок нет."
    logLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    logLabel.Font = Enum.Font.Code
    logLabel.TextSize = 12
    logLabel.TextWrapped = true
    logLabel.TextXAlignment = Enum.TextXAlignment.Left
    logLabel.TextYAlignment = Enum.TextYAlignment.Top
    logLabel.Parent = ContentFrame
end)

-- Инициализация первой вкладки
TabBar:GetChildren()[1].BackgroundColor3 = Color3.fromRGB(50, 50, 60)

-- ==========================================
-- ЛОГИКА (ЗАПУСК)
-- ==========================================

-- ESP
local espFolder = Instance.new("Folder", game:GetService("CoreGui"))
espFolder.Name = "FeralESP"

local function updateESP()
    for _, v in ipairs(espFolder:GetChildren()) do v:Destroy() end
    if config.espPlayers then
        for _, p in ipairs(players:GetPlayers()) do
            if p ~= lp and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local b = Instance.new("BillboardGui", espFolder)
                b.Adornee = p.Character.HumanoidRootPart
                b.Size = UDim2.new(0, 100, 0, 30)
                b.AlwaysOnTop = true
                local t = Instance.new("TextLabel", b)
                t.Size = UDim2.new(1, 0, 1, 0)
                t.BackgroundTransparency = 1
                t.Text = p.Name
                t.TextColor3 = Color3.fromRGB(255, 100, 100)
                t.TextStrokeTransparency = 0
            end
        end
    end
end

-- Цикл
runService.Heartbeat:Connect(function()
    if config.autoEat then fire(getRemote("WolfActions"), "Feed", "eat") end
    if config.autoDrink then fire(getRemote("WolfActions"), "Feed", "drink") end
    if config.killAura then
        local char = lp.Character
        if char and char:FindFirstChild("HumanoidRootPart") then
            local myPos = char.HumanoidRootPart.Position
            for _, v in ipairs(workspace:GetChildren()) do
                if v ~= char and v:FindFirstChild("Humanoid") and v:FindFirstChild("HumanoidRootPart") then
                    if (v.HumanoidRootPart.Position - myPos).Magnitude <= config.auraRange then
                        fire(getRemote("WolfActions"), "Bite", workspace:GetServerTimeNow())
                        fire(getRemote("FeralLunge"), "lunge", workspace:GetServerTimeNow(), 0.3, false)
                        break
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(5) do
        if config.autoQuest then
            local q = getRemote("FeralQuests")
            if q then
                for _, id in ipairs({"grow", "drink", "explore", "rest", "drinkAt"}) do
                    fire(q, "complete", id)
                    task.wait(0.1)
                end
            end
        end
        updateESP()
    end
end)

print("[+] Custom UI Loaded. Drag the title bar to move.")
