-- Snowflake Collector v4 | Bee Swarm Simulator
-- Collects ONLY Snowflake tokens. Sidebar menu, settings are saved between launches.
-- Walking: obstacle sensors + async pathfinding + auto-jump + teleport rescue.
-- No remotes, no external code, no stat changes.

if not game:IsLoaded() then game.Loaded:Wait() end

local Players            = game:GetService("Players")
local UserInputService   = game:GetService("UserInputService")
local HttpService        = game:GetService("HttpService")
local StarterGui         = game:GetService("StarterGui")
local RunService         = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local TweenService       = game:GetService("TweenService")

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
    timeout     = 6,              -- max seconds spent on one token
    stayInField = true,           -- collect only inside the field you stand on
    smartPath   = true,           -- use pathfinding around big walls
    alwaysJump  = false,          -- keep jumping while walking
    unstuckTP   = true,           -- teleport to the token when stuck
    autoStart   = false,          -- start collecting right after launch
    collectKey  = "K",            -- toggles collecting
    menuKey     = "RightControl", -- shows / hides the menu
    language    = "ru",           -- "ru" or "en"
    extraIds    = "",             -- extra decal ids treated as snowflakes
    snow        = true,           -- falling snow inside the menu
    debug       = false,
    posX        = 60,
    posY        = 60,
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
        tab_main = "Home", tab_collect = "Collecting", tab_nav = "Navigation", tab_ui = "Interface", tab_about = "About",
        sub_main = "Statistics and control", sub_collect = "Radius, method and filters",
        sub_nav = "Wall avoidance and anti-stuck", sub_ui = "Language, keys and looks", sub_about = "Information and safety",
        start = "START COLLECTING", stop = "STOP COLLECTING",
        status = "Status",
        st_idle = "paused", st_searching = "searching...", st_collecting = "collecting",
        st_unstuck = "avoiding an obstacle", st_dead = "waiting for character",
        stat_collected = "Collected", stat_time = "Active time", stat_rate = "Per minute", stat_nearby = "In range",
        reset_stats = "Reset statistics",
        act_title = "ACTIVITY", act_empty = "Nothing yet - press start",
        ev_collected = "+1 snowflake", ev_skip = "Token unreachable - skipped",
        ev_tp = "Stuck: teleported to token", ev_path = "Route around wall planned", ev_avoid = "Avoiding obstacle",
        set_method = "Collect method", m_walk = "Walk", m_tp = "Teleport",
        set_radius = "Search radius", set_timeout = "Time per token",
        unit_studs = " st", unit_sec = " s",
        set_field = "Stay inside current field", d_field = "Collect only inside your field",
        set_smart = "Smart wall avoidance", d_smart = "Sensors + pathfinding around walls",
        set_jump = "Always jump while walking", d_jump = "Hop constantly on the move",
        set_tp = "Teleport when stuck", d_tp = "Jump to the token if blocked",
        set_auto = "Auto-start on launch", d_auto = "Start collecting right away",
        set_ckey = "Collect hotkey", set_mkey = "Menu hotkey", press_key = "Press a key...",
        set_extra = "Extra texture IDs (comma separated)",
        set_debug = "Debug output", d_debug = "Print info to the F9 console",
        set_lang = "Language", lang_en = "English", lang_ru = "Russian",
        set_snow = "Snow animation", d_snow = "Falling snow behind the menu",
        set_reset = "Reset settings to default",
        hotkeys = "%s - collect  |  %s - menu",
        welcome = "online",
        about_1 = "Collects only Snowflake tokens from Workspace.Collectibles. It does not touch other tokens, remotes or character stats.",
        about_nav = "Walking uses obstacle sensors to pick a free direction, hops over low obstacles, plans a path around big walls, and teleports to the token if it still cannot move.",
        about_2 = "Hotkeys: collect - %s, menu - %s. Drag the window by its top bar.",
        save_ok = "Settings are saved automatically to workspace/SnowflakeCollector/config.json",
        save_no = "Your executor has no file API, so settings cannot be saved between launches.",
        warn = "Use only where scripts are allowed. All risks are yours.",
        unload = "Unload script",
        hint = "Menu key:",
    },
    ru = {
        tab_main = "Главная", tab_collect = "Сбор", tab_nav = "Навигация", tab_ui = "Интерфейс", tab_about = "О скрипте",
        sub_main = "Статистика и управление", sub_collect = "Радиус, способ и фильтры",
        sub_nav = "Обход стен и защита от застревания", sub_ui = "Язык, клавиши и внешний вид", sub_about = "Информация и безопасность",
        start = "НАЧАТЬ СБОР", stop = "ОСТАНОВИТЬ СБОР",
        status = "Статус",
        st_idle = "пауза", st_searching = "поиск снежинок...", st_collecting = "собираю",
        st_unstuck = "обхожу препятствие", st_dead = "ожидание персонажа",
        stat_collected = "Собрано", stat_time = "Время работы", stat_rate = "В минуту", stat_nearby = "В радиусе",
        reset_stats = "Сбросить статистику",
        act_title = "АКТИВНОСТЬ", act_empty = "Пока пусто - нажмите «Начать сбор»",
        ev_collected = "+1 снежинка", ev_skip = "Токен недоступен - пропуск",
        ev_tp = "Застрял: телепорт к токену", ev_path = "Маршрут в обход стены построен", ev_avoid = "Обхожу препятствие",
        set_method = "Способ сбора", m_walk = "Ходьба", m_tp = "Телепорт",
        set_radius = "Радиус поиска", set_timeout = "Время на токен",
        unit_studs = " ст.", unit_sec = " с",
        set_field = "Не выходить за поле", d_field = "Собирать только внутри текущего поля",
        set_smart = "Умный обход стен", d_smart = "Датчики и поиск пути в обход",
        set_jump = "Всегда прыгать при ходьбе", d_jump = "Постоянно прыгать на ходу",
        set_tp = "Телепорт, если застрял", d_tp = "Мгновенно к токену, если зажало",
        set_auto = "Автозапуск при загрузке", d_auto = "Начать сбор сразу после запуска",
        set_ckey = "Клавиша сбора", set_mkey = "Клавиша меню", press_key = "Нажмите клавишу...",
        set_extra = "Доп. ID текстур (через запятую)",
        set_debug = "Отладка", d_debug = "Выводить данные в консоль F9",
        set_lang = "Язык", lang_en = "English", lang_ru = "Русский",
        set_snow = "Анимация снега", d_snow = "Падающий снег за меню",
        set_reset = "Сбросить настройки",
        hotkeys = "%s - сбор  |  %s - меню",
        welcome = "в сети",
        about_1 = "Собирает только снежинки (Snowflake) из Workspace.Collectibles. Не трогает другие токены, Remote-события и параметры персонажа.",
        about_nav = "Ходьба выбирает свободное направление по датчикам, прыгает через низкие препятствия, строит путь в обход больших стен, а если всё равно зажало, телепортируется к токену.",
        about_2 = "Горячие клавиши: сбор - %s, меню - %s. Окно перетаскивается за верхнюю полосу.",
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
    log        = {},
}

local blacklist     = setmetatable({}, { __mode = "k" })
local connections   = {}
local binds         = {}
local listening     = nil   -- name of the hotkey that is being rebound
local windowVisible = false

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

local function pushLog(key)
    table.insert(state.log, 1, { key = key, t = os.time() })
    while #state.log > 4 do table.remove(state.log) end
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

local function clockText(t)
    local ok, s = pcall(os.date, "%H:%M:%S", t)
    return ok and s or "--:--:--"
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

----------------------------------------------------------------
-- Navigation: obstacle sensors, steering, pathfinding
----------------------------------------------------------------
local UP   = Vector3.new(0, 1, 0)
local ZERO = Vector3.new(0, 0, 0)
local LOOK = 9                       -- how far the sensors look (studs)
local HEIGHTS = { -1.6, 0.6 }        -- knee and hip, relative to HumanoidRootPart

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local respectOK = pcall(function() rayParams.RespectCanCollide = true end)

local function refreshRayFilter()
    local list = { collectibles }
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then list[#list + 1] = p.Character end
    end
    rayParams.FilterDescendantsInstances = list
end

-- Raycast that only reports real walls: non-solid parts and walkable slopes are ignored.
local function wallCast(origin, vec)
    local o, v = origin, vec
    for _ = 1, 4 do
        local hit = workspace:Raycast(o, v, rayParams)
        if not hit then return nil end
        if respectOK or hit.Instance.CanCollide then
            if hit.Normal.Y >= 0.6 then return nil end -- floor / gentle slope
            return hit
        end
        -- executor without RespectCanCollide: skip the non-solid part and keep looking
        local dirU = v.Unit
        local used = (hit.Position - o).Magnitude + 0.1
        if used >= v.Magnitude then return nil end
        o = hit.Position + dirU * 0.1
        v = dirU * (v.Magnitude - used)
    end
    return nil
end

-- Shortest free distance along a flat direction; also the distance at knee height.
local function probe(rpos, dir, maxLen, wide)
    local minD, kneeD = maxLen, maxLen
    local vec  = dir * maxLen
    local offs = { ZERO }
    if wide then
        local side = dir:Cross(UP) * 1.3
        offs[2] = side
        offs[3] = -side
    end
    for hi = 1, 2 do
        local yv = Vector3.new(0, HEIGHTS[hi], 0)
        for _, off in ipairs(offs) do
            local o = rpos + yv + off
            local hit = wallCast(o, vec)
            if hit then
                local d = (hit.Position - o).Magnitude
                if d < minD then minD = d end
                if hi == 1 and d < kneeD then kneeD = d end
            end
        end
    end
    return minD, kneeD
end

local function hasLineOfSight(from, to)
    local vec  = to - from
    local flat = Vector3.new(vec.X, 0, vec.Z)
    if flat.Magnitude < 0.5 then return true end
    local side = flat.Unit:Cross(UP) * 1.3
    local offs = { ZERO, side, -side }
    for _, off in ipairs(offs) do
        if wallCast(from + off, vec) then
            return false
        end
    end
    return true
end

local ANGLES = { 20, -20, 45, -45, 70, -70, 95, -95, 125, -125, 155, -155, 180 }

-- Picks the freest direction closest to the goal. Keeps the side it already chose
-- (commitSide) so the character does not jitter left and right.
local function pickDirection(rpos, gdir, commitSide, committed)
    local bestDir, bestScore, bestSide = gdir, -math.huge, 0
    for _, a in ipairs(ANGLES) do
        local dir  = CFrame.Angles(0, math.rad(a), 0) * gdir
        local free = probe(rpos, dir, LOOK, true)
        local score = free - math.abs(a) / 180 * 4
        if committed and commitSide ~= 0 and ((a > 0) == (commitSide > 0)) then
            score = score + 3
        end
        if score > bestScore then
            bestDir, bestScore = dir, score
            bestSide = (a > 0) and 1 or -1
        end
    end
    return bestDir, bestSide
end

local function groundPoint(pos)
    local hit = workspace:Raycast(pos, Vector3.new(0, -80, 0), rayParams)
    if hit then
        return hit.Position + Vector3.new(0, 3, 0)
    end
    return pos
end

local pathOK = pcall(function() PathfindingService:CreatePath() end)
local pathInFlight = false

-- yields; call it from a separate thread only
local function computePath(from, to)
    local ok, path = pcall(function()
        return PathfindingService:CreatePath({
            AgentRadius     = 2,
            AgentHeight     = 5,
            AgentCanJump    = true,
            AgentCanClimb   = false,
            WaypointSpacing = 5,
        })
    end)
    if not ok or not path then return nil end
    local ok2 = pcall(function()
        path:ComputeAsync(from, groundPoint(to))
    end)
    if ok2 and path.Status == Enum.PathStatus.Success then
        local wps = path:GetWaypoints()
        if #wps >= 2 then return wps end
    end
    return nil
end

----------------------------------------------------------------
-- Choosing a target
----------------------------------------------------------------
local function findNearest(root)
    local zone = cfg.stayInField and currentZone(root.Position) or nil
    local walking = cfg.method == "Walk"
    if walking then refreshRayFilter() end

    local best, bestScore = nil, math.huge
    local now = os.clock()
    for _, part in ipairs(collectibles:GetChildren()) do
        if (blacklist[part] or 0) < now and isSnowflake(part) then
            local pos = part.Position
            if not zone or zoneContains(zone, pos, 4) then
                local dist = (pos - root.Position).Magnitude
                if dist <= cfg.radius then
                    local score = dist
                    -- prefer tokens that are not behind a wall
                    if walking and not hasLineOfSight(root.Position, pos) then
                        score = score + 25
                    end
                    if score < bestScore then
                        best, bestScore = part, score
                    end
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
    bg      = Color3.fromRGB(7, 12, 28),
    bg2     = Color3.fromRGB(20, 40, 88),
    side    = Color3.fromRGB(4, 9, 22),
    panel   = Color3.fromRGB(20, 36, 70),
    panel2  = Color3.fromRGB(32, 54, 95),
    accent  = Color3.fromRGB(56, 189, 248),
    cyan    = Color3.fromRGB(34, 211, 238),
    violet  = Color3.fromRGB(167, 139, 250),
    g1      = Color3.fromRGB(14, 165, 233),
    g2      = Color3.fromRGB(124, 92, 246),
    go1     = Color3.fromRGB(16, 185, 129),
    go2     = Color3.fromRGB(14, 148, 170),
    bad1    = Color3.fromRGB(244, 63, 94),
    bad2    = Color3.fromRGB(190, 38, 110),
    text    = Color3.fromRGB(226, 240, 255),
    muted   = Color3.fromRGB(130, 152, 184),
    ok      = Color3.fromRGB(52, 211, 153),
    warn    = Color3.fromRGB(244, 190, 100),
    danger  = Color3.fromRGB(244, 163, 173),
    snow    = Color3.fromRGB(225, 242, 255),
    white   = Color3.new(1, 1, 1),
    black   = Color3.new(0, 0, 0),
}

local FONT, FONT_M, FONT_B = Enum.Font.SourceSans, Enum.Font.SourceSansSemibold, Enum.Font.SourceSansBold

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

local function round(inst, r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, inst)
end

local function gradient(parent, c1, c2, rot)
    return new("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rot or 0 }, parent)
end

local function stroke(inst, color, transparency, thickness)
    return new("UIStroke", {
        Color = color,
        Transparency = transparency,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, inst)
end

local function label(parent, props)
    local p = {
        BackgroundTransparency = 1,
        Font = FONT_M,
        TextSize = 16,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "",
    }
    for k, v in pairs(props or {}) do p[k] = v end
    return new("TextLabel", p, parent)
end

local function tween(inst, t, props, style, dir)
    local ok, tw = pcall(function()
        return TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    end)
    if ok and tw then
        tw:Play()
        return tw
    end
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
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(parent),
    }, parent)
    round(f, 11)
    stroke(f, C.accent, 0.88, 1)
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

local function hoverScale(btn, big)
    local target = big or 1.03
    local sc = new("UIScale", { Scale = 1 }, btn)
    connect(btn.MouseEnter, function() tween(sc, 0.12, { Scale = target }) end)
    connect(btn.MouseLeave, function() tween(sc, 0.12, { Scale = 1 }) end)
    connect(btn.MouseButton1Down, function() tween(sc, 0.08, { Scale = 0.97 }) end)
    connect(btn.MouseButton1Up, function() tween(sc, 0.1, { Scale = target }) end)
    return sc
end

----------------------------------------------------------------
-- Window
----------------------------------------------------------------
local W, H, SIDE = 620, 420, 176

local isCG  = pcall(function() Instance.new("CanvasGroup"):Destroy() end)
local GROUP = isCG and "CanvasGroup" or "Frame"

local gui = new("ScreenGui", {
    Name = "SnowflakeCollector",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local parented = pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not parented or not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local camera = workspace.CurrentCamera
local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
local fitScale = math.min(1, (vp.X - 16) / W, (vp.Y - 16) / H)
local basePos = UDim2.fromOffset(
    math.clamp(cfg.posX, 0, math.max(vp.X - 140, 0)),
    math.clamp(cfg.posY, 0, math.max(vp.Y - 80, 0))
)

local root = new("Frame", {
    Name = "Root",
    Size = UDim2.fromOffset(W, H),
    Position = basePos,
    BackgroundTransparency = 1,
    Visible = false,
}, gui)
new("UIScale", { Scale = fitScale }, root)

-- soft drop shadow (stacked translucent frames)
for i = 1, 4 do
    local pad = i * 7
    local s = new("Frame", {
        Size = UDim2.new(1, pad * 2, 1, pad * 2),
        Position = UDim2.fromOffset(-pad, -pad + 10),
        BackgroundColor3 = C.black,
        BackgroundTransparency = 0.5 + i * 0.11,
        BorderSizePixel = 0,
        ZIndex = 1,
    }, root)
    round(s, 16 + pad)
end

local win = new(GROUP, {
    Name = "Window",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 2,
}, root)
round(win, 16)
if isCG then win.GroupTransparency = 1 end

local bgFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 1 }, win)
round(bgFrame, 16)
gradient(bgFrame, C.bg2, C.bg, 135)

-- animated gradient border
local border = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 }, root)
round(border, 16)
local borderStroke = stroke(border, C.white, 0.3, 1.5)
local borderGrad = new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.g1),
        ColorSequenceKeypoint.new(0.35, C.g2),
        ColorSequenceKeypoint.new(0.7, C.cyan),
        ColorSequenceKeypoint.new(1, C.g1),
    }),
}, borderStroke)

-- aurora bands
local aurora = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, win)
local bands = {}
local function addBand(c1, c2, rot, peak, speed, phase)
    local f = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BorderSizePixel = 0 }, aurora)
    local g = new("UIGradient", {
        Color = ColorSequence.new(c1, c2),
        Rotation = rot,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.3, 1),
            NumberSequenceKeypoint.new(0.5, peak),
            NumberSequenceKeypoint.new(0.7, 1),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, f)
    bands[#bands + 1] = { g = g, speed = speed, phase = phase }
end
addBand(C.cyan, C.g2, 28, 0.82, 0.35, 0)
addBand(Color3.fromRGB(168, 85, 247), C.g1, -24, 0.88, 0.27, 2)

-- falling snow
local snowLayer = new("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    ZIndex = 3,
}, win)

local flakes = {}
for i = 1, 46 do
    local depth = math.random() -- 0 = far, 1 = close
    local size  = math.floor(2 + depth * 4 + 0.5)
    local inst = new("Frame", {
        Size = UDim2.fromOffset(size, size),
        BackgroundColor3 = C.snow,
        BackgroundTransparency = 0.82 - depth * 0.5,
        BorderSizePixel = 0,
    }, snowLayer)
    round(inst, size)
    flakes[i] = {
        inst  = inst,
        x0    = math.random() * W,
        y     = math.random() * H,
        speed = 10 + depth * 34,
        sway  = 4 + depth * 11,
        freq  = 0.02 + math.random() * 0.03,
        phase = math.random() * 6.28,
    }
end
bind(function() snowLayer.Visible = cfg.snow end)

-- sidebar
local sidebar = new("Frame", {
    Size = UDim2.new(0, SIDE, 1, 0),
    BackgroundColor3 = C.side,
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
    ZIndex = 4,
}, win)
new("Frame", {
    Size = UDim2.new(0, 1, 1, 0),
    Position = UDim2.new(1, 0, 0, 0),
    BackgroundColor3 = C.accent,
    BackgroundTransparency = 0.88,
    BorderSizePixel = 0,
}, sidebar)

local shimmers = {}
local function shimmer(lbl)
    local g = new("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, C.cyan),
            ColorSequenceKeypoint.new(0.3, C.white),
            ColorSequenceKeypoint.new(0.6, C.violet),
            ColorSequenceKeypoint.new(1, C.cyan),
        }),
    }, lbl)
    shimmers[#shimmers + 1] = g
end

local logo = new("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(14, 14), BackgroundColor3 = C.white, BorderSizePixel = 0 }, sidebar)
round(logo, 11)
gradient(logo, C.g1, C.g2, 45)
stroke(logo, C.white, 0.7, 1)
local logoIcon = label(logo, {
    Size = UDim2.fromScale(1, 1),
    Text = "❄",
    TextSize = 22,
    Font = FONT_B,
    TextXAlignment = Enum.TextXAlignment.Center,
})
local brand1 = label(sidebar, { Size = UDim2.new(1, -66, 0, 22), Position = UDim2.fromOffset(60, 13), Font = FONT_B, TextSize = 20, TextColor3 = C.white, Text = "Snowflake" })
shimmer(brand1)
label(sidebar, { Size = UDim2.new(1, -66, 0, 16), Position = UDim2.fromOffset(60, 33), Font = FONT, TextSize = 13, TextColor3 = C.muted, Text = "Collector  v4" })

-- tabs
local pageDefs = {
    { id = "main",    icon = "🏠", key = "tab_main",    sub = "sub_main" },
    { id = "collect", icon = "❄",  key = "tab_collect", sub = "sub_collect" },
    { id = "nav",     icon = "🧭", key = "tab_nav",     sub = "sub_nav" },
    { id = "ui",      icon = "🎨", key = "tab_ui",      sub = "sub_ui" },
    { id = "about",   icon = "ℹ",  key = "tab_about",   sub = "sub_about" },
}
local tabIndex = {}
for i, d in ipairs(pageDefs) do tabIndex[d.id] = i end

local TAB_Y0, TAB_H, TAB_GAP = 84, 38, 4
local currentTab = "main"

local pill = new("Frame", {
    Size = UDim2.new(1, -16, 0, TAB_H),
    Position = UDim2.fromOffset(8, TAB_Y0),
    BackgroundColor3 = C.white,
    BorderSizePixel = 0,
    ZIndex = 1,
}, sidebar)
round(pill, 10)
gradient(pill, C.g1, C.g2, 0)

-- content area
local pageTitle = label(win, { Size = UDim2.new(1, -(SIDE + 120), 0, 28), Position = UDim2.fromOffset(SIDE + 20, 8), Font = FONT_B, TextSize = 24, TextColor3 = C.white, ZIndex = 5 })
shimmer(pageTitle)
local pageSub = label(win, { Size = UDim2.new(1, -(SIDE + 120), 0, 16), Position = UDim2.fromOffset(SIDE + 20, 35), Font = FONT, TextSize = 14, TextColor3 = C.muted, ZIndex = 5 })

local dragBar = new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, Active = true, ZIndex = 5 }, win)

local sepTop = new("Frame", {
    Size = UDim2.new(1, -(SIDE + 28), 0, 1),
    Position = UDim2.fromOffset(SIDE + 14, 58),
    BackgroundColor3 = C.white,
    BackgroundTransparency = 0.5,
    BorderSizePixel = 0,
    ZIndex = 5,
}, win)
gradient(sepTop, C.g1, C.g2, 0)

local function titleButton(text, x, width)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(width, 28),
        Position = UDim2.new(1, x, 0, 14),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Font = FONT_B,
        TextSize = 16,
        TextColor3 = C.text,
        Text = text,
        AutoButtonColor = false,
        ZIndex = 6,
    }, win)
    round(b, 8)
    stroke(b, C.accent, 0.85, 1)
    hoverScale(b, 1.08)
    return b
end
local langBtn  = titleButton("", -88, 42)
local closeBtn = titleButton("x", -40, 30)
bind(function() langBtn.Text = string.upper(cfg.language) end)

local pagesArea = new("Frame", {
    Size = UDim2.new(1, -(SIDE + 1), 1, -60),
    Position = UDim2.fromOffset(SIDE + 1, 60),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    ZIndex = 4,
}, win)

local pages = {}
local function makePage(id)
    local holder = new(GROUP, {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = false,
    }, pagesArea)
    local sf = new("ScrollingFrame", {
        Size = UDim2.new(1, -20, 1, -10),
        Position = UDim2.fromOffset(12, 6),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, holder)
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
    new("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, sf)
    pages[id] = { holder = holder, sf = sf }
    return sf
end

local pm = makePage("main")
local pc = makePage("collect")
local pn = makePage("nav")
local pu = makePage("ui")
local pa = makePage("about")
pages.main.holder.Visible = true

local function selectTab(id)
    if currentTab == id then return end
    currentTab = id
    for pid, p in pairs(pages) do p.holder.Visible = (pid == id) end
    local h = pages[id].holder
    pages[id].sf.CanvasPosition = Vector2.new(0, 0)
    h.Position = UDim2.fromOffset(22, 0)
    if isCG then
        h.GroupTransparency = 1
        tween(h, 0.3, { GroupTransparency = 0 })
    end
    tween(h, 0.34, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
    tween(pill, 0.32, { Position = UDim2.fromOffset(8, TAB_Y0 + (tabIndex[id] - 1) * (TAB_H + TAB_GAP)) }, Enum.EasingStyle.Quint)
    refreshUI()
end

for i, def in ipairs(pageDefs) do
    local y = TAB_Y0 + (i - 1) * (TAB_H + TAB_GAP)
    local b = new("TextButton", {
        Size = UDim2.new(1, -16, 0, TAB_H),
        Position = UDim2.fromOffset(8, y),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 2,
    }, sidebar)
    local ic = label(b, { Size = UDim2.fromOffset(30, TAB_H), Position = UDim2.fromOffset(8, 0), Text = def.icon, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
    local tx = label(b, { Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(42, 0), Font = FONT_B, TextSize = 17 })
    local hovering = false
    connect(b.MouseEnter, function() hovering = true; refreshUI() end)
    connect(b.MouseLeave, function() hovering = false; refreshUI() end)
    connect(b.MouseButton1Click, function() selectTab(def.id) end)
    bind(function()
        tx.Text = T(def.key)
        local active = currentTab == def.id
        tx.TextColor3 = active and C.white or (hovering and C.text or C.muted)
        ic.TextTransparency = active and 0 or 0.25
    end)
end

bind(function()
    for _, d in ipairs(pageDefs) do
        if d.id == currentTab then
            pageTitle.Text = T(d.key)
            pageSub.Text = T(d.sub)
        end
    end
end)

-- player card
do
    local card = new("Frame", {
        Size = UDim2.new(1, -16, 0, 52),
        Position = UDim2.new(0, 8, 1, -60),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, sidebar)
    round(card, 12)
    stroke(card, C.accent, 0.88, 1)
    local av = new("ImageLabel", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = C.panel2, BorderSizePixel = 0, Image = "" }, card)
    round(av, 18)
    label(card, { Size = UDim2.new(1, -56, 0, 18), Position = UDim2.fromOffset(52, 8), Font = FONT_B, TextSize = 16, Text = player.DisplayName, TextTruncate = Enum.TextTruncate.AtEnd })
    local st = label(card, { Size = UDim2.new(1, -56, 0, 16), Position = UDim2.fromOffset(52, 27), Font = FONT, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd })
    bind(function()
        st.Text = T("st_" .. state.status)
        local col = C.muted
        if state.status == "collecting" then col = C.ok
        elseif state.status == "unstuck" then col = C.warn
        elseif state.status == "searching" then col = C.accent end
        st.TextColor3 = col
    end)
    task.spawn(function()
        local ok, img = pcall(function()
            return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and img and av.Parent then av.Image = img end
    end)
end

----------------------------------------------------------------
-- Widgets
----------------------------------------------------------------
local function addButton(page, textKey, c1, c2, onClick, height)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, height or 38),
        BackgroundColor3 = C.white,
        BorderSizePixel = 0,
        Font = FONT_B,
        TextSize = 17,
        TextColor3 = C.white,
        LayoutOrder = nextOrder(page),
        Text = "",
        AutoButtonColor = false,
    }, page)
    round(b, 11)
    gradient(b, c1, c2, 0)
    hoverScale(b, 1.015)
    bind(function() b.Text = T(textKey) end)
    connect(b.MouseButton1Click, onClick)
    return b
end

local function addToggle(page, titleKey, key, descKey, onChange)
    local r = row(page, descKey and 54 or 42)
    local ttl = label(r, { Size = UDim2.new(1, -84, 0, 20), Position = UDim2.fromOffset(14, descKey and 8 or 11), TextSize = 16 })
    local desc
    if descKey then
        desc = label(r, { Size = UDim2.new(1, -84, 0, 16), Position = UDim2.fromOffset(14, 28), Font = FONT, TextSize = 13, TextColor3 = C.muted, TextTruncate = Enum.TextTruncate.AtEnd })
    end
    local track = new("Frame", { Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -60, 0.5, -12), BackgroundColor3 = C.panel2, BorderSizePixel = 0 }, r)
    round(track, 12)
    local fillOn = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 1, BorderSizePixel = 0 }, track)
    round(fillOn, 12)
    gradient(fillOn, C.g1, C.g2, 0)
    local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 2 }, track)
    round(knob, 9)
    local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 }, r)

    local shown = nil
    bind(function()
        ttl.Text = T(titleKey)
        if desc then desc.Text = T(descKey) end
        local on = cfg[key]
        if shown ~= on then
            local t = (shown == nil) and 0 or 0.2
            tween(fillOn, t, { BackgroundTransparency = on and 0 or 1 })
            tween(knob, t, { Position = on and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3) }, Enum.EasingStyle.Back)
            shown = on
        end
    end)
    connect(hit.MouseButton1Click, function()
        cfg[key] = not cfg[key]
        saveSoon()
        if onChange then onChange() end
        refreshUI()
    end)
end

local function addSlider(page, titleKey, key, min, max, step, unitKey)
    local r = row(page, 58)
    local lbl = label(r, { Size = UDim2.new(1, -110, 0, 22), Position = UDim2.fromOffset(14, 6), TextSize = 16 })
    local val = label(r, { Size = UDim2.fromOffset(90, 22), Position = UDim2.new(1, -104, 0, 6), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.accent, Font = FONT_B, TextSize = 16 })
    local hit = new("TextButton", { Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 30), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, r)
    local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0.5, -3), BackgroundColor3 = C.panel2, BorderSizePixel = 0 }, hit)
    round(bar, 3)
    local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.white, BorderSizePixel = 0 }, bar)
    round(fill, 3)
    gradient(fill, C.g1, C.g2, 0)
    local knob = new("Frame", { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 2 }, bar)
    round(knob, 8)
    stroke(knob, C.g1, 0.2, 2)

    bind(function()
        lbl.Text = T(titleKey)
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

local function addSegment(page, titleKey, key, options, onChange)
    local r = row(page, 70)
    local lbl = label(r, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 8), TextSize = 16 })
    local holder = new("Frame", { Size = UDim2.new(1, -28, 0, 30), Position = UDim2.fromOffset(14, 33), BackgroundColor3 = C.panel2, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, r)
    round(holder, 9)
    local n = #options
    local segPill = new("Frame", { Size = UDim2.new(1 / n, -4, 1, -4), Position = UDim2.new(0, 2, 0, 2), BackgroundColor3 = C.white, BorderSizePixel = 0 }, holder)
    round(segPill, 7)
    gradient(segPill, C.g1, C.g2, 0)
    local btns = {}
    for i, opt in ipairs(options) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / n, 0, 1, 0),
            Position = UDim2.new((i - 1) / n, 0, 0, 0),
            BackgroundTransparency = 1,
            Font = FONT_B,
            TextSize = 16,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 2,
        }, holder)
        btns[i] = b
        connect(b.MouseButton1Click, function()
            cfg[key] = opt.value
            saveSoon()
            if onChange then onChange() end
            refreshUI()
        end)
    end
    local shownIdx = nil
    bind(function()
        lbl.Text = T(titleKey)
        for i, opt in ipairs(options) do
            btns[i].Text = T(opt.key)
            local active = cfg[key] == opt.value
            btns[i].TextColor3 = active and C.white or C.muted
            if active and shownIdx ~= i then
                tween(segPill, shownIdx and 0.25 or 0, { Position = UDim2.new((i - 1) / n, 2, 0, 2) }, Enum.EasingStyle.Quint)
                shownIdx = i
            end
        end
    end)
end

local function addKeybind(page, titleKey, key)
    local r = row(page, 44)
    local lbl = label(r, { Size = UDim2.new(1, -160, 1, 0), Position = UDim2.fromOffset(14, 0), TextSize = 16 })
    local btn = new("TextButton", {
        Size = UDim2.fromOffset(124, 28),
        Position = UDim2.new(1, -138, 0.5, -14),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        Font = FONT_B,
        TextSize = 15,
        TextColor3 = C.accent,
        Text = "",
        AutoButtonColor = false,
    }, r)
    round(btn, 8)
    stroke(btn, C.accent, 0.8, 1)
    hoverScale(btn, 1.05)
    bind(function()
        lbl.Text = T(titleKey)
        btn.Text = (listening == key) and T("press_key") or cfg[key]
    end)
    connect(btn.MouseButton1Click, function()
        listening = key
        refreshUI()
    end)
end

local function addTextBox(page, titleKey, key, onChange)
    local r = row(page, 66)
    local lbl = label(r, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 8), TextSize = 16 })
    local box = new("TextBox", {
        Size = UDim2.new(1, -28, 0, 28),
        Position = UDim2.fromOffset(14, 32),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        TextColor3 = C.text,
        PlaceholderColor3 = C.muted,
        PlaceholderText = "1234567890, 9876543210",
        Text = cfg[key],
        ClearTextOnFocus = false,
        Font = FONT,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, r)
    round(box, 8)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
    bind(function()
        lbl.Text = T(titleKey)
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
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
        TextWrapped = true,
        Font = FONT,
        TextSize = 15,
        TextColor3 = C.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = nextOrder(page),
        Text = "",
    }, page)
    round(l, 11)
    stroke(l, C.accent, 0.88, 1)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
    }, l)
    bind(function()
        l.Text = getText()
        l.TextColor3 = getColor and getColor() or C.muted
    end)
end

----------------------------------------------------------------
-- Page: Home
----------------------------------------------------------------
local startStroke, statusDot
local EVENT_COLOR = {
    ev_collected = C.ok, ev_skip = C.warn, ev_tp = C.accent, ev_path = C.violet, ev_avoid = C.muted,
}
do
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = C.white,
        BorderSizePixel = 0,
        Font = FONT_B,
        TextSize = 21,
        TextColor3 = C.white,
        LayoutOrder = nextOrder(pm),
        Text = "",
        AutoButtonColor = false,
    }, pm)
    round(b, 15)
    local bg = gradient(b, C.go1, C.go2, 0)
    startStroke = stroke(b, C.white, 1, 3)
    hoverScale(b, 1.015)
    bind(function()
        b.Text = state.enabled and T("stop") or T("start")
        if state.enabled then
            bg.Color = ColorSequence.new(C.bad1, C.bad2)
        else
            bg.Color = ColorSequence.new(C.go1, C.go2)
        end
    end)
    connect(b.MouseButton1Click, toggleCollect)

    local r = row(pm, 40)
    statusDot = new("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0, 14, 0.5, -5), BackgroundColor3 = C.muted, BorderSizePixel = 0 }, r)
    round(statusDot, 5)
    local l = label(r, { Size = UDim2.new(0.62, -30, 1, 0), Position = UDim2.fromOffset(32, 0), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
    local mode = label(r, { Size = UDim2.new(0.38, -14, 1, 0), Position = UDim2.new(0.62, 0, 0, 0), TextSize = 14, Font = FONT, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right })
    bind(function()
        l.Text = T("status") .. ": " .. T("st_" .. state.status)
        local col = C.accent
        if state.status == "collecting" then col = C.ok
        elseif state.status == "idle" or state.status == "dead" then col = C.muted
        elseif state.status == "unstuck" then col = C.warn end
        l.TextColor3 = col
        statusDot.BackgroundColor3 = col
        mode.Text = ((cfg.method == "Walk") and T("m_walk") or T("m_tp")) .. "  |  " .. cfg.radius .. T("unit_studs")
    end)

    local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 124), BackgroundTransparency = 1, LayoutOrder = nextOrder(pm) }, pm)
    new("UIGridLayout", {
        CellSize = UDim2.new(0.5, -4, 0, 58),
        CellPadding = UDim2.fromOffset(8, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local function statCard(order, icon, textKey, valueFn)
        local card = new("Frame", { BackgroundColor3 = C.panel, BackgroundTransparency = 0.32, BorderSizePixel = 0, LayoutOrder = order }, grid)
        round(card, 11)
        stroke(card, C.accent, 0.88, 1)
        local l1 = label(card, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(14, 7), TextSize = 14, Font = FONT, TextColor3 = C.muted })
        local v1 = label(card, { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(14, 24), TextSize = 25, Font = FONT_B, TextColor3 = C.accent })
        bind(function()
            l1.Text = icon .. " " .. T(textKey)
            v1.Text = valueFn()
        end)
    end
    statCard(1, "❄", "stat_collected", function() return tostring(state.collected) end)
    statCard(2, "⏱", "stat_time", function() return formatTime(state.activeTime) end)
    statCard(3, "⚡", "stat_rate", function()
        if state.activeTime < 5 then return "0.0" end
        return string.format("%.1f", state.collected / (state.activeTime / 60))
    end)
    statCard(4, "🎯", "stat_nearby", function() return tostring(state.nearby) end)

    -- activity feed
    local act = row(pm, 104)
    local head = label(act, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(14, 8), Font = FONT_B, TextSize = 13, TextColor3 = C.accent })
    local lines = {}
    for i = 1, 3 do
        lines[i] = label(act, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 26 + (i - 1) * 24), Font = FONT, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd })
    end
    bind(function()
        head.Text = T("act_title")
        for i = 1, 3 do
            local e = state.log[i]
            if e then
                lines[i].Text = clockText(e.t) .. "    " .. T(e.key)
                lines[i].TextColor3 = EVENT_COLOR[e.key] or C.muted
            else
                lines[i].Text = (i == 1) and T("act_empty") or ""
                lines[i].TextColor3 = C.muted
            end
        end
    end)

    addButton(pm, "reset_stats", C.panel2, C.panel, function()
        state.collected = 0
        state.activeTime = 0
        refreshUI()
    end, 36)

    local hk = label(pm, {
        Size = UDim2.new(1, 0, 0, 22),
        Font = FONT,
        TextSize = 14,
        TextColor3 = C.muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = nextOrder(pm),
    })
    bind(function() hk.Text = string.format(T("hotkeys"), cfg.collectKey, cfg.menuKey) end)
end

----------------------------------------------------------------
-- Page: Collecting
----------------------------------------------------------------
addSegment(pc, "set_method", "method", {
    { value = "Walk",     key = "m_walk" },
    { value = "Teleport", key = "m_tp" },
})
addSlider(pc, "set_radius", "radius", 40, 300, 10, "unit_studs")
addSlider(pc, "set_timeout", "timeout", 2, 10, 1, "unit_sec")
addToggle(pc, "set_field", "stayInField", "d_field")
addTextBox(pc, "set_extra", "extraIds", rebuildTextureIds)

----------------------------------------------------------------
-- Page: Navigation
----------------------------------------------------------------
addToggle(pn, "set_smart", "smartPath", "d_smart")
addToggle(pn, "set_jump", "alwaysJump", "d_jump")
addToggle(pn, "set_tp", "unstuckTP", "d_tp")
addInfo(pn, function() return T("about_nav") end)
addToggle(pn, "set_debug", "debug", "d_debug")

----------------------------------------------------------------
-- Page: Interface
----------------------------------------------------------------
addSegment(pu, "set_lang", "language", {
    { value = "ru", key = "lang_ru" },
    { value = "en", key = "lang_en" },
})
addToggle(pu, "set_snow", "snow", "d_snow")
addKeybind(pu, "set_ckey", "collectKey")
addKeybind(pu, "set_mkey", "menuKey")
addToggle(pu, "set_auto", "autoStart", "d_auto")
addButton(pu, "set_reset", C.panel2, C.panel, function()
    for k, v in pairs(DEFAULTS) do
        if k ~= "posX" and k ~= "posY" and k ~= "language" then
            cfg[k] = v
        end
    end
    rebuildTextureIds()
    saveSoon()
    refreshUI()
end, 38)

----------------------------------------------------------------
-- Page: About
----------------------------------------------------------------
addInfo(pa, function() return T("about_1") end)
addInfo(pa, function() return string.format(T("about_2"), cfg.collectKey, cfg.menuKey) end)
addInfo(pa, function() return canFS and T("save_ok") or T("save_no") end, function()
    return canFS and C.muted or C.warn
end)
addInfo(pa, function() return T("warn") end, function() return C.danger end)

local destroy -- defined below
addButton(pa, "unload", C.bad1, C.bad2, function() destroy() end, 40)

----------------------------------------------------------------
-- Floating orb (shown while the window is hidden)
----------------------------------------------------------------
local orb = new("TextButton", {
    Name = "Orb",
    Size = UDim2.fromOffset(48, 48),
    Position = UDim2.new(0, 14, 0.5, -24),
    BackgroundColor3 = C.white,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    Visible = false,
}, gui)
round(orb, 24)
gradient(orb, C.g1, C.g2, 45)
local orbStroke = stroke(orb, C.white, 0.5, 2)
local orbIcon = label(orb, { Size = UDim2.fromScale(1, 1), Text = "❄", TextSize = 26, Font = FONT_B, TextXAlignment = Enum.TextXAlignment.Center })
hoverScale(orb, 1.1)
bind(function()
    orbStroke.Color = state.enabled and C.ok or C.white
end)

----------------------------------------------------------------
-- Show / hide with animation
----------------------------------------------------------------
local function showWindow(v)
    if v == windowVisible then return end
    windowVisible = v
    orb.Visible = not v
    if v then
        root.Visible = true
        root.Position = basePos + UDim2.fromOffset(0, 18)
        tween(root, 0.4, { Position = basePos }, Enum.EasingStyle.Quint)
        if isCG then
            win.GroupTransparency = 1
            tween(win, 0.3, { GroupTransparency = 0 })
        end
        refreshUI()
    else
        if isCG then tween(win, 0.2, { GroupTransparency = 1 }) end
        tween(root, 0.22, { Position = basePos + UDim2.fromOffset(0, 14) })
        task.delay(0.24, function()
            if not windowVisible and root.Parent then root.Visible = false end
        end)
    end
end

connect(orb.MouseButton1Click, function() showWindow(true) end)
connect(closeBtn.MouseButton1Click, function()
    showWindow(false)
    notify("Snowflake Collector", T("hint") .. " " .. cfg.menuKey)
end)
connect(langBtn.MouseButton1Click, function()
    cfg.language = (cfg.language == "ru") and "en" or "ru"
    saveSoon()
    refreshUI()
end)

----------------------------------------------------------------
-- Dragging and hotkeys
----------------------------------------------------------------
local dragging, dragStart, startPos = false, nil, nil

connect(dragBar.InputBegan, function(input)
    if isPointer(input) then
        dragging  = true
        dragStart = input.Position
        startPos  = root.Position
    end
end)
connect(UserInputService.InputChanged, function(input)
    if dragging and isMove(input) then
        local d = input.Position - dragStart
        root.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
    end
end)
connect(UserInputService.InputEnded, function(input)
    if dragging and isPointer(input) then
        dragging = false
        basePos = root.Position
        cfg.posX = basePos.X.Offset
        cfg.posY = basePos.Y.Offset
        saveSoon()
    end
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
        showWindow(not windowVisible)
    end
end)

----------------------------------------------------------------
-- Animations (only run while the window is visible)
----------------------------------------------------------------
local animT = 0
connect(RunService.Heartbeat, function(dt)
    dt = math.min(dt, 0.1)
    animT = animT + dt
    if not windowVisible then
        orbIcon.Rotation = (animT * 40) % 360
        return
    end

    for _, b in ipairs(bands) do
        b.g.Offset = Vector2.new(math.sin(animT * b.speed + b.phase) * 0.7, 0)
    end
    local sh = Vector2.new(((animT * 0.3) % 2) - 1, 0)
    for _, g in ipairs(shimmers) do g.Offset = sh end
    borderGrad.Rotation = (animT * 45) % 360
    logoIcon.Rotation = (animT * 25) % 360

    local pulse = (math.sin(animT * 3.2) + 1) / 2
    if state.enabled then
        startStroke.Transparency = 0.15 + 0.6 * pulse
        statusDot.BackgroundTransparency = 0.45 * pulse
    else
        startStroke.Transparency = 1
        statusDot.BackgroundTransparency = 0
    end

    if cfg.snow then
        for _, f in ipairs(flakes) do
            f.y = f.y + f.speed * dt
            if f.y > H then
                f.y = -8
                f.x0 = math.random() * W
            end
            f.inst.Position = UDim2.fromOffset(f.x0 + math.sin(f.y * f.freq + f.phase) * f.sway, f.y)
        end
    end
end)

----------------------------------------------------------------
-- Collecting
----------------------------------------------------------------
-- Walks to the token without getting stuck:
--   * sensors (rays at knee and hip height) look ahead; when something blocks the way the
--     bot picks the freest direction and sticks to that side, so it never jitters
--   * low obstacles are jumped over
--   * big walls: a path is planned in the background (the bot keeps moving meanwhile)
--   * stuck: jump -> switch side -> new path -> teleport to the token (or give up)
-- returns: last distance to the token, and true if it gave up
local function walkTo(token, hum, root)
    local startedAt = os.clock()
    local waypoints, wpIdx, pathGoal = nil, 2, nil
    local pathResult, pathPending = nil, false
    local lastPathReq, lastJump, lastSteer, lastAvoidLog = -10, 0, 0, -10
    local commitSide, commitUntil = 0, 0
    local steerDir = nil
    local stuck = 0
    local lastPos, lastCheck = root.Position, os.clock()
    local lastDist = math.huge

    refreshRayFilter()

    local function requestPath(fromPos, toPos)
        if not (pathOK and cfg.smartPath) then return end
        if pathPending or pathInFlight then return end
        pathPending, pathInFlight = true, true
        lastPathReq = os.clock()
        task.spawn(function()
            local wps = computePath(fromPos, toPos)
            pathResult = { wps = wps, goal = toPos }
            pathPending, pathInFlight = false, false
        end)
    end

    while state.alive and state.enabled and isAlive(token)
        and os.clock() - startedAt < cfg.timeout do
        if hum.Health <= 0 then return lastDist, false end

        local now  = os.clock()
        local tpos = token.Position
        local rpos = root.Position
        local flat = Vector3.new(tpos.X - rpos.X, 0, tpos.Z - rpos.Z).Magnitude
        lastDist = (tpos - rpos).Magnitude

        -- jumping
        if cfg.alwaysJump and flat > 4 and now - lastJump > 0.55 then
            hum.Jump = true
            lastJump = now
        end
        if flat < 6 and tpos.Y - rpos.Y > 3 then
            hum.Jump = true -- token is still falling above us
        end

        -- a path finished computing in the background
        if pathResult then
            local res = pathResult
            pathResult = nil
            if res.wps then
                waypoints, wpIdx, pathGoal = res.wps, 2, res.goal
                pushLog("ev_path")
            end
        end

        -- decide whether a planned path is needed
        local sight = hasLineOfSight(rpos, tpos)
        if cfg.smartPath and pathOK then
            if waypoints then
                if (sight and flat < 40) or (pathGoal and (tpos - pathGoal).Magnitude > 14) then
                    waypoints = nil
                end
            elseif not sight and flat > 8 and now - lastPathReq > 1.5 then
                requestPath(rpos, tpos)
            end
        end

        -- current goal point: next waypoint, or the token itself
        local goal = tpos
        if waypoints then
            local wp = waypoints[wpIdx]
            while wp do
                local d = Vector3.new(wp.Position.X - rpos.X, 0, wp.Position.Z - rpos.Z).Magnitude
                if d >= 3.5 then break end
                wpIdx = wpIdx + 1
                wp = waypoints[wpIdx]
                if wp and wp.Action == Enum.PathWaypointAction.Jump then
                    hum.Jump = true
                end
            end
            if wp then
                goal = wp.Position
            else
                waypoints = nil
            end
        end

        -- steering with obstacle sensors
        local moveTarget = goal
        local avoiding = false
        local gvec = Vector3.new(goal.X - rpos.X, 0, goal.Z - rpos.Z)
        if gvec.Magnitude > 2 then
            local gdir = gvec.Unit
            local free, knee = probe(rpos, gdir, LOOK, true)
            if knee < 4 then
                hum.Jump = true -- low obstacle (or a wall): hop
            end
            if free < math.min(LOOK, gvec.Magnitude) - 0.5 then
                avoiding = true
                if not steerDir or now - lastSteer > 0.12 then
                    local dir, side = pickDirection(rpos, gdir, commitSide, now < commitUntil)
                    steerDir, lastSteer = dir, now
                    if side ~= 0 then
                        commitSide  = side
                        commitUntil = now + 1.4
                    end
                end
                moveTarget = rpos + steerDir * 10
            else
                steerDir = nil
                if now > commitUntil then commitSide = 0 end
            end
        end
        hum:MoveTo(moveTarget)

        if avoiding then
            state.status = "unstuck"
            if now - lastAvoidLog > 3 then
                lastAvoidLog = now
                pushLog("ev_avoid")
            end
        elseif state.status == "unstuck" then
            state.status = "collecting"
        end

        -- stuck detection (async path computing does not freeze this loop)
        if now - lastCheck >= 0.5 then
            local moved = Vector3.new(rpos.X - lastPos.X, 0, rpos.Z - lastPos.Z).Magnitude
            lastPos, lastCheck = rpos, now

            if moved < 1.0 and flat > 4 then
                stuck = stuck + 1
                hum.Jump = true
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
                dbg("stuck level", stuck)

                if stuck == 1 then
                    -- try the other side
                    commitSide  = (commitSide == 0) and ((math.random() < 0.5) and 1 or -1) or -commitSide
                    commitUntil = now + 2
                    steerDir = nil
                elseif stuck == 2 then
                    waypoints = nil
                    lastPathReq = -10
                    requestPath(rpos, tpos)
                elseif stuck >= 4 then
                    if cfg.unstuckTP then
                        root.CFrame = CFrame.new(tpos + Vector3.new(0, 3, 0))
                        pushLog("ev_tp")
                        task.wait(0.2)
                        return 3, false
                    elseif stuck >= 7 then
                        return lastDist, true
                    end
                end
            else
                if stuck > 0 then stuck = stuck - 1 end
            end
        end

        task.wait(0.05)
    end

    return lastDist, false
end

local function collect(token, hum, root)
    local lastDist, gaveUp = math.huge, false

    if cfg.method == "Teleport" then
        lastDist = 3
        root.CFrame = CFrame.new(token.Position + Vector3.new(0, 3, 0))
        task.wait(0.15)
    else
        lastDist, gaveUp = walkTo(token, hum, root)
    end

    if not isAlive(token) then
        if lastDist < 15 then
            state.collected = state.collected + 1
            pushLog("ev_collected")
        end
    elseif state.enabled then
        blacklist[token] = os.clock() + (gaveUp and 30 or 8) -- unreachable, skip for a while
        pushLog("ev_skip")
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
        if windowVisible then refreshUI() end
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
showWindow(true)
notify("Snowflake Collector", T("hint") .. " " .. cfg.menuKey)
print("[Snowflakes] loaded. Menu key: " .. cfg.menuKey .. ", collect key: " .. cfg.collectKey)
