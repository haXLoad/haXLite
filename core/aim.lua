--[[
  haXLite v5.0 — aim.lua  [FIXED]
  Модуль: Aim Assist + FOV Circle
  Platform: Project Delta · Android · Roblox
]]

return function(__lib)

local _hax   = __lib._hax
local Notify = __lib.Notify
local C      = __lib._C

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local Camera     = workspace.CurrentCamera
local LP         = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════════
-- ДЕФОЛТЫ STATE
-- ═══════════════════════════════════════════════════════════════
_hax.aim_assist      = false
_hax.aim_smooth      = 18
_hax.aim_fov         = 130
_hax.aim_part        = "Head"
_hax.aim_team_check  = true
_hax.aim_fov_visible = true
_hax.aim_fov_thick   = 2
_hax.aim_fov_rgb     = false
_hax.aim_fov_color   = C(0,229,255)
_hax.aim_mode        = "Hold"

-- ═══════════════════════════════════════════════════════════════
-- DRAWING: FOV CIRCLE — объявляем ДО GUI чтобы callback'и имели доступ
-- ═══════════════════════════════════════════════════════════════
local FovCircle        = Drawing.new("Circle")
FovCircle.Visible      = _hax.aim_fov_visible
FovCircle.Radius       = _hax.aim_fov
FovCircle.Thickness    = _hax.aim_fov_thick
FovCircle.Color        = _hax.aim_fov_color
FovCircle.Filled       = false
FovCircle.Transparency = 1

-- ═══════════════════════════════════════════════════════════════
-- GUI
-- ═══════════════════════════════════════════════════════════════
local Tab   = __lib.Tab("Aim", "A")
local Left  = Tab:Section("Aim Assist", "Left")
local Right = Tab:Section("FOV & Настройки", "Right")

Left:Toggle({
    Name = "Aim Assist", Icon = "AA",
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
    Tip = "Hold — удерживай касание\nToggle — вкл/выкл по тапу\nAlways — постоянно",
    Callback = function(v) _hax.aim_mode = v end,
})

Left:Slider({
    Name = "Сглаживание",
    Min = 1, Max = 100, Step = 1, Default = 18, Suffix = "%",
    Tip = "Выше = плавнее",
    Callback = function(v) _hax.aim_smooth = v end,
})

Left:Slider({
    Name = "FOV Радиус",
    Min = 20, Max = 400, Step = 5, Default = 130, Suffix = "px",
    Callback = function(v) _hax.aim_fov = v end,
})

Left:Dropdown({
    Name = "Часть тела", Icon = "PT",
    Options = { "Head", "Neck", "UpperTorso", "HumanoidRootPart", "Nearest" },
    Default = "Head",
    Tip = "Nearest — ближайшая к центру экрана",
    Callback = function(v) _hax.aim_part = v end,
})

Left:Toggle({
    Name = "Team Check", Icon = "TC",
    Desc = "Игнорировать союзников",
    Default = true,
    Callback = function(v) _hax.aim_team_check = v end,
})

Right:Toggle({
    Name = "Показать FOV", Icon = "FC",
    Desc = "Круг зоны притяжения",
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
    Name = "RGB FOV", Icon = "RGB",
    Desc = "Анимированный радужный цвет",
    Default = false,
    Callback = function(v) _hax.aim_fov_rgb = v end,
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

local InfoSec    = Tab:Section("Статус", "Right")
local infoTarget = InfoSec:Info("Цель",      "—")
local infoDist   = InfoSec:Info("Дистанция", "—")
local infoActive = InfoSec:Info("Статус",    "ожидание")

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local function screenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function getTargets()
    local targets = {}
    local myTeam  = LP.Team
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP then continue end
        if _hax.aim_team_check and myTeam and plr.Team == myTeam then continue end
        local char = plr.Character
        if not char then continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then continue end
        table.insert(targets, { plr = plr, char = char, root = root })
    end
    return targets
end

local function getBestTarget(targets)
    local center   = screenCenter()
    local best     = nil
    local bestDist = math.huge
    for _, t in ipairs(targets) do
        local partName = _hax.aim_part
        local part
        if partName == "Nearest" then
            local nearDist = math.huge
            for _, cn in ipairs({ "Head", "UpperTorso", "HumanoidRootPart" }) do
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
            part = t.char:FindFirstChild(partName) or t.root
        end
        if not part then continue end
        local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen then continue end
        local screenPos = Vector2.new(sp.X, sp.Y)
        local dist = (screenPos - center).Magnitude
        if dist < _hax.aim_fov and dist < bestDist then
            bestDist = dist
            best = { target = t, part = part, worldPos = part.Position }
        end
    end
    return best
end

local toggleState = false
local function isAimActive()
    if not _hax.aim_assist then return false end
    local mode = _hax.aim_mode
    if mode == "Always" then return true end
    if mode == "Hold" then
        return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            or UIS:IsMouseButtonPressed(Enum.UserInputType.Touch)
    end
    if mode == "Toggle" then return toggleState end
    return false
end

UIS.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if _hax.aim_mode ~= "Toggle" then return end
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        toggleState = not toggleState
    end
end)

local rgbHue = 0

-- ═══════════════════════════════════════════════════════════════
-- ГЛАВНЫЙ ТИК
-- ═══════════════════════════════════════════════════════════════
local conn
conn = RunService.RenderStepped:Connect(function(dt)
    if not _hax then conn:Disconnect(); FovCircle:Remove(); return end

    local center = screenCenter()
    FovCircle.Position  = center
    FovCircle.Radius    = _hax.aim_fov
    FovCircle.Thickness = _hax.aim_fov_thick
    FovCircle.Visible   = _hax.aim_fov_visible

    if _hax.aim_fov_rgb then
        rgbHue = (rgbHue + dt * 0.4) % 1
        FovCircle.Color = Color3.fromHSV(rgbHue, 1, 1)
    else
        FovCircle.Color = _hax.aim_fov_color
    end

    if not _hax.aim_assist then
        infoTarget.Text = "—"; infoDist.Text = "—"; infoActive.Text = "выключен"
        return
    end

    local active = isAimActive()
    infoActive.Text = active and "активен" or "ожидание"
    if not active then
        infoTarget.Text = "—"; infoDist.Text = "—"
        return
    end

    local best = getBestTarget(getTargets())
    if not best then
        infoTarget.Text = "нет цели"; infoDist.Text = "—"
        return
    end

    local worldDist = (best.worldPos - Camera.CFrame.Position).Magnitude
    infoTarget.Text = best.target.plr.DisplayName
    infoDist.Text   = string.format("%.1f м", worldDist)

    -- мягкое притяжение камеры
    local lerpSpeed = (_hax.aim_smooth / 100) * 0.15
    local currentCF = Camera.CFrame
    local targetCF  = CFrame.lookAt(currentCF.Position, best.worldPos)
    local newCF     = currentCF:Lerp(targetCF, lerpSpeed)
    Camera.CFrame   = CFrame.new(currentCF.Position) * (newCF - newCF.Position)
end)

-- ═══════════════════════════════════════════════════════════════
-- CLEANUP
-- ═══════════════════════════════════════════════════════════════
local function watchDestroy()
    local ok, host = pcall(function() return gethui and gethui() end)
    local h = (ok and host) or game:GetService("CoreGui")
    local function onRemoved(child)
        if child.Name == "haXLite_v5" then
            conn:Disconnect()
            FovCircle:Remove()
            _hax.aim_assist = false
        end
    end
    h.ChildRemoved:Connect(onRemoved)
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then pg.ChildRemoved:Connect(onRemoved) end
end
task.defer(watchDestroy)

Notify("Aim", "Модуль загружен", 2)

end
