-- Mars Hub (V16 - by Dax)
-- Interface estilo Moon Hub, animações suaves e Dynamic Island sem bugs

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")

local LocalPlayer = Players.LocalPlayer
local GUI_NAME = "Mars_Hub_V16"

-- ==========================================
-- TEMAS
-- ==========================================
local Temas = {
    Padrao = {
        ACCENT = Color3.fromRGB(139, 92, 246),
        GLASS_BG = Color3.fromRGB(16, 14, 26),
        GLASS_BG_2 = Color3.fromRGB(32, 29, 48),
        TEXT = Color3.fromRGB(240, 240, 250),
        MUTED = Color3.fromRGB(135, 131, 160),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.08
    },
    NeonVerde = {
        ACCENT = Color3.fromRGB(0, 255, 120),
        GLASS_BG = Color3.fromRGB(8, 18, 13),
        GLASS_BG_2 = Color3.fromRGB(16, 38, 27),
        TEXT = Color3.fromRGB(200, 255, 220),
        MUTED = Color3.fromRGB(100, 180, 130),
        BORDER = Color3.fromRGB(0, 255, 120),
        Transparencia = 0.1
    },
    Cyberpunk = {
        ACCENT = Color3.fromRGB(255, 20, 147),
        GLASS_BG = Color3.fromRGB(18, 8, 24),
        GLASS_BG_2 = Color3.fromRGB(42, 16, 52),
        TEXT = Color3.fromRGB(255, 240, 100),
        MUTED = Color3.fromRGB(180, 100, 200),
        BORDER = Color3.fromRGB(0, 255, 255),
        Transparencia = 0.1
    },
    iOS_Liquid = {
        ACCENT = Color3.fromRGB(0, 122, 255),
        GLASS_BG = Color3.fromRGB(215, 215, 222),
        GLASS_BG_2 = Color3.fromRGB(245, 245, 250),
        TEXT = Color3.fromRGB(25, 25, 30),
        MUTED = Color3.fromRGB(95, 95, 105),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.2
    }
}

local TemaAtual = "Padrao"
local C = Temas[TemaAtual]

-- ==========================================
-- ESTADO
-- ==========================================
local running = true
local espEnabled = true
local notificationsEnabled = true
local knownFruits = {}
local autoFindEnabled = false
local autoFindToken = 0
local flightSpeed = 250
local detectionRange = 35000
local hopTimerValue = 15
local isHopping = false
local VALID_KEY = "MARS-TESTER-000"
local savedKey = ""
local Hub = {}
local webhookUrl = ""
local webhookEnabled = false

-- funções declaradas antes para os callbacks da UI
local scanAll, startAutoFind, stopAutoFind, clearESP, tpToFruit, tpNearest, enqueueWebhook
local statusValue
local function setStatus(t) if statusValue then statusValue.Text = t end end

-- ==========================================
-- SALVAR / CARREGAR
-- ==========================================
local CONFIG_FILE = "MarsHub_Config.json"
local function saveSettings()
    if not writefile then return end
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode({
            esp = espEnabled, notifications = notificationsEnabled,
            speed = flightSpeed, range = detectionRange,
            hopTimer = hopTimerValue, theme = TemaAtual,
            webhookUrl = webhookUrl, webhookEnabled = webhookEnabled,
            autoFind = autoFindEnabled, key = savedKey
        })
    end)
    if ok then pcall(function() writefile(CONFIG_FILE, encoded) end) end
end

local function loadSettings()
    if not isfile or not readfile then return end
    local okFile, exists = pcall(isfile, CONFIG_FILE)
    if not okFile or not exists then return end
    local ok, content = pcall(readfile, CONFIG_FILE)
    if not ok or not content then return end
    local okDec, d = pcall(function() return HttpService:JSONDecode(content) end)
    if not okDec or type(d) ~= "table" then return end
    if d.esp ~= nil then espEnabled = d.esp end
    if d.notifications ~= nil then notificationsEnabled = d.notifications end
    flightSpeed = tonumber(d.speed) or 250
    detectionRange = tonumber(d.range) or 35000
    hopTimerValue = math.clamp(tonumber(d.hopTimer) or 15, 5, 60)
    if type(d.webhookUrl) == "string" then webhookUrl = d.webhookUrl end
    if d.webhookEnabled ~= nil then webhookEnabled = d.webhookEnabled end
    if d.autoFind ~= nil then autoFindEnabled = (d.autoFind == true) end
    if type(d.key) == "string" then savedKey = d.key end
    if d.theme and Temas[d.theme] then TemaAtual = d.theme; C = Temas[TemaAtual] end
end
loadSettings()

-- ==========================================
-- HELPERS
-- ==========================================
local parentGui = CoreGui
if gethui then local ok, h = pcall(gethui); if ok and h then parentGui = h end end
for _, p in ipairs({CoreGui, parentGui}) do
    local old = p:FindFirstChild(GUI_NAME)
    if old then old:Destroy() end
end

local conns = {}
local function connect(signal, cb)
    local c = signal:Connect(cb)
    table.insert(conns, c)
    return c
end

local function make(className, properties, parent)
    local object = Instance.new(className)
    for property, value in pairs(properties) do object[property] = value end
    object.Parent = parent
    return object
end

local function tw(obj, info, props)
    pcall(function() TweenService:Create(obj, info, props):Play() end)
end

local themed, refreshers = {}, {}
local function bind(obj, prop, key)
    obj[prop] = C[key]
    table.insert(themed, {obj, prop, key})
    return obj
end
local function onTheme(fn)
    table.insert(refreshers, fn)
    fn(true)
end

local ord = 0
local function O() ord = ord + 1; return ord end

local function corner(parent, r) return make("UICorner", {CornerRadius = UDim.new(0, r)}, parent) end

local function txt(parent, props, key)
    props.BackgroundTransparency = 1
    if props.TextXAlignment == nil then props.TextXAlignment = Enum.TextXAlignment.Left end
    local l = make("TextLabel", props, parent)
    if key then bind(l, "TextColor3", key) end
    return l
end

local OFF_COLOR = Color3.fromRGB(70, 68, 92)
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 90, 90)
local QUINT_OUT = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = Lighting

local flightTarget = make("Part", {
    Name = "Mars_FlightTarget", Size = Vector3.new(1, 1, 1), Anchored = true,
    CanCollide = false, CanTouch = false, Transparency = 1
}, Workspace)

-- Ícone de Marte (desenhado com UI, não precisa de asset)
local function createMarsIcon(parent, size, props)
    local p = {Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0}
    for k, v in pairs(props or {}) do p[k] = v end
    local icon = make("CanvasGroup", p, parent)
    make("UICorner", {CornerRadius = UDim.new(0.5, 0)}, icon)
    local base = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0}, icon)
    make("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(244, 150, 98), Color3.fromRGB(120, 42, 28)), Rotation = 45}, base)
    local function crater(x, y, sz, tr)
        local f = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(sz, sz), BackgroundColor3 = Color3.fromRGB(122, 44, 30), BackgroundTransparency = tr, BorderSizePixel = 0}, icon)
        make("UICorner", {CornerRadius = UDim.new(0.5, 0)}, f)
    end
    crater(0.30, 0.34, 0.22, 0.4)
    crater(0.64, 0.58, 0.28, 0.45)
    crater(0.32, 0.74, 0.14, 0.4)
    crater(0.74, 0.26, 0.10, 0.45)
    local cap = make("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromScale(0.38, 0.12), BackgroundColor3 = Color3.fromRGB(252, 244, 238), BackgroundTransparency = 0.1, BorderSizePixel = 0}, icon)
    make("UICorner", {CornerRadius = UDim.new(0.5, 0)}, cap)
    return icon
end

-- ==========================================
-- JANELA PRINCIPAL
-- ==========================================
local gui = make("ScreenGui", {Name = GUI_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999, IgnoreGuiInset = true}, parentGui)

-- ==========================================
-- SPLASH (TELA DE CARREGAMENTO)
-- ==========================================
local Splash = {}
Splash.frame = make("Frame", {Name = "Splash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 7, 14), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 100, Active = true}, gui)
Splash.icon = createMarsIcon(Splash.frame, 56, {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -80), ZIndex = 101, GroupTransparency = 1})
Splash.title = make("TextLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -14), Size = UDim2.fromOffset(300, 50), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Mars Hub", TextColor3 = WHITE, TextSize = 36, TextTransparency = 1, ZIndex = 101}, Splash.frame)
Splash.track = make("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 22), Size = UDim2.fromOffset(180, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 101}, Splash.frame)
corner(Splash.track, 1)
Splash.fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.ACCENT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 102}, Splash.track)
corner(Splash.fill, 1)
Splash.status = make("TextLabel", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 34), Size = UDim2.fromOffset(300, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "", TextColor3 = WHITE, TextSize = 10, TextTransparency = 1, ZIndex = 101}, Splash.frame)

local WIN_W, WIN_H = 520, 320
local main = make("CanvasGroup", {
    Name = "MainWindow", AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(WIN_W, WIN_H),
    BackgroundTransparency = C.Transparencia, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 5, Visible = false
}, gui)
bind(main, "BackgroundColor3", "GLASS_BG")
corner(main, 14)
bind(make("UIStroke", {Transparency = 0.85, Thickness = 1}, main), "Color", "BORDER")
local mainScale = make("UIScale", {Scale = 0.88}, main)

-- Topbar
local topbar = make("Frame", {Name = "Topbar", Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1}, main)
createMarsIcon(topbar, 34, {Position = UDim2.fromOffset(15, 11)})
txt(topbar, {Position = UDim2.fromOffset(58, 9), Size = UDim2.fromOffset(120, 18), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 14}, "TEXT")
txt(topbar, {Position = UDim2.fromOffset(58, 28), Size = UDim2.fromOffset(120, 14), Font = Enum.Font.GothamSemibold, Text = "[Fruit Notifier]", TextSize = 10}, "MUTED")

local searchFrame = make("Frame", {Position = UDim2.new(0, 190, 0.5, -14), Size = UDim2.fromOffset(200, 28), BackgroundTransparency = 0.4, BorderSizePixel = 0}, topbar)
bind(searchFrame, "BackgroundColor3", "GLASS_BG_2")
corner(searchFrame, 14)
bind(make("UIStroke", {Transparency = 0.9, Thickness = 1}, searchFrame), "Color", "BORDER")
txt(searchFrame, {Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(16, 28), Font = Enum.Font.Gotham, Text = "🔍", TextSize = 11}, "MUTED")
local searchBox = make("TextBox", {Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -38, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Search...", Text = "", TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, searchFrame)
bind(searchBox, "TextColor3", "TEXT")
bind(searchBox, "PlaceholderColor3", "MUTED")

local minimizeButton = make("TextButton", {Position = UDim2.new(1, -62, 0.5, -12), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "—", TextSize = 14, AutoButtonColor = false}, topbar)
bind(minimizeButton, "TextColor3", "MUTED")
local closeButton = make("TextButton", {Position = UDim2.new(1, -34, 0.5, -12), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "×", TextSize = 20, AutoButtonColor = false}, topbar)
bind(closeButton, "TextColor3", "MUTED")

for _, b in ipairs({minimizeButton, closeButton}) do
    connect(b.MouseEnter, function() tw(b, TweenInfo.new(0.15), {TextColor3 = (b == closeButton) and RED or C.TEXT}) end)
    connect(b.MouseLeave, function() tw(b, TweenInfo.new(0.15), {TextColor3 = C.MUTED}) end)
end

local topLine = make("Frame", {Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0}, main)
bind(topLine, "BackgroundColor3", "BORDER")
local sideLine = make("Frame", {Position = UDim2.fromOffset(140, 57), Size = UDim2.new(0, 1, 1, -57), BackgroundTransparency = 0.94, BorderSizePixel = 0}, main)
bind(sideLine, "BackgroundColor3", "BORDER")

-- Sidebar
local sidebar = make("Frame", {Name = "Sidebar", Position = UDim2.fromOffset(0, 57), Size = UDim2.new(0, 140, 1, -57), BackgroundTransparency = 1}, main)
local nav = make("ScrollingFrame", {Size = UDim2.new(1, 0, 1, -58), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, sidebar)
make("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, nav)
make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6)}, nav)

local function navLabel(text)
    txt(nav, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.GothamBold, Text = text, TextSize = 9, LayoutOrder = O()}, "ACCENT")
end

-- Perfil
local profile = make("Frame", {Position = UDim2.new(0, 8, 1, -52), Size = UDim2.new(1, -16, 0, 44), BackgroundTransparency = 0.4, BorderSizePixel = 0}, sidebar)
bind(profile, "BackgroundColor3", "GLASS_BG_2")
corner(profile, 10)
local avatar = make("ImageLabel", {Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 0.5, BorderSizePixel = 0, Image = ""}, profile)
bind(avatar, "BackgroundColor3", "ACCENT")
corner(avatar, 15)
txt(profile, {Position = UDim2.fromOffset(44, 7), Size = UDim2.new(1, -48, 0, 16), Font = Enum.Font.GothamBold, Text = LocalPlayer.DisplayName, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
txt(profile, {Position = UDim2.fromOffset(44, 23), Size = UDim2.new(1, -48, 0, 14), Font = Enum.Font.Gotham, Text = "Online", TextSize = 9}, "MUTED")
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and img and avatar.Parent then avatar.Image = img end
end)

-- ==========================================
-- PÁGINAS E ABAS
-- ==========================================
local function createPage()
    local page = make("ScrollingFrame", {
        Position = UDim2.fromOffset(141, 57), Size = UDim2.new(1, -141, 1, -57),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false
    }, main)
    bind(page, "ScrollBarImageColor3", "ACCENT")
    make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, page)
    make("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14)}, page)
    return page
end

local pageInfo, pageFruit, pageFind, pageHop, pageJob, pageWebhook, pageTheme = createPage(), createPage(), createPage(), createPage(), createPage(), createPage(), createPage()

local tabs, currentTab = {}, 1
local function paintTabs(instant)
    local info = instant and TweenInfo.new(0) or TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    for i, t in ipairs(tabs) do
        local active = (i == currentTab)
        tw(t.btn, info, {BackgroundColor3 = C.ACCENT, BackgroundTransparency = active and 0.85 or 1})
        tw(t.bar, info, {BackgroundColor3 = C.ACCENT, BackgroundTransparency = active and 0 or 1})
        tw(t.icon, info, {TextColor3 = active and C.ACCENT or C.MUTED})
        tw(t.label, info, {TextColor3 = active and C.TEXT or C.MUTED})
    end
end

local function setTab(i, instant)
    currentTab = i
    for idx, t in ipairs(tabs) do
        if idx == i then
            if not t.page.Visible then
                t.page.Visible = true
                if not instant then
                    t.page.Position = UDim2.fromOffset(155, 57)
                    tw(t.page, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(141, 57)})
                end
            end
        else
            t.page.Visible = false
        end
    end
    paintTabs(instant)
end

local function createTab(icon, text, page)
    local idx = #tabs + 1
    local btn = make("TextButton", {Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = O()}, nav)
    corner(btn, 8)
    local bar = make("Frame", {Position = UDim2.new(0, 0, 0.5, -8), Size = UDim2.fromOffset(3, 16), BorderSizePixel = 0, BackgroundTransparency = 1}, btn)
    corner(bar, 2)
    local ic = txt(btn, {Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(22, 30), Font = Enum.Font.Gotham, Text = icon, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center}, nil)
    local lb = txt(btn, {Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0), Font = Enum.Font.GothamSemibold, Text = text, TextSize = 12}, nil)
    table.insert(tabs, {btn = btn, bar = bar, icon = ic, label = lb, page = page, text = text})
    connect(btn.MouseButton1Click, function() setTab(idx, false) end)
end

navLabel("GERAL")
createTab("ℹ", "Info", pageInfo)
navLabel("FRUIT NOTIFIER")
createTab("🍎", "Fruits", pageFruit)
createTab("🧭", "Hop", pageFind)
createTab("🔁", "Hop Settings", pageHop)
createTab("🆔", "Job ID", pageJob)
createTab("📨", "Webhook", pageWebhook)
navLabel("HUB")
createTab("🎨", "Temas", pageTheme)
onTheme(paintTabs)

-- ==========================================
-- COMPONENTES
-- ==========================================
local function pageTitle(parent, text)
    txt(parent, {Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.GothamBold, Text = text, TextSize = 18, LayoutOrder = O()}, "TEXT")
end

local function sectionHeader(parent, text)
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = O()}, parent)
    local bar = make("Frame", {Size = UDim2.fromOffset(3, 12), Position = UDim2.fromOffset(0, 3), BorderSizePixel = 0}, f)
    bind(bar, "BackgroundColor3", "ACCENT")
    corner(bar, 2)
    local w = TextService:GetTextSize(text, 10, Enum.Font.GothamBold, Vector2.new(400, 20)).X
    txt(f, {Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(w + 4, 18), Font = Enum.Font.GothamBold, Text = text, TextSize = 10}, "TEXT")
    local line = make("Frame", {Position = UDim2.new(0, w + 22, 0, 9), Size = UDim2.new(1, -(w + 22), 0, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0}, f)
    bind(line, "BackgroundColor3", "BORDER")
end

local function newCard(parent, height)
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 0.35, BorderSizePixel = 0, LayoutOrder = O()}, parent)
    bind(f, "BackgroundColor3", "GLASS_BG_2")
    corner(f, 10)
    bind(make("UIStroke", {Transparency = 0.9, Thickness = 1}, f), "Color", "BORDER")
    return f
end

local function iconBox(card, glyph)
    local box = make("Frame", {Position = UDim2.new(0, 10, 0.5, -16), Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 0.82, BorderSizePixel = 0}, card)
    bind(box, "BackgroundColor3", "ACCENT")
    corner(box, 8)
    txt(box, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.Gotham, Text = glyph, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center}, "ACCENT")
end

local function cardTexts(card, title, desc, rightReserve)
    txt(card, {Position = UDim2.fromOffset(52, 9), Size = UDim2.new(1, -(52 + rightReserve), 0, 16), Font = Enum.Font.GothamBold, Text = title, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
    txt(card, {Position = UDim2.fromOffset(52, 27), Size = UDim2.new(1, -(52 + rightReserve), 0, 14), Font = Enum.Font.Gotham, Text = desc, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd}, "MUTED")
end

local function createToggle(parent, glyph, title, desc, initial, callback)
    local card = newCard(parent, 50)
    iconBox(card, glyph)
    cardTexts(card, title, desc, 64)
    local bg = make("Frame", {Position = UDim2.new(1, -54, 0.5, -11), Size = UDim2.fromOffset(42, 22), BorderSizePixel = 0}, card)
    corner(bg, 11)
    local dot = make("Frame", {Size = UDim2.fromOffset(16, 16), BackgroundColor3 = WHITE, BorderSizePixel = 0}, bg)
    corner(dot, 8)
    local state = initial
    local function paint(instant)
        local info = instant and TweenInfo.new(0) or TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        tw(bg, info, {BackgroundColor3 = state and C.ACCENT or OFF_COLOR})
        tw(dot, info, {Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)})
    end
    onTheme(paint)
    local click = make("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3}, card)
    connect(click.MouseButton1Click, function()
        state = not state
        paint(false)
        callback(state)
        saveSettings()
    end)
end

local function createInfoCard(parent, glyph, title, desc, value)
    local card = newCard(parent, 50)
    iconBox(card, glyph)
    cardTexts(card, title, desc, 160)
    return txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(150, 50), Font = Enum.Font.GothamBold, Text = value, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd}, "ACCENT")
end

local function textCard(parent, text)
    local card = newCard(parent, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.Size = UDim2.new(1, 0, 0, 0)
    make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10)}, card)
    txt(card, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Gotham, Text = text, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, RichText = true}, "TEXT")
    return card
end

local function createButtonCard(parent, glyph, title, desc, btnText, callback)
    local card = newCard(parent, 50)
    iconBox(card, glyph)
    cardTexts(card, title, desc, 90)
    local b = make("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(64, 26), BackgroundTransparency = 0.1, BorderSizePixel = 0, Font = Enum.Font.GothamBold, Text = btnText, TextColor3 = WHITE, TextSize = 11, AutoButtonColor = false}, card)
    bind(b, "BackgroundColor3", "ACCENT")
    corner(b, 8)
    connect(b.MouseButton1Click, function() callback(b) end)
    return b
end

-- ==========================================
-- WEBHOOK (DISCORD)
-- ==========================================
local function trimStr(x) return (tostring(x or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function validWebhook(url)
    if type(url) ~= "string" or url:sub(1, 8) ~= "https://" then return false end
    return (url:find("discord.com/api/webhooks/", 1, true) or url:find("discordapp.com/api/webhooks/", 1, true)) ~= nil
end

local function postWebhook(title, desc, fields)
    if not validWebhook(webhookUrl) then return false, "URL de webhook inválida." end
    local req = (syn and syn.request) or (http and http.request) or http_request or request or (fluxus and fluxus.request)
    if not req then return false, "Seu executor não suporta requests HTTP." end
    local okEnc, payload = pcall(function()
        return HttpService:JSONEncode({
            username = "Mars Hub",
            embeds = {{title = title, description = desc, color = 9133302, fields = fields, footer = {text = "Mars Hub"}, timestamp = DateTime.now():ToIsoDate()}}
        })
    end)
    if not okEnc then return false, "Erro ao montar mensagem." end
    local ok, res = pcall(req, {Url = webhookUrl, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = payload})
    if not ok then return false, "Erro ao enviar." end
    local code = res and (res.StatusCode or res.status_code)
    if code and code >= 200 and code < 300 then return true, "Enviado com sucesso!" end
    return false, "Discord recusou (código " .. tostring(code) .. ")."
end

local webhookQueue, webhookWorking = {}, false
function enqueueWebhook(fruitName)
    if not webhookEnabled or not validWebhook(webhookUrl) or #webhookQueue >= 10 then return end
    table.insert(webhookQueue, fruitName)
    if webhookWorking then return end
    webhookWorking = true
    task.spawn(function()
        while running and #webhookQueue > 0 do
            local name = table.remove(webhookQueue, 1)
            postWebhook("🍎 Fruta encontrada", "**" .. name .. "**", {
                {name = "Jogador", value = LocalPlayer.Name, inline = true},
                {name = "Players", value = #Players:GetPlayers() .. "/" .. Players.MaxPlayers, inline = true},
                {name = "Job ID", value = "`" .. game.JobId .. "`", inline = false},
            })
            task.wait(1.5) -- evita rate limit do Discord
        end
        webhookWorking = false
    end)
end

-- ==========================================
-- PÁGINA: INFO
-- ==========================================
pageTitle(pageInfo, "Info")
sectionHeader(pageInfo, "CRIADOR")
createInfoCard(pageInfo, "👤", "Criador", "Desenvolvedor do Mars Hub", "Dax")
createInfoCard(pageInfo, "🏷", "Versão", "Mars Hub", "V16")

sectionHeader(pageInfo, "OBJETIVO")
textCard(pageInfo, "O <b>Mars Hub</b> foi feito para ajudar você a <b>pegar frutas</b> mais rápido. Ele detecta as frutas que aparecem no servidor, mostra onde elas estão, avisa você na hora e ajuda a chegar até elas, ou a trocar de servidor quando não há nenhuma.")

sectionHeader(pageInfo, "RECURSOS")
textCard(pageInfo, "• <b>Fruit ESP:</b> mostra o nome e a distância das frutas pelo mapa\n• <b>Alertas:</b> notificação quando uma fruta aparece\n• <b>Auto Find Fruit:</b> voa até as frutas, pega, guarda e troca de servidor\n• <b>TP:</b> em breve\n• <b>Job ID:</b> entra em um servidor específico\n• <b>Webhook:</b> envia as frutas encontradas para o seu Discord\n• <b>Temas:</b> personalize a aparência do hub")

sectionHeader(pageInfo, "AVISO")
textCard(pageInfo, "Use por sua conta e risco. Scripts em jogos podem resultar em punições da conta.\n\nFeito por <b>Dax</b>.")

-- ==========================================
-- PÁGINA: FRUITS
-- ==========================================
pageTitle(pageFruit, "Fruits")
sectionHeader(pageFruit, "DETECÇÃO")
createToggle(pageFruit, "👁", "Fruit ESP", "Mostra o nome da fruta pelo mapa", espEnabled, function(s)
    espEnabled = s
    if s then scanAll() else clearESP() end
end)
createToggle(pageFruit, "🔔", "Alertas", "Envia notificação ao encontrar fruta", notificationsEnabled, function(s) notificationsEnabled = s end)

sectionHeader(pageFruit, "TELEPORTE")
do -- TP desativado por enquanto
    local card = newCard(pageFruit, 50)
    iconBox(card, "📍")
    cardTexts(card, "TP Fruta", "Teleporta até a fruta spawnada", 100)
    local badge = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(74, 24), BackgroundColor3 = OFF_COLOR, BackgroundTransparency = 0.3, BorderSizePixel = 0}, card)
    corner(badge, 8)
    txt(badge, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, Text = "Em breve", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center}, "MUTED")
end

sectionHeader(pageFruit, "CONFIGURAÇÕES")
do -- velocidade
    local card = newCard(pageFruit, 50)
    iconBox(card, "⚡")
    cardTexts(card, "Velocidade", "Do Auto Find Fruit", 170)
    local holder = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(150, 24), BackgroundTransparency = 1}, card)
    make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center}, holder)
    local btns = {}
    local function paintSpeed(instant)
        local info = instant and TweenInfo.new(0) or TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        for spd, b in pairs(btns) do
            local sel = (spd == flightSpeed)
            tw(b, info, {BackgroundColor3 = sel and C.ACCENT or C.GLASS_BG, TextColor3 = sel and WHITE or C.MUTED})
        end
    end
    for i, spd in ipairs({200, 270, 300, 350}) do
        local b = make("TextButton", {Size = UDim2.fromOffset(34, 24), BackgroundTransparency = 0.2, BorderSizePixel = 0, Font = Enum.Font.GothamBold, Text = tostring(spd), TextSize = 10, AutoButtonColor = false, LayoutOrder = i}, holder)
        corner(b, 6)
        btns[spd] = b
        connect(b.MouseButton1Click, function() flightSpeed = spd; paintSpeed(false); saveSettings() end)
    end
    onTheme(paintSpeed)
end

do -- alcance
    local card = newCard(pageFruit, 50)
    iconBox(card, "📡")
    cardTexts(card, "Alcance", "Distância máxima (studs)", 100)
    local box = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(80, 26), BackgroundTransparency = 0.2, BorderSizePixel = 0}, card)
    bind(box, "BackgroundColor3", "GLASS_BG")
    corner(box, 6)
    local rangeBox = make("TextBox", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(detectionRange), TextSize = 11, ClearTextOnFocus = false}, box)
    bind(rangeBox, "TextColor3", "TEXT")
    connect(rangeBox.FocusLost, function()
        detectionRange = math.clamp(tonumber(rangeBox.Text) or 35000, 1000, 100000)
        rangeBox.Text = tostring(detectionRange)
        scanAll(); saveSettings()
    end)
end

sectionHeader(pageFruit, "STATUS")
statusValue = createInfoCard(pageFruit, "📊", "Script Status", "O que o script está fazendo", "Parado")
local countValue = createInfoCard(pageFruit, "🍎", "Fruits In Server", "Frutas no chão agora", "Nenhuma")

sectionHeader(pageFruit, "FRUTAS ENCONTRADAS")
local fruitList = make("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = O()}, pageFruit)
make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, fruitList)

-- ==========================================
-- PÁGINA: HOP
-- ==========================================
local hopStatus
local triedServers = {}
local function httpGetSafe(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and #res > 0 then return res end
    local req = (syn and syn.request) or (http and http.request) or http_request or request
    if req then
        local ok2, r = pcall(req, {Url = url, Method = "GET"})
        if ok2 and r and r.Body then return r.Body end
    end
    return nil
end

local function pickServer()
    local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
    local body = httpGetSafe(url)
    if not body then return nil end
    local okDec, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not okDec or type(data) ~= "table" or type(data.data) ~= "table" then return nil end
    local pool = {}
    for _, s in ipairs(data.data) do
        if s.id ~= game.JobId and not triedServers[s.id]
            and tonumber(s.playing) and tonumber(s.maxPlayers) and s.playing < s.maxPlayers - 1 then
            table.insert(pool, s.id)
        end
    end
    if #pool == 0 then triedServers = {}; return nil end
    return pool[math.random(1, #pool)]
end

-- se o teleporte falhar (ex.: lugar restrito/cheio), libera para tentar outro servidor
connect(TeleportService.TeleportInitFailed, function(player)
    if player ~= LocalPlayer then return end
    isHopping = false
    if hopStatus then hopStatus.Text = "Servidor indisponível, tentando outro..." end
end)

local queuedReexec = false
local function queueReexec()
    if queuedReexec or not (queue_on_teleport and isfile and readfile) then return end
    local okf, ex = pcall(isfile, "MarsHub.lua")
    if okf and ex then
        queuedReexec = true
        pcall(queue_on_teleport, 'loadstring(readfile("MarsHub.lua"))()')
    end
end

local function performServerHop()
    if isHopping then return end
    isHopping = true
    queueReexec()
    if hopStatus then hopStatus.Text = "Trocando de servidor..." end
    task.spawn(function()
        local id = pickServer()
        local ok
        local browser = game:GetService("ReplicatedStorage"):FindFirstChild("__ServerBrowser")
        if id and browser then
            -- Blox Fruits bloqueia TeleportService direto (erro 773): usa o remote do próprio jogo
            triedServers[id] = true
            ok = pcall(function() browser:InvokeServer("teleport", id) end)
        elseif id then
            triedServers[id] = true
            ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer) end)
        else
            ok = pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
        end
        if not ok and hopStatus then hopStatus.Text = "Falha ao trocar" end
        task.delay(10, function() isHopping = false end)
    end)
end

pageTitle(pageFind, "Hop")
sectionHeader(pageFind, "AUTO FIND")
createToggle(pageFind, "🔎", "Auto Find Fruit", "Pega todas as frutas e troca de servidor", autoFindEnabled, function(s)
    if s then startAutoFind() else stopAutoFind() end
end)
sectionHeader(pageFind, "STATUS")
hopStatus = createInfoCard(pageFind, "⏱", "Status", "O que o Auto Find está fazendo", autoFindEnabled and "Ativado" or "Desativado")
textCard(pageFind, "Voa até cada fruta do servidor e pega. Se der, guarda no inventário. Quando não sobrar nenhuma fruta (ou o inventário já estiver cheio), espera o tempo definido em <b>Hop Settings</b> e troca de servidor.")

pageTitle(pageHop, "Hop Settings")
sectionHeader(pageHop, "TEMPO")

do -- slider
    local card = newCard(pageHop, 66)
    txt(card, {Position = UDim2.fromOffset(12, 9), Size = UDim2.new(1, -80, 0, 16), Font = Enum.Font.GothamBold, Text = "Tempo para trocar de servidor", TextSize = 12}, "TEXT")
    txt(card, {Position = UDim2.fromOffset(12, 25), Size = UDim2.new(1, -80, 0, 12), Font = Enum.Font.Gotham, Text = "Contado depois de coletar as frutas", TextSize = 10}, "MUTED")
    local timeText = txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 9), Size = UDim2.fromOffset(60, 16), Font = Enum.Font.GothamBold, Text = hopTimerValue .. "s", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right}, "ACCENT")
    local sliderBg = make("Frame", {Position = UDim2.fromOffset(12, 43), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = Color3.fromRGB(60, 58, 80), BorderSizePixel = 0}, card)
    corner(sliderBg, 3)
    local p0 = (hopTimerValue - 5) / 55
    local fill = make("Frame", {Size = UDim2.new(p0, 0, 1, 0), BorderSizePixel = 0}, sliderBg)
    bind(fill, "BackgroundColor3", "ACCENT")
    corner(fill, 3)
    local knob = make("Frame", {Size = UDim2.fromOffset(16, 16), Position = UDim2.new(p0, -8, 0.5, -8), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2}, sliderBg)
    corner(knob, 8)
    bind(make("UIStroke", {Thickness = 2}, knob), "Color", "ACCENT")
    local hit = make("TextButton", {Position = UDim2.new(0, -6, 0.5, -14), Size = UDim2.new(1, 12, 0, 28), BackgroundTransparency = 1, Text = "", ZIndex = 3}, sliderBg)

    local dragSlider = false
    local function update(input)
        local percent = math.clamp((input.Position.X - sliderBg.AbsolutePosition.X) / math.max(sliderBg.AbsoluteSize.X, 1), 0, 1)
        hopTimerValue = math.floor(5 + percent * 55 + 0.5)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, -8, 0.5, -8)
        timeText.Text = hopTimerValue .. "s"
    end
    connect(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragSlider = true
            pageHop.ScrollingEnabled = false
            update(input)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then update(input) end
    end)
    connect(UserInputService.InputEnded, function(input)
        if dragSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragSlider = false
            pageHop.ScrollingEnabled = true
            saveSettings()
        end
    end)
end


-- ==========================================
-- PÁGINA: JOB ID
-- ==========================================
pageTitle(pageJob, "Job ID")
sectionHeader(pageJob, "TELEPORTE")

local jobCard = newCard(pageJob, 42)
local jobIdBox = make("TextBox", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Cole o ID do servidor aqui...", Text = "", TextSize = 12, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, jobCard)
bind(jobIdBox, "TextColor3", "TEXT")
bind(jobIdBox, "PlaceholderColor3", "MUTED")

local function accentButton(parent, text)
    local b = make("TextButton", {Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 0.1, BorderSizePixel = 0, Font = Enum.Font.GothamBold, Text = text, TextColor3 = WHITE, TextSize = 13, AutoButtonColor = false, LayoutOrder = O()}, parent)
    bind(b, "BackgroundColor3", "ACCENT")
    corner(b, 10)
    connect(b.MouseButton1Down, function() tw(b, TweenInfo.new(0.1), {BackgroundTransparency = 0.35}) end)
    connect(b.MouseButton1Up, function() tw(b, TweenInfo.new(0.2), {BackgroundTransparency = 0.1}) end)
    connect(b.MouseLeave, function() tw(b, TweenInfo.new(0.2), {BackgroundTransparency = 0.1}) end)
    return b
end

local goButton = accentButton(pageJob, "Ir para Servidor")
local copyButton = accentButton(pageJob, "Copiar Job ID atual")
local jobStatus = txt(pageJob, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Gotham, Text = "", TextSize = 11, LayoutOrder = O()}, "MUTED")

connect(goButton.MouseButton1Click, function()
    local id = jobIdBox.Text
    if id == nil or id:gsub("%s", "") == "" then
        jobStatus.Text = "Por favor, cole um Job ID."
        jobStatus.TextColor3 = RED
        return
    end
    jobStatus.Text = "Teleportando..."
    jobStatus.TextColor3 = C.ACCENT
    local ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id:gsub("%s", ""), LocalPlayer) end)
    if not ok then
        jobStatus.Text = "Erro: ID inválido ou servidor cheio."
        jobStatus.TextColor3 = RED
    end
end)
connect(copyButton.MouseButton1Click, function()
    if setclipboard then
        pcall(setclipboard, game.JobId)
        jobStatus.Text = "Job ID copiado!"
        jobStatus.TextColor3 = C.ACCENT
    else
        jobStatus.Text = game.JobId
        jobStatus.TextColor3 = C.MUTED
    end
end)

-- ==========================================
-- PÁGINA: WEBHOOK
-- ==========================================
pageTitle(pageWebhook, "Webhook")
sectionHeader(pageWebhook, "DISCORD")
local hookCard = newCard(pageWebhook, 42)
local hookBox = make("TextBox", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "https://discord.com/api/webhooks/...", Text = webhookUrl, TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, hookCard)
bind(hookBox, "TextColor3", "TEXT")
bind(hookBox, "PlaceholderColor3", "MUTED")

local hookStatus
createToggle(pageWebhook, "📨", "Enviar alertas", "Manda cada fruta encontrada pro Discord", webhookEnabled, function(s) webhookEnabled = s end)
local hookTest = accentButton(pageWebhook, "Enviar teste")
hookStatus = txt(pageWebhook, {Size = UDim2.new(1, 0, 0, 18), Font = Enum.Font.Gotham, Text = "", TextSize = 11, LayoutOrder = O()}, "MUTED")
txt(pageWebhook, {Size = UDim2.new(1, 0, 0, 28), Font = Enum.Font.Gotham, Text = "A URL fica salva no arquivo de config. Não compartilhe com ninguém.", TextSize = 9, TextWrapped = true, LayoutOrder = O()}, "MUTED")

connect(hookBox.FocusLost, function()
    webhookUrl = trimStr(hookBox.Text)
    hookBox.Text = webhookUrl
    saveSettings()
    if webhookUrl ~= "" and not validWebhook(webhookUrl) then
        hookStatus.Text = "URL inválida (use um webhook do Discord)."
        hookStatus.TextColor3 = RED
    else
        hookStatus.Text = ""
    end
end)
connect(hookTest.MouseButton1Click, function()
    webhookUrl = trimStr(hookBox.Text)
    hookStatus.Text = "Enviando..."
    hookStatus.TextColor3 = C.ACCENT
    task.spawn(function()
        local ok, msg = postWebhook("✅ Teste do Mars Hub", "Webhook configurado com sucesso!", nil)
        hookStatus.Text = msg
        hookStatus.TextColor3 = ok and C.ACCENT or RED
        if ok then saveSettings() end
    end)
end)

-- ==========================================
-- PÁGINA: TEMAS
-- ==========================================
local AplicarTema
pageTitle(pageTheme, "Temas")
sectionHeader(pageTheme, "APARÊNCIA")
for _, tema in ipairs({
    {Nome = "Padrão (Moon)", ID = "Padrao"},
    {Nome = "Neon Verde", ID = "NeonVerde"},
    {Nome = "Cyberpunk", ID = "Cyberpunk"},
    {Nome = "iOS Liquid Glass", ID = "iOS_Liquid"}
}) do
    local card = newCard(pageTheme, 44)
    local dot = make("Frame", {Position = UDim2.new(0, 14, 0.5, -7), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Temas[tema.ID].ACCENT, BorderSizePixel = 0}, card)
    corner(dot, 7)
    txt(card, {Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -90, 1, 0), Font = Enum.Font.GothamBold, Text = tema.Nome, TextSize = 12}, "TEXT")
    local check = txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.fromOffset(20, 44), Font = Enum.Font.GothamBold, Text = "✓", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right}, "ACCENT")
    onTheme(function() check.Visible = (TemaAtual == tema.ID) end)
    local click = make("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3}, card)
    connect(click.MouseButton1Click, function() AplicarTema(tema.ID) end)
end

-- ==========================================
-- DYNAMIC ISLAND
-- ==========================================
local ISLAND_W, ISLAND_H = 270, 52
-- container transparente: o brilho (glow) fica fora da pílula, por isso não corta (clip) os filhos
local island = make("Frame", {
    Name = "DynamicIsland", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14),
    Size = UDim2.fromOffset(ISLAND_H, ISLAND_H), BackgroundTransparency = 1, BorderSizePixel = 0,
    Visible = false, ZIndex = 20
}, gui)

do -- brilho em camadas (de fora pra dentro)
    local function glow(offset, transparency, z)
        local f = make("Frame", {Position = UDim2.fromOffset(-offset, -offset), Size = UDim2.new(1, offset * 2, 1, offset * 2), BackgroundTransparency = transparency, BorderSizePixel = 0, ZIndex = z}, island)
        bind(f, "BackgroundColor3", "ACCENT")
        corner(f, ISLAND_H / 2 + offset)
    end
    glow(10, 0.94, 1)
    glow(6, 0.88, 2)
    glow(3, 0.76, 3)
end

local islandBg = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.04, BorderSizePixel = 0, ZIndex = 4}, island)
bind(islandBg, "BackgroundColor3", "GLASS_BG")
corner(islandBg, ISLAND_H / 2)
bind(make("UIStroke", {Transparency = 0.05, Thickness = 1.5}, islandBg), "Color", "ACCENT")

-- degradê: some à esquerda e vai tingindo com a cor do tema para a direita
local islandTint = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 5}, island)
bind(islandTint, "BackgroundColor3", "ACCENT")
corner(islandTint, ISLAND_H / 2)
make("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.6)}), Rotation = 15}, islandTint)

local islandContent = make("CanvasGroup", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 6}, island)
make("UICorner", {CornerRadius = UDim.new(0, ISLAND_H / 2)}, islandContent)
local islandAvatar = createMarsIcon(islandContent, 36, {Position = UDim2.fromOffset(8, 8)})
bind(make("UIStroke", {Thickness = 1.5, Transparency = 0.1}, islandAvatar), "Color", "ACCENT")
txt(islandContent, {Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(115, 18), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 14}, "TEXT")
local islandText = txt(islandContent, {Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(115, 16), Font = Enum.Font.Gotham, Text = "Click to open", TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd}, "MUTED")

local ONLINE_GREEN = Color3.fromRGB(70, 215, 130)
local islandDot = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(178, 14), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = ONLINE_GREEN, BorderSizePixel = 0}, islandContent)
corner(islandDot, 3)
local onlineLabel = txt(islandContent, {Position = UDim2.fromOffset(188, 5), Size = UDim2.fromOffset(74, 18), Font = Enum.Font.GothamBold, Text = "ONLINE", TextSize = 10}, nil)
onlineLabel.TextColor3 = ONLINE_GREEN

do
    local function badge(text, x, w, accent)
        local bdg = make("Frame", {Position = UDim2.fromOffset(x, 28), Size = UDim2.fromOffset(w, 18), BackgroundTransparency = accent and 0.5 or 0.35, BorderSizePixel = 0}, islandContent)
        bind(bdg, "BackgroundColor3", accent and "ACCENT" or "GLASS_BG_2")
        corner(bdg, 9)
        if not accent then bind(make("UIStroke", {Transparency = 0.75, Thickness = 1}, bdg), "Color", "BORDER") end
        txt(bdg, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, Text = text, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center}, accent and "TEXT" or "MUTED")
    end
    badge("V16", 172, 44, true)
    badge("LCtrl", 220, 42, false)
end

local islandBtn = make("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 7}, island)

local function pulseIsland()
    tw(islandDot, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), {Size = UDim2.fromOffset(11, 11)})
end

-- ==========================================
-- MINIMIZAR / RESTAURAR / FECHAR
-- ==========================================
local isMinimized, animating = false, false
local restorePos = main.Position
local TI_IN = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
local TI_OUT = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local dragging, dragStart, startPos = false, nil, nil

local function minimize()
    if animating or isMinimized then return end
    animating, isMinimized, dragging = true, true, false
    restorePos = main.Position
    tw(blur, TweenInfo.new(0.3), {Size = 0})
    tw(main, TI_IN, {GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0, 25)})
    tw(mainScale, TI_IN, {Scale = 0.3})
    task.delay(0.36, function()
        if not running then return end
        main.Visible = false
        island.Size = UDim2.fromOffset(ISLAND_H, ISLAND_H)
        islandContent.GroupTransparency = 1
        island.Visible = true
        tw(island, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(ISLAND_W, ISLAND_H)})
        tw(islandContent, TweenInfo.new(0.35), {GroupTransparency = 0})
        task.delay(0.5, function() animating = false end)
    end)
end

local function restore()
    if animating or not isMinimized then return end
    animating, isMinimized = true, false
    tw(islandContent, TweenInfo.new(0.15), {GroupTransparency = 1})
    tw(island, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Size = UDim2.fromOffset(ISLAND_H, ISLAND_H)})
    task.delay(0.3, function()
        if not running then return end
        island.Visible = false
        main.Position = UDim2.new(0.5, 0, 0, 25)
        mainScale.Scale = 0.3
        main.GroupTransparency = 1
        main.Visible = true
        tw(blur, TweenInfo.new(0.3), {Size = 10})
        tw(main, TI_OUT, {GroupTransparency = 0, Position = restorePos})
        tw(mainScale, TI_OUT, {Scale = 1})
        task.delay(0.45, function() animating = false end)
    end)
end

connect(minimizeButton.MouseButton1Click, minimize)
connect(islandBtn.MouseButton1Click, restore)
connect(UserInputService.InputBegan, function(input, processed)
    if processed or not Hub.ready or not running then return end
    if input.KeyCode == Enum.KeyCode.LeftControl then
        if isMinimized then restore() else minimize() end
    end
end)

function Hub.close()
    if not running then return end
    running = false
    autoFindEnabled = false
    autoFindToken = autoFindToken + 1
    saveSettings()
    clearESP()
    tw(blur, TweenInfo.new(0.3), {Size = 0})
    tw(main, TI_IN, {GroupTransparency = 1})
    tw(mainScale, TI_IN, {Scale = 0.85})
    island.Visible = false
    task.delay(0.4, function()
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        blur:Destroy()
        flightTarget:Destroy()
        gui:Destroy()
    end)
end
connect(closeButton.MouseButton1Click, Hub.close)

-- Arrastar
connect(topbar.InputBegan, function(input)
    if animating or isMinimized then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true; dragStart = input.Position; startPos = main.Position
    end
end)
connect(UserInputService.InputChanged, function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
connect(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

-- ==========================================
-- TEMA (APLICAR)
-- ==========================================
function AplicarTema(nome)
    if not Temas[nome] then return end
    TemaAtual = nome
    C = Temas[nome]
    saveSettings()
    local info = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    for _, b in ipairs(themed) do
        if b[1] and b[1].Parent then tw(b[1], info, {[b[2]] = C[b[3]]}) end
    end
    tw(main, info, {BackgroundTransparency = C.Transparencia})
    for _, fn in ipairs(refreshers) do fn(false) end
end

-- ==========================================
-- BUSCA
-- ==========================================
local entries = {}
local function applyFilter()
    local q = string.lower(searchBox.Text)
    for _, t in ipairs(tabs) do
        t.btn.Visible = (q == "") or (string.find(string.lower(t.text), q, 1, true) ~= nil)
    end
    for obj, entry in pairs(entries) do
        entry.Visible = (q == "") or (string.find(string.lower(obj.Name), q, 1, true) ~= nil)
    end
end
connect(searchBox:GetPropertyChangedSignal("Text"), applyFilter)

-- ==========================================
-- LÓGICA DAS FRUTAS
-- ==========================================
local function notifyFruit(name)
    if not notificationsEnabled then return end
    pcall(function() StarterGui:SetCore("SendNotification", {Title = "Mars Hub", Text = "Fruta encontrada: " .. name, Duration = 5}) end)
end

local function getRoot(object)
    if not object or not object.Parent then return nil end
    local handle = object:FindFirstChild("Handle", true)
    if handle and handle:IsA("BasePart") then return handle end
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart then return object.PrimaryPart end
    for _, d in ipairs(object:GetDescendants()) do if d:IsA("BasePart") then return d end end
    return nil
end

local function isFruit(object)
    if not object or not object:IsDescendantOf(Workspace) then return false end
    if object == flightTarget or object.Name == "Mars_FlightTarget" then return false end
    if object:IsA("Model") and object:FindFirstChildOfClass("Humanoid") then return false end

    local name = string.lower(object.Name)
    local originalName = string.lower(tostring(object:GetAttribute("OriginalName") or ""))
    local hasFruitName = string.find(name, "fruit", 1, true) or string.find(originalName, "fruit", 1, true)
    local isWorkspaceTool = object:IsA("Tool") and object.Parent == Workspace
    local hasFruitRemote = isWorkspaceTool and object:FindFirstChild("EatRemote") ~= nil
    local namedFruitObject = (object:IsA("Tool") or object:IsA("Model") or object:IsA("BasePart")) and hasFruitName ~= nil

    return (isWorkspaceTool and (hasFruitName ~= nil or hasFruitRemote) or namedFruitObject) and getRoot(object) ~= nil
end

local function addESP(object)
    if not espEnabled or not isFruit(object) then return end
    local root = getRoot(object)
    if not root or not root:IsA("BasePart") then return end

    local billboard = root:FindFirstChild("MarsFruitESP")
    if not billboard then
        billboard = make("BillboardGui", {Name = "MarsFruitESP", Adornee = root, AlwaysOnTop = true, Size = UDim2.fromOffset(150, 30), StudsOffset = Vector3.new(0, 2, 0), MaxDistance = detectionRange}, root)
        make("TextLabel", {Name = "Label", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextColor3 = C.ACCENT, TextStrokeTransparency = 0.5, TextSize = 12, TextWrapped = true}, billboard)
    end
    billboard.MaxDistance = detectionRange
    local label = billboard:FindFirstChild("Label")
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    if label and pRoot then
        local dist = math.floor((pRoot.Position - root.Position).Magnitude / 3)
        label.Text = object.Name .. "\n[" .. dist .. " M]"
        label.TextColor3 = C.ACCENT
    end
end

function clearESP()
    for _, obj in ipairs(Workspace:GetChildren()) do
        local esp = obj:FindFirstChild("MarsFruitESP", true)
        if esp then esp:Destroy() end
    end
end

local function updateCount()
    local n = 0
    for _ in pairs(entries) do n = n + 1 end
    countValue.Text = n == 0 and "Nenhuma" or tostring(n)
    islandText.Text = n == 0 and "Click to open" or (n .. (n == 1 and " fruta" or " frutas") .. " • Click to open")
end

local function addListEntry(object)
    if knownFruits[object] then return end
    knownFruits[object] = true
    local entry = newCard(fruitList, 30)
    txt(entry, {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -84, 1, 0), Font = Enum.Font.GothamSemibold, Text = object.Name, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
    local soon = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(62, 20), BackgroundColor3 = OFF_COLOR, BackgroundTransparency = 0.3, BorderSizePixel = 0}, entry)
    corner(soon, 6)
    txt(soon, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, Text = "TP: em breve", TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center}, "MUTED")
    entries[object] = entry
    applyFilter()
    updateCount()
    pulseIsland()
    notifyFruit(object.Name)
    enqueueWebhook(object.Name)
end

function scanAll()
    for _, object in ipairs(Workspace:GetChildren()) do
        if isFruit(object) then
            addListEntry(object)
            if espEnabled then addESP(object) end
        end
    end
    local removed = false
    for obj, entry in pairs(entries) do
        if not obj.Parent or not isFruit(obj) then
            entry:Destroy()
            entries[obj] = nil
            knownFruits[obj] = nil
            removed = true
        end
    end
    if removed then updateCount() end
end

local visited = setmetatable({}, {__mode = "k"}) -- frutas já visitadas (ignoradas por um tempo)

local function getNearestFruit(any)
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    if not pRoot then return nil end
    local nearest, nearestDist = nil, math.huge
    local now = os.clock()
    for _, object in ipairs(Workspace:GetChildren()) do
        if isFruit(object) and (any or not (visited[object] and visited[object] > now)) then
            local root = getRoot(object)
            if root and root:IsA("BasePart") then
                local d = (pRoot.Position - root.Position).Magnitude
                if (any or d <= detectionRange) and d < nearestDist then nearest, nearestDist = object, d end
            end
        end
    end
    return nearest
end

-- TP direto (ignora o alcance)
function tpToFruit(object)
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    local tRoot = object and getRoot(object)
    if not pRoot or not tRoot then return false end
    pRoot.CFrame = CFrame.new(tRoot.Position + Vector3.new(0, 3, 0))
    pRoot.AssemblyLinearVelocity = Vector3.zero
    pRoot.AssemblyAngularVelocity = Vector3.zero
    setStatus("TP: " .. object.Name)
    return true
end

function tpNearest()
    local target = getNearestFruit(true)
    if not target then return false end
    return tpToFruit(target), target.Name
end

-- Voo sem ancorar o personagem.
-- (Antes o HumanoidRootPart ficava Anchored: a posição de peças ancoradas não replica pro
--  servidor, então o servidor nunca via o personagem na fruta e puxava ele de volta.)
local function travelToFruit(object, token)
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not pRoot or not humanoid or not getRoot(object) then return false end

    local oldPlatform = humanoid.PlatformStand
    humanoid.PlatformStand = true
    local colStates = {}
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then colStates[d] = d.CanCollide end
    end
    local noclip = RunService.Stepped:Connect(function()
        for part in pairs(colStates) do
            if part.Parent then part.CanCollide = false end
        end
    end)
    local function release()
        noclip:Disconnect()
        if humanoid and humanoid.Parent then humanoid.PlatformStand = oldPlatform end
        if pRoot and pRoot.Parent then
            pRoot.AssemblyLinearVelocity = Vector3.zero
            pRoot.AssemblyAngularVelocity = Vector3.zero
        end
        for part, state in pairs(colStates) do
            if part and part.Parent then part.CanCollide = state end
        end
    end
    local function gone() return not object:IsDescendantOf(Workspace) end
    local function aborted()
        return not running or not autoFindEnabled or token ~= autoFindToken
            or not pRoot.Parent or humanoid.Health <= 0
    end

    -- FASE 1: voar até a fruta (seguindo a posição real dela a cada frame)
    while true do
        if aborted() or gone() then release(); return false end
        local tRoot = getRoot(object)
        if not tRoot then release(); return false end
        local goal = tRoot.Position
        local dt = RunService.Heartbeat:Wait()
        local cur = pRoot.Position
        local diff = goal - cur
        local dist = diff.Magnitude
        local step = flightSpeed * dt
        local rot = pRoot.CFrame.Rotation
        if dist <= math.max(step, 1) then
            pRoot.CFrame = CFrame.new(goal) * rot
            break
        end
        pRoot.CFrame = CFrame.new(cur + diff.Unit * step) * rot
        pRoot.AssemblyLinearVelocity = Vector3.zero
        pRoot.AssemblyAngularVelocity = Vector3.zero
    end

    -- FASE 2: ficar em cima da fruta até ela sumir do mapa (= foi pega)
    local picked = false
    local t0, lastTouch = os.clock(), 0
    while os.clock() - t0 < 2.5 do
        if aborted() then break end
        if gone() then picked = true; break end
        local tRoot = getRoot(object)
        if not tRoot then break end
        pRoot.CFrame = CFrame.new(tRoot.Position) * pRoot.CFrame.Rotation
        pRoot.AssemblyLinearVelocity = Vector3.zero
        pRoot.AssemblyAngularVelocity = Vector3.zero
        if firetouchinterest and os.clock() - lastTouch > 0.25 then
            lastTouch = os.clock()
            pcall(function()
                firetouchinterest(pRoot, tRoot, 0)
                firetouchinterest(pRoot, tRoot, 1)
            end)
        end
        RunService.Heartbeat:Wait()
    end
    release()
    return picked or gone()
end

do
    local function heldFruits()
        local list = {}
        local function scan(container)
            if not container then return end
            for _, t in ipairs(container:GetChildren()) do
                if t:IsA("Tool") and (t:FindFirstChild("EatRemote") or string.find(string.lower(t.Name), "fruit", 1, true)) then
                    table.insert(list, t)
                end
            end
        end
        scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
        scan(LocalPlayer.Character)
        return list
    end

    -- tenta guardar no inventário; retorna true se não sobrou nenhuma fruta na mão
    local function tryStoreFruits()
        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local commF = remotes and remotes:FindFirstChild("CommF_")
        if commF then
            for _, tool in ipairs(heldFruits()) do
                local done = false
                task.spawn(function()
                    pcall(function() commF:InvokeServer("StoreFruit", tool:GetAttribute("OriginalName") or tool.Name, tool) end)
                    done = true
                end)
                local w = os.clock()
                while not done and os.clock() - w < 3 do task.wait(0.1) end
            end
            task.wait(0.4)
        end
        return #heldFruits() == 0
    end

    local function setFind(text)
        setStatus(text)
        if hopStatus then hopStatus.Text = text end
    end

    local function findLoop(my)
        local function alive() return running and autoFindEnabled and my == autoFindToken end
        local blocked = false -- inventário cheio / já tem a fruta: só troca de servidor
        while alive() do
            local target = (not blocked) and getNearestFruit() or nil
            if target and target.Parent then
                setFind("Coletando " .. target.Name)
                local picked = travelToFruit(target, my)
                if not alive() then break end
                if picked then
                    task.wait(0.4)
                    if tryStoreFruits() then
                        setFind("Guardada ✓")
                    else
                        blocked = true
                        setFind("Inventário cheio")
                    end
                elseif target:IsDescendantOf(Workspace) then
                    visited[target] = os.clock() + 600 -- não deu pra pegar (provavelmente já tem): ignora
                    setFind("Não pegou, pulando")
                end
                task.wait(0.3)
            else
                local interrupted = false
                for t = hopTimerValue, 1, -1 do
                    if not alive() then return end
                    if not blocked and getNearestFruit() then interrupted = true; break end
                    setFind("Hop em " .. t .. "s")
                    task.wait(1)
                end
                if not interrupted and alive() then
                    setFind("Trocando de servidor")
                    performServerHop()
                    task.wait(8)
                end
            end
        end
    end

    function startAutoFind()
        autoFindEnabled = true
        autoFindToken = autoFindToken + 1
        setFind("Procurando...")
        task.spawn(findLoop, autoFindToken)
    end

    function stopAutoFind()
        autoFindEnabled = false
        autoFindToken = autoFindToken + 1
        setStatus("Parado")
        if hopStatus then hopStatus.Text = "Desativado" end
    end
end

local scanClock = 0
connect(RunService.Heartbeat, function(dt)
    if not running then return end
    scanClock = scanClock + dt
    if scanClock >= 0.25 then scanClock = 0; scanAll() end
end)

-- ==========================================
-- INICIAR  (loading -> key -> loading -> hub)
-- ==========================================
setTab(1, true)
scanAll()
updateCount()

do
    local FADE_IN = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local FADE_OUT = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

    local function splashIn()
        Splash.frame.Visible = true
        Splash.fill.Size = UDim2.fromScale(0, 1)
        Splash.status.Text = ""
        tw(blur, TweenInfo.new(0.6), {Size = 24})
        tw(Splash.frame, FADE_IN, {BackgroundTransparency = 0.35})
        tw(Splash.icon, FADE_IN, {GroupTransparency = 0})
        tw(Splash.title, FADE_IN, {TextTransparency = 0})
        tw(Splash.track, FADE_IN, {BackgroundTransparency = 0.85})
        tw(Splash.fill, FADE_IN, {BackgroundTransparency = 0})
        task.wait(0.6)
    end

    local function splashRun(steps)
        for _, st in ipairs(steps) do
            if not running then return false end
            Splash.status.Text = st[2]
            tw(Splash.status, TweenInfo.new(0.25), {TextTransparency = 0.7})
            tw(Splash.fill, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.fromScale(st[1], 1)})
            task.wait(0.6)
        end
        task.wait(0.15)
        return running
    end

    local function splashOut()
        tw(Splash.frame, FADE_OUT, {BackgroundTransparency = 1})
        tw(Splash.icon, FADE_OUT, {GroupTransparency = 1})
        tw(Splash.title, FADE_OUT, {TextTransparency = 1})
        tw(Splash.track, FADE_OUT, {BackgroundTransparency = 1})
        tw(Splash.fill, FADE_OUT, {BackgroundTransparency = 1})
        tw(Splash.status, FADE_OUT, {TextTransparency = 1})
        task.delay(0.6, function()
            if Splash.frame and Splash.frame.Parent then Splash.frame.Visible = false end
        end)
    end

    local function revealHub()
        splashOut()
        tw(blur, TweenInfo.new(0.5), {Size = 10})
        main.Visible = true
        Hub.ready = true
        tw(main, TI_OUT, {GroupTransparency = 0})
        tw(mainScale, TI_OUT, {Scale = 1})
        task.wait(0.6)
        if Splash.frame then Splash.frame:Destroy() end
        if running and autoFindEnabled then startAutoFind() end
    end

    -- janela de key: mesmo estilo da janela principal
    local function buildKeyWindow()
        local win = make("CanvasGroup", {
            Name = "KeyWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(380, 272), BackgroundTransparency = C.Transparencia, BorderSizePixel = 0,
            GroupTransparency = 1, ZIndex = 6, Visible = false
        }, gui)
        bind(win, "BackgroundColor3", "GLASS_BG")
        corner(win, 14)
        bind(make("UIStroke", {Transparency = 0.85, Thickness = 1}, win), "Color", "BORDER")
        local scale = make("UIScale", {Scale = 0.88}, win)

        local top = make("Frame", {Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1}, win)
        createMarsIcon(top, 34, {Position = UDim2.fromOffset(15, 11)})
        txt(top, {Position = UDim2.fromOffset(58, 9), Size = UDim2.fromOffset(160, 18), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 14}, "TEXT")
        txt(top, {Position = UDim2.fromOffset(58, 28), Size = UDim2.fromOffset(160, 14), Font = Enum.Font.GothamSemibold, Text = "[Key System]", TextSize = 10}, "MUTED")
        local kClose = make("TextButton", {Position = UDim2.new(1, -34, 0.5, -12), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "×", TextSize = 20, AutoButtonColor = false}, top)
        bind(kClose, "TextColor3", "MUTED")
        connect(kClose.MouseEnter, function() tw(kClose, TweenInfo.new(0.15), {TextColor3 = RED}) end)
        connect(kClose.MouseLeave, function() tw(kClose, TweenInfo.new(0.15), {TextColor3 = C.MUTED}) end)
        connect(kClose.MouseButton1Click, Hub.close)
        local line = make("Frame", {Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0}, win)
        bind(line, "BackgroundColor3", "BORDER")

        local body = make("Frame", {Position = UDim2.fromOffset(0, 57), Size = UDim2.new(1, 0, 1, -57), BackgroundTransparency = 1}, win)
        make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, body)
        make("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14)}, body)

        pageTitle(body, "Validar Key")
        sectionHeader(body, "ACESSO")
        local card = newCard(body, 42)
        local box = make("TextBox", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Cole sua key aqui...", Text = "", TextSize = 12, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, card)
        bind(box, "TextColor3", "TEXT")
        bind(box, "PlaceholderColor3", "MUTED")
        local btn = accentButton(body, "Validar Key")
        local status = txt(body, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Gotham, Text = "", TextSize = 11, LayoutOrder = O()}, "MUTED")

        return {win = win, scale = scale, box = box, btn = btn, status = status}
    end

    task.spawn(function()
        splashIn()
        if not splashRun({
            {0.25, "Iniciando..."},
            {0.55, "Carregando módulos"},
            {0.82, "Processando configurações"},
            {1, "Preparando interface"},
        }) then return end

        if savedKey ~= VALID_KEY then
            -- TELA DE KEY
            splashOut()
            local K = buildKeyWindow()
            tw(blur, TweenInfo.new(0.5), {Size = 18})
            K.win.Visible = true
            tw(K.win, TI_OUT, {GroupTransparency = 0})
            tw(K.scale, TI_OUT, {Scale = 1})

            local validated = false
            local function submit()
                if validated or not running then return end
                local k = trimStr(K.box.Text)
                if k == "" then
                    K.status.Text = "Digite a key."
                    K.status.TextColor3 = RED
                elseif k == VALID_KEY then
                    validated = true
                    K.status.Text = "Key válida!"
                    K.status.TextColor3 = C.ACCENT
                else
                    K.status.Text = "Key inválida."
                    K.status.TextColor3 = RED
                    task.spawn(function()
                        for _, dx in ipairs({-7, 7, -4, 4, 0}) do
                            tw(K.win, TweenInfo.new(0.04), {Position = UDim2.new(0.5, dx, 0.5, 0)})
                            task.wait(0.045)
                        end
                    end)
                end
            end
            connect(K.btn.MouseButton1Click, submit)
            connect(K.box.FocusLost, function(enter) if enter then submit() end end)

            while running and not validated do task.wait(0.1) end
            if not running then return end

            savedKey = VALID_KEY
            saveSettings()
            task.wait(0.5)
            tw(K.win, TI_IN, {GroupTransparency = 1})
            tw(K.scale, TI_IN, {Scale = 0.92})
            task.wait(0.4)
            K.win:Destroy()

            -- SEGUNDO LOADING (pós-validação)
            splashIn()
            if not splashRun({
                {0.3, "Validando key..."},
                {0.6, "Key aprovada"},
                {0.85, "Carregando interface"},
                {1, "Abrindo Mars Hub"},
            }) then return end
        end

        revealHub()
    end)
end
