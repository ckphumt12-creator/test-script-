--[[
    KhacPhu Hub v3 — bản tự viết (không cần key, không nhập key)
    Cách dùng: đưa file này lên GitHub (raw), rồi chạy:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/KhacPhuHub.lua"))()
    Bật/tắt menu: RightShift hoặc nút X (thu lại thành icon nhỏ, bấm để mở lại)

    v2 thêm: bộ ESP đầy đủ (quái / người chơi / trái / berry / rương / hoa / gear / event / đảo)
             + khoảng cách theo mét, Auto Berry, Noclip, Low CPU, tốc độ thuyền,
             thanh thông tin Lv / Beli / Fragment, teleport theo từ khoá, Server Hop.
    v3 thêm: Farm LV tới 2800 + tự nhận nhiệm vụ theo mốc cấp đang đứng,
             farm bay lơ lửng 4-5 studs (không dịch chuyển tức thời),
             Auto Chest bay khắp server nhặt Beli liên tục,
             tab Code có sẵn danh sách code Blox Fruits để nhận + ô dán code bất kỳ để chạy, menu có animation.
    v3.1 thêm: giao diện mới (header có logo KhacPhu, tab capsule ngang, tiêu đề lớn + ô tìm kiếm,
             animation khi bấm tab/toggle/nút), chế độ "Gom quái đứng trên cao" (treo trên khu quái,
             quái bu lại quanh chân rồi chém hitbox lớn).
    v3.2 sửa: engine bay ghim CFrame mỗi frame (bản cũ set vận tốc bị Humanoid ghi đè nên không bay),
             thêm "Bay xuyên vật cản" (noclip khi đang bay),
             nhận nhiệm vụ: dịch chuyển thẳng tới NPC nhận nhiệm vụ rồi mới gọi StartQuest,
             dòng trạng thái Quest hiện luôn phản hồi của server + tên NPC đã tới.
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
local TweenService = game:GetService("TweenService")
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
    MaxLevel = 2800,
    FarmHover = true,
    FlyHeight = 5,
    FlySpeed = 70,
    FlyNoclip = true,
    QuestRetakeDelay = 20,
    -- Gom quái kiểu đứng trên cao (như video)
    FarmGather = false,
    GatherRadius = 120,
    GatherHeight = 26,
    BigHitbox = 70,
    ChestFlySpeed = 95,
    QuestAutoStage = false,
    QuestNameOverride = "",
    QuestPollDelay = 4,
    ChestDelay = 0.1,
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

-- Gom quái: lấy tâm của tất cả quái trong bán kính rồi treo lên trên tâm đó
local function gatherPoint(filterText, radius, height)
    local root = getRoot()
    if not root then return nil, 0 end
    filterText = string.lower(filterText or "")
    local rad = math.max(20, tonumber(radius) or 120)
    local sum, n = Vector3.new(0, 0, 0), 0
    for _, e in ipairs(getEnemyList()) do
        local eRoot = e:FindFirstChild("HumanoidRootPart")
        if eRoot then
            local nm = string.lower(e.Name)
            if filterText == "" or string.find(nm, filterText, 1, true) then
                if (eRoot.Position - root.Position).Magnitude <= rad then
                    sum += eRoot.Position
                    n += 1
                end
            end
        end
    end
    if n == 0 then return nil, 0 end
    local center = sum / n
    return center + Vector3.new(0, tonumber(height) or 26, 0), n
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

-- Phóng to hitbox + bỏ cooldown đánh (nếu máy có CombatFramework)
local CombatFramework = nil
pcall(function()
    CombatFramework = require(plr:WaitForChild("PlayerScripts", 10):WaitForChild("CombatFramework", 10))
end)

local function bigHitbox()
    if not CombatFramework then return end
    local ac = CombatFramework.activeController
    if not ac then return end
    local size = math.max(10, tonumber(Config.BigHitbox) or 70)
    pcall(function() ac.timeToNextAttack = 0 end)
    pcall(function() ac.hitboxMagnitude = size end)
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

-- Bỏ qua part nằm trong model có Humanoid (tránh nhặt trúng bộ phận nhân vật)
local function isPickup(v)
    local p = v.Parent
    local guard = 0
    while p and guard < 4 do
        if p:FindFirstChildOfClass("Humanoid") then return false end
        p = p.Parent
        guard = guard + 1
    end
    return true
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
----------------------------------------------------------------------
-- BAY (fly) — di chuyển bằng bay, KHÔNG dịch chuyển tức thời
----------------------------------------------------------------------
local Fly = {
    target = nil,
    owner = nil,
    speed = 70,
    active = false,
    paused = false,
}

local function flySet(owner, pos, speed)
    Fly.target = pos
    Fly.owner = owner
    Fly.speed = tonumber(speed) or tonumber(Config.FlySpeed) or 70
end

local function flyClear(owner)
    if owner == nil or Fly.owner == owner then
        Fly.target = nil
        Fly.owner = nil
    end
end

local function flyOwnerIs(owner)
    return Fly.target ~= nil and Fly.owner == owner
end

plr.CharacterAdded:Connect(function()
    Fly.target = nil
    Fly.owner = nil
end)

-- Engine bay: ghim thẳng CFrame mỗi frame (không dùng vận tốc vì Humanoid sẽ ghi đè
-- vận tốc riêng mỗi bước vật lý -> trước đây bay không nhúc nhích).
-- Không bật PlatformStand để nhân vật vẫn đánh / dùng kỹ năng bình thường khi treo trên không.
RunService.RenderStepped:Connect(function(dt)
    local root = getRoot()
    local hum = getHum()
    if not (root and hum and hum.Health > 0) then
        if Fly.active then
            Fly.active = false
        end
        return
    end
    if Fly.paused then
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end)
        return
    end
    local target = Fly.target
    if target == nil then
        if Fly.active then
            Fly.active = false
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            end)
        end
        return
    end
    Fly.active = true
    local pos = root.Position
    local delta = target - pos
    local dist = delta.Magnitude
    if dist > 0.05 then
        local speed = math.max(10, tonumber(Fly.speed) or 70)
        local step = math.min(speed * math.max(dt, 1 / 240), dist)
        local newPos = pos + delta.Unit * step
        local flat = Vector3.new(delta.X, 0, delta.Z)
        pcall(function()
            if flat.Magnitude > 0.2 then
                root.CFrame = CFrame.lookAt(newPos, newPos + flat.Unit)
            else
                local rot = root.CFrame - root.CFrame.Position
                root.CFrame = CFrame.new(newPos) * rot
            end
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end)
    else
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end)
    end
end)

----------------------------------------------------------------------
-- NHIỆM VỤ THEO GIAI ĐOẠN CẤP
-- (tự nhận đúng nhiệm vụ của mốc cấp đang đứng, không phải 1 nhiệm vụ cố định)
----------------------------------------------------------------------
-- cands: tên nhiệm vụ (thử lần lượt, cái nào đúng thì giữ)
local QuestStages = {
    { lv = 0,    cands = { "BanditQuest1" },                              note = "Bandit" },
    { lv = 10,   cands = { "MonkeyQuest1" },                              note = "Monkey" },
    { lv = 15,   cands = { "MonkeyQuest2" },                              note = "Gorilla" },
    { lv = 20,   cands = { "MonkeyQuest3" },                              note = "Gorilla King" },
    { lv = 30,   cands = { "PirateQuest1" },                              note = "Pirate" },
    { lv = 40,   cands = { "PirateQuest2" },                              note = "Brute" },
    { lv = 55,   cands = { "PirateQuest3" },                              note = "Chef" },
    { lv = 60,   cands = { "DesertQuest1" },                              note = "Desert Bandit" },
    { lv = 75,   cands = { "DesertQuest2" },                              note = "Desert Officer" },
    { lv = 90,   cands = { "FrostQuest1" },                               note = "Snow Bandit" },
    { lv = 100,  cands = { "FrostQuest2" },                               note = "Snowman" },
    { lv = 105,  cands = { "FrostQuest3" },                               note = "Yeti" },
    { lv = 120,  cands = { "MarineQuest2", "MarineQuest1" },              note = "Chief Petty Officer" },
    { lv = 130,  cands = { "MarineQuest3", "MarineQuest2" },              note = "Vice Admiral" },
    { lv = 150,  cands = { "SkyQuest1" },                                 note = "Sky Bandit" },
    { lv = 175,  cands = { "SkyQuest2" },                                 note = "Dark Master" },
    { lv = 190,  cands = { "PrisonQuest1" },                              note = "Prisoner" },
    { lv = 210,  cands = { "PrisonQuest2" },                              note = "Dangerous Prisoner" },
    { lv = 225,  cands = { "PrisonQuest3" },                              note = "Ruthless Prisoner" },
    { lv = 230,  cands = { "PrisonQuest4" },                              note = "Warden" },
    { lv = 250,  cands = { "ColosseumQuest1" },                           note = "Toga Warrior" },
    { lv = 275,  cands = { "ColosseumQuest2" },                           note = "Gladiator" },
    { lv = 300,  cands = { "MagmaQuest1" },                               note = "Military Soldier" },
    { lv = 325,  cands = { "MagmaQuest2" },                               note = "Military Spy" },
    { lv = 350,  cands = { "MagmaQuest3" },                               note = "Magma General" },
    { lv = 375,  cands = { "FishmanQuest1" },                             note = "Fishman Warrior" },
    { lv = 400,  cands = { "FishmanQuest2" },                             note = "Fishman Commando" },
    { lv = 425,  cands = { "FishmanQuest3" },                             note = "Fishman Lord" },
    { lv = 450,  cands = { "SkyQuest3" },                                 note = "God's Guard" },
    { lv = 475,  cands = { "SkyQuest4" },                                 note = "Shanda" },
    { lv = 500,  cands = { "SkyQuest5" },                                 note = "Sky Warlord" },
    { lv = 525,  cands = { "SkyQuest6" },                                 note = "Royal Squad" },
    { lv = 550,  cands = { "SkyQuest7" },                                 note = "Royal Soldier" },
    { lv = 575,  cands = { "SkyQuest8" },                                 note = "Lightning God" },
    { lv = 625,  cands = { "FountainQuest1", "GalleyQuest1" },            note = "Galley Pirate" },
    { lv = 650,  cands = { "FountainQuest2", "GalleyQuest2" },            note = "Galley Captain" },
    { lv = 675,  cands = { "FountainQuest3", "GalleyQuest3" },            note = "Cyborg" },
    { lv = 700,  cands = { "KingdomQuest1", "Area1Quest1" },              note = "Raider" },
    { lv = 725,  cands = { "KingdomQuest2", "Area1Quest2" },              note = "Mercenary" },
    { lv = 750,  cands = { "KingdomQuest3", "Area1Quest3" },              note = "Diamond" },
    { lv = 775,  cands = { "KingdomQuest4", "Area2Quest1" },              note = "Swan Pirate" },
    { lv = 800,  cands = { "KingdomQuest5", "Area2Quest2" },              note = "Factory Staff" },
    { lv = 850,  cands = { "KingdomQuest6", "Area2Quest3" },              note = "Jeremy" },
    { lv = 875,  cands = { "MarineQuest4", "MarineQuest3" },              note = "Marine Lieutenant" },
    { lv = 900,  cands = { "MarineQuest5", "MarineQuest4" },              note = "Marine Captain" },
    { lv = 925,  cands = { "MarineQuest6", "MarineQuest5" },              note = "Orbitus" },
    { lv = 950,  cands = { "GraveyardQuest1" },                           note = "Zombie" },
    { lv = 975,  cands = { "GraveyardQuest2" },                           note = "Vampire" },
    { lv = 1000, cands = { "SnowQuest1" },                                note = "Snow Trooper" },
    { lv = 1050, cands = { "SnowQuest2" },                                note = "Winter Warrior" },
    { lv = 1100, cands = { "IceQuest1" },                                 note = "Lab Subordinate" },
    { lv = 1125, cands = { "IceQuest2" },                                 note = "Horned Warrior" },
    { lv = 1150, cands = { "IceQuest3" },                                 note = "Smoke Admiral" },
    { lv = 1175, cands = { "FireQuest1" },                                note = "Magma Ninja" },
    { lv = 1200, cands = { "FireQuest2" },                                note = "Lava Pirate" },
    { lv = 1250, cands = { "CursedShipQuest1" },                          note = "Ship Deckhand" },
    { lv = 1275, cands = { "CursedShipQuest2" },                          note = "Ship Engineer" },
    { lv = 1300, cands = { "CursedShipQuest3" },                          note = "Ship Steward" },
    { lv = 1325, cands = { "CursedShipQuest4" },                          note = "Ship Officer" },
    { lv = 1350, cands = { "IceCastleQuest1", "IceQuest4" },              note = "Arctic Warrior" },
    { lv = 1375, cands = { "IceCastleQuest2", "IceQuest5" },              note = "Snow Lurker" },
    { lv = 1400, cands = { "IceCastleQuest3", "IceQuest6" },              note = "Awakened Ice Admiral" },
    { lv = 1425, cands = { "ForgottenQuest1" },                           note = "Sea Soldier" },
    { lv = 1450, cands = { "ForgottenQuest2" },                           note = "Water Fighter" },
    { lv = 1475, cands = { "ForgottenQuest3" },                           note = "Tide Keeper" },
    { lv = 1500, cands = { "PiratePortQuest1", "PortQuest1" },            note = "Pirate Millionaire" },
    { lv = 1525, cands = { "PiratePortQuest2", "PortQuest2" },            note = "Pistol Billionaire" },
    { lv = 1550, cands = { "PiratePortQuest3", "PortQuest3" },            note = "Stone" },
    { lv = 1575, cands = { "DragonQuest1", "HydraQuest1" },               note = "Dragon Crew Warrior" },
    { lv = 1600, cands = { "DragonQuest2", "HydraQuest2" },               note = "Dragon Crew Archer" },
    { lv = 1625, cands = { "HydraQuest3" },                               note = "Hydra Enforcer" },
    { lv = 1650, cands = { "HydraQuest4" },                               note = "Venomous Assailant" },
    { lv = 1675, cands = { "HydraQuest5" },                               note = "Hydra Leader" },
    { lv = 1700, cands = { "GreatTreeQuest1" },                           note = "Marine Commodore" },
    { lv = 1725, cands = { "GreatTreeQuest2" },                           note = "Marine Rear Admiral" },
    { lv = 1750, cands = { "GreatTreeQuest3" },                           note = "Kilo Admiral" },
    { lv = 1775, cands = { "FloatingTurtleQuest1", "TurtleQuest1" },      note = "Fishman Raider" },
    { lv = 1800, cands = { "FloatingTurtleQuest2", "TurtleQuest2" },      note = "Fishman Captain" },
    { lv = 1825, cands = { "FloatingTurtleQuest3", "TurtleQuest3" },      note = "Forest Pirate" },
    { lv = 1850, cands = { "FloatingTurtleQuest4", "TurtleQuest4" },      note = "Mythological Pirate" },
    { lv = 1875, cands = { "FloatingTurtleQuest5", "TurtleQuest5" },      note = "Captain Elephant" },
    { lv = 1900, cands = { "FloatingTurtleQuest6", "TurtleQuest6" },      note = "Jungle Pirate" },
    { lv = 1925, cands = { "FloatingTurtleQuest7", "TurtleQuest7" },      note = "Musketeer Pirate" },
    { lv = 1950, cands = { "FloatingTurtleQuest8", "TurtleQuest8" },      note = "Beautiful Pirate" },
    { lv = 1975, cands = { "HauntedCastleQuest1", "CastleQuest1" },       note = "Reborn Skeleton" },
    { lv = 2000, cands = { "HauntedCastleQuest2", "CastleQuest2" },       note = "Living Zombie" },
    { lv = 2025, cands = { "HauntedCastleQuest3", "CastleQuest3" },       note = "Demonic Soul" },
    { lv = 2050, cands = { "HauntedCastleQuest4", "CastleQuest4" },       note = "Possessed Mummy" },
    { lv = 2075, cands = { "PeanutQuest1" },                              note = "Peanut Scout" },
    { lv = 2100, cands = { "PeanutQuest2" },                              note = "Peanut President" },
    { lv = 2125, cands = { "IceCreamQuest1" },                            note = "Ice Cream Chef" },
    { lv = 2150, cands = { "IceCreamQuest2" },                            note = "Ice Cream Commander" },
    { lv = 2175, cands = { "IceCreamQuest3" },                            note = "Cake Queen" },
    { lv = 2200, cands = { "CakeQuest1" },                                note = "Cookie Crafter" },
    { lv = 2225, cands = { "CakeQuest2" },                                note = "Cake Guard" },
    { lv = 2250, cands = { "CakeQuest3" },                                note = "Baking Staff" },
    { lv = 2275, cands = { "CakeQuest4" },                                note = "Head Baker" },
    { lv = 2300, cands = { "ChocolateQuest1" },                           note = "Cocoa Warrior" },
    { lv = 2325, cands = { "ChocolateQuest2" },                           note = "Chocolate Bar Battler" },
    { lv = 2350, cands = { "ChocolateQuest3" },                           note = "Sweet Thief" },
    { lv = 2375, cands = { "ChocolateQuest4" },                           note = "Candy Rebel" },
    { lv = 2400, cands = { "CandyQuest1" },                               note = "Candy Pirate" },
    { lv = 2425, cands = { "CandyQuest2" },                               note = "Snow Demon" },
    { lv = 2450, cands = { "TikiQuest1" },                                note = "Isle Outlaw" },
    { lv = 2475, cands = { "TikiQuest2" },                                note = "Island Boy" },
    { lv = 2500, cands = { "TikiQuest3" },                                note = "Sun-kissed Warrior" },
    { lv = 2525, cands = { "TikiQuest4" },                                note = "Isle Champion" },
    { lv = 2550, cands = { "SeaLordQuest1", "CastleSeaQuest1" },          note = "Serpent Hunter" },
    { lv = 2575, cands = { "SeaLordQuest2", "CastleSeaQuest2" },          note = "Skull Slayer" },
    { lv = 2600, cands = { "SeaLordQuest3", "CastleSeaQuest3" },          note = "Reef Bandit" },
    { lv = 2625, cands = { "SeaLordQuest4", "CastleSeaQuest4" },          note = "Coral Pirate" },
    { lv = 2650, cands = { "SeaLordQuest5", "CastleSeaQuest5" },          note = "Sea Chanter" },
    { lv = 2675, cands = { "SeaLordQuest6", "CastleSeaQuest6" },          note = "Ocean Prophet" },
    { lv = 2700, cands = { "SeaLordQuest7", "CastleSeaQuest7" },          note = "High Disciple" },
    { lv = 2725, cands = { "SeaLordQuest8", "CastleSeaQuest8" },          note = "Grand Devotee" },
}

local QuestState = {
    idx = nil,
    candIdx = 1,
    activeName = nil,
    lastCall = 0,
    miss = 0,
    text = "",
}

local QuestStatusLabel = nil

local function stageIndexForLevel(lv)
    local idx = 1
    for i, st in ipairs(QuestStages) do
        if lv >= st.lv then idx = i else break end
    end
    return idx
end

local function questCandidates(stage)
    local ov = tostring(Config.QuestNameOverride or "")
    if ov ~= "" then
        local t = {}
        for piece in string.gmatch(ov, "[^,%s]+") do t[#t + 1] = piece end
        if #t > 0 then return t end
    end
    return stage.cands
end

local function readQuestText()
    local pg = plr:FindFirstChild("PlayerGui")
    if not pg then return "" end
    local found, n = {}, 0
    local function walk(inst, depth)
        if depth > 7 or n > 3500 then return end
        n = n + 1
        if inst:IsA("TextLabel") then
            local nm = string.lower(inst.Name)
            if string.find(nm, "quest", 1, true) or string.find(nm, "mission", 1, true) or string.find(nm, "objective", 1, true) then
                local txt = inst.Text
                if type(txt) == "string" and #txt > 0 then found[#found + 1] = txt end
            end
        end
        for _, ch in ipairs(inst:GetChildren()) do walk(ch, depth + 1) end
    end
    local mainUi = pg:FindFirstChild("Main")
    walk(mainUi or pg, 0)
    return table.concat(found, " | ")
end

-- Tìm NPC nhận nhiệm vụ (model trùng tên NPC, bỏ qua quái trong Workspace.Enemies)
local function findQuestNPC(npcName)
    if type(npcName) ~= "string" or npcName == "" then return nil end
    local want = string.lower(npcName)
    local best, bestScore = nil, -1
    local function scoreModel(m)
        local hum = m:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return -1 end
        if not m:FindFirstChild("HumanoidRootPart") then return -1 end
        local sc = 0
        if hum.WalkSpeed <= 1 then sc = sc + 2 end
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                sc = sc + 2
                break
            end
        end
        return sc
    end
    local function consider(ch)
        if ch:IsA("Model") and string.lower(ch.Name) == want then
            local par = ch.Parent
            if not (par and string.lower(par.Name) == "enemies") then
                local sc = scoreModel(ch)
                if sc > bestScore then
                    best, bestScore = ch, sc
                end
            end
        end
    end
    for _, ch in ipairs(Workspace:GetChildren()) do consider(ch) end
    for _, folderName in ipairs({ "NPCs", "NPC", "Characters", "Map" }) do
        local f = Workspace:FindFirstChild(folderName)
        if f then
            for _, ch in ipairs(f:GetChildren()) do consider(ch) end
        end
    end
    return best
end

-- Dịch chuyển thẳng tới chỗ NPC rồi gọi nhận nhiệm vụ
local function goTakeQuest(questName, npcName)
    local npc = findQuestNPC(npcName)
    local npcNote = "không thấy NPC " .. tostring(npcName or "?")
    if npc then
        local hrp = npc:FindFirstChild("HumanoidRootPart")
        if hrp then
            tpTo(hrp.Position + Vector3.new(0, 3, 0))
            npcNote = "đã tới NPC " .. tostring(npcName)
            task.wait(0.35)
        end
    end
    local res = invoke("StartQuest", questName, 1)
    task.wait(0.25)
    return res, npcNote
end

local function questTick(force)
    local now = os.clock()
    local delay = math.max(1, tonumber(Config.QuestRetakeDelay) or 20)
    if not force and now - QuestState.lastCall < delay then return end
    QuestState.lastCall = now
    local lv = getLevel() or 0
    local idx = stageIndexForLevel(lv)
    local stage = QuestStages[idx]
    if not stage then return end
    local cands = questCandidates(stage)
    local manualNow = tostring(Config.QuestNameOverride or "")
    if QuestState.idx ~= idx or (manualNow ~= "" and QuestState.activeName ~= manualNow) then
        QuestState.idx = idx
        QuestState.candIdx = 1
        QuestState.activeName = cands[1]
    end
    if not QuestState.activeName then
        QuestState.activeName = cands[QuestState.candIdx] or cands[1]
    end
    local triedName = QuestState.activeName

    -- tạm dừng bay để khỏi bị vòng farm kéo đi trong lúc đứng ở NPC
    Fly.paused = true
    local res, npcNote = goTakeQuest(triedName, stage.note)
    Fly.paused = false

    local txt = readQuestText()
    QuestState.text = txt
    local manual = tostring(Config.QuestNameOverride or "")
    if #txt == 0 and manual == "" and #cands > 1 then
        QuestState.miss = QuestState.miss + 1
        if QuestState.miss >= 2 then
            QuestState.miss = 0
            QuestState.candIdx = (QuestState.candIdx % #cands) + 1
            QuestState.activeName = cands[QuestState.candIdx]
        end
    elseif #txt > 0 then
        QuestState.miss = 0
    end

    local resTxt = ""
    if type(res) == "string" and #res > 0 then
        resTxt = " | server: " .. tostring(res)
    elseif res == nil then
        resTxt = " | server: không phản hồi"
    end
    QuestState.lastResult = resTxt

    if QuestStatusLabel then
        local s = QuestStages[QuestState.idx]
        QuestStatusLabel.Text = string.format(
            "Cấp %d → mốc %d (%s) | NV: %s | %s%s",
            math.floor(getLevel() or 0),
            s and s.lv or 0,
            s and s.note or "?",
            tostring(QuestState.activeName),
            npcNote or "",
            resTxt
        )
    end
end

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
                    if (string.find(nm, "chest", 1, true) or string.find(nm, "treasure", 1, true)
                        or string.find(nm, "beli", 1, true) or string.find(nm, "money", 1, true))
                        and not string.find(nm, "shop", 1, true)
                        and not string.find(nm, "dealer", 1, true)
                        and not string.find(nm, "npc", 1, true) then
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

-- Bảng màu: đen đỏ rượu vang (form giống kiểu mẫu nhưng đổi tông cho khác)
local C = {
    bg     = Color3.fromRGB(14, 9, 12),
    panel  = Color3.fromRGB(24, 16, 20),
    panel2 = Color3.fromRGB(34, 23, 29),
    stroke = Color3.fromRGB(80, 34, 48),
    accent = Color3.fromRGB(220, 52, 84),
    text   = Color3.fromRGB(246, 240, 242),
    dim    = Color3.fromRGB(168, 146, 155),
}

-- Logo menu: nhúng sẵn base64 -> ghi ra file -> getcustomasset (nếu máy không hỗ trợ thì hiện chữ KP)
local LOGO_B64 = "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"

local function b64decode(data)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local lookup = {}
    for i = 1, #chars do
        lookup[chars:sub(i, i)] = i - 1
    end
    local out = {}
    local acc, bits = 0, 0
    for i = 1, #data do
        local v = lookup[data:sub(i, i)]
        if v then
            acc = acc * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local div = 2 ^ bits
                out[#out + 1] = string.char(math.floor(acc / div) % 256)
                acc = acc % div
            end
        end
    end
    return table.concat(out)
end

local logoAsset = nil
do
    local ok, res = pcall(function()
        if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
            return nil
        end
        writefile("KhacPhuHubLogo.png", b64decode(LOGO_B64))
        return getcustomasset("KhacPhuHubLogo.png")
    end)
    if ok and type(res) == "string" then
        logoAsset = res
    end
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
    Size = UDim2.new(0, 640, 0, 440),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    Parent = gui,
})
new("UICorner", { CornerRadius = UDim.new(0, 16), Parent = main })
new("UIStroke", { Color = C.stroke, Thickness = 1.2, Transparency = 0.25, Parent = main })
new("UIGradient", {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 12, 20)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(16, 10, 13)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 7, 9)),
    }),
    Parent = main,
})

local mainScale = new("UIScale", { Scale = 1, Parent = main })
local menuOpen = true

local function openMenu()
    menuOpen = true
    main.Visible = true
    iconGui.Enabled = false
    mainScale.Scale = 0.86
    main.BackgroundTransparency = 0.4
    TweenService:Create(mainScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    TweenService:Create(main, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
end

local function closeMenu()
    menuOpen = false
    TweenService:Create(mainScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.84 }):Play()
    TweenService:Create(main, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0.5 }):Play()
    iconGui.Enabled = true
    task.delay(0.17, function()
        if not menuOpen then
            main.Visible = false
            mainScale.Scale = 1
            main.BackgroundTransparency = 0
        end
    end)
end

-- Header
local header = new("Frame", {
    Name = "Header",
    Size = UDim2.new(1, -24, 0, 44),
    Position = UDim2.new(0, 12, 0, 8),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Parent = main,
})

local avatar = new("Frame", {
    Name = "Avatar",
    Size = UDim2.new(0, 40, 0, 40),
    Position = UDim2.new(0, 0, 0, 2),
    BackgroundColor3 = C.accent,
    BorderSizePixel = 0,
    Parent = header,
})
new("UICorner", { CornerRadius = UDim.new(0, 11), Parent = avatar })
new("UIStroke", { Color = Color3.fromRGB(255, 120, 150), Thickness = 1, Transparency = 0.4, Parent = avatar })

if logoAsset then
    local logo = new("ImageLabel", {
        Name = "Logo",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Image = logoAsset,
        ScaleType = Enum.ScaleType.Crop,
        Parent = avatar,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 11), Parent = logo })
else
    new("UIGradient", {
        Rotation = 45,
        Color = ColorSequence.new(Color3.fromRGB(255, 112, 134), Color3.fromRGB(124, 22, 50)),
        Parent = avatar,
    })
    new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "KP",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Font = Enum.Font.GothamBlack,
        TextSize = 15,
        Parent = avatar,
    })
end

local titleLabel = new("TextLabel", {
    Name = "Title",
    Size = UDim2.new(0, 250, 0, 22),
    Position = UDim2.new(0, 50, 0, 1),
    BackgroundTransparency = 1,
    Text = "KHACPHU HUB",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBlack,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = header,
})

new("TextLabel", {
    Size = UDim2.new(0, 250, 0, 14),
    Position = UDim2.new(0, 51, 0, 23),
    BackgroundTransparency = 1,
    Text = "BLOX FRUITS · FARM HUB",
    TextColor3 = C.accent,
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = header,
})

local infoLabel = new("TextLabel", {
    Name = "Info",
    Size = UDim2.new(0, 250, 0, 26),
    Position = UDim2.new(1, -290, 0, 8),
    BackgroundColor3 = C.panel2,
    BorderSizePixel = 0,
    Text = "Lv ? | Beli ? | Frag ?",
    TextColor3 = Color3.fromRGB(218, 198, 205),
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Center,
    Parent = header,
})
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = infoLabel })
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.5, Parent = infoLabel })

local closeBtn = new("TextButton", {
    Name = "Close",
    Size = UDim2.new(0, 34, 0, 34),
    Position = UDim2.new(1, -34, 0, 5),
    BackgroundColor3 = Color3.fromRGB(54, 22, 32),
    BorderSizePixel = 0,
    Text = "X",
    TextColor3 = Color3.fromRGB(255, 130, 146),
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    AutoButtonColor = false,
    Parent = header,
})
new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = closeBtn })
closeBtn.MouseButton1Click:Connect(function()
    closeMenu()
end)
closeBtn.MouseEnter:Connect(function()
    TweenService:Create(closeBtn, TweenInfo.new(0.12), { BackgroundColor3 = C.accent, TextColor3 = Color3.fromRGB(255, 255, 255) }):Play()
end)
closeBtn.MouseLeave:Connect(function()
    TweenService:Create(closeBtn, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(54, 22, 32), TextColor3 = Color3.fromRGB(255, 130, 146) }):Play()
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

-- Icon nổi khi thu menu
local iconBtn = new("TextButton", {
    Name = "Icon",
    Size = UDim2.new(0, 54, 0, 54),
    Position = UDim2.new(0, 16, 0.5, -27),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    Text = "KP",
    TextColor3 = Color3.fromRGB(255, 130, 150),
    Font = Enum.Font.GothamBlack,
    TextSize = 18,
    AutoButtonColor = false,
    Parent = iconGui,
})
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iconBtn })
local iconStroke = new("UIStroke", {
    Color = C.accent,
    Thickness = 1.5,
    Transparency = 0,
    Parent = iconBtn,
})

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

-- Thanh tab capsule ngang
local navWrap = new("Frame", {
    Name = "Nav",
    Size = UDim2.new(1, -24, 0, 36),
    Position = UDim2.new(0, 12, 0, 58),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = navWrap })
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.45, Parent = navWrap })

local navScroll = new("ScrollingFrame", {
    Name = "NavScroll",
    Size = UDim2.new(1, -12, 1, 0),
    Position = UDim2.new(0, 6, 0, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
    ClipsDescendants = true,
    Parent = navWrap,
})
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 6),
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Parent = navScroll,
})

-- Tiêu đề lớn + ô tìm kiếm
local bigTitle = new("TextLabel", {
    Name = "BigTitle",
    Size = UDim2.new(0, 300, 0, 30),
    Position = UDim2.new(0, 16, 0, 102),
    BackgroundTransparency = 1,
    Text = "Farm",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBlack,
    TextSize = 22,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = main,
})

local searchBox = new("TextBox", {
    Name = "Search",
    Size = UDim2.new(0, 200, 0, 28),
    Position = UDim2.new(1, -216, 0, 104),
    BackgroundColor3 = C.panel2,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "Tìm chức năng...",
    PlaceholderColor3 = Color3.fromRGB(132, 112, 120),
    TextColor3 = C.text,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    ClearTextOnFocus = false,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = searchBox })
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.5, Parent = searchBox })

local content = new("Frame", {
    Name = "Content",
    Size = UDim2.new(1, -24, 1, -164),
    Position = UDim2.new(0, 12, 0, 148),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 14), Parent = content })
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.55, Parent = content })

local tabs = {}
local pages = {}
local currentPage = nil

local function filterPage(page, query)
    local q = string.lower(tostring(query or ""))
    for _, child in ipairs(page:GetChildren()) do
        if child:IsA("GuiObject") then
            local txt = ""
            if (child:IsA("TextButton") or child:IsA("TextLabel")) and type(child.Text) == "string" then
                txt = child.Text .. " "
            end
            for _, d in ipairs(child:GetDescendants()) do
                if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
                    if type(d.Text) == "string" then
                        txt = txt .. " " .. d.Text
                    end
                end
            end
            child.Visible = (q == "") or (string.find(string.lower(txt), q, 1, true) ~= nil)
        end
    end
end

local function showPage(name)
    currentPage = name
    for n, p in pairs(pages) do
        p.Visible = (n == name)
    end
    for n, t in pairs(tabs) do
        local on = (n == name)
        TweenService:Create(t, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = on and C.accent or Color3.fromRGB(40, 27, 34),
            TextColor3 = on and Color3.fromRGB(255, 255, 255) or C.dim,
        }):Play()
    end
    local page = pages[name]
    if page then
        page.Position = UDim2.new(0, 28, 0, 10)
        TweenService:Create(page, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, 0, 0),
        }):Play()
    end
    if bigTitle then
        bigTitle.Text = tostring(name or "")
        bigTitle.TextTransparency = 1
        bigTitle.Position = UDim2.new(0, 22, 0, 108)
        TweenService:Create(bigTitle, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            TextTransparency = 0,
            Position = UDim2.new(0, 16, 0, 102),
        }):Play()
    end
    if searchBox then
        searchBox.Text = ""
        if page then filterPage(page, "") end
    end
end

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
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        Parent = page,
    })

    local tab = new("TextButton", {
        Name = name,
        Size = UDim2.new(0, 88, 1, -6),
        BackgroundColor3 = Color3.fromRGB(40, 27, 34),
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = C.dim,
        Font = Enum.Font.GothamSemibold,
        TextSize = 12,
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = navScroll,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = tab })

    tab.MouseButton1Click:Connect(function()
        showPage(name)
    end)
    tab.MouseEnter:Connect(function()
        if currentPage ~= name then
            TweenService:Create(tab, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(58, 34, 44), TextColor3 = C.text }):Play()
        end
    end)
    tab.MouseLeave:Connect(function()
        if currentPage ~= name then
            TweenService:Create(tab, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(40, 27, 34), TextColor3 = C.dim }):Play()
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
local pageCode = makePage("Code", 10)

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local pg = currentPage and pages[currentPage]
    if pg then
        filterPage(pg, searchBox.Text)
    end
end)

-- Toggle row
local toggleButtons = {}
local onToggle = {}

local function setToggle(key, value)
    Config[key] = value
    local b = toggleButtons[key]
    if b then
        local on = value and true or false
        local dot = b:FindFirstChild("Dot")
        TweenService:Create(b, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = on and C.accent or Color3.fromRGB(52, 35, 43),
        }):Play()
        if dot then
            TweenService:Create(dot, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Position = on and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
                BackgroundColor3 = on and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(190, 170, 178),
            }):Play()
        end
        local st = b:FindFirstChild("State")
        if st then
            st.Text = on and "ON" or "OFF"
            st.TextColor3 = on and Color3.fromRGB(255, 238, 241) or Color3.fromRGB(150, 130, 138)
        end
    end
    if onToggle[key] then
        pcall(onToggle[key], value)
    end
end

local function addToggle(page, text, key)
    local row = new("Frame", {
        Size = UDim2.new(1, -16, 0, 36),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = row })
    local rowScale = new("UIScale", { Scale = 1, Parent = row })

    new("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = C.text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local btn = new("TextButton", {
        Size = UDim2.new(0, 54, 0, 24),
        Position = UDim2.new(1, -62, 0.5, -12),
        BackgroundColor3 = Config[key] and C.accent or Color3.fromRGB(52, 35, 43),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = btn })
    local dot = new("Frame", {
        Name = "Dot",
        Size = UDim2.new(0, 18, 0, 18),
        Position = Config[key] and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
        BackgroundColor3 = Config[key] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(190, 170, 178),
        BorderSizePixel = 0,
        Parent = btn,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
    new("TextLabel", {
        Name = "State",
        Size = UDim2.new(0, 26, 1, 0),
        Position = UDim2.new(0, 3, 0, 0),
        BackgroundTransparency = 1,
        Text = Config[key] and "ON" or "OFF",
        TextColor3 = Config[key] and Color3.fromRGB(255, 238, 241) or Color3.fromRGB(150, 130, 138),
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        Parent = btn,
    })

    toggleButtons[key] = btn
    btn.MouseButton1Click:Connect(function()
        rowScale.Scale = 0.96
        TweenService:Create(rowScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        setToggle(key, not Config[key])
    end)
    row.MouseEnter:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(42, 28, 36) }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), { BackgroundColor3 = C.panel2 }):Play()
    end)
    return row
end

-- Button
local function addButton(page, text, fn)
    local btn = new("TextButton", {
        Size = UDim2.new(1, -16, 0, 32),
        BackgroundColor3 = Color3.fromRGB(48, 28, 38),
        BorderSizePixel = 0,
        Text = text,
        TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 13,
        AutoButtonColor = false,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = btn })
    new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.5, Parent = btn })
    local scale = new("UIScale", { Scale = 1, Parent = btn })

    btn.MouseButton1Click:Connect(function()
        scale.Scale = 0.95
        TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        pcall(fn)
    end)
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = C.accent }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(48, 28, 38) }):Play()
    end)
    return btn
end

-- Label (hiển thị trạng thái)
local function addLabel(page, text)
    local row = new("Frame", {
        Size = UDim2.new(1, -16, 0, 30),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = row })
    local lbl = new("TextLabel", {
        Size = UDim2.new(1, -14, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Color3.fromRGB(205, 185, 192),
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    return lbl
end

-- TextBox row
local function addTextBox(page, text, default, onChange)
    local row = new("Frame", {
        Size = UDim2.new(1, -16, 0, 34),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = row })
    new("TextLabel", {
        Size = UDim2.new(0.55, 0, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = C.text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local box = new("TextBox", {
        Size = UDim2.new(0.4, -12, 0, 24),
        Position = UDim2.new(0.55, 0, 0.5, -12),
        BackgroundColor3 = Color3.fromRGB(18, 12, 15),
        BorderSizePixel = 0,
        Text = tostring(default),
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        ClearTextOnFocus = false,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = box })
    new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.6, Parent = box })
    box.FocusLost:Connect(function()
        onChange(box.Text)
    end)
    return box
end

showPage("Farm")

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
addToggle(pageFarm, "Farm LV (tự cày cấp, max 2800)", "FarmLevel")
addTextBox(pageFarm, "Cấp tối đa (tối đa 2800)", Config.MaxLevel, function(t)
    Config.MaxLevel = math.min(2800, math.max(1, tonumber(t) or 2800))
end)
local farmStatus = addLabel(pageFarm, "Farm LV: tắt")
addToggle(pageFarm, "Bay khi farm (treo trên không)", "FarmHover")
addToggle(pageFarm, "Bay xuyên vật cản (noclip khi bay)", "FlyNoclip")
addTextBox(pageFarm, "Độ cao bay khi farm (studs, 4-5)", Config.FlyHeight, function(t)
    Config.FlyHeight = math.max(0, math.min(30, tonumber(t) or 5))
end)
addToggle(pageFarm, "Gom quái đứng trên cao (kiểu video)", "FarmGather")
addTextBox(pageFarm, "Bán kính gom quái", Config.GatherRadius, function(t)
    Config.GatherRadius = math.max(20, math.min(400, tonumber(t) or 120))
end)
addTextBox(pageFarm, "Độ cao treo khi gom quái", Config.GatherHeight, function(t)
    Config.GatherHeight = math.max(5, math.min(80, tonumber(t) or 26))
end)
addTextBox(pageFarm, "Hitbox khi đánh (lớn = trúng nhiều quái)", Config.BigHitbox, function(t)
    Config.BigHitbox = math.max(10, math.min(200, tonumber(t) or 70))
end)
addTextBox(pageFarm, "Tốc độ bay", Config.FlySpeed, function(t)
    Config.FlySpeed = math.max(10, math.min(300, tonumber(t) or 70))
end)
addTextBox(pageFarm, "Tốc độ bay khi nhặt rương", Config.ChestFlySpeed, function(t)
    Config.ChestFlySpeed = math.max(10, math.min(400, tonumber(t) or 95))
end)

-- Quest
addToggle(pageQuest, "Auto Quest theo giai đoạn cấp", "QuestAutoStage")
addToggle(pageQuest, "Auto Quest (bật/tắt chung)", "AutoQuest")
addTextBox(pageQuest, "Ghi đè tên nhiệm vụ (trống = tự chọn theo cấp)", Config.QuestNameOverride, function(t)
    Config.QuestNameOverride = tostring(t or "")
end)
addTextBox(pageQuest, "Chu kỳ nhận lại nhiệm vụ (giây)", Config.QuestRetakeDelay, function(t)
    Config.QuestRetakeDelay = math.max(3, math.min(120, tonumber(t) or 20))
end)
QuestStatusLabel = addLabel(pageQuest, "Chưa đọc được cấp — đang chờ...")
addButton(pageQuest, "Nhận / trả nhiệm vụ ngay", function()
    questTick(true)
end)
addButton(pageQuest, "Đọc lại nhiệm vụ đang có", function()
    local txt = readQuestText()
    if QuestStatusLabel then
        QuestStatusLabel.Text = (#txt > 0) and ("Nhiệm vụ: " .. tostring(txt)) or "Chưa thấy nhiệm vụ nào đang chạy."
    end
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

----------------------------------------------------------------------
-- Code Blox Fruits: danh sách + tự nhận
----------------------------------------------------------------------
local CODE_FILE = "KhacPhuCodes.txt"
local redeemedCodes = {}
do
    local ok, data = pcall(function() return readfile(CODE_FILE) end)
    if ok and type(data) == "string" then
        for line in string.gmatch(data, "[^\r\n]+") do
            local c = string.upper((line:gsub("[%s\"'`,]", "")))
            if c ~= "" then redeemedCodes[c] = true end
        end
    end
end

local function markRedeemed(code)
    redeemedCodes[string.upper(code)] = true
    local list = {}
    for c in pairs(redeemedCodes) do table.insert(list, c) end
    table.sort(list)
    pcall(function() writefile(CODE_FILE, table.concat(list, "\n")) end)
end

local CODE_GROUPS = {
    { title = "x2 EXP", items = {
        { "EASTEREXP",            "20 phút x2 EXP" },
        { "SUB2GAMERROBOT_EXP1",  "30 phút x2 EXP" },
        { "Sub2Fer999",           "20 phút x2 EXP" },
        { "Sub2OfficialNoobie",   "20 phút x2 EXP" },
        { "SUB2CAPTAINMAUI",      "20 phút x2 EXP" },
        { "Enyu_is_Pro",          "20 phút x2 EXP" },
        { "Starcodeheo",          "20 phút x2 EXP" },
        { "Magicbus",             "20 phút x2 EXP" },
        { "JCWK",                 "20 phút x2 EXP" },
        { "kittgaming",           "20 phút x2 EXP" },
        { "Bluxxy",               "20 phút x2 EXP" },
        { "Sub2Daigrock",         "20 phút x2 EXP" },
        { "Axiore",               "20 phút x2 EXP" },
        { "Sub2NoobMaster123",    "20 phút x2 EXP" },
        { "StrawHatMaine",        "20 phút x2 EXP" },
        { "TantaiGaming",         "20 phút x2 EXP" },
        { "TheGreatAce",          "20 phút x2 EXP" },
    } },
    { title = "Beli / danh hiệu", items = {
        { "fudd10_v2", "2 Beli" },
        { "Fudd10",    "1 Beli" },
        { "Bignews",   "danh hiệu Big News" },
        { "CHANDLER",  "$0 Beli" },
    } },
    { title = "Reset chỉ số", items = {
        { "KITT_RESET",             "reset chỉ số miễn phí" },
        { "Sub2UncleKizaru",        "reset chỉ số miễn phí" },
        { "SUB2GAMERROBOT_RESET1",  "reset chỉ số miễn phí" },
    } },
    { title = "Trái ác quỷ", items = {
        { "2DIEMAUAKSID",  "trái Pika" },
        { "BINZINCHAUBU49", "trái Venom" },
        { "HOMELESS",      "trái Dragon" },
        { "EDAZIMEFIN34",  "trái Human" },
    } },
}

local allCodes = {}
for _, g in ipairs(CODE_GROUPS) do
    for _, it in ipairs(g.items) do table.insert(allCodes, it) end
end

local function getRemotes()
    local rs = game:GetService("ReplicatedStorage")
    return rs and rs:FindFirstChild("Remotes")
end

-- mỗi bản Blox Fruits đặt tên remote hơi khác, thử lần lượt
local function redeemOne(code)
    local remotes = getRemotes()
    if not remotes then return false, "Không tìm thấy Remotes" end

    local direct = remotes:FindFirstChild("RedeemCode")
    if direct and direct:IsA("RemoteFunction") then
        local ok, res = pcall(function() return direct:InvokeServer(code) end)
        if ok then return true, tostring(res) end
    end

    local commF = remotes:FindFirstChild("CommF_")
    if commF and commF:IsA("RemoteFunction") then
        local variants = {
            { "RedeemCode", code },
            { "Redeem", code },
            { "redeem", code },
        }
        for _, args in ipairs(variants) do
            local ok, res = pcall(function() return commF:InvokeServer(table.unpack(args)) end)
            if ok then return true, tostring(res) end
        end
    end

    -- bản khác có thể đặt tên remote khác, quét mọi remote có chữ "redeem"
    local scanned, fireScanned = pcall(function()
        for _, obj in ipairs(remotes:GetDescendants()) do
            if string.find(string.lower(obj.Name), "redeem", 1, true) then
                if obj:IsA("RemoteFunction") then
                    local ok = pcall(function() return obj:InvokeServer(code) end)
                    if ok then return true end
                elseif obj:IsA("RemoteEvent") then
                    local ok = pcall(function() return obj:FireServer(code) end)
                    if ok then return true end
                end
            end
        end
    end)
    if scanned and fireScanned then return true, "remote ẩn" end

    return false, "Không gọi được remote nhận code"
end

local codeRows = {}
local codeNotes = {}
local codeBusy = false

local function paintCodeRow(code)
    local row = codeRows[string.upper(code)]
    if not row then return end
    if redeemedCodes[string.upper(code)] then
        row.BackgroundColor3 = Color3.fromRGB(38, 62, 46)
        row.TextColor3 = Color3.fromRGB(160, 220, 175)
    else
        row.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
        row.TextColor3 = Color3.fromRGB(240, 240, 240)
    end
end

local function addCodeRow(page, code, note)
    local taken = redeemedCodes[string.upper(code)]
    local btn = new("TextButton", {
        Size = UDim2.new(1, -16, 0, 27),
        BackgroundColor3 = taken and Color3.fromRGB(38, 62, 46) or Color3.fromRGB(50, 50, 70),
        BorderSizePixel = 0,
        Text = (taken and "✓ " or "") .. code .. "   ·   " .. note,
        TextColor3 = taken and Color3.fromRGB(160, 220, 175) or Color3.fromRGB(240, 240, 240),
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = page,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 5), Parent = btn })
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = btn })
    codeRows[string.upper(code)] = btn
    codeNotes[string.upper(code)] = note
    btn.MouseButton1Click:Connect(function()
        btn.Text = "… " .. code
        local ok, msg = redeemOne(code)
        if ok then
            markRedeemed(code)
            btn.Text = "✓ " .. code .. "   ·   " .. note
            paintCodeRow(code)
        else
            btn.Text = code .. "   ·   " .. note
            btn.TextColor3 = Color3.fromRGB(255, 165, 165)
            task.delay(2, function()
                if btn.Parent then paintCodeRow(code) end
            end)
        end
    end)
    btn.MouseEnter:Connect(function()
        if not redeemedCodes[string.upper(code)] then
            btn.BackgroundColor3 = Color3.fromRGB(72, 72, 100)
        end
    end)
    btn.MouseLeave:Connect(function() paintCodeRow(code) end)
    return btn
end

local redeemStatus = addLabel(pageCode, "")
local function refreshRedeemStatus()
    local left = 0
    for _, it in ipairs(allCodes) do
        if not redeemedCodes[string.upper(it[1])] then left = left + 1 end
    end
    redeemStatus.Text = string.format("Tổng %d code · còn %d chưa nhận", #allCodes, left)
    redeemStatus.TextColor3 = Color3.fromRGB(190, 205, 225)
end
refreshRedeemStatus()

local function redeemMany(list, title)
    if codeBusy then
        redeemStatus.Text = "Đang chạy, đợi xong đã…"
        return
    end
    codeBusy = true
    task.spawn(function()
        local total, success, skipped, failed = 0, 0, 0, 0
        for _ in ipairs(list) do total = total + 1 end
        for i, it in ipairs(list) do
            local code = it[1]
            if redeemedCodes[string.upper(code)] then
                skipped = skipped + 1
            else
                redeemStatus.Text = string.format("%s: %s (%d/%d)", title, code, i, total)
                local ok = redeemOne(code)
                if ok then
                    success = success + 1
                    markRedeemed(code)
                    local row = codeRows[string.upper(code)]
                    if row then
                        row.Text = "✓ " .. code
                        paintCodeRow(code)
                    end
                else
                    failed = failed + 1
                end
                task.wait(0.6)
            end
        end
        redeemStatus.Text = string.format("Xong: %d/%d · bỏ qua %d · lỗi %d", success, total, skipped, failed)
        redeemStatus.TextColor3 = success > 0 and Color3.fromRGB(150, 235, 170) or Color3.fromRGB(255, 210, 150)
        refreshRedeemStatus()
        codeBusy = false
    end)
end

addButton(pageCode, "Nhận tất cả code (" .. tostring(#allCodes) .. ")", function()
    redeemMany(allCodes, "Đang nhận")
end)

for _, g in ipairs(CODE_GROUPS) do
    local head = addLabel(pageCode, "")
    head.Text = "— " .. g.title .. " —"
    head.TextColor3 = Color3.fromRGB(255, 215, 130)
    for _, it in ipairs(g.items) do
        addCodeRow(pageCode, it[1], it[2])
    end
end

addButton(pageCode, "Xoá lịch sử đã nhận", function()
    redeemedCodes = {}
    pcall(function() writefile(CODE_FILE, "") end)
    for code in pairs(codeRows) do
        local row = codeRows[code]
        if row and row.Parent then
            row.Text = code .. "   ·   " .. (codeNotes[code] or "")
            row.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
            row.TextColor3 = Color3.fromRGB(240, 240, 240)
        end
    end
    refreshRedeemStatus()
    redeemStatus.Text = "Đã xoá lịch sử, có thể thử lại các code."
end)

-- Code: dán / nhập code bất kỳ rồi chạy
local codeStatus = addLabel(pageCode, "Dán code vào ô bên dưới rồi bấm Chạy.")
local codeBox = new("TextBox", {
    Size = UDim2.new(1, -16, 0, 200),
    BackgroundColor3 = Color3.fromRGB(14, 14, 20),
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "-- dán code Lua vào đây\nprint('hello')",
    TextColor3 = Color3.fromRGB(225, 235, 245),
    PlaceholderColor3 = Color3.fromRGB(110, 110, 130),
    Font = Enum.Font.Code,
    TextSize = 12,
    TextWrapped = true,
    MultiLine = true,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    Parent = pageCode,
})
new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = codeBox })
new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), Parent = codeBox })

local function execCode(src)
    if type(src) ~= "string" or src == "" then return false, "Code trống" end
    local loader = rawget(_G, "loadstring") or loadstring
    if type(loader) ~= "function" then return false, "Môi trường này không có loadstring" end
    local fn, err = loader(src, "KhacPhuPasted")
    if type(fn) ~= "function" then return false, tostring(err) end
    local ok, err2 = pcall(fn)
    return ok, tostring(err2 or "OK")
end

addButton(pageCode, "Chạy code", function()
    local ok, msg = execCode(codeBox.Text)
    codeStatus.Text = (ok and "Chạy xong: " or "Lỗi: ") .. tostring(msg)
    codeStatus.TextColor3 = ok and Color3.fromRGB(150, 235, 170) or Color3.fromRGB(255, 150, 150)
end)
addButton(pageCode, "Dán từ clipboard", function()
    local ok, txt = pcall(function() return getclipboard() end)
    if ok and type(txt) == "string" then
        codeBox.Text = txt
        codeStatus.Text = "Đã dán " .. tostring(#txt) .. " ký tự."
    else
        codeStatus.Text = "Không đọc được clipboard trên executor này."
    end
end)
addButton(pageCode, "Xoá ô code", function()
    codeBox.Text = ""
    codeStatus.Text = "Đã xoá."
end)

-- Hiệu ứng: tiêu đề chạy màu + icon phập phồng
local titleGrad = new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 236, 240)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 108, 136)),
        ColorSequenceKeypoint.new(0.7, Color3.fromRGB(196, 52, 84)),
        ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 236, 240)),
    }),
    Parent = titleLabel,
})
task.spawn(function()
    while true do
        for i = 0, 1, 0.05 do
            titleGrad.Offset = Vector2.new(i, 0)
            task.wait(0.04)
        end
    end
end)
task.spawn(function()
    while true do
        TweenService:Create(iconStroke, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Transparency = 0.75 }):Play()
        task.wait(1.2)
        TweenService:Create(iconStroke, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Transparency = 0 }):Play()
        task.wait(1.2)
    end
end)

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
        -- Noclip (bật riêng, hoặc tự bật khi đang bay để xuyên vật cản)
        local wantNoclip = Config.Noclip or ((Config.FlyNoclip ~= false) and Fly.active)
        if wantNoclip and isAlive() then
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

-- Auto Farm (bay tới quái rồi treo lơ lửng trên đầu, không dịch chuyển tức thời)
task.spawn(function()
    while true do
        task.wait(math.max(0.05, tonumber(Config.FarmDelay) or 0.25))
        if (Config.AutoFarm or Config.RaceAuto) and isAlive() then
            local did = false
            -- Kiểu gom quái: đứng trên cao giữa khu quái, quái tự mò tới bu quanh chân
            if Config.FarmGather and Config.AutoFarm and not Config.RaceAuto then
                local gp, n = gatherPoint(Config.FarmFilter, Config.GatherRadius, Config.GatherHeight)
                if gp then
                    flySet("farm", gp, Config.FlySpeed)
                    local cam = Workspace.CurrentCamera
                    local root = getRoot()
                    if cam and root then
                        pcall(function()
                            cam.CFrame = CFrame.new(root.Position + Vector3.new(0, 3, 0), gp - Vector3.new(0, tonumber(Config.GatherHeight) or 26, 0))
                        end)
                    end
                    bigHitbox()
                    attack()
                    did = true
                end
            end
            if not did then
                local enemy = findNearestEnemy(Config.FarmFilter)
                if enemy then
                    local eRoot = enemy:FindFirstChild("HumanoidRootPart")
                    if eRoot then
                        if Config.FarmHover then
                            local h = math.max(0, tonumber(Config.FlyHeight) or 5)
                            flySet("farm", eRoot.Position + Vector3.new(0, h, 0), Config.FlySpeed)
                        else
                            flySet("farm", eRoot.Position + Vector3.new(0, 0, 3.5), Config.FlySpeed)
                        end
                        attack()
                        did = true
                    end
                end
            end
            if not did then flyClear("farm") end
        else
            flyClear("farm")
        end
    end
end)

-- Fast Attack
task.spawn(function()
    while true do
        task.wait(0.1)
        if Config.FastAttack and isAlive() then
            bigHitbox()
            attack()
        end
    end
end)

-- Auto Chest / Beli: bay khắp server nhặt liên tục (không đứng im một chỗ)
local chestCooldown = {}
task.spawn(function()
    local lastClean = 0
    while true do
        task.wait(math.max(0.05, tonumber(Config.ChestDelay) or 0.1))
        local now = os.clock()
        if now - lastClean > 30 then
            lastClean = now
            for k, t in pairs(chestCooldown) do
                if now >= t then chestCooldown[k] = nil end
            end
        end
        if Config.AutoChest and isAlive() and not flyOwnerIs("farm") then
            local root = getRoot()
            local target, tdist = nil, math.huge
            if root then
                for _, c in ipairs(World.chests) do
                    if c and c.Parent and (chestCooldown[c] == nil) and isPickup(c) then
                        local p = getPosOf(c)
                        if p then
                            local d = (p - root.Position).Magnitude
                            if d < tdist then target, tdist = c, d end
                        end
                    end
                end
            end
            if target then
                local p = getPosOf(target)
                if p then
                    flySet("chest", p + Vector3.new(0, 2.5, 0), Config.ChestFlySpeed)
                    if tdist < 9 then
                        touchAllOf(target)
                        pcall(function()
                            for _, d in ipairs(target:GetDescendants()) do
                                if d:IsA("ProximityPrompt") then
                                    fireproximityprompt(d)
                                elseif d:IsA("ClickDetector") then
                                    fireclickdetector(d)
                                end
                            end
                        end)
                        chestCooldown[target] = now + 8
                    end
                end
            elseif #World.chests > 0 then
                -- hết rương đang mở: bay tuần các điểm đã quét để dò tiếp
                local i = (math.floor(now / 4) % #World.chests) + 1
                local p = getPosOf(World.chests[i])
                if p then
                    flySet("chest", p + Vector3.new(0, 8, 0), Config.ChestFlySpeed)
                end
            elseif #World.islands > 0 then
                -- chưa thấy rương: bay vòng qua các đảo đã quét để tìm
                local i = (math.floor(now / 6) % #World.islands) + 1
                local p = getPosOf(World.islands[i])
                if p then
                    flySet("chest", p + Vector3.new(0, 20, 0), Config.ChestFlySpeed)
                end
            end
        elseif flyOwnerIs("chest") then
            flyClear("chest")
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

-- Auto Quest theo mốc cấp (tự đổi nhiệm vụ khi lên giai đoạn mới)
task.spawn(function()
    while true do
        task.wait(1)
        if (Config.AutoQuest or Config.QuestAutoStage) and isAlive() then
            pcall(function()
                questTick(false)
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

-- Farm LV: tự bật AutoFarm + AutoQuest theo mốc cấp, tự tắt khi đạt cấp tối đa (max 2800)
local farmLvSaved = nil
task.spawn(function()
    while true do
        task.wait(1)
        if Config.FarmLevel then
            if not farmLvSaved then
                farmLvSaved = {
                    AutoFarm = Config.AutoFarm,
                    AutoQuest = Config.AutoQuest,
                    QuestAutoStage = Config.QuestAutoStage,
                    FarmGather = Config.FarmGather,
                }
                if not Config.AutoFarm then setToggle("AutoFarm", true) end
                if not Config.AutoQuest then setToggle("AutoQuest", true) end
                if not Config.QuestAutoStage then setToggle("QuestAutoStage", true) end
                if not Config.FarmGather then setToggle("FarmGather", true) end
            end
            local lv = getLevel()
            local maxLv = math.min(2800, tonumber(Config.MaxLevel) or 2800)
            if farmStatus then
                local st = QuestStages[QuestState.idx or 1]
                farmStatus.Text = string.format(
                    "Farm LV: %s / %s | bay %s studs | mốc %s (%s) | nhiệm vụ: %s",
                    lv and tostring(math.floor(lv)) or "?",
                    tostring(maxLv),
                    tostring(Config.FlyHeight),
                    st and tostring(st.lv) or "?",
                    st and st.note or "?",
                    tostring(QuestState.activeName or "-")
                )
            end
            if lv and lv >= maxLv then
                setToggle("FarmLevel", false)
                warn("[KhacPhu Hub] Đã đạt cấp " .. tostring(lv) .. " (max " .. tostring(maxLv) .. ") — tự tắt Farm LV.")
            end
        elseif farmLvSaved then
            if farmStatus then farmStatus.Text = "Farm LV: tắt" end
            if not farmLvSaved.AutoFarm then setToggle("AutoFarm", false) end
            if not farmLvSaved.AutoQuest then setToggle("AutoQuest", false) end
            if farmLvSaved.QuestAutoStage == false then setToggle("QuestAutoStage", false) end
            if farmLvSaved.FarmGather == false then setToggle("FarmGather", false) end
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
