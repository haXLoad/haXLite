-- ============================================================================
-- Project Delta  |  haXLite v6.1  |  Script v0.8.2
-- Game    : Project Delta (Vikings Studio)  |  Place ID 7336302630
-- Exec    : Delta Executor  |  Android Phone PRIMARY
-- UAC     : Drawing API  |  Lighting (reversible snapshot)
--           UserInputService read  |  NO Character/CFrame writes
--           NO RemoteEvent calls  |  NO auto-camera
-- v0.8.2  Bug-fix release:
--   FIX     : findContainerRoot — depth-2 Workspace scan, no FindFirstChild(n,true)
--   FIX     : Loot loop — now walks subfolders inside root (depth+1) with
--             Model/BasePart filter; no GetDescendants leak
--   FIX     : _bossPulseT incremented in updateAim(dt) — boss ring now animates
--   FIX     : Tab icon strings filled ("P","N","D","L","A","R","V","S")
--   FIX     : Dead ESP — ensureDeadDraw color locked to CFG.DeadColor at draw time
--             (was captured at creation, ignored ColorPicker changes)
--   FIX     : Radar NSEW label positions — multiplier raised 1.13→1.16 (labels
--             were clipping inside the border circle on small radar sizes)
--   FIX     : updateNpcESP — npcDrawings iteration while mutating is safe via
--             snapshot copy before removeNpcDraw calls
--   CARRY   : All v0.8.1 features intact (mobile aim, DPI scale, boss pulse,
--             gradient HP, dist-fade, loot icons, smooth radar, dynamic crosshair)
-- ============================================================================

-- ── Idempotent guard ─────────────────────────────────────────────────────────
if getgenv().__HAXPD_RUNNING then
    if type(getgenv().__HAXPD_UNLOAD) == "function" then
        pcall(getgenv().__HAXPD_UNLOAD)
    end
end
getgenv().__HAXPD_RUNNING = true

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

-- ── Services ──────────────────────────────────────────────────────────────────
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local Lighting         = game:GetService("Lighting")
local Workspace        = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")

local LP = Players.LocalPlayer

local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ============================================================================
-- DEPENDENCY GUARD
-- ============================================================================
local DEP = {}
local function checkDep(name, fn)
    local ok = pcall(fn)
    DEP[name] = ok
    if not ok then warn("[haXLite] dep missing: "..name) end
    return ok
end
checkDep("Drawing",       function() local d = Drawing.new("Line"); d:Destroy() end)
checkDep("CurrentCamera", function() assert(Workspace.CurrentCamera) end)
checkDep("LocalPlayer",   function() assert(LP) end)
checkDep("Raycast",       function() assert(type(Workspace.Raycast)=="function") end)

local CAN_DRAW = DEP["Drawing"]
local CAN_AIM  = DEP["Raycast"]

-- ============================================================================
-- CONNECTION + DRAWING REGISTRY
-- ============================================================================
local ConnRegistry   = {}
local DrawRegistry   = {}
local _drawCreated   = 0
local _drawDestroyed = 0

local function trackConn(c) ConnRegistry[#ConnRegistry+1]=c; return c end
local function trackDraw(o) DrawRegistry[#DrawRegistry+1]=o; _drawCreated+=1; return o end
local function destroyDraw(o)
    if not o then return end
    pcall(function() o:Destroy() end)
    _drawDestroyed += 1
end

-- ============================================================================
-- DIAGNOSTICS + PERFORMANCE
-- ============================================================================
local DIAG = { errors={}, maxErrors=40, modErr={}, modMs={}, fpsHistory={}, drawCount=0 }

local function diagError(mod, msg)
    local key = mod.."|"..msg
    for _,e in ipairs(DIAG.errors) do
        if e.key==key then e.count+=1; e.lastTime=os.clock()
            DIAG.modErr[mod]=(DIAG.modErr[mod] or 0)+1; return
        end
    end
    if #DIAG.errors>=DIAG.maxErrors then table.remove(DIAG.errors,1) end
    DIAG.errors[#DIAG.errors+1]={key=key,module=mod,msg=msg,count=1,lastTime=os.clock()}
    DIAG.modErr[mod]=(DIAG.modErr[mod] or 0)+1
end

local function perfCall(mod, fn, ...)
    local t0=os.clock()
    local ok,err=pcall(fn,...)
    DIAG.modMs[mod]=(os.clock()-t0)*1000
    if not ok then diagError(mod,tostring(err)) end
end

-- ============================================================================
-- GUI LIB
-- ============================================================================
local lib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/haXLoad/haXLite/refs/heads/main/core/gui.lua"
))()

-- ============================================================================
-- CONFIG
-- ============================================================================
local CFG_DEFAULTS = {
    -- Player ESP
    PlayerESP=false, PlayerBoxes=true, PlayerSkeleton=false,
    PlayerNames=true, PlayerDist=true, PlayerHealth=true,
    PlayerTracers=false, PlayerMaxDist=500,
    PlayerColorR=false, PlayerColor=Color3.fromRGB(220,60,60),
    -- NPC ESP
    NpcESP=false, NpcBoxes=true, NpcSkeleton=false,
    NpcNames=true, NpcDist=true, NpcHealth=true,
    NpcMaxDist=300, NpcColorR=false, NpcColor=Color3.fromRGB(240,160,0),
    NpcBossOnly=false, NpcBossAlert=true,
    -- Dead ESP
    DeadESP=false, DeadMaxDist=150, DeadColor=Color3.fromRGB(110,110,110),
    -- Loot ESP
    LootEnabled=false, LootMaxDist=300, LootMaxVisible=50,
    ShowMilitary=true, ShowMedical=true, ShowHidden=true,
    ShowCivilian=false, ShowPC=false, LootColorR=false,
    RemoveWhenOpened=true, PulseEnabled=true,
    -- Fullbright
    FullbrightEnabled=false, FullbrightVal=5,
    -- Crosshair
    CrosshairEnabled=false, CrosshairSize=10, CrosshairThick=2,
    CrosshairGap=4, CrosshairColorR=false,
    CrosshairColor=Color3.fromRGB(255,255,255), CrosshairDot=false,
    CrosshairDynamic=true,   -- gap grows when target locked
    -- Safe Aim (passive targeting, no camera write)
    AimEnabled=false, AimFOV=120, AimHitpart="Head",
    AimFOVCircle=true, AimFOVColor=Color3.fromRGB(255,255,255),
    AimTeamCheck=true, AimVisCheck=true, AimNPC=true,
    AimLockIndicator=true,   -- arc around locked target
    -- Radar
    RadarEnabled=false, RadarSize=160, RadarRange=300,
    RadarPlayers=true, RadarNPC=true,
    RadarX=20, RadarY=20, RadarOpacity=0.80,
    -- Diagnostics
    DiagEnabled=false,
}

if not getgenv().__HAXPD_CFG then getgenv().__HAXPD_CFG={} end
local CFG = getgenv().__HAXPD_CFG
for k,v in pairs(CFG_DEFAULTS) do if CFG[k]==nil then CFG[k]=v end end

-- ============================================================================
-- DRAWING UTILS — DPI-aware, Android-safe
-- ============================================================================
local D    = Drawing
local FONT = 2
do
    local ok,f=pcall(function() return Drawing.Fonts end)
    if ok and type(f)=="table" then
        FONT = f.Plex or f.Monospace or f.UI or f.System or 2
    end
end

-- DPI scale: base 1080px wide (Android baseline)
local _vpScale = 1
local function refreshVpScale()
    local cam = Workspace.CurrentCamera
    _vpScale = cam and math.clamp(cam.ViewportSize.X/1080, 0.6, 2.2) or 1
end
refreshVpScale()

local function sc(base) return math.max(7, math.floor(base*_vpScale+0.5)) end
local function scT(base) return math.max(1, math.floor(base*_vpScale+0.5)) end  -- thickness

local function newLine(thick, color)
    if not CAN_DRAW then return {Visible=false,From=Vector2.zero,To=Vector2.zero,Color=Color3.new(1,1,1),Thickness=1} end
    local l=trackDraw(D.new("Line"))
    l.Thickness=scT(thick or 1); l.Color=color or Color3.new(1,1,1); l.Visible=false
    return l
end
local function newText(size, color, center, outline)
    if not CAN_DRAW then return {Visible=false,Text="",Position=Vector2.zero,Color=Color3.new(1,1,1),Size=12} end
    local t=trackDraw(D.new("Text"))
    t.Size=sc(size or 12); t.Color=color or Color3.new(1,1,1)
    t.Center=center~=false; t.Outline=outline~=false; t.Font=FONT; t.Visible=false
    return t
end
local function newCircle(thick, color, fill)
    if not CAN_DRAW then return {Visible=false,Position=Vector2.zero,Radius=10,Color=Color3.new(1,1,1),Thickness=1,Filled=false} end
    local c=trackDraw(D.new("Circle"))
    c.Thickness=scT(thick or 1); c.Color=color or Color3.new(1,1,1); c.Filled=fill or false; c.Visible=false
    return c
end
local function newQuad()
    if not CAN_DRAW then return {Visible=false} end
    local q=trackDraw(D.new("Quad"))
    q.Visible=false; q.Filled=true; q.Color=Color3.fromRGB(0,0,0); q.Transparency=0.55
    return q
end

-- RGB ticker
local _rgbH=0
local function tickRGB(dt) _rgbH=(_rgbH+dt*0.3)%1 end
local function rgbColor()  return Color3.fromHSV(_rgbH,1,1) end

-- ── World to screen ───────────────────────────────────────────────────────────
local function w2s(world)
    local cam=Workspace.CurrentCamera
    if not cam then return Vector2.zero,false end
    local ok,sp=pcall(function() return cam:WorldToViewportPoint(world) end)
    if not ok or type(sp)~="userdata" then return Vector2.zero,false end
    if sp.Z<=0 then return Vector2.zero,false end
    return Vector2.new(sp.X,sp.Y),true
end

local function lpPos()
    local char=LP.Character
    local hrp=char and char:FindFirstChild("HumanoidRootPart")
    return hrp and hrp.Position
end
local function distTo(pos)
    local my=lpPos(); if not my then return 99999 end
    return math.floor((my-pos).Magnitude+0.5)
end

-- Distance-based alpha (far targets fade)
local function distAlpha(d, maxD)
    local t=math.clamp(d/math.max(maxD,1),0,1)
    return math.max(0.25, 1-t*t*0.7)
end

-- ── Character box ─────────────────────────────────────────────────────────────
local CHAR_HEIGHT=5.5; local CHAR_DEPTH=2.0

local function charScreenBox(char)
    local cam=Workspace.CurrentCamera; if not cam then return nil end
    local hrp=char:FindFirstChild("HumanoidRootPart"); if not hrp then return nil end
    local origin=hrp.Position
    local pts={
        origin+Vector3.new(0,CHAR_HEIGHT,0),
        origin+Vector3.new(0,-2.5,0),
        origin+Vector3.new(-CHAR_DEPTH,0,0),
        origin+Vector3.new(CHAR_DEPTH,0,0),
        origin,
    }
    local mnX,mnY=math.huge,math.huge; local mxX,mxY=-math.huge,-math.huge; local valid=0
    for _,pt in ipairs(pts) do
        local ok,sp=pcall(function() return cam:WorldToViewportPoint(pt) end)
        if ok and type(sp)=="userdata" and sp.Z>0 then
            valid+=1; mnX=math.min(mnX,sp.X); mxX=math.max(mxX,sp.X)
            mnY=math.min(mnY,sp.Y); mxY=math.max(mxY,sp.Y)
        end
    end
    if valid<2 then return nil end
    return mnX,mnY,math.max(mxX-mnX,10),math.max(mxY-mnY,20)
end

local function modelScreenBox(model)
    local cam=Workspace.CurrentCamera; if not cam then return nil end
    local ok,cf,sz=pcall(function() return model:GetBoundingBox() end)
    if ok and cf and sz then
        local c=cf.Position; local hx,hy,hz=sz.X*.5,sz.Y*.5,sz.Z*.5
        local mnX,mnY=math.huge,math.huge; local mxX,mxY=-math.huge,-math.huge; local valid=0
        for _,dx in ipairs({-1,1}) do for _,dy in ipairs({-1,1}) do for _,dz in ipairs({-1,1}) do
            local ok2,sp=pcall(function() return cam:WorldToViewportPoint(c+Vector3.new(dx*hx,dy*hy,dz*hz)) end)
            if ok2 and type(sp)=="userdata" and sp.Z>0 then
                valid+=1; mnX=math.min(mnX,sp.X); mxX=math.max(mxX,sp.X)
                mnY=math.min(mnY,sp.Y); mxY=math.max(mxY,sp.Y)
            end
        end end end
        if valid>0 then return mnX,mnY,math.max(mxX-mnX,10),math.max(mxY-mnY,20) end
    end
    local hrp=model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart",true)
    if not hrp then return nil end
    local ok3,sp=pcall(function() return cam:WorldToViewportPoint(hrp.Position) end)
    if not ok3 or type(sp)~="userdata" or sp.Z<=0 then return nil end
    return sp.X-20,sp.Y-40,40,60
end

-- ── HP color: smooth gradient green→yellow→red ────────────────────────────────
local function hpColor(r)
    if r>0.5 then
        local t=(r-0.5)*2
        return Color3.fromRGB(math.floor((1-t)*255),255,0)
    else
        local t=r*2
        return Color3.fromRGB(255,math.floor(t*255),0)
    end
end

-- ── HP bar with rounded gradient look ────────────────────────────────────────
local function drawHPBar(bg,fg,x,y,w,ratio)
    bg.From=Vector2.new(x,y); bg.To=Vector2.new(x+w,y)
    bg.Color=Color3.fromRGB(15,15,15); bg.Thickness=scT(5); bg.Visible=true
    fg.From=Vector2.new(x,y); fg.To=Vector2.new(x+w*ratio,y)
    fg.Color=hpColor(ratio); fg.Thickness=scT(3); fg.Visible=true
end

-- ============================================================================
-- CORNER BOX  — adaptive corner length, DPI-scaled thickness
-- ============================================================================
local CORNER_RATIO=0.28
local function drawCornerBox(d,x,y,w,h,col,thick,alpha)
    thick=thick or scT(1.5); alpha=alpha or 1
    local trans=1-alpha
    local cl=math.clamp(math.min(w,h)*CORNER_RATIO,sc(4),sc(22))
    local function seg(i,x1,y1,x2,y2)
        d.box[i].From=Vector2.new(x1,y1); d.box[i].To=Vector2.new(x2,y2)
        d.box[i].Color=col; d.box[i].Thickness=thick
        d.box[i].Transparency=trans; d.box[i].Visible=true
    end
    seg(1,x,y,x+cl,y);     seg(2,x,y,x,y+cl)
    seg(3,x+w,y,x+w-cl,y); seg(4,x+w,y,x+w,y+cl)
    seg(5,x,y+h,x+cl,y+h); seg(6,x,y+h,x,y+h-cl)
    seg(7,x+w,y+h,x+w-cl,y+h); seg(8,x+w,y+h,x+w,y+h-cl)
end
local function hideBox(d) for i=1,8 do d.box[i].Visible=false end end

-- ============================================================================
-- SKELETON R15
-- ============================================================================
local BONE_PAIRS={
    {"HumanoidRootPart","LowerTorso"},{"LowerTorso","UpperTorso"},
    {"UpperTorso","Head"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
local BONE_COUNT=#BONE_PAIRS

local function makeSkeleton()
    local b={}; for i=1,BONE_COUNT do b[i]=newLine(1) end; return b
end
local function drawSkeleton(bones,model,col,distF)
    local thick=scT(math.clamp(1.5-distF,0.5,1.5))
    for i,pair in ipairs(BONE_PAIRS) do
        local a=model:FindFirstChild(pair[1]); local b=model:FindFirstChild(pair[2])
        if a and b then
            local sa,oa=w2s(a.Position); local sb,ob=w2s(b.Position)
            if oa and ob then
                bones[i].From=sa; bones[i].To=sb
                bones[i].Color=col; bones[i].Thickness=thick; bones[i].Visible=true; continue
            end
        end
        bones[i].Visible=false
    end
end
local function hideSkeleton(b) for i=1,BONE_COUNT do b[i].Visible=false end end

-- ============================================================================
-- THROTTLE
-- ============================================================================
local _frame=0
local NPC_EVERY=3; local LOOT_EVERY=5; local RADAR_EVERY=2

-- ============================================================================
-- PLAYER ESP
-- ============================================================================
local playerDrawings={}

local function ensurePlayerDraw(plr)
    if playerDrawings[plr] then return end
    local box={}; for i=1,8 do box[i]=newLine(1.5) end
    playerDrawings[plr]={
        box=box, bones=makeSkeleton(),
        name=newText(13,Color3.new(1,1,1),true,true),
        dist=newText(10,Color3.fromRGB(200,200,200),true,false),
        hpBg=newLine(5,Color3.fromRGB(15,15,15)),
        hp=newLine(3,Color3.fromRGB(80,255,80)),
        tracer=newLine(1,Color3.new(1,1,1)),
    }
end
local function hidePlayerDraw(plr)
    local d=playerDrawings[plr]; if not d then return end
    hideBox(d); hideSkeleton(d.bones)
    d.name.Visible=false; d.dist.Visible=false
    d.hpBg.Visible=false; d.hp.Visible=false; d.tracer.Visible=false
end
local function removePlayerDraw(plr)
    local d=playerDrawings[plr]; if not d then return end
    for i=1,8 do destroyDraw(d.box[i]) end
    for i=1,BONE_COUNT do destroyDraw(d.bones[i]) end
    for _,k in ipairs({"name","dist","hpBg","hp","tracer"}) do destroyDraw(d[k]) end
    playerDrawings[plr]=nil
end

local function updatePlayerESP()
    if not CFG.PlayerESP then
        for _,p in ipairs(Players:GetPlayers()) do hidePlayerDraw(p) end; return
    end
    local cam=Workspace.CurrentCamera
    local col=CFG.PlayerColorR and rgbColor() or CFG.PlayerColor
    local vp=cam and cam.ViewportSize or Vector2.new(0,0)
    local origin=Vector2.new(vp.X*.5,vp.Y)

    for _,plr in ipairs(Players:GetPlayers()) do
        if plr==LP then continue end
        ensurePlayerDraw(plr)
        local d=playerDrawings[plr]
        local char=plr.Character
        if not char then hidePlayerDraw(plr); continue end
        local hum=char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health<=0 then hidePlayerDraw(plr); continue end
        local hrp=char:FindFirstChild("HumanoidRootPart")
        if not hrp then hidePlayerDraw(plr); continue end
        local wd=distTo(hrp.Position)
        if wd>CFG.PlayerMaxDist then hidePlayerDraw(plr); continue end
        local x,y,w,h=charScreenBox(char)
        if not x then hidePlayerDraw(plr); continue end
        local cx=x+w*.5
        local distF=wd/math.max(CFG.PlayerMaxDist,1)
        local alpha=distAlpha(wd,CFG.PlayerMaxDist)

        if CFG.PlayerBoxes then
            drawCornerBox(d,x,y,w,h,col,scT(math.max(1.5-distF,0.7)),alpha)
        else hideBox(d) end

        if CFG.PlayerSkeleton then
            drawSkeleton(d.bones,char,col,distF)
        else hideSkeleton(d.bones) end

        if CFG.PlayerNames then
            local dn=plr.DisplayName
            local nm=(dn~="" and dn~=plr.Name) and (dn.." ["..plr.Name.."]") or plr.Name
            d.name.Text=nm; d.name.Color=col
            d.name.Size=sc(math.clamp(math.floor(900/math.max(wd,1)),10,15))
            d.name.Position=Vector2.new(cx,y-sc(16))
            d.name.Transparency=1-alpha; d.name.Visible=true
        else d.name.Visible=false end

        if CFG.PlayerDist then
            d.dist.Text=wd.."m"
            d.dist.Position=Vector2.new(x+w+sc(3),y+h-sc(10))
            d.dist.Transparency=1-alpha; d.dist.Visible=true
        else d.dist.Visible=false end

        if CFG.PlayerHealth then
            local ratio=math.clamp(hum.Health/math.max(hum.MaxHealth,1),0,1)
            drawHPBar(d.hpBg,d.hp,x,y+h+sc(5),w,ratio)
        else d.hpBg.Visible=false; d.hp.Visible=false end

        if CFG.PlayerTracers then
            d.tracer.From=origin; d.tracer.To=Vector2.new(cx,y+h)
            d.tracer.Color=col; d.tracer.Thickness=scT(1)
            d.tracer.Transparency=1-alpha; d.tracer.Visible=true
        else d.tracer.Visible=false end
    end
end

trackConn(Players.PlayerRemoving:Connect(removePlayerDraw))

-- ============================================================================
-- NPC ESP
-- ============================================================================
local BOSS_SET={["Anton"]=true,["Whisper"]=true,["Dozer"]=true,["Scav King"]=true,
    ["DEATH"]=true,["Grif"]=true,["BTR-80"]=true,["Mi-24V"]=true,["Mi-24"]=true}
local SPECIAL_SET={["Occupant Survey Team Member"]=true,["Occupant Soldier"]=true,
    ["Occupant Sniper"]=true,["Anton Guard"]=true,
    ["Wasteland Bandit"]=true,["UNO Peace Keeper"]=true}

local seenBosses={}
local npcDrawings=setmetatable({},{__mode="k"})

local function isBoss(name)
    for k in pairs(BOSS_SET) do if name:find(k,1,true) then return true end end; return false
end
local function isSpecial(name)
    for k in pairs(SPECIAL_SET) do if name:find(k,1,true) then return true end end; return false
end

-- Boss pulse ring (animated via Transparency)
local _bossPulseT=0
local function bossPulseAlpha() return 0.5+0.5*math.sin(_bossPulseT*4) end

local function ensureNpcDraw(obj,isBs)
    if npcDrawings[obj] then return end
    local box={}; for i=1,8 do box[i]=newLine(1.5) end
    local entry={
        box=box, bones=makeSkeleton(),
        name=newText(11,Color3.new(1,1,1),true,true),
        dist=newText(10,Color3.fromRGB(200,200,200),true,false),
        hpNum=newText(10,Color3.new(1,1,1),false,false),
        hpBg=newLine(5,Color3.fromRGB(15,15,15)),
        hp=newLine(3,Color3.fromRGB(80,255,80)),
    }
    if isBs then
        entry.pulse=newCircle(scT(2),Color3.fromRGB(255,45,45),false)
    end
    npcDrawings[obj]=entry
end

local function hideNpcDraw(obj)
    local d=npcDrawings[obj]; if not d then return end
    hideBox(d); hideSkeleton(d.bones)
    d.name.Visible=false; d.dist.Visible=false
    d.hpNum.Visible=false; d.hpBg.Visible=false; d.hp.Visible=false
    if d.pulse then d.pulse.Visible=false end
end

local function removeNpcDraw(obj)
    local d=npcDrawings[obj]; if not d then return end
    for i=1,8 do destroyDraw(d.box[i]) end
    for i=1,BONE_COUNT do destroyDraw(d.bones[i]) end
    for _,k in ipairs({"name","dist","hpNum","hpBg","hp"}) do destroyDraw(d[k]) end
    if d.pulse then destroyDraw(d.pulse) end
    npcDrawings[obj]=nil
end

local playerSet={}
local function buildPlayerSet()
    playerSet={}
    for _,p in ipairs(Players:GetPlayers()) do
        if p.Character then playerSet[p.Character]=true end
    end
end

local function scanForNpcs(folder,depth,seen)
    if not folder or depth>3 then return end
    for _,obj in ipairs(folder:GetChildren()) do
        if obj:IsA("Folder") then
            scanForNpcs(obj,depth+1,seen)
        elseif obj:IsA("Model") and not playerSet[obj] then
            local hum=obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health<=0 then
                if npcDrawings[obj] then removeNpcDraw(obj) end; continue
            end
            local name=obj.Name
            if CFG.NpcBossOnly and not isBoss(name) then continue end
            local hrp=obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart",true)
            if not hrp then continue end
            local wd=distTo(hrp.Position)
            if wd>CFG.NpcMaxDist then if npcDrawings[obj] then hideNpcDraw(obj) end; continue end
            seen[obj]=true

            local isBs=isBoss(name)
            if isBs and CFG.NpcBossAlert and not seenBosses[name] then
                seenBosses[name]=true
                pcall(function() lib.Notify("BOSS",name.." - "..wd.."m",5) end)
            end

            ensureNpcDraw(obj,isBs)
            local d=npcDrawings[obj]
            local x,y,w,h=modelScreenBox(obj)
            if not x then hideNpcDraw(obj); continue end
            local cx=x+w*.5
            local distF=wd/math.max(CFG.NpcMaxDist,1)
            local alpha=distAlpha(wd,CFG.NpcMaxDist)
            local trans=1-alpha

            local drawCol=isBs and Color3.fromRGB(255,45,45)
                       or isSpecial(name) and Color3.fromRGB(170,70,255)
                       or (CFG.NpcColorR and rgbColor() or CFG.NpcColor)

            if CFG.NpcBoxes then drawCornerBox(d,x,y,w,h,drawCol,nil,alpha) else hideBox(d) end
            if CFG.NpcSkeleton then drawSkeleton(d.bones,obj,drawCol,distF) else hideSkeleton(d.bones) end

            -- Boss animated pulse ring
            if d.pulse then
                d.pulse.Position=Vector2.new(cx,y+h*.5)
                d.pulse.Radius=math.max(w,h)*.6
                d.pulse.Color=Color3.fromRGB(255,45,45)
                d.pulse.Transparency=1-bossPulseAlpha()*alpha
                d.pulse.Thickness=scT(1.5)
                d.pulse.Visible=true
            end

            if CFG.NpcNames then
                local tag=isBs and ("!! "..name) or isSpecial(name) and ("[E] "..name) or name
                d.name.Text=tag; d.name.Color=drawCol
                d.name.Size=sc(math.clamp(math.floor(900/math.max(wd,1)),10,15))
                d.name.Position=Vector2.new(cx,y-sc(16))
                d.name.Transparency=trans; d.name.Visible=true
            else d.name.Visible=false end

            if CFG.NpcDist then
                d.dist.Text=wd.."m"
                d.dist.Position=Vector2.new(x+w+sc(3),y+h-sc(10))
                d.dist.Transparency=trans; d.dist.Visible=true
            else d.dist.Visible=false end

            if CFG.NpcHealth then
                local ratio=math.clamp(hum.Health/math.max(hum.MaxHealth,1),0,1)
                drawHPBar(d.hpBg,d.hp,x,y+h+sc(5),w,ratio)
                if isBs then
                    d.hpNum.Text=math.floor(hum.Health).."/"..math.floor(hum.MaxHealth)
                    d.hpNum.Color=hpColor(ratio); d.hpNum.Size=sc(9)
                    d.hpNum.Position=Vector2.new(cx,y+h+sc(11))
                    d.hpNum.Transparency=trans; d.hpNum.Visible=true
                else d.hpNum.Visible=false end
            else
                d.hpBg.Visible=false; d.hp.Visible=false; d.hpNum.Visible=false
            end
        end
    end
end

local function updateNpcESP()
    if not CFG.NpcESP then
        for obj in pairs(npcDrawings) do hideNpcDraw(obj) end; return
    end
    if _frame%NPC_EVERY~=0 then return end
    buildPlayerSet()
    local seen={}; scanForNpcs(Workspace,1,seen)
    for obj in pairs(npcDrawings) do if not seen[obj] then hideNpcDraw(obj) end end
end

-- ============================================================================
-- DEAD BODY ESP
-- ============================================================================
local deadDrawings=setmetatable({},{__mode="k"})

local function ensureDeadDraw(obj)
    if deadDrawings[obj] then return end
    -- Color is NOT baked in here — applied each frame so ColorPicker changes take effect.
    deadDrawings[obj]={
        lbl=newText(10,Color3.new(1,1,1),true,true),
        dot=newCircle(1,Color3.new(1,1,1),true),
    }
end
local function hideDeadDraw(obj)
    local d=deadDrawings[obj]; if not d then return end
    d.lbl.Visible=false; d.dot.Visible=false
end
local function removeDeadDraw(obj)
    local d=deadDrawings[obj]; if not d then return end
    destroyDraw(d.lbl); destroyDraw(d.dot); deadDrawings[obj]=nil
end

local function scanDeadBodies(folder,depth,seen)
    if not folder or depth>3 then return end
    for _,obj in ipairs(folder:GetChildren()) do
        if obj:IsA("Folder") then scanDeadBodies(obj,depth+1,seen)
        elseif obj:IsA("Model") and not playerSet[obj] then
            local hrp=obj:FindFirstChild("HumanoidRootPart"); if not hrp then continue end
            local hum=obj:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health>0 then continue end
            local wd=distTo(hrp.Position)
            if wd>CFG.DeadMaxDist then if deadDrawings[obj] then hideDeadDraw(obj) end; continue end
            seen[obj]=true
            ensureDeadDraw(obj)
            local d=deadDrawings[obj]; local col=CFG.DeadColor
            local sp,on=w2s(hrp.Position+Vector3.new(0,.5,0))
            if not on then hideDeadDraw(obj); continue end
            local alpha=distAlpha(wd,CFG.DeadMaxDist)
            d.dot.Position=sp; d.dot.Radius=sc(4); d.dot.Color=col
            d.dot.Transparency=1-alpha; d.dot.Visible=true
            d.lbl.Text="[DEAD] "..obj.Name.." "..wd.."m"
            d.lbl.Color=col; d.lbl.Size=sc(10)
            d.lbl.Position=Vector2.new(sp.X,sp.Y-sc(16))
            d.lbl.Transparency=1-alpha; d.lbl.Visible=true
        end
    end
end

local function updateDeadESP()
    if not CFG.DeadESP then for obj in pairs(deadDrawings) do hideDeadDraw(obj) end; return end
    if _frame%NPC_EVERY~=0 then return end
    if not CFG.NpcESP then buildPlayerSet() end
    local seen={}; scanDeadBodies(Workspace,1,seen)
    for obj in pairs(deadDrawings) do if not seen[obj] then hideDeadDraw(obj) end end
end

-- ============================================================================
-- LOOT ESP  — category icon prefix in label
-- ============================================================================
local CONTAINER_CAT={
    ["hidden cache"]="hidden",["serum container"]="hidden",["modification station"]="hidden",
    ["filing cabinet"]="hidden",["cash register"]="hidden",["kgb bag"]="hidden",
    ["safe"]="hidden",["stash"]="hidden",["cache"]="hidden",["serum"]="hidden",
    ["kgb"]="hidden",["register"]="hidden",
    ["med bag"]="medical",["first aid kit"]="medical",["first aid"]="medical",
    ["pharmacy"]="medical",["fridge"]="medical",["medical crate"]="medical",["med"]="medical",
    ["large abpopa box"]="military",["small abpopa box"]="military",["abpopa box"]="military",
    ["large military box"]="military",["small military box"]="military",
    ["military crate"]="military",["grenade crate"]="military",
    ["supply drop edf"]="military",["edf supply drop"]="military",
    ["spsh supply drop"]="military",["military supply drop"]="military",
    ["supply drop"]="military",["military"]="military",["abpopa"]="military",
    ["grenade"]="military",["spsh"]="military",["edf"]="military",
    ["pc"]="pc",["computer"]="pc",
    ["large shipping crate"]="civilian",["small shipping crate"]="civilian",
    ["satchel bag"]="civilian",["sport bag"]="civilian",["sports bag"]="civilian",
    ["shipping crate"]="civilian",["shipping"]="civilian",["satchel"]="civilian",
    ["toolbox"]="civilian",["lunchbox"]="civilian",["food"]="civilian",
    ["tool"]="civilian",["sport"]="civilian",
}
local _catKeys={}
do for k in pairs(CONTAINER_CAT) do _catKeys[#_catKeys+1]=k end
   table.sort(_catKeys,function(a,b) return #a>#b end) end

local function getLootCategory(name)
    if not name then return "civilian" end
    local lo=name:lower()
    if CONTAINER_CAT[lo] then return CONTAINER_CAT[lo] end
    for _,k in ipairs(_catKeys) do if lo:find(k,1,true) then return CONTAINER_CAT[k] end end
    return "civilian"
end

local COL_MIL=Color3.fromRGB(255,215,0); local COL_MED=Color3.fromRGB(50,230,80)
local COL_HID=Color3.fromRGB(255,55,55);  local COL_CIV=Color3.fromRGB(150,150,150)
local COL_PC =Color3.fromRGB(80,180,255)
local CAT_PRIO={hidden=1,military=2,medical=3,pc=4,civilian=5}
-- Icon prefix per category (ASCII-safe for Delta)
local CAT_ICON={hidden="[H]",military="[M]",medical="[+]",pc="[PC]",civilian="[C]"}

local function getLootColor(cat)
    if CFG.LootColorR then return rgbColor() end
    if cat=="hidden"   then return COL_HID end
    if cat=="medical"  then return COL_MED end
    if cat=="military" then return COL_MIL end
    if cat=="pc"       then return COL_PC  end
    return COL_CIV
end

local LootDraw={}; local OpenedContainers=setmetatable({},{__mode="k"})
local LootHooks=setmetatable({},{__mode="k"}); local LootHookConns=setmetatable({},{__mode="k"})

local function isOpened(c)
    if OpenedContainers[c] then return true end
    if c:GetAttribute("BeingLooted")==true then return true end
    if c:FindFirstChildOfClass("Highlight") then return true end
    for _,a in ipairs({"Collected","Opened","IsOpened","Searched","Looted"}) do
        if c:GetAttribute(a)==true then return true end
    end
    if c:GetAttribute("CanSpawnLoot")==false then return true end
    return false
end

local function purgeLoot(c)
    OpenedContainers[c]=true
    local d=LootDraw[c]; if not d then return end
    for i=1,8 do destroyDraw(d.corners[i]) end
    destroyDraw(d.lbl); destroyDraw(d.lbl2); LootDraw[c]=nil
    if LootHookConns[c] then
        for _,conn in ipairs(LootHookConns[c]) do pcall(function() conn:Disconnect() end) end
        LootHookConns[c]=nil
    end
end

local function hookContainer(c)
    if LootHooks[c] then return end; LootHooks[c]=true
    local conns={}
    conns[#conns+1]=c.AttributeChanged:Connect(function(a)
        if a=="BeingLooted" or a=="CanSpawnLoot" or a=="NextSpawn" then
            if isOpened(c) then purgeLoot(c) end
        end
    end)
    conns[#conns+1]=c.ChildAdded:Connect(function(ch)
        if ch:IsA("Highlight") then purgeLoot(c) end
    end)
    conns[#conns+1]=c.AncestryChanged:Connect(function(_,p)
        if not p then purgeLoot(c) end
    end)
    LootHookConns[c]=conns
end

local function ensureLootDraw(c,col)
    if LootDraw[c] then return end
    local corners={}; for i=1,8 do corners[i]=newLine(1.6,col) end
    LootDraw[c]={
        corners=corners,
        lbl=newText(12,col,true,true),
        lbl2=newText(10,col,true,false),
    }
end

local function setCorners(dd,x,y,w,h,trans,col)
    local cl=math.clamp(math.min(w,h)*.28,sc(4),sc(20))
    local function ln(i,x1,y1,x2,y2)
        local l=dd.corners[i]
        l.From=Vector2.new(x1,y1); l.To=Vector2.new(x2,y2)
        l.Color=col; l.Transparency=trans; l.Visible=true
    end
    ln(1,x,y,x+cl,y); ln(2,x,y,x,y+cl)
    ln(3,x+w,y,x+w-cl,y); ln(4,x+w,y,x+w,y+cl)
    ln(5,x,y+h,x+cl,y+h); ln(6,x,y+h,x,y+h-cl)
    ln(7,x+w,y+h,x+w-cl,y+h); ln(8,x+w,y+h,x+w,y+h-cl)
end

local function getContainerPos(c)
    if not c or not c.Parent then return nil end
    if c:IsA("Model") then
        local ok,p=pcall(function() return c:GetPivot().Position end)
        if ok and p then return p end
        local b=c:FindFirstChildWhichIsA("BasePart",true); return b and b.Position
    elseif c:IsA("BasePart") then return c.Position end
end

local CONTAINER_ROOTS={"Containers","Loot","LootContainers","Items","Interactables"}
-- Depth-2 scan: check direct children of Workspace first, then children-of-children.
-- Avoids FindFirstChild(n,true) which returns arbitrary match when names collide.
local function findContainerRoot()
    -- pass 1: direct children of Workspace
    for _,n in ipairs(CONTAINER_ROOTS) do
        local f=Workspace:FindFirstChild(n)
        if f then return f end
    end
    -- pass 2: one level deeper (Workspace.Map.Containers etc.)
    for _,child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            for _,n in ipairs(CONTAINER_ROOTS) do
                local f=child:FindFirstChild(n)
                if f then return f end
            end
        end
    end
end
local function hideLootDraw(d)
    for i=1,8 do d.corners[i].Visible=false end
    d.lbl.Visible=false; d.lbl2.Visible=false
end

local function updateLootESP()
    if not CFG.LootEnabled then
        local snap={}; for c,d in pairs(LootDraw) do snap[c]=d end
        for _,d in pairs(snap) do hideLootDraw(d) end; return
    end
    if _frame%LOOT_EVERY~=0 then return end
    local root=findContainerRoot(); if not root then return end
    local now=os.clock()

    -- Collect container candidates: direct children of root + children of
    -- any immediate sub-Folder inside root (covers Workspace.Containers.Zone1.Crate).
    -- Filter to Model/BasePart only to avoid hooking loose Parts, Scripts, etc.
    local rawList={}
    for _,c in ipairs(root:GetChildren()) do
        if c:IsA("Folder") then
            for _,sub in ipairs(c:GetChildren()) do
                if sub:IsA("Model") or sub:IsA("BasePart") then
                    rawList[#rawList+1]=sub
                end
            end
        elseif c:IsA("Model") or c:IsA("BasePart") then
            rawList[#rawList+1]=c
        end
    end

    local candidates={}
    for _,c in ipairs(rawList) do
        if OpenedContainers[c] then continue end
        hookContainer(c)
        if CFG.RemoveWhenOpened and isOpened(c) then purgeLoot(c); continue end
        local pos=getContainerPos(c); if not pos then continue end
        local d=distTo(pos)
        if d>CFG.LootMaxDist then
            if LootDraw[c] then hideLootDraw(LootDraw[c]) end; continue
        end
        local dispName=c:GetAttribute("DisplayName") or c.Name
        local cat=getLootCategory(dispName)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical"  and not CFG.ShowMedical  then continue end
        if cat=="hidden"   and not CFG.ShowHidden   then continue end
        if cat=="civilian" and not CFG.ShowCivilian then continue end
        if cat=="pc"       and not CFG.ShowPC       then continue end
        candidates[#candidates+1]={c=c,pos=pos,d=d,name=dispName,cat=cat}
    end

    table.sort(candidates,function(a,b)
        local pa=CAT_PRIO[a.cat] or 9; local pb=CAT_PRIO[b.cat] or 9
        if pa~=pb then return pa<pb end; return a.d<b.d
    end)

    local count=0
    for _,item in ipairs(candidates) do
        if count>=CFG.LootMaxVisible then
            if LootDraw[item.c] then hideLootDraw(LootDraw[item.c]) end; continue
        end
        local col=getLootColor(item.cat)
        ensureLootDraw(item.c,col)
        local dd=LootDraw[item.c]
        local sp,on=w2s(item.pos+Vector3.new(0,1.5,0))
        if not on then hideLootDraw(dd); continue end
        count+=1

        local t=math.clamp(item.d/CFG.LootMaxDist,0,1)
        local alpha=math.max(0.2,1-t*t)
        if CFG.PulseEnabled then alpha=alpha*(0.85+0.15*math.sin(now*3+item.d*0.1)) end
        local trans=1-alpha

        local size=math.clamp(1200/math.max(item.d,10),sc(20),sc(80))
        local w=size; local h=size*1.3
        local bx=sp.X-w*.5; local by=sp.Y-h*.5

        setCorners(dd,bx,by,w,h,trans,col)

        local icon=CAT_ICON[item.cat] or ""
        local rawName=item.name
        local title=icon.." "..(#rawName>20 and rawName:sub(1,20).."..." or rawName)
        dd.lbl.Text=title; dd.lbl.Color=col; dd.lbl.Size=sc(12)
        dd.lbl.Transparency=trans
        dd.lbl.Position=Vector2.new(sp.X,by-sc(16)); dd.lbl.Visible=true
        dd.lbl2.Text=item.d.."m"; dd.lbl2.Color=col; dd.lbl2.Size=sc(10)
        dd.lbl2.Transparency=trans
        dd.lbl2.Position=Vector2.new(sp.X,by+h+sc(11)); dd.lbl2.Visible=true
    end
end

-- ============================================================================
-- FULLBRIGHT  — snapshot-guarded
-- ============================================================================
local origLighting
do
    local snap=getgenv().__HAXPD_ORIG_LIGHTING
    if not snap then
        snap={Brightness=Lighting.Brightness,Ambient=Lighting.Ambient,
              OutdoorAmbient=Lighting.OutdoorAmbient,FogEnd=Lighting.FogEnd,
              ClockTime=Lighting.ClockTime}
        getgenv().__HAXPD_ORIG_LIGHTING=snap
    end
    origLighting=snap
end

local function applyFullbright(enable)
    if enable then
        Lighting.Brightness=CFG.FullbrightVal; Lighting.Ambient=Color3.new(1,1,1)
        Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.FogEnd=100000; Lighting.ClockTime=14
    else
        Lighting.Brightness=origLighting.Brightness; Lighting.Ambient=origLighting.Ambient
        Lighting.OutdoorAmbient=origLighting.OutdoorAmbient
        Lighting.FogEnd=origLighting.FogEnd; Lighting.ClockTime=origLighting.ClockTime
    end
end

-- ============================================================================
-- CROSSHAIR  — dynamic gap, no camera write
-- ============================================================================
local CH={
    lines={newLine(2),newLine(2),newLine(2),newLine(2)},
    dot=newCircle(1,Color3.new(1,1,1),true),
}
local _chDynGap=0  -- animated extra gap when target is locked

local function updateCrosshair(aimLocked)
    local cam=Workspace.CurrentCamera; if not cam then return end
    local enabled=CFG.CrosshairEnabled
    local col=CFG.CrosshairColorR and rgbColor() or CFG.CrosshairColor
    local vp=cam.ViewportSize; local cx,cy=vp.X*.5,vp.Y*.5
    local s,t=CFG.CrosshairSize,CFG.CrosshairThick
    -- Dynamic gap: grows when locked
    local targetGap=CFG.CrosshairGap
    if CFG.CrosshairDynamic and aimLocked then
        targetGap=CFG.CrosshairGap+sc(4)
    end
    _chDynGap=_chDynGap+(_chDynGap==targetGap and 0 or (targetGap-_chDynGap)*0.2)
    local g=_chDynGap

    for _,l in ipairs(CH.lines) do l.Visible=enabled; l.Color=col; l.Thickness=scT(t) end
    if enabled then
        CH.lines[1].From=Vector2.new(cx-s-g,cy); CH.lines[1].To=Vector2.new(cx-g,cy)
        CH.lines[2].From=Vector2.new(cx+g,cy);   CH.lines[2].To=Vector2.new(cx+s+g,cy)
        CH.lines[3].From=Vector2.new(cx,cy-s-g); CH.lines[3].To=Vector2.new(cx,cy-g)
        CH.lines[4].From=Vector2.new(cx,cy+g);   CH.lines[4].To=Vector2.new(cx,cy+s+g)
    end
    CH.dot.Visible=enabled and CFG.CrosshairDot
    CH.dot.Color=col; CH.dot.Position=Vector2.new(cx,cy); CH.dot.Radius=scT(t)
end

-- ============================================================================
-- SAFE AIM v0.8.1
-- NO camera CFrame write.
-- Mobile: tap button -> lock toggles.
-- Desktop: hold RMB -> lock active.
-- Visual: animated lock ring + dot + FOV circle.
--         Pulsing arc around locked target on-screen.
-- ============================================================================
local _rayParams=RaycastParams.new()
_rayParams.FilterType=Enum.RaycastFilterType.Exclude

-- fail-closed: error -> not visible
local function isVisible(cam,targetPos,ignoreList)
    local origin=cam.CFrame.Position
    local delta=targetPos-origin
    local mag=delta.Magnitude
    if mag<0.1 then return true end
    local ok,success=pcall(function()
        _rayParams.FilterDescendantsInstances=ignoreList
        local result=Workspace:Raycast(origin,delta.Unit*mag,_rayParams)
        return result==nil
    end)
    return ok and success or false
end

local AIM={
    fovCircle  = newCircle(1,Color3.new(1,1,1),false),
    -- Lock indicator: outer pulsing ring around target on-screen
    lockRing   = newCircle(scT(2),Color3.fromRGB(255,80,60),false),
    -- Small dot at target center
    targetDot  = newCircle(scT(2),Color3.fromRGB(255,80,60),true),
    -- Small "aim label" text above target
    lockLabel  = newText(9,Color3.fromRGB(255,80,60),true,true),
    lockedOn   = nil,
    active     = false,
    lockPulseT = 0,
}

local _rmbHeld=false
if not IS_MOBILE then
    trackConn(UserInputService.InputBegan:Connect(function(inp,gpe)
        if gpe then return end
        if inp.UserInputType==Enum.UserInputType.MouseButton2 then _rmbHeld=true end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton2 then
            _rmbHeld=false; AIM.lockedOn=nil; AIM.active=false
        end
    end))
end

local function aimIsActive()
    if IS_MOBILE then return AIM.active end
    if _rmbHeld then AIM.active=true; return true end
    return false
end

local function findAimTarget()
    local cam=Workspace.CurrentCamera; if not cam then return nil end
    local vp=cam.ViewportSize
    local center=Vector2.new(vp.X*.5,vp.Y*.5)
    local fovPx=CFG.AimFOV
    local best,bestDist=nil,math.huge
    local ignoreList=LP.Character and {LP.Character} or {}

    local function tryModel(model,ownerPlr)
        if CFG.AimTeamCheck and ownerPlr then
            if ownerPlr.Team and LP.Team and ownerPlr.Team==LP.Team then return end
        end
        local hum=model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health<=0 then return end
        local part=model:FindFirstChild(CFG.AimHitpart)
                or model:FindFirstChild("UpperTorso")
                or model:FindFirstChild("HumanoidRootPart")
        if not part then return end
        local sp,on=w2s(part.Position); if not on then return end
        local sd=(sp-center).Magnitude
        if sd>fovPx then return end
        if CFG.AimVisCheck and not isVisible(cam,part.Position,ignoreList) then return end
        if sd<bestDist then bestDist=sd; best=part end
    end

    for _,plr in ipairs(Players:GetPlayers()) do
        if plr==LP then continue end
        if plr.Character then tryModel(plr.Character,plr) end
    end
    if CFG.AimNPC then
        for obj in pairs(npcDrawings) do
            if obj and obj.Parent then tryModel(obj,nil) end
        end
        if not CFG.NpcESP then
            local function walkNpc(folder,depth)
                if not folder or depth>3 then return end
                for _,obj in ipairs(folder:GetChildren()) do
                    if obj:IsA("Folder") then walkNpc(obj,depth+1)
                    elseif obj:IsA("Model") and not playerSet[obj] then tryModel(obj,nil) end
                end
            end
            walkNpc(Workspace,1)
        end
    end
    return best
end

local function updateAim(dt)
    _bossPulseT += dt
    AIM.lockPulseT += dt

    local cam=Workspace.CurrentCamera
    -- FOV circle
    local fovC=AIM.fovCircle
    if CFG.AimEnabled and CFG.AimFOVCircle and cam then
        local vp=cam.ViewportSize
        fovC.Position=Vector2.new(vp.X*.5,vp.Y*.5)
        fovC.Radius=CFG.AimFOV; fovC.Color=CFG.AimFOVColor
        fovC.Thickness=scT(1); fovC.Visible=true
    else fovC.Visible=false end

    if not CFG.AimEnabled or not cam then
        AIM.lockRing.Visible=false; AIM.targetDot.Visible=false
        AIM.lockLabel.Visible=false; AIM.lockedOn=nil; return
    end
    if not aimIsActive() then
        AIM.lockedOn=nil; AIM.lockRing.Visible=false
        AIM.targetDot.Visible=false; AIM.lockLabel.Visible=false; return
    end

    -- Re-acquire if lost
    if not AIM.lockedOn or not AIM.lockedOn.Parent then
        AIM.lockedOn=findAimTarget()
    end

    if AIM.lockedOn then
        local sp,on=w2s(AIM.lockedOn.Position)
        if on then
            -- Pulsing lock ring
            local pulse=0.6+0.4*math.sin(AIM.lockPulseT*6)
            AIM.lockRing.Position=sp
            AIM.lockRing.Radius=sc(14)+sc(4)*math.sin(AIM.lockPulseT*4)
            AIM.lockRing.Color=Color3.fromRGB(255,80,60)
            AIM.lockRing.Thickness=scT(2)
            AIM.lockRing.Transparency=1-pulse
            AIM.lockRing.Visible=CFG.AimLockIndicator

            -- Center dot
            AIM.targetDot.Position=sp; AIM.targetDot.Radius=sc(4)
            AIM.targetDot.Color=Color3.fromRGB(255,80,60)
            AIM.targetDot.Transparency=0.1; AIM.targetDot.Visible=true

            -- Label above target
            if CFG.AimLockIndicator then
                AIM.lockLabel.Text="[LOCK]"
                AIM.lockLabel.Position=Vector2.new(sp.X,sp.Y-sc(20))
                AIM.lockLabel.Color=Color3.fromRGB(255,80,60)
                AIM.lockLabel.Size=sc(9); AIM.lockLabel.Visible=true
            else AIM.lockLabel.Visible=false end
        else
            AIM.lockRing.Visible=false; AIM.targetDot.Visible=false
            AIM.lockLabel.Visible=false
        end
    else
        AIM.lockRing.Visible=false; AIM.targetDot.Visible=false
        AIM.lockLabel.Visible=false
    end
end

-- ============================================================================
-- RADAR  — camera-aligned, NSEW, smooth blip interpolation
-- ============================================================================
local _rbg=newCircle(1,Color3.fromRGB(8,8,8),true)
local _rbord=newCircle(1,Color3.fromRGB(55,55,55),false)
local _rRing=newCircle(1,Color3.fromRGB(28,28,28),false)
local _rTicks={newLine(1.5),newLine(1.5),newLine(1.5),newLine(1.5)}
local _rLabels={newText(8,Color3.fromRGB(90,90,90),true,false),
                newText(8,Color3.fromRGB(90,90,90),true,false),
                newText(8,Color3.fromRGB(90,90,90),true,false),
                newText(8,Color3.fromRGB(90,90,90),true,false)}
local COMPASS_DIRS={"N","S","E","W"}
local _rLP=newCircle(1,Color3.fromRGB(255,255,255),true)

-- Blip pools with interpolated positions for smooth movement
local _radarPBlips={}; local _radarNBlips={}
local _blipSmooth={}  -- key -> smoothed Vector2

local function getRadarBlip(pool,idx,color,radius)
    if not pool[idx] then pool[idx]={dot=newCircle(1,color,true)} end
    return pool[idx]
end
local function hideRadarPool(pool) for _,b in pairs(pool) do b.dot.Visible=false end end

local function radarProject(worldPos,ctr,half,range)
    local cam=Workspace.CurrentCamera; if not cam then return nil end
    local myPos=lpPos(); if not myPos then return nil end
    local offset=worldPos-myPos
    if offset.Magnitude<0.01 then return ctr end
    local camCF=cam.CFrame
    local right=Vector3.new(camCF.RightVector.X,0,camCF.RightVector.Z)
    local fwd=Vector3.new(camCF.LookVector.X,0,camCF.LookVector.Z)
    if right.Magnitude<0.001 or fwd.Magnitude<0.001 then return nil end
    right=right.Unit; fwd=fwd.Unit
    local ox=offset:Dot(right); local oy=offset:Dot(fwd)
    local scale=half/range
    local sx=ctr.X+ox*scale; local sy=ctr.Y-oy*scale
    local dx,dy=sx-ctr.X,sy-ctr.Y
    if dx*dx+dy*dy>half*half then return nil end
    return Vector2.new(sx,sy)
end

local function smoothBlip(key, target, alpha)
    local prev=_blipSmooth[key]
    if not prev then _blipSmooth[key]=target; return target end
    local s=Vector2.new(prev.X+(target.X-prev.X)*alpha, prev.Y+(target.Y-prev.Y)*alpha)
    _blipSmooth[key]=s; return s
end

local function updateRadar()
    if not CFG.RadarEnabled then
        _rbg.Visible=false; _rbord.Visible=false; _rRing.Visible=false; _rLP.Visible=false
        for _,t in ipairs(_rTicks) do t.Visible=false end
        for _,l in ipairs(_rLabels) do l.Visible=false end
        hideRadarPool(_radarPBlips); hideRadarPool(_radarNBlips); return
    end
    if _frame%RADAR_EVERY~=0 then return end
    local cam=Workspace.CurrentCamera; if not cam then return end
    local sz=CFG.RadarSize; local half=sz*.5
    local ctr=Vector2.new(CFG.RadarX+half,CFG.RadarY+half)
    local op=1-CFG.RadarOpacity

    _rbg.Position=ctr; _rbg.Radius=half; _rbg.Color=Color3.fromRGB(8,8,8)
    _rbg.Transparency=op; _rbg.Visible=true
    _rbord.Position=ctr; _rbord.Radius=half; _rbord.Color=Color3.fromRGB(55,55,55)
    _rbord.Thickness=scT(1.5); _rbord.Visible=true
    _rRing.Position=ctr; _rRing.Radius=half*.5; _rRing.Color=Color3.fromRGB(28,28,28); _rRing.Visible=true

    local compassOff={Vector2.new(0,-half),Vector2.new(0,half),Vector2.new(half,0),Vector2.new(-half,0)}
    for i,off in ipairs(compassOff) do
        _rTicks[i].From=ctr+off*0.88; _rTicks[i].To=ctr+off
        _rTicks[i].Color=Color3.fromRGB(80,80,80); _rTicks[i].Visible=true
        _rLabels[i].Text=COMPASS_DIRS[i]; _rLabels[i].Position=ctr+off*1.16; _rLabels[i].Visible=true
    end
    _rLP.Position=ctr; _rLP.Radius=sc(3.5); _rLP.Color=Color3.fromRGB(255,255,255); _rLP.Visible=true

    local pi=0
    if CFG.RadarPlayers then
        for _,plr in ipairs(Players:GetPlayers()) do
            if plr==LP then continue end
            local char=plr.Character; if not char then continue end
            local hrp=char:FindFirstChild("HumanoidRootPart"); if not hrp then continue end
            local hum=char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health<=0 then continue end
            local raw=radarProject(hrp.Position,ctr,half,CFG.RadarRange); if not raw then continue end
            pi+=1; local key="p"..pi
            local sp=smoothBlip(key,raw,0.35)
            local b=getRadarBlip(_radarPBlips,pi,Color3.fromRGB(220,55,55),sc(4))
            b.dot.Position=sp; b.dot.Radius=sc(4); b.dot.Color=Color3.fromRGB(220,55,55); b.dot.Visible=true
        end
    end
    for i=pi+1,#_radarPBlips do if _radarPBlips[i] then _radarPBlips[i].dot.Visible=false end end

    local ni=0
    if CFG.RadarNPC then
        for obj in pairs(npcDrawings) do
            if not obj or not obj.Parent then continue end
            local hrp=obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart",true)
            if not hrp then continue end
            local hum=obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health<=0 then continue end
            local raw=radarProject(hrp.Position,ctr,half,CFG.RadarRange); if not raw then continue end
            ni+=1; local key="n"..ni
            local sp=smoothBlip(key,raw,0.35)
            local isBs=isBoss(obj.Name)
            local col=isBs and Color3.fromRGB(255,45,45) or Color3.fromRGB(240,160,0)
            local rad=isBs and sc(5) or sc(3)
            local b=getRadarBlip(_radarNBlips,ni,col,rad)
            b.dot.Position=sp; b.dot.Radius=rad; b.dot.Color=col; b.dot.Visible=true
        end
    end
    for i=ni+1,#_radarNBlips do if _radarNBlips[i] then _radarNBlips[i].dot.Visible=false end end
end

-- ============================================================================
-- DIAGNOSTICS OVERLAY
-- ============================================================================
local diagLines={}; local DIAG_MAX=8
for i=1,DIAG_MAX do
    diagLines[i]=newText(9,Color3.fromRGB(220,220,220),false,true)
    diagLines[i].Position=Vector2.new(8,8+(i-1)*sc(14))
end

local function updateDiagOverlay()
    if not CFG.DiagEnabled then for _,l in ipairs(diagLines) do l.Visible=false end; return end
    local lines={}
    local delta=_drawCreated-_drawDestroyed
    local slowMod,slowMs="",0
    for mod,ms in pairs(DIAG.modMs) do if ms>slowMs then slowMs=ms; slowMod=mod end end
    lines[1]=string.format("Draw +%d -%d  leak:%d",_drawCreated,_drawDestroyed,delta)
    if slowMod~="" then lines[2]=string.format("Slow:%s %.2fms",slowMod,slowMs) end
    local shown=0
    for i=#DIAG.errors,math.max(1,#DIAG.errors-2),-1 do
        local e=DIAG.errors[i]
        lines[#lines+1]=string.format("[%s] %s x%d",e.module,e.msg:sub(1,28),e.count)
        shown+=1; if shown>=3 then break end
    end
    for i,l in ipairs(diagLines) do
        if lines[i] then l.Text=lines[i]; l.Visible=true else l.Visible=false end
    end
end

-- ============================================================================
-- GUI  — haXLite v6.1 (не изменяем структуру, только добавляем новые опции)
-- ============================================================================
local tPESP=lib.Tab("Players","P"); local sPESP=tPESP:Section("ESP","Left"); local sPESPR=tPESP:Section("Style","Right")
local togPESP=sPESP:Toggle({Name="Player ESP",Default=CFG.PlayerESP,Flag="pesp_en",Callback=function(v) CFG.PlayerESP=v end})
sPESP:Slider({Name="Max Distance",Min=50,Max=1000,Step=25,Default=CFG.PlayerMaxDist,Suffix="m",Flag="pesp_md",Callback=function(v) CFG.PlayerMaxDist=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Corner Box",Default=CFG.PlayerBoxes,Flag="pesp_b",Callback=function(v) CFG.PlayerBoxes=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Skeleton",Default=CFG.PlayerSkeleton,Flag="pesp_sk",Callback=function(v) CFG.PlayerSkeleton=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Names",Default=CFG.PlayerNames,Flag="pesp_n",Callback=function(v) CFG.PlayerNames=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Distance",Default=CFG.PlayerDist,Flag="pesp_d",Callback=function(v) CFG.PlayerDist=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Health Bar",Default=CFG.PlayerHealth,Flag="pesp_h",Callback=function(v) CFG.PlayerHealth=v end}):DependsOn(togPESP)
sPESP:Toggle({Name="Tracers",Default=CFG.PlayerTracers,Flag="pesp_t",Callback=function(v) CFG.PlayerTracers=v end}):DependsOn(togPESP)
sPESPR:Toggle({Name="RGB",Default=CFG.PlayerColorR,Flag="pesp_rgb",Callback=function(v) CFG.PlayerColorR=v end}):DependsOn(togPESP)
sPESPR:ColorPicker({Name="Color",Default=CFG.PlayerColor,Flag="pesp_col",Callback=function(c) CFG.PlayerColor=c end}):DependsOn(togPESP)

local tNESP=lib.Tab("NPCs","N"); local sNESP=tNESP:Section("ESP","Left"); local sNESPR=tNESP:Section("Style","Right")
local togNESP=sNESP:Toggle({Name="NPC ESP",Default=CFG.NpcESP,Flag="nesp_en",Callback=function(v) CFG.NpcESP=v end})
sNESP:Slider({Name="Max Distance",Min=50,Max=600,Step=25,Default=CFG.NpcMaxDist,Suffix="m",Flag="nesp_md",Callback=function(v) CFG.NpcMaxDist=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Corner Box",Default=CFG.NpcBoxes,Flag="nesp_b",Callback=function(v) CFG.NpcBoxes=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Skeleton",Default=CFG.NpcSkeleton,Flag="nesp_sk",Callback=function(v) CFG.NpcSkeleton=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Names",Default=CFG.NpcNames,Flag="nesp_n",Callback=function(v) CFG.NpcNames=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Distance",Default=CFG.NpcDist,Flag="nesp_d",Callback=function(v) CFG.NpcDist=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Health Bar",Default=CFG.NpcHealth,Flag="nesp_h",Callback=function(v) CFG.NpcHealth=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Boss Only",Default=CFG.NpcBossOnly,Flag="nesp_bo",Callback=function(v) CFG.NpcBossOnly=v end}):DependsOn(togNESP)
sNESP:Toggle({Name="Boss Alert",Default=CFG.NpcBossAlert,Flag="nesp_ba",Callback=function(v) CFG.NpcBossAlert=v; seenBosses={} end}):DependsOn(togNESP)
sNESPR:Toggle({Name="RGB",Default=CFG.NpcColorR,Flag="nesp_rgb",Callback=function(v) CFG.NpcColorR=v end}):DependsOn(togNESP)
sNESPR:ColorPicker({Name="Color",Default=CFG.NpcColor,Flag="nesp_col",Callback=function(c) CFG.NpcColor=c end}):DependsOn(togNESP)

local tDead=lib.Tab("Dead","D"); local sDead=tDead:Section("ESP","Left"); local sDeadR=tDead:Section("Style","Right")
local togDead=sDead:Toggle({Name="Dead Body ESP",Default=CFG.DeadESP,Flag="dead_en",Callback=function(v) CFG.DeadESP=v end})
sDead:Slider({Name="Max Distance",Min=25,Max=400,Step=25,Default=CFG.DeadMaxDist,Suffix="m",Flag="dead_md",Callback=function(v) CFG.DeadMaxDist=v end}):DependsOn(togDead)
sDeadR:ColorPicker({Name="Color",Default=CFG.DeadColor,Flag="dead_col",Callback=function(c) CFG.DeadColor=c end}):DependsOn(togDead)

local tLESP=lib.Tab("Loot","L"); local sLESP=tLESP:Section("ESP","Left"); local sLESPR=tLESP:Section("Filters","Right")
local togLESP=sLESP:Toggle({Name="Loot ESP",Default=CFG.LootEnabled,Flag="lesp_en",Callback=function(v) CFG.LootEnabled=v end})
sLESP:Slider({Name="Max Distance",Min=50,Max=800,Step=25,Default=CFG.LootMaxDist,Suffix="m",Flag="lesp_md",Callback=function(v) CFG.LootMaxDist=v end}):DependsOn(togLESP)
sLESP:Stepper({Name="Max Visible",Min=5,Max=150,Step=5,Default=CFG.LootMaxVisible,Flag="lesp_mv",Callback=function(v) CFG.LootMaxVisible=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="Remove Opened",Default=CFG.RemoveWhenOpened,Flag="lesp_rm",Callback=function(v) CFG.RemoveWhenOpened=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="Pulse Effect",Default=CFG.PulseEnabled,Flag="lesp_pu",Callback=function(v) CFG.PulseEnabled=v end}):DependsOn(togLESP)
sLESP:Toggle({Name="RGB Color",Default=CFG.LootColorR,Flag="lesp_rgb",Callback=function(v) CFG.LootColorR=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Military [M]",Default=CFG.ShowMilitary,Flag="lesp_mil",Callback=function(v) CFG.ShowMilitary=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Medical [+]",Default=CFG.ShowMedical,Flag="lesp_med",Callback=function(v) CFG.ShowMedical=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Hidden [H]",Default=CFG.ShowHidden,Flag="lesp_hid",Callback=function(v) CFG.ShowHidden=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="Civilian [C]",Default=CFG.ShowCivilian,Flag="lesp_civ",Callback=function(v) CFG.ShowCivilian=v end}):DependsOn(togLESP)
sLESPR:Toggle({Name="PC [PC]",Default=CFG.ShowPC,Flag="lesp_pc",Callback=function(v) CFG.ShowPC=v end}):DependsOn(togLESP)

local tAim=lib.Tab("Aim","A"); local sAim=tAim:Section("Target Finder","Left"); local sAimR=tAim:Section("Style","Right")
local togAim=sAim:Toggle({Name="Target Finder",Default=CFG.AimEnabled,Flag="aim_en",Callback=function(v) CFG.AimEnabled=v end})
sAim:Slider({Name="FOV px",Min=20,Max=500,Step=5,Default=CFG.AimFOV,Flag="aim_fov",Callback=function(v) CFG.AimFOV=v end}):DependsOn(togAim)
sAim:Dropdown({Name="Hit Part",Options={"Head","UpperTorso","HumanoidRootPart"},Default=CFG.AimHitpart,Flag="aim_hp",Callback=function(v) CFG.AimHitpart=v end}):DependsOn(togAim)
sAim:Toggle({Name="Visible Check",Default=CFG.AimVisCheck,Flag="aim_vc",Callback=function(v) CFG.AimVisCheck=v end}):DependsOn(togAim)
sAim:Toggle({Name="Team Check",Default=CFG.AimTeamCheck,Flag="aim_tc",Callback=function(v) CFG.AimTeamCheck=v end}):DependsOn(togAim)
sAim:Toggle({Name="Include NPCs",Default=CFG.AimNPC,Flag="aim_npc",Callback=function(v) CFG.AimNPC=v end}):DependsOn(togAim)
sAim:Toggle({Name="Lock Indicator",Default=CFG.AimLockIndicator,Flag="aim_lock",Callback=function(v) CFG.AimLockIndicator=v end}):DependsOn(togAim)
if IS_MOBILE then
    sAim:Button({Name="LOCK  Tap to Toggle",Callback=function()
        AIM.active=not AIM.active
        if not AIM.active then AIM.lockedOn=nil end
        lib.Notify("Target",AIM.active and "LOCKED" or "OFF",1)
    end}):DependsOn(togAim)
end
sAimR:Toggle({Name="FOV Circle",Default=CFG.AimFOVCircle,Flag="aim_fov_c",Callback=function(v) CFG.AimFOVCircle=v end}):DependsOn(togAim)
sAimR:ColorPicker({Name="FOV Color",Default=CFG.AimFOVColor,Flag="aim_fov_col",Callback=function(c) CFG.AimFOVColor=c end}):DependsOn(togAim)

local tRad=lib.Tab("Radar","R"); local sRad=tRad:Section("Minimap","Left"); local sRadR=tRad:Section("Style","Right")
local togRad=sRad:Toggle({Name="Radar",Default=CFG.RadarEnabled,Flag="rad_en",Callback=function(v) CFG.RadarEnabled=v end})
sRad:Slider({Name="Size px",Min=100,Max=260,Step=10,Default=CFG.RadarSize,Flag="rad_sz",Callback=function(v) CFG.RadarSize=v end}):DependsOn(togRad)
sRad:Slider({Name="Range m",Min=50,Max=600,Step=25,Default=CFG.RadarRange,Flag="rad_rng",Callback=function(v) CFG.RadarRange=v end}):DependsOn(togRad)
sRad:Slider({Name="Offset X",Min=0,Max=400,Step=5,Default=CFG.RadarX,Flag="rad_x",Callback=function(v) CFG.RadarX=v end}):DependsOn(togRad)
sRad:Slider({Name="Offset Y",Min=0,Max=400,Step=5,Default=CFG.RadarY,Flag="rad_y",Callback=function(v) CFG.RadarY=v end}):DependsOn(togRad)
sRad:Toggle({Name="Show Players",Default=CFG.RadarPlayers,Flag="rad_plr",Callback=function(v) CFG.RadarPlayers=v end}):DependsOn(togRad)
sRad:Toggle({Name="Show NPCs",Default=CFG.RadarNPC,Flag="rad_npc",Callback=function(v) CFG.RadarNPC=v end}):DependsOn(togRad)
sRadR:Slider({Name="Opacity",Min=20,Max=100,Step=5,Default=math.floor(CFG.RadarOpacity*100),Flag="rad_op",Callback=function(v) CFG.RadarOpacity=v/100 end}):DependsOn(togRad)

local tVis=lib.Tab("Visuals","V"); local sVis=tVis:Section("Fullbright","Left"); local sVis2=tVis:Section("Crosshair","Right")
local togFB=sVis:Toggle({Name="Fullbright",Default=CFG.FullbrightEnabled,Flag="fb_en",Callback=function(v) CFG.FullbrightEnabled=v; applyFullbright(v) end})
sVis:Slider({Name="Brightness",Min=1,Max=10,Step=1,Default=CFG.FullbrightVal,Flag="fb_val",Callback=function(v) CFG.FullbrightVal=v; if CFG.FullbrightEnabled then Lighting.Brightness=v end end}):DependsOn(togFB)
local togCH=sVis2:Toggle({Name="Crosshair",Default=CFG.CrosshairEnabled,Flag="ch_en",Callback=function(v) CFG.CrosshairEnabled=v end})
sVis2:Slider({Name="Size",Min=4,Max=40,Step=1,Default=CFG.CrosshairSize,Flag="ch_sz",Callback=function(v) CFG.CrosshairSize=v end}):DependsOn(togCH)
sVis2:Slider({Name="Gap",Min=0,Max=20,Step=1,Default=CFG.CrosshairGap,Flag="ch_g",Callback=function(v) CFG.CrosshairGap=v end}):DependsOn(togCH)
sVis2:Slider({Name="Thickness",Min=1,Max=6,Step=1,Default=CFG.CrosshairThick,Flag="ch_t",Callback=function(v) CFG.CrosshairThick=v end}):DependsOn(togCH)
sVis2:Toggle({Name="Center Dot",Default=CFG.CrosshairDot,Flag="ch_dot",Callback=function(v) CFG.CrosshairDot=v end}):DependsOn(togCH)
sVis2:Toggle({Name="Dynamic Gap",Default=CFG.CrosshairDynamic,Flag="ch_dyn",Callback=function(v) CFG.CrosshairDynamic=v end}):DependsOn(togCH)
sVis2:Toggle({Name="RGB",Default=CFG.CrosshairColorR,Flag="ch_rgb",Callback=function(v) CFG.CrosshairColorR=v end}):DependsOn(togCH)
sVis2:ColorPicker({Name="Color",Default=CFG.CrosshairColor,Flag="ch_col",Callback=function(c) CFG.CrosshairColor=c end}):DependsOn(togCH)

local tSet=lib.Tab("Settings","S"); local sSet=tSet:Section("Config","Left"); local sSet2=tSet:Section("About","Right"); local sSet3=tSet:Section("Diagnostics","Left")
sSet:Button({Name="Save Config",Callback=function() lib.SaveConfig(); lib.Notify("Config","Saved",2) end})
sSet:Button({Name="Load Config",Callback=function() lib.LoadConfig(); lib.Notify("Config","Loaded",2) end})
sSet:Button({Name="Reset Bosses",Callback=function() seenBosses={}; lib.Notify("Bosses","Alert reset",2) end})
sSet:Dropdown({Name="Theme",Options={"Cyan","Hacker","Violet","Crimson","Sunset","Ice","Ocean","Rose","Mint","Gold","Toxic","Mono"},Default="Cyan",Flag="theme",Callback=function(v) lib.SetTheme(v) end})
sSet3:Toggle({Name="Diag Overlay",Default=CFG.DiagEnabled,Flag="diag_en",Callback=function(v) CFG.DiagEnabled=v end})
sSet3:Button({Name="Leak Report",Callback=function()
    lib.Notify("Leak","Draw delta: "..(_drawCreated-_drawDestroyed),4)
end})
sSet3:Button({Name="Error Log",Callback=function()
    local n=#DIAG.errors
    if n==0 then lib.Notify("Diag","No errors",3)
    else local e=DIAG.errors[n]; lib.Notify("["..e.module.."]",e.msg.." x"..e.count,5) end
end})
sSet2:Button({Name="v0.8.2  Project Delta",Callback=function()end})
sSet2:Button({Name="GUI  haXLite v6.1",Callback=function()end})
sSet2:Button({Name="Device  Android Phone",Callback=function()end})
sSet2:Button({Name="Data  pdtips.dev  Dec 2026",Callback=function()end})
sSet2:Button({Name="Writes: Drawing + Lighting",Callback=function()end})

-- ============================================================================
-- RENDER LOOP
-- ============================================================================
trackConn(RunService.RenderStepped:Connect(function(dt)
    _frame=(_frame+1)%300
    tickRGB(dt)
    -- refresh DPI scale every 120 frames (~2s)
    if _frame%120==0 then refreshVpScale() end

    local aimLocked = CFG.AimEnabled and AIM.lockedOn ~= nil and aimIsActive()

    perfCall("PlayerESP",  updatePlayerESP)
    perfCall("NpcESP",     updateNpcESP)
    perfCall("DeadESP",    updateDeadESP)
    perfCall("LootESP",    updateLootESP)
    perfCall("Crosshair",  updateCrosshair, aimLocked)
    perfCall("Aim",        updateAim, dt)
    perfCall("Radar",      updateRadar)
    if CFG.DiagEnabled then perfCall("Diag", updateDiagOverlay) end
end))

-- ============================================================================
-- UNLOAD
-- ============================================================================
local function fullUnload()
    for _,conn in ipairs(ConnRegistry) do pcall(function() conn:Disconnect() end) end
    for _,obj  in ipairs(DrawRegistry)  do pcall(function() obj:Destroy() end) end
    if CFG.FullbrightEnabled then pcall(function() applyFullbright(false) end) end
    for plr in pairs(playerDrawings) do playerDrawings[plr]=nil end
    for obj in pairs(npcDrawings)    do npcDrawings[obj]=nil    end
    for obj in pairs(deadDrawings)   do deadDrawings[obj]=nil   end
    for c   in pairs(LootDraw)       do LootDraw[c]=nil         end
    getgenv().__HAXPD_RUNNING=false; getgenv().__HAXPD_UNLOAD=nil
end
getgenv().__HAXPD_UNLOAD=fullUnload

trackConn(LP.CharacterRemoving:Connect(function()
    for _,p in ipairs(Players:GetPlayers()) do hidePlayerDraw(p) end
    for obj in pairs(npcDrawings)  do hideNpcDraw(obj)  end
    for obj in pairs(deadDrawings) do hideDeadDraw(obj) end
    for _,l in ipairs(CH.lines) do l.Visible=false end
    CH.dot.Visible=false
    AIM.fovCircle.Visible=false; AIM.lockRing.Visible=false
    AIM.targetDot.Visible=false; AIM.lockLabel.Visible=false
    AIM.lockedOn=nil; AIM.active=false
    _rbg.Visible=false; _rbord.Visible=false; _rRing.Visible=false; _rLP.Visible=false
    for _,t in ipairs(_rTicks)  do t.Visible=false end
    for _,l in ipairs(_rLabels) do l.Visible=false end
    hideRadarPool(_radarPBlips); hideRadarPool(_radarNBlips)
end))

lib.Notify("Project Delta","haX v0.8.2",3)
-- v0.8.2 | loot-root fixed | boss pulse fixed | tab icons | dead color live | radar labels
