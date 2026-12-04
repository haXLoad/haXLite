--[[
  haXLite v5.0 — aim.lua
  Модуль: Aim Assist + FOV Circle
  Platform: Project Delta · Android · Roblox
  Получает: __lib (haXLite GUI API)
  Запрещено: Silent Aim, Aimbot, любой авто-выстрел
  Разрешено: мягкое притяжение камеры к цели (игрок управляет)
]]

return function(__lib)

local _hax      = __lib._hax
local Notify    = __lib.Notify
local C         = __lib._C

-- ═══════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local Camera       = workspace.CurrentCamera
local LP           = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════════
-- ДЕФОЛТЫ STATE
-- ═══════════════════════════════════════════════════════════════
_hax.aim_assist      = false
_hax.aim_smooth      = 18      -- сглаживание: чем выше — тем мягче
_hax.aim_fov         = 130     -- радиус зоны px
_hax.aim_part        = "Head"
_hax.aim_team_check  = true
_hax.aim_fov_visible = true
_hax.aim_fov_thick   = 2
_hax.aim_fov_rgb     = false
_hax.aim_fov_color   = C(0,229,255)
_hax.aim_mode        = "Hold"  -- Hold | Toggle | Always

-- ═══════════════════════════════════════════════════════════════
-- GUI ВКЛАДКА
-- ═══════════════════════════════════════════════════════════════
local Tab   = __lib.Tab("Aim", "A")
local Left  = Tab:Section("Aim Assist", "Left")
local Right = Tab:Section("FOV & Настройки", "Right")

-- ── LEFT ───────────────────────────────────────────────────────

Left:Toggle({
    Name = "Aim Assist",
    Icon = "AA",
    Desc = "Мягкое притяжение камеры к цели",
    Default = false,
    Callback = function(v)
        _hax.aim_assist = v
        Notify("Aim Assist", v and "Включён" or "Выключен", 1.5)
    end,
})

Left:Segment({
    Name = "Режим кнопки",
    Options = { "Hold", "Toggle", "Always" },
    Default = "Hold",
    Tip = "Hold — удерживай касание экрана\nToggle — нажми чтобы вкл/выкл\nAlways — постоянно активен",
    Callback = function(v)
        _hax.aim_mode = v
    end,
})

Left:Slider({
    Name = "Сглаживание",
    Min = 1, Max = 100, Step = 1, Default = 18, Suffix = "%",
    Tip = "Выше = плавнее / менее заметно",
    Callback = function(v)
        _hax.aim_smooth = v
    end,
})

Left:Slider({
    Name = "FOV Радиус",
    Min = 20, Max = 400, Step = 5, Default = 130, Suffix = "px",
    Callback = function(v)
        _hax.aim_fov = v
    end,
})

Left:Dropdown({
    Name = "Часть тела",
    Icon = "PT",
    Options = { "Head", "Neck", "UpperTorso", "HumanoidRootPart", "Nearest" },
    Default = "Head",
    Tip = "Nearest — ближайшая к центру экрана точка",
    Callback = function(v)
        _hax.aim_part = v
    end,
})

Left:Toggle({
    Name = "Team Check",
    Icon = "TC",
    Desc = "Игнорировать союзников",
    Default = true,
    Callback = function(v)
        _hax.aim_team_check = v
    end,
})

-- ── RIGHT ──────────────────────────────────────────────────────

Right:Toggle({
    Name = "Показать FOV",
    Icon = "FC",
    Desc = "Круг зоны притяжения на экране",
    Default = true,
    Callback = function(v)
        _hax.aim_fov_visible = v
        FovCircle.Visible = v
    end,
})

Right:Slider({
    Name = "Толщина FOV",
    Min = 1, Max = 6, Step = 1, Default = 2, Suffix = "px",
    Callback = function(v)
        _hax.aim_fov_thick = v
        FovCircle.Thickness = v
    end,
})

Right:Toggle({
    Name = "RGB FOV",
    Icon = "RGB",
    Desc = "Анимированный радужный цвет",
    Default = false,
    Callback = function(v)
        _hax.aim_fov_rgb = v
    end,
})

Right:ColorPicker({
    Name = "Цвет FOV",
    Default = C(0,229,255),
    Callback = function(col)
        _hax.aim_fov_color = col
        if not _hax.aim_fov_rgb then
            FovCircle.Color = col
        end
    end,
})

-- инфо секция
local InfoSec = Tab:Section("Статус", "Right")
local infoTarget  = InfoSec:Info("Цель",     "—")
local infoDist    = InfoSec:Info("Дистанция","—")
local infoActive  = InfoSec:Info("Статус",   "ожидание")

-- ═══════════════════════════════════════════════════════════════
-- DRAWING: FOV CIRCLE
-- ═══════════════════════════════════════════════════════════════
local FovCircle = Drawing.new("Circle")
FovCircle.Visible      = _hax.aim_fov_visible
FovCircle.Radius       = _hax.aim_fov
FovCircle.Thickness    = _hax.aim_fov_thick
FovCircle.Color        = _hax.aim_fov_color
FovCircle.Filled       = false
FovCircle.Transparency = 1  -- Drawing: 1 = полностью видимый

-- центр экрана
local function screenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

-- ═══════════════════════════════════════════════════════════════
-- ЛОГИКА: получить список живых целей
-- ═══════════════════════════════════════════════════════════════
local function getTargets()
    local targets = {}
    local myTeam  = LP.Team

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP then continue end
        -- team check
        if _hax.aim_team_check and myTeam and plr.Team == myTeam then continue end

        local char = plr.Character
        if not char then continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then continue end

        table.insert(targets, { plr = plr, char = char, hum = hum, root = root })
    end

    return targets
end

-- ═══════════════════════════════════════════════════════════════
-- ЛОГИКА: найти лучшую цель в FOV
-- ═══════════════════════════════════════════════════════════════
local function getBestTarget(targets)
    local center   = screenCenter()
    local fovR     = _hax.aim_fov
    local best     = nil
    local bestDist = math.huge

    for _, t in ipairs(targets) do
        -- получаем нужную часть тела
        local partName = _hax.aim_part
        local part

        if partName == "Nearest" then
            -- выбираем часть ближайшую к центру экрана из нескольких
            local candidates = { "Head", "UpperTorso", "HumanoidRootPart" }
            local nearDist = math.huge
            for _, cn in ipairs(candidates) do
                local cp = t.char:FindFirstChild(cn)
                if cp then
                    local sp, onScreen = Camera:WorldToViewportPoint(cp.Position)
                    if onScreen then
                        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if d < nearDist then nearDist = d; part = cp end
                    end
                end
            end
        else
            part = t.char:FindFirstChild(partName)
            -- фоллбэк на HumanoidRootPart если нужная часть не найдена
            if not part then part = t.root end
        end

        if not part then continue end

        local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen then continue end

        local screenPos = Vector2.new(sp.X, sp.Y)
        local dist      = (screenPos - center).Magnitude

        if dist < fovR and dist < bestDist then
            bestDist = dist
            best = { target = t, part = part, screenPos = screenPos, worldPos = part.Position }
        end
    end

    return best, bestDist
end

-- ═══════════════════════════════════════════════════════════════
-- ЛОГИКА: проверка Hold/Toggle/Always
-- ═══════════════════════════════════════════════════════════════
local toggleState = false  -- для режима Toggle

local function isAimActive()
    if not _hax.aim_assist then return false end
    local mode = _hax.aim_mode

    if mode == "Always" then
        return true
    elseif mode == "Hold" then
        -- на Android — касание экрана вне GUI
        return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            or UIS:IsMouseButtonPressed(Enum.UserInputType.Touch)
    elseif mode == "Toggle" then
        return toggleState
    end
    return false
end

-- Toggle-переключение по тапу
UIS.InputBegan:Connect(function(inp, gp)
    if gp then return end  -- GUI захватил — пропускаем
    if _hax.aim_mode ~= "Toggle" then return end
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        toggleState = not toggleState
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- RGB УТИЛИТА
-- ═══════════════════════════════════════════════════════════════
local rgbHue = 0
local function rgbTick(dt)
    rgbHue = (rgbHue + dt * 0.4) % 1  -- скорость цикла
    return Color3.fromHSV(rgbHue, 1, 1)
end

-- ═══════════════════════════════════════════════════════════════
-- ГЛАВНЫЙ ТИК
-- ═══════════════════════════════════════════════════════════════
local conn
conn = RunService.RenderStepped:Connect(function(dt)
    -- guard: если GUI уничтожен
    if not _hax then conn:Disconnect(); FovCircle:Remove(); return end

    -- позиция FOV круга — всегда по центру экрана
    local center = screenCenter()
    FovCircle.Position = center
    FovCircle.Radius   = _hax.aim_fov
    FovCircle.Thickness = _hax.aim_fov_thick
    FovCircle.Visible  = _hax.aim_fov_visible

    -- RGB цвет FOV
    if _hax.aim_fov_rgb then
        local col = rgbTick(dt)
        FovCircle.Color = col
    else
        FovCircle.Color = _hax.aim_fov_color
    end

    -- если assist выкл — чистим инфо и выходим
    if not _hax.aim_assist then
        infoTarget.Text  = "—"
        infoDist.Text    = "—"
        infoActive.Text  = "выключен"
        return
    end

    local active = isAimActive()
    infoActive.Text = active and "активен" or "ожидание"

    if not active then
        infoTarget.Text = "—"
        infoDist.Text   = "—"
        return
    end

    -- собираем цели
    local targets = getTargets()
    local best, bestDist = getBestTarget(targets)

    if not best then
        infoTarget.Text = "нет цели"
        infoDist.Text   = "—"
        return
    end

    -- обновляем инфо
    local plrName = best.target.plr.DisplayName
    local worldDist = (best.worldPos - Camera.CFrame.Position).Magnitude
    infoTarget.Text = plrName
    infoDist.Text   = string.format("%.1f м", worldDist)

    -- ── AIM ASSIST: мягкое притяжение камеры ──────────────────
    -- Формула: lerp текущего CFrame к направлению на цель
    -- Игрок по-прежнему полностью управляет камерой,
    -- assist только добавляет небольшое смещение
    local smoothFactor = _hax.aim_smooth / 100  -- 0.01 – 1.0
    local lerpSpeed    = smoothFactor * 0.15     -- максимум ~15% за кадр

    local currentCF  = Camera.CFrame
    local targetCF   = CFrame.lookAt(currentCF.Position, best.worldPos)

    -- интерполируем только направление, позицию не трогаем
    local newCF = currentCF:Lerp(targetCF, lerpSpeed)
    Camera.CFrame = CFrame.new(currentCF.Position) * (newCF - newCF.Position)
end)

-- ═══════════════════════════════════════════════════════════════
-- CLEANUP при выгрузке GUI
-- ═══════════════════════════════════════════════════════════════
-- Слушаем удаление Root (когда пользователь нажимает Unload)
local rootGui = LP:FindFirstChild("PlayerGui") or game:GetService("CoreGui")
local function onRootRemoved(child)
    if child.Name == "haXLite_v5" then
        conn:Disconnect()
        FovCircle:Remove()
        _hax.aim_assist = false
    end
end

-- ищем ScreenGui в gethui или CoreGui
local function watchDestroy()
    local ok, host = pcall(function() return gethui and gethui() end)
    local h = (ok and host) or game:GetService("CoreGui")
    h.ChildRemoved:Connect(onRootRemoved)
    -- тж в PlayerGui на случай если там
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then pg.ChildRemoved:Connect(onRootRemoved) end
end
task.defer(watchDestroy)

Notify("Aim", "Модуль загружен", 2)

end  -- return function
