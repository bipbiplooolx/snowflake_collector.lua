-- Snowflake Collector v2 | Bee Swarm Simulator
-- Collects ONLY Snowflake tokens. In-game menu, settings are saved between launches.
-- No remotes, no external code, no stat changes.

if not game:IsLoaded() then game.Loaded:Wait() end

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local StarterGui       = game:GetService("StarterGui")

local SNOWFLAKE_TEXTURE = "6087969886"
local FOLDER = "SnowflakeCollector"
local FILE   = FOLDER .. "/config.json"

-- stop the previous instance if the script is executed twice
local env = (getgenv and getgenv()) or _G
if env.SnowflakeCollector then
    pcall(env.SnowflakeCollector.Destroy)
end

local player       = Players.LocalPlayer
local collectibles = workspace:WaitForChild("Collectibles", 15)
if not collectibles then
    warn("[Snowflakes] workspace.Collectibles not found - are you in Bee Swarm Simulator?")
    return
end

----------------------------------------------------------------
-- Settings (saved to workspace/SnowflakeCollector/config.json)
----------------------------------------------------------------
local DEFAULTS = {
    method      = "Walk",         -- "Walk" or "Teleport"
    radius      = 120,            -- search radius in studs
    timeout     = 4,              -- seconds to reach one token
    stayInField = true,           -- collect only inside the field you stand on
    autoStart   = false,          -- start collecting right after launch
    collectKey  = "K",            -- toggles collecting
    menuKey     = "RightControl", -- shows / hides the menu
    language    = "ru",           -- "ru" or "en"
    extraIds    = "",             -- extra decal ids treated as snowflakes
    debug       = false,
    posX        = 40,
    posY        = 120,
}

local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local cfg = {}
for k, v in pairs(DEFAULTS) do cfg[k] = v end

local function loadConfig()
    if not canFS then return end
    local ok, data = pcall(function()
        if isfile(FILE) then
            return HttpService:JSONDecode(readfile(FILE))
        end
    end)
    if ok and type(data) == "table" then
        for k, default in pairs(DEFAULTS) do
            if type(data[k]) == type(default) then
                cfg[k] = data[k]
            end
        end
    end
    if cfg.method ~= "Walk" and cfg.method ~= "Teleport" then cfg.method = "Walk" end
    if cfg.language ~= "en" and cfg.language ~= "ru" then cfg.language = "en" end
    cfg.radius  = math.clamp(cfg.radius, 40, 300)
    cfg.timeout = math.clamp(cfg.timeout, 2, 10)
end

local function saveConfig()
    if not canFS then return end
    pcall(function()
        if makefolder and isfolder and not isfolder(FOLDER) then
            makefolder(FOLDER)
        end
        writefile(FILE, HttpService:JSONEncode(cfg))
    end)
end

local saveStamp = 0
local function saveSoon()
    saveStamp = saveStamp + 1
    local mine = saveStamp
    task.delay(0.6, function()
        if mine == saveStamp then saveConfig() end
    end)
end

loadConfig()

----------------------------------------------------------------
-- Localization
----------------------------------------------------------------
local STR = {
    en = {
        tab_main = "Main", tab_settings = "Settings", tab_about = "About",
        start = "START COLLECTING", stop = "STOP COLLECTING",
        status = "Status",
        st_idle = "paused", st_searching = "searching...", st_collecting = "collecting", st_dead = "waiting for character",
        stat_collected = "Collected", stat_time = "Active time", stat_rate = "Per minute", stat_nearby = "In range",
        reset_stats = "Reset statistics",
        set_method = "Collect method", m_walk = "Walk", m_tp = "Teleport",
        set_radius = "Search radius", set_timeout = "Time per token",
        unit_studs = " st", unit_sec = " s",
        set_field = "Stay inside current field", set_auto = "Auto-start on launch",
        set_ckey = "Collect hotkey", set_mkey = "Menu hotkey", press_key = "Press a key...",
        set_extra = "Extra texture IDs (comma separated)",
        set_debug = "Debug output (F9 console)",
        set_lang = "Language", lang_en = "English", lang_ru = "Russian",
        set_reset = "Reset settings to default",
        about_1 = "Collects only Snowflake tokens from Workspace.Collectibles. It does not touch other tokens, remotes or character stats.",
        about_2 = "Hotkeys: collect - %s, menu - %s. Drag the title bar to move the window.",
        save_ok = "Settings are saved automatically to workspace/SnowflakeCollector/config.json",
        save_no = "Your executor has no file API, so settings cannot be saved between launches.",
        warn = "Use only where scripts are allowed. All risks are yours.",
        unload = "Unload script",
        hint = "Menu key:",
    },
    ru = {
        tab_main = "Главная", tab_settings = "Настройки", tab_about = "О скрипте",
        start = "НАЧАТЬ СБОР", stop = "ОСТАНОВИТЬ СБОР",
        status = "Статус",
        st_idle = "пауза", st_searching = "поиск снежинок...", st_collecting = "собираю", st_dead = "ожидание персонажа",
        stat_collected = "Собрано", stat_time = "Время работы", stat_rate = "В минуту", stat_nearby = "В радиусе",
        reset_stats = "Сбросить статистику",
        set_method = "Способ сбора", m_walk = "Ходьба", m_tp = "Телепорт",
        set_radius = "Радиус поиска", set_timeout = "Время на токен",
        unit_studs = " ст.", unit_sec = " с",
        set_field = "Не выходить за поле", set_auto = "Автозапуск при загрузке",
        set_ckey = "Клавиша сбора", set_mkey = "Клавиша меню", press_key = "Нажмите клавишу...",
        set_extra = "Доп. ID текстур (через запятую)",
        set_debug = "Отладка (консоль F9)",
        set_lang = "Язык", lang_en = "English", lang_ru = "Русский",
        set_reset = "Сбросить настройки",
        about_1 = "Собирает только снежинки (Snowflake) из Workspace.Collectibles. Не трогает другие токены, Remote-события и параметры персонажа.",
        about_2 = "Горячие клавиши: сбор - %s, меню - %s. Окно можно перетаскивать за заголовок.",
        save_ok = "Настройки сохраняются автоматически в workspace/SnowflakeCollector/config.json",
        save_no = "Ваш экзекьютор не поддерживает работу с файлами, поэтому настройки не сохранятся между запусками.",
        warn = "Используйте только там, где скрипты разрешены. Все риски на вас.",
        unload = "Выгрузить скрипт",
        hint = "Клавиша меню:",
    },
}

local function T(key)
    local set = STR[cfg.language] or STR.en
    return set[key] or STR.en[key] or key
end

----------------------------------------------------------------
-- State, helpers
----------------------------------------------------------------
local state = {
    enabled    = cfg.autoStart,
    alive      = true,
    collected  = 0,
    activeTime = 0,
    nearby     = 0,
    status     = "idle",
}

local blacklist   = setmetatable({}, { __mode = "k" })
local connections = {}
local binds       = {}
local listening   = nil -- name of the hotkey that is being rebound

local function connect(signal, fn)
    local c = signal:Connect(fn)
    connections[#connections + 1] = c
    return c
end

local function bind(fn)
    binds[#binds + 1] = fn
    pcall(fn)
end

local function refreshUI()
    for _, fn in ipairs(binds) do
        local ok, err = pcall(fn)
        if not ok and cfg.debug then warn("[Snowflakes] UI error:", err) end
    end
end

local function dbg(...)
    if cfg.debug then print("[Snowflakes]", ...) end
end

local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = title, Text = text, Duration = 5 })
    end)
end

local function toggleCollect()
    state.enabled = not state.enabled
    if not state.enabled then state.status = "idle" end
    refreshUI()
end

local function formatTime(sec)
    sec = math.floor(sec)
    return string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
end

----------------------------------------------------------------
-- Snowflake detection
----------------------------------------------------------------
local textureIds = {}
local function rebuildTextureIds()
    textureIds = { [SNOWFLAKE_TEXTURE] = true }
    for id in string.gmatch(cfg.extraIds, "%d+") do
        textureIds[id] = true
    end
end
rebuildTextureIds()

local function isSnowflake(part)
    if not part:IsA("BasePart") or part.Transparency ~= 0 then
        return false
    end
    for _, child in ipairs(part:GetChildren()) do
        if child:IsA("Decal") then
            local id = string.match(child.Texture, "%d+")
            if id and textureIds[id] then
                return true
            end
        end
    end
    return false
end

local function isAlive(token)
    return token.Parent == collectibles and token.Transparency == 0
end

local function getCharacter()
    local char = player.Character
    if not char then return end
    local hum  = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then
        return hum, root
    end
end

local flowerZones = workspace:FindFirstChild("FlowerZones")

local function zoneContains(zone, pos, margin)
    local rel  = zone.CFrame:PointToObjectSpace(pos)
    local half = zone.Size / 2
    return math.abs(rel.X) <= half.X + margin
        and math.abs(rel.Z) <= half.Z + margin
        and math.abs(rel.Y) <= half.Y + 80
end

local function currentZone(pos)
    if not flowerZones then return nil end
    for _, zone in ipairs(flowerZones:GetChildren()) do
        if zone:IsA("BasePart") and zoneContains(zone, pos, 6) then
            return zone
        end
    end
    return nil
end

local function findNearest(root)
    local zone = cfg.stayInField and currentZone(root.Position) or nil
    local best, bestDist = nil, cfg.radius
    local now = os.clock()
    for _, part in ipairs(collectibles:GetChildren()) do
        if (blacklist[part] or 0) < now and isSnowflake(part) then
            local pos = part.Position
            if not zone or zoneContains(zone, pos, 4) then
                local dist = (pos - root.Position).Magnitude
                if dist <= bestDist then
                    best, bestDist = part, dist
                end
            end
        end
    end
    return best
end

local function countNearby(root)
    local n = 0
    for _, part in ipairs(collectibles:GetChildren()) do
        if isSnowflake(part) and (part.Position - root.Position).Magnitude <= cfg.radius then
            n = n + 1
        end
    end
    return n
end

local function debugScan(root)
    for _, part in ipairs(collectibles:GetChildren()) do
        if part:IsA("BasePart") and (part.Position - root.Position).Magnitude < 60 then
            for _, child in ipairs(part:GetChildren()) do
                if child:IsA("Decal") then
                    print("[Snowflakes] token:", part.Name, child.Texture, "Transparency =", part.Transparency)
                end
            end
        end
    end
end

----------------------------------------------------------------
-- UI toolkit
----------------------------------------------------------------
local C = {
    bg      = Color3.fromRGB(10, 18, 36),
    panel   = Color3.fromRGB(18, 31, 58),
    panel2  = Color3.fromRGB(25, 42, 76),
    accent  = Color3.fromRGB(56, 189, 248),
    accent2 = Color3.fromRGB(99, 102, 241),
    go      = Color3.fromRGB(16, 150, 110),
    text    = Color3.fromRGB(226, 240, 255),
    muted   = Color3.fromRGB(130, 152, 184),
    ok      = Color3.fromRGB(52, 211, 153),
    bad     = Color3.fromRGB(220, 70, 90),
    white   = Color3.new(1, 1, 1),
}

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

local function round(inst, r)
    new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, inst)
end

local function label(parent, props)
    local p = {
        BackgroundTransparency = 1,
        Font = Enum.Font.SourceSansSemibold,
        TextSize = 16,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "",
    }
    for k, v in pairs(props or {}) do p[k] = v end
    return new("TextLabel", p, parent)
end

local orders = setmetatable({}, { __mode = "k" })
local function nextOrder(parent)
    orders[parent] = (orders[parent] or 0) + 1
    return orders[parent]
end

local function row(parent, height)
    local f = new("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(parent),
    }, parent)
    round(f, 8)
    return f
end

local function isPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

----------------------------------------------------------------
-- Window
----------------------------------------------------------------
local W, H = 350, 450

local gui = new("ScreenGui", {
    Name = "SnowflakeCollector",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
})
local parented = pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not parented or not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
local startX = math.clamp(cfg.posX, 0, math.max(viewport.X - 120, 0))
local startY = math.clamp(cfg.posY, 0, math.max(viewport.Y - 60, 0))

local window = new("Frame", {
    Name = "Window",
    Size = UDim2.fromOffset(W, H),
    Position = UDim2.fromOffset(startX, startY),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    Active = true,
}, gui)
round(window, 12)
new("UIStroke", { Color = C.accent, Thickness = 1, Transparency = 0.65, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, window)

-- title bar
local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Active = true }, window)
local dot = new("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(14, 15), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, titleBar)
round(dot, 5)
label(titleBar, {
    Size = UDim2.new(1, -160, 1, 0),
    Position = UDim2.fromOffset(32, 0),
    Font = Enum.Font.SourceSansBold,
    TextSize = 18,
    Text = "Snowflake Collector",
})
new("Frame", {
    Size = UDim2.new(1, -24, 0, 1),
    Position = UDim2.fromOffset(12, 40),
    BackgroundColor3 = C.accent2,
    BackgroundTransparency = 0.6,
    BorderSizePixel = 0,
}, window)

local function titleButton(text, xOffset, width)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(width, 26),
        Position = UDim2.new(1, xOffset, 0.5, -13),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Font = Enum.Font.SourceSansBold,
        TextSize = 16,
        TextColor3 = C.text,
        Text = text,
        AutoButtonColor = true,
    }, titleBar)
    round(b, 6)
    return b
end

local langBtn  = titleButton("", -112, 38)
local minBtn   = titleButton("-", -68, 28)
local closeBtn = titleButton("x", -36, 28)
bind(function() langBtn.Text = string.upper(cfg.language) end)

-- body
local body = new("Frame", { Size = UDim2.new(1, 0, 1, -42), Position = UDim2.fromOffset(0, 42), BackgroundTransparency = 1 }, window)
local tabBar = new("Frame", { Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 4), BackgroundTransparency = 1 }, body)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)
local content = new("Frame", { Size = UDim2.new(1, 0, 1, -40), Position = UDim2.fromOffset(0, 40), BackgroundTransparency = 1 }, body)

local pages, tabButtons = {}, {}
local currentTab = "main"

local function makePage(name)
    local sf = new("ScrollingFrame", {
        Size = UDim2.new(1, -16, 1, -10),
        Position = UDim2.fromOffset(8, 2),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.accent,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, content)
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
    new("UIPadding", { PaddingRight = UDim.new(0, 8) }, sf)
    pages[name] = sf
    return sf
end

local function makeTab(name, textKey, order)
    local b = new("TextButton", {
        Size = UDim2.new(1 / 3, -3, 1, 0),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Font = Enum.Font.SourceSansBold,
        TextSize = 16,
        Text = "",
        LayoutOrder = order,
        AutoButtonColor = false,
    }, tabBar)
    round(b, 8)
    tabButtons[name] = b
    connect(b.MouseButton1Click, function()
        currentTab = name
        refreshUI()
    end)
    bind(function()
        b.Text = T(textKey)
        local active = currentTab == name
        b.BackgroundColor3 = active and C.panel2 or C.panel
        b.TextColor3 = active and C.accent or C.muted
        pages[name].Visible = active
    end)
end

local pm = makePage("main")
local ps = makePage("settings")
local pa = makePage("about")
makeTab("main", "tab_main", 1)
makeTab("settings", "tab_settings", 2)
makeTab("about", "tab_about", 3)

----------------------------------------------------------------
-- Widgets
----------------------------------------------------------------
local function addButton(page, textKey, color, onClick, height)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, height or 34),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        Font = Enum.Font.SourceSansBold,
        TextSize = 16,
        TextColor3 = C.white,
        LayoutOrder = nextOrder(page),
        Text = "",
    }, page)
    round(b, 8)
    bind(function() b.Text = T(textKey) end)
    connect(b.MouseButton1Click, onClick)
    return b
end

local function addToggle(page, textKey, key, onChange)
    local r = row(page, 38)
    local lbl = label(r, { Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(12, 0) })
    local sw = new("Frame", { Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -52, 0.5, -10), BackgroundColor3 = C.panel2, BorderSizePixel = 0 }, r)
    round(sw, 10)
    local knob = new("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = C.white, BorderSizePixel = 0 }, sw)
    round(knob, 8)
    local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, r)
    bind(function()
        lbl.Text = T(textKey)
        local on = cfg[key]
        sw.BackgroundColor3 = on and C.accent or C.panel2
        knob.Position = on and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)
    end)
    connect(hit.MouseButton1Click, function()
        cfg[key] = not cfg[key]
        saveSoon()
        if onChange then onChange() end
        refreshUI()
    end)
end

local function addSlider(page, textKey, key, min, max, step, unitKey)
    local r = row(page, 54)
    local lbl = label(r, { Size = UDim2.new(1, -100, 0, 22), Position = UDim2.fromOffset(12, 4) })
    local val = label(r, { Size = UDim2.fromOffset(80, 22), Position = UDim2.new(1, -92, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.accent })
    local hit = new("TextButton", { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 28), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, r)
    local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0.5, -3), BackgroundColor3 = C.panel2, BorderSizePixel = 0 }, hit)
    round(bar, 3)
    local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, bar)
    round(fill, 3)
    local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = C.white, BorderSizePixel = 0 }, bar)
    round(knob, 7)

    bind(function()
        lbl.Text = T(textKey)
        val.Text = tostring(cfg[key]) .. T(unitKey)
        local a = (cfg[key] - min) / (max - min)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
    end)

    local sliding = false
    local function setFromX(x)
        local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local v = min + a * (max - min)
        v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
        if v ~= cfg[key] then
            cfg[key] = v
            saveSoon()
            refreshUI()
        end
    end
    connect(hit.InputBegan, function(input)
        if isPointer(input) then
            sliding = true
            setFromX(input.Position.X)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if sliding and isMove(input) then
            setFromX(input.Position.X)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if sliding and isPointer(input) then
            sliding = false
        end
    end)
end

local function addSegment(page, textKey, key, options, onChange)
    local r = row(page, 62)
    local lbl = label(r, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 4) })
    local holder = new("Frame", { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 30), BackgroundTransparency = 1 }, r)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
    local n = #options
    local buttons = {}
    for i, opt in ipairs(options) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / n, -math.floor(6 * (n - 1) / n), 1, 0),
            BorderSizePixel = 0,
            Font = Enum.Font.SourceSansBold,
            TextSize = 15,
            Text = "",
            LayoutOrder = i,
            AutoButtonColor = false,
        }, holder)
        round(b, 6)
        buttons[i] = b
        connect(b.MouseButton1Click, function()
            cfg[key] = opt.value
            saveSoon()
            if onChange then onChange() end
            refreshUI()
        end)
    end
    bind(function()
        lbl.Text = T(textKey)
        for i, opt in ipairs(options) do
            local active = cfg[key] == opt.value
            buttons[i].Text = T(opt.key)
            buttons[i].BackgroundColor3 = active and C.accent or C.panel2
            buttons[i].TextColor3 = active and Color3.fromRGB(4, 17, 31) or C.text
        end
    end)
end

local function addKeybind(page, textKey, key)
    local r = row(page, 38)
    local lbl = label(r, { Size = UDim2.new(1, -140, 1, 0), Position = UDim2.fromOffset(12, 0) })
    local btn = new("TextButton", {
        Size = UDim2.fromOffset(112, 26),
        Position = UDim2.new(1, -124, 0.5, -13),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        Font = Enum.Font.SourceSansBold,
        TextSize = 15,
        TextColor3 = C.accent,
        Text = "",
        AutoButtonColor = false,
    }, r)
    round(btn, 6)
    bind(function()
        lbl.Text = T(textKey)
        btn.Text = (listening == key) and T("press_key") or cfg[key]
    end)
    connect(btn.MouseButton1Click, function()
        listening = key
        refreshUI()
    end)
end

local function addTextBox(page, textKey, key, onChange)
    local r = row(page, 60)
    local lbl = label(r, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 4) })
    local box = new("TextBox", {
        Size = UDim2.new(1, -24, 0, 26),
        Position = UDim2.fromOffset(12, 28),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        TextColor3 = C.text,
        PlaceholderColor3 = C.muted,
        PlaceholderText = "1234567890, 9876543210",
        Text = cfg[key],
        ClearTextOnFocus = false,
        Font = Enum.Font.SourceSans,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, r)
    round(box, 6)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
    bind(function()
        lbl.Text = T(textKey)
        if not box:IsFocused() then box.Text = cfg[key] end
    end)
    connect(box.FocusLost, function()
        cfg[key] = box.Text
        saveSoon()
        if onChange then onChange() end
    end)
end

local function addInfo(page, getText, getColor)
    local l = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        TextWrapped = true,
        Font = Enum.Font.SourceSans,
        TextSize = 15,
        TextColor3 = C.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = nextOrder(page),
        Text = "",
    }, page)
    round(l, 8)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }, l)
    bind(function()
        l.Text = getText()
        l.TextColor3 = getColor and getColor() or C.muted
    end)
end

----------------------------------------------------------------
-- Page: Main
----------------------------------------------------------------
do
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 46),
        BorderSizePixel = 0,
        Font = Enum.Font.SourceSansBold,
        TextSize = 18,
        TextColor3 = C.white,
        LayoutOrder = nextOrder(pm),
        Text = "",
    }, pm)
    round(b, 10)
    bind(function()
        b.Text = state.enabled and T("stop") or T("start")
        b.BackgroundColor3 = state.enabled and C.bad or C.go
    end)
    connect(b.MouseButton1Click, toggleCollect)

    local r = row(pm, 30)
    local l = label(r, { Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0) })
    bind(function()
        l.Text = T("status") .. ": " .. T("st_" .. state.status)
        if state.status == "collecting" then
            l.TextColor3 = C.ok
        elseif state.status == "idle" then
            l.TextColor3 = C.muted
        else
            l.TextColor3 = C.accent
        end
    end)

    local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1, LayoutOrder = nextOrder(pm) }, pm)
    new("UIGridLayout", {
        CellSize = UDim2.new(0.5, -3, 0, 52),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local function statCard(order, textKey, valueFn)
        local card = new("Frame", { BackgroundColor3 = C.panel, BorderSizePixel = 0, LayoutOrder = order }, grid)
        round(card, 8)
        local l1 = label(card, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 6), TextSize = 14, TextColor3 = C.muted })
        local v1 = label(card, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 22), TextSize = 22, Font = Enum.Font.SourceSansBold, TextColor3 = C.accent })
        bind(function()
            l1.Text = T(textKey)
            v1.Text = valueFn()
        end)
    end
    statCard(1, "stat_collected", function() return tostring(state.collected) end)
    statCard(2, "stat_time", function() return formatTime(state.activeTime) end)
    statCard(3, "stat_rate", function()
        if state.activeTime < 5 then return "0.0" end
        return string.format("%.1f", state.collected / (state.activeTime / 60))
    end)
    statCard(4, "stat_nearby", function() return tostring(state.nearby) end)

    addButton(pm, "reset_stats", C.panel2, function()
        state.collected = 0
        state.activeTime = 0
        refreshUI()
    end)
end

----------------------------------------------------------------
-- Page: Settings
----------------------------------------------------------------
addSegment(ps, "set_method", "method", {
    { value = "Walk",     key = "m_walk" },
    { value = "Teleport", key = "m_tp" },
})
addSlider(ps, "set_radius", "radius", 40, 300, 10, "unit_studs")
addSlider(ps, "set_timeout", "timeout", 2, 10, 1, "unit_sec")
addToggle(ps, "set_field", "stayInField")
addToggle(ps, "set_auto", "autoStart")
addKeybind(ps, "set_ckey", "collectKey")
addKeybind(ps, "set_mkey", "menuKey")
addSegment(ps, "set_lang", "language", {
    { value = "ru", key = "lang_ru" },
    { value = "en", key = "lang_en" },
})
addTextBox(ps, "set_extra", "extraIds", rebuildTextureIds)
addToggle(ps, "set_debug", "debug")
addButton(ps, "set_reset", C.panel2, function()
    for k, v in pairs(DEFAULTS) do
        if k ~= "posX" and k ~= "posY" and k ~= "language" then
            cfg[k] = v
        end
    end
    rebuildTextureIds()
    saveSoon()
    refreshUI()
end)

----------------------------------------------------------------
-- Page: About
----------------------------------------------------------------
addInfo(pa, function() return T("about_1") end)
addInfo(pa, function() return string.format(T("about_2"), cfg.collectKey, cfg.menuKey) end)
addInfo(pa, function() return canFS and T("save_ok") or T("save_no") end, function()
    return canFS and C.muted or Color3.fromRGB(244, 190, 100)
end)
addInfo(pa, function() return T("warn") end, function() return Color3.fromRGB(244, 163, 173) end)

local destroy -- defined below
addButton(pa, "unload", C.bad, function() destroy() end)

----------------------------------------------------------------
-- Window behaviour: drag, minimize, close, hotkeys
----------------------------------------------------------------
local dragging, dragStart, startPos = false, nil, nil

connect(titleBar.InputBegan, function(input)
    if isPointer(input) then
        dragging  = true
        dragStart = input.Position
        startPos  = window.Position
    end
end)
connect(UserInputService.InputChanged, function(input)
    if dragging and isMove(input) then
        local d = input.Position - dragStart
        window.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
    end
end)
connect(UserInputService.InputEnded, function(input)
    if dragging and isPointer(input) then
        dragging = false
        cfg.posX = window.Position.X.Offset
        cfg.posY = window.Position.Y.Offset
        saveSoon()
    end
end)

local minimized = false
connect(minBtn.MouseButton1Click, function()
    minimized = not minimized
    body.Visible = not minimized
    window.Size = minimized and UDim2.fromOffset(W, 42) or UDim2.fromOffset(W, H)
end)

connect(closeBtn.MouseButton1Click, function()
    window.Visible = false
    notify("Snowflake Collector", T("hint") .. " " .. cfg.menuKey)
end)

connect(langBtn.MouseButton1Click, function()
    cfg.language = (cfg.language == "ru") and "en" or "ru"
    saveSoon()
    refreshUI()
end)

connect(UserInputService.InputBegan, function(input, processed)
    if listening then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            if input.KeyCode ~= Enum.KeyCode.Escape then
                cfg[listening] = input.KeyCode.Name
                saveSoon()
            end
            listening = nil
            refreshUI()
        end
        return
    end
    if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    local name = input.KeyCode.Name
    if name == cfg.collectKey then
        toggleCollect()
    elseif name == cfg.menuKey then
        window.Visible = not window.Visible
    end
end)

----------------------------------------------------------------
-- Collecting
----------------------------------------------------------------
local function collect(token, hum, root)
    local startedAt = os.clock()
    local lastDist = math.huge

    if cfg.method == "Teleport" then
        lastDist = 3
        root.CFrame = CFrame.new(token.Position + Vector3.new(0, 3, 0))
        task.wait(0.15)
    else
        while state.alive and state.enabled and isAlive(token)
            and os.clock() - startedAt < cfg.timeout do
            if hum.Health <= 0 then return end

            local pos = token.Position
            lastDist = (pos - root.Position).Magnitude
            hum:MoveTo(pos)

            -- token is still falling above us: jump for it
            local flat = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z).Magnitude
            if flat < 6 and pos.Y - root.Position.Y > 3 then
                hum.Jump = true
            end
            task.wait(0.05)
        end
    end

    if not isAlive(token) then
        if lastDist < 15 then
            state.collected = state.collected + 1
            dbg("collected, total:", state.collected)
        end
    elseif state.enabled then
        blacklist[token] = os.clock() + 8 -- could not reach it, skip for a while
        dbg("skipped unreachable token")
    end
end

task.spawn(function()
    local lastDebug = 0
    while state.alive do
        if state.enabled then
            local hum, root = getCharacter()
            if hum then
                if cfg.debug and os.clock() - lastDebug > 3 then
                    lastDebug = os.clock()
                    debugScan(root)
                end

                local token = findNearest(root)
                if token then
                    state.status = "collecting"
                    collect(token, hum, root)
                    task.wait()
                else
                    state.status = "searching"
                    task.wait(0.15)
                end
            else
                state.status = "dead"
                task.wait(1)
            end
        else
            state.status = "idle"
            task.wait(0.25)
        end
    end
end)

-- statistics + UI refresh
task.spawn(function()
    local last = os.clock()
    while state.alive do
        task.wait(0.5)
        local now = os.clock()
        if state.enabled then
            state.activeTime = state.activeTime + (now - last)
        end
        last = now

        local _, root = getCharacter()
        state.nearby = root and countNearby(root) or 0
        if window.Visible then refreshUI() end
    end
end)

----------------------------------------------------------------
-- Unload
----------------------------------------------------------------
destroy = function()
    state.alive = false
    saveConfig()
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    gui:Destroy()
    if env.SnowflakeCollector and env.SnowflakeCollector.State == state then
        env.SnowflakeCollector = nil
    end
end

env.SnowflakeCollector = { Destroy = destroy, State = state, Config = cfg }

refreshUI()
notify("Snowflake Collector", T("hint") .. " " .. cfg.menuKey)
print("[Snowflakes] loaded. Menu key: " .. cfg.menuKey .. ", collect key: " .. cfg.collectKey)
