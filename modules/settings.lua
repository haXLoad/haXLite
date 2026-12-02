-- haXLite | modules/settings.lua
-- Platform: Delta Executor, Android (Project Delta)
-- Module: Settings + Staff Detect
-- Pattern: register-dispatch-act-unregister
-- Requires: guiLib (haXLite v4.2 __lib interface)

return function(guiLib)

  -- ─── State ────────────────────────────────────────────────────────────────
  local State = {
    staffDetect  = false,   -- toggle master
    alertActive  = false,   -- рамка сейчас красная
    _connections = {},      -- RBXScriptConnection[] для unsubscribe
    _thread      = nil,     -- scan loop thread
  }

  -- ─── Staff Whitelist ──────────────────────────────────────────────────────
  -- Имена не чувствительны к регистру (сравниваем через lower())
  local STAFF_NAMES = {
    -- Roblox корпоративные аккаунты
    "roblox", "builderman", "john.doe",
    -- Добавь имена модераторов конкретной игры сюда:
    -- "GameModName1", "GameModName2",
  }

  -- Группа игры (0 = игра не групповая, детект по группе отключён)
  local GAME_GROUP_ID = 0
  -- Минимальный ранг считать стаффом (если группа задана)
  local STAFF_MIN_RANK = 200

  -- ─── Helpers ──────────────────────────────────────────────────────────────
  local function normName(s)
    return tostring(s):lower():gsub("%s+", "")
  end

  local function isStaffByName(player)
    local n = normName(player.Name)
    for _, v in ipairs(STAFF_NAMES) do
      if n == normName(v) then return true end
    end
    return false
  end

  local function isStaffByGroup(player)
    if GAME_GROUP_ID == 0 then return false end
    local ok, rank = pcall(function()
      return player:GetRankInGroup(GAME_GROUP_ID)
    end)
    return ok and (rank >= STAFF_MIN_RANK)
  end

  local function isStaff(player)
    return isStaffByName(player) or isStaffByGroup(player)
  end

  -- ─── Alert ────────────────────────────────────────────────────────────────
  local function triggerAlert(player)
    if State.alertActive then return end
    State.alertActive = true

    -- Тост
    guiLib.Notify(
      "⚠️ STAFF DETECTED",
      player.Name .. " in server",
      8,
      "Crimson"
    )

    -- Авто-откл читов через guiLib.Destroy()
    -- guiLib.Destroy() — ядерный вариант, раскомментируй если нужно
    -- guiLib.Destroy()

    -- Сброс флага через 10 с (повторный алерт если стафф ещё здесь)
    task.delay(10, function()
      State.alertActive = false
    end)
  end

  local function clearAlert()
    State.alertActive = false
  end

  -- ─── Scan loop ────────────────────────────────────────────────────────────
  -- Опрос каждые 3 с: проверяем всех игроков в Players
  local function startScanLoop()
    if State._thread then return end          -- уже запущен
    State._thread = task.spawn(function()
      while State.staffDetect do
        local ok, err = pcall(function()
          local Players = game:GetService("Players")
          local localPlayer = Players.LocalPlayer
          for _, p in ipairs(Players:GetPlayers()) do
            if p ~= localPlayer and isStaff(p) then
              triggerAlert(p)
            end
          end
        end)
        if not ok then
          guiLib.Notify("Staff Detect", "scan error: " .. tostring(err), 4, "Mono")
        end
        task.wait(3)
      end
      State._thread = nil
    end)
  end

  local function stopScanLoop()
    State.staffDetect = false   -- loop видит false → выходит
    State._thread = nil
    clearAlert()
  end

  -- ─── PlayerAdded subscription ─────────────────────────────────────────────
  -- Мгновенная реакция на вход стаффа, не ждём следующего цикла
  local function startSubscription()
    local Players = game:GetService("Players")

    local connAdded = Players.PlayerAdded:Connect(function(p)
      if not State.staffDetect then return end
      task.defer(function()          -- defer: дать время загрузиться характеристикам
        if isStaff(p) then
          triggerAlert(p)
        end
      end)
    end)

    local connRemoved = Players.PlayerRemoving:Connect(function(p)
      -- Если стафф ушёл — сброс алерта
      if isStaff(p) then clearAlert() end
    end)

    State._connections[#State._connections + 1] = connAdded
    State._connections[#State._connections + 1] = connRemoved
  end

  local function stopSubscription()
    for _, conn in ipairs(State._connections) do
      pcall(function() conn:Disconnect() end)
    end
    State._connections = {}
  end

  -- ─── Toggle handler ───────────────────────────────────────────────────────
  local function onStaffDetectToggle(enabled)
    State.staffDetect = enabled
    if enabled then
      startSubscription()
      startScanLoop()
      guiLib.Notify("Staff Detect", "enabled", 3, "Cyan")
    else
      stopSubscription()
      stopScanLoop()
      guiLib.Notify("Staff Detect", "disabled", 3, "Mono")
    end
  end

  -- ─── Init ─────────────────────────────────────────────────────────────────
  -- GUI-компоненты регистрируются здесь.
  -- haXLite v4.2 ожидает: guiLib не содержит AddTab/AddToggle напрямую —
  -- модуль получает уже построенный guiLib (__lib).
  -- Если твой loader передаёт Tab-объект — замени guiLib на tabRef ниже.
  local function init()
    -- Тост подтверждения загрузки модуля
    guiLib.Notify("Settings", "module loaded", 2, "Mono")

    -- Если guiLib имеет доступ к Settings-вкладке напрямую, добавь Toggle:
    -- local settingsTab = guiLib.GetTab and guiLib.GetTab("Settings")
    -- if settingsTab then
    --   settingsTab:AddToggle("Staff Detect", false, onStaffDetectToggle)
    -- end
    --
    -- Если нет — Toggle регистрируй в том месте где haXlite.lua строит вкладки.
    -- Колбэк: onStaffDetectToggle(bool)
  end

  -- ─── Reverse ──────────────────────────────────────────────────────────────
  local function destroy()
    stopSubscription()
    stopScanLoop()
  end

  return {
    init    = init,
    destroy = destroy,
    State   = State,
    -- Экспорт колбэка для ручной привязки к Toggle в GUI
    onToggle = onStaffDetectToggle,
    -- Экспорт для Config-системы (пункт 3)
    getState = function() return State.staffDetect end,
    setState = function(v) onStaffDetectToggle(v) end,
  }
end
