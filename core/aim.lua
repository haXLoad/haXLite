--[[
  haXLite v5.0 — aim.lua
  Модуль: Aim Assist + FOV Circle
  Platform: Project Delta · Android · Luau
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
-- STATE
-- ═══════════════════════════════════════════════════════════════
_hax.aim_assist      = false
_hax.aim_smooth      = 18
_hax.aim_fov         = 130
_hax.aim_part        = "Head"
_hax.aim_team_check  = true
_hax.aim_fov_visible = true
_hax.aim_fov_thick   = 2
_hax.aim_fov_rgb     = false
_hax.aim_fov_color   = C(0, 229, 255)
_hax.aim_mode        = "Hold"

-- ═══════════════════════════════════════════════════════════════
-- FOV CIRCLE — до GUI, чтобы callback'и имели доступ
-- ═══════════════════════════════════════════════════════════════
local Fov           = Drawing.new("Circle")
Fov.Visible         = false
Fov.Filled          = false
Fov.Radius          = _hax.aim_fov
Fov.Thickness       = _hax.aim_fov_thick
Fov.Color           = _hax.aim_fov_color
Fov.Transparency    = 1
Fov.NumSides        = 64

-- ═══════════════════════════════════════════════════════════════
-- GUI
-- ═══════════════════════════════════════════════════════════════
local Tab   = __lib.Tab("Aim", "A")
local Left  = Tab:Section("Aim Assist", "Left")
local Right = Tab:Section("FOV", "Right")

Left:Toggle({
    Name     = "Aim Assist",
    Icon     = "AA",
    Desc     = "Мягкое притяжение камеры к цели",
    Default  = false,
    Callback = function(v)
        _hax.aim_assist = v
        Notify("Aim Assist", v and "Включён" or "Выключен", 1.5)
    end,
})

Left:Segment({
    Name     = "Режим",
    Options  = { "Hold", "Toggle", "Always" },
    Default  = "Hold",
    Tip      = "Hold — удерживай касание\nToggle — вкл/выкл по тапу\nAlways — постоянно",
    Callback = function(v) _hax.aim_mode = v end,
})

Left:Slider({
    Name     = "Сглаживание",
    Min      = 1, Max = 100, Step = 1, Default = 18, Suffix = "%",
    Tip      = "Выше = плавнее",
    Callback = function(v) _hax.aim_smooth = v end,
})

Left:Slider({
    Name     = "FOV Радиус",
    Min      = 20, Max = 400, Step = 5, Default = 130, Suffix = "px",
    Callback = function(v) _hax.aim_fov = v end,
})

Left:Dropdown({
    Name     = "Часть тела",
    Icon     = "PT",
    Options  = { "Head", "Neck", "UpperTorso", "HumanoidRootPart", "Nearest" },
    Default  = "Head",
    Tip      = "Nearest — ближайшая к центру экрана",
    Callback = function(v) _hax.aim_part = v end,
})

Left:Toggle({
    Name     = "Team Check",
    Icon     = "TC",
    Desc     = "Игнорировать союзников",
    Default  = true,
    Callback = function(v) _hax.aim_team_check = v end,
})

Right:Toggle({
    Name     = "Показать FOV",
    Icon     = "FC",
    Desc     = "Круг зоны притяжения",
    Default  = true,
    Callback = function(v)
        _hax.aim_fov_visible = v
        Fov.Visible = v
    end,
})

Right:Slider({
    Name     = "Толщина",
    Min      = 1, Max = 6, Step = 1, Default = 2, Suffix = "px",
    Callback = function(v)
        _hax.aim_fov_thick = v
        Fov.Thickness = v
    end,
})

Right:Toggle({
    Name     = "RGB",
    Icon     = "RG",
    Desc     = "Радужный цвет FOV",
    Default  = false,
    Callback = function(v) _hax.aim_fov_rgb = v end,
})

Right:ColorPicker({
    Name     = "Цвет FOV",
    Default  = C(0, 229, 255),
    Callback = function(col)
        _hax.aim_fov_color = col
        if not _hax.aim_fov_rgb then Fov.Color = col end
    end,
})

local statSec    = Tab:Section("Статус", "Right")
local stTarget   = statSec:Info("Цель",      "—")
local stDist     = statSec:Info("Дистанция", "—")
local stActive   = statSec:Info("Статус",    "ожидание")

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local function center()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function getTargets()
    local out    = {}
    local myTeam = LP.Team
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP then continue end
        if _hax.aim_team_check and myTeam and plr.Team == myTeam then continue end
        local char = plr.Character
        if not char then continue end
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then continue end
        table.insert(out, { plr=plr, char=char, root=root })
    end
    return out
end

local function getBest(targets)
    local c    = center()
    local best, bestD = nil, math.huge
    for _, t in ipairs(targets) do
        local part
        if _hax.aim_part == "Nearest" then
            local nd = math.huge
            for _, cn in ipairs({ "Head", "UpperTorso", "HumanoidRootPart" }) do
                local cp = t.char:FindFirstChild(cn)
                if cp then
                    local sp, on = Camera:WorldToViewportPoint(cp.Position)
                    if on then
                        local d = (Vector2.new(sp.X, sp.Y) - c).Magnitude
                        if d < nd then nd = d; part = cp end
                    end
                end
            end
        else
            part = t.char:FindFirstChild(_hax.aim_part) or t.root
        end
        if not part then continue end
        local sp, on = Camera:WorldToViewportPoint(part.Position)
        if not on then continue end
        local d = (Vector2.new(sp.X, sp.Y) - c).Magnitude
        if d < _hax.aim_fov and d < bestD then
            bestD = d
            best  = { target=t, part=part, worldPos=part.Position }
        end
    end
    return best
end

-- ═══════════════════════════════════════════════════════════════
-- TOGGLE РЕЖИМ
-- ═══════════════════════════════════════════════════════════════
local toggled = false
UIS.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if _hax.aim_mode ~= "Toggle" then return end
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        toggled = not toggled
    end
end)

local function isActive()
    if not _hax.aim_assist then return false end
    local m = _hax.aim_mode
    if m == "Always" then return true end
    if m == "Toggle" then return toggled end
    -- Hold
    return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        or UIS:IsMouseButtonPressed(Enum.UserInputType.Touch)
end

-- ═══════════════════════════════════════════════════════════════
-- РЕН ДЕР ТИК
-- ═══════════════════════════════════════════════════════════════
local rgbHue = 0
local conn

conn = RunService.RenderStepped:Connect(function(dt)
    if not Root or not Root.Parent then
        conn:Disconnect(); Fov:Remove(); return
    end

    -- FOV circle
    local c = center()
    Fov.Position  = c
    Fov.Radius    = _hax.aim_fov
    Fov.Thickness = _hax.aim_fov_thick
    Fov.Visible   = _hax.aim_fov_visible

    if _hax.aim_fov_rgb then
        rgbHue      = (rgbHue + dt * 0.4) % 1
        Fov.Color   = Color3.fromHSV(rgbHue, 1, 1)
    else
        Fov.Color   = _hax.aim_fov_color
    end

    -- статус
    if not _hax.aim_assist then
        stTarget.Text = "—"; stDist.Text = "—"; stActive.Text = "выключен"
        return
    end

    local active = isActive()
    stActive.Text = active and "активен" or "ожидание"
    if not active then stTarget.Text = "—"; stDist.Text = "—"; return end

    local best = getBest(getTargets())
    if not best then stTarget.Text = "нет цели"; stDist.Text = "—"; return end

    local wd = (best.worldPos - Camera.CFrame.Position).Magnitude
    stTarget.Text = best.target.plr.DisplayName
    stDist.Text   = string.format("%.1f м", wd)

    -- притяжение камеры
    local speed  = (_hax.aim_smooth / 100) * 0.15
    local cur    = Camera.CFrame
    local tgt    = CFrame.lookAt(cur.Position, best.worldPos)
    local nxt    = cur:Lerp(tgt, speed)
    Camera.CFrame = CFrame.new(cur.Position) * (nxt - nxt.Position)
end)

-- ═══════════════════════════════════════════════════════════════
-- CLEANUP
-- ═══════════════════════════════════════════════════════════════
task.defer(function()
    local ok, host = pcall(function() return gethui and gethui() end)
    local h = (ok and host) or game:GetService("CoreGui")
    local function onRemoved(child)
        if child.Name == "haXLite_v5" then
            conn:Disconnect()
            Fov:Remove()
            _hax.aim_assist = false
        end
    end
    h.ChildRemoved:Connect(onRemoved)
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then pg.ChildRemoved:Connect(onRemoved) end
end)

Notify("Aim", "Модуль загружен", 2)
end
