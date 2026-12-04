--[[
  haXLite v5.0 — esp.lua [FIXED]
  Platform: Project Delta · Android · Roblox
]]

return function(__lib)

local _hax   = __lib._hax
local Notify = __lib.Notify
local C      = __lib._C

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Camera     = workspace.CurrentCamera
local LP         = Players.LocalPlayer

_hax.esp_players     = false
_hax.esp_npc         = false
_hax.esp_loot        = false
_hax.esp_box         = true
_hax.esp_name        = true
_hax.esp_distance    = true
_hax.esp_healthbar   = true
_hax.esp_tracer      = false
_hax.esp_skeleton    = false
_hax.esp_max_dist    = 500
_hax.esp_fill        = 0
_hax.esp_rgb         = false
_hax.esp_color       = C(0,229,255)
_hax.esp_loot_filter = { Weapons=true, Ammo=false, Meds=true, Armor=false, Valuables=false }

local LOOT_KEYWORDS = {
    Weapons   = { "gun","rifle","pistol","shotgun","smg","lmg","sniper","bow","crossbow","weapon" },
    Ammo      = { "ammo","bullet","round","magazine","mag" },
    Meds      = { "medkit","bandage","health","heal","syringe","aid","pill","drug" },
    Armor     = { "armor","vest","helmet","plate","shield" },
    Valuables = { "gold","gem","jewel","diamond","ruby","loot","chest","crate","box","case","barrel","supply" },
}

local function lootCategory(name)
    local low = string.lower(name)
    for cat, words in pairs(LOOT_KEYWORDS) do
        for _, w in ipairs(words) do
            if string.find(low, w, 1, true) then return cat end
        end
    end
    return nil
end

-- ── GUI ───────────────────────────────────────────────────────
local Tab   = __lib.Tab("ESP", "E")
local Left  = Tab:Section("Цели", "Left")
local Right = Tab:Section("Стиль", "Right")

Left:Toggle({ Name="ESP Игроки", Icon="PL", Desc="Игроки сквозь стены", Default=false,
    Callback=function(v) _hax.esp_players = v end })

Left:Toggle({ Name="ESP NPC / Боты", Icon="NP", Desc="Мобы, зомби, NPC", Default=false,
    Callback=function(v) _hax.esp_npc = v end })

Left:Toggle({ Name="ESP Лут", Icon="LT", Desc="Ящики, дроп, предметы", Default=false,
    Callback=function(v) _hax.esp_loot = v end })

Left:MultiSelect({
    Name="Фильтр лута", Icon="LF",
    Options={"Weapons","Ammo","Meds","Armor","Valuables"},
    Default={"Weapons","Meds"},
    Callback=function(sel)
        for k in pairs(_hax.esp_loot_filter) do _hax.esp_loot_filter[k] = false end
        for k in pairs(sel) do _hax.esp_loot_filter[k] = true end
    end,
})

Left:Slider({ Name="Макс. дистанция", Min=50, Max=2000, Step=25, Default=500, Suffix="м",
    Callback=function(v) _hax.esp_max_dist = v end })

Right:Toggle({ Name="Box", Icon="BX", Default=true, Callback=function(v) _hax.esp_box = v end })
Right:Toggle({ Name="Имя", Icon="NM", Default=true, Callback=function(v) _hax.esp_name = v end })
Right:Toggle({ Name="Дистанция", Icon="DS", Default=true, Callback=function(v) _hax.esp_distance = v end })
Right:Toggle({ Name="Health Bar", Icon="HP", Desc="Полоска здоровья", Default=true,
    Callback=function(v) _hax.esp_healthbar = v end })
Right:Toggle({ Name="Tracer", Icon="TR", Desc="Линия к цели", Default=false,
    Callback=function(v) _hax.esp_tracer = v end })
Right:Toggle({ Name="Skeleton", Icon="SK", Desc="Скелет по костям", Default=false,
    Callback=function(v) _hax.esp_skeleton = v end })
Right:Slider({ Name="Заливка бокса", Min=0, Max=80, Step=5, Default=0, Suffix="%",
    Callback=function(v) _hax.esp_fill = v end })
Right:Toggle({ Name="RGB", Icon="RGB", Desc="Радужный цвет", Default=false,
    Callback=function(v) _hax.esp_rgb = v end })
Right:ColorPicker({ Name="Цвет ESP", Default=C(0,229,255),
    Callback=function(col) _hax.esp_color = col end })

-- ── DRAWING POOL ──────────────────────────────────────────────
local pool = {}

local SKELETON_PAIRS = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}

local function newLine()
    local l = Drawing.new("Line")
    l.Visible = false; l.Thickness = 1; l.Transparency = 1
    l.Color = Color3.new(1,1,1); return l
end
local function newText(sz)
    local t = Drawing.new("Text")
    t.Visible = false; t.Size = sz or 13; t.Outline = true
    t.Transparency = 1; t.Color = Color3.new(1,1,1); return t
end
local function newSquare()
    local s = Drawing.new("Square")
    s.Visible = false; s.Filled = false; s.Transparency = 1; return s
end

local function makeDrawObj()
    local obj = {
        box=newSquare(), boxFill=newSquare(),
        name=newText(13), dist=newText(11),
        hpBg=newSquare(), hpBar=newSquare(),
        tracer=newLine(), skeleton={},
    }
    for i = 1, #SKELETON_PAIRS do obj.skeleton[i] = newLine() end
    return obj
end

local function hideObj(obj)
    obj.box.Visible=false; obj.boxFill.Visible=false
    obj.name.Visible=false; obj.dist.Visible=false
    obj.hpBg.Visible=false; obj.hpBar.Visible=false
    obj.tracer.Visible=false
    for _, l in ipairs(obj.skeleton) do l.Visible=false end
end

local function removeObj(obj)
    obj.box:Remove(); obj.boxFill:Remove()
    obj.name:Remove(); obj.dist:Remove()
    obj.hpBg:Remove(); obj.hpBar:Remove()
    obj.tracer:Remove()
    for _, l in ipairs(obj.skeleton) do l:Remove() end
end

local function getOrCreate(key)
    if not pool[key] then pool[key] = makeDrawObj() end
    return pool[key]
end

-- ── RGB ───────────────────────────────────────────────────────
local rgbHue = 0

-- ── УТИЛИТЫ ───────────────────────────────────────────────────
local function w2s(pos)
    local sp, on = Camera:WorldToViewportPoint(pos)
    return Vector2.new(sp.X, sp.Y), on
end

local function getCharBounds(char)
    local root = char:FindFirstChild("HumanoidRootPart")
    local head  = char:FindFirstChild("Head")
    if not root or not head then return nil end
    local topPos, topOn = w2s(head.Position + Vector3.new(0, 0.7, 0))
    local botPos, botOn = w2s(root.Position  - Vector3.new(0, 3,   0))
    if not topOn and not botOn then return nil end
    local h  = math.abs(botPos.Y - topPos.Y)
    local w  = h * 0.6
    local cx = (topPos.X + botPos.X) / 2
    return { x=cx-w/2, y=topPos.Y, w=w, h=h, cx=cx, topY=topPos.Y, botY=botPos.Y }
end

local function myDist(root)
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    return myRoot and (root.Position - myRoot.Position).Magnitude or 0
end

-- ── РЕНДЕР ИГРОКА ─────────────────────────────────────────────
local function renderPlayer(key, plr, col)
    local char = plr.Character
    if not char then return false end
    local hum  = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not root then return false end

    local d = myDist(root)
    if d > _hax.esp_max_dist then return false end

    local bounds = getCharBounds(char)
    if not bounds then return false end

    local obj = getOrCreate(key)
    local vp  = Camera.ViewportSize

    -- box
    if _hax.esp_box then
        obj.box.Position=Vector2.new(bounds.x,bounds.y); obj.box.Size=Vector2.new(bounds.w,bounds.h)
        obj.box.Color=col; obj.box.Thickness=1.5; obj.box.Filled=false
        obj.box.Transparency=1; obj.box.Visible=true
        local fa = _hax.esp_fill/100
        if fa > 0 then
            obj.boxFill.Position=Vector2.new(bounds.x,bounds.y); obj.boxFill.Size=Vector2.new(bounds.w,bounds.h)
            obj.boxFill.Color=col; obj.boxFill.Filled=true
            obj.boxFill.Transparency=1-fa; obj.boxFill.Visible=true
        else obj.boxFill.Visible=false end
    else obj.box.Visible=false; obj.boxFill.Visible=false end

    -- name
    if _hax.esp_name then
        obj.name.Text=plr.DisplayName; obj.name.Position=Vector2.new(bounds.cx,bounds.y-16)
        obj.name.Color=col; obj.name.Visible=true
    else obj.name.Visible=false end

    -- dist
    if _hax.esp_distance then
        obj.dist.Text=string.format("[%.0fm]",d); obj.dist.Position=Vector2.new(bounds.cx,bounds.botY+2)
        obj.dist.Color=col; obj.dist.Visible=true
    else obj.dist.Visible=false end

    -- hp
    if _hax.esp_healthbar then
        local r = math.clamp(hum.Health/math.max(hum.MaxHealth,1),0,1)
        local hcol = Color3.fromHSV(r*0.33,1,1)
        local bx = bounds.x-5
        obj.hpBg.Position=Vector2.new(bx-1,bounds.y-1); obj.hpBg.Size=Vector2.new(4,bounds.h+2)
        obj.hpBg.Color=Color3.new(0,0,0); obj.hpBg.Filled=true; obj.hpBg.Transparency=0.5; obj.hpBg.Visible=true
        obj.hpBar.Position=Vector2.new(bx,bounds.y+bounds.h*(1-r)); obj.hpBar.Size=Vector2.new(2,bounds.h*r)
        obj.hpBar.Color=hcol; obj.hpBar.Filled=true; obj.hpBar.Transparency=1; obj.hpBar.Visible=true
    else obj.hpBg.Visible=false; obj.hpBar.Visible=false end

    -- tracer
    if _hax.esp_tracer then
        obj.tracer.From=Vector2.new(vp.X/2,vp.Y); obj.tracer.To=Vector2.new(bounds.cx,bounds.botY)
        obj.tracer.Color=col; obj.tracer.Thickness=1; obj.tracer.Transparency=1; obj.tracer.Visible=true
    else obj.tracer.Visible=false end

    -- skeleton
    if _hax.esp_skeleton then
        for i, pair in ipairs(SKELETON_PAIRS) do
            local p1=char:FindFirstChild(pair[1]); local p2=char:FindFirstChild(pair[2])
            local ln=obj.skeleton[i]
            if p1 and p2 then
                local s1,o1=w2s(p1.Position); local s2,o2=w2s(p2.Position)
                if o1 or o2 then
                    ln.From=s1; ln.To=s2; ln.Color=col; ln.Thickness=1
                    ln.Transparency=1; ln.Visible=true
                else ln.Visible=false end
            else ln.Visible=false end
        end
    else for _,l in ipairs(obj.skeleton) do l.Visible=false end end

    return true
end

-- ── NPC ───────────────────────────────────────────────────────
local playerChars = {}
local function trackChar(p)
    p.CharacterAdded:Connect(function(c) playerChars[c]=true end)
    p.CharacterRemoving:Connect(function(c) playerChars[c]=nil end)
    if p.Character then playerChars[p.Character]=true end
end
Players.PlayerAdded:Connect(trackChar)
for _, p in ipairs(Players:GetPlayers()) do trackChar(p) end

local function getNPCs()
    local list = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Humanoid") and not playerChars[obj.Parent] and obj.Health > 0 then
            local root = obj.Parent:FindFirstChild("HumanoidRootPart")
            if root then table.insert(list, {model=obj.Parent, hum=obj, root=root}) end
        end
    end
    return list
end

local function renderNPC(key, npc, col)
    local d = myDist(npc.root)
    if d > _hax.esp_max_dist then return false end
    local bounds = getCharBounds(npc.model)
    if not bounds then return false end
    local obj = getOrCreate(key)
    if _hax.esp_box then
        obj.box.Position=Vector2.new(bounds.x,bounds.y); obj.box.Size=Vector2.new(bounds.w,bounds.h)
        obj.box.Color=col; obj.box.Thickness=1.5; obj.box.Filled=false
        obj.box.Transparency=1; obj.box.Visible=true
    else obj.box.Visible=false end
    if _hax.esp_name then
        obj.name.Text="[NPC] "..npc.model.Name:sub(1,16)
        obj.name.Position=Vector2.new(bounds.cx,bounds.y-16)
        obj.name.Color=col; obj.name.Visible=true
    else obj.name.Visible=false end
    if _hax.esp_distance then
        obj.dist.Text=string.format("[%.0fm]",d)
        obj.dist.Position=Vector2.new(bounds.cx,bounds.botY+2)
        obj.dist.Color=col; obj.dist.Visible=true
    else obj.dist.Visible=false end
    if _hax.esp_healthbar then
        local r=math.clamp(npc.hum.Health/math.max(npc.hum.MaxHealth,1),0,1)
        local hcol=Color3.fromHSV(r*0.33,1,1); local bx=bounds.x-5
        obj.hpBg.Position=Vector2.new(bx-1,bounds.y-1); obj.hpBg.Size=Vector2.new(4,bounds.h+2)
        obj.hpBg.Color=Color3.new(0,0,0); obj.hpBg.Filled=true; obj.hpBg.Transparency=0.5; obj.hpBg.Visible=true
        obj.hpBar.Position=Vector2.new(bx,bounds.y+bounds.h*(1-r)); obj.hpBar.Size=Vector2.new(2,bounds.h*r)
        obj.hpBar.Color=hcol; obj.hpBar.Filled=true; obj.hpBar.Transparency=1; obj.hpBar.Visible=true
    else obj.hpBg.Visible=false; obj.hpBar.Visible=false end
    obj.tracer.Visible=false; obj.boxFill.Visible=false
    for _,l in ipairs(obj.skeleton) do l.Visible=false end
    return true
end

-- ── LOOT ──────────────────────────────────────────────────────
local function renderLoot(key, model, col)
    local root = model.PrimaryPart or model:FindFirstChildOfClass("BasePart")
    if not root then return false end
    local d = myDist(root)
    if d > math.min(_hax.esp_max_dist, 300) then return false end
    local sp, onScreen = w2s(root.Position)
    if not onScreen then return false end
    local obj = getOrCreate(key)
    if _hax.esp_box then
        local sz=8
        obj.box.Position=Vector2.new(sp.X-sz/2,sp.Y-sz/2); obj.box.Size=Vector2.new(sz,sz)
        obj.box.Color=col; obj.box.Thickness=1.5; obj.box.Filled=false
        obj.box.Transparency=1; obj.box.Visible=true
    else obj.box.Visible=false end
    if _hax.esp_name then
        obj.name.Text=model.Name:sub(1,20); obj.name.Position=Vector2.new(sp.X,sp.Y-14)
        obj.name.Color=col; obj.name.Size=11; obj.name.Visible=true
    else obj.name.Visible=false end
    if _hax.esp_distance then
        obj.dist.Text=string.format("%.0fm",d); obj.dist.Position=Vector2.new(sp.X,sp.Y+10)
        obj.dist.Color=col; obj.dist.Size=10; obj.dist.Visible=true
    else obj.dist.Visible=false end
    obj.boxFill.Visible=false; obj.hpBg.Visible=false; obj.hpBar.Visible=false
    obj.tracer.Visible=false
    for _,l in ipairs(obj.skeleton) do l.Visible=false end
    return true
end

Players.PlayerRemoving:Connect(function(plr)
    local key = "plr_"..plr.UserId
    if pool[key] then removeObj(pool[key]); pool[key]=nil end
end)

-- ── ГЛАВНЫЙ ТИК ───────────────────────────────────────────────
local conn
conn = RunService.RenderStepped:Connect(function(dt)
    if not _hax then conn:Disconnect(); return end

    rgbHue = (rgbHue + dt * 0.35) % 1
    local rgbCol  = Color3.fromHSV(rgbHue, 1, 1)
    local col     = _hax.esp_rgb and rgbCol or _hax.esp_color
    local npcCol  = _hax.esp_rgb and rgbCol or C(255,170,40)
    local lootCol = _hax.esp_rgb and rgbCol or C(60,255,190)

    -- отмечаем использованные ключи
    local usedKeys = {}

    if _hax.esp_players then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP then
                local key = "plr_"..plr.UserId
                local ok, res = pcall(renderPlayer, key, plr, col)
                if ok and res then usedKeys[key] = true end
            end
        end
    end

    if _hax.esp_npc then
        for _, npc in ipairs(getNPCs()) do
            local key = "npc_"..tostring(npc.root)
            local ok, res = pcall(renderNPC, key, npc, npcCol)
            if ok and res then usedKeys[key] = true end
        end
    end

    if _hax.esp_loot then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("Model") and not playerChars[obj] then
                local cat = lootCategory(obj.Name)
                if cat and _hax.esp_loot_filter[cat] then
                    local key = "loot_"..tostring(obj)
                    local ok, res = pcall(renderLoot, key, obj, lootCol)
                    if ok and res then usedKeys[key] = true end
                end
            end
        end
    end

    -- скрываем неиспользованные
    for key, obj in pairs(pool) do
        if not usedKeys[key] then hideObj(obj) end
    end
end)

-- ── CLEANUP ───────────────────────────────────────────────────
task.defer(function()
    local ok, host = pcall(function() return gethui and gethui() end)
    local h = (ok and host) or game:GetService("CoreGui")
    local function onRemoved(child)
        if child.Name == "haXLite_v5" then
            conn:Disconnect()
            for _, obj in pairs(pool) do removeObj(obj) end
            -- очищаем pool вручную
            for k in pairs(pool) do pool[k] = nil end
            _hax.esp_players=false; _hax.esp_npc=false; _hax.esp_loot=false
        end
    end
    h.ChildRemoved:Connect(onRemoved)
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then pg.ChildRemoved:Connect(onRemoved) end
end)

Notify("ESP", "Модуль загружен", 2)
end
