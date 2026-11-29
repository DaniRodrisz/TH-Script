-- TH Fruit Notifier (V15 - Temas & Auto Travel Fix)
-- Interface Glassmorphism com Temas, Auto Hop e Teleporte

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

local LocalPlayer = Players.LocalPlayer
local GUI_NAME = "TH_Fruit_Notifier_V15"

-- ==========================================
-- SISTEMA DE TEMAS
-- ==========================================
local Temas = {
    Padrao = {
        ACCENT = Color3.fromRGB(140, 80, 250),
        GLASS_BG = Color3.fromRGB(25, 25, 30),
        GLASS_BG_2 = Color3.fromRGB(35, 35, 45),
        TEXT = Color3.fromRGB(245, 245, 248),
        MUTED = Color3.fromRGB(165, 165, 175),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.35
    },
    NeonVerde = {
        ACCENT = Color3.fromRGB(0, 255, 120),
        GLASS_BG = Color3.fromRGB(10, 20, 15),
        GLASS_BG_2 = Color3.fromRGB(15, 35, 25),
        TEXT = Color3.fromRGB(200, 255, 220),
        MUTED = Color3.fromRGB(100, 180, 130),
        BORDER = Color3.fromRGB(0, 255, 120),
        Transparencia = 0.2
    },
    Cyberpunk = {
        ACCENT = Color3.fromRGB(255, 20, 147),
        GLASS_BG = Color3.fromRGB(20, 10, 25),
        GLASS_BG_2 = Color3.fromRGB(40, 15, 50),
        TEXT = Color3.fromRGB(255, 240, 100),
        MUTED = Color3.fromRGB(180, 100, 200),
        BORDER = Color3.fromRGB(0, 255, 255),
        Transparencia = 0.15
    },
    iOS_Liquid = {
        ACCENT = Color3.fromRGB(255, 255, 255),
        GLASS_BG = Color3.fromRGB(200, 200, 200),
        GLASS_BG_2 = Color3.fromRGB(230, 230, 230),
        TEXT = Color3.fromRGB(30, 30, 30),
        MUTED = Color3.fromRGB(100, 100, 100),
        BORDER = Color3.fromRGB(255, 255, 255),
        Transparencia = 0.7
    }
}

local TemaAtual = "Padrao"
local C = Temas[TemaAtual]

-- Variáveis de Estado
local running = true
local espEnabled = true
local notificationsEnabled = true
local knownFruits = {}
local fruitObjects = {}
local autoTravelEnabled = false
local autoTravelToken = 0
local flightSpeed = 250
local detectionRange = 35000
local isMinimized = false
local autoHopEnabled = false
local hopTimerValue = 15
local isHopping = false

-- ==========================================
-- SISTEMA DE SALVAMENTO
-- ==========================================
local CONFIG_FILE = "TH_FruitNotifier_Config.json"
local function saveSettings()
    local data = {
        esp = espEnabled,
        notifications = notificationsEnabled,
        speed = flightSpeed,
        range = detectionRange,
        hopTimer = hopTimerValue,
        theme = TemaAtual
    }
    local success, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if success and writefile then pcall(function() writefile(CONFIG_FILE, encoded) end) end
end

local function loadSettings()
    if not isfile or not isfile(CONFIG_FILE) then return end
    local success, content = pcall(function() return readfile(CONFIG_FILE) end)
    if success and content then
        local decodeSuccess, decoded = pcall(function() return HttpService:JSONDecode(content) end)
        if decodeSuccess and decoded then
            espEnabled = decoded.esp ~= nil and decoded.esp or true
            notificationsEnabled = decoded.notifications ~= nil and decoded.notifications or true
            flightSpeed = decoded.speed or 250
            detectionRange = decoded.range or 35000
            hopTimerValue = decoded.hopTimer or 15
            TemaAtual = decoded.theme or "Padrao"
            C = Temas[TemaAtual]
        end
    end
end
loadSettings()

local oldGui = CoreGui:FindFirstChild(GUI_NAME)
if oldGui then oldGui:Destroy() end

local function connect(signal, callback) return signal:Connect(callback) end
local function make(className, properties, parent)
    local object = Instance.new(className)
    for property, value in pairs(properties) do object[property] = value end
    object.Parent = parent
    return object
end

local blur = Instance.new("BlurEffect")
blur.Size = 15
blur.Parent = Lighting

local flightTarget = Instance.new("Part")
flightTarget.Name = "TH_Fruit_FlightTarget"
flightTarget.Size = Vector3.new(1, 1, 1)
flightTarget.Anchored = true
flightTarget.CanCollide = false
flightTarget.CanTouch = false
flightTarget.Transparency = 1
flightTarget.Parent = Workspace

-- ==========================================
-- INTERFACE PRINCIPAL
-- ==========================================
local gui = make("ScreenGui", {Name = GUI_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999, IgnoreGuiInset = true}, CoreGui)

local mainFrame = make("Frame", {Name = "MainWindow", Size = UDim2.fromOffset(500, 350), Position = UDim2.new(0.5, -250, 0.5, -175), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = C.Transparencia, BorderSizePixel = 0, Visible = true, ClipsDescendants = true, ZIndex = 5}, gui)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, mainFrame)
make("UIStroke", {Color = C.BORDER, Transparency = 0.8, Thickness = 1}, mainFrame)

local topbar = make("Frame", {Name = "Topbar", Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.5, BorderSizePixel = 0}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, topbar)
make("Frame", {Size = UDim2.new(1, 0, 0, 15), Position = UDim2.new(0, 0, 1, -15), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.5, BorderSizePixel = 0}, topbar)

local titleText = make("TextLabel", {Position = UDim2.fromOffset(15, 0), Size = UDim2.new(1, -100, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "TH Fruit Notifier", TextColor3 = C.TEXT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, topbar)
local minimizeButton = make("TextButton", {Position = UDim2.new(1, -60, 0, 10), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "—", TextColor3 = C.MUTED, TextSize = 16}, topbar)
local closeButton = make("TextButton", {Position = UDim2.new(1, -35, 0, 10), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "×", TextColor3 = C.MUTED, TextSize = 20}, topbar)

local sidebar = make("Frame", {Name = "Sidebar", Size = UDim2.new(0, 130, 1, -40), Position = UDim2.fromOffset(0, 40), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.5, BorderSizePixel = 0}, mainFrame)

local function createTabBtn(text, yPos)
    local btn = make("TextButton", {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, yPos), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.5, Font = Enum.Font.GothamBold, Text = text, TextColor3 = C.MUTED, TextSize = 12}, sidebar)
    make("UICorner", {CornerRadius = UDim.new(0, 6)}, btn)
    return btn
end

local tabFruitBtn = createTabBtn("Fruits", 10)
local tabHopBtn = createTabBtn("Hop", 50)
local tabJobBtn = createTabBtn("Job ID", 90)
local tabThemeBtn = createTabBtn("Temas", 130)

tabFruitBtn.BackgroundColor3 = C.ACCENT
tabFruitBtn.TextColor3 = C.TEXT

local contentFruit = make("Frame", {Size = UDim2.new(1, -130, 1, -40), Position = UDim2.fromOffset(130, 40), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.7, BorderSizePixel = 0}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, contentFruit)

local contentHop = make("Frame", {Size = UDim2.new(1, -130, 1, -40), Position = UDim2.fromOffset(130, 40), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.7, BorderSizePixel = 0, Visible = false}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, contentHop)

local contentJob = make("Frame", {Size = UDim2.new(1, -130, 1, -40), Position = UDim2.fromOffset(130, 40), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.7, BorderSizePixel = 0, Visible = false}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, contentJob)

local contentTheme = make("Frame", {Size = UDim2.new(1, -130, 1, -40), Position = UDim2.fromOffset(130, 40), BackgroundColor3 = C.GLASS_BG_2, BackgroundTransparency = 0.7, BorderSizePixel = 0, Visible = false}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, contentTheme)

-- ==========================================
-- DYNAMIC ISLAND (NÃO ARRASTÁVEL)
-- ==========================================
local dynamicIsland = make("Frame", {Name = "DynamicIsland", Size = UDim2.fromOffset(160, 40), Position = UDim2.new(0.5, -80, 0, 10), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false, ZIndex = 10, Active = true}, gui)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, dynamicIsland)
make("UIStroke", {Color = C.ACCENT, Transparency = 0.3, Thickness = 1.5}, dynamicIsland)

local islandText = make("TextLabel", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "TH Hub", TextColor3 = C.TEXT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11}, dynamicIsland)
local islandClickArea = make("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 12}, dynamicIsland)

-- ==========================================
-- LÓGICA DE MINIMIZAR
-- ==========================================
local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

function toggleMinimize()
    isMinimized = not isMinimized
    
    if isMinimized then
        TweenService:Create(blur, TweenInfo.new(0.3), {Size = 0}):Play()
        
        local shrinkTween = TweenService:Create(mainFrame, tweenInfo, {
            Size = UDim2.fromOffset(160, 40), 
            Position = dynamicIsland.Position, 
            BackgroundTransparency = 1
        })
        shrinkTween:Play()
        
        shrinkTween.Completed:Connect(function()
            mainFrame.Visible = false
            dynamicIsland.Visible = true
        end)
    else
        dynamicIsland.Visible = false
        mainFrame.Visible = true
        TweenService:Create(blur, TweenInfo.new(0.3), {Size = 15}):Play()
        
        TweenService:Create(mainFrame, tweenInfo, {
            Size = UDim2.fromOffset(500, 350), 
            Position = UDim2.new(0.5, -250, 0.5, -175), 
            BackgroundTransparency = C.Transparencia
        }):Play()
        
        task.delay(0.25, function()
            topbar.Visible = true
            sidebar.Visible = true
            if tabFruitBtn.BackgroundColor3 == C.ACCENT then contentFruit.Visible = true
            elseif tabHopBtn.BackgroundColor3 == C.ACCENT then contentHop.Visible = true
            elseif tabJobBtn.BackgroundColor3 == C.ACCENT then contentJob.Visible = true
            else contentTheme.Visible = true end
            
            mainFrame.UIStroke.Color = C.BORDER
            mainFrame.UIStroke.Transparency = 0.8
        end)
    end
end

connect(minimizeButton.MouseButton1Click, toggleMinimize)
connect(islandClickArea.MouseButton1Click, function() if isMinimized then toggleMinimize() end end)

-- ==========================================
-- ARRASTAR JANELA GRANDE
-- ==========================================
local dragging, dragStart, startPos = false, nil, nil
connect(topbar.InputBegan, function(input) 
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then 
        dragging = true; dragStart = input.Position; startPos = mainFrame.Position 
    end 
end)
connect(UserInputService.InputChanged, function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
connect(UserInputService.InputEnded, function(input) 
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then 
        dragging = false 
    end 
end)

-- ==========================================
-- TABS (TROCA DE CONTEÚDO)
-- ==========================================
local function switchTab(tabToShow)
    contentFruit.Visible = false; contentHop.Visible = false; contentJob.Visible = false; contentTheme.Visible = false
    tabFruitBtn.BackgroundColor3 = C.GLASS_BG_2; tabFruitBtn.TextColor3 = C.MUTED
    tabHopBtn.BackgroundColor3 = C.GLASS_BG_2; tabHopBtn.TextColor3 = C.MUTED
    tabJobBtn.BackgroundColor3 = C.GLASS_BG_2; tabJobBtn.TextColor3 = C.MUTED
    tabThemeBtn.BackgroundColor3 = C.GLASS_BG_2; tabThemeBtn.TextColor3 = C.MUTED
    
    if tabToShow == contentFruit then contentFruit.Visible = true; tabFruitBtn.BackgroundColor3 = C.ACCENT; tabFruitBtn.TextColor3 = C.TEXT
    elseif tabToShow == contentHop then contentHop.Visible = true; tabHopBtn.BackgroundColor3 = C.ACCENT; tabHopBtn.TextColor3 = C.TEXT
    elseif tabToShow == contentJob then contentJob.Visible = true; tabJobBtn.BackgroundColor3 = C.ACCENT; tabJobBtn.TextColor3 = C.TEXT
    else contentTheme.Visible = true; tabThemeBtn.BackgroundColor3 = C.ACCENT; tabThemeBtn.TextColor3 = C.TEXT end
end
connect(tabFruitBtn.MouseButton1Click, function() switchTab(contentFruit) end)
connect(tabHopBtn.MouseButton1Click, function() switchTab(contentHop) end)
connect(tabJobBtn.MouseButton1Click, function() switchTab(contentJob) end)
connect(tabThemeBtn.MouseButton1Click, function() switchTab(contentTheme) end)

-- ==========================================
-- FUNÇÃO DE MUDAR TEMA (ANIMAÇÃO)
-- ==========================================
local function AplicarTema(nomeTema)
    TemaAtual = nomeTema
    C = Temas[nomeTema]
    saveSettings()

    local tInfo = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    
    -- Animação das cores do fundo e bordas
    TweenService:Create(mainFrame, tInfo, {BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = C.Transparencia}):Play()
    TweenService:Create(topbar, tInfo, {BackgroundColor3 = C.GLASS_BG_2}):Play()
    TweenService:Create(sidebar, tInfo, {BackgroundColor3 = C.GLASS_BG}):Play()
    TweenService:Create(contentFruit, tInfo, {BackgroundColor3 = C.GLASS_BG_2}):Play()
    TweenService:Create(contentHop, tInfo, {BackgroundColor3 = C.GLASS_BG_2}):Play()
    TweenService:Create(contentJob, tInfo, {BackgroundColor3 = C.GLASS_BG_2}):Play()
    TweenService:Create(contentTheme, tInfo, {BackgroundColor3 = C.GLASS_BG_2}):Play()
    
    -- Textos e Botões
    TweenService:Create(titleText, tInfo, {TextColor3 = C.TEXT}):Play()
    TweenService:Create(minimizeButton, tInfo, {TextColor3 = C.MUTED}):Play()
    TweenService:Create(closeButton, tInfo, {TextColor3 = C.MUTED}):Play()
    TweenService:Create(islandText, tInfo, {TextColor3 = C.TEXT}):Play()
    TweenService:Create(dynamicIsland, tInfo, {BackgroundColor3 = C.GLASS_BG}):Play()
    
    -- Atualiza a cor de destaque de todos os botões da sidebar
    for _, btn in ipairs({tabFruitBtn, tabHopBtn, tabJobBtn, tabThemeBtn}) do
        if btn.BackgroundColor3 == C.ACCENT then -- Se for o ativo, muda pra nova cor
            TweenService:Create(btn, tInfo, {BackgroundColor3 = C.ACCENT}):Play()
        else
            TweenService:Create(btn, tInfo, {BackgroundColor3 = C.GLASS_BG_2, TextColor3 = C.MUTED}):Play()
        end
    end
    
    -- Atualiza a borda principal
    TweenService:Create(mainFrame.UIStroke, tInfo, {Color = C.BORDER}):Play()
    TweenService:Create(dynamicIsland.UIStroke, tInfo, {Color = C.ACCENT}):Play()
end

-- ==========================================
-- COMPONENTES (TOGGLES, ETC)
-- ==========================================
local function createToggle(parent, yPos, title, desc, initialState, callback)
    local btnFrame = make("Frame", {Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, yPos), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, BorderSizePixel = 0}, parent)
    make("UICorner", {CornerRadius = UDim.new(0, 8)}, btnFrame)
    make("TextLabel", {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamSemibold, Text = title, TextColor3 = C.TEXT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left}, btnFrame)
    make("TextLabel", {Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -60, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = desc, TextColor3 = C.MUTED, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, btnFrame)
    local switchBg = make("Frame", {Position = UDim2.new(1, -45, 0.5, -12), Size = UDim2.fromOffset(40, 24), BackgroundColor3 = initialState and C.ACCENT or Color3.fromRGB(80, 80, 90), BackgroundTransparency = 0.3, BorderSizePixel = 0}, btnFrame)
    make("UICorner", {CornerRadius = UDim.new(1, 0)}, switchBg)
    local switchDot = make("Frame", {Position = initialState and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(4, 8), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.TEXT, BorderSizePixel = 0, ZIndex = 2}, switchBg)
    make("UICorner", {CornerRadius = UDim.new(1, 0)}, switchDot)
    local clickArea = make("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = ""}, btnFrame)
    local state = initialState
    connect(clickArea.MouseButton1Click, function()
        state = not state
        local tInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        TweenService:Create(switchBg, tInfo, {BackgroundColor3 = state and C.ACCENT or Color3.fromRGB(80, 80, 90)}):Play()
        TweenService:Create(switchDot, tInfo, {Position = state and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(4, 8)}):Play()
        callback(state); saveSettings()
    end)
    return btnFrame
end

-- ==========================================
-- CONTEÚDO: FRUITS
-- ==========================================
createToggle(contentFruit, 10, "Fruit ESP", "Mostra o nome da fruta pelo mapa", espEnabled, function(state) espEnabled = state; if not espEnabled then for _, obj in ipairs(Workspace:GetChildren()) do local handle = obj:FindFirstChild("Handle", true); if handle and handle:FindFirstChild("THFruitESP") then handle.THFruitESP:Destroy() end end else scanAll() end end)
createToggle(contentFruit, 70, "Alertas", "Envia notificação ao encontrar fruta", notificationsEnabled, function(state) notificationsEnabled = state end)
createToggle(contentFruit, 130, "Auto Travel", "Voa automaticamente até as frutas", autoTravelEnabled, function(state) if state ~= autoTravelEnabled then startAutoTravel() end end)

local inputFrame = make("Frame", {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 190), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, BorderSizePixel = 0}, contentFruit)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, inputFrame)
make("TextLabel", {Size = UDim2.fromOffset(60, 30), Position = UDim2.fromOffset(5, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Velocidade:", TextColor3 = C.MUTED, TextSize = 10}, inputFrame)
local speedButton = make("TextButton", {Size = UDim2.fromOffset(60, 30), Position = UDim2.fromOffset(65, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(flightSpeed), TextColor3 = C.ACCENT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left}, inputFrame)
local speedMenu = make("Frame", {Size = UDim2.fromOffset(60, 120), Position = UDim2.new(1, -70, 0, 190), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false, ZIndex = 20}, contentFruit)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, speedMenu)
make("UIStroke", {Color = C.ACCENT, Transparency = 0.5, Thickness = 1}, speedMenu)
make("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, speedMenu)
for i, spd in ipairs({200, 270, 300, 350, 300}) do
    local btn = make("TextButton", {Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 0.9, Font = Enum.Font.GothamSemibold, Text = tostring(spd), TextColor3 = C.TEXT, TextSize = 11, LayoutOrder = i}, speedMenu)
    connect(btn.MouseButton1Click, function() flightSpeed = spd; speedButton.Text = tostring(spd); speedMenu.Visible = false; saveSettings() end)
end
connect(speedButton.MouseButton1Click, function() speedMenu.Visible = not speedMenu.Visible end)

local rangeFrame = make("Frame", {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 225), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, BorderSizePixel = 0}, contentFruit)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, rangeFrame)
make("TextLabel", {Size = UDim2.fromOffset(60, 30), Position = UDim2.fromOffset(5, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Alcance:", TextColor3 = C.MUTED, TextSize = 10}, rangeFrame)
local rangeBox = make("TextBox", {Size = UDim2.new(1, -65, 1, 0), Position = UDim2.fromOffset(60, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(detectionRange), TextColor3 = C.TEXT, TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, rangeFrame)
connect(rangeBox.FocusLost, function() local val = tonumber(rangeBox.Text); detectionRange = math.clamp(val or 35000, 1000, 100000); rangeBox.Text = tostring(detectionRange); scanAll(); saveSettings() end)

local list = make("ScrollingFrame", {Position = UDim2.fromOffset(10, 260), Size = UDim2.new(1, -20, 1, -270), BackgroundTransparency = 1, ScrollBarThickness = 2, ScrollBarImageColor3 = C.ACCENT, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y}, contentFruit)
make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, list)

-- ==========================================
-- CONTEÚDO: HOP
-- ==========================================
local hopToggleFrame = make("Frame", {Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, BorderSizePixel = 0}, contentHop)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, hopToggleFrame)
make("TextLabel", {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamSemibold, Text = "Auto Hop Fruit", TextColor3 = C.TEXT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left}, hopToggleFrame)
make("TextLabel", {Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -60, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Troca de servidor automaticamente", TextColor3 = C.MUTED, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, hopToggleFrame)
local hopSwitchBg = make("Frame", {Position = UDim2.new(1, -45, 0.5, -12), Size = UDim2.fromOffset(40, 24), BackgroundColor3 = Color3.fromRGB(80, 80, 90), BackgroundTransparency = 0.3, BorderSizePixel = 0}, hopToggleFrame)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, hopSwitchBg)
local hopSwitchDot = make("Frame", {Position = UDim2.fromOffset(4, 8), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.TEXT, BorderSizePixel = 0, ZIndex = 2}, hopSwitchBg)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, hopSwitchDot)
local hopClickArea = make("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = ""}, hopToggleFrame)

local sliderFrame = make("Frame", {Size = UDim2.new(1, -20, 0, 60), Position = UDim2.fromOffset(10, 70), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, BorderSizePixel = 0}, contentHop)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, sliderFrame)
make("TextLabel", {Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Tempo de troca de servidor (Segundos):", TextColor3 = C.TEXT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, sliderFrame)
local hopTimeText = make("TextLabel", {Position = UDim2.new(1, -40, 0, 5), Size = UDim2.fromOffset(30, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(hopTimerValue), TextColor3 = C.ACCENT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right}, sliderFrame)
local sliderBg = make("Frame", {Size = UDim2.new(1, -20, 0, 6), Position = UDim2.fromOffset(10, 35), BackgroundColor3 = Color3.fromRGB(60, 60, 70), BorderSizePixel = 0}, sliderFrame)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, sliderBg)
local sliderFill = make("Frame", {Size = UDim2.new((hopTimerValue - 5) / 55, 0, 1, 0), BackgroundColor3 = C.ACCENT, BorderSizePixel = 0}, sliderBg)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, sliderFill)
local sliderKnob = make("Frame", {Size = UDim2.fromOffset(14, 14), Position = UDim2.new((hopTimerValue - 5) / 55, -7, 0.5, -7), BackgroundColor3 = C.TEXT, BorderSizePixel = 0, ZIndex = 2}, sliderBg)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, sliderKnob)
make("UIStroke", {Color = C.ACCENT, Thickness = 2}, sliderKnob)

local isDraggingSlider = false
local function updateSlider(input)
    local relX = math.clamp(input.Position.X - sliderBg.AbsolutePosition.X, 0, sliderBg.AbsoluteSize.X)
    local percent = relX / sliderBg.AbsoluteSize.X
    hopTimerValue = math.floor(5 + (percent * 55))
    sliderFill.Size = UDim2.new(percent, 0, 1, 0)
    sliderKnob.Position = UDim2.new(percent, -7, 0.5, -7)
    hopTimeText.Text = tostring(hopTimerValue)
end
connect(sliderKnob.InputBegan, function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then isDraggingSlider = true end end)
connect(sliderBg.InputBegan, function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then isDraggingSlider = true; updateSlider(input) end end)
connect(UserInputService.InputChanged, function(input) if isDraggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then updateSlider(input) end end)
connect(UserInputService.InputEnded, function(input) if isDraggingSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then isDraggingSlider = false; saveSettings() end end)

local function performServerHop()
    if isHopping then return end
    isHopping = true
    local success = false
    local opts = Instance.new("TeleportOptions")
    opts.ShouldReserveServer = false
    pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer, opts); success = true end)
    if not success then LocalPlayer:Kick("Falha ao pular de servidor.") end
end

connect(hopClickArea.MouseButton1Click, function()
    autoHopEnabled = not autoHopEnabled
    local tInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(hopSwitchBg, tInfo, {BackgroundColor3 = autoHopEnabled and C.ACCENT or Color3.fromRGB(80, 80, 90)}):Play()
    TweenService:Create(hopSwitchDot, tInfo, {Position = autoHopEnabled and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(4, 8)}):Play()
    if autoHopEnabled then
        task.spawn(function() while autoHopEnabled and running do task.wait(hopTimerValue); if autoHopEnabled and running then performServerHop() end end end)
    end
    saveSettings()
end)

-- ==========================================
-- CONTEÚDO: JOB ID
-- ==========================================
make("TextLabel", {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Inserir Job ID", TextColor3 = C.TEXT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, contentJob)

local jobIdBox = make("TextBox", {
    Size = UDim2.new(1, -20, 0, 40),
    Position = UDim2.fromOffset(10, 60),
    BackgroundColor3 = C.GLASS_BG,
    BackgroundTransparency = 0.4,
    Font = Enum.Font.Gotham,
    PlaceholderText = "Cole o ID do servidor aqui...",
    Text = "",
    TextColor3 = C.TEXT,
    TextSize = 12,
    ClearTextOnFocus = false
}, contentJob)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, jobIdBox)
make("UIStroke", {Color = C.BORDER, Transparency = 0.8, Thickness = 1}, jobIdBox)

local goButton = make("TextButton", {
    Size = UDim2.new(1, -20, 0, 40),
    Position = UDim2.fromOffset(10, 115),
    BackgroundColor3 = C.ACCENT,
    BackgroundTransparency = 0.2,
    Font = Enum.Font.GothamBold,
    Text = "Ir para Servidor",
    TextColor3 = C.TEXT,
    TextSize = 14
}, contentJob)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, goButton)

local statusText = make("TextLabel", {
    Size = UDim2.new(1, -20, 0, 20),
    Position = UDim2.fromOffset(10, 165),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    Text = "",
    TextColor3 = C.MUTED,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left
}, contentJob)

connect(goButton.MouseButton1Click, function()
    local jobId = jobIdBox.Text
    if jobId and jobId ~= "" then
        statusText.Text = "Teleportando..."
        statusText.TextColor3 = C.ACCENT
        
        local success, err = pcall(function()
            local opts = Instance.new("TeleportOptions")
            opts.ServerInstanceId = jobId
            TeleportService:TeleportAsync(game.PlaceId, {LocalPlayer}, opts)
        end)
        
        if not success then
            statusText.Text = "Erro: ID inválido ou servidor cheio."
            statusText.TextColor3 = RED
        end
    else
        statusText.Text = "Por favor, cole um Job ID."
        statusText.TextColor3 = RED
    end
end)

-- ==========================================
-- CONTEÚDO: TEMAS (NOVA ABA)
-- ==========================================
make("TextLabel", {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Aparência do Hub", TextColor3 = C.TEXT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, contentTheme)

local temasParaUI = {
    {Nome = "Padrão", ID = "Padrao"},
    {Nome = "Neon Verde", ID = "NeonVerde"},
    {Nome = "Cyberpunk", ID = "Cyberpunk"},
    {Nome = "iOS Liquid Glass", ID = "iOS_Liquid"}
}

for i, tema in ipairs(temasParaUI) do
    local btn = make("TextButton", {
        Size = UDim2.new(1, -20, 0, 45),
        Position = UDim2.fromOffset(10, 20 + (i * 55)),
        BackgroundColor3 = C.GLASS_BG,
        BackgroundTransparency = 0.4,
        Font = Enum.Font.GothamBold,
        Text = tema.Nome,
        TextColor3 = C.TEXT,
        TextSize = 12
    }, contentTheme)
    make("UICorner", {CornerRadius = UDim.new(0, 8)}, btn)
    
    -- Bolinha de cor do tema ao lado
    local dot = make("Frame", {Position = UDim2.new(1, -25, 0.5, -6), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Temas[tema.ID].ACCENT, BorderSizePixel = 0}, btn)
    make("UICorner", {CornerRadius = UDim.new(1, 0)}, dot)
    
    connect(btn.MouseButton1Click, function()
        AplicarTema(tema.ID)
        -- Reaplica as cores nos botões da interface
        for _, b in ipairs({tabFruitBtn, tabHopBtn, tabJobBtn, tabThemeBtn}) do
            if b.BackgroundColor3 == C.ACCENT then TweenService:Create(b, TweenInfo.new(0.5), {BackgroundColor3 = C.ACCENT, TextColor3 = C.TEXT}):Play()
            else TweenService:Create(b, TweenInfo.new(0.5), {BackgroundColor3 = C.GLASS_BG_2, TextColor3 = C.MUTED}):Play() end
        end
        TweenService:Create(btn, TweenInfo.new(0.5), {BackgroundColor3 = C.GLASS_BG}):Play()
    end)
end

-- ==========================================
-- LÓGICA DO SCRIPT (Frutas e Scan)
-- ==========================================
local function notifyFruit(name)
    if not notificationsEnabled then return end
    pcall(function() StarterGui:SetCore("SendNotification", {Title = "TH Fruit Notifier", Text = "Fruta encontrada: " .. name, Duration = 5}) end)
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
    if object == flightTarget or object.Name == "TH_Fruit_FlightTarget" then return false end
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
    
    local billboard = root:FindFirstChild("THFruitESP")
    if not billboard then
        billboard = make("BillboardGui", {Name = "THFruitESP", Adornee = root, AlwaysOnTop = true, Size = UDim2.fromOffset(150, 30), StudsOffset = Vector3.new(0, 2, 0), MaxDistance = detectionRange}, root)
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

local function addListEntry(object)
    if knownFruits[object] then return end
    knownFruits[object] = true
    table.insert(fruitObjects, object)
    if #fruitObjects > 30 then local oldest = table.remove(fruitObjects, 1); knownFruits[oldest] = nil end
    local entry = make("TextLabel", {Size = UDim2.new(1, -10, 0, 25), BackgroundColor3 = C.GLASS_BG, BackgroundTransparency = 0.4, Font = Enum.Font.GothamSemibold, Text = "  " .. object.Name, TextColor3 = C.TEXT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, list)
    make("UICorner", {CornerRadius = UDim.new(0, 4)}, entry)
    notifyFruit(object.Name)
end

function scanAll()
    for _, object in ipairs(Workspace:GetChildren()) do
        if isFruit(object) then addListEntry(object); if espEnabled then addESP(object) end end
    end
end

local function getNearestFruit()
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    if not pRoot then return nil end
    local nearest, nearestDist = nil, math.huge
    for _, object in ipairs(Workspace:GetChildren()) do
        if isFruit(object) then
            local root = getRoot(object)
            if root and root:IsA("BasePart") then
                local d = (pRoot.Position - root.Position).Magnitude
                if d <= detectionRange and d < nearestDist then nearest, nearestDist = object, d end
            end
        end
    end
    return nearest
end

-- CORREÇÃO DO AUTO TRAVEL (TRAVA DE FÍSICA)
local function flyToFruit(object, token)
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    local tRoot = object and getRoot(object)
    if not character or not pRoot or not tRoot or not tRoot:IsA("BasePart") then return false end
    
    local targetCFrame = tRoot.CFrame * CFrame.new(0, 2.5, 0)
    local distance = (pRoot.Position - tRoot.Position).Magnitude
    local duration = math.clamp(distance / flightSpeed, 0.5, 8)
    
    pRoot.Anchored = true 
    flightTarget.CFrame = pRoot.CFrame
    
    local colStates = {}
    for _, d in ipairs(character:GetDescendants()) do 
        if d:IsA("BasePart") then colStates[d] = d.CanCollide; d.CanCollide = false end 
    end
    
    local tween = TweenService:Create(flightTarget, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
    tween:Play()
    
    while tween.PlaybackState == Enum.PlaybackState.Playing do
        if not running or not autoTravelEnabled or token ~= autoTravelToken then 
            tween:Cancel(); pRoot.Anchored = false
            for part, state in pairs(colStates) do if part and part.Parent then part.CanCollide = state end end
            return false 
        end
        pRoot.CFrame = flightTarget.CFrame
        pRoot.AssemblyLinearVelocity = Vector3.zero
        pRoot.AssemblyAngularVelocity = Vector3.zero
        RunService.Heartbeat:Wait()
    end
    
    pRoot.Anchored = false 
    for part, state in pairs(colStates) do if part and part.Parent then part.CanCollide = state end end
    
    if tween.PlaybackState == Enum.PlaybackState.Completed then pRoot.CFrame = targetCFrame end
    return true
end

local function holdAtFruit(object, token)
    for _ = 1, 30 do
        if not running or not autoTravelEnabled or token ~= autoTravelToken then return false end
        if not object or not object.Parent or not isFruit(object) then return true end
        local character = LocalPlayer.Character
        local pRoot = character and character:FindFirstChild("HumanoidRootPart")
        local tRoot = getRoot(object)
        if pRoot and tRoot and tRoot:IsA("BasePart") then 
            pRoot.CFrame = tRoot.CFrame * CFrame.new(0, 2, 0)
            pRoot.AssemblyLinearVelocity = Vector3.zero 
        end
        RunService.Heartbeat:Wait()
    end
    return true
end

function startAutoTravel()
    if autoTravelEnabled then return end
    autoTravelEnabled = true
    autoTravelToken = autoTravelToken + 1
    local thisToken = autoTravelToken
    task.spawn(function()
        while running and autoTravelEnabled and thisToken == autoTravelToken do
            local target = getNearestFruit()
            if target and target.Parent then
                if flyToFruit(target, thisToken) then holdAtFruit(target, thisToken) end
                task.wait(0.15)
            else task.wait(0.5) end
        end
    end)
end

local scanClock = 0
connect(RunService.Heartbeat, function(dt)
    if not running then return end
    scanClock = scanClock + dt
    if scanClock >= 0.25 then scanClock = 0; scanAll() end
end)

connect(closeButton.MouseButton1Click, function()
    running = false; autoTravelEnabled = false; autoHopEnabled = false
    autoTravelToken = autoTravelToken + 1
    blur:Destroy()
    if flightTarget then flightTarget:Destroy() end
    gui:Destroy()
    saveSettings()
end)

-- Inicializa as cores do tema salvo
task.delay(0.1, function()
    if TemaAtual ~= "Padrao" then
        AplicarTema(TemaAtual)
    end
end)

scanAll()
