--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — modules/settings.lua                             ║
║  Настройки GUI + Staff Detect (заглушка, детект в пункте 2)     ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib)

local function init()
    -- Темы, масштаб, opacity — уже в gui.lua, здесь добавляем:
    -- local tab = guiLib.GetTab("Settings")  -- или Config
    -- local sec = tab:Section("Safety", "Right")
    -- sec:Toggle({ Name="Staff Detect", Icon="SD", Desc="Оповещение при staff в игре",
    --     Callback=function(v)
    --         -- StaffDetect.SetEnabled(v)  ← подключится в пункте 2
    --     end
    -- })
    -- sec:Toggle({ Name="Auto-disable on staff", Icon="AD",
    --     Callback=function(v)
    --         -- StaffDetect.SetAutoDisable(v)
    --     end
    -- })

    guiLib.Notify("Settings", "Модуль загружен (заглушка)", 2)
end

return {
    init = init,
}

end
