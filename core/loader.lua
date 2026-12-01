--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — core/loader.lua                                  ║
║  Система загрузки модулей с GitHub                               ║
║  Получает: guiLib (API из gui.lua), baseUrl (string)            ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib, baseUrl)

-- ═══════════════════════════════════════════════════════════════
-- СПИСОК МОДУЛЕЙ
-- Порядок = порядок загрузки и порядок вкладок в GUI
-- enabled = false → модуль пропускается (удобно для отладки)
-- ═══════════════════════════════════════════════════════════════
local MODULES = {
    { name = "Aim",      file = "aim",      enabled = true  },
    { name = "ESP",      file = "esp",      enabled = true  },
    { name = "Misc",     file = "misc",     enabled = true  },
    { name = "Settings", file = "settings", enabled = true  },
}

local BASE_URL = baseUrl .. "/modules/"

-- ═══════════════════════════════════════════════════════════════
-- СОСТОЯНИЕ ЗАГРУЗКИ
-- ═══════════════════════════════════════════════════════════════
local loaded   = {}   -- { [name] = moduleTable }
local failed   = {}   -- { [name] = errorString }
local total    = 0
local done     = 0

for _, m in ipairs(MODULES) do
    if m.enabled then total = total + 1 end
end

-- ═══════════════════════════════════════════════════════════════
-- ОБНОВЛЕНИЕ СТАТУСА В SPLASH (если gui поддерживает)
-- guiLib.SetSplashStatus(text, ratio) — опционально
-- ═══════════════════════════════════════════════════════════════
local function progress(text, ratio)
    -- GUI v5 добавит SetSplashStatus; пока тихо
    if guiLib.SetSplashStatus then
        pcall(guiLib.SetSplashStatus, text, ratio)
    end
end

-- ═══════════════════════════════════════════════════════════════
-- ЗАГРУЗКА ОДНОГО МОДУЛЯ
-- ═══════════════════════════════════════════════════════════════
local function loadModule(m)
    local url  = BASE_URL .. m.file .. ".lua"
    local ok, result = xpcall(function()
        local code = game:HttpGet(url)
        if not code or code == "" then
            error("пустой ответ от " .. url)
        end
        local fn, compErr = loadstring(code)
        if not fn then
            error("ошибка компиляции: " .. tostring(compErr))
        end
        -- Модуль получает guiLib — может вызвать guiLib.Notify и т.д.
        local mod = fn(guiLib)
        if type(mod) ~= "table" then
            error("модуль должен вернуть таблицу, получено: " .. type(mod))
        end
        return mod
    end, function(e)
        return debug.traceback(tostring(e), 2)
    end)

    done = done + 1
    progress("Загрузка: " .. m.name, done / total)

    if ok then
        loaded[m.name] = result
        -- Если модуль экспортирует init — вызываем
        if type(result.init) == "function" then
            xpcall(result.init, function(e) warn("[haXLite] " .. m.name .. ".init: " .. e) end)
        end
    else
        failed[m.name] = result
        warn("[haXLite] Не удалось загрузить " .. m.name .. ":\n" .. tostring(result))
        guiLib.Notify(
            "Ошибка модуля",
            m.name .. " — не загружен",
            3,
            Color3.fromRGB(255, 70, 90)
        )
    end
end

-- ═══════════════════════════════════════════════════════════════
-- ГЛАВНЫЙ ЦИКЛ ЗАГРУЗКИ
-- Загружаем последовательно (HttpGet на Delta синхронный)
-- ═══════════════════════════════════════════════════════════════
task.spawn(function()
    for _, m in ipairs(MODULES) do
        if m.enabled then
            loadModule(m)
            task.wait()   -- один фрейм между модулями, чтобы GUI не замерзал
        end
    end

    -- Итог
    local nFail = 0
    for _ in pairs(failed) do nFail = nFail + 1 end

    if nFail == 0 then
        guiLib.Notify("haXLite v5", "Все модули загружены ✓", 3)
    else
        guiLib.Notify(
            "haXLite v5",
            "Загружено с ошибками: " .. nFail .. " модул(ей) пропущено",
            4,
            Color3.fromRGB(255, 170, 40)
        )
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- PUBLIC API LOADER'А (доступен через guiLib.Loader после init)
-- ═══════════════════════════════════════════════════════════════
guiLib.Loader = {
    -- Получить загруженный модуль по имени
    Get = function(name)
        return loaded[name]
    end,
    -- Список загруженных
    Loaded = function()
        local t = {}
        for k in pairs(loaded) do table.insert(t, k) end
        return t
    end,
    -- Список упавших
    Failed = function()
        local t = {}
        for k in pairs(failed) do table.insert(t, k) end
        return t
    end,
    -- Перезагрузить конкретный модуль вручную
    Reload = function(name)
        for _, m in ipairs(MODULES) do
            if m.name == name then
                loaded[name]  = nil
                failed[name]  = nil
                done = done - 1   -- корректируем счётчик
                loadModule(m)
                return true
            end
        end
        return false
    end,
}

end -- return function
