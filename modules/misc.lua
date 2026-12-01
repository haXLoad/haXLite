--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — modules/misc.lua                                 ║
║  ЗАГЛУШКА                                                        ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib)

local State = {
    infiniteJump = false,
    noclip       = false,
    speed        = 16,
    antiAFK      = true,
    fullbright   = false,
}

local function init()
    -- local tab = guiLib.GetTab("Misc")
    -- local sec = tab:Section("Movement", "Left")
    -- sec:Toggle({ Name="Infinite Jump", Icon="IJ", Callback=function(v) State.infiniteJump=v end })
    -- sec:Toggle({ Name="Noclip",        Icon="NC", Callback=function(v) State.noclip=v end })
    -- sec:Slider({ Name="Walk Speed",    Min=8, Max=100, Default=16, Callback=function(v) State.speed=v end })
    -- local sec2 = tab:Section("Visual", "Right")
    -- sec2:Toggle({ Name="Fullbright", Icon="FB", Callback=function(v) State.fullbright=v end })
    -- sec2:Toggle({ Name="Anti-AFK",   Icon="AK", Default=true, Callback=function(v) State.antiAFK=v end })

    guiLib.Notify("Misc", "Модуль загружен (заглушка)", 2)
end

return {
    init  = init,
    State = State,
}

end
