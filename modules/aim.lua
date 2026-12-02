-- modules/aim.lua — haXLite v5
-- Aimbot: FOV, Smooth, Wallcheck, Hitbox, Teamcheck

return function(guiLib)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local Camera = Workspace.CurrentCamera
    local LP = Players.LocalPlayer

    local State = {
        enabled = false,
        fov = 120,
        smoothness = 5,
        teamCheck = true,
        wallCheck = true,
        hitbox = "Head", -- Head, Torso, HumanoidRootPart
        _conn = nil,
        _drawing = nil,
    }

    -- ============================================================
    -- УТИЛИТЫ
    -- ============================================================
    local function getCharacter()
        return LP.Character or LP.CharacterAdded:Wait()
    end

    local function getRoot(char)
        return char and char:FindFirstChild("HumanoidRootPart")
    end

    local function getHumanoid(char)
        return char and char:FindFirstChild("Humanoid")
    end

    -- Проверка на живого противника
    local function isValidTarget(p)
        if p == LP then return false end
        local char = p.Character
        if not char then return false end
        local hum = getHumanoid(char)
        if not hum or hum.Health <= 0 then return false end
        local root = getRoot(char)
        if not root then return false end

        if State.teamCheck and LP.Team and p.Team and LP.Team == p.Team then
            return false
        end
        return true
    end

    -- Получение позиции хитбокса
    local function getHitPos(char)
        if State.hitbox == "Head" and char:FindFirstChild("Head") then
            return char.Head.Position
        elseif State.hitbox == "Torso" and char:FindFirstChild("UpperTorso") then
            return char.UpperTorso.Position
        elseif char:FindFirstChild("HumanoidRootPart") then
            return char.HumanoidRootPart.Position
        end
        return nil
    end

    -- Проверка прямой видимости (Raycast)
    local function isVisible(targetPos)
        local char = getCharacter()
        local root = getRoot(char)
        if not root then return false end
        local origin = root.Position
        local dir = targetPos - origin

        local params = RaycastParams.new()
        params.FilterDescendantsInstances = { getCharacter(), LP }
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true

        local hit = Workspace:Raycast(origin, dir, params)
        return hit == nil
    end

    -- ============================================================
    -- ЛОГИКА ПРИЦЕЛА
    -- ============================================================
    local function getBestTarget()
        local center = Camera.ViewportSize / 2
        local closest = nil
        local minDist = State.fov

        for _, p in ipairs(Players:GetPlayers()) do
            if isValidTarget(p) then
                local char = p.Character
                local hitPos = getHitPos(char)
                if hitPos then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(hitPos)
                    if onScreen then
                        local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                        if dist < minDist then
                            if not State.wallCheck or isVisible(hitPos) then
                                minDist = dist
                                closest = hitPos
                            end
                        end
                    end
                end
            end
        end
        return closest
    end

    local function step()
        if not State.enabled then return end

        -- Обновляем камеру, если её пересоздали
        Camera = Workspace.CurrentCamera

        local targetPos = getBestTarget()
        if targetPos then
            -- Плавное наведение
            local currentCFrame = Camera.CFrame
            local targetCFrame = CFrame.new(currentCFrame.Position, targetPos)
            Camera.CFrame = currentCFrame:Lerp(targetCFrame, 1 / State.smoothness)
        end
    end

    local function startLoop()
        if State._conn then return end
        State._conn = RunService.RenderStepped:Connect(function()
            pcall(step)
        end)
    end

    local function stopLoop()
        if State._conn then
            State._conn:Disconnect()
            State._conn = nil
        end
    end

    -- Отрисовка FOV круга (если Drawing доступен)
    local function updateFovVisual()
        if not Drawing then return end
        if State.enabled then
            if not State._drawing then
                State._drawing = Drawing.new("Circle")
                State._drawing.Thickness = 1
                State._drawing.NumSides = 40
                State._drawing.Transparency = 1
                State._drawing.Color = Color3.fromRGB(0, 255, 255)
            end
            local center = Camera.ViewportSize / 2
            State._drawing.Position = center
            State._drawing.Radius = State.fov
            State._drawing.Visible = true
        else
            if State._drawing then
                State._drawing.Visible = false
            end
        end
    end

    -- ============================================================
    -- INIT — привязка к GUI
    -- ============================================================
    local function init()
        local tab = guiLib.GetTab and guiLib.GetTab("Aim")
        if not tab then return end

        tab:AddToggle({
            Name = "Aimbot",
            Default = false,
            Callback = function(v)
                State.enabled = v
                if v then startLoop() else stopLoop() end
                updateFovVisual()
            end
        })

        tab:AddSlider({
            Name = "FOV",
            Min = 10, Max = 500, Default = State.fov,
            Callback = function(v)
                State.fov = v
                updateFovVisual()
            end
        })

        tab:AddSlider({
            Name = "Smoothness",
            Min = 1, Max = 20, Default = State.smoothness,
            Callback = function(v) State.smoothness = v end
        })

        tab:AddDropdown({
            Name = "Hitbox",
            Options = { "Head", "Torso", "HumanoidRootPart" },
            Default = "Head",
            Callback = function(v) State.hitbox = v end
        })

        tab:AddToggle({
            Name = "Team Check",
            Default = State.teamCheck,
            Callback = function(v) State.teamCheck = v end
        })

        tab:AddToggle({
            Name = "Wall Check",
            Default = State.wallCheck,
            Callback = function(v) State.wallCheck = v end
        })

        -- Обновление FOV при ресайзе окна
        if Camera then
            Camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateFovVisual)
        end
    end

    return {
        init = init,
        State = State,
        getConfig = function()
            return {
                enabled = State.enabled,
                fov = State.fov,
                smoothness = State.smoothness,
                teamCheck = State.teamCheck,
                wallCheck = State.wallCheck,
                hitbox = State.hitbox
            }
        end,
        setConfig = function(cfg)
            if cfg.fov then State.fov = cfg.fov end
            if cfg.smoothness then State.smoothness = cfg.smoothness end
            if cfg.teamCheck ~= nil then State.teamCheck = cfg.teamCheck end
            if cfg.wallCheck ~= nil then State.wallCheck = cfg.wallCheck end
            if cfg.hitbox then State.hitbox = cfg.hitbox end
            if cfg.enabled ~= nil and cfg.enabled ~= State.enabled then
                State.enabled = cfg.enabled
                if State.enabled then startLoop() else stopLoop() end
            end
        end
    }
end
