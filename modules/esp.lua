--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — modules/esp.lua                                  ║
║  ЗАГЛУШКА                                                        ║
╚══════════════════════════════════════════════════════════════════╝
]]

return function(guiLib)

local State = {
    enabled     = false,
    boxes       = true,
    names       = true,
    health      = true,
    distance    = true,
    skeleton    = false,
    teamColor   = Color3.fromRGB(0, 229, 255),
    enemyColor  = Color3.fromRGB(255, 64, 92),
    maxDist     = 500,
}

local function onToggle(v) State.enabled = v end

local function init()
    -- local tab  = guiLib.GetTab("ESP")
    -- local sec  = tab:Section("Players", "Left")
    -- sec:Toggle({ Name="ESP",      Icon="EP", Callback=onToggle })
    -- sec:Toggle({ Name="Boxes",    Icon="BX", Default=true, Callback=function(v) State.boxes=v end })
    -- sec:Toggle({ Name="Names",    Icon="NM", Default=true, Callback=function(v) State.names=v end })
    -- sec:Toggle({ Name="Health",   Icon="HP", Default=true, Callback=function(v) State.health=v end })
    -- sec:Toggle({ Name="Skeleton", Icon="SK", Callback=function(v) State.skeleton=v end })
    -- sec:Toggle({ Name="Distance", Icon="DS", Default=true, Callback=function(v) State.distance=v end })
    -- local sec2 = tab:Section("Style", "Right")
    -- sec2:Slider({ Name="Max Distance", Min=50, Max=2000, Default=500, Suffix="st", Callback=function(v) State.maxDist=v end })
    -- sec2:Colors({ Name="Team Color",  Colors={...}, Callback=function(c) State.teamColor=c end })
    -- sec2:Colors({ Name="Enemy Color", Colors={...}, Callback=function(c) State.enemyColor=c end })

    guiLib.Notify("ESP", "Модуль загружен (заглушка)", 2)
end

return {
    init  = init,
    State = State,
    SetEnabled = onToggle,
}

end
