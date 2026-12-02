--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — modules/settings.lua                             ║
║  Staff Detect + Config UI                                        ║
║  Delta Executor · Android                                        ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib)

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP         = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════════
-- ГЛОБАЛЬНЫЙ РЕЕСТР ЧИТОВ
-- Любой модуль регистрирует свои Toggle через:
--   guiLib.CheatRegistry.Register("SilentAim", toggleObj)
-- Staff Detect вызывает .DisableAll() — все читы выключаются
-- ═══════════════════════════════════════════════════════════════
guiLib.CheatRegistry = guiLib.CheatRegistry or {
    _list = {},
    Register = function(self, name, toggleObj)
        -- toggleObj должен иметь метод .Set(bool)
        self._list[name] = toggleObj
    end,
    DisableAll = function(self)
        for name, obj in pairs(self._list) do
            pcall(function()
                if obj and obj.Set then obj.Set(false) end
            end)
        end
    end,
}

-- ═══════════════════════════════════════════════════════════════
-- STAFF DETECT — КОНФИГ
-- ═══════════════════════════════════════════════════════════════
local SD = {
    enabled     = false,
    autoDisable = true,   -- авто-выкл читов при детекте
    cooldown    = 30,     -- секунд между повторными алертами
    _lastAlert  = 0,
    _detected   = {},     -- { [userId] = true } уже алертили
    _conn       = nil,    -- RunService connection
}

-- ── Слой 1: подозрительные имена ────────────────────────────
-- Добавляй сюда известные staff-ники конкретной игры
local STAFF_NAMES = {
    -- универсальные Roblox staff
    ["roblox"]          = true,
    ["builderman"]      = true,
    -- паттерны (проверяем через string.find)
    -- добавляй ники конкретной игры ниже:
    -- ["gamemod"]      = true,
    -- ["admin_"]       = true,  ← проверяется как substring
}

-- ── Слой 2: подозрительные DisplayName паттерны ─────────────
local STAFF_DISPLAY_PATTERNS = {
    "%[MOD%]", "%[ADMIN%]", "%[DEV%]", "%[STAFF%]",
    "%[CM%]",  "%[GM%]",   "moderator", "administrator",
}

-- ── Слой 3: детект по рангу в группе (если игра с группой) ──
-- Заполняется автоматически если игра принадлежит группе
local GAME_GROUP_ID = nil  -- определяем ниже автоматически

local function detectGroupId()
    pcall(function()
        local info = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
        -- game.CreatorType == Enum.CreatorType.Group → игра группы
        if game.CreatorType == Enum.CreatorType.Group then
            GAME_GROUP_ID = game.CreatorId
        end
    end)
end
task.spawn(detectGroupId)

-- ─────────────────────────────────────────────────────────────
-- ПРОВЕРКА ОДНОГО ИГРОКА
-- ─────────────────────────────────────────────────────────────
local function checkPlayer(player)
    if player == LP then return false, nil end

    local name    = string.lower(player.Name)
    local display = string.lower(player.DisplayName)
    local reason  = nil

    -- Слой 1: точное совпадение имени
    if STAFF_NAMES[name] then
        reason = "Имя: " .. player.Name
    end

    -- Слой 1б: substring — ищем паттерны в имени
    if not reason then
        for pat in pairs(STAFF_NAMES) do
            if string.find(name, pat, 1, true) then
                reason = "Имя содержит: " .. pat
                break
            end
        end
    end

    -- Слой 2: паттерны в DisplayName
    if not reason then
        for _, pat in ipairs(STAFF_DISPLAY_PATTERNS) do
            if string.find(display, pat) then
                reason = "DisplayName: " .. player.DisplayName
                break
            end
        end
    end

    -- Слой 3: ранг в группе игры (≥200 = модератор и выше)
    if not reason and GAME_GROUP_ID then
        local ok, rank = pcall(function()
            return player:GetRankInGroup(GAME_GROUP_ID)
        end)
        if ok and rank >= 200 then
            reason = "Ранг в группе: " .. tostring(rank)
        end
    end

    return reason ~= nil, reason
end

-- ─────────────────────────────────────────────────────────────
-- АЛЕРТ
-- ─────────────────────────────────────────────────────────────
local function alert(player, reason)
    local now = os.clock()
    local uid = player.UserId

    -- cooldown между алертами одного игрока
    if SD._detected[uid] and (now - SD._detected[uid]) < SD.cooldown then
        return
    end
    SD._detected[uid] = now

    -- тост
    guiLib.Notify(
        "⚠ STAFF DETECTED",
        player.Name .. " · " .. (reason or "?"),
        5,
        Color3.fromRGB(255, 50, 70)
    )

    -- красная рамка через SetTheme (временно меняем accent)
    -- Пульсируем рамку через GUI если доступен метод
    if guiLib.PulseAlert then
        pcall(guiLib.PulseAlert)
    end

    -- авто-выкл читов
    if SD.autoDisable then
        pcall(function()
            guiLib.CheatRegistry:DisableAll()
        end)
        guiLib.Notify(
            "haXLite",
            "Все читы отключены",
            3,
            Color3.fromRGB(255, 170, 40)
        )
    end

    warn("[haXLite] Staff detected: " .. player.Name .. " | " .. (reason or "?"))
end

-- ─────────────────────────────────────────────────────────────
-- СКАНИРОВАНИЕ
-- ─────────────────────────────────────────────────────────────
local function scanPlayer(player)
    if not SD.enabled then return end
    task.spawn(function()
        -- ждём пока персонаж загрузится
        task.wait(2)
        if not player or not player.Parent then return end
        local isStaff, reason = checkPlayer(player)
        if isStaff then alert(player, reason) end
    end)
end

local function startDetect()
    -- сканируем уже существующих
    for _, p in ipairs(Players:GetPlayers()) do
        scanPlayer(p)
    end
    -- новые игроки
    SD._conn = Players.PlayerAdded:Connect(function(p)
        scanPlayer(p)
    end)
    -- периодический ресканALL каждые 60 секунд
    -- (на случай если DisplayName обновился или ранг изменился)
    task.spawn(function()
        while SD.enabled do
            task.wait(60)
            if not SD.enabled then break end
            for _, p in ipairs(Players:GetPlayers()) do
                local isStaff, reason = checkPlayer(p)
                if isStaff then alert(p, reason) end
            end
        end
    end)
end

local function stopDetect()
    if SD._conn then
        SD._conn:Disconnect()
        SD._conn = nil
    end
    SD._detected = {}
end

-- ─────────────────────────────────────────────────────────────
-- ПУБЛИЧНЫЙ API (для других модулей)
-- ─────────────────────────────────────────────────────────────
guiLib.StaffDetect = {
    -- добавить имя в whitelist вручную
    AddName = function(name)
        STAFF_NAMES[string.lower(name)] = true
    end,
    -- проверить игрока вручную
    Check = checkPlayer,
    -- включить/выключить
    SetEnabled = function(v)
        SD.enabled = v
        if v then startDetect() else stopDetect() end
    end,
}

-- ─────────────────────────────────────────────────────────────
-- INIT — подключение к GUI вкладке Settings
-- ─────────────────────────────────────────────────────────────
local function init()
    -- Когда GUI v5 добавит GetTab:
    --
    -- local tab = guiLib.GetTab("Settings")
    --
    -- local sec = tab:Section("Staff Detect", "Left")
    -- sec:Toggle({
    --     Name = "Staff Detect",
    --     Icon = "SD",
    --     Desc = "Детект модераторов в игре",
    --     Default = false,
    --     Callback = function(v)
    --         SD.enabled = v
    --         if v then startDetect() else stopDetect() end
    --         guiLib.Notify("Staff Detect", v and "Включён" or "Выключён", 2)
    --     end
    -- })
    -- sec:Toggle({
    --     Name = "Auto-disable cheats",
    --     Icon = "AD",
    --     Desc = "Выкл все читы при детекте",
    --     Default = true,
    --     Callback = function(v) SD.autoDisable = v end
    -- })
    -- sec:Slider({
    --     Name = "Alert cooldown",
    --     Min = 10, Max = 120, Step = 10, Default = 30, Suffix = "s",
    --     Callback = function(v) SD.cooldown = v end
    -- })
    -- sec:Button({
    --     Name = "Scan now",
    --     Callback = function()
    --         local found = 0
    --         for _, p in ipairs(Players:GetPlayers()) do
    --             local isStaff, reason = checkPlayer(p)
    --             if isStaff then alert(p, reason); found = found + 1 end
    --         end
    --         if found == 0 then
    --             guiLib.Notify("Staff Detect", "Стафф не найден", 2)
    --         end
    --     end
    -- })
    --
    -- local sec2 = tab:Section("Staff Names", "Right")
    -- sec2:Info("Слой 1", "Точные имена / substring")
    -- sec2:Info("Слой 2", "DisplayName паттерны [MOD] [ADMIN]...")
    -- sec2:Info("Слой 3", "Ранг в группе ≥200 (авто-детект)")
    -- sec2:Input({
    --     Name = "Добавить имя",
    --     Icon = "AD",
    --     Placeholder = "username...",
    --     Callback = function(v)
    --         if v and v ~= "" then
    --             guiLib.StaffDetect.AddName(v)
    --             guiLib.Notify("Staff Detect", "Добавлено: " .. v, 2)
    --         end
    --     end
    -- })

    guiLib.Notify("Settings", "Staff Detect готов", 2)
end

return {
    init  = init,
    SD    = SD,
}

end
