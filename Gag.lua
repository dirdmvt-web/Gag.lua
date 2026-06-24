-- ================================================
-- Grow a Garden 2 | Auto Script
-- Совместимость: Roblox Delta Executor
-- Версия: 1.0.0
-- ================================================

-- ============ СЕРВИСЫ ============
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============ КОНФИГУРАЦИЯ ПО УМОЛЧАНИЮ ============
local Config = {
    AutoHarvest = false,
    AutoSell = false,
    AutoBuy = false,
    HarvestDelay = 1.5,
    SellDelay = 1.0,
    BuyDelay = 2.0,
    SelectedSeed = "Carrot",
    BuyAmount = 1,
}

-- ============ СПИСОК СЕМЯН ============
local SeedList = {
    "Carrot", "Strawberry", "Blueberry", "Tomato",
    "Watermelon", "Pumpkin", "Corn", "Sunflower",
    "Rose", "Tulip", "Grape", "Pineapple"
}

-- ============ СОХРАНЕНИЕ / ЗАГРУЗКА НАСТРОЕК ============
local SaveKey = "GAG2_AutoScript_Settings"

local function SaveSettings()
    local ok, err = pcall(function()
        if writefile then
            writefile(SaveKey .. ".json", HttpService:JSONEncode(Config))
        end
    end)
    if not ok then
        warn("[GAG2] Не удалось сохранить настройки: " .. tostring(err))
    end
end

local function LoadSettings()
    local ok, result = pcall(function()
        if readfile and isfile and isfile(SaveKey .. ".json") then
            local data = HttpService:JSONDecode(readfile(SaveKey .. ".json"))
            for k, v in pairs(data) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        end
    end)
    if not ok then
        warn("[GAG2] Не удалось загрузить настройки: " .. tostring(result))
    end
end

LoadSettings()

-- ============ ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ============

-- Безопасное получение объекта
local function SafeFind(parent, path)
    if not parent then return nil end
    local current = parent
    for _, name in ipairs(path) do
        if not current then return nil end
        local child = current:FindFirstChild(name)
        if not child then return nil end
        current = child
    end
    return current
end

-- Безопасный вызов RemoteEvent / RemoteFunction
local function SafeFireRemote(remotePath, ...)
    local ok, err = pcall(function()
        local remote = SafeFind(game, remotePath)
        if remote and (remote:IsA("RemoteEvent") or remote:IsA("RemoteFunction")) then
            if remote:IsA("RemoteEvent") then
                remote:FireServer(...)
            else
                remote:InvokeServer(...)
            end
            return true
        end
    end)
    if not ok then
        warn("[GAG2] Ошибка вызова remote: " .. tostring(err))
    end
end

-- ============ ЛОГИКА СКРИПТА ============

local StatusLog = {}
local function Log(msg)
    local time = os.date("%H:%M:%S")
    local entry = "[" .. time .. "] " .. msg
    table.insert(StatusLog, 1, entry)
    if #StatusLog > 20 then
        table.remove(StatusLog, #StatusLog)
    end
    -- Обновление UI лога (если GUI уже создан)
    if _G.GAG2_UpdateLog then
        _G.GAG2_UpdateLog()
    end
end

-- Автосбор урожая
local function DoHarvest()
    local workspace = game:GetService("Workspace")
    local garden = workspace:FindFirstChild("Garden") or workspace:FindFirstChild("Gardens")
    if not garden then
        Log("⚠ Сад не найден в Workspace")
        return
    end

    local playerGarden = garden:FindFirstChild(LocalPlayer.Name) or garden
    local harvested = 0

    for _, plant in ipairs(playerGarden:GetDescendants()) do
        if not Config.AutoHarvest then break end

        local ok, err = pcall(function()
            -- Проверяем, является ли объект спелым растением
            if plant:IsA("Model") or plant:IsA("BasePart") then
                local harvestPart = plant:FindFirstChild("HarvestPart")
                    or plant:FindFirstChild("Hitbox")
                    or plant:FindFirstChild("ClickDetector") and plant
                    or nil

                if harvestPart then
                    local clickDetector = harvestPart:FindFirstChildOfClass("ClickDetector")
                        or plant:FindFirstChildOfClass("ClickDetector")

                    if clickDetector then
                        fireclickdetector(clickDetector)
                        harvested = harvested + 1
                        task.wait(0.05)
                    end
                end

                -- Попытка через ProximityPrompt
                local prompt = plant:FindFirstChildOfClass("ProximityPrompt")
                    or plant:FindFirstChild("HarvestPrompt")
                if prompt then
                    fireproximityprompt(prompt)
                    harvested = harvested + 1
                    task.wait(0.05)
                end
            end
        end)

        if not ok then
            warn("[GAG2] Ошибка при сборе: " .. tostring(err))
        end
    end

    if harvested > 0 then
        Log("🌿 Собрано растений: " .. harvested)
    end
end

-- Автопродажа
local function DoSell()
    local ok, err = pcall(function()
        -- Ищем зону продажи
        local workspace = game:GetService("Workspace")
        local sellZone = workspace:FindFirstChild("SellArea")
            or workspace:FindFirstChild("Shop")
            or workspace:FindFirstChild("ShopArea")
            or workspace:FindFirstChild("Market")

        if sellZone then
            -- Через ProximityPrompt
            for _, desc in ipairs(sellZone:GetDescendants()) do
                if desc:IsA("ProximityPrompt") then
                    fireproximityprompt(desc)
                    task.wait(0.1)
                end
            end

            -- Через ClickDetector
            for _, desc in ipairs(sellZone:GetDescendants()) do
                if desc:IsA("ClickDetector") then
                    fireclickdetector(desc)
                    task.wait(0.1)
                end
            end
        end

        -- Попытка через RemoteEvent
        SafeFireRemote({"ReplicatedStorage", "Remotes", "SellCrops"})
        SafeFireRemote({"ReplicatedStorage", "Remotes", "Sell"})
        SafeFireRemote({"ReplicatedStorage", "Events", "SellAll"})

    end)

    if not ok then
        warn("[GAG2] Ошибка при продаже: " .. tostring(err))
    else
        Log("💰 Продажа урожая...")
    end
end

-- Автопокупка семян
local function DoBuy()
    local ok, err = pcall(function()
        local seedName = Config.SelectedSeed
        local amount = Config.BuyAmount

        -- Через RemoteEvent
        SafeFireRemote({"ReplicatedStorage", "Remotes", "BuySeed"}, seedName, amount)
        SafeFireRemote({"ReplicatedStorage", "Remotes", "PurchaseSeed"}, seedName, amount)
        SafeFireRemote({"ReplicatedStorage", "Events", "BuyItem"}, seedName, amount)

        -- Через магазин в Workspace
        local workspace = game:GetService("Workspace")
        local shop = workspace:FindFirstChild("SeedShop") or workspace:FindFirstChild("Shop")
        if shop then
            local seedItem = shop:FindFirstChild(seedName)
            if seedItem then
                local prompt = seedItem:FindFirstChildOfClass("ProximityPrompt")
                if prompt then
                    fireproximityprompt(prompt)
                end
                local click = seedItem:FindFirstChildOfClass("ClickDetector")
                if click then
                    fireclickdetector(click)
                end
            end
        end

    end)

    if not ok then
        warn("[GAG2] Ошибка при покупке: " .. tostring(err))
    else
        Log("🌱 Покупка семян: " .. Config.SelectedSeed .. " x" .. Config.BuyAmount)
    end
end

-- ============ ГЛАВНЫЙ ЦИКЛ ============
local Threads = {}

local function StartThread(name, func, delayKey)
    if Threads[name] then
        task.cancel(Threads[name])
    end
    Threads[name] = task.spawn(function()
        while Config[name] do
            func()
            task.wait(Config[delayKey] or 1.5)
        end
    end)
end

local function UpdateThreads()
    if Config.AutoHarvest then
        StartThread("AutoHarvest", DoHarvest, "HarvestDelay")
    else
        if Threads["AutoHarvest"] then
            task.cancel(Threads["AutoHarvest"])
            Threads["AutoHarvest"] = nil
        end
    end

    if Config.AutoSell then
        StartThread("AutoSell", DoSell, "SellDelay")
    else
        if Threads["AutoSell"] then
            task.cancel(Threads["AutoSell"])
            Threads["AutoSell"] = nil
        end
    end

    if Config.AutoBuy then
        StartThread("AutoBuy", DoBuy, "BuyDelay")
    else
        if Threads["AutoBuy"] then
            task.cancel(Threads["AutoBuy"])
            Threads["AutoBuy"] = nil
        end
    end
end

-- ============ GUI ============

-- Цвета темы
local Theme = {
    BG        = Color3.fromRGB(15, 15, 20),
    Panel     = Color3.fromRGB(22, 22, 30),
    Card      = Color3.fromRGB(30, 30, 42),
    Accent    = Color3.fromRGB(100, 220, 140),
    AccentDim = Color3.fromRGB(40, 90, 55),
    Text      = Color3.fromRGB(230, 230, 240),
    TextDim   = Color3.fromRGB(130, 130, 150),
    Red       = Color3.fromRGB(220, 80, 80),
    Orange    = Color3.fromRGB(230, 160, 60),
    Border    = Color3.fromRGB(50, 50, 65),
}

-- Удаляем старый GUI при перезапуске
if PlayerGui:FindFirstChild("GAG2_GUI") then
    PlayerGui:FindFirstChild("GAG2_GUI"):Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "GAG2_GUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = PlayerGui

-- Главное окно
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 480, 0, 540)
MainFrame.Position = UDim2.new(0.5, -240, 0.5, -270)
MainFrame.BackgroundColor3 = Theme.BG
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

-- Скругление
local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 14)
MainCorner.Parent = MainFrame

-- Граница
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Theme.Border
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

-- Тень (через Image)
local Shadow = Instance.new("ImageLabel")
Shadow.Name = "Shadow"
Shadow.Size = UDim2.new(1, 40, 1, 40)
Shadow.Position = UDim2.new(0, -20, 0, -20)
Shadow.BackgroundTransparency = 1
Shadow.Image = "rbxassetid://6014261993"
Shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
Shadow.ImageTransparency = 0.4
Shadow.ScaleType = Enum.ScaleType.Slice
Shadow.SliceCenter = Rect.new(49, 49, 450, 450)
Shadow.ZIndex = -1
Shadow.Parent = MainFrame

-- ======= ШАПКА =======
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 56)
Header.BackgroundColor3 = Theme.Panel
Header.BorderSizePixel = 0
Header.Parent = MainFrame

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 14)
HeaderCorner.Parent = Header

-- Маска нижних углов шапки
local HeaderMask = Instance.new("Frame")
HeaderMask.Size = UDim2.new(1, 0, 0, 14)
HeaderMask.Position = UDim2.new(0, 0, 1, -14)
HeaderMask.BackgroundColor3 = Theme.Panel
HeaderMask.BorderSizePixel = 0
HeaderMask.Parent = Header

-- Иконка / Эмодзи
local HeaderIcon = Instance.new("TextLabel")
HeaderIcon.Size = UDim2.new(0, 40, 0, 40)
HeaderIcon.Position = UDim2.new(0, 12, 0.5, -20)
HeaderIcon.BackgroundTransparency = 1
HeaderIcon.Text = "🌱"
HeaderIcon.TextSize = 26
HeaderIcon.Font = Enum.Font.GothamBold
HeaderIcon.Parent = Header

-- Заголовок
local HeaderTitle = Instance.new("TextLabel")
HeaderTitle.Size = UDim2.new(0, 200, 0, 28)
HeaderTitle.Position = UDim2.new(0, 56, 0, 8)
HeaderTitle.BackgroundTransparency = 1
HeaderTitle.Text = "Grow a Garden 2"
HeaderTitle.TextColor3 = Theme.Text
HeaderTitle.TextSize = 18
HeaderTitle.Font = Enum.Font.GothamBold
HeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
HeaderTitle.Parent = Header

local HeaderSub = Instance.new("TextLabel")
HeaderSub.Size = UDim2.new(0, 200, 0, 18)
HeaderSub.Position = UDim2.new(0, 56, 0, 32)
HeaderSub.BackgroundTransparency = 1
HeaderSub.Text = "Auto Script v1.0"
HeaderSub.TextColor3 = Theme.Accent
HeaderSub.TextSize = 12
HeaderSub.Font = Enum.Font.Gotham
HeaderSub.TextXAlignment = Enum.TextXAlignment.Left
HeaderSub.Parent = Header

-- Кнопка закрыть
local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 32, 0, 32)
CloseBtn.Position = UDim2.new(1, -44, 0.5, -16)
CloseBtn.BackgroundColor3 = Theme.Red
CloseBtn.Text = "✕"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 14
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.BorderSizePixel = 0
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 8)
CloseCorner.Parent = CloseBtn

-- Кнопка свернуть
local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 32, 0, 32)
MinBtn.Position = UDim2.new(1, -82, 0.5, -16)
MinBtn.BackgroundColor3 = Theme.Orange
MinBtn.Text = "—"
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.TextSize = 16
MinBtn.Font = Enum.Font.GothamBold
MinBtn.BorderSizePixel = 0
MinBtn.Parent = Header

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 8)
MinCorner.Parent = MinBtn

-- ======= ВКЛАДКИ =======
local TabBar = Instance.new("Frame")
TabBar.Name = "TabBar"
TabBar.Size = UDim2.new(1, -24, 0, 38)
TabBar.Position = UDim2.new(0, 12, 0, 62)
TabBar.BackgroundColor3 = Theme.Card
TabBar.BorderSizePixel = 0
TabBar.Parent = MainFrame

local TabCorner = Instance.new("UICorner")
TabCorner.CornerRadius = UDim.new(0, 10)
TabCorner.Parent = TabBar

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.Padding = UDim.new(0, 4)
TabLayout.Parent = TabBar

local TabPadding = Instance.new("UIPadding")
TabPadding.PaddingLeft = UDim.new(0, 6)
TabPadding.PaddingRight = UDim.new(0, 6)
TabPadding.Parent = TabBar

-- Контент вкладок
local ContentHolder = Instance.new("Frame")
ContentHolder.Name = "ContentHolder"
ContentHolder.Size = UDim2.new(1, -24, 1, -170)
ContentHolder.Position = UDim2.new(0, 12, 0, 108)
ContentHolder.BackgroundTransparency = 1
ContentHolder.ClipsDescendants = true
ContentHolder.Parent = MainFrame

-- ======= СТАТУС-ПАНЕЛЬ =======
local StatusPanel = Instance.new("Frame")
StatusPanel.Name = "StatusPanel"
StatusPanel.Size = UDim2.new(1, -24, 0, 52)
StatusPanel.Position = UDim2.new(0, 12, 1, -60)
StatusPanel.BackgroundColor3 = Theme.Card
StatusPanel.BorderSizePixel = 0
StatusPanel.Parent = MainFrame

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 10)
StatusCorner.Parent = StatusPanel

local StatusStroke = Instance.new("UIStroke")
StatusStroke.Color = Theme.Border
StatusStroke.Thickness = 1
StatusStroke.Parent = StatusPanel

local StatusDot = Instance.new("Frame")
StatusDot.Size = UDim2.new(0, 8, 0, 8)
StatusDot.Position = UDim2.new(0, 14, 0.5, -4)
StatusDot.BackgroundColor3 = Theme.Red
StatusDot.BorderSizePixel = 0
StatusDot.Parent = StatusPanel

local SDotCorner = Instance.new("UICorner")
SDotCorner.CornerRadius = UDim.new(0.5, 0)
SDotCorner.Parent = StatusDot

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -90, 1, 0)
StatusLabel.Position = UDim2.new(0, 32, 0, 0)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Все функции отключены"
StatusLabel.TextColor3 = Theme.TextDim
StatusLabel.TextSize = 12
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.TextTruncate = Enum.TextTruncate.AtEnd
StatusLabel.Parent = StatusPanel

local StatusTime = Instance.new("TextLabel")
StatusTime.Size = UDim2.new(0, 70, 1, 0)
StatusTime.Position = UDim2.new(1, -78, 0, 0)
StatusTime.BackgroundTransparency = 1
StatusTime.Text = "00:00:00"
StatusTime.TextColor3 = Theme.TextDim
StatusTime.TextSize = 11
StatusTime.Font = Enum.Font.Code
StatusTime.TextXAlignment = Enum.TextXAlignment.Right
StatusTime.Parent = StatusPanel

-- Анимация точки статуса
task.spawn(function()
    while true do
        local active = Config.AutoHarvest or Config.AutoSell or Config.AutoBuy
        if active then
            TweenService:Create(StatusDot, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
                BackgroundColor3 = Theme.Accent,
                Size = UDim2.new(0, 10, 0, 10),
                Position = UDim2.new(0, 13, 0.5, -5)
            }):Play()
        else
            StatusDot.BackgroundColor3 = Theme.Red
            StatusDot.Size = UDim2.new(0, 8, 0, 8)
            StatusDot.Position = UDim2.new(0, 14, 0.5, -4)
        end
        task.wait(1)
    end
end)

-- Обновление времени
task.spawn(function()
    while true do
        StatusTime.Text = os.date("%H:%M:%S")
        task.wait(1)
    end
end)

-- ======= СОЗДАНИЕ ВКЛАДКИ =======
local CurrentTab = nil
local TabFrames = {}
local TabButtons = {}

local function CreateTab(name, icon)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 100, 0, 28)
    btn.BackgroundColor3 = Theme.Panel
    btn.Text = icon .. " " .. name
    btn.TextColor3 = Theme.TextDim
    btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = TabBar

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 8)
    btnCorner.Parent = btn

    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1
    frame.ScrollBarThickness = 3
    frame.ScrollBarImageColor3 = Theme.Accent
    frame.BorderSizePixel = 0
    frame.Visible = false
    frame.CanvasSize = UDim2.new(0, 0, 0, 0)
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.Parent = ContentHolder

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = frame

    local padding = Instance.new("UIPadding")
    padding.PaddingBottom = UDim.new(0, 8)
    padding.Parent = frame

    TabFrames[name] = frame
    TabButtons[name] = btn

    btn.MouseButton1Click:Connect(function()
        -- Переключение вкладки
        for n, f in pairs(TabFrames) do
            f.Visible = false
            TweenService:Create(TabButtons[n], TweenInfo.new(0.2), {
                BackgroundColor3 = Theme.Panel,
                TextColor3 = Theme.TextDim
            }):Play()
        end
        frame.Visible = true
        TweenService:Create(btn, TweenInfo.new(0.2), {
            BackgroundColor3 = Theme.Accent,
            TextColor3 = Color3.fromRGB(10, 30, 15)
        }):Play()
        CurrentTab = name
    end)

    return frame
end

-- ======= ПЕРЕКЛЮЧАТЕЛЬ (TOGGLE) =======
local function CreateToggle(parent, label, description, configKey, order)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -4, 0, 64)
    card.BackgroundColor3 = Theme.Card
    card.BorderSizePixel = 0
    card.LayoutOrder = order or 1
    card.Parent = parent

    local cardCorner = Instance.new("UICorner")
    cardCorner.CornerRadius = UDim.new(0, 10)
    cardCorner.Parent = card

    local cardStroke = Instance.new("UIStroke")
    cardStroke.Color = Theme.Border
    cardStroke.Thickness = 1
    cardStroke.Parent = card

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -80, 0, 24)
    lbl.Position = UDim2.new(0, 14, 0, 10)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 =
