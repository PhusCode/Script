-- ==========================================
-- [1] ตั้งค่าเริ่มต้น & โหลด Kavo UI
-- ==========================================
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/xHeptc/Kavo-UI-Library/main/source.lua"))()
local Window = Library.CreateLib("YMR KING LEG", "DarkTheme")

local WEAPON_ACTIONS = {
	["Dreadbroom"] = { Action = "SW_Dreadbroom_M1", Prefix = "SW_Dreadbroom", WeaponName = "Dreadbroom", UseMouseHit = true },
	["Gale Fist"] = { Action = "FS_Gale Fist_M1", Prefix = "FS_Gale Fist", WeaponName = "Gale Fist", UseMouseHit = false },
	["ErebusErebus"] = { Action = "DF_ErebusErebus_M1", Prefix = "DF_ErebusErebus", WeaponName = "ErebusErebus", UseMouseHit = true },
}

local WEAPON_CHOICES = {
	"SW_Dreadbroom_M1",
	"FS_Gale Fist_M1",
	"DF_ErebusErebus_M1",
	"None"
}

local SETTINGS = {
	Enabled = false,
	AutoEquipSword = true,           -- ถือดาบอัตโนมัติโดยเช็กจาก ToolTip == "Sword"
	SwordToolTip = "Sword",
	AutoSwordSkill = true,           -- เปิด/ปิด ออโต้สกิวดาบ Z, X
	SwordSkillKeys = { "Z", "X" },   -- ปุ่มสกิวดาบ
	SwordSkillDelay = 0.8,           -- หน่วงเวลาระหว่างรอบสกิวดาบ Z / X (วินาที)
	SendSwordUp = true,              -- ส่ง Type = "Up" ตามหลัง Type = "Down"
	SwordHoldDuration = 0.15,        -- หน่วงเวลาก่อนส่ง Type = "Up" (วินาที)
	AutoQuest = true,                -- เปิด/ปิด รับเควสอัตโนมัติ
	QuestName = "Kill 1 Nightbound Explorer",
	QuestDelay = 5,                  -- หน่วงเวลาเช็ก/รับเควสซ้ำ (วินาที)
	AutoAttack = true,
	AutoSkill = true,
	SkillKeys = { "Z", "X", "C", "V" },
	SkillDelay = 0.8,
	AutoKen = true,
	KenDelay = 3,
	AttackDelay = 0.2,
	Weapon1 = "SW_Dreadbroom_M1",
	Weapon2 = "DF_ErebusErebus_M1",
	DualMode = "Both",
	TargetName = "Nightbound Explorer [Lv. 5150]",
	HeightOffset = 21,
	MoveSpeed = 800,
	WarpDistance = 800
}

-- ==========================================
-- [2] ตัวแปรระบบ
-- ==========================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local monsterRootFolder = workspace:WaitForChild("Monster")
local monFolder = monsterRootFolder:WaitForChild("Mon")
local bossFolder = monsterRootFolder:WaitForChild("Boss")

local remotesRoot = ReplicatedStorage:WaitForChild("Chest"):WaitForChild("Remotes")
local functionsFolder = remotesRoot:WaitForChild("Functions")
local eventsFolder = remotesRoot:WaitForChild("Events")

local skillAction = functionsFolder:WaitForChild("SkillAction")
local kenEvent = functionsFolder:WaitForChild("KenEvent")
local questFunction = functionsFolder:WaitForChild("Quest")
local armamentEvent = eventsFolder:WaitForChild("Armament")

local armamentFiredOnce = false
local toggleSlot = false
local skillIndex = 1
local swordSkillIndex = 1

-- ==========================================
-- [3] ฟังก์ชันหลัก
-- ==========================================
local function findSwordByToolTip(char)
	local expectedTip = (SETTINGS.SwordToolTip or "Sword"):lower()

	if char then
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Tool") and tostring(item.ToolTip):lower() == expectedTip then
				return item
			end
		end
	end

	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and tostring(item.ToolTip):lower() == expectedTip then
				return item
			end
		end
	end

	return nil
end

local function ensureSwordEquipped(char, hum)
	if not SETTINGS.AutoEquipSword then return nil end
	if not char or not hum or hum.Health <= 0 then return nil end

	local swordTool = findSwordByToolTip(char)
	if not swordTool then return nil end

	if swordTool.Parent ~= char then
		pcall(function()
			hum:EquipTool(swordTool)
		end)
	end

	return swordTool
end

local function resolveSwordName(char)
	local swordTool = findSwordByToolTip(char)
	if swordTool and swordTool.Name ~= "" then
		return swordTool.Name
	end

	for _, actionName in ipairs({ SETTINGS.Weapon1, SETTINGS.Weapon2 }) do
		if actionName and actionName:sub(1, 3) == "SW_" then
			for _, cfg in pairs(WEAPON_ACTIONS) do
				if cfg.Action == actionName and cfg.WeaponName then
					return cfg.WeaponName
				end
			end
			local parsed = actionName:match("^SW_(.-)_[^_]+$")
			if parsed and parsed ~= "" then
				return parsed
			end
		end
	end

	return "Dreadbroom"
end

local lastQuest = 0
local questBusy = false

local function takeQuest(force)
	if not SETTINGS.AutoQuest and not force then return end
	if SETTINGS.QuestName == "" or questBusy then return end
	if not force and (os.clock() - lastQuest < SETTINGS.QuestDelay) then return end

	lastQuest = os.clock()
	questBusy = true

	task.spawn(function()
		pcall(function()
			questFunction:InvokeServer("take", SETTINGS.QuestName)
		end)
		questBusy = false
	end)
end

local function isAliveMonster(model)
	if not model or not model:IsA("Model") then return false end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return false
	end

	local hpAttr = model:GetAttribute("HP") or model:GetAttribute("Health")
	if typeof(hpAttr) == "number" and hpAttr <= 0 then
		return false
	end

	return true
end

local function findExactInFolder(folder, originPos, exactName)
	if not folder or not exactName or exactName == "" then return nil end
	local nearest, minDist = nil, math.huge

	for _, obj in ipairs(folder:GetChildren()) do
		if obj.Name == exactName and isAliveMonster(obj) then
			local root = obj:FindFirstChild("HumanoidRootPart")
			local dist = (originPos - root.Position).Magnitude
			if dist < minDist then
				minDist = dist
				nearest = obj
			end
		end
	end
	return nearest
end

local function getNearestTarget(originPos, targetName)
	local bossTarget = findExactInFolder(bossFolder, originPos, targetName)
	if bossTarget then
		return bossTarget
	end
	return findExactInFolder(monFolder, originPos, targetName)
end

local function resetCharacter()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum then
		hum.PlatformStand = false
		hum.WalkSpeed = 16
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function moveToTarget(char, root, hum, targetRoot, dt)
	if not char or not root or not targetRoot then return end

	local goalPos = targetRoot.Position + Vector3.new(0, SETTINGS.HeightOffset, 0)
	local goalCFrame = CFrame.new(goalPos) * CFrame.Angles(math.rad(-90), 0, 0)
	local delta = goalPos - root.Position
	local dist = delta.Magnitude

	if hum then
		hum.PlatformStand = false
	end

	if dist > SETTINGS.WarpDistance then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = goalCFrame
	elseif dist > 2 then
		local step = math.min(SETTINGS.MoveSpeed * dt, dist)
		local nextPos = root.Position + delta.Unit * step
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(nextPos) * CFrame.Angles(math.rad(-90), 0, 0)
	else
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = goalCFrame
	end
end

local function fireArmament()
	pcall(function()
		armamentEvent:FireServer()
	end)
end

local function activateArmamentOnce()
	if armamentFiredOnce then return end
	armamentFiredOnce = true
	fireArmament()
end

local lastKen = 0
local function useKen(force)
	if not SETTINGS.AutoKen and not force then return end
	if not force and (os.clock() - lastKen < SETTINGS.KenDelay) then return end
	lastKen = os.clock()

	task.spawn(function()
		pcall(function()
			kenEvent:InvokeServer()
		end)
	end)
end

local function getWeaponConfig(actionName)
	if not actionName or actionName == "" or actionName == "None" then
		return nil, nil, false
	end
	for _, cfg in pairs(WEAPON_ACTIONS) do
		if cfg.Action == actionName then
			return cfg.Action, cfg.Prefix, cfg.UseMouseHit
		end
	end
	local prefix = actionName:match("^(.-)_[^_]+$") or actionName
	return actionName, prefix, actionName:sub(1, 3) ~= "FS_"
end

local function fireSingleAction(actionName, useMouseHit, hitCF)
	local validAction, _, needsMouseHit = getWeaponConfig(actionName)
	if not validAction then return end

	pcall(function()
		if needsMouseHit or useMouseHit then
			skillAction:InvokeServer(validAction, {
				MouseHit = hitCF
			})
		else
			skillAction:InvokeServer(validAction)
		end
	end)
end

local function getActiveWeaponsToFire()
	local w1 = (SETTINGS.Weapon1 ~= "" and SETTINGS.Weapon1 ~= "None") and SETTINGS.Weapon1 or nil
	local w2 = (SETTINGS.Weapon2 ~= "" and SETTINGS.Weapon2 ~= "None") and SETTINGS.Weapon2 or nil

	if w1 and w2 then
		if SETTINGS.DualMode == "Both" then
			return { w1, w2 }
		else
			toggleSlot = not toggleSlot
			return { toggleSlot and w1 or w2 }
		end
	elseif w1 then
		return { w1 }
	elseif w2 then
		return { w2 }
	end

	return {}
end

local lastAttack = 0
local attackBusy = false

local function attackMonster(char, targetRoot)
	if not SETTINGS.AutoAttack or attackBusy then return end
	if os.clock() - lastAttack < SETTINGS.AttackDelay then return end

	local actionsToFire = getActiveWeaponsToFire()
	if #actionsToFire == 0 then return end

	lastAttack = os.clock()
	attackBusy = true

	local hitCF = targetRoot
		and CFrame.new(targetRoot.Position)
		or (char and char:FindFirstChild("HumanoidRootPart") and CFrame.new(char.HumanoidRootPart.Position + char.HumanoidRootPart.CFrame.LookVector * 10) or CFrame.new())

	task.spawn(function()
		for _, actName in ipairs(actionsToFire) do
			fireSingleAction(actName, actName:sub(1, 3) ~= "FS_", hitCF)
		end
		attackBusy = false
	end)
end

local lastSwordSkill = 0
local swordSkillBusy = false

local function useSwordSkillZX(char, targetRoot)
	if not SETTINGS.AutoSwordSkill or swordSkillBusy then return end
	if #SETTINGS.SwordSkillKeys == 0 then return end
	if os.clock() - lastSwordSkill < SETTINGS.SwordSkillDelay then return end

	local swordName = resolveSwordName(char)
	if not swordName or swordName == "" then return end

	local key = SETTINGS.SwordSkillKeys[swordSkillIndex]
	swordSkillIndex = (swordSkillIndex % #SETTINGS.SwordSkillKeys) + 1
	local swordSkillAction = "SW_" .. swordName .. "_" .. key

	lastSwordSkill = os.clock()
	swordSkillBusy = true

	local hitCF = targetRoot
		and CFrame.new(targetRoot.Position)
		or (char and char:FindFirstChild("HumanoidRootPart") and CFrame.new(char.HumanoidRootPart.Position + char.HumanoidRootPart.CFrame.LookVector * 10) or CFrame.new())

	task.spawn(function()
		pcall(function()
			skillAction:InvokeServer(swordSkillAction, {
				MouseHit = hitCF,
				Type = "Down"
			})
		end)

		if SETTINGS.SendSwordUp then
			task.wait(SETTINGS.SwordHoldDuration)
			pcall(function()
				skillAction:InvokeServer(swordSkillAction, {
					MouseHit = hitCF,
					Type = "Up"
				})
			end)
		end

		swordSkillBusy = false
	end)
end

local lastSkill = 0
local skillBusy = false

local function useAutoSkill(char, targetRoot)
	if not SETTINGS.AutoSkill or skillBusy then return end
	if #SETTINGS.SkillKeys == 0 then return end
	if os.clock() - lastSkill < SETTINGS.SkillDelay then return end

	local activeWeapons = getActiveWeaponsToFire()
	local baseAction = activeWeapons[1]
	if not baseAction then return end

	local _, prefix, useMouseHit = getWeaponConfig(baseAction)
	if not prefix then return end

	local key = SETTINGS.SkillKeys[skillIndex]
	skillIndex = (skillIndex % #SETTINGS.SkillKeys) + 1
	local skillName = prefix .. "_" .. key

	lastSkill = os.clock()
	skillBusy = true

	local hitCF = targetRoot
		and CFrame.new(targetRoot.Position)
		or (char and char:FindFirstChild("HumanoidRootPart") and CFrame.new(char.HumanoidRootPart.Position + char.HumanoidRootPart.CFrame.LookVector * 10) or CFrame.new())

	task.spawn(function()
		pcall(function()
			if useMouseHit then
				skillAction:InvokeServer(skillName, {
					MouseHit = hitCF
				})
			else
				skillAction:InvokeServer(skillName)
			end
		end)
		skillBusy = false
	end)
end

player.CharacterAdded:Connect(function(newChar)
	armamentFiredOnce = false
	task.spawn(function()
		local hrp = newChar:WaitForChild("HumanoidRootPart", 10)
		local hum = newChar:WaitForChild("Humanoid", 10)
		task.wait(0.6)
		if SETTINGS.Enabled and hrp and hum then
			ensureSwordEquipped(newChar, hum)
			activateArmamentOnce()
			useKen(true)
			takeQuest(true)
		end
	end)
end)

-- ==========================================
-- [4] หน้าต่างเมนู GUI (จัดระเบียบหน้า + ปุ่มเปิด/ปิด GUI)
-- ==========================================
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local guiVisible = true
local guiToggleKey = Enum.KeyCode.RightControl
local floatingBtnText

local function findKavoScreenGuis()
	local list = {}
	local containers = { CoreGui, player:FindFirstChild("PlayerGui") }
	for _, container in ipairs(containers) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("ScreenGui") and obj.Name ~= "YMRKingLegGuiToggle" then
					for _, desc in ipairs(obj:GetDescendants()) do
						if desc:IsA("TextLabel") and desc.Text == "YMR KING LEG" then
							table.insert(list, obj)
							break
						end
					end
				end
			end
		end
	end
	return list
end

local function setGuiVisible(state)
	guiVisible = state
	local guis = findKavoScreenGuis()
	for _, sg in ipairs(guis) do
		sg.Enabled = state
	end
	if floatingBtnText then
		floatingBtnText.Text = state and "Hide GUI" or "Show GUI"
	end
end

local function toggleGui()
	setGuiVisible(not guiVisible)
end

-- ปุ่มเปิด/ปิด GUI ลอยบนหน้าจอ (ลากย้ายได้)
task.defer(function()
	local parentGui = CoreGui
	local ok, hui = pcall(function()
		return gethui and gethui() or nil
	end)
	if ok and hui then
		parentGui = hui
	end

	local toggleSg = Instance.new("ScreenGui")
	toggleSg.Name = "YMRKingLegGuiToggle"
	toggleSg.ResetOnSpawn = false
	toggleSg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toggleSg.Parent = parentGui

	local btnFrame = Instance.new("Frame")
	btnFrame.Name = "ToggleButtonFrame"
	btnFrame.Size = UDim2.new(0, 110, 0, 34)
	btnFrame.Position = UDim2.new(0, 16, 0.5, -17)
	btnFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	btnFrame.BorderSizePixel = 0
	btnFrame.Active = true
	btnFrame.Draggable = true
	btnFrame.Parent = toggleSg

	local corner = Instance.new("UICner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btnFrame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(90, 90, 115)
	stroke.Thickness = 1
	stroke.Parent = btnFrame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundTransparency = 1
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.TextColor3 = Color3.fromRGB(240, 240, 245)
	btn.Text = "Hide GUI"
	btn.Parent = btnFrame
	floatingBtnText = btn

	btn.MouseButton1Click:Connect(function()
		toggleGui()
	end)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == guiToggleKey then
		toggleGui()
	end
end)

-- หน้า 1: Main (ฟาร์มหลัก, เป้าหมาย, เควส)
local MainTab = Window:NewTab("Main")
local FarmSec = MainTab:NewSection("Farm & Target")

FarmSec:NewToggle("Auto Farm", "เปิด/ปิด ฟาร์ม", function(state)
	SETTINGS.Enabled = state
	if state then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		ensureSwordEquipped(char, hum)
		activateArmamentOnce()
		useKen(true)
		takeQuest(true)
	else
		armamentFiredOnce = false
		resetCharacter()
	end
end)

FarmSec:NewButton("Teleport To Target Now", "กดวาปไปหาเป้าหมายทันทีเพื่อทดสอบ", function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return end
	local target = getNearestTarget(root.Position, SETTINGS.TargetName)
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
	if targetRoot then
		moveToTarget(char, root, hum, targetRoot, 0)
	end
end)

FarmSec:NewTextBox("Target Monster", "ชื่อบอสหรือมอน เช่น Nightbound Explorer [Lv. 5150]", function(txt)
	SETTINGS.TargetName = txt
end)

FarmSec:NewSlider("Move Speed", "ความเร็วเคลื่อนที่", 800, 400, function(val)
	SETTINGS.MoveSpeed = val
end)

FarmSec:NewSlider("Height Offset", "ความสูงเหนือหัวมอน", 30, 5, function(val)
	SETTINGS.HeightOffset = val
end)

local QuestSec = MainTab:NewSection("Quest")

QuestSec:NewToggle("Auto Quest", "เปิด/ปิด รับเควสอัตโนมัติ", function(state)
	SETTINGS.AutoQuest = state
end)

QuestSec:NewTextBox("Quest Name", "ชื่อเควส เช่น Kill 1 Nightbound Explorer", function(txt)
	SETTINGS.QuestName = txt
end)

QuestSec:NewButton("Take Quest Now", "กดรับเควสทันที 1 ครั้ง", function()
	takeQuest(true)
end)

-- หน้า 2: Combat & Skill (อาวุธ 2 ช่อง, โจมตี, สกิล)
local CombatTab = Window:NewTab("Combat & Skill")
local AttackSec = CombatTab:NewSection("Auto Attack")

AttackSec:NewToggle("Auto Attack", "เปิด/ปิด ตีอัตโนมัติ", function(state)
	SETTINGS.AutoAttack = state
end)

AttackSec:NewDropdown("Select Weapon 1", "เลือกอาวุธช่องที่ 1", WEAPON_CHOICES, function(selected)
	SETTINGS.Weapon1 = selected
end)

AttackSec:NewDropdown("Select Weapon 2", "เลือกอาวุธช่องที่ 2", WEAPON_CHOICES, function(selected)
	SETTINGS.Weapon2 = selected
end)

AttackSec:NewDropdown("Dual Attack Mode", "เลือกโหมดยิงเมื่อเลือกไว้ 2 อาวุธ", {
	"Alternate",
	"Both"
}, function(selected)
	SETTINGS.DualMode = selected
end)

AttackSec:NewButton("Test Attack Once", "กดทดสอบยิงอาวุธที่เลือก 1 ครั้ง", function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	ensureSwordEquipped(char, hum)
	attackMonster(char, root)
end)

local SkillSec = CombatTab:NewSection("Auto Skill")

SkillSec:NewToggle("Auto Skill", "เปิด/ปิด ปล่อยสกิลอัตโนมัติ", function(state)
	SETTINGS.AutoSkill = state
end)

SkillSec:NewTextBox("Skill Keys", "ปุ่มสกิลคั่นด้วยจุลภาค เช่น Z,X,C,V", function(txt)
	local parsed = {}
	for part in txt:gmatch("[^,%s]+") do
		table.insert(parsed, part:upper())
	end
	if #parsed > 0 then
		SETTINGS.SkillKeys = parsed
		skillIndex = 1
	end
end)

-- หน้า 3: Sword & Haki (ถือดาบ, สกิวดาบ Z/X, ฮาคิ)
local SwordHakiTab = Window:NewTab("Sword & Haki")
local SwordSec = SwordHakiTab:NewSection("Sword Control")

SwordSec:NewToggle("Auto Equip Sword", "ถือดาบอัตโนมัติโดยเช็กจาก ToolTip == Sword", function(state)
	SETTINGS.AutoEquipSword = state
	if state then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		ensureSwordEquipped(char, hum)
	end
end)

SwordSec:NewToggle("Auto Sword Skill (Z, X)", "เปิด/ปิด ออโต้สกิวดาบ Z และ X", function(state)
	SETTINGS.AutoSwordSkill = state
end)

SwordSec:NewToggle("Send Sword Up", "ส่ง Type = Up ตามหลัง Type = Down สำหรับสกิวดาบ", function(state)
	SETTINGS.SendSwordUp = state
end)

local HakiSec = SwordHakiTab:NewSection("Haki")

HakiSec:NewToggle("Auto Ken", "เปิด/ปิด KenEvent อัตโนมัติ", function(state)
	SETTINGS.AutoKen = state
end)

HakiSec:NewButton("Trigger Armament Once", "กดสั่ง Armament 1 ครั้ง", function()
	fireArmament()
end)

-- หน้า 4: UI Control (เปิด/ปิด GUI และตั้งปุ่มลัด)
local UiTab = Window:NewTab("UI Control")
local UiSec = UiTab:NewSection("GUI Visibility")

UiSec:NewButton("Toggle GUI Now", "ซ่อนหรือแสดงหน้าต่าง Kavo UI", function()
	toggleGui()
end)

UiSec:NewDropdown("Hotkey KeyCode", "เลือกปุ่มลัดเปิด/ปิด GUI", {
	"RightControl",
	"LeftControl",
	"RightShift",
	"Insert",
	"F4"
}, function(selected)
	if Enum.KeyCode[selected] then
		guiToggleKey = Enum.KeyCode[selected]
	end
end)

-- ==========================================
-- [5] ลูปทำงานหลัก
-- ==========================================
RunService.Heartbeat:Connect(function(dt)
	if not SETTINGS.Enabled then return end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end

	ensureSwordEquipped(char, hum)
	activateArmamentOnce()
	takeQuest(false)
	useKen(false)

	local target = getNearestTarget(root.Position, SETTINGS.TargetName)
	if not target then
		resetCharacter()
		return
	end

	local targetRoot = target:FindFirstChild("HumanoidRootPart")
	if not targetRoot then return end

	moveToTarget(char, root, hum, targetRoot, dt)
	attackMonster(char, targetRoot)
	useSwordSkillZX(char, targetRoot)
	useAutoSkill(char, targetRoot)
end)
