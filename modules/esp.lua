-- modules/esp.lua — haXLite v5
-- ESP: Box, Name, Health, Distance

return function(guiLib)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local Camera = Workspace.CurrentCamera
    local LP = Players.LocalPlayer

    local State = {
        enabled = false,
        box = true,
        name = true,
        health = true,
        distance = true,
        teamCheck = true,
        maxDist = 1000,
        _drawings = {},
        _conn = nil,
    }

    local function getCharacter() return LP.Character end

    local function isValidTarget(p)
        if p == LP then return false end
        local char = p.Character
        if not char then return false end
        local hum = char:FindFirstChild("Humanoid")
        if not hum or hum.Health <= 0 then return false end
        if State.teamCheck and LP.Team and p.Team and LP.Team == p.Team then return false end
        return true
    end

    -- Создание/обновление Drawing объектов
    local function getDrawings(p)
        if not State._drawings[p] then
            State._drawings[p] = {
                box = Drawing.new("Square"),
                name = Drawing.new("Text"),
                health = Drawing.new("Text"),
                distance = Drawing.new("Text")
            }
        end
        return State._drawings[p]
    end

    local function clearDrawings(p)
        if State._drawings[p] then
            for _, d in pairs(State._drawings[p]) do
                pcall(function() d:Remove() end)
            end
            State._drawings[p] = nil
        end
    end

    local function step()
        if not State.enabled then
            for p, d in pairs(State._drawings) do clearDrawings(p) end
            return
        end

        Camera = Workspace.CurrentCamera
        local myChar = getCharacter()
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

        for _, p in ipairs(Players:GetPlayers()) do
            local char = p.Character
            if isValidTarget(p) then
                local root = char:FindFirstChild("HumanoidRootPart")
                local head = char:FindFirstChild("Head")
                local hum = char:FindFirstChild("Humanoid")
                
                if root and head and hum then
                    local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
                    
                    if dist <= State.maxDist then
                        local headPos, onScreen1 = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
                        local rootPos, onScreen2 = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
                        
                        if onScreen1 and onScreen2 then
                            local d = getDrawings(p)
                            
                            -- Box
                            if State.box then
                                local height = math.abs(headPos.Y - rootPos.Y)
                                local width = height / 2
                                d.box.Size = Vector2.new(width, height)
                                d.box.Position = Vector2.new(headPos.X - width/2, headPos.Y)
                                d.box.Color = Color3.fromRGB(0, 255, 255)
                                d.box.Thickness = 1
                                d.box.Visible = true
                            else
                                d.box.Visible = false
                            end
                            
                            -- Name
                            if State.name then
                                d.name.Text = p.Name
                                d.name.Position = Vector2.new(headPos.X, headPos.Y - 15)
                                d.name.Size = 14
                                d.name.Color = Color3.fromRGB(255, 255, 255)
                                d.name.Center = true
                                d.name.Visible = true
                            else
                                d.name.Visible = false
                            end
                            
                            -- Health
                            if State.health then
                                d.health.Text = "HP: " .. math.floor(hum.Health)
                                d.health.Position = Vector2.new(headPos.X, headPos.Y + 5)
                                d.health.Size = 12
                                d.health.Color = Color3.fromRGB(0, 255, 0)
                                d.health.Center = true
                                d.health.Visible = true
                            else
                                d.health.Visible = false
                            end
                            
                            -- Distance
                            if State.distance then
                                d.distance.Text = math.floor(dist) .. "m"
                                d.distance.Position = Vector2.new(headPos.X, rootPos.Y + 15)
                                d.distance.Size = 12
                                d.distance.Color = Color3.fromRGB(200, 200, 200)
                                d.distance.Center = true
                                d.distance.Visible = true
                            else
                                d.distance.Visible = false
                            end
                        else
                            local d = getDrawings(p)
                            d.box.Visible = false
                            d.name.Visible = false
                            d.health.Visible = false
                            d.distance.Visible = false
                        end
                    else
                        local d = getDrawings(p)
                        d.box.Visible = false
                        d.name.Visible = false
                        d.health.Visible = false
                        d.distance.Visible = false
                    end
                end
            else
                local d = State._drawings[p]
                if d then
                    d.box.Visible = false
                    d.name.Visible = false
                    d.health.Visible = false
                    d.distance.Visible = false
                end
            end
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
        for p, _ in pairs(State._drawings) do clearDrawings(p) end
    end

    local function init()
        local tab = guiLib.GetTab and guiLib.GetTab("ESP")
        if not tab then return end

        tab:AddToggle({
            Name = "ESP Enabled",
            Default = false,
            Callback = function(v)
                State.enabled = v
                if v then startLoop() else stopLoop() end
            end
        })

        tab:AddToggle({
            Name = "Box",
            Default = State.box,
            Callback = function(v) State.box = v end
        })

        tab:AddToggle({
            Name = "Name",
            Default = State.name,
            Callback = function(v) State.name = v end
        })

        tab:AddToggle({
            Name = "Health",
            Default = State.health,
            Callback = function(v) State.health = v end
        })

        tab:AddToggle({
            Name = "Distance",
            Default = State.distance,
            Callback = function(v) State.distance = v end
        })

        tab:AddToggle({
            Name = "Team Check",
            Default = State.teamCheck,
            Callback = function(v) State.teamCheck = v end
        })

        tab:AddSlider({
            Name = "Max Distance",
            Min = 100, Max = 5000, Default = State.maxDist,
            Callback = function(v) State.maxDist = v end
        })
    end

    return {
        init = init,
        State = State,
        getConfig = function()
            return {
                enabled = State.enabled,
                box = State.box,
                name = State.name,
                health = State.health,
                distance = State.distance,
                teamCheck = State.teamCheck,
                maxDist = State.maxDist
            }
        end,
        setConfig = function(cfg)
            if cfg.box ~= nil then State.box = cfg.box end
            if cfg.name ~= nil then State.name = cfg.name end
            if cfg.health ~= nil then State.health = cfg.health end
            if cfg.distance ~= nil then State.distance = cfg.distance end
            if cfg.teamCheck ~= nil then State.teamCheck = cfg.teamCheck end
            if cfg.maxDist ~= nil then State.maxDist = cfg.maxDist end
            if cfg.enabled ~= nil and cfg.enabled ~= State.enabled then
                State.enabled = cfg.enabled
                if State.enabled then startLoop() else stopLoop() end
            end
        end
    }
end
