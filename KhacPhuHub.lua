--[[
    KhacPhu Hub — bản tự viết (không cần key, không nhập key)
    Cách dùng: đưa file này lên GitHub (raw), rồi chạy:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/KhacPhuHub.lua"))()
    Bật/tắt menu: RightShift hoặc nút X (thu lại thành icon nhỏ, bấm để mở lại)
]]

repeat task.wait() until game:IsLoaded()
local Players = game:GetService("Players")
repeat task.wait() until Players.LocalPlayer
local plr = Players.LocalPlayer
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local PlayerGui = plr:WaitForChild("PlayerGui")

----------------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------------
local Config = {
    AutoFarm = false,
    FarmFilter = "",
    FarmDelay = 0.25,
    AutoQuest = false,
    QuestName = "BanditQuest1",
    QuestLevel = 1,
    AutoChest = false,
    ChestRadius = 500,
    FruitSniper = false,
    FruitRadius = 500,
    ESPEnemy = false,
    ESPFruit = false,
    AntiAFK = true,
    FastAttack = false,
    WalkSpeedEnabled = false,
    WalkSpeed = 32,
    JumpEnabled = false,
    JumpPower = 120,
    FarmLevel = false,
    MaxLevel = 3000,
    ESPPlayer = false,
    ESPIsland = false,
    IslandKeyword = "island",
    RaidIsland = "Flame",
    AutoRaid = false,
    RaceKeyword = "Trial",
    RaceAuto = false,
    Aimbot = false,
    AimbotPlayers = true,
    AimbotEnemies = true,
    AimbotRange = 400,
    AutoSkill = false,
    SkillDelay = 0.35,
    AutoBounty = false,
    AutoRandomFruit = false,
    RandomDelay = 1.5,
    StatAuto = false,
    StatName = "Melee",
    StatAmount = 1,
}

----------------------------------------------------------------------
-- HELPERS
----------------------------------------------------------------------
local function getChar()
    return plr.Character
end

local function getRoot()
    local c = plr.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
    local c = plr.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function isAlive()
    local h = getHum()
    return h ~= nil and h.Health > 0
end

local function tpTo(pos)
    local root = getRoot()
    if root then
        root.CFrame = CFrame.new(pos)
    end
end

-- Remotes
local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
local CommF_ = Remotes and Remotes:FindFirstChild("CommF_")

local function invoke(...)
    if not CommF_ then return nil end
    local args = { ... }
    local ok, res = pcall(function()
        return CommF_:InvokeServer(table.unpack(args))
    end)
    if ok then return res end
end

-- Lấy cấp độ người chơi (thử nhiều nguồn cho chắc)
local function getLevel()
    local ok, v = pcall(function() return plr:GetAttribute("Level") end)
    if ok and type(v) == "number" then return v end
    local lv = plr:FindFirstChild("Level")
    if lv and lv:IsA("ValueBase") then return lv.Value end
    local data = plr:FindFirstChild("Data")
    if data then
        local dlv = data:FindFirstChild("Level")
        if dlv and dlv:IsA("ValueBase") then return dlv.Value end
    end
    local stats = plr:FindFirstChild("leaderstats")
    if stats then
        local slv = stats:FindFirstChild("Level")
        if slv and slv:IsA("ValueBase") then return slv.Value end
    end
    local res = invoke("GetPlayerLevel")
    if type(res) == "number" then return res end
    return nil
end

-- Enemies
local function isEnemy(model)
    if not model or model == getChar() then return false end
    if not model:IsA("Model") then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if not model:FindFirstChild("HumanoidRootPart") then return false end
    local p = model.Parent
    if p then
        local pn = string.lower(p.Name)
        if string.find(pn, "npc", 1, true) or string.find(pn, "character", 1, true) then
            return false
        end
    end
    return true
end

local function getEnemyList()
    local list = {}
    local seen = {}
    local function add(m)
        if m and not seen[m] and isEnemy(m) then
            seen[m] = true
            table.insert(list, m)
        end
    end
    local ef = Workspace:FindFirstChild("Enemies")
    if ef then
        for _, v in ipairs(ef:GetChildren()) do add(v) end
    end
    for _, v in ipairs(Workspace:GetChildren()) do
        if v:IsA("Model") then add(v) end
    end
    return list
end

local function findNearestEnemy(filterText)
    local root = getRoot()
    if not root then return nil end
    filterText = string.lower(filterText or "")
    local best, bestDist = nil, math.huge
    for _, e in ipairs(getEnemyList()) do
        local eRoot = e:FindFirstChild("HumanoidRootPart")
        if eRoot then
            local nm = string.lower(e.Name)
            if filterText == "" or string.find(nm, filterText, 1, true) then
                local d = (eRoot.Position - root.Position).Magnitude
                if d < bestDist then
                    best, bestDist = e, d
                end
            end
        end
    end
    return best, bestDist
end

-- Attack
local ATTACK_KEYS = { "Z", "X", "C", "V", "F" }

local function sendKey(key)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, key, false, game)
        task.wait(0.02)
        VirtualInputManager:SendKeyEvent(false, key, false, game)
    end)
end

local function attack()
    for _, k in ipairs(ATTACK_KEYS) do
        sendKey(k)
    end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
end

-- Chests
local function getChestList()
    local list = {}
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("BasePart") or v:IsA("Model") then
            local nm = string.lower(v.Name)
            if string.find(nm, "chest", 1, true) then
                table.insert(list, v)
            end
        end
    end
    return list
end

local function getPosOf(v)
    if v:IsA("BasePart") then
        return v.Position
    end
    local part = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("Handle") or v:FindFirstChildWhichIsA("BasePart")
    if part then
        return part.Position
    end
    return nil
end

-- Tìm đối tượng gần nhất theo từ khoá trong tên (NPC / đảo / vật)
local function findClosestByKeyword(keyword)
    local root = getRoot()
    if not root then return nil end
    keyword = string.lower(keyword or "")
    if keyword == "" then return nil end
    local best, bestDist = nil, math.huge
    for _, v in ipairs(Workspace:GetDescendants()) do
        if (v:IsA("Model") or v:IsA("BasePart")) and string.find(string.lower(v.Name), keyword, 1, true) then
            local p = getPosOf(v)
            if p then
                local d = (p - root.Position).Magnitude
                if d < bestDist then
                    best, bestDist = v, d
                end
            end
        end
    end
    return best
end

local function tpByKeyword(keyword)
    local v = findClosestByKeyword(keyword)
    if v then
        local p = getPosOf(v)
        if p then
            tpTo(p + Vector3.new(0, 5, 0))
            return true
        end
    end
    return false
end

local function findNearestChest()
    local root = getRoot()
    if not root then return nil end
    local best, bestDist = nil, Config.ChestRadius or 500
    for _, c in ipairs(getChestList()) do
        local p = getPosOf(c)
        if p then
            local d = (p - root.Position).Magnitude
            if d < bestDist then
                best, bestDist = c, d
            end
        end
    end
    return best
end

-- Fruits
local function isFruit(v)
    local nm = string.lower(v.Name)
    return string.find(nm, "fruit", 1, true) ~= nil
end

local function getFruitList()
    local list = {}
    for _, v in ipairs(Workspace:GetDescendants()) do
        if (v:IsA("BasePart") or v:IsA("Model") or v:IsA("Tool")) and isFruit(v) then
            table.insert(list, v)
        end
    end
    return list
end

local function findNearestFruit()
    local root = getRoot()
    if not root then return nil end
    local best, bestDist = nil, Config.FruitRadius or 500
    for _, f in ipairs(getFruitList()) do
        local p = getPosOf(f)
        if p then
            local d = (p - root.Position).Magnitude
            if d < bestDist then
                best, bestDist = f, d
            end
        end
    end
    return best
end

-- Touch (nhặt vật phẩm)
local function fireTouch(part)
    pcall(function()
        local root = getRoot()
        if root and part then
            firetouchinterest(root, part, 0)
            firetouchinterest(root, part, 1)
        end
    end)
end

----------------------------------------------------------------------
-- GUI LIB
----------------------------------------------------------------------
local function new(class, props)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then
            inst[k] = v
        end
    end
    if props and props.Parent then
        inst.Parent = props.Parent
    end
    return inst
end

for _, oldName in ipairs({ "BF_FullHub", "KhacPhuHub", "KhacPhuHub_Icon" }) do
    local old = PlayerGui:FindFirstChild(oldName)
    if old then old:Destroy() end
end

local gui = new("ScreenGui", {
    Name = "KhacPhuHub",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 10,
    Parent = PlayerGui,
})

-- GUI riêng cho icon nổi (hiện khi menu đang đóng)
local iconGui = new("ScreenGui", {
    Name = "KhacPhuHub_Icon",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 11,
    Enabled = false,
    Parent = PlayerGui,
})

local main = new("Frame", {
    Name = "Main",
    Size = UDim2.new(0, 560, 0, 360),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(18, 18, 24),
    BorderSizePixel = 0,
    Parent = gui,
})
new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = main })

local function openMenu()
    main.Visible = true
    iconGui.Enabled = false
end

local function closeMenu()
    main.Visible = false
    iconGui.Enabled = true
end

local header = new("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Color3.fromRGB(28, 28, 38),
    BorderSizePixel = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = header })

new("TextLabel", {
    Name = "Title",
    Size = UDim2.new(1, -70, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "KhacPhu Hub",
    TextColor3 = Color3.fromRGB(255, 220, 100),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = header,
})

local closeBtn = new("TextButton", {
    Name = "Close",
    Size = UDim2.new(0, 34, 1, 0),
    Position = UDim2.new(1, -34, 0, 0),
    BackgroundColor3 = Color3.fromRGB(60, 30, 30),
    BorderSizePixel = 0,
    Text = "X",
    TextColor3 = Color3.fromRGB(255, 120, 120),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    Parent = header,
})
closeBtn.MouseButton1Click:Connect(function()
    closeMenu()
end)

-- kéo cửa sổ
do
    local dragging = false
    local dragInput, dragStart, startPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- Icon nổi: bấm để mở lại menu, kéo để dời chỗ
local iconBtn = new("TextButton", {
    Name = "Icon",
    Size = UDim2.new(0, 54, 0, 54),
    Position = UDim2.new(0, 16, 0.5, -27),
    BackgroundColor3 = Color3.fromRGB(28, 28, 40),
    BorderSizePixel = 0,
    Text = "KP",
    TextColor3 = Color3.fromRGB(255, 220, 100),
    Font = Enum.Font.GothamBold,
    TextSize = 18,
    Parent = iconGui,
})
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iconBtn })
new("UIStroke", { Color = Color3.fromRGB(255, 220, 100), Thickness = 1.5, Parent = iconBtn })

do
    local dragging, dragStart, startPos, moved = false, nil, nil, false
    iconBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragStart = input.Position
            startPos = iconBtn.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            if math.abs(delta.X) > 3 or math.abs(delta.Y) > 3 then
                moved = true
            end
            iconBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    iconBtn.MouseButton1Click:Connect(function()
        if not moved then
            openMenu()
        end
    end)
end

-- Sidebar
local sidebar = new("Frame", {
    Name = "Sidebar",
    Size = UDim2.new(0, 130, 1, -42),
    Position = UDim2.new(0, 8, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 24, 32),
    BorderSizePixel = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = sidebar })

local content = new("Frame", {
    Name = "Content",
    Size = UDim2.new(1, -154, 1, -42),
    Position = UDim2.new(0, 146, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 24, 32),
    BorderSizePixel = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = content })

local tabs = {}
local pages = {}

local function makePage(name, order)
    local page = new("ScrollingFrame", {
        Name = name,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = content,
    })

    new("UIListLayout", {
        Name = "ListLayout",
        FillDirection = Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        Parent = page,
    })
    new("UIPadding", {
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        Parent = page,
    })

    local tab = new("TextButton", {
        Name = name,
        Size = UDim2.new(1, -12, 0, 30),
        Position = UDim2.new(0, 6, 0, 6 + (order - 1) * 33),
        BackgroundColor3 = Color3.fromRGB(34, 34, 44),
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = Color3.fromRGB(235, 235, 235),
        Font = Enum.Font.GothamSemibold,
        TextSize = 13,
        Parent = sidebar,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = tab })

    tab.MouseButton1Click:Connect(function()
        for n, p in pairs(pages) do
            p.Visible = (n == name)
        end
        for n, t in pairs(tabs) do
            t.BackgroundColor3 = (n == name) and Color3.fromRGB(70, 60, 20) or Color3.fromRGB(34, 34, 44)
        end
    end)

    tabs[name] = tab
    pages[name] = page
    return page
end

local pageFarm = makePage("Farm", 1)
local pageQuest = makePage("Quest", 2)
local pageFruit = makePage("Fruit", 3)
local pageESP = makePage("ESP", 4)
local pageTele = makePage("Dịch chuyển", 5)
local pageMisc = makePage("Khác", 6)
local pageRaid = makePage("Raid", 7)
local pageRace = makePage("Tộc", 8)
local pageCombat = makePage("Combat", 9)

local PAGE_H = 0
local function addCard(page)
    PAGE_H = PAGE_H + 1
    return new("Frame", {
        Size = UDim2.new(1, -16, 0, 40),
        Position = UDim2.new(0, 8, 0, 8 + (#page:GetChildren()) * 0),
        BackgroundColor3 = Color3.fromRGB(32, 32, 42),
        BorderSizePixel = 0,
        Parent = page,
    })
end

-- Toggle row
local toggleButtons = {}

local function setToggle(key, value)
    Config[key] = value
    local b = toggleButtons[key]
    if b then
        b.Text = value and "ON" or "OFF"
        b.BackgroundColor3 = value and Color3.fromRGB(70, 140, 70) or Color3.fromRGB(60, 60, 70)
    end
end

local function addToggle(page, text, key)
    local row = new("Frame", {
        Size = UDim2.new(1, -16, 0, 36),
        BackgroundColor3 = Color3.fromRGB(32, 32, 42),
        BorderSizePixel = 0,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    new("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Color3.fromRGB(235, 235, 235),
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local btn = new("TextButton", {
        Size = UDim2.new(0, 54, 0, 24),
        Position = UDim2.new(1, -62, 0.5, -12),
        BackgroundColor3 = Color3.fromRGB(60, 60, 70),
        BorderSizePixel = 0,
        Text = Config[key] and "ON" or "OFF",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    if Config[key] then
        btn.BackgroundColor3 = Color3.fromRGB(70, 140, 70)
    end
    toggleButtons[key] = btn
    btn.MouseButton1Click:Connect(function()
        setToggle(key, not Config[key])
    end)
    return row
end

-- Button
local function addButton(page, text, fn)
    local btn = new("TextButton", {
        Size = UDim2.new(1, -16, 0, 32),
        BackgroundColor3 = Color3.fromRGB(50, 50, 70),
        BorderSizePixel = 0,
        Text = text,
        TextColor3 = Color3.fromRGB(240, 240, 240),
        Font = Enum.Font.GothamSemibold,
        TextSize = 13,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    btn.MouseButton1Click:Connect(function()
        pcall(fn)
    end)
    return btn
end

-- TextBox row
local function addTextBox(page, text, default, onChange)
    local row = new("Frame", {
        Size = UDim2.new(1, -16, 0, 34),
        BackgroundColor3 = Color3.fromRGB(32, 32, 42),
        BorderSizePixel = 0,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    new("TextLabel", {
        Size = UDim2.new(0.55, 0, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Color3.fromRGB(230, 230, 230),
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local box = new("TextBox", {
        Size = UDim2.new(0.4, -12, 0, 24),
        Position = UDim2.new(0.55, 0, 0.5, -12),
        BackgroundColor3 = Color3.fromRGB(20, 20, 28),
        BorderSizePixel = 0,
        Text = tostring(default),
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        ClearTextOnFocus = false,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = box })
    box.FocusLost:Connect(function()
        onChange(box.Text)
    end)
    return box
end

----------------------------------------------------------------------
-- PAGES
----------------------------------------------------------------------
-- Farm
addToggle(pageFarm, "Auto Farm (tự động đánh quái)", "AutoFarm")
addTextBox(pageFarm, "Lọc tên quái (trống = tất cả)", Config.FarmFilter, function(t) Config.FarmFilter = t end)
addTextBox(pageFarm, "Tốc độ farm (giây)", Config.FarmDelay, function(t) Config.FarmDelay = tonumber(t) or 0.25 end)
addToggle(pageFarm, "Auto Chest (tự nhặt rương)", "AutoChest")
addTextBox(pageFarm, "Bán kính rương", Config.ChestRadius, function(t) Config.ChestRadius = tonumber(t) or 500 end)
addToggle(pageFarm, "Chống AFK", "AntiAFK")
addToggle(pageFarm, "Đánh nhanh (Fast Attack)", "FastAttack")
addToggle(pageFarm, "Farm LV (tự cày cấp, max 3000)", "FarmLevel")
addTextBox(pageFarm, "Cấp tối đa (tối đa 3000)", Config.MaxLevel, function(t)
    Config.MaxLevel = math.min(3000, math.max(1, tonumber(t) or 3000))
end)

-- Quest
addToggle(pageQuest, "Auto Quest (tự nhận / trả nhiệm vụ)", "AutoQuest")
addTextBox(pageQuest, "Tên nhiệm vụ", Config.QuestName, function(t) Config.QuestName = t end)
addTextBox(pageQuest, "Cấp nhiệm vụ", Config.QuestLevel, function(t) Config.QuestLevel = tonumber(t) or 1 end)
addButton(pageQuest, "Nhận nhiệm vụ ngay", function()
    invoke("StartQuest", Config.QuestName, Config.QuestLevel)
end)
addButton(pageQuest, "Trả nhiệm vụ ngay", function()
    invoke("CompleteQuest")
end)
addButton(pageQuest, "Bỏ nhiệm vụ hiện tại", function()
    invoke("AbandonQuest")
end)

-- Fruit
addToggle(pageFruit, "Fruit Sniper (tự động đi lấy trái)", "FruitSniper")
addTextBox(pageFruit, "Bán kính quét trái", Config.FruitRadius, function(t) Config.FruitRadius = tonumber(t) or 500 end)
addButton(pageFruit, "Đi tới trái gần nhất", function()
    local f = findNearestFruit()
    if f then
        local p = getPosOf(f)
        if p then
            tpTo(p + Vector3.new(0, 3, 0))
            task.wait(0.2)
            if f:IsA("BasePart") then fireTouch(f) end
        end
    end
end)
addButton(pageFruit, "Đếm số trái đang có trên map", function()
    warn("[KhacPhu Hub] Số trái tìm thấy: " .. tostring(#getFruitList()))
end)
addToggle(pageFruit, "Auto random trái ác quỷ", "AutoRandomFruit")
addTextBox(pageFruit, "Nhịp random (giây)", Config.RandomDelay, function(t) Config.RandomDelay = tonumber(t) or 1.5 end)
addButton(pageFruit, "Random 1 lần ngay", function()
    invoke("GetFruit")
end)
addButton(pageFruit, "Tới chỗ Blox Fruit Dealer", function()
    tpByKeyword("fruit dealer")
end)

-- ESP
addToggle(pageESP, "ESP Quái (viền sáng quái vật)", "ESPEnemy")
addToggle(pageESP, "ESP Trái (viền + khoảng cách)", "ESPFruit")
addToggle(pageESP, "ESP Người chơi (kèm khoảng cách)", "ESPPlayer")
addToggle(pageESP, "ESP Đảo (kèm khoảng cách)", "ESPIsland")
addTextBox(pageESP, "Từ khoá ESP đảo (mặc định: island)", Config.IslandKeyword, function(t) Config.IslandKeyword = t end)

-- Teleport
addButton(pageTele, "Đến quái gần nhất", function()
    local e = findNearestEnemy(Config.FarmFilter)
    if e then
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then tpTo(r.Position + Vector3.new(0, 3, 2)) end
    end
end)
addButton(pageTele, "Đến rương gần nhất", function()
    local c = findNearestChest()
    if c then
        local p = getPosOf(c)
        if p then tpTo(p + Vector3.new(0, 3, 0)) end
    end
end)
addButton(pageTele, "Đến trái gần nhất", function()
    local f = findNearestFruit()
    if f then
        local p = getPosOf(f)
        if p then tpTo(p + Vector3.new(0, 3, 0)) end
    end
end)
local teleTarget = addTextBox(pageTele, "Tên người chơi", "", function() end)
addButton(pageTele, "Dịch chuyển tới người chơi", function()
    local name = teleTarget.Text
    if name == "" then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= plr and string.find(string.lower(p.Name), string.lower(name), 1, true) then
            local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if root then
                tpTo(root.Position + Vector3.new(0, 3, 0))
            end
            break
        end
    end
end)

-- Misc
addToggle(pageMisc, "Chỉnh tốc độ chạy (Speed)", "WalkSpeedEnabled")
addTextBox(pageMisc, "Tốc độ", Config.WalkSpeed, function(t) Config.WalkSpeed = tonumber(t) or 32 end)
addToggle(pageMisc, "Chỉnh lực nhảy (JumpPower)", "JumpEnabled")
addTextBox(pageMisc, "Lực nhảy", Config.JumpPower, function(t) Config.JumpPower = tonumber(t) or 120 end)
addButton(pageMisc, "Hồi sinh nhân vật (Reset)", function()
    local h = getHum()
    if h then h.Health = 0 end
end)
addButton(pageMisc, "Vào lại server (Rejoin)", function()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, plr)
end)
-- Chỉ số (stats)
addToggle(pageMisc, "Auto cộng chỉ số", "StatAuto")
addTextBox(pageMisc, "Chỉ số (Melee / Defense / Sword / Gun / Blox Fruit)", Config.StatName, function(t) Config.StatName = t end)
addTextBox(pageMisc, "Điểm mỗi lần cộng", Config.StatAmount, function(t) Config.StatAmount = math.max(1, tonumber(t) or 1) end)
addButton(pageMisc, "Cộng chỉ số 1 lần ngay", function()
    invoke("AddPoint", Config.StatName, math.max(1, tonumber(Config.StatAmount) or 1))
end)
addButton(pageMisc, "Đóng menu (còn icon nhỏ để mở lại)", function()
    closeMenu()
end)

-- Raid
addTextBox(pageRaid, "Đảo raid (Flame / Ice / Sand / Dark / Swan / Bird)", Config.RaidIsland, function(t) Config.RaidIsland = t end)
addToggle(pageRaid, "Auto Raid (tự bắt đầu + tự đánh)", "AutoRaid")
addButton(pageRaid, "Bắt đầu Raid (RaidsNpc Select)", function()
    invoke("RaidsNpc", "Select", Config.RaidIsland)
end)
addButton(pageRaid, "Kiểm tra Raid (RaidsNpc Check)", function()
    invoke("RaidsNpc", "Check")
end)
addButton(pageRaid, "Đi tới đảo Raid gần nhất", function()
    tpByKeyword("raid")
end)

-- Tộc (Race)
addTextBox(pageRace, "Từ khoá tìm NPC/đảo (Trial / Temple / Yeti)", Config.RaceKeyword, function(t) Config.RaceKeyword = t end)
addButton(pageRace, "Tới chỗ Trial (V2)", function() tpByKeyword("trial") end)
addButton(pageRace, "Tới chỗ Temple (V3)", function() tpByKeyword("temple") end)
addButton(pageRace, "Tới chỗ Yeti (V4)", function() tpByKeyword("yeti") end)
addButton(pageRace, "Tới theo từ khoá ở trên", function() tpByKeyword(Config.RaceKeyword) end)
addButton(pageRace, "Đến quái gần nhất", function()
    local e = findNearestEnemy(Config.FarmFilter)
    if e then
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then tpTo(r.Position + Vector3.new(0, 3, 2)) end
    end
end)
addToggle(pageRace, "Auto đánh quái (dùng khi làm trial)", "RaceAuto")

-- Combat (aimbot + bounty)
addToggle(pageCombat, "Aimbot (khóa camera vào mục tiêu)", "Aimbot")
addToggle(pageCombat, "Aim vào người chơi", "AimbotPlayers")
addToggle(pageCombat, "Aim vào quái", "AimbotEnemies")
addTextBox(pageCombat, "Tầm aim (studs)", Config.AimbotRange, function(t) Config.AimbotRange = tonumber(t) or 400 end)
addToggle(pageCombat, "Auto bấm chiêu (Z X C V F)", "AutoSkill")
addTextBox(pageCombat, "Nhịp bấm chiêu (giây)", Config.SkillDelay, function(t) Config.SkillDelay = tonumber(t) or 0.35 end)
addToggle(pageCombat, "Auto Bounty (bay tới người chơi + đánh)", "AutoBounty")

-- hiển thị tab đầu tiên
tabs["Farm"].BackgroundColor3 = Color3.fromRGB(70, 60, 20)
pages["Farm"].Visible = true

-- phím tắt bật/tắt GUI
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        if main.Visible then
            closeMenu()
        else
            openMenu()
        end
    end
end)

----------------------------------------------------------------------
-- FEATURE LOOPS
----------------------------------------------------------------------

-- Auto Farm
task.spawn(function()
    while true do
        task.wait(math.max(0.05, tonumber(Config.FarmDelay) or 0.25))
        if (Config.AutoFarm or Config.RaceAuto) and isAlive() then
            local enemy = findNearestEnemy(Config.FarmFilter)
            if enemy then
                local eRoot = enemy:FindFirstChild("HumanoidRootPart")
                local root = getRoot()
                if eRoot and root then
                    root.CFrame = eRoot.CFrame * CFrame.new(0, 0, 3.5)
                    attack()
                end
            end
        end
    end
end)

-- Fast Attack
task.spawn(function()
    while true do
        task.wait(0.1)
        if Config.FastAttack and isAlive() then
            attack()
        end
    end
end)

-- Auto Chest
task.spawn(function()
    while true do
        task.wait(0.5)
        if Config.AutoChest and isAlive() then
            local c = findNearestChest()
            if c then
                local p = getPosOf(c)
                if p then
                    tpTo(p + Vector3.new(0, 3, 0))
                    task.wait(0.15)
                    if c:IsA("BasePart") then
                        fireTouch(c)
                    else
                        for _, d in ipairs(c:GetDescendants()) do
                            if d:IsA("BasePart") then fireTouch(d) end
                        end
                    end
                end
            end
        end
    end
end)

-- Fruit Sniper
task.spawn(function()
    while true do
        task.wait(0.5)
        if Config.FruitSniper and isAlive() then
            local f = findNearestFruit()
            if f then
                local p = getPosOf(f)
                if p then
                    tpTo(p + Vector3.new(0, 3, 0))
                    task.wait(0.15)
                    if f:IsA("BasePart") then
                        fireTouch(f)
                    else
                        for _, d in ipairs(f:GetDescendants()) do
                            if d:IsA("BasePart") then fireTouch(d) end
                        end
                    end
                end
            end
        end
    end
end)

-- Auto Quest
task.spawn(function()
    while true do
        task.wait(1.5)
        if Config.AutoQuest and isAlive() then
            pcall(function()
                local q = invoke("GetCurrentQuest")
                if q == nil or q == "" then
                    invoke("StartQuest", Config.QuestName, Config.QuestLevel)
                else
                    invoke("CompleteQuest")
                end
            end)
        end
    end
end)

-- Anti AFK
task.spawn(function()
    while true do
        task.wait(50)
        if Config.AntiAFK then
            sendKey("W")
            task.wait(0.05)
            sendKey("S")
        end
    end
end)

-- WalkSpeed / JumpPower
task.spawn(function()
    while true do
        task.wait(0.3)
        if isAlive() then
            local h = getHum()
            if h then
                if Config.WalkSpeedEnabled then
                    h.WalkSpeed = tonumber(Config.WalkSpeed) or 32
                else
                    h.WalkSpeed = 16
                end
                if Config.JumpEnabled then
                    h.UseJumpPower = true
                    h.JumpPower = tonumber(Config.JumpPower) or 120
                end
            end
        end
    end
end)

-- ESP (quái / trái / người chơi / đảo) kèm khoảng cách
local espObjects = {}

local function espRootOf(inst)
    if inst:IsA("BasePart") then
        return inst
    end
    return inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChild("Handle") or inst:FindFirstChildWhichIsA("BasePart")
end

local function espCreate(inst, color, baseText)
    local hl = Instance.new("Highlight")
    hl.Name = "KhacPhuESP"
    hl.FillColor = color
    hl.OutlineColor = color
    hl.FillTransparency = 0.75
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = inst
    hl.Parent = gui

    local bill, lbl = nil, nil
    local part = espRootOf(inst)
    if part then
        bill = Instance.new("BillboardGui")
        bill.Name = "KhacPhuESPTag"
        bill.Size = UDim2.new(0, 160, 0, 26)
        bill.StudsOffset = Vector3.new(0, 3, 0)
        bill.AlwaysOnTop = true
        bill.MaxDistance = 1000000
        bill.Parent = part
        lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.TextColor3 = color
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 13
        lbl.TextStrokeTransparency = 0.4
        lbl.Text = baseText
        lbl.Parent = bill
    end

    espObjects[inst] = { hl = hl, bill = bill, lbl = lbl, base = baseText }
end

local islandCache, islandCacheTime = {}, 0
task.spawn(function()
    while true do
        task.wait(0.4)
        if Config.ESPEnemy or Config.ESPFruit or Config.ESPPlayer or Config.ESPIsland then
            local targets = {}
            if Config.ESPEnemy then
                for _, e in ipairs(getEnemyList()) do
                    targets[e] = { c = Color3.fromRGB(255, 60, 60), b = e.Name }
                end
            end
            if Config.ESPFruit then
                for _, f in ipairs(getFruitList()) do
                    targets[f] = { c = Color3.fromRGB(80, 255, 120), b = f.Name }
                end
            end
            if Config.ESPPlayer then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= plr and p.Character then
                        targets[p.Character] = { c = Color3.fromRGB(90, 170, 255), b = p.Name }
                    end
                end
            end
            if Config.ESPIsland then
                if os.clock() - islandCacheTime > 2 then
                    islandCacheTime = os.clock()
                    islandCache = {}
                    local kw = string.lower(Config.IslandKeyword or "")
                    if kw ~= "" then
                        for _, v in ipairs(Workspace:GetDescendants()) do
                            if v:IsA("Model") and string.find(string.lower(v.Name), kw, 1, true) then
                                table.insert(islandCache, v)
                            end
                        end
                    end
                end
                for _, v in ipairs(islandCache) do
                    if v.Parent ~= nil then
                        targets[v] = { c = Color3.fromRGB(255, 210, 80), b = v.Name }
                    end
                end
            end

            for inst, t in pairs(targets) do
                local d = espObjects[inst]
                if not d or d.hl == nil or d.hl.Parent == nil then
                    espCreate(inst, t.c, t.b)
                else
                    d.hl.FillColor = t.c
                    d.hl.OutlineColor = t.c
                    if d.lbl then d.lbl.TextColor3 = t.c end
                end
            end
            for inst, d in pairs(espObjects) do
                if not targets[inst] then
                    if d.hl then d.hl:Destroy() end
                    if d.bill then d.bill:Destroy() end
                    espObjects[inst] = nil
                end
            end

            local root = getRoot()
            if root then
                for inst, d in pairs(espObjects) do
                    if d.lbl then
                        local part = espRootOf(inst)
                        if part then
                            local dist = (part.Position - root.Position).Magnitude
                            d.lbl.Text = string.format("%s [%dm]", d.base, math.floor(dist + 0.5))
                        else
                            d.lbl.Text = d.base
                        end
                    end
                end
            end
        else
            for inst, d in pairs(espObjects) do
                if d.hl then d.hl:Destroy() end
                if d.bill then d.bill:Destroy() end
            end
            espObjects = {}
        end
    end
end)

-- Farm LV: tự bật AutoFarm + AutoQuest, tự tắt khi đạt cấp tối đa (max 3000)
local farmLvSaved = nil
task.spawn(function()
    while true do
        task.wait(1)
        if Config.FarmLevel then
            if not farmLvSaved then
                farmLvSaved = { AutoFarm = Config.AutoFarm, AutoQuest = Config.AutoQuest }
                if not Config.AutoFarm then setToggle("AutoFarm", true) end
                if not Config.AutoQuest then setToggle("AutoQuest", true) end
            end
            local lv = getLevel()
            local maxLv = math.min(3000, tonumber(Config.MaxLevel) or 3000)
            if lv and lv >= maxLv then
                setToggle("FarmLevel", false)
                warn("[KhacPhu Hub] Đã đạt cấp " .. tostring(lv) .. " (max " .. tostring(maxLv) .. ") — tự tắt Farm LV.")
            end
        elseif farmLvSaved then
            if not farmLvSaved.AutoFarm then setToggle("AutoFarm", false) end
            if not farmLvSaved.AutoQuest then setToggle("AutoQuest", false) end
            farmLvSaved = nil
        end
    end
end)

-- Auto Raid
local lastRaidSelect = 0
task.spawn(function()
    while true do
        task.wait(1)
        if Config.AutoRaid and isAlive() then
            pcall(function()
                invoke("RaidsNpc", "Check")
                if os.clock() - lastRaidSelect > 6 then
                    lastRaidSelect = os.clock()
                    invoke("RaidsNpc", "Select", Config.RaidIsland)
                end
            end)
            local enemy = findNearestEnemy(Config.FarmFilter)
            if enemy then
                local eRoot = enemy:FindFirstChild("HumanoidRootPart")
                local root = getRoot()
                if eRoot and root then
                    root.CFrame = eRoot.CFrame * CFrame.new(0, 0, 3.5)
                    attack()
                end
            end
        end
    end
end)

-- Aimbot: khóa camera vào mục tiêu gần nhất (melee / trái / kiếm / súng đều bắn theo camera)
RunService.RenderStepped:Connect(function()
    if not Config.Aimbot then return end
    local cam = workspace.CurrentCamera
    local root = getRoot()
    if not cam or not root then return end
    local range = tonumber(Config.AimbotRange) or 400
    local targetPos = nil

    if Config.AimbotPlayers then
        local best, bestD = nil, range
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= plr and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local d = (hrp.Position - root.Position).Magnitude
                    if d < bestD then best, bestD = hrp, d end
                end
            end
        end
        if best then targetPos = best.Position end
    end

    if not targetPos and Config.AimbotEnemies then
        local e, d = findNearestEnemy(Config.FarmFilter)
        if e and d and d <= range then
            local hrp = e:FindFirstChild("HumanoidRootPart")
            if hrp then targetPos = hrp.Position end
        end
    end

    if targetPos then
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, targetPos)
    end
end)

-- Auto bấm chiêu
task.spawn(function()
    while true do
        task.wait(math.max(0.05, tonumber(Config.SkillDelay) or 0.35))
        if Config.AutoSkill and isAlive() then
            attack()
        end
    end
end)

-- Auto Bounty: bay tới người chơi gần nhất rồi đánh
task.spawn(function()
    while true do
        task.wait(0.35)
        if Config.AutoBounty and isAlive() then
            local root = getRoot()
            if root then
                local best, bestD = nil, math.huge
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= plr and p.Character then
                        local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                        local hum = p.Character:FindFirstChildOfClass("Humanoid")
                        if hrp and hum and hum.Health > 0 then
                            local d = (hrp.Position - root.Position).Magnitude
                            if d < bestD then best, bestD = hrp, d end
                        end
                    end
                end
                if best then
                    root.CFrame = best.CFrame * CFrame.new(0, 0, 3.5)
                    attack()
                end
            end
        end
    end
end)

-- Auto random trái ác quỷ (Blox Fruit Dealer)
task.spawn(function()
    while true do
        task.wait(math.max(0.5, tonumber(Config.RandomDelay) or 1.5))
        if Config.AutoRandomFruit and isAlive() then
            pcall(function()
                invoke("GetFruit")
            end)
        end
    end
end)

-- Auto cộng chỉ số (AddPoint)
task.spawn(function()
    while true do
        task.wait(1)
        if Config.StatAuto and isAlive() then
            pcall(function()
                invoke("AddPoint", Config.StatName, math.max(1, tonumber(Config.StatAmount) or 1))
            end)
        end
    end
end)

print("[KhacPhu Hub] Đã load xong. RightShift hoặc bấm icon nhỏ để bật/tắt menu.")
