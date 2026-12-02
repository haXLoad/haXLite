-- modules/settings.lua — haXLite v5
-- Staff Detect + Config System (3 слота, авто-сохранение)

return function(guiLib)
    local Players = game:GetService("Players")
    local HttpService = game:GetService("HttpService")

    -- ============================================================
    -- STATE
    -- ============================================================
    local State = {
        staffDetect = false,
        autoSaveSlot = 0,
        alertActive = false,
        _connections = {},
        _thread = nil,
    }

    -- ============================================================
    -- STAFF DETECT — настройки
    -- ============================================================
    local STAFF_NAMES = { "roblox", "builderman", "john.doe", "shedletsky" }
    local GAME_GROUP_ID = 0          -- 0 = отключено
    local STAFF_MIN_RANK = 200

    local function normName(s)
        return tostring(s):lower():gsub("%s+", "")
    end

    local function isStaffByName(p)
        local n = normName(p.Name)
        for _, v in ipairs(STAFF_NAMES) do
            if n == normName(v) then return true end
        end
        return false
    end

    local function isStaffByGroup(p)
        if GAME_GROUP_ID == 0 then return false end
        local ok, rank = pcall(function() return p:GetRankInGroup(GAME_GROUP_ID) end)
        return ok and rank >= STAFF_MIN_RANK
    end

    local function isStaff(p)
        return isStaffByName(p) or isStaffByGroup(p)
    end

    -- алерт: тост + красная рамка + отключение читов
    local function triggerAlert(p)
        if State.alertActive then return end
        State.alertActive = true

        guiLib.Notify("⚠ STAFF DETECTED", p.Name .. " в сервере", 8, "Crimson")
        pcall(function() guiLib.SetTheme("Crimson") end)

        -- отключаем все модули, если они есть
        if guiLib.Loader and guiLib.Loader.DisableAll then
            pcall(guiLib.Loader.DisableAll)
        end

        task.delay(10, function()
            State.alertActive = false
            pcall(function() guiLib.SetTheme("Cyan") end)
        end)
    end

    local function clearAlert()
        State.alertActive = false
    end

    -- скан-луп
    local function startScanLoop()
        if State._thread then return end
        State._thread = task.spawn(function()
            while State.staffDetect do
                pcall(function()
                    for _, p in ipairs(Players:GetPlayers()) do
                        if p ~= Players.LocalPlayer and isStaff(p) then
                            triggerAlert(p)
                        end
                    end
                end)
                task.wait(3)
            end
            State._thread = nil
        end)
    end

    local function stopScanLoop()
        State.staffDetect = false
        State._thread = nil
        clearAlert()
    end

    -- подписки на вход/выход
    local function startSubscription()
        local c1 = Players.PlayerAdded:Connect(function(p)
            if not State.staffDetect then return end
            task.defer(function() if isStaff(p) then triggerAlert(p) end end)
        end)
        local c2 = Players.PlayerRemoving:Connect(function(p)
            if isStaff(p) then clearAlert() end
        end)
        State._connections[#State._connections + 1] = c1
        State._connections[#State._connections + 1] = c2
    end

    local function stopSubscription()
        for _, c in ipairs(State._connections) do
            pcall(function() c:Disconnect() end)
        end
        State._connections = {}
    end

    local function setStaffDetect(enabled)
        State.staffDetect = enabled
        if enabled then
            startSubscription()
            startScanLoop()
            guiLib.Notify("Staff Detect", "включён", 3, "Cyan")
        else
            stopSubscription()
            stopScanLoop()
            guiLib.Notify("Staff Detect", "выключен", 3, "Mono")
        end
    end

    -- ============================================================
    -- CONFIG — сбор состояний
    -- ============================================================
    local CONFIG_DIR = "haXLite/"
    local SLOT_COUNT = 3

    pcall(function()
        if not isfolder(CONFIG_DIR) then
            makefolder(CONFIG_DIR)
        end
    end)

    local function slotPath(slot)
        return CONFIG_DIR .. "config_slot_" .. slot .. ".json"
    end

    local function collectStates()
        local snapshot = {}

        -- собственное состояние
        snapshot["Settings"] = {
            staffDetect = State.staffDetect,
            autoSaveSlot = State.autoSaveSlot,
        }

        -- остальные модули через Loader API
        if guiLib.Loader then
            for _, name in ipairs({ "Aim", "ESP", "Misc" }) do
                local mod = guiLib.Loader.Get(name)
                if mod then
                    if type(mod.getConfig) == "function" then
                        local ok, cfg = pcall(mod.getConfig)
                        if ok and type(cfg) == "table" then
                            snapshot[name] = cfg
                        end
                    elseif type(mod.State) == "table" then
                        local s = {}
                        for k, v in pairs(mod.State) do
                            local t = type(v)
                            if k:sub(1, 1) ~= "_" and (t == "boolean" or t == "number" or t == "string") then
                                s[k] = v
                            end
                        end
                        snapshot[name] = s
                    end
                end
            end
        end

        return snapshot
    end

    local function applyStates(snapshot)
        -- Settings
        if type(snapshot["Settings"]) == "table" then
            local s = snapshot["Settings"]
            if type(s.staffDetect) == "boolean" and s.staffDetect ~= State.staffDetect then
                setStaffDetect(s.staffDetect)
            end
            if type(s.autoSaveSlot) == "number" and s.autoSaveSlot ~= State.autoSaveSlot then
                -- автосейв обрабатывается ниже, здесь только запоминаем
                State.autoSaveSlot = s.autoSaveSlot
            end
        end

        -- остальные модули
        if guiLib.Loader then
            for _, name in ipairs({ "Aim", "ESP", "Misc" }) do
                local mod = guiLib.Loader.Get(name)
                local s = snapshot[name]
                if mod and type(s) == "table" then
                    if type(mod.setConfig) == "function" then
                        pcall(mod.setConfig, s)
                    elseif type(mod.setState) == "function" then
                        pcall(mod.setState, s)
                    elseif type(mod.State) == "table" then
                        for k, v in pairs(s) do
                            if mod.State[k] ~= nil then
                                mod.State[k] = v
                            end
                        end
                    end
                end
            end
        end
    end

    -- ============================================================
    -- CONFIG — сохранение / загрузка / удаление
    -- ============================================================
    local function saveSlot(slot)
        local ok, err = pcall(function()
            local data = collectStates()
            data.__meta = {
                slot = slot,
                savedAt = os.time(),
                version = "5.0",
            }
            local json = HttpService:JSONEncode(data)
            writefile(slotPath(slot), json)
        end)

        if ok then
            guiLib.Notify("Config", "Слот " .. slot .. " сохранён ✓", 3, "Cyan")
        else
            guiLib.Notify("Config", "Ошибка сохранения: " .. tostring(err), 4, "Crimson")
        end
    end

    local function loadSlot(slot)
        local path = slotPath(slot)
        local exists = false
        pcall(function() exists = isfile(path) end)

        if not exists then
            guiLib.Notify("Config", "Слот " .. slot .. " пуст", 3, "Mono")
            return
        end

        local ok, err = pcall(function()
            local json = readfile(path)
            local data = HttpService:JSONDecode(json)
            applyStates(data)
        end)

        if ok then
            guiLib.Notify("Config", "Слот " .. slot .. " загружен ✓", 3, "Cyan")
        else
            guiLib.Notify("Config", "Ошибка загрузки: " .. tostring(err), 4, "Crimson")
        end
    end

    local function clearSlot(slot)
        pcall(function()
            local path = slotPath(slot)
            if isfile(path) then
                delfile(path)
            end
        end)
        guiLib.Notify("Config", "Слот " .. slot .. " очищен", 2, "Mono")
    end

    -- ============================================================
    -- АВТО-СОХРАНЕНИЕ
    -- ============================================================
    local autoSaveThread = nil

    local function setAutoSave(slot)
        State.autoSaveSlot = slot
        if autoSaveThread then
            autoSaveThread = nil
        end
        if slot == 0 then return end

        autoSaveThread = task.spawn(function()
            while State.autoSaveSlot == slot do
                task.wait(30)
                if State.autoSaveSlot == slot then
                    pcall(function()
                        local data = collectStates()
                        data.__meta = {
                            slot = slot,
                            savedAt = os.time(),
                            version = "5.0",
                            auto = true,
                        }
                        writefile(slotPath(slot), HttpService:JSONEncode(data))
                    end)
                end
            end
        end)
    end

    -- ============================================================
    -- INIT — привязка к GUI
    -- ============================================================
    local function init()
        guiLib.Notify("Settings", "модуль загружен", 2, "Mono")

        local tab = guiLib.GetTab and guiLib.GetTab("Settings")
        if not tab then
            warn("[haXLite] Settings: вкладка Settings не найдена")
            return
        end

        -- Staff Detect
        tab:AddToggle({
            Name = "Staff Detect",
            Desc = "Оповещение при входе стаффа, авто-отключение читов",
            Default = State.staffDetect,
            Callback = setStaffDetect,
        })

        tab:AddInfo("── Config ──")

        -- слоты
        for slot = 1, SLOT_COUNT do
            tab:AddButton("Сохранить слот " .. slot, function() saveSlot(slot) end)
            tab:AddButton("Загрузить слот " .. slot, function() loadSlot(slot) end)
            tab:AddButton("Очистить слот " .. slot, function() clearSlot(slot) end)
            if slot < SLOT_COUNT then
                tab:AddInfo("──")
            end
        end

        tab:AddInfo("── Авто-сохранение ──")

        -- выбор слота для автосейва (0 = выкл)
        tab:AddDropdown({
            Name = "Авто-сохранение в слот",
            Options = { "Выкл", "Слот 1", "Слот 2", "Слот 3" },
            Default = "Выкл",
            Callback = function(choice)
                if choice == "Выкл" then
                    setAutoSave(0)
                else
                    local n = tonumber(choice:match("%d+"))
                    if n then setAutoSave(n) end
                end
            end,
        })
    end

    -- экспорт для автосейва извне (если нужно)
    State.saveSlot = saveSlot
    State.loadSlot = loadSlot
    State.clearSlot = clearSlot
    State.setAutoSave = setAutoSave
    State.setStaffDetect = setStaffDetect

    return {
        init = init,
        State = State,
    }
end
