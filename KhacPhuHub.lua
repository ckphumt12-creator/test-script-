--[[
    KhacPhu Hub v2 — bản tự viết (không cần key, không nhập key)
    Cách dùng: đưa file này lên GitHub (raw), rồi chạy:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/KhacPhuHub.lua"))()
    Bật/tắt menu: RightShift hoặc nút X (thu lại thành icon nhỏ, bấm để mở lại)

    v2 thêm: bộ ESP đầy đủ (quái / người chơi / trái / berry / rương / hoa / gear / event / đảo)
             + khoảng cách theo mét, Auto Berry, Noclip, Low CPU, tốc độ thuyền,
             thanh thông tin Lv / Beli / Fragment, teleport theo từ khoá, Server Hop.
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
local HttpService = game:GetService("HttpService")
local PlayerGui = plr:WaitForChild("PlayerGui")

----------------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------------
local Config = {
    -- Farm
    AutoFarm = false,
    FarmFilter = "",
    FarmDelay = 0.25,
    AutoQuest = false,
    QuestName = "BanditQuest1",
    QuestLevel = 1,
    AutoChest = false,
    ChestRadius = 500,
    AutoBerry = false,
    BerryRadius = 500,
    FruitSniper = false,
    FruitRadius = 500,
    -- ESP
    ESPEnemy = false,
    ESPPlayer = false,
    ESPFruit = false,
    ESPBerry = false,
    ESPChest = false,
    ESPFlower = false,
    ESPGear = false,
    ESPEvent = false,
    ESPIsland = false,
    IslandKeyword = "island",
    -- Misc
    AntiAFK = true,
    FastAttack = false,
    WalkSpeedEnabled = false,
    WalkSpeed = 32,
    JumpEnabled = false,
    JumpPower = 120,
    FarmLevel = false,
    MaxLevel = 3000,
    Noclip = false,
    LowCPU = false,
    BoatOn = false,
    BoatSpeed = 150,
    -- Raid / Race
    RaidIsland = "Flame",
    AutoRaid = false,
    RaceKeyword = "Trial",
    RaceAuto = false,
    -- Combat
    Aimbot = false,
    AimbotPlayers = true,
    AimbotEnemies = true,
    AimbotRange = 400,
    AutoSkill = false,
    SkillDelay = 0.35,
    AutoBounty = false,
    -- Fruit / stat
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

-- Đọc chỉ số từ leaderstats / attribute (không gọi remote)
local function readStat(name)
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        local v = ls:FindFirstChild(name)
        if v and v:IsA("ValueBase") then return v.Value end
    end
    local ok, a = pcall(function() return plr:GetAttribute(name) end)
    if ok and a ~= nil then return a end
    local data = plr:FindFirstChild("Data")
    if data then
        local d = data:FindFirstChild(name)
        if d and d:IsA("ValueBase") then return d.Value end
    end
    return nil
end

-- Lấy cấp độ người chơi (thử nhiều nguồn cho chắc, có cache cho remote)
local levelCache, levelCacheTime = nil, 0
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
    if os.clock() - levelCacheTime > 5 then
        levelCacheTime = os.clock()
        local res = invoke("GetPlayerLevel")
        if type(res) == "number" then levelCache = res end
    end
    return levelCache
end

local function fmtNum(n)
    if type(n) ~= "number" then return "?" end
    local s = tostring(math.floor(n))
    local out = {}
    local len = #s
    for i = 1, len do
        out[#out + 1] = s:sub(i, i)
        local rem = len - i
        if rem > 0 and rem % 3 == 0 then
            out[#out + 1] = ","
        end
    end
    return table.concat(out)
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
local ATTACK_KEYS = { "Z", "X", "C", "V" }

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

local function getPosOf(v)
    if v == nil then return nil end
    if v:IsA("BasePart") then
        return v.Position
    end
    local part = v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("Handle") or v:FindFirstChildWhichIsA("BasePart", true)
    if part then
        return part.Position
    end
    return nil
end

local function nearestInList(list, radius)
    local root = getRoot()
    if not root then return nil end
    local best, bestDist = nil, radius or math.huge
    for _, v in ipairs(list) do
        if v and v.Parent then
            local p = getPosOf(v)
            if p then
                local d = (p - root.Position).Magnitude
                if d < bestDist then
                    best, bestDist = v, d
                end
            end
        end
    end
    return best, bestDist
end

-- Tìm đối tượng gần nhất theo từ khoá trong tên (NPC / đảo / vật)
local function findClosestByKeyword(keyword)
    local root = getRoot()
    if not root then return nil end
    keyword = string.lower(keyword or "")
    if keyword == "" then return nil end
    local best, bestDist = nil, math.huge
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Model") or v:IsA("BasePart") then
            if string.find(string.lower(v.Name), keyword, 1, true) then
                local p = getPosOf(v)
                if p then
                    local d = (p - root.Position).Magnitude
                    if d < bestDist then
                        best, bestDist = v, d
                    end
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

local function touchAllOf(obj)
    if obj == nil then return end
    if obj:IsA("BasePart") then
        fireTouch(obj)
    else
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then
                fireTouch(d)
            end
        end
    end
end

----------------------------------------------------------------------
-- WORLD SCAN (một lần quét dùng cho ESP + farm cho nhẹ)
----------------------------------------------------------------------
local World = {
    berries = {},
    chests = {},
    flowers = {},
    gears = {},
    events = {},
    fruits = {},
    islands = {},
    time = 0,
}

local function scanWorld()
    local w = {
        berries = {},
        chests = {},
        flowers = {},
        gears = {},
        events = {},
        fruits = {},
        islands = {},
    }
    local seen = {}
    local kwIsland = string.lower(Config.IslandKeyword or "island")

    local function push(list, v)
        if not seen[v] then
            seen[v] = true
            list[#list + 1] = v
        end
    end

    pcall(function()
        for _, v in ipairs(Workspace:GetDescendants()) do
            local cls = v.ClassName
            if cls == "Model" or cls == "Part" or cls == "MeshPart" or cls == "Tool" or cls == "UnionOperation" or cls == "WedgePart" then
                local nm = string.lower(v.Name)
                if nm ~= "" then
                    if string.find(nm, "fruit", 1, true)
                        and not string.find(nm, "dealer", 1, true)
                        and not string.find(nm, "shop", 1, true)
                        and not string.find(nm, "gacha", 1, true)
                        and not string.find(nm, "store", 1, true)
                        and not string.find(nm, "island", 1, true)
                        and not string.find(nm, "title", 1, true) then
                        push(w.fruits, v)
                    end
                    if string.find(nm, "berry", 1, true) then
                        push(w.berries, v)
                    end
                    if string.find(nm, "chest", 1, true) then
                        push(w.chests, v)
                    end
                    if string.find(nm, "flower", 1, true) then
                        push(w.flowers, v)
                    end
                    if string.find(nm, "gear", 1, true) then
                        push(w.gears, v)
                    end
                    if string.find(nm, "event", 1, true) then
                        push(w.events, v)
                    end
                    if kwIsland ~= "" and string.find(nm, kwIsland, 1, true) then
                        push(w.islands, v)
                    end
                end
            end
        end
    end)

    World.berries = w.berries
    World.chests = w.chests
    World.flowers = w.flowers
    World.gears = w.gears
    World.events = w.events
    World.fruits = w.fruits
    World.islands = w.islands
    World.time = os.clock()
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
    Size = UDim2.new(0, 110, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "KhacPhu Hub",
    TextColor3 = Color3.fromRGB(255, 220, 100),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = header,
})

local infoLabel = new("TextLabel", {
    Name = "Info",
    Size = UDim2.new(1, -196, 1, 0),
    Position = UDim2.new(0, 122, 0, 0),
    BackgroundTransparency = 1,
    Text = "Lv ? | Beli ? | Frag ?",
    TextColor3 = Color3.fromRGB(170, 180, 200),
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Right,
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
        Size = UDim2.new(1, -12, 0, 26),
        Position = UDim2.new(0, 6, 0, 6 + (order - 1) * 29),
        BackgroundColor3 = Color3.fromRGB(34, 34, 44),
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = Color3.fromRGB(235, 235, 235),
        Font = Enum.Font.GothamSemibold,
        TextSize = 12,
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

-- Toggle row
local toggleButtons = {}
local onToggle = {}

local function setToggle(key, value)
    Config[key] = value
    local b = toggleButtons[key]
    if b then
        b.Text = value and "ON" or "OFF"
        b.BackgroundColor3 = value and Color3.fromRGB(70, 140, 70) or Color3.fromRGB(60, 60, 70)
    end
    if onToggle[key] then
        pcall(onToggle[key], value)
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
addToggle(pageFarm, "Auto Berry (tự đi hốt berry)", "AutoBerry")
addTextBox(pageFarm, "Bán kính berry", Config.BerryRadius, function(t) Config.BerryRadius = tonumber(t) or 500 end)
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
    local f = nearestInList(World.fruits, Config.FruitRadius or 500)
    if f then
        local p = getPosOf(f)
        if p then
            tpTo(p + Vector3.new(0, 3, 0))
            task.wait(0.2)
            touchAllOf(f)
        end
    end
end)
addButton(pageFruit, "Đếm số trái đang có trên map", function()
    warn("[KhacPhu Hub] Số trái tìm thấy: " .. tostring(#World.fruits))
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
addToggle(pageESP, "ESP Quái", "ESPEnemy")
addToggle(pageESP, "ESP Người chơi", "ESPPlayer")
addToggle(pageESP, "ESP Trái ác quỷ", "ESPFruit")
addToggle(pageESP, "ESP Berry", "ESPBerry")
addToggle(pageESP, "ESP Rương", "ESPChest")
addToggle(pageESP, "ESP Hoa (Flower)", "ESPFlower")
addToggle(pageESP, "ESP Gear", "ESPGear")
addToggle(pageESP, "ESP Event Island", "ESPEvent")
addToggle(pageESP, "ESP Đảo", "ESPIsland")
addTextBox(pageESP, "Từ khoá ESP đảo (mặc định: island)", Config.IslandKeyword, function(t)
    Config.IslandKeyword = t
    World.time = 0
end)

-- Teleport
addButton(pageTele, "Đến quái gần nhất", function()
    local e = findNearestEnemy(Config.FarmFilter)
    if e then
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then tpTo(r.Position + Vector3.new(0, 3, 2)) end
    end
end)
addButton(pageTele, "Đến rương gần nhất", function()
    local c = nearestInList(World.chests, math.huge)
    if c then
        local p = getPosOf(c)
        if p then tpTo(p + Vector3.new(0, 3, 0)) end
    end
end)
addButton(pageTele, "Đến trái gần nhất", function()
    local f = nearestInList(World.fruits, math.huge)
    if f then
        local p = getPosOf(f)
        if p then tpTo(p + Vector3.new(0, 3, 0)) end
    end
end)
addButton(pageTele, "Đến berry gần nhất", function()
    local b = nearestInList(World.berries, math.huge)
    if b then
        local p = getPosOf(b)
        if p then tpTo(p + Vector3.new(0, 3, 0)) end
    end
end)

local teleKeyword = addTextBox(pageTele, "Tên đối tượng / NPC / đảo", "island", function() end)
addButton(pageTele, "Đi tới theo từ khoá", function()
    tpByKeyword(teleKeyword.Text)
end)

local islandIndex = 0
addButton(pageTele, "Đảo kế tiếp (xoay vòng)", function()
    if #World.islands == 0 then scanWorld() end
    if #World.islands == 0 then
        warn("[KhacPhu Hub] Không tìm thấy đảo nào.")
        return
    end
    islandIndex = islandIndex % #World.islands + 1
    local isl = World.islands[islandIndex]
    local p = getPosOf(isl)
    if p then
        tpTo(p + Vector3.new(0, 8, 0))
        warn("[KhacPhu Hub] Đã tới: " .. tostring(isl.Name))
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
addToggle(pageMisc, "Noclip (xuyên vật)", "Noclip")
addToggle(pageMisc, "Low CPU (tắt hiệu ứng, giảm lag)", "LowCPU")
addToggle(pageMisc, "Tăng tốc thuyền", "BoatOn")
addTextBox(pageMisc, "Tốc độ thuyền", Config.BoatSpeed, function(t) Config.BoatSpeed = tonumber(t) or 150 end)
addButton(pageMisc, "Hồi sinh nhân vật (Reset)", function()
    local h = getHum()
    if h then h.Health = 0 end
end)
addButton(pageMisc, "Vào lại server (Rejoin)", function()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, plr)
end)
addButton(pageMisc, "Server Hop (sang server khác)", function()
    local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" then
        warn("[KhacPhu Hub] Không lấy được danh sách server.")
        return
    end
    local ok2, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then
        warn("[KhacPhu Hub] Dữ liệu server không hợp lệ.")
        return
    end
    for _, s in ipairs(data.data) do
        if s.id and s.id ~= game.JobId and (tonumber(s.playing) or 0) < (tonumber(s.maxPlayers) or 0) then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, plr)
            return
        end
    end
    warn("[KhacPhu Hub] Không tìm thấy server còn chỗ.")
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
addToggle(pageCombat, "Auto bấm chiêu (Z X C V)", "AutoSkill")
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
-- SIDE EFFECTS (Low CPU / Noclip / thuyền)
----------------------------------------------------------------------
local lowCpuConn = nil
local function applyLowCpu(on)
    local function killFx(inst)
        if inst:IsA("ParticleEmitter") or inst:IsA("Smoke") or inst:IsA("Sparkles") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("PostEffect") then
            inst.Enabled = false
        end
    end
    if on then
        pcall(function()
            for _, inst in ipairs(game:GetDescendants()) do
                pcall(killFx, inst)
            end
        end)
        if lowCpuConn then
            lowCpuConn:Disconnect()
            lowCpuConn = nil
        end
        local conn
        conn = game.DescendantAdded:Connect(function(inst)
            task.defer(function()
                pcall(killFx, inst)
            end)
        end)
        lowCpuConn = conn
        pcall(function() getgenv().KhacPhuLowCpu = conn end)
    else
        if lowCpuConn then
            pcall(function() lowCpuConn:Disconnect() end)
            lowCpuConn = nil
        end
        pcall(function() getgenv().KhacPhuLowCpu = nil end)
    end
end
onToggle["LowCPU"] = applyLowCpu

local NOCLIP_PARTS = {
    Head = true,
    Torso = true,
    UpperTorso = true,
    LowerTorso = true,
    LeftArm = true,
    RightArm = true,
    LeftLeg = true,
    RightLeg = true,
    LeftUpperArm = true,
    RightUpperArm = true,
    LeftLowerArm = true,
    RightLowerArm = true,
    LeftUpperLeg = true,
    RightUpperLeg = true,
    LeftLowerLeg = true,
    RightLowerLeg = true,
    LeftFoot = true,
    RightFoot = true,
}

local noclipWasOn = false
local boatVel = nil

task.spawn(function()
    while true do
        task.wait(0.15)
        -- Noclip
        if Config.Noclip and isAlive() then
            local c = getChar()
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") and p.CanCollide then
                        p.CanCollide = false
                    end
                end
            end
            noclipWasOn = true
        elseif noclipWasOn then
            local c = getChar()
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") and NOCLIP_PARTS[p.Name] then
                        p.CanCollide = true
                    end
                end
            end
            noclipWasOn = false
        end

        -- Tăng tốc thuyền
        if Config.BoatOn then
            pcall(function()
                local hum = getHum()
                local seat = hum and hum.SeatPart
                if seat and seat:IsA("VehicleSeat") then
                    local model = seat:FindFirstAncestorOfClass("Model")
                    local bv = model and model:FindFirstChildWhichIsA("BodyVelocity", true)
                    if not bv then
                        bv = Instance.new("BodyVelocity")
                        bv.Name = "KhacPhuBoatVel"
                        bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
                        bv.Velocity = Vector3.new(0, 0, 0)
                        bv.Parent = seat
                        boatVel = bv
                    end
                    local speed = tonumber(Config.BoatSpeed) or 150
                    bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
                    local v = bv.Velocity
                    if v.Magnitude > 0.5 then
                        bv.Velocity = v.Unit * speed
                    else
                        bv.Velocity = seat.CFrame.LookVector * speed
                    end
                    pcall(function() getgenv().BoatSpeed = speed end)
                elseif boatVel then
                    pcall(function() boatVel:Destroy() end)
                    boatVel = nil
                end
            end)
        elseif boatVel then
            pcall(function() boatVel:Destroy() end)
            boatVel = nil
        end
    end
end)

----------------------------------------------------------------------
-- FEATURE LOOPS
----------------------------------------------------------------------

-- Quét map định kỳ (dùng chung cho ESP + farm)
scanWorld()
task.spawn(function()
    while true do
        task.wait(1.5)
        scanWorld()
    end
end)

-- Thanh thông tin trên header
task.spawn(function()
    while true do
        task.wait(1)
        pcall(function()
            local lv = getLevel()
            local beli = readStat("Beli") or readStat("Money")
            local frag = readStat("Fragments") or readStat("Fragment")
            infoLabel.Text = string.format(
                "Lv %s | Beli %s | Frag %s",
                lv and tostring(math.floor(lv)) or "?",
                fmtNum(beli),
                fmtNum(frag)
            )
        end)
    end
end)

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
            local c = nearestInList(World.chests, Config.ChestRadius or 500)
            if c then
                local p = getPosOf(c)
                if p then
                    tpTo(p + Vector3.new(0, 3, 0))
                    task.wait(0.15)
                    touchAllOf(c)
                end
            end
        end
    end
end)

-- Auto Berry
task.spawn(function()
    while true do
        task.wait(0.5)
        if Config.AutoBerry and isAlive() then
            local b = nearestInList(World.berries, Config.BerryRadius or 500)
            if b then
                local p = getPosOf(b)
                if p then
                    tpTo(p + Vector3.new(0, 3, 0))
                    task.wait(0.15)
                    touchAllOf(b)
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
            local f = nearestInList(World.fruits, Config.FruitRadius or 500)
            if f then
                local p = getPosOf(f)
                if p then
                    tpTo(p + Vector3.new(0, 3, 0))
                    task.wait(0.15)
                    touchAllOf(f)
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
local walkTouched = false
task.spawn(function()
    while true do
        task.wait(0.3)
        if isAlive() then
            local h = getHum()
            if h then
                if Config.WalkSpeedEnabled then
                    h.WalkSpeed = tonumber(Config.WalkSpeed) or 32
                    walkTouched = true
                elseif walkTouched then
                    h.WalkSpeed = 16
                    walkTouched = false
                end
                if Config.JumpEnabled then
                    h.UseJumpPower = true
                    h.JumpPower = tonumber(Config.JumpPower) or 120
                end
            end
        end
    end
end)

-- ESP đầy đủ (quái / người chơi / trái / berry / rương / hoa / gear / event / đảo) kèm khoảng cách
local espObjects = {}

local function espRootOf(inst)
    if inst:IsA("BasePart") then
        return inst
    end
    return inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChild("Handle") or inst:FindFirstChildWhichIsA("BasePart", true)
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
        bill.Size = UDim2.new(0, 180, 0, 28)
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

local ESP_COLORS = {
    enemy = Color3.fromRGB(255, 60, 60),
    player = Color3.fromRGB(90, 170, 255),
    fruit = Color3.fromRGB(80, 255, 120),
    berry = Color3.fromRGB(255, 120, 220),
    chest = Color3.fromRGB(255, 200, 90),
    flower = Color3.fromRGB(180, 255, 120),
    gear = Color3.fromRGB(150, 200, 255),
    event = Color3.fromRGB(255, 100, 60),
    island = Color3.fromRGB(255, 220, 80),
}

task.spawn(function()
    while true do
        task.wait(0.4)
        local anyOn = Config.ESPEnemy or Config.ESPPlayer or Config.ESPFruit or Config.ESPBerry
            or Config.ESPChest or Config.ESPFlower or Config.ESPGear or Config.ESPEvent or Config.ESPIsland

        if anyOn then
            local targets = {}

            if Config.ESPEnemy then
                for _, e in ipairs(getEnemyList()) do
                    targets[e] = { c = ESP_COLORS.enemy, b = e.Name }
                end
            end
            if Config.ESPPlayer then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= plr and p.Character then
                        targets[p.Character] = { c = ESP_COLORS.player, b = p.Name }
                    end
                end
            end
            if Config.ESPFruit then
                for _, f in ipairs(World.fruits) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.fruit, b = f.Name }
                    end
                end
            end
            if Config.ESPBerry then
                for _, f in ipairs(World.berries) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.berry, b = f.Name }
                    end
                end
            end
            if Config.ESPChest then
                for _, f in ipairs(World.chests) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.chest, b = f.Name }
                    end
                end
            end
            if Config.ESPFlower then
                for _, f in ipairs(World.flowers) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.flower, b = f.Name }
                    end
                end
            end
            if Config.ESPGear then
                for _, f in ipairs(World.gears) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.gear, b = f.Name }
                    end
                end
            end
            if Config.ESPEvent then
                for _, f in ipairs(World.events) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.event, b = f.Name }
                    end
                end
            end
            if Config.ESPIsland then
                for _, f in ipairs(World.islands) do
                    if f and f.Parent then
                        targets[f] = { c = ESP_COLORS.island, b = f.Name }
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
                    d.base = t.b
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
                            d.lbl.Text = string.format("%s [%dm]", d.base, math.floor(dist * 0.28 + 0.5))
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
