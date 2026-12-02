-- haXLite | modules/settings.lua
-- Platform: Delta Executor, Android (Project Delta)
-- Includes: Staff Detect + Config System (3 слота, writefile/readfile, авто-сохранение)

return function(guiLib)

-- ════════════════════════════════════════════════════════════════
-- STATE
-- ════════════════════════════════════════════════════════════════
local State = {
  staffDetect  = false,
  alertActive  = false,
  _connections = {},
  _thread      = nil,
}

-- ════════════════════════════════════════════════════════════════
-- STAFF DETECT — настройки
-- ════════════════════════════════════════════════════════════════
local STAFF_NAMES    = { "roblox", "builderman", "john.doe" }
local GAME_GROUP_ID  = 0
local STAFF_MIN_RANK = 200

-- ════════════════════════════════════════════════════════════════
-- STAFF DETECT — helpers
-- ════════════════════════════════════════════════════════════════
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

-- ════════════════════════════════════════════════════════════════
-- STAFF DETECT — alert
-- ════════════════════════════════════════════════════════════════
local function triggerAlert(p)
  if State.alertActive then return end
  State.alertActive = true
  guiLib.Notify("⚠️ STAFF DETECTED", p.Name .. " in server", 8, "Crimson")
  task.delay(10, function() State.alertActive = false end)
end

local function clearAlert()
  State.alertActive = false
end

-- ════════════════════════════════════════════════════════════════
-- STAFF DETECT — scan loop
-- ════════════════════════════════════════════════════════════════
local function startScanLoop()
  if State._thread then return end
  State._thread = task.spawn(function()
    while State.staffDetect do
      pcall(function()
        local Players = game:GetService("Players")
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

-- ════════════════════════════════════════════════════════════════
-- STAFF DETECT — subscriptions
-- ════════════════════════════════════════════════════════════════
local function startSubscription()
  local Pl = game:GetService("Players")
  local c1 = Pl.PlayerAdded:Connect(function(p)
    if not State.staffDetect then return end
    task.defer(function() if isStaff(p) then triggerAlert(p) end end)
  end)
  local c2 = Pl.PlayerRemoving:Connect(function(p)
    if isStaff(p) then clearAlert() end
  end)
  State._connections[#State._connections+1] = c1
  State._connections[#State._connections+1] = c2
end

local function stopSubscription()
  for _, c in ipairs(State._connections) do pcall(function() c:Disconnect() end) end
  State._connections = {}
end

local function onStaffDetectToggle(enabled)
  State.staffDetect = enabled
  if enabled then
    startSubscription(); startScanLoop()
    guiLib.Notify("Staff Detect", "enabled", 3, "Cyan")
  else
    stopSubscription(); stopScanLoop()
    guiLib.Notify("Staff Detect", "disabled", 3, "Mono")
  end
end

-- ════════════════════════════════════════════════════════════════
-- CONFIG СИСТЕМА
-- ════════════════════════════════════════════════════════════════
-- Delta поддерживает writefile / readfile / isfile
-- JSON: используем встроенный game:GetService("HttpService"):JSONEncode/Decode
-- Путь: haXLite/config_slot_N.json  (N = 1,2,3)
-- ════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local CONFIG_DIR  = "haXLite/"
local SLOT_COUNT  = 3

-- Убеждаемся что папка есть (Delta: makefolder не кидает если уже есть)
pcall(function()
  if not isfolder(CONFIG_DIR) then
    makefolder(CONFIG_DIR)
  end
end)

local function slotPath(slot)
  return CONFIG_DIR .. "config_slot_" .. slot .. ".json"
end

-- ─── Сбор состояний всех модулей ──────────────────────────────
-- Каждый модуль может экспортировать getConfig() → { key = value }
-- Fallback: читаем .State напрямую, исключаем служебные поля (_*)
local function collectAllStates()
  local snapshot = {}

  -- Settings (этот модуль)
  snapshot["Settings"] = {
    staffDetect = State.staffDetect,
  }

  -- Остальные модули через Loader API
  if guiLib.Loader then
    for _, name in ipairs({ "Aim", "ESP", "Misc" }) do
      local mod = guiLib.Loader.Get(name)
      if mod then
        if type(mod.getConfig) == "function" then
          -- Модуль сам знает что сохранять
          local ok, cfg = pcall(mod.getConfig)
          if ok and type(cfg) == "table" then
            snapshot[name] = cfg
          end
        elseif type(mod.State) == "table" then
          -- Fallback: берём State, пропускаем служебные поля
          local s = {}
          for k, v in pairs(mod.State) do
            local t = type(v)
            if k:sub(1,1) ~= "_" and (t == "boolean" or t == "number" or t == "string") then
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

-- ─── Применение состояний ─────────────────────────────────────
local function applyAllStates(snapshot)
  -- Settings
  if type(snapshot["Settings"]) == "table" then
    local s = snapshot["Settings"]
    if type(s.staffDetect) == "boolean" then
      onStaffDetectToggle(s.staffDetect)
    end
  end

  -- Остальные модули
  if guiLib.Loader then
    for _, name in ipairs({ "Aim", "ESP", "Misc" }) do
      local mod = guiLib.Loader.Get(name)
      local s   = snapshot[name]
      if mod and type(s) == "table" then
        if type(mod.setConfig) == "function" then
          -- Модуль сам умеет применять
          pcall(mod.setConfig, s)
        elseif type(mod.setState) == "function" then
          pcall(mod.setState, s)
        elseif type(mod.State) == "table" then
          -- Fallback: пишем напрямую в State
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

-- ─── Сохранение слота ─────────────────────────────────────────
local function saveSlot(slot)
  local ok, err = pcall(function()
    local data = collectAllStates()
    data.__meta = {
      slot    = slot,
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

-- ─── Загрузка слота ───────────────────────────────────────────
local function loadSlot(slot)
  local path = slotPath(slot)

  local exists = pcall(function()
    if not isfile(path) then error("not found") end
  end)

  -- isfile возвращает bool, pcall тут не нужен — переделаем
  local fileExists = false
  pcall(function() fileExists = isfile(path) end)

  if not fileExists then
    guiLib.Notify("Config", "Слот " .. slot .. " пуст", 3, "Mono")
    return
  end

  local ok, err = pcall(function()
    local json     = readfile(path)
    local data     = HttpService:JSONDecode(json)
    applyAllStates(data)
  end)

  if ok then
    guiLib.Notify("Config", "Слот " .. slot .. " загружен ✓", 3, "Cyan")
  else
    guiLib.Notify("Config", "Ошибка загрузки: " .. tostring(err), 4, "Crimson")
  end
end

-- ─── Удаление слота ───────────────────────────────────────────
local function clearSlot(slot)
  pcall(function()
    local path = slotPath(slot)
    if isfile(path) then delfile(path) end
  end)
  guiLib.Notify("Config", "Слот " .. slot .. " очищен", 2, "Mono")
end

-- ─── Авто-сохранение ──────────────────────────────────────────
-- Текущий активный слот для авто-сохранения (0 = авто откл)
local autoSaveSlot   = 0
local autoSaveThread = nil

local function setAutoSave(slot)
  autoSaveSlot = slot
  -- Останавливаем старый поток
  if autoSaveThread then
    autoSaveThread = nil
  end
  if slot == 0 then return end
  -- Новый поток: сохраняем каждые 30 секунд
  autoSaveThread = task.spawn(function()
    while autoSaveSlot == slot do
      task.wait(30)
      if autoSaveSlot == slot then
        pcall(function()
          local data = collectAllStates()
          data.__meta = { slot = slot, savedAt = os.time(), version = "5.0", auto = true }
          writefile(slotPath(slot), HttpService:JSONEncode(data))
        end)
      end
    end
  end)
end

-- ════════════════════════════════════════════════════════════════
-- INIT
-- ════════════════════════════════════════════════════════════════
local function init()
  guiLib.Notify("Settings", "module loaded", 2, "Mono")
  -- GUI привязки раскомментировать когда GUI движок будет готов:
  --
  -- local tab = guiLib.GetTab and guiLib.GetTab("Settings")
  -- if tab then
  --   tab:AddToggle("Staff Detect", false, onStaffDetectToggle)
  --   tab:AddInfo("── Config ──")
  --   for slot = 1, 3 do
  --     tab:AddButton("💾 Сохранить слот " .. slot, function() saveSlot(slot) end)
  --     tab:AddButton("📂 Загрузить слот " .. slot, function() loadSlot(slot) end)
  --     tab:AddButton("🗑 Очистить слот "  .. slot, function() clearSlot(slot) end)
  --   end
  --   tab:AddDropdown("Авто-сохранение", {"Выкл","Слот 1","Слот 2","Слот 3"}, "Выкл",
  --     function(v)
  --       local map = {["Выкл"]=0,["Слот 1"]=1,["Слот 2"]=2,["Слот 3"]=3}
  --       setAutoSave(map[v] or 0)
  --     end)
  -- end
end

-- ════════════════════════════════════════════════════════════════
-- REVERSE
-- ════════════════════════════════════════════════════════════════
local function destroy()
  stopSubscription()
  stopScanLoop()
  autoSaveSlot = 0  -- останавливает авто-сохранение
end

-- ════════════════════════════════════════════════════════════════
-- PUBLIC API
-- ════════════════════════════════════════════════════════════════
return {
  init    = init,
  destroy = destroy,
  State   = State,

  -- Staff Detect
  onToggle = onStaffDetectToggle,
  getState = function() return State.staffDetect end,
  setState = onStaffDetectToggle,

  -- Config API (доступен через guiLib.Loader.Get("Settings"))
  Config = {
    save      = saveSlot,   -- saveSlot(1..3)
    load      = loadSlot,   -- loadSlot(1..3)
    clear     = clearSlot,  -- clearSlot(1..3)
    setAuto   = setAutoSave, -- setAutoSave(0..3), 0=выкл
  },

  -- Для других модулей: добавь getConfig/setConfig в свой модуль
  -- getConfig = function() return { key = val, ... } end
  -- setConfig = function(t) ... end
}
end
