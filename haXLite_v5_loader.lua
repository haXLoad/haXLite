--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v5.0 — LOADER                                           ║
║  Репо: github.com/haXLoad/haXLite                                ║
║                                                                  ║
║  Запуск на Delta — вставить в executor:                          ║
║  loadstring(game:HttpGet("https://raw.githubusercontent.com/     ║
║    haXLoad/haXLite/main/haXLite_v5_loader.lua"))()               ║
╚══════════════════════════════════════════════════════════════════╝
]]

local BASE_URL = "https://raw.githubusercontent.com/haXLoad/haXLite/main"

local URLS = {
    gui    = BASE_URL .. "/core/haXlite.lua",   -- твой GUI файл
    loader = BASE_URL .. "/core/loader.lua",
}

local ok, err = xpcall(function()

    local guiLib = loadstring(game:HttpGet(URLS.gui))()
    if not guiLib then error("haXlite.lua вернул nil") end

    local loaderFn = loadstring(game:HttpGet(URLS.loader))
    if not loaderFn then error("loader.lua: ошибка компиляции") end

    loaderFn()(guiLib, BASE_URL)

end, function(e)
    return debug.traceback(tostring(e), 2)
end)

if not ok then
    warn("[haXLite v5] Ошибка загрузки:\n" .. tostring(err))
    pcall(function()
        local host = (gethui and gethui()) or game:GetService("CoreGui")
        local old = host:FindFirstChild("haXLite_boot_err")
        if old then old:Destroy() end
        local sg = Instance.new("ScreenGui")
        sg.Name = "haXLite_boot_err"
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 1000
        local lbl = Instance.new("TextLabel")
        lbl.AnchorPoint      = Vector2.new(0.5, 0.5)
        lbl.Position         = UDim2.fromScale(0.5, 0.5)
        lbl.Size             = UDim2.fromScale(0.85, 0.5)
        lbl.BackgroundColor3 = Color3.fromRGB(18, 6, 8)
        lbl.BorderSizePixel  = 0
        lbl.TextColor3       = Color3.fromRGB(255, 180, 190)
        lbl.TextSize         = 12
        lbl.Font             = Enum.Font.Code
        lbl.TextWrapped      = true
        lbl.TextXAlignment   = Enum.TextXAlignment.Left
        lbl.TextYAlignment   = Enum.TextYAlignment.Top
        lbl.Text = "[haXLite v5] Ошибка:\n\n" .. string.sub(tostring(err), 1, 800)
        Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 12)
        local p = Instance.new("UIPadding", lbl)
        p.PaddingLeft = UDim.new(0,14); p.PaddingTop = UDim.new(0,14); p.PaddingRight = UDim.new(0,14)
        lbl.Parent = sg
        sg.Parent = host
        task.delay(10, function() pcall(function() sg:Destroy() end) end)
    end)
end
