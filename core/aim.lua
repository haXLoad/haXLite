-- aim.lua | haXLite v5.0 | Project Delta / Roblox Android
-- Module: Aimbot + FOV Circle
-- Platform: Android — camera CFrame aim, touch trigger
-- Loaded via: loadstring(src)(__lib)

return function(__lib)
    local _hax = __lib._hax

    -- ── 1. DRAWING (до GUI) ──────────────────────────────────────────────────
    local Fov = Drawing.new("Circle")
    Fov.Radius       = 80
    Fov.Thickness    = 1.5
    Fov.Color        = Color3.fromRGB(255, 255, 255)
    Fov.Filled       = false
    Fov.Visible      = false
    Fov.NumSides     = 64
    Fov.Transparency = 1

    -- ── 2. DEFAULTS ──────────────────────────────────────────────────────────
    _hax.aim_assist      = false
    _hax.aim_smooth      = 0.15
    _hax.aim_fov         = 80
    _hax.aim_part        = "Head"
    _hax.aim_team_check  = true
    _hax.aim_fov_visible = true
    _hax.aim_fov_thick   = 1.5
    _hax.aim_fov_rgb     = false
    _hax.aim_fov_color   = Color3.fromRGB(255, 255, 255)
    _hax.aim_mode        = "Smooth"

    -- ── 3. GUI ───────────────────────────────────────────────────────────────
    local tab   = __lib.Tab("Aim", "🎯")
    local left  = tab:Section("Aimbot", "Left")
    local right = tab:Section("FOV",    "Right")

    left:Toggle({
        Name     = "Aim Assist",
        Default  = false,
        Callback = function(v) _hax.aim_assist = v end,
        Tip      = "Включить aim assist"
    })

    left:Dropdown({
        Name     = "Target Part",
        Options  = { "Head", "HumanoidRootPart", "Torso", "UpperTorso" },
        Default  = "Head",
        Callback = function(v) _hax.aim_part = v end,
        Tip      = "Часть тела для наведения"
    })

    left:Dropdown({
        Name     = "Mode",
        Options  = { "Smooth", "Instant" },
        Default  = "Smooth",
        Callback = function(v) _hax.aim_mode = v end,
        Tip      = "Smooth — плавно, Instant — мгновенно"
    })

    left:Slider({
        Name     = "Smooth",
        Min      = 0.01,
        Max      = 1,
        Step     = 0.01,
        Default  = 0.15,
        Suffix   = "",
        Callback = function(v) _hax.aim_smooth = v end,
        Tip      = "Скорость поворота камеры (Smooth mode)"
    })

    left:Toggle({
        Name     = "Team Check",
        Default  = true,
        Callback = function(v) _hax.aim_team_check = v end,
        Tip      = "Не наводиться на союзников"
    })

    right:Toggle({
        Name     = "Show FOV",
        Default  = true,
        Callback = function(v) _hax.aim_fov_visible = v end,
        Tip      = "Показывать круг FOV"
    })

    right:Slider({
        Name     = "FOV Radius",
        Min      = 20,
        Max      = 400,
        Step     = 1,
        Default  = 80,
        Suffix   = "px",
        Callback = function(v) _hax.aim_fov = v end,
        Tip      = "Радиус круга FOV"
    })

    right:Slider({
        Name     = "FOV Thickness",
        Min      = 0.5,
        Max      = 5,
        Step     = 0.5,
        Default  = 1.5,
        Suffix   = "px",
        Callback = function(v) _hax.aim_fov_thick = v end,
        Tip      = "Толщина круга"
    })

    right:Toggle({
        Name     = "RGB FOV",
        Default  = false,
        Callback = function(v) _hax.aim_fov_rgb = v end,
        Tip      = "Радужный цвет круга"
    })

    right:ColorPicker({
        Name     = "FOV Color",
        Default  = Color3.fromRGB(255, 255, 255),
        Callback = function(v)
            _hax.aim_fov_color = v
            if not _hax.aim_fov_rgb then
                Fov.Color = v
            end
        end,
        Tip = "Цвет круга (если RGB выключен)"
    })

    -- ── 4. СЕРВИСЫ ───────────────────────────────────────────────────────────
    local Camera   = workspace.CurrentCamera
    local Players  = game:GetService("Players")
    local RunSvc   = game:GetService("RunService")
    local UserInput = game:GetService("UserInputService")
    local LocalPl  = Players.LocalPlayer

    -- ── 5. TOUCH STATE ───────────────────────────────────────────────────────
    local touching = false

    local tStart = UserInput.TouchStarted:Connect(function() touching = true  end)
    local tEnd   = UserInput.TouchEnded:Connect(function()   touching = false end)

    -- ── 6. HELPERS ───────────────────────────────────────────────────────────
    local function sameTeam(pl)
        return pl.Team ~= nil and pl.Team == LocalPl.Team
    end

    local function getClosest()
        local center   = Vector2.new(Camera.ViewportSize.X / 2,
                                     Camera.ViewportSize.Y / 2)
        local bestPart = nil
        local bestDist = _hax.aim_fov

        for _, pl in ipairs(Players:GetPlayers()) do
            if pl == LocalPl then continue end
            if _hax.aim_team_check and sameTeam(pl) then continue end

            local char = pl.Character
            if not char then continue end

            local part = char:FindFirstChild(_hax.aim_part)
                      or char:FindFirstChild("HumanoidRootPart")
            if not part then continue end

            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end

            local screen, onScreen = Camera:WorldToViewportPoint(part.Position)
            if not onScreen then continue end

            local dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestPart = part
            end
        end

        return bestPart
    end

    local function applyAim(targetPart)
        local camCF    = Camera.CFrame
        local dir      = (targetPart.Position - camCF.Position).Unit
        local targetCF = CFrame.new(camCF.Position, camCF.Position + dir)

        if _hax.aim_mode == "Instant" then
            Camera.CFrame = targetCF
        else
            Camera.CFrame = camCF:Lerp(targetCF, _hax.aim_smooth)
        end
    end

    -- ── 7. RGB STATE ─────────────────────────────────────────────────────────
    local rgbHue = 0

    -- ── 8. TICK ──────────────────────────────────────────────────────────────
    local conn
    conn = RunSvc.RenderStepped:Connect(function(dt)
        if not _hax then
            conn:Disconnect()
            tStart:Disconnect()
            tEnd:Disconnect()
            Fov:Remove()
            return
        end

        -- FOV draw
        local center = Vector2.new(Camera.ViewportSize.X / 2,
                                   Camera.ViewportSize.Y / 2)
        Fov.Position  = center
        Fov.Radius    = _hax.aim_fov
        Fov.Thickness = _hax.aim_fov_thick
        Fov.Visible   = _hax.aim_fov_visible and _hax.aim_assist

        if _hax.aim_fov_rgb then
            rgbHue    = (rgbHue + dt * 0.3) % 1
            Fov.Color = Color3.fromHSV(rgbHue, 1, 1)
        else
            Fov.Color = _hax.aim_fov_color
        end

        -- Aim
        if not _hax.aim_assist then return end
        if not touching then return end

        local target = getClosest()
        if not target then return end

        applyAim(target)
    end)

    __lib.Notify("Aim", "Модуль загружен", 3, __lib._Theme.Accent)
end
