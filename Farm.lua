-- ==========================================
-- [1] ตั้งค่าเริ่มต้น & โหลด Kavo UI
-- ==========================================
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/xHeptc/Kavo-UI-Library/main/source.lua"))()
local Window = Library.CreateLib("YMR KING LEG", "DarkTheme")

local SETTINGS = {
	Enabled = false,
	QuestDelay = 2.5,
	MobMinCount = 4,
	MobMaxCount = 8,
	AutoAttack = true,
	AutoEquipSword = true,
	SwordToolTip = "Sword",
	AttackDelay = 0.2,
	Weapon1 = "None",
	Weapon2 = "None",
	DualMode = "Both",
	AutoSkill = true,
	SkillKeys = { "Z", "X", "C", "V" },
	SkillDelay = 0.8,
	AutoSwordSkill = true,
	SwordSkillKeys = { "Z", "X" },
	SwordSkillDelay = 0.8,
	SendSwordUp = true,
	SwordHoldDuration = 0.15,
	AutoKen = true,
	KenDelay = 3,
	SelectedMob = "None",
	SelectedBoss = "None",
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
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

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
local lastQuest = 0
local questBusy = false
local lastQuestTargetKey = ""
local triedMobCounts = {}

-- ==========================================
-- [3] ฟังก์ชันหลัก
-- ==========================================
local function stripLevelTag(name)
	local cleaned = tostring(name or "")
	cleaned = cleaned:gsub("%s*%[Lv%.?%s*[^%]]*%]", "")
	cleaned = cleaned:gsub("%s*%[[^%]]*%]", "")
	return cleaned:match("^%s*(.-)%s*$") or cleaned
end

local function resetMobQuestPool()
	triedMobCounts = {}
end

local function pickRandomMobCount()
	local totalRange = SETTINGS.MobMaxCount - SETTINGS.MobMinCount + 1
	if #triedMobCounts >= totalRange then
		resetMobQuestPool()
	end

	local triedSet = {}
	for _, n in ipairs(triedMobCounts) do
		triedSet[n] = true
	end

	local candidates = {}
	for n = SETTINGS.MobMinCount, SETTINGS.MobMaxCount do
		if not triedSet[n] then
			table.insert(candidates, n)
		end
	end

	local chosen = candidates[math.random(1, #candidates)]
	table.insert(triedMobCounts, chosen)
	return chosen
end

local function buildQuestString()
	if SETTINGS.SelectedBoss ~= "None" and SETTINGS.SelectedBoss ~= "" then
		local cleanBoss = stripLevelTag(SETTINGS.SelectedBoss)
		if cleanBoss ~= "" then
			local key = "BOSS:" .. cleanBoss
			if lastQuestTargetKey ~= key then
				lastQuestTargetKey = key
				resetMobQuestPool()
			end
			return "Kill 1 " .. cleanBoss
		end
	end

	if SETTINGS.SelectedMob ~= "None" and SETTINGS.SelectedMob ~= "" then
		local cleanMob = stripLevelTag(SETTINGS.SelectedMob)
		if cleanMob ~= "" then
			local key = "MOB:" .. cleanMob
			if lastQuestTargetKey ~= key then
				lastQuestTargetKey = key
				resetMobQuestPool()
			end
			return "Kill " .. tostring(pickRandomMobCount()) .. " " .. cleanMob
		end
	end

	return nil
end

local function takeQuest(force)
	if questBusy then return end
	if not force and (os.clock() - lastQuest < SETTINGS.QuestDelay) then return end

	local questStr = buildQuestString()
	if not questStr or questStr == "" then return end

	lastQuest = os.clock()
	questBusy = true

	task.spawn(function()
		pcall(function()
			questFunction:InvokeServer("take", questStr)
		end)
		questBusy = false
	end)
end

local function extractLevel(name)
	local lv = tostring(name):match("%[Lv%.%s*(%d+)%]") or tostring(name):match("(%d+)")
	return tonumber(lv) or math.huge
end

local function getSortedNamesFromFolder(folder)
	local seen = {}
	local names = {}

	if folder then
		for _, obj in ipairs(folder:GetChildren()) do
			if obj:IsA("Model") and obj.Name ~= "" and not seen[obj.Name] then
				seen[obj.Name] = true
				table.insert(names, obj.Name)
			end
		end
	end

	table.sort(names, function(a, b)
		local lvA = extractLevel(a)
		local lvB = extractLevel(b)
		if lvA ~= lvB then
			return lvA < lvB
		end
		return a < b
	end)

	table.insert(names, 1, "None")
	return names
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
	if not folder or not exactName or exactName == "" or exactName == "None" then
		return nil
	end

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

local function getSelectedTarget(originPos)
	if SETTINGS.SelectedBoss ~= "None" and SETTINGS.SelectedBoss ~= "" then
		local boss = findExactInFolder(bossFolder, originPos, SETTINGS.SelectedBoss)
		if boss then
			return boss
		end
	end

	if SETTINGS.SelectedMob ~= "None" and SETTINGS.SelectedMob ~= "" then
		local mob = findExactInFolder(monFolder, originPos, SETTINGS.SelectedMob)
		if mob then
			return mob
		end
	end

	return nil
end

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
			local parsed = actionName:match("^SW_(.-)_[^_]+$")
			if parsed and parsed ~= "" then
				return parsed
			end
		end
	end

	return nil
end

local function getWeaponActionFromTool(tool)
	if not tool or not tool:IsA("Tool") then return nil end
	local tip = tostring(tool.ToolTip):lower()
	local name = tool.Name

	if tip:find("sword") then
		return "SW_" .. name .. "_M1"
	elseif tip:find("fighting") or tip:find("melee") or tip:find("fist") or tip:find("combat") or tip:find("style") then
		return "FS_" .. name .. "_M1"
	elseif tip:find("fruit") or tip:find("devil") or tip:find("blox") or tip:find("power") then
		return "DF_" .. name .. "_M1"
	end

	return "SW_" .. name .. "_M1"
end

local function getAvailableWeapons()
	local seen = {}
	local list = {}

	local function scanContainer(container)
		if not container then return end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and item.Name ~= "" then
				local action = getWeaponActionFromTool(item)
				if action and not seen[action] then
					seen[action] = true
					table.insert(list, action)
				end
			end
		end
	end

	scanContainer(player.Character)
	scanContainer(player:FindFirstChild("Backpack"))

	if #list >= 1 and (SETTINGS.Weapon1 == "None" or SETTINGS.Weapon1 == "") then
		SETTINGS.Weapon1 = list[1]
	end
	if #list >= 2 and (SETTINGS.Weapon2 == "None" or SETTINGS.Weapon2 == "") then
		SETTINGS.Weapon2 = list[2]
	end

	table.insert(list, 1, "None")
	return list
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

local function moveToTarget(root, hum, targetRoot, dt)
	local goalPos = targetRoot.Position + Vector3.new(0, SETTINGS.HeightOffset, 0)
	local goalCFrame = CFrame.new(goalPos) * CFrame.Angles(math.rad(-90), 0, 0)
	local delta = goalPos - root.Position
	local dist = delta.Magnitude

	if hum then
		hum.PlatformStand = false
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	if dist > SETTINGS.WarpDistance then
		root.CFrame = goalCFrame
	elseif dist > 2 then
		local step = math.min(SETTINGS.MoveSpeed * dt, dist)
		local nextPos = root.Position + delta.Unit * step
		root.CFrame = CFrame.new(nextPos) * CFrame.Angles(math.rad(-90), 0, 0)
	else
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

local function fireSingleAction(actionName, hitCF)
	if not actionName or actionName == "" or actionName == "None" then return end
	local useMouseHit = (actionName:sub(1, 3) ~= "FS_")

	pcall(function()
		if useMouseHit then
			skillAction:InvokeServer(actionName, {
				MouseHit = hitCF
			})
		else
			skillAction:InvokeServer(actionName)
		end
	end)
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
			fireSingleAction(actName, hitCF)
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

	local prefix = baseAction:match("^(.-)_[^_]+$") or baseAction
	local useMouseHit = (baseAction:sub(1, 3) ~= "FS_")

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
-- [4] หน้าต่างเมนู GUI
-- ==========================================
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
	for _, sg in ipairs(findKavoScreenGuis()) do
		sg.Enabled = state
	end
	if floatingBtnText then
		floatingBtnText.Text = state and "Hide GUI" or "Show GUI"
	end
end

local function toggleGui()
	setGuiVisible(not guiVisible)
end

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
	btnFrame.Size = UDim2.new(0, 110, 0, 34)
	btnFrame.Position = UDim2.new(0, 16, 0.5, -17)
	btnFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	btnFrame.BorderSizePixel = 0
	btnFrame.Active = true
	btnFrame.Draggable = true
	btnFrame.Parent = toggleSg

	local corner = Instance.new("UICorner")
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

-- หน้า 1: Main
local MainTab = Window:NewTab("Main")
local FarmSec = MainTab:NewSection("Farm & Target")

FarmSec:NewToggle("Auto Farm", "เปิด/ปิด ฟาร์มและรับเควสอัตโนมัติ", function(state)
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

local mobDropdown
local bossDropdown

mobDropdown = FarmSec:NewDropdown("Mob Farm", "เรียงเลเวลน้อย -> มาก (None = ไม่ตี)", getSortedNamesFromFolder(monFolder), function(selected)
	SETTINGS.SelectedMob = selected
	resetMobQuestPool()
end)

bossDropdown = FarmSec:NewDropdown("Boss Farm", "เรียงเลเวลน้อย -> มาก (None = ไม่ตี)", getSortedNamesFromFolder(bossFolder), function(selected)
	SETTINGS.SelectedBoss = selected
	resetMobQuestPool()
end)

FarmSec:NewButton("Refresh Mob & Boss List", "สแกนรายชื่อมอนและบอสใหม่เรียงตามเลเวล", function()
	if mobDropdown and mobDropdown.Refresh then
		mobDropdown:Refresh(getSortedNamesFromFolder(monFolder), true)
	end
	if bossDropdown and bossDropdown.Refresh then
		bossDropdown:Refresh(getSortedNamesFromFolder(bossFolder), true)
	end
end)

FarmSec:NewSlider("Move Speed", "ความเร็วเคลื่อนที่", 800, 400, function(val)
	SETTINGS.MoveSpeed = val
end)

FarmSec:NewSlider("Height Offset", "ความสูงเหนือหัวมอน", 30, 5, function(val)
	SETTINGS.HeightOffset = val
end)

-- หน้า 2: Combat & Skill
local CombatTab = Window:NewTab("Combat & Skill")
local AttackSec = CombatTab:NewSection("Weapons & Attack")

AttackSec:NewToggle("Auto Attack", "เปิด/ปิด ตีอัตโนมัติ", function(state)
	SETTINGS.AutoAttack = state
end)

local initialWeapons = getAvailableWeapons()
local weapon1Dropdown
local weapon2Dropdown

weapon1Dropdown = AttackSec:NewDropdown("Select Weapon 1", "เลือกอาวุธช่องที่ 1", initialWeapons, function(selected)
	SETTINGS.Weapon1 = selected
end)

weapon2Dropdown = AttackSec:NewDropdown("Select Weapon 2", "เลือกอาวุธช่องที่ 2", initialWeapons, function(selected)
	SETTINGS.Weapon2 = selected
end)

AttackSec:NewDropdown("Dual Attack Mode", "Both = ยิงคู่, Alternate = สลับยิง", {
	"Both",
	"Alternate"
}, function(selected)
	SETTINGS.DualMode = selected
end)

AttackSec:NewButton("Refresh Weapons", "สแกนอาวุธในกระเป๋าใหม่ทั้ง 2 ช่อง", function()
	local updated = getAvailableWeapons()
	if weapon1Dropdown and weapon1Dropdown.Refresh then
		weapon1Dropdown:Refresh(updated, true)
	end
	if weapon2Dropdown and weapon2Dropdown.Refresh then
		weapon2Dropdown:Refresh(updated, true)
	end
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

-- หน้า 3: Sword & Haki
local SwordHakiTab = Window:NewTab("Sword & Haki")
local SwordSec = SwordHakiTab:NewSection("Sword")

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

SwordSec:NewToggle("Send Sword Up", "ส่ง Type = Up ตามหลัง Type = Down", function(state)
	SETTINGS.SendSwordUp = state
end)

local HakiSec = SwordHakiTab:NewSection("Haki")

HakiSec:NewToggle("Auto Ken", "เปิด/ปิด KenEvent อัตโนมัติ", function(state)
	SETTINGS.AutoKen = state
end)

-- หน้า 4: UI Control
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

	local target = getSelectedTarget(root.Position)
	if not target then
		resetCharacter()
		return
	end

	local targetRoot = target:FindFirstChild("HumanoidRootPart")
	if not targetRoot then return end

	moveToTarget(root, hum, targetRoot, dt)
	attackMonster(char, targetRoot)
	useSwordSkillZX(char, targetRoot)
	useAutoSkill(char, targetRoot)
end)
