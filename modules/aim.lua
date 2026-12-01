--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — modules/aim.lua                                  ║
║  Получает: guiLib                                                ║
║  Возвращает: { init, ... }                                       ║
║                                                                  ║
║  ЗАГЛУШКА — функции пустые, подключай логику отдельно           ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib)

-- ═══════════════════════════════════════════════════════════════
-- СОСТОЯНИЕ МОДУЛЯ
-- Все переменные живут здесь, GUI только вызывает Callback
-- ═══════════════════════════════════════════════════════════════
local State = {
    enabled    = false,
    fov        = 80,
    smoothness = 50,
    bone       = "Head",
    teamCheck  = true,
    visCheck   = true,
    silentAim  = false,
    prediction = 0,
}

-- ═══════════════════════════════════════════════════════════════
-- ЗАГЛУШКИ ЛОГИКИ — заполняй здесь
-- ═══════════════════════════════════════════════════════════════
local function onToggle(v)
    State.enabled = v
    -- TODO: подключить/отключить aimbot loop
end

local function onFovChange(v)
    State.fov = v
    -- TODO: обновить радиус FOV-круга
end

local function onSmoothnessChange(v)
    State.smoothness = v
    -- TODO: пересчитать lerp-коэффициент
end

local function onBoneChange(v)
    State.bone = v
    -- TODO: переключить целевую кость
end

local function onSilentAim(v)
    State.silentAim = v
    -- TODO: переключить режим (visual / silent)
end

local function onPrediction(v)
    State.prediction = v
    -- TODO: обновить упреждение
end

-- ═══════════════════════════════════════════════════════════════
-- ПОДКЛЮЧЕНИЕ К GUI
-- guiLib.Tab / guiLib.Section — будут в gui.lua v5
-- Пока используем заглушку через guiLib.Notify для теста
-- ═══════════════════════════════════════════════════════════════
local function init()
    -- Когда gui.lua v5 добавит Tab API:
    --
    -- local tab = guiLib.GetTab("Aim")
    -- local sec = tab:Section("Aimbot", "Left")
    -- sec:Toggle({ Name="Aimbot", Icon="AA", Callback=onToggle })
    -- sec:Slider({ Name="FOV", Min=10, Max=360, Default=80, Callback=onFovChange })
    -- sec:Slider({ Name="Smoothness", Min=1, Max=100, Default=50, Suffix="%", Callback=onSmoothnessChange })
    -- sec:Dropdown({ Name="Bone", Options={"Head","Neck","Torso"}, Default="Head", Callback=onBoneChange })
    -- local sec2 = tab:Section("Advanced", "Right")
    -- sec2:Toggle({ Name="Silent Aim", Icon="SA", Callback=onSilentAim })
    -- sec2:Slider({ Name="Prediction", Min=0, Max=100, Default=0, Suffix="ms", Callback=onPrediction })
    -- sec2:Toggle({ Name="Team Check", Icon="TC", Default=true, Callback=function(v) State.teamCheck=v end })
    -- sec2:Toggle({ Name="Vis Check",  Icon="VC", Default=true, Callback=function(v) State.visCheck=v end })

    guiLib.Notify("Aim", "Модуль загружен (заглушка)", 2)
end

-- ═══════════════════════════════════════════════════════════════
-- ЭКСПОРТ
-- ═══════════════════════════════════════════════════════════════
return {
    init  = init,
    State = State,          -- другие модули могут читать State.enabled и т.д.
    -- Публичные методы если нужно дёргать из других модулей:
    SetEnabled = onToggle,
}

end -- return function(guiLib)
