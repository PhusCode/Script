local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/xHeptc/Kavo-UI-Library/main/source.lua"))()
local Window = Library.CreateLib("YMR Test v37 - Fixed Tween", "DarkTheme")

-- === Variables ===
_G.AutoFarmLevel = false
_G.AutoFarmCustom = false
_G.CustomTarget = ""
_G.TweenSpeed = 150
_G.Distance = 7
_G.AttackSpeed = 0.1
_G.AutoAttack = false
_G.SelectedWeapon = ""
_G.PositionMode = "Top (บน)"
-- Stat Variables
_G.StatTarget = "Melee"
_G.StatAmount = 1
_G.AutoStat = false

local lp = game.Players.LocalPlayer
local npcFolder = game.Workspace:FindFirstChild("NPCs")
local requestHit = game:GetService("ReplicatedStorage"):WaitForChild("CombatSystem"):WaitForChild("Remotes"):WaitForChild("RequestHit")
local questRemote = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("QuestAccept")
local statRemote = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("AllocateStat")
local tpRemote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("TeleportToPortal")
local abilityRemote = game:GetService("ReplicatedStorage"):WaitForChild("AbilitySystem"):WaitForChild("Remotes"):WaitForChild("RequestAbility")

-- === [FIXED] ฟังก์ชันเบรกตัวละคร ===
function CleanStop()
    pcall(function()
        local hrp = lp.Character.HumanoidRootPart
        local hum = lp.Character.Humanoid
        for _, v in pairs(hrp:GetChildren()) do
            if v.Name == "MoveForce" or v.Name == "MoveGyro" then v:Destroy() end
        end
        hrp.Velocity = Vector3.new(0,0,0)
        hrp.RotVelocity = Vector3.new(0,0,0)
        hum.PlatformStand = false
        for _, v in pairs(lp.Character:GetDescendants()) do
            if v:IsA("BasePart") then v.CanCollide = true end
        end
    end)
end

-- === [REBUILT] ระบบเคลื่อนที่ระยะไกล (Infinite Tween) ===
function MoveTo(targetCFrame, targetNPC)
    local char = lp.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local hrp = char.HumanoidRootPart
    
    if not targetNPC or not targetNPC:FindFirstChild("Humanoid") or targetNPC.Humanoid.Health <= 0 then
        CleanStop()
        return
    end

    local dist = (hrp.Position - targetCFrame.Position).Magnitude
    if dist > (_G.Distance + 1) then
        -- ใช้ BodyVelocity แบบล็อคเป้าหมาย (แก้ปัญหาไปไม่ถึงที่ไกลๆ)
        local bv = hrp:FindFirstChild("MoveForce") or Instance.new("BodyVelocity")
        bv.Name = "MoveForce"; bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        -- คำนวณความเร็วให้คงที่ตลอดเส้นทาง
        bv.Velocity = (targetCFrame.Position - hrp.Position).Unit * _G.TweenSpeed
        bv.Parent = hrp
        
        local bg = hrp:FindFirstChild("MoveGyro") or Instance.new("BodyGyro")
        bg.Name = "MoveGyro"; bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9); bg.CFrame = targetCFrame; bg.Parent = hrp

        -- ปิดแรงเสียดทานเพื่อให้บินไปได้ทุกที่
        for _, v in pairs(char:GetDescendants()) do if v:IsA("BasePart") then v.CanCollide = false end end
    else
        hrp.Velocity = Vector3.new(0,0,0)
        hrp.CFrame = targetCFrame
    end
end

-- === ระบบค้นหา NPC ===
function GetNearestNPC(npcName)
    local nearest = nil; local minDist = math.huge
    for _, v in pairs(npcFolder:GetChildren()) do
        if v.Name:find(npcName) and v:FindFirstChild("Humanoid") and v.Humanoid.Health > 0 then
            local dist = (lp.Character.HumanoidRootPart.Position - v.HumanoidRootPart.Position).Magnitude
            if dist < minDist then minDist = dist; nearest = v end
        end
    end
    return nearest
end

function GetTargetPos(targetNPC)
    if not targetNPC or not targetNPC:FindFirstChild("HumanoidRootPart") then return nil end
    local hrp = targetNPC.HumanoidRootPart
    local hum = lp.Character.Humanoid
    if _G.PositionMode == "Top (บน)" then hum.PlatformStand = true; return CFrame.new(hrp.Position + Vector3.new(0, _G.Distance, 0)) * CFrame.Angles(math.rad(-90), 0, 0)
    elseif _G.PositionMode == "Bottom (ล่าง)" then hum.PlatformStand = true; return CFrame.new(hrp.Position + Vector3.new(0, -_G.Distance, 0)) * CFrame.Angles(math.rad(90), 0, 0)
    elseif _G.PositionMode == "Front (หน้า)" then hum.PlatformStand = false; return hrp.CFrame * CFrame.new(0, 0, -_G.Distance) * CFrame.Angles(0, math.rad(180), 0)
    else hum.PlatformStand = false; return hrp.CFrame * CFrame.new(0, 0, _G.Distance) end
end

function getAutoLevelTarget()
    local level = lp.Data.Level.Value
    local targetNPC, targetQuest = nil, ""
    if level >= 0 and level <= 99 then targetQuest = "QuestNPC1"; targetNPC = GetNearestNPC("Thief")
    elseif level >= 100 and level <= 249 then targetQuest = "QuestNPC2"; targetNPC = GetNearestNPC("ThiefBoss")
    elseif level >= 250 and level <= 499 then targetQuest = "QuestNPC3"; targetNPC = GetNearestNPC("Monkey")
    elseif level >= 500 and level <= 749 then targetQuest = "QuestNPC4"; targetNPC = GetNearestNPC("MonkeyBoss")
    elseif level >= 750 and level <= 999 then targetQuest = "QuestNPC5"; targetNPC = GetNearestNPC("DesertBandit")
    elseif level >= 1000 and level <= 1499 then targetQuest = "QuestNPC6"; targetNPC = GetNearestNPC("DesertBoss")
    elseif level >= 1500 and level <= 1999 then targetQuest = "QuestNPC7"; targetNPC = GetNearestNPC("FrostRogue")
    elseif level >= 2000 then targetQuest = "QuestNPC8"; targetNPC = GetNearestNPC("SnowBoss")
    end
    return targetNPC, targetQuest
end

-- === [UI TABS] ===
local Tab1 = Window:NewTab("Main Farm")
local Tab2 = Window:NewTab("Select Monster")
local Tab3 = Window:NewTab("Teleport")
local Tab4 = Window:NewTab("Stats")
local Tab5 = Window:NewTab("Settings")

-- [Main Farm]
local SecMain = Tab1:NewSection("Level Farm")
SecMain:NewToggle("Auto Level Loop", "เริ่มฟาร์มเลเวล", function(s) _G.AutoFarmLevel = s; if not s then CleanStop() end end)
SecMain:NewDropdown("Pos Mode", "มุมยืน", {"Top (บน)", "Bottom (ล่าง)", "Front (หน้า)", "Back (หลัง)"}, function(v) _G.PositionMode = v end)

local SecWep = Tab1:NewSection("Weapon Management")
function GetWeps() local t = {} for _, v in pairs(lp.Backpack:GetChildren()) do if v:IsA("Tool") then table.insert(t, v.Name) end end for _, v in pairs(lp.Character:GetChildren()) do if v:IsA("Tool") then table.insert(t, v.Name) end end return t end
local WepDrop = SecWep:NewDropdown("Select Weapon", "อาวุธ", GetWeps(), function(v) _G.SelectedWeapon = v end)
SecWep:NewButton("Refresh Weapons", "อัปเดตอาวุธ", function() WepDrop:Refresh(GetWeps()) end)

-- [Select Monster]
local SecMon = Tab2:NewSection("Custom Farm")
local monList = {"Thief", "ThiefBoss", "Monkey", "MonkeyBoss", "DesertBandit", "DesertBoss", "FrostRogue", "SnowBoss"}
SecMon:NewDropdown("Monster", "เลือกมอน", monList, function(v) _G.CustomTarget = v end)
SecMon:NewToggle("Start Custom", "เริ่มตี", function(s) _G.AutoFarmCustom = s; if not s then CleanStop() end end)

-- [Teleport]
local SecTP = Tab3:NewSection("Island Selection")
local islands = {"Starter", "Jungle", "Desert", "Snow", "Sailor", "Shibuya", "Hollow", "Boss", "Dungeon", "Shinjuku", "Slime", "Academy", "Judgement", "Ninja", "Lawless", "Tower", "Soul"}
for _, n in pairs(islands) do SecTP:NewButton(n, "ไป "..n, function() CleanStop(); tpRemote:FireServer(n) end) end

-- [Stats] - แก้ไขเฉพาะหน้านี้ตามสั่ง
local SecSt = Tab4:NewSection("Auto Stats")
SecSt:NewDropdown("Stat Target", "สายที่อัป", {"Melee", "Defense", "Sword", "Power"}, function(v) _G.StatTarget = v end)
SecSt:NewTextBox("Amount", "จำนวนที่อัปต่อครั้ง", function(t) _G.StatAmount = tonumber(t) or 1 end)
SecSt:NewToggle("Auto Stats", "เปิด/ปิด อัปอัตโนมัติ", function(s) 
    _G.AutoStat = s 
    spawn(function()
        while _G.AutoStat do
            task.wait(0.5)
            pcall(function() statRemote:FireServer(_G.StatTarget, _G.StatAmount) end)
        end
    end)
end)

local SecAb = Tab4:NewSection("Abilities")
SecAb:NewButton("Request Ability (x10)", "กดสกิล 10 ครั้ง", function()
    spawn(function()
        for i = 1, 10 do
            abilityRemote:FireServer(1)
            task.wait(0.5)
        end
    end)
end)

-- [Settings]
local SecSet = Tab5:NewSection("Combat Settings")
SecSet:NewToggle("Auto Attack", "โจมตี", function(v) _G.AutoAttack = v end)
SecSet:NewSlider("Fly Speed", "ความเร็ว", 500, 50, function(s) _G.TweenSpeed = s end)
SecSet:NewSlider("Dist", "ระยะห่าง", 25, 0, function(s) _G.Distance = s end)

-- === LOOPS ===
spawn(function()
    while task.wait() do
        pcall(function()
            if _G.AutoFarmLevel then
                local n, q = getAutoLevelTarget()
                if n then MoveTo(GetTargetPos(n), n) else CleanStop() end
            elseif _G.AutoFarmCustom then
                local n = GetNearestNPC(_G.CustomTarget)
                if n then MoveTo(GetTargetPos(n), n) else CleanStop() end
            end
        end)
    end
end)

spawn(function()
    local lastQuest = 0
    while task.wait(0.1) do
        if _G.AutoAttack and (_G.AutoFarmLevel or _G.AutoFarmCustom) then
            pcall(function()
                if _G.SelectedWeapon ~= "" and not lp.Character:FindFirstChild(_G.SelectedWeapon) then
                    local t = lp.Backpack:FindFirstChild(_G.SelectedWeapon); if t then t.Parent = lp.Character end
                end
                requestHit:FireServer()
                if _G.AutoFarmLevel and tick() - lastQuest > 5 then
                    local _, q = getAutoLevelTarget()
                    if q and q ~= "" then questRemote:FireServer(q); lastQuest = tick() end
                end
            end)
        end
    end
end)
