-- TH Fruit Notifier (Moon Hub Style)
-- Botão flutuante customizado com Letra "T" + Gorro de Natal (Feito em código)

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local GUI_NAME = "TH_Fruit_Notifier_V2"

local ACCENT = Color3.fromRGB(140, 80, 250)
local PANEL = Color3.fromRGB(20, 20, 25)
local PANEL_2 = Color3.fromRGB(30, 30, 38)
local TEXT = Color3.fromRGB(245, 245, 248)
local MUTED = Color3.fromRGB(165, 165, 175)

local running = true
local espEnabled = true
local notificationsEnabled = true
local knownFruits = {}
local fruitObjects = {}
local autoTravelEnabled = false
local autoTravelToken = 0
local flightSpeed = 35
local detectionRange = 35000

local oldGui = CoreGui:FindFirstChild(GUI_NAME)
if oldGui then oldGui:Destroy() end

local function connect(signal, callback)
    return signal:Connect(callback)
end

local function make(className, properties, parent)
    local object = Instance.new(className)
    for property, value in pairs(properties) do
        object[property] = value
    end
    object.Parent = parent
    return object
end

local flightTarget = Instance.new("Part")
flightTarget.Name = "TH_Fruit_FlightTarget"
flightTarget.Size = Vector3.new(1, 1, 1)
flightTarget.Anchored = true
flightTarget.CanCollide = false
flightTarget.CanTouch = false
flightTarget.Transparency = 1
flightTarget.Parent = Workspace

-- ==========================================
-- INTERFACE E BOTÃO FLUTUANTE
-- ==========================================

local gui = make("ScreenGui", {
    Name = GUI_NAME,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 999,
    IgnoreGuiInset = true
}, CoreGui)

-- BOLINHA FLUTUANTE (FAB)
local fab = make("TextButton", {
    Name = "FloatingButton",
    Size = UDim2.fromOffset(55, 55),
    Position = UDim2.new(0, 20, 0.5, -25),
    BackgroundColor3 = Color3.fromRGB(25, 25, 30),
    AutoButtonColor = false,
    Text = "",
    ZIndex = 10
}, gui)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, fab)
make("UIStroke", {Color = Color3.fromRGB(220, 30, 45), Thickness = 2}, fab)

-- Letra T (Desenhada com TextLabel)
local letterT = make("TextLabel", {
    Size = UDim2.new(1, 0, 1, 5),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBlack,
    Text = "T",
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 32,
    ZIndex = 11
}, fab)

-- Gorro de Natal (Desenhado com frames)
local hatBase = make("Frame", {
    Position = UDim2.new(0.5, 2, 0, 2),
    Size = UDim2.fromOffset(22, 12),
    BackgroundColor3 = Color3.fromRGB(200, 20, 30),
    BorderSizePixel = 0,
    Rotation = 20,
    ZIndex = 12
}, fab)
make("UICorner", {CornerRadius = UDim.new(0, 4)}, hatBase)

local hatPom = make("Frame", {
    Position = UDim2.new(1, -6, 1, -4),
    Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 13
}, hatBase)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, hatPom)

local hatBrim = make("Frame", {
    Position = UDim2.new(0, 0, 1, -4),
    Size = UDim2.new(1, 0, 0, 5),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 14
}, hatBase)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, hatBrim)


-- JANELA PRINCIPAL
local mainFrame = make("Frame", {
    Name = "MainWindow",
    Size = UDim2.fromOffset(480, 320),
    Position = UDim2.new(0.5, -240, 0.5, -160),
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 5
}, gui)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, mainFrame)
make("UIStroke", {Color = Color3.fromRGB(60, 60, 70), Thickness = 1}, mainFrame)

local topbar = make("Frame", {
    Name = "Topbar",
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = PANEL_2,
    BorderSizePixel = 0
}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, topbar)
make("Frame", {
    Size = UDim2.new(1, 0, 0, 15),
    Position = UDim2.new(0, 0, 1, -15),
    BackgroundColor3 = PANEL_2,
    BorderSizePixel = 0
}, topbar)

make("TextLabel", {
    Position = UDim2.fromOffset(15, 0),
    Size = UDim2.new(1, -100, 1, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "☾ TH Fruit Notifier",
    TextColor3 = TEXT,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left
}, topbar)

local closeButton = make("TextButton", {
    Position = UDim2.new(1, -35, 0, 10),
    Size = UDim2.fromOffset(20, 20),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "×",
    TextColor3 = MUTED,
    TextSize = 20
}, topbar)

local sidebar = make("Frame", {
    Size = UDim2.new(0, 130, 1, -40),
    Position = UDim2.fromOffset(0, 40),
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0
}, mainFrame)

make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "AUTO FIND FRUIT",
    TextColor3 = MUTED,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left
}, sidebar).Position = UDim2.fromOffset(15, 10)

local content = make("Frame", {
    Size = UDim2.new(1, -130, 1, -40),
    Position = UDim2.fromOffset(130, 40),
    BackgroundColor3 = PANEL_2,
    BorderSizePixel = 0
}, mainFrame)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, content)

local function createToggle(parent, yPos, title, desc, initialState, callback)
    local btnFrame = make("Frame", {
        Size = UDim2.new(1, -20, 0, 50),
        Position = UDim2.fromOffset(10, yPos),
        BackgroundColor3 = PANEL,
        BorderSizePixel = 0
    }, parent)
    make("UICorner", {CornerRadius = UDim.new(0, 8)}, btnFrame)

    make("TextLabel", {
        Position = UDim2.fromOffset(10, 8),
        Size = UDim2.new(1, -60, 0, 16),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamSemibold,
        Text = title,
        TextColor3 = TEXT,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left
    }, btnFrame)

    make("TextLabel", {
        Position = UDim2.fromOffset(10, 26),
        Size = UDim2.new(1, -60, 0, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        Text = desc,
        TextColor3 = MUTED,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left
    }, btnFrame)

    local switchBg = make("Frame", {
        Position = UDim2.new(1, -45, 0.5, -12),
        Size = UDim2.fromOffset(40, 24),
        BackgroundColor3 = initialState and ACCENT or Color3.fromRGB(80, 80, 90),
        BorderSizePixel = 0
    }, btnFrame)
    make("UICorner", {CornerRadius = UDim.new(1, 0)}, switchBg)

    local switchDot = make("Frame", {
        Position = initialState and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(4, 8),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = TEXT,
        BorderSizePixel = 0,
        ZIndex = 2
    }, switchBg)
    make("UICorner", {CornerRadius = UDim.new(1, 0)}, switchDot)

    local clickArea = make("TextButton", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = ""
    }, btnFrame)

    local state = initialState
    connect(clickArea.MouseButton1Click, function()
        state = not state
        TweenService:Create(switchBg, TweenInfo.new(0.2), {BackgroundColor3 = state and ACCENT or Color3.fromRGB(80, 80, 90)}):Play()
        TweenService:Create(switchDot, TweenInfo.new(0.2), {Position = state and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(4, 8)}):Play()
        callback(state)
    end)
end

createToggle(content, 10, "Fruit ESP", "Mostra o nome da fruta pelo mapa", espEnabled, function(state)
    espEnabled = state
    if not espEnabled then
        for _, obj in ipairs(Workspace:GetChildren()) do
            local handle = obj:FindFirstChild("Handle", true)
            if handle and handle:FindFirstChild("THFruitESP") then handle.THFruitESP:Destroy() end
        end
    else
        scanAll()
    end
end)

createToggle(content, 70, "Alertas", "Envia notificação ao encontrar fruta", notificationsEnabled, function(state)
    notificationsEnabled = state
end)

createToggle(content, 130, "Auto Travel", "Voa automaticamente até as frutas", autoTravelEnabled, function(state)
    if state ~= autoTravelEnabled then
        startAutoTravel()
    end
end)

local function createInput(parent, yPos, labelTxt, defaultVal, callback)
    local frame = make("Frame", {
        Size = UDim2.new(0.5, -15, 0, 30),
        Position = UDim2.new(yPos == 0 and 0 or 0.5, yPos == 0 and 10 or 5, 0, 190),
        BackgroundColor3 = PANEL,
        BorderSizePixel = 0
    }, parent)
    make("UICorner", {CornerRadius = UDim.new(0, 6)}, frame)
    
    make("TextLabel", {
        Size = UDim2.fromOffset(60, 30),
        Position = UDim2.fromOffset(5, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        Text = labelTxt,
        TextColor3 = MUTED,
        TextSize = 10,
    }, frame)
    
    local box = make("TextBox", {
        Size = UDim2.new(1, -65, 1, 0),
        Position = UDim2.fromOffset(60, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = tostring(defaultVal),
        TextColor3 = TEXT,
        TextSize = 11,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Right
    }, frame)
    
    connect(box.FocusLost, function()
        local val = tonumber(box.Text)
        callback(val)
    end)
end

createInput(content, 0, "Vel:", flightSpeed, function(val)
    flightSpeed = math.clamp(val or 35, 10, 200)
end)

createInput(content, 1, "Alcance:", detectionRange, function(val)
    detectionRange = math.clamp(val or 35000, 1000, 100000)
    scanAll()
end)

local list = make("ScrollingFrame", {
    Position = UDim2.fromOffset(10, 230),
    Size = UDim2.new(1, -20, 1, -240),
    BackgroundTransparency = 1,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = ACCENT,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
}, content)
make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, list)

-- ==========================================
-- LÓGICA DO SCRIPT
-- ==========================================

local function notifyFruit(name)
    if not notificationsEnabled then return end
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "TH Fruit Notifier",
            Text = "Fruta encontrada: " .. name,
            Duration = 5
        })
    end)
end

local function getRoot(object)
    if not object or not object.Parent then return nil end
    local handle = object:FindFirstChild("Handle", true)
    if handle and handle:IsA("BasePart") then return handle end
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart then return object.PrimaryPart end
    for _, d in ipairs(object:GetDescendants()) do
        if d:IsA("BasePart") then return d end
    end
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
        billboard = make("BillboardGui", {
            Name = "THFruitESP",
            Adornee = root,
            AlwaysOnTop = true,
            Size = UDim2.fromOffset(150, 30),
            StudsOffset = Vector3.new(0, 2, 0),
            MaxDistance = detectionRange
        }, root)
        make("TextLabel", {
            Name = "Label",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextColor3 = ACCENT,
            TextStrokeTransparency = 0.5,
            TextSize = 12,
            TextWrapped = true
        }, billboard)
    end
    
    billboard.MaxDistance = detectionRange
    local label = billboard:FindFirstChild("Label")
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    if label and pRoot then
        local dist = math.floor((pRoot.Position - root.Position).Magnitude / 3)
        label.Text = object.Name .. "\n[" .. dist .. " M]"
    end
end

local function addListEntry(object)
    if knownFruits[object] then return end
    knownFruits[object] = true
    table.insert(fruitObjects, object)
    if #fruitObjects > 30 then
        local oldest = table.remove(fruitObjects, 1)
        knownFruits[oldest] = nil
    end
    
    local entry = make("TextLabel", {
        Size = UDim2.new(1, -10, 0, 25),
        BackgroundColor3 = PANEL,
        Font = Enum.Font.GothamSemibold,
        Text = "  " .. object.Name,
        TextColor3 = TEXT,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, list)
    make("UICorner", {CornerRadius = UDim.new(0, 4)}, entry)
    notifyFruit(object.Name)
end

function scanAll()
    for _, object in ipairs(Workspace:GetChildren()) do
        if isFruit(object) then
            addListEntry(object)
            if espEnabled then addESP(object) end
        end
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
                if d <= detectionRange and d < nearestDist then
                    nearest, nearestDist = object, d
                end
            end
        end
    end
    return nearest
end

local function flyToFruit(object, token)
    local character = LocalPlayer.Character
    local pRoot = character and character:FindFirstChild("HumanoidRootPart")
    local tRoot = object and getRoot(object)
    if not character or not pRoot or not tRoot or not tRoot:IsA("BasePart") then return false end
    
    local targetCFrame = tRoot.CFrame * CFrame.new(0, 1.5, 0)
    local duration = math.clamp((pRoot.Position - tRoot.Position).Magnitude / flightSpeed, 0.45, 8)
    flightTarget.CFrame = pRoot.CFrame
    
    local colStates = {}
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then
            colStates[d] = d.CanCollide
            d.CanCollide = false
        end
    end
    
    local tween = TweenService:Create(flightTarget, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
    tween:Play()
    
    while tween.PlaybackState == Enum.PlaybackState.Playing do
        if not running or not autoTravelEnabled or token ~= autoTravelToken then
            tween:Cancel()
            for part, state in pairs(colStates) do if part and part.Parent then part.CanCollide = state end end
            return false
        end
        pRoot.CFrame = flightTarget.CFrame
        RunService.Heartbeat:Wait()
    end
    
    for part, state in pairs(colStates) do if part and part.Parent then part.CanCollide = state end end
    if tween.PlaybackState == Enum.PlaybackState.Completed then pRoot.CFrame = targetCFrame end
    return true
end

local function holdAtFruit(object, token)
    for _ = 1, 20 do
        if not running or not autoTravelEnabled or token ~= autoTravelToken then return false end
        if not object or not object.Parent or not isFruit(object) then return true end
        local character = LocalPlayer.Character
        local pRoot = character and character:FindFirstChild("HumanoidRootPart")
        local tRoot = getRoot(object)
        if pRoot and tRoot and tRoot:IsA("BasePart") then
            pRoot.CFrame = tRoot.CFrame * CFrame.new(0, 1.5, 0)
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
                if flyToFruit(target, thisToken) then
                    holdAtFruit(target, thisToken)
                end
                task.wait(0.15)
            else
                task.wait(0.5)
            end
        end
    end)
end

-- ==========================================
-- EVENTOS DA UI
-- ==========================================

connect(fab.MouseButton1Click, function()
    mainFrame.Visible = not mainFrame.Visible
    if mainFrame.Visible then
        mainFrame.Size = UDim2.fromOffset(480, 0)
        TweenService:Create(mainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(480, 320)}):Play()
    end
end)

local draggingFab, fabStart, fabStartPos
connect(fab.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingFab = true
        fabStart = input.Position
        fabStartPos = fab.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then draggingFab = false end
        end)
    end
end)
connect(UserInputService.InputChanged, function(input)
    if draggingFab and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - fabStart
        fab.Position = UDim2.new(fabStartPos.X.Scale, fabStartPos.X.Offset + delta.X, fabStartPos.Y.Scale, fabStartPos.Y.Offset + delta.Y)
    end
end)

local draggingWin, winStart, winStartPos
connect(topbar.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingWin = true
        winStart = input.Position
        winStartPos = mainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then draggingWin = false end
        end)
    end
end)
connect(UserInputService.InputChanged, function(input)
    if draggingWin and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - winStart
        mainFrame.Position = UDim2.new(winStartPos.X.Scale, winStartPos.X.Offset + delta.X, winStartPos.Y.Scale, winStartPos.Y.Offset + delta.Y)
    end
end)

connect(closeButton.MouseButton1Click, function()
    running = false
    autoTravelEnabled = false
    autoTravelToken = autoTravelToken + 1
    if flightTarget then flightTarget:Destroy() end
    gui:Destroy()
end)

local scanClock = 0
connect(RunService.Heartbeat, function(dt)
    if not running then return end
    scanClock = scanClock + dt
    if scanClock >= 0.25 then
        scanClock = 0
        scanAll()
    end
end)

scanAll()
