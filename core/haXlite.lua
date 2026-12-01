--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — LOADER                                           ║
║  Delta Executor · Android · GitHub module system                 ║
║                                                                  ║
║  Запуск:                                                         ║
║    loadstring(game:HttpGet("RAW_LINK/haXLite_v5_loader.lua"))()  ║
║                                                                  ║
║  Структура репозитория:                                          ║
║    /haXLite_v5_loader.lua   ← этот файл                         ║
║    /core/gui.lua            ← GUI движок                         ║
║    /core/loader.lua         ← система модулей                    ║
║    /modules/aim.lua                                              ║
║    /modules/esp.lua                                              ║
║    /modules/misc.lua                                             ║
║    /modules/settings.lua                                         ║
╚══════════════════════════════════════════════════════════════════╝
]]

-- ═══════════════════════════════════════════════════════════════
-- КОНФИГ — ЗАМЕНИ НА СВОИ RAW-ССЫЛКИ GITHUB
-- ═══════════════════════════════════════════════════════════════
local BASE_URL = "https://raw.githubusercontent.com/haXLoad/haXLite/main/core/haXlite.lua"

local URLS = {
    gui    = BASE_URL .. "/core/gui.lua",
    loader = BASE_URL .. "/core/loader.lua",
}

-- ═══════════════════════════════════════════════════════════════
-- BOOTSTRAP — грузим core и передаём управление loader.lua
-- ═══════════════════════════════════════════════════════════════
local ok, err = xpcall(function()

    -- 1. Грузим GUI движок
    local guiCode = game:HttpGet(URLS.gui)
    local guiLib  = loadstring(guiCode)()
    if not guiLib then error("gui.lua вернул nil") end

    -- 2. Грузим систему загрузки модулей
    local loaderCode = game:HttpGet(URLS.loader)
    local loaderFn   = loadstring(loaderCode)
    if not loaderFn then error("loader.lua: ошибка компиляции") end

    -- 3. Запускаем loader, передаём ему GUI lib и BASE_URL
    loaderFn()(guiLib, BASE_URL)

end, function(e)
    return debug.traceback(tostring(e), 2)
end)

if not ok then
    warn("[haXLite v5] Bootstrap error:\n" .. tostring(err))
    -- Показываем ошибку через простой ScreenGui если GUI не загрузился
    pcall(function()
        local host = (gethui and gethui()) or game:GetService("CoreGui")
        local old = host:FindFirstChild("haXLite_boot_err")
        if old then old:Destroy() end
        local sg = Instance.new("ScreenGui")
        sg.Name = "haXLite_boot_err"
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 1000
        local lbl = Instance.new("TextLabel")
        lbl.AnchorPoint    = Vector2.new(0.5, 0.5)
        lbl.Position       = UDim2.fromScale(0.5, 0.5)
        lbl.Size           = UDim2.fromScale(0.85, 0.5)
        lbl.BackgroundColor3 = Color3.fromRGB(18, 6, 8)
        lbl.BorderSizePixel  = 0
        lbl.TextColor3       = Color3.fromRGB(255, 180, 190)
        lbl.TextSize         = 12
        lbl.Font             = Enum.Font.Code
        lbl.TextWrapped      = true
        lbl.TextXAlignment   = Enum.TextXAlignment.Left
        lbl.TextYAlignment   = Enum.TextYAlignment.Top
        lbl.Text = "[haXLite v5] Bootstrap failed:\n\n" .. string.sub(tostring(err), 1, 800)
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = lbl
        local p = Instance.new("UIPadding")
        p.PaddingLeft = UDim.new(0,14); p.PaddingTop = UDim.new(0,14)
        p.PaddingRight = UDim.new(0,14); p.Parent = lbl
        lbl.Parent = sg
        sg.Parent = host
        task.delay(8, function() pcall(function() sg:Destroy() end) end)
    end)
end
