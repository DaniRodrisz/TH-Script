-- Mars Hub (V2 - by Dax)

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
local GUI_NAME = "Mars_Hub_V2"

-- ==========================================
-- TEMAS
-- ==========================================
local Temas = {
    Padrao = {
        ACCENT = Color3.fromRGB(220, 224, 232),
        GLASS_BG = Color3.fromRGB(20, 20, 22),
        GLASS_BG_2 = Color3.fromRGB(32, 32, 36),
        TEXT = Color3.fromRGB(242, 243, 246),
        MUTED = Color3.fromRGB(150, 152, 160),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.04,
        TabSel = Color3.fromRGB(48, 49, 54),
        TabSelT = 0.15
    },
    NeonVerde = {
        ACCENT = Color3.fromRGB(0, 255, 120),
        GLASS_BG = Color3.fromRGB(10, 20, 15),
        GLASS_BG_2 = Color3.fromRGB(18, 36, 27),
        TEXT = Color3.fromRGB(210, 255, 225),
        MUTED = Color3.fromRGB(115, 185, 140),
        BORDER = Color3.fromRGB(0, 255, 120),
        Transparencia = 0.06,
        TabSel = Color3.fromRGB(22, 52, 36),
        TabSelT = 0.2
    },
    Cyberpunk = {
        ACCENT = Color3.fromRGB(255, 45, 155),
        GLASS_BG = Color3.fromRGB(20, 12, 26),
        GLASS_BG_2 = Color3.fromRGB(38, 22, 48),
        TEXT = Color3.fromRGB(255, 242, 130),
        MUTED = Color3.fromRGB(185, 125, 205),
        BORDER = Color3.fromRGB(0, 255, 255),
        Transparencia = 0.06,
        TabSel = Color3.fromRGB(62, 26, 72),
        TabSelT = 0.2
    },
    iOS_Liquid = {
        ACCENT = Color3.fromRGB(225, 232, 245),
        GLASS_BG = Color3.fromRGB(24, 26, 30),
        GLASS_BG_2 = Color3.fromRGB(54, 58, 64),
        TEXT = Color3.fromRGB(255, 255, 255),
        MUTED = Color3.fromRGB(190, 196, 205),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.35,
        Blur = 20,
        Gloss = true,
        TabSel = Color3.fromRGB(75, 80, 88),
        TabSelT = 0.35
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

local OFF_COLOR = Color3.fromRGB(68, 70, 78)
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

-- Ícone de Marte limpo (círculo + gradiente + calota limpa)
local function createMarsIcon(parent, size, props)
    local p = {Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0}
    for k, v in pairs(props or {}) do p[k] = v end
    local icon = make("Frame", p, parent)
    corner(icon, size / 2)
    local base = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0}, icon)
    corner(base, size / 2)
    make("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(246, 152, 98), Color3.fromRGB(132, 46, 30)),
        Rotation = 45
    }, base)
    local cap = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08),
        Size = UDim2.fromScale(0.34, 0.11), BackgroundColor3 = Color3.fromRGB(252, 245, 240),
        BackgroundTransparency = 0.12, BorderSizePixel = 0
    }, icon)
    corner(cap, size)
    return icon
end

-- ==========================================
-- JANELA PRINCIPAL (ESTILO TOP-BAR + 2 COLUNAS)
-- ==========================================
local gui = make("ScreenGui", {Name = GUI_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999, IgnoreGuiInset = true}, parentGui)

-- Splash
local Splash = {}
Splash.frame = make("Frame", {Name = "Splash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 10, 12), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 100, Active = true}, gui)
Splash.icon = createMarsIcon(Splash.frame, 56, {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -80), ZIndex = 101})
Splash.title = make("TextLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -14), Size = UDim2.fromOffset(300, 50), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Mars Hub", TextColor3 = WHITE, TextSize = 36, TextTransparency = 1, ZIndex = 101}, Splash.frame)
Splash.track = make("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 22), Size = UDim2.fromOffset(180, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 101}, Splash.frame)
corner(Splash.track, 1)
Splash.fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.ACCENT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 102}, Splash.track)
corner(Splash.fill, 1)
Splash.status = make("TextLabel", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 34), Size = UDim2.fromOffset(300, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "", TextColor3 = WHITE, TextSize = 10, TextTransparency = 1, ZIndex = 101}, Splash.frame)

local WIN_W, WIN_H = 680, 380
local main = make("CanvasGroup", {
    Name = "MainWindow", AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(WIN_W, WIN_H),
    BackgroundTransparency = C.Transparencia, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 5, Visible = false
}, gui)
bind(main, "BackgroundColor3", "GLASS_BG")
corner(main, 16)
local mainStroke = make("UIStroke", {Transparency = 0.86, Thickness = 1}, main)
bind(mainStroke, "Color", "BORDER")
local mainScale = make("UIScale", {Scale = 0.88}, main)

local mainSheen = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 1, Visible = false}, main)
make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0.84), NumberSequenceKeypoint.new(0.22, 0.94),
    NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 0.93)
})}, mainSheen)
local rimGradient = make("UIGradient", {Rotation = 35, Enabled = false, Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.65),
    NumberSequenceKeypoint.new(0.7, 0.65), NumberSequenceKeypoint.new(1, 0.1)
})}, mainStroke)
onTheme(function()
    local gloss = C.Gloss == true
    mainSheen.Visible = gloss
    rimGradient.Enabled = gloss
    tw(mainStroke, TweenInfo.new(0.4), {Thickness = gloss and 1.5 or 1, Transparency = gloss and 0.2 or 0.86})
end)

-- ==========================================
-- ÍCONES GEOMÉTRICOS LIMPOS (SEM TRAÇO TREMIDO)
-- ==========================================
local ICONS = {}

ICONS.dot = {
    rings = {{12, 12, 5.5}},
    dots = {{12, 12, 3.2}}
}

ICONS.info = {
    rings = {{12, 12, 8.5}},
    bars = {{12, 14.5, 2.2, 5.5, 1.1}},
    dots = {{12, 7.6, 2.6}}
}

ICONS.user = {
    rings = {{12, 8.2, 3.6}},
    bars = {{12, 16.5, 11, 5.2, 2.5}}
}

ICONS.nav = {
    tris = {
        {12, 3.5, 20, 20.5, 12, 16},
        {12, 3.5, 12, 16, 4, 20.5}
    }
}

ICONS.apple = {
    rings = {{12, 13.5, 6.8}},
    bars = {
        {12, 5.2, 2.2, 3.5, 1.1},
        {13.8, 4.4, 4.2, 2.0, 1.0}
    }
}

ICONS.box = {
    bars = {
        {12, 6.2, 17, 3.4, 1.2},
        {12, 14.2, 14.6, 8.6, 1.6},
        {12, 13.5, 5.2, 2.0, 1.0}
    }
}

ICONS.tag = {
    bars = {
        {12.5, 12.5, 11.5, 11.5, 2.2},
        {15.5, 8.5, 2.4, 2.4, 1.2}
    },
    rings = {{12.5, 12.5, 6.8}},
    dots = {{15.5, 8.5, 2.4}}
}

ICONS.timer = {
    rings = {{12, 12.8, 7.5}},
    bars = {
        {12, 4.2, 5.4, 2.0, 1.0},
        {12, 10.2, 2.0, 4.5, 1.0},
        {14.2, 14.2, 3.6, 2.0, 1.0}
    }
}

ICONS.search = {
    rings = {{10.5, 10.5, 5.8}},
    segs = {{14.8, 14.8, 19.5, 19.5, 2.4}}
}

ICONS.bolt = {
    tris = {
        {13.5, 3, 6.5, 13, 12, 13},
        {12, 11, 17.5, 11, 10.5, 21}
    }
}

ICONS.pin = {
    rings = {{12, 9.5, 5.8}},
    tris = {{7.2, 12.2, 16.8, 12.2, 12, 20.5}},
    dots = {{12, 9.5, 2.6}}
}

ICONS.eye = {
    rings = {{12, 12, 6.8}},
    dots = {{12, 12, 3.8}}
}

ICONS.refresh = {
    rings = {{12, 12, 7.2}},
    tris = {{16.8, 4.5, 20.5, 8.2, 15.2, 9.2}}
}

ICONS.idcard = {
    bars = {
        {12, 12, 17.5, 12.5, 2.4},
        {15.2, 9.8, 4.5, 2.0, 1.0},
        {15.2, 13.8, 4.5, 2.0, 1.0}
    },
    dots = {{8.6, 11.2, 2.6}},
    rings = {{8.6, 14.8, 2.4}}
}

ICONS.send = {
    tris = {{4.5, 5.5, 20, 12, 4.5, 18.5}}
}

ICONS.signal = {
    dots = {{12, 12, 3.2}},
    rings = {{12, 12, 6.2}, {12, 12, 9.2}}
}

ICONS.bell = {
    rings = {{12, 11, 5.8}},
    bars = {{12, 16.8, 13.5, 2.4, 1.2}},
    dots = {{12, 19.8, 2.6}}
}

ICONS.chart = {
    bars = {
        {7.5, 15.5, 3.2, 7.5, 1.2},
        {12, 12.5, 3.2, 13.5, 1.2},
        {16.5, 14.5, 3.2, 9.5, 1.2}
    }
}

ICONS.planet = {
    rings = {{12, 12, 5.2}},
    bars = {{12, 12, 18.5, 3.2, 1.6}}
}

local GLYPHS = {
    ["ℹ"] = "info", ["👤"] = "user", ["🧭"] = "nav", ["🍎"] = "apple",
    ["🆔"] = "idcard", ["📨"] = "send", ["🔁"] = "refresh", ["📦"] = "box", ["🏷"] = "tag",
    ["📊"] = "chart", ["⏱"] = "timer", ["🔎"] = "search", ["⚡"] = "bolt", ["📍"] = "pin",
    ["👁"] = "eye", ["📡"] = "signal", ["🔔"] = "bell", ["🪐"] = "planet", ["🔍"] = "search",
}

local function createIcon(parent, name, size, props)
    local def = ICONS[name] or ICONS.dot
    local holder = make("Frame", {Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0}, parent)
    for k, v in pairs(props or {}) do holder[k] = v end
    local s = size / 24
    local strokeTh = math.max(1.4, size / 13.5)
    local parts = {}

    local function addPart(inst, isFill)
        table.insert(parts, {inst = inst, fill = isFill})
    end

    for _, r in ipairs(def.rings or {}) do
        local rad = r[3] * s
        local f = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(r[1] * s, r[2] * s),
            Size = UDim2.fromOffset(rad * 2, rad * 2),
            BackgroundTransparency = 1,
            BorderSizePixel = 0
        }, holder)
        corner(f, rad)
        addPart(make("UIStroke", {Thickness = strokeTh}, f), false)
    end

    for _, b in ipairs(def.bars or {}) do
        local f = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(b[1] * s, b[2] * s),
            Size = UDim2.fromOffset(math.max(2, b[3] * s), math.max(2, b[4] * s)),
            BorderSizePixel = 0
        }, holder)
        corner(f, (b[5] or 1) * s)
        addPart(f, true)
    end

    for _, sg in ipairs(def.segs or {}) do
        local dx, dy = (sg[3] - sg[1]) * s, (sg[4] - sg[2]) * s
        local len = math.sqrt(dx * dx + dy * dy)
        local th = math.max(1.6, (sg[5] or 2.2) * s)
        local f = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset((sg[1] + sg[3]) * 0.5 * s, (sg[2] + sg[4]) * 0.5 * s),
            Size = UDim2.fromOffset(len + th * 0.4, th),
            Rotation = math.deg(math.atan2(dy, dx)),
            BorderSizePixel = 0
        }, holder)
        corner(f, th * 0.5)
        addPart(f, true)
    end

    for _, d in ipairs(def.dots or {}) do
        local dia = math.max(2.4, (d[3] or 2.8) * s)
        local f = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(d[1] * s, d[2] * s),
            Size = UDim2.fromOffset(dia, dia),
            BorderSizePixel = 0
        }, holder)
        corner(f, dia * 0.5)
        addPart(f, true)
    end

    for _, tr in ipairs(def.tris or {}) do
        local ax, ay = tr[1] * s, tr[2] * s
        local bx, by = tr[3] * s, tr[4] * s
        local cx, cy = tr[5] * s, tr[6] * s
        local minX = math.min(ax, bx, cx)
        local minY = math.min(ay, by, cy)
        local w = math.max(3, math.max(ax, bx, cx) - minX)
        local h = math.max(3, math.max(ay, by, cy) - minY)
        local f = make("Frame", {
            Position = UDim2.fromOffset(minX, minY),
            Size = UDim2.fromOffset(w, h),
            BorderSizePixel = 0
        }, holder)
        corner(f, math.min(w, h) * 0.35)
        addPart(f, true)
    end

    local function paint(color, info)
        for _, p in ipairs(parts) do
            local prop = p.fill and "BackgroundColor3" or "Color"
            if info then tw(p.inst, info, {[prop] = color}) else p.inst[prop] = color end
        end
    end
    paint(C.ACCENT, nil)
    return {frame = holder, paint = paint}
end

-- ==========================================
-- TOPBAR SUPERIOR (LOGO + SUBTÍTULO + BUSCA + CONTROLES)
-- ==========================================
local TOP_H = 50
local TAB_BAR_H = 38
local BODY_TOP = TOP_H + TAB_BAR_H

local topbar = make("Frame", {Name = "Topbar", Size = UDim2.new(1, 0, 0, TOP_H), BackgroundTransparency = 1}, main)
createMarsIcon(topbar, 30, {Position = UDim2.fromOffset(14, 10)})
txt(topbar, {Position = UDim2.fromOffset(50, 8), Size = UDim2.fromOffset(110, 16), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 14}, "TEXT")
local verBadge = make("Frame", {Position = UDim2.fromOffset(116, 10), Size = UDim2.fromOffset(26, 14), BackgroundTransparency = 0.2, BorderSizePixel = 0}, topbar)
bind(verBadge, "BackgroundColor3", "GLASS_BG_2")
corner(verBadge, 4)
txt(verBadge, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, Text = "V2", TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center}, "MUTED")

txt(topbar, {Position = UDim2.fromOffset(50, 25), Size = UDim2.fromOffset(150, 14), Font = Enum.Font.Gotham, Text = "[Fruit Notifier]", TextSize = 10}, "MUTED")

local searchFrame = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -74, 0.5, 0), Size = UDim2.fromOffset(175, 26), BackgroundTransparency = 0.25, BorderSizePixel = 0}, topbar)
bind(searchFrame, "BackgroundColor3", "GLASS_BG_2")
corner(searchFrame, 7)
bind(make("UIStroke", {Transparency = 0.88, Thickness = 1}, searchFrame), "Color", "BORDER")
local searchIc = createIcon(searchFrame, "search", 13, {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0)})
onTheme(function(instant) searchIc.paint(C.MUTED, (not instant) and TweenInfo.new(0.25) or nil) end)
local searchBox = make("TextBox", {Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -31, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Search...", Text = "", TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, searchFrame)
bind(searchBox, "TextColor3", "TEXT")
bind(searchBox, "PlaceholderColor3", "MUTED")

local minimizeButton = make("TextButton", {Position = UDim2.new(1, -56, 0.5, -11), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "—", TextSize = 13, AutoButtonColor = false}, topbar)
bind(minimizeButton, "TextColor3", "MUTED")
local closeButton = make("TextButton", {Position = UDim2.new(1, -30, 0.5, -11), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "×", TextSize = 18, AutoButtonColor = false}, topbar)
bind(closeButton, "TextColor3", "MUTED")

for _, b in ipairs({minimizeButton, closeButton}) do
    connect(b.MouseEnter, function() tw(b, TweenInfo.new(0.15), {TextColor3 = (b == closeButton) and RED or C.TEXT}) end)
    connect(b.MouseLeave, function() tw(b, TweenInfo.new(0.15), {TextColor3 = C.MUTED}) end)
end

-- ==========================================
-- BARRA DE ABAS HORIZONTAL (ESTILO MOON HUB V3)
-- ==========================================
local tabBar = make("Frame", {Name = "TabBar", Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.new(1, 0, 0, TAB_BAR_H), BackgroundTransparency = 1}, main)
local topLine = make("Frame", {Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0}, tabBar)
bind(topLine, "BackgroundColor3", "BORDER")
local bottomTabLine = make("Frame", {Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0}, tabBar)
bind(bottomTabLine, "BackgroundColor3", "BORDER")

local nav = make("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -1), BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
    ScrollingDirection = Enum.ScrollingDirection.X
}, tabBar)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center}, nav)
make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, nav)

-- ==========================================
-- PÁGINAS DE DUAS COLUNAS (ESQUERDA + DIREITA)
-- ==========================================
local function createPage()
    local page = make("ScrollingFrame", {
        Position = UDim2.fromOffset(0, BODY_TOP), Size = UDim2.new(1, 0, 1, -BODY_TOP),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false
    }, main)
    bind(page, "ScrollBarImageColor3", "ACCENT")
    make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14)}, page)

    local cols = make("Frame", {Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, page)
    make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, cols)

    local left = make("Frame", {Name = "LeftCol", Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1}, cols)
    make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, left)

    local right = make("Frame", {Name = "RightCol", Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2}, cols)
    make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, right)

    return page, left, right
end

local pageInfo, infoL, infoR = createPage()
local pageFruit, fruitL, fruitR = createPage()
local pageStock, stockL, stockR = createPage()
local pageFind, findL, findR = createPage()
local pageHop, hopL, hopR = createPage()
local pageJob, jobL, jobR = createPage()
local pageWebhook, hookL, hookR = createPage()

-- ==========================================
-- ABAS SUPERIORES (PILL TABS)
-- ==========================================
local tabs, currentTab = {}, 1
local function paintTabs(instant)
    local info = instant and TweenInfo.new(0) or TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    for i, t in ipairs(tabs) do
        local active = (i == currentTab)
        tw(t.btn, info, {BackgroundColor3 = C.TabSel or C.GLASS_BG_2, BackgroundTransparency = active and (C.TabSelT or 0.15) or 1})
        tw(t.stroke, info, {Transparency = active and 0.78 or 1})
        t.icon.paint(active and C.TEXT or C.MUTED, info)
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
                    t.page.Position = UDim2.fromOffset(0, BODY_TOP + 8)
                    tw(t.page, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(0, BODY_TOP)})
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
    local w = math.max(76, TextService:GetTextSize(text, 11, Enum.Font.GothamSemibold, Vector2.new(200, 30)).X + 34)
    local btn = make("TextButton", {Size = UDim2.fromOffset(w, 26), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = O()}, nav)
    corner(btn, 7)
    local st = make("UIStroke", {Transparency = 1, Thickness = 1}, btn)
    bind(st, "Color", "BORDER")

    local ic = createIcon(btn, GLYPHS[icon] or "dot", 14, {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0)})
    local lb = txt(btn, {Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -29, 1, 0), Font = Enum.Font.GothamSemibold, Text = text, TextSize = 11}, nil)
    table.insert(tabs, {btn = btn, stroke = st, icon = ic, label = lb, page = page, text = text})
    connect(btn.MouseButton1Click, function() setTab(idx, false) end)
end

createTab("ℹ", "Info", pageInfo)
createTab("🍎", "Fruits", pageFruit)
createTab("📦", "Stock", pageStock)
createTab("🧭", "Hop", pageFind)
createTab("🔁", "Hop Settings", pageHop)
createTab("🆔", "Job ID", pageJob)
createTab("📨", "Webhook", pageWebhook)
onTheme(paintTabs)

-- ==========================================
-- COMPONENTES DE CARTÃO (ESTILO MOON HUB V3)
-- ==========================================
local function sectionHeader(parent, text)
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = O()}, parent)
    txt(f, {Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -4, 1, 0), Font = Enum.Font.GothamBold, Text = text, TextSize = 11}, "TEXT")
end

local function newCard(parent, height)
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 0.28, BorderSizePixel = 0, LayoutOrder = O()}, parent)
    bind(f, "BackgroundColor3", "GLASS_BG_2")
    corner(f, 10)
    bind(make("UIStroke", {Transparency = 0.88, Thickness = 1}, f), "Color", "BORDER")
    return f
end

local function iconBox(card, glyph)
    local box = make("Frame", {Position = UDim2.new(0, 10, 0.5, -14), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 0.86, BorderSizePixel = 0}, card)
    bind(box, "BackgroundColor3", "ACCENT")
    corner(box, 7)
    local ic = createIcon(box, GLYPHS[glyph] or "dot", 16, {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5)})
    onTheme(function(instant)
        ic.paint(C.ACCENT, (not instant) and TweenInfo.new(0.3) or nil)
    end)
end

local function cardTexts(card, title, desc, rightReserve)
    txt(card, {Position = UDim2.fromOffset(46, 8), Size = UDim2.new(1, -(46 + rightReserve), 0, 15), Font = Enum.Font.GothamBold, Text = title, TextSize = 11.5, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
    txt(card, {Position = UDim2.fromOffset(46, 24), Size = UDim2.new(1, -(46 + rightReserve), 0, 14), Font = Enum.Font.Gotham, Text = desc, TextSize = 9.5, TextTruncate = Enum.TextTruncate.AtEnd}, "MUTED")
end

local function createToggle(parent, glyph, title, desc, initial, callback)
    local card = newCard(parent, 48)
    iconBox(card, glyph)
    cardTexts(card, title, desc, 58)
    local bg = make("Frame", {Position = UDim2.new(1, -48, 0.5, -10), Size = UDim2.fromOffset(38, 20), BorderSizePixel = 0}, card)
    corner(bg, 10)
    local dot = make("Frame", {Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, BorderSizePixel = 0}, bg)
    corner(dot, 7)
    local state = initial
    local function paint(instant)
        local info = instant and TweenInfo.new(0) or TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        tw(bg, info, {BackgroundColor3 = state and C.ACCENT or OFF_COLOR})
        tw(dot, info, {Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)})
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
    local card = newCard(parent, 48)
    iconBox(card, glyph)
    cardTexts(card, title, desc, 130)
    return txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(122, 48), Font = Enum.Font.GothamBold, Text = value, TextSize = 10.5, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd}, "ACCENT")
end

local function textCard(parent, text)
    local card = newCard(parent, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.Size = UDim2.new(1, 0, 0, 0)
    make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9)}, card)
    txt(card, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Gotham, Text = text, TextSize = 10.5, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, RichText = true}, "TEXT")
    return card
end

local function accentButton(parent, text)
    local b = make("TextButton", {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 0.15, BorderSizePixel = 0, Font = Enum.Font.GothamBold, Text = text, TextColor3 = Color3.fromRGB(20, 20, 24), TextSize = 11.5, AutoButtonColor = false, LayoutOrder = O()}, parent)
    bind(b, "BackgroundColor3", "ACCENT")
    corner(b, 8)
    connect(b.MouseButton1Down, function() tw(b, TweenInfo.new(0.1), {BackgroundTransparency = 0.35}) end)
    connect(b.MouseButton1Up, function() tw(b, TweenInfo.new(0.2), {BackgroundTransparency = 0.15}) end)
    connect(b.MouseLeave, function() tw(b, TweenInfo.new(0.2), {BackgroundTransparency = 0.15}) end)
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
            postWebhook("Fruta encontrada", "**" .. name .. "**", {
                {name = "Jogador", value = LocalPlayer.Name, inline = true},
                {name = "Players", value = #Players:GetPlayers() .. "/" .. Players.MaxPlayers, inline = true},
                {name = "Job ID", value = "`" .. game.JobId .. "`", inline = false},
            })
            task.wait(1.5)
        end
        webhookWorking = false
    end)
end

-- ==========================================
-- PÁGINA: INFO (COLUNA ESQUERDA + DIREITA)
-- ==========================================
sectionHeader(infoL, "Criador & Versão")
createInfoCard(infoL, "👤", "Criador", "Desenvolvedor do Mars Hub", "Dax")
createInfoCard(infoL, "🏷", "Versão", "Mars Hub", "V2")
sectionHeader(infoL, "Aviso")
textCard(infoL, "Use por sua conta e risco. Scripts em jogos podem resultar em punições da conta.\n\nFeito por <b>Dax</b>.")

sectionHeader(infoR, "Objetivo")
textCard(infoR, "O <b>Mars Hub</b> foi feito para ajudar você a <b>pegar frutas</b> mais rápido. Ele detecta as frutas que aparecem no servidor, mostra onde elas estão, avisa você na hora e ajuda a chegar até elas, ou a trocar de servidor quando não há nenhuma.")
sectionHeader(infoR, "Recursos")
textCard(infoR, "• <b>Fruit ESP:</b> nome e distância das frutas\n• <b>Alertas:</b> notificação ao encontrar fruta\n• <b>Auto Find Fruit:</b> voa, pega, guarda e troca de servidor\n• <b>TP:</b> em breve\n• <b>Job ID:</b> entra em servidor específico\n• <b>Stock:</b> estoque normal e miragem\n• <b>Webhook:</b> envia frutas pro Discord")

-- ==========================================
-- PÁGINA: FRUITS (ESQUERDA: CONTROLES | DIREITA: STATUS & FRUTAS)
-- ==========================================
sectionHeader(fruitL, "Detecção & Teleporte")
createToggle(fruitL, "👁", "Fruit ESP", "Mostra o nome da fruta pelo mapa", espEnabled, function(s)
    espEnabled = s
    if s then scanAll() else clearESP() end
end)
createToggle(fruitL, "🔔", "Alertas", "Envia notificação ao encontrar fruta", notificationsEnabled, function(s) notificationsEnabled = s end)

do
    local card = newCard(fruitL, 48)
    iconBox(card, "📍")
    cardTexts(card, "TP Fruta", "Teleporta até a fruta spawnada", 86)
    local badge = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(68, 22), BackgroundColor3 = OFF_COLOR, BackgroundTransparency = 0.25, BorderSizePixel = 0}, card)
    corner(badge, 6)
    txt(badge, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, Text = "Em breve", TextSize = 9.5, TextXAlignment = Enum.TextXAlignment.Center}, "MUTED")
end

sectionHeader(fruitL, "Configurações")
do
    local card = newCard(fruitL, 48)
    iconBox(card, "⚡")
    cardTexts(card, "Velocidade", "Do Auto Find Fruit", 150)
    local holder = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(140, 22), BackgroundTransparency = 1}, card)
    make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center}, holder)
    local btns = {}
    local function paintSpeed(instant)
        local info = instant and TweenInfo.new(0) or TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        for spd, b in pairs(btns) do
            local sel = (spd == flightSpeed)
            tw(b, info, {BackgroundColor3 = sel and C.ACCENT or C.GLASS_BG, TextColor3 = sel and Color3.fromRGB(20, 20, 24) or C.MUTED})
        end
    end
    for i, spd in ipairs({200, 270, 300, 350}) do
        local b = make("TextButton", {Size = UDim2.fromOffset(32, 22), BackgroundTransparency = 0.15, BorderSizePixel = 0, Font = Enum.Font.GothamBold, Text = tostring(spd), TextSize = 9.5, AutoButtonColor = false, LayoutOrder = i}, holder)
        corner(b, 6)
        btns[spd] = b
        connect(b.MouseButton1Click, function() flightSpeed = spd; paintSpeed(false); saveSettings() end)
    end
    onTheme(paintSpeed)
end

do
    local card = newCard(fruitL, 48)
    iconBox(card, "📡")
    cardTexts(card, "Alcance", "Distância máxima (studs)", 92)
    local box = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(76, 24), BackgroundTransparency = 0.2, BorderSizePixel = 0}, card)
    bind(box, "BackgroundColor3", "GLASS_BG")
    corner(box, 6)
    local rangeBox = make("TextBox", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(detectionRange), TextSize = 10.5, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Center}, box)
    bind(rangeBox, "TextColor3", "TEXT")
    connect(rangeBox.FocusLost, function()
        detectionRange = math.clamp(tonumber(rangeBox.Text) or 35000, 1000, 100000)
        rangeBox.Text = tostring(detectionRange)
        scanAll(); saveSettings()
    end)
end

sectionHeader(fruitR, "Status")
statusValue = createInfoCard(fruitR, "📊", "Script Status", "O que o script está fazendo", "Parado")
local countValue = createInfoCard(fruitR, "🍎", "Fruits In Server", "Frutas no chão agora", "Nenhuma")

sectionHeader(fruitR, "Frutas Encontradas")
local fruitList = make("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = O()}, fruitR)
make("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, fruitList)

-- ==========================================
-- PÁGINA: HOP & HOP SETTINGS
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

sectionHeader(findL, "Auto Find")
createToggle(findL, "🔎", "Auto Find Fruit", "Pega todas as frutas e troca de servidor", autoFindEnabled, function(s)
    if s then startAutoFind() else stopAutoFind() end
end)

sectionHeader(findR, "Status")
hopStatus = createInfoCard(findR, "⏱", "Status", "O que o Auto Find está fazendo", autoFindEnabled and "Ativado" or "Desativado")
textCard(findR, "Voa até cada fruta do servidor e pega. Se der, guarda no inventário. Quando não sobrar nenhuma fruta (ou o inventário já estiver cheio), espera o tempo definido em <b>Hop Settings</b> e troca de servidor.")

sectionHeader(hopL, "Tempo")
do
    local card = newCard(hopL, 64)
    txt(card, {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -70, 0, 15), Font = Enum.Font.GothamBold, Text = "Tempo para trocar de servidor", TextSize = 11.5}, "TEXT")
    txt(card, {Position = UDim2.fromOffset(10, 23), Size = UDim2.new(1, -70, 0, 12), Font = Enum.Font.Gotham, Text = "Contado depois de coletar as frutas", TextSize = 9.5}, "MUTED")
    local timeText = txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(52, 15), Font = Enum.Font.GothamBold, Text = hopTimerValue .. "s", TextSize = 11.5, TextXAlignment = Enum.TextXAlignment.Right}, "ACCENT")
    local sliderBg = make("Frame", {Position = UDim2.fromOffset(10, 42), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Color3.fromRGB(60, 62, 70), BorderSizePixel = 0}, card)
    corner(sliderBg, 3)
    local p0 = (hopTimerValue - 5) / 55
    local fill = make("Frame", {Size = UDim2.new(p0, 0, 1, 0), BorderSizePixel = 0}, sliderBg)
    bind(fill, "BackgroundColor3", "ACCENT")
    corner(fill, 3)
    local knob = make("Frame", {Size = UDim2.fromOffset(14, 14), Position = UDim2.new(p0, -7, 0.5, -7), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2}, sliderBg)
    corner(knob, 7)
    bind(make("UIStroke", {Thickness = 2}, knob), "Color", "ACCENT")
    local hit = make("TextButton", {Position = UDim2.new(0, -6, 0.5, -14), Size = UDim2.new(1, 12, 0, 28), BackgroundTransparency = 1, Text = "", ZIndex = 3}, sliderBg)

    local dragSlider = false
    local function update(input)
        local percent = math.clamp((input.Position.X - sliderBg.AbsolutePosition.X) / math.max(sliderBg.AbsoluteSize.X, 1), 0, 1)
        hopTimerValue = math.floor(5 + percent * 55 + 0.5)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, -7, 0.5, -7)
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

sectionHeader(hopR, "Informação")
textCard(hopR, "Ajuste o intervalo de espera antes de buscar um novo servidor quando não houver mais frutas disponíveis.")

-- ==========================================
-- PÁGINA: JOB ID
-- ==========================================
sectionHeader(jobL, "Servidor")
local jobCard = newCard(jobL, 40)
local jobIdBox = make("TextBox", {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Cole o ID do servidor aqui...", Text = "", TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, jobCard)
bind(jobIdBox, "TextColor3", "TEXT")
bind(jobIdBox, "PlaceholderColor3", "MUTED")

local goButton = accentButton(jobL, "Ir para Servidor")
local copyButton = accentButton(jobL, "Copiar Job ID atual")

sectionHeader(jobR, "Resposta")
local jobStatus = txt(jobR, {Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.Gotham, Text = "Pronto para conectar.", TextSize = 11, LayoutOrder = O()}, "MUTED")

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
sectionHeader(hookL, "Discord")
local hookCard = newCard(hookL, 40)
local hookBox = make("TextBox", {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "https://discord.com/api/webhooks/...", Text = webhookUrl, TextSize = 10.5, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, hookCard)
bind(hookBox, "TextColor3", "TEXT")
bind(hookBox, "PlaceholderColor3", "MUTED")

createToggle(hookL, "📨", "Enviar alertas", "Manda cada fruta encontrada pro Discord", webhookEnabled, function(s) webhookEnabled = s end)
local hookTest = accentButton(hookL, "Enviar teste")

sectionHeader(hookR, "Status & Segurança")
local hookStatus = txt(hookR, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Gotham, Text = "", TextSize = 11, LayoutOrder = O()}, "MUTED")
textCard(hookR, "A URL fica salva no arquivo de config. Não compartilhe com ninguém.")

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
        local ok, msg = postWebhook("Teste do Mars Hub", "Webhook configurado com sucesso!", nil)
        hookStatus.Text = msg
        hookStatus.TextColor3 = ok and C.ACCENT or RED
        if ok then saveSettings() end
    end)
end)

-- ==========================================
-- DYNAMIC ISLAND
-- ==========================================
local ISLAND_W, ISLAND_H = 190, 34
local island = make("Frame", {
    Name = "DynamicIsland", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
    Size = UDim2.fromOffset(ISLAND_H, ISLAND_H), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.03,
    BorderSizePixel = 0, Visible = false, ClipsDescendants = true, ZIndex = 20
}, gui)
corner(island, ISLAND_H / 2)
local islandStroke = make("UIStroke", {Transparency = 0.4, Thickness = 1.5}, island)
bind(islandStroke, "Color", "ACCENT")

local islandContent = make("CanvasGroup", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 21}, island)
make("UICorner", {CornerRadius = UDim.new(0, ISLAND_H / 2)}, islandContent)
local islandPlanet = createIcon(islandContent, "planet", 20, {Position = UDim2.fromOffset(10, 7)})
onTheme(function(instant)
    islandPlanet.paint(C.ACCENT, (not instant) and TweenInfo.new(0.3) or nil)
end)
local islandText = txt(islandContent, {Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -48, 1, 0), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, nil)
islandText.TextColor3 = WHITE

local islandBtn = make("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 22}, island)

local function pulseIsland()
    tw(islandStroke, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), {Thickness = 3.5, Transparency = 0})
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
        tw(blur, TweenInfo.new(0.3), {Size = C.Blur or 10})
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
    if main.Visible then tw(blur, info, {Size = C.Blur or 10}) end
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
    islandText.Text = n == 0 and "Mars Hub" or ("Mars Hub  •  " .. n .. (n == 1 and " fruta" or " frutas"))
end

local function addListEntry(object)
    if knownFruits[object] then return end
    knownFruits[object] = true
    local entry = newCard(fruitList, 30)
    txt(entry, {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -78, 1, 0), Font = Enum.Font.GothamSemibold, Text = object.Name, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
    local soon = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(60, 18), BackgroundColor3 = OFF_COLOR, BackgroundTransparency = 0.25, BorderSizePixel = 0}, entry)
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

local visited = setmetatable({}, {__mode = "k"})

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
        local blocked = false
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
                    visited[target] = os.clock() + 600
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
-- STOCK (ESQUERDA: NORMAL | DIREITA: MIRAGEM)
-- ==========================================
do
    local function fmtPrice(v)
        if type(v) ~= "number" then return v ~= nil and tostring(v) or "" end
        local str = tostring(math.floor(v))
        str = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return "$" .. str
    end

    local function cleanName(name)
        return string.match(name, "^(.+)%-%1$") or name
    end

    local function fetchStock(mirage)
        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local commF = remotes and remotes:FindFirstChild("CommF_")
        if not commF then return nil end
        local result, done = nil, false
        task.spawn(function()
            local ok, res = pcall(function()
                if mirage then return commF:InvokeServer("GetFruits", true) end
                return commF:InvokeServer("GetFruits")
            end)
            if ok then result = res end
            done = true
        end)
        local t0 = os.clock()
        while not done and os.clock() - t0 < 6 do task.wait(0.1) end
        if type(result) ~= "table" then return nil end

        local list = {}
        for _, f in pairs(result) do
            if type(f) == "table" and f.Name and (f.OnSale == nil or f.OnSale == true) then
                table.insert(list, {name = cleanName(tostring(f.Name)), price = f.Price})
            end
        end
        table.sort(list, function(x, y) return (tonumber(x.price) or 0) > (tonumber(y.price) or 0) end)
        return list
    end

    sectionHeader(stockL, "Estoque Normal • 4h")
    local refreshBtn = accentButton(stockL, "Atualizar estoque")
    local stockStatus = txt(stockL, {Size = UDim2.new(1, 0, 0, 18), Font = Enum.Font.Gotham, Text = "Toque em atualizar para ver o estoque", TextSize = 10.5, LayoutOrder = O()}, "MUTED")

    local function listContainer(parent)
        local f = make("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = O()}, parent)
        make("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, f)
        return f
    end

    local normalBox = listContainer(stockL)
    sectionHeader(stockR, "Estoque Miragem • 2h")
    local mirageBox = listContainer(stockR)

    local function render(container, list)
        for _, c in ipairs(container:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        if not list or #list == 0 then
            local card = newCard(container, 32)
            txt(card, {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Font = Enum.Font.Gotham, Text = "Sem dados", TextSize = 10.5}, "MUTED")
            return
        end
        for _, f in ipairs(list) do
            local card = newCard(container, 32)
            txt(card, {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -104, 1, 0), Font = Enum.Font.GothamBold, Text = f.name, TextSize = 11.5, TextTruncate = Enum.TextTruncate.AtEnd}, "TEXT")
            txt(card, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(90, 32), Font = Enum.Font.GothamBold, Text = fmtPrice(f.price), TextSize = 10.5, TextXAlignment = Enum.TextXAlignment.Right}, "ACCENT")
        end
    end

    local busy, lastLoad = false, -1e9
    local function refreshStock()
        if busy then return end
        busy = true
        stockStatus.Text = "Carregando..."
        task.spawn(function()
            local normal = fetchStock(false)
            local mirage = fetchStock(true)
            if not running then return end
            if normal == nil and mirage == nil then
                stockStatus.Text = "Não consegui ler o estoque do jogo."
            else
                render(normalBox, normal)
                render(mirageBox, mirage)
                lastLoad = os.clock()
                stockStatus.Text = "Atualizado às " .. os.date("%H:%M:%S")
            end
            busy = false
        end)
    end

    connect(refreshBtn.MouseButton1Click, refreshStock)
    connect(pageStock:GetPropertyChangedSignal("Visible"), function()
        if pageStock.Visible and os.clock() - lastLoad > 60 then refreshStock() end
    end)
end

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
        tw(blur, TweenInfo.new(0.5), {Size = C.Blur or 10})
        main.Visible = true
        Hub.ready = true
        tw(main, TI_OUT, {GroupTransparency = 0})
        tw(mainScale, TI_OUT, {Scale = 1})
        task.wait(0.6)
        if Splash.frame then Splash.frame:Destroy() end
        if running and autoFindEnabled then startAutoFind() end
    end

    local function buildKeyWindow()
        local win = make("CanvasGroup", {
            Name = "KeyWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(390, 260), BackgroundTransparency = C.Transparencia, BorderSizePixel = 0,
            GroupTransparency = 1, ZIndex = 6, Visible = false
        }, gui)
        bind(win, "BackgroundColor3", "GLASS_BG")
        corner(win, 14)
        bind(make("UIStroke", {Transparency = 0.86, Thickness = 1}, win), "Color", "BORDER")
        local scale = make("UIScale", {Scale = 0.88}, win)

        local top = make("Frame", {Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1}, win)
        createMarsIcon(top, 30, {Position = UDim2.fromOffset(14, 10)})
        txt(top, {Position = UDim2.fromOffset(50, 8), Size = UDim2.fromOffset(160, 16), Font = Enum.Font.GothamBold, Text = "Mars Hub", TextSize = 14}, "TEXT")
        txt(top, {Position = UDim2.fromOffset(50, 25), Size = UDim2.fromOffset(160, 14), Font = Enum.Font.Gotham, Text = "[Key System]", TextSize = 10}, "MUTED")
        local kClose = make("TextButton", {Position = UDim2.new(1, -30, 0.5, -11), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "×", TextSize = 18, AutoButtonColor = false}, top)
        bind(kClose, "TextColor3", "MUTED")
        connect(kClose.MouseEnter, function() tw(kClose, TweenInfo.new(0.15), {TextColor3 = RED}) end)
        connect(kClose.MouseLeave, function() tw(kClose, TweenInfo.new(0.15), {TextColor3 = C.MUTED}) end)
        connect(kClose.MouseButton1Click, Hub.close)
        local line = make("Frame", {Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0}, win)
        bind(line, "BackgroundColor3", "BORDER")

        local body = make("Frame", {Position = UDim2.fromOffset(0, 51), Size = UDim2.new(1, 0, 1, -51), BackgroundTransparency = 1}, win)
        make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, body)
        make("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14)}, body)

        sectionHeader(body, "Validar Key")
        local card = newCard(body, 40)
        local box = make("TextBox", {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, PlaceholderText = "Cole sua key aqui...", Text = "", TextSize = 11.5, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, card)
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
