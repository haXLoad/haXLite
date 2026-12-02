-- modules/misc.lua — haXLite v5
-- Утилиты: WalkSpeed, JumpPower, Fly, FPS Unlocker

return function(guiLib)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local LP = Players.LocalPlayer
    local Camera = Workspace.CurrentCamera

    local State = {
        walkSpeed = 16,
        jumpPower = 50,
        fly = false,
        flySpeed = 50,
        fpsCap = 240,
        _flyConn = nil,
        _fpsConn = nil
    }

    local function getChar()
        return LP.Character or LP.CharacterAdded:Wait()
    end

    local function applyWalkSpeed()
        local char = getChar()
        local hum = char and char:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed = State.walkSpeed end
    end

    local function applyJumpPower()
        local char = getChar()
        local hum = char and char:FindFirstChild("Humanoid")
        if hum then hum.JumpPower = State.jumpPower end
    end

    -- FLY (упрощённый)
    local function updateFly()
        if State._flyConn then
            State._flyConn:Disconnect()
            State._flyConn = nil
        end
        if not State.fly then return end

        local bodyVel = Instance.new("BodyVelocity")
        bodyVel.Name = "haXFly"
        bodyVel.Velocity = Vector3.zero
        bodyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bodyVel.Parent = getChar():FindFirstChild("HumanoidRootPart")

        local bodyGyro = Instance.new("BodyGyro")
        bodyGyro.Name = "haXFlyGyro"
        bodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
        bodyGyro.P = 1000
        bodyGyro.Parent = bodyVel.Parent

        State._flyConn = RunService.RenderStepped:Connect(function()
            local root = getChar():FindFirstChild("HumanoidRootPart")
            if not root or not State.fly then
                if bodyVel then bodyVel:Destroy() end
                if bodyGyro then bodyGyro:Destroy() end
                if State._flyConn then State._flyConn:Disconnect() end
                return
            end
            bodyVel.Parent = root
            bodyGyro.Parent = root

            local cam = Workspace.CurrentCamera
            local moveDir = Vector3.zero
            local hum = getChar():FindFirstChild("Humanoid")
            
            if hum and hum.MoveDirection.Magnitude > 0 then
                moveDir = cam.CFrame:VectorToWorldSpace(hum.MoveDirection)
            end
            
            bodyVel.Velocity = moveDir * State.flySpeed
            bodyGyro.CFrame = cam.CFrame
        end)
    end

    -- FPS Unlocker (симуляция через RenderStepped)
    local function updateFps()
        if State._fpsConn then
            State._fpsConn:Disconnect()
            State._fpsConn = nil
        end
        if State.fpsCap > 240 then
            State._fpsConn = RunService.RenderStepped:Connect(function()
                -- Не дает рендеру упасть ниже, если движок позволяет
                -- В Roblox это по сути просто пинг рендера без сна
            end)
        end
    end

    local function init()
        local tab = guiLib.GetTab and guiLib.GetTab("Move")
        if not tab then return end

        tab:AddSlider({
            Name = "WalkSpeed",
            Min = 16, Max = 500, Default = State.walkSpeed,
            Callback = function(v) 
                State.walkSpeed = v
                applyWalkSpeed()
            end
        })

        tab:AddSlider({
            Name = "JumpPower",
            Min = 50, Max = 500, Default = State.jumpPower,
            Callback = function(v) 
                State.jumpPower = v
                applyJumpPower()
            end
        })

        tab:AddToggle({
            Name = "Fly",
            Default = State.fly,
            Callback = function(v)
                State.fly = v
                updateFly()
            end
        })

        tab:AddSlider({
            Name = "Fly Speed",
            Min = 10, Max = 500, Default = State.flySpeed,
            Callback = function(v) State.flySpeed = v end
        })

        tab:AddSlider({
            Name = "FPS Target",
            Min = 60, Max = 360, Default = State.fpsCap,
            Callback = function(v) 
                State.fpsCap = v
                updateFps()
            end
        })

        -- Автоприменение при респавне
        LP.CharacterAdded:Connect(function()
            task.wait(1)
            applyWalkSpeed()
            applyJumpPower()
        end)
    end

    return {
        init = init,
        State = State,
        getConfig = function()
            return {
                walkSpeed = State.walkSpeed,
                jumpPower = State.jumpPower,
                fly = State.fly,
                flySpeed = State.flySpeed,
                fpsCap = State.fpsCap
            }
        end,
        setConfig = function(cfg)
            if cfg.walkSpeed then State.walkSpeed = cfg.walkSpeed; applyWalkSpeed() end
            if cfg.jumpPower then State.jumpPower = cfg.jumpPower; applyJumpPower() end
            if cfg.flySpeed then State.flySpeed = cfg.flySpeed end
            if cfg.fpsCap then State.fpsCap = cfg.fpsCap; updateFps() end
            if cfg.fly ~= nil and cfg.fly ~= State.fly then
                State.fly = cfg.fly
                updateFly()
            end
        end
    }
end
