-- Resources (Script)
-- Location: Place "Forest" > ServerScriptService
-- 1-tap E pickup ONLY for Stick, SmallRock, BerryBush (1-3 berries, random 30-60s cooldown), and Scrap.
-- Trees and large Rocks do NOT have E prompts — they are harvested by swinging Axe/Pickaxe!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local remotes = ReplicatedStorage:WaitForChild("GameRemotes")
local function getRemote(name)
	return remotes:WaitForChild(name)
end
local noticeEvent = getRemote("Notice")
local eatBerryEvent = getRemote("EatBerry")

local STATS = { "Wood", "Stone", "Scrap", "Berries" }
local MAX_HUNGER = 100
local BERRY_HUNGER_RESTORE = 25
local HUNGER_DRAIN_PER_SEC = 0.28
local HUNGER_SLOW_THRESHOLD = 20
local EAT_COOLDOWN = 0.75

local lastEatTime = {}

local function createBerryTool(count)
	local tool = Instance.new("Tool")
	tool.Name = ("Berries (x%d)"):format(count)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Kind", "food")
	tool:SetAttribute("FoodId", "Berries")
	tool:SetAttribute("HungerRestore", BERRY_HUNGER_RESTORE)
	tool:SetAttribute("Quantity", count)
	tool.ToolTip = ("Berries x%d (+%d Hunger)"):format(count, BERRY_HUNGER_RESTORE)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.new(0.55, 0.55, 0.55)
	handle.Color = Color3.fromRGB(186, 36, 78)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local offsets = {
		Vector3.new(0.28, 0.08, 0.16),
		Vector3.new(-0.24, 0.1, 0.18),
		Vector3.new(0.05, -0.18, 0.22),
	}
	for _, off in ipairs(offsets) do
		local b = Instance.new("Part")
		b.Name = "Berry"
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.new(0.42, 0.42, 0.42)
		b.Color = Color3.fromRGB(164, 28, 72)
		b.Material = Enum.Material.SmoothPlastic
		b.CanCollide = false
		b.Massless = true
		b.CFrame = handle.CFrame * CFrame.new(off)
		b.Parent = tool
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = b
		w.Parent = b
	end

	local leaf1 = Instance.new("Part")
	leaf1.Name = "Leaf1"
	leaf1.Size = Vector3.new(0.48, 0.10, 0.28)
	leaf1.Color = Color3.fromRGB(64, 178, 72)
	leaf1.Material = Enum.Material.SmoothPlastic
	leaf1.CanCollide = false
	leaf1.Massless = true
	leaf1.CFrame = handle.CFrame * CFrame.new(0.10, 0.30, 0.04) * CFrame.Angles(0, 0.45, 0.28)
	leaf1.Parent = tool
	local lm1 = Instance.new("SpecialMesh")
	lm1.MeshType = Enum.MeshType.Sphere
	lm1.Parent = leaf1
	local lw1 = Instance.new("WeldConstraint")
	lw1.Part0 = handle
	lw1.Part1 = leaf1
	lw1.Parent = leaf1

	local leaf2 = Instance.new("Part")
	leaf2.Name = "Leaf2"
	leaf2.Size = Vector3.new(0.42, 0.10, 0.24)
	leaf2.Color = Color3.fromRGB(52, 156, 62)
	leaf2.Material = Enum.Material.SmoothPlastic
	leaf2.CanCollide = false
	leaf2.Massless = true
	leaf2.CFrame = handle.CFrame * CFrame.new(-0.14, 0.28, -0.05) * CFrame.Angles(0, -0.65, -0.25)
	leaf2.Parent = tool
	local lm2 = Instance.new("SpecialMesh")
	lm2.MeshType = Enum.MeshType.Sphere
	lm2.Parent = leaf2
	local lw2 = Instance.new("WeldConstraint")
	lw2.Part0 = handle
	lw2.Part1 = leaf2
	lw2.Parent = leaf2

	return tool
end

local function addMatPart(tool, handle, name, size, relCF, color, mat, shape, sphereMesh)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CFrame = handle.CFrame * relCF
	p.Parent = tool
	if sphereMesh then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	end
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
	return p
end

local function createMaterialTool(matName, count)
	local tool = Instance.new("Tool")
	tool.Name = ("%s (x%d)"):format(matName, count)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Kind", "material")
	tool:SetAttribute("MaterialId", matName)
	tool:SetAttribute("Quantity", count)
	tool.ToolTip = ("%s x%d (Crafting Material)"):format(matName, count)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.6, 0.6, 0.6)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	if matName == "Wood" then
		-- Natural forked wooden stick/branch (exact match to ground Stick model!)
		addMatPart(tool, handle, "MainBranch", Vector3.new(1.55, 0.24, 0.24), CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(116, 76, 42), Enum.Material.Wood, Enum.PartType.Cylinder)
		addMatPart(tool, handle, "CrookSegment", Vector3.new(0.85, 0.20, 0.20), CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0.95, 0.04, 0.12) * CFrame.Angles(0, math.rad(-18), math.rad(6)), Color3.fromRGB(104, 66, 36), Enum.Material.Wood, Enum.PartType.Cylinder)
		addMatPart(tool, handle, "SideTwig", Vector3.new(0.65, 0.13, 0.13), CFrame.Angles(0, math.rad(90), 0) * CFrame.new(-0.18, 0.06, -0.22) * CFrame.Angles(0, math.rad(36), math.rad(10)), Color3.fromRGB(128, 86, 48), Enum.Material.Wood, Enum.PartType.Cylinder)
		addMatPart(tool, handle, "BarkEnd", Vector3.new(0.06, 0.21, 0.21), CFrame.Angles(0, math.rad(90), 0) * CFrame.new(-0.77, 0, 0), Color3.fromRGB(168, 128, 84), Enum.Material.Wood, Enum.PartType.Cylinder)
	elseif matName == "Stone" then
		-- Organic 3-lobe rounded woodland stone cluster (ZERO blocky cubes — exact match to ground SmallRock!)
		addMatPart(tool, handle, "StoneMain", Vector3.new(0.84, 0.52, 0.72), CFrame.Angles(0.08, 0.2, 0.06), Color3.fromRGB(118, 122, 130), Enum.Material.Slate, nil, true)
		addMatPart(tool, handle, "StoneLobe1", Vector3.new(0.58, 0.42, 0.54), CFrame.new(0.28, -0.04, -0.16) * CFrame.Angles(0.25, 0.7, 0.15), Color3.fromRGB(98, 102, 110), Enum.Material.Rock, nil, true)
		addMatPart(tool, handle, "StoneLobe2", Vector3.new(0.48, 0.36, 0.46), CFrame.new(-0.26, 0.06, 0.14) * CFrame.Angles(-0.2, 0.4, 0.25), Color3.fromRGB(134, 138, 146), Enum.Material.Slate, nil, true)
	else
		-- Rusted mechanical Scrap Metal assembly: pipe + toothed gear + steel rebar + brass nut (exact match to ground ScrapPile!)
		addMatPart(tool, handle, "ScrapPipe", Vector3.new(1.05, 0.24, 0.24), CFrame.new(-0.08, 0.04, 0.14) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(114, 78, 56), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
		local gearCF = CFrame.new(0.24, 0.02, -0.18) * CFrame.Angles(0, 0, math.rad(90))
		addMatPart(tool, handle, "ScrapGear", Vector3.new(0.14, 0.62, 0.62), gearCF, Color3.fromRGB(124, 130, 138), Enum.Material.Metal, Enum.PartType.Cylinder)
		addMatPart(tool, handle, "GearHub", Vector3.new(0.17, 0.22, 0.22), gearCF, Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
		for ti = 0, 3 do
			addMatPart(tool, handle, "GearTooth_" .. ti, Vector3.new(0.74, 0.11, 0.14), CFrame.new(0.24, 0.02, -0.18) * CFrame.Angles(0, math.rad(ti * 45), 0), Color3.fromRGB(112, 118, 126), Enum.Material.Metal)
		end
		addMatPart(tool, handle, "ScrapRebar", Vector3.new(1.12, 0.11, 0.11), CFrame.new(0.06, 0.14, -0.02) * CFrame.Angles(0, math.rad(-42), math.rad(8)), Color3.fromRGB(86, 92, 100), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
		addMatPart(tool, handle, "ScrapNut", Vector3.new(0.14, 0.22, 0.22), CFrame.new(-0.34, 0.02, -0.22) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(168, 118, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	end

	return tool
end

local function findStackedTool(player, attrName, attrVal)
	local char = player.Character
	if char then
		for _, child in ipairs(char:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute(attrName) == attrVal then
				return child
			end
		end
	end
	local bag = player:FindFirstChildOfClass("Backpack")
	if bag then
		for _, child in ipairs(bag:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute(attrName) == attrVal then
				return child
			end
		end
	end
	return nil
end

local MAX_RESOURCE_STACK = 100

local function findAllStackedTools(player, attrName, attrVal)
	local list = {}
	local char = player.Character
	local held = char and char:FindFirstChildOfClass("Tool")
	if held and held:GetAttribute(attrName) == attrVal then
		table.insert(list, held)
	end
	local bag = player:FindFirstChildOfClass("Backpack")
	if bag then
		for _, t in ipairs(bag:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute(attrName) == attrVal then
				table.insert(list, t)
			end
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("StackIndex") or 999) < (b:GetAttribute("StackIndex") or 999)
	end)
	return list
end

local function syncBerryTool(player)
	if not player.Parent then
		return
	end
	local stats = player:FindFirstChild("ResourceBag")
	local berries = stats and stats:FindFirstChild("Berries")
	local total = math.max(0, math.floor(berries and berries.Value or 0))
	local existing = findAllStackedTools(player, "FoodId", "Berries")
	local needed = (total > 0) and math.ceil(total / MAX_RESOURCE_STACK) or 0
	local bag = player:FindFirstChildOfClass("Backpack")

	for i = 1, needed do
		local stackAmt = math.min(MAX_RESOURCE_STACK, total - (i - 1) * MAX_RESOURCE_STACK)
		local tool = existing[i]
		if tool then
			tool.Name = ("Berries (x%d)"):format(stackAmt)
			tool:SetAttribute("Quantity", stackAmt)
			tool:SetAttribute("StackIndex", i)
			tool.ToolTip = ("Berries x%d (+%d Hunger)"):format(stackAmt, BERRY_HUNGER_RESTORE)
		elseif bag then
			local nt = createBerryTool(stackAmt)
			nt:SetAttribute("StackIndex", i)
			nt.Parent = bag
		end
	end
	for i = needed + 1, #existing do
		if existing[i] and existing[i].Parent then
			existing[i]:Destroy()
		end
	end
end

local function syncMaterialTool(player, matName)
	if not player.Parent then
		return
	end
	local stats = player:FindFirstChild("ResourceBag")
	local stat = stats and stats:FindFirstChild(matName)
	local total = math.max(0, math.floor(stat and stat.Value or 0))
	local existing = findAllStackedTools(player, "MaterialId", matName)
	local needed = (total > 0) and math.ceil(total / MAX_RESOURCE_STACK) or 0
	local bag = player:FindFirstChildOfClass("Backpack")

	for i = 1, needed do
		local stackAmt = math.min(MAX_RESOURCE_STACK, total - (i - 1) * MAX_RESOURCE_STACK)
		local tool = existing[i]
		if tool then
			tool.Name = ("%s (x%d)"):format(matName, stackAmt)
			tool:SetAttribute("Quantity", stackAmt)
			tool:SetAttribute("StackIndex", i)
			tool.ToolTip = ("%s x%d (Crafting Material)"):format(matName, stackAmt)
		elseif bag then
			local nt = createMaterialTool(matName, stackAmt)
			nt:SetAttribute("StackIndex", i)
			nt.Parent = bag
		end
	end
	for i = needed + 1, #existing do
		if existing[i] and existing[i].Parent then
			existing[i]:Destroy()
		end
	end
end

local function syncAllHotbarResources(player)
	syncBerryTool(player)
	syncMaterialTool(player, "Wood")
	syncMaterialTool(player, "Stone")
	syncMaterialTool(player, "Scrap")
end

local function playResourceSFX(parentPart, soundId, vol, pitch)
	if not parentPart or not parentPart.Parent then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = vol or 0.55
	s.PlaybackSpeed = pitch or 1.0
	s.RollOffMaxDistance = 42
	s.Parent = parentPart
	s:Play()
	game:GetService("Debris"):AddItem(s, 2.5)
end

local function setupResourceBag(player)
	if not player:FindFirstChild("ResourceBag") then
		local bag = Instance.new("Folder")
		bag.Name = "ResourceBag"
		bag.Parent = player
		for _, statName in ipairs(STATS) do
			local value = Instance.new("IntValue")
			value.Name = statName
			value.Value = 0
			value.Parent = bag
		end
		local bVal = bag:FindFirstChild("Berries")
		if bVal then
			bVal.Changed:Connect(function()
				syncBerryTool(player)
			end)
		end
		for _, matName in ipairs({ "Wood", "Stone", "Scrap" }) do
			local mVal = bag:FindFirstChild(matName)
			if mVal then
				mVal.Changed:Connect(function()
					syncMaterialTool(player, matName)
				end)
			end
		end
		-- Survivor class starts with +2 Berries
		task.spawn(function()
			local waited = 0
			while not player:GetAttribute("ClassLoaded") and waited < 5 do
				task.wait(0.1)
				waited += 0.1
			end
			if player.Parent and player:GetAttribute("EquippedClass") == "Survivor" then
				local b = bag:FindFirstChild("Berries")
				if b then
					b.Value += 2
				end
			end
		end)
	end

	player:SetAttribute("MaxHunger", MAX_HUNGER)
	player:SetAttribute("Hunger", MAX_HUNGER)
	player.CharacterAdded:Connect(function()
		player:SetAttribute("MaxHunger", MAX_HUNGER)
		player:SetAttribute("Hunger", MAX_HUNGER)
		task.defer(function()
			task.wait(0.25)
			syncAllHotbarResources(player)
		end)
	end)
	if player.Character then
		task.defer(function()
			task.wait(0.25)
			syncAllHotbarResources(player)
		end)
	end
end

Players.PlayerAdded:Connect(setupResourceBag)
Players.PlayerRemoving:Connect(function(player)
	lastEatTime[player] = nil
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(setupResourceBag, p)
end

-- Periodic Hunger drain (when Hunger <= 20%, movement/sprint speed drops by 20% on client)
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and not char:GetAttribute("Downed") then
				local cur = player:GetAttribute("Hunger")
				if cur == nil then
					cur = MAX_HUNGER
				end
				local nextHunger = math.max(0, cur - HUNGER_DRAIN_PER_SEC)
				player:SetAttribute("Hunger", nextHunger)
				if cur > HUNGER_SLOW_THRESHOLD and nextHunger <= HUNGER_SLOW_THRESHOLD then
					noticeEvent:FireClient(player, "Low Hunger (<=20%)! Speed reduced by 20% - Equip & Eat Berries!")
				end
			end
		end
	end
end)

-- Eat equipped Food Tool (Left-Click / Mobile Tap) -> restores Hunger (+25)
eatBerryEvent.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastEatTime[player] or 0) < EAT_COOLDOWN then
		return
	end
	local stats = player:FindFirstChild("ResourceBag")
	local berries = stats and stats:FindFirstChild("Berries")
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local held = char and char:FindFirstChildOfClass("Tool")
	if not held or held:GetAttribute("Kind") ~= "food" then
		return
	end
	if not berries or berries.Value <= 0 or not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
		return
	end
	local maxHunger = player:GetAttribute("MaxHunger") or MAX_HUNGER
	local curHunger = player:GetAttribute("Hunger")
	if curHunger == nil then
		curHunger = maxHunger
	end
	if curHunger >= maxHunger - 0.1 then
		noticeEvent:FireClient(player, "Hunger is already full!")
		return
	end
	lastEatTime[player] = now
	berries.Value -= 1
	local restore = held:GetAttribute("HungerRestore") or BERRY_HUNGER_RESTORE
	local newHunger = math.min(maxHunger, curHunger + restore)
	player:SetAttribute("Hunger", newHunger)
	playResourceSFX(char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"), "rbxassetid://9113660936", 0.55, 1.15)
	noticeEvent:FireClient(player, ("Ate Berries (+%d Hunger)"):format(restore))
end)

local alreadySetUp = {}

-- 1-tap E pickups: Stick (+1-3 Wood, random respawn), SmallRock (+1-3 Stone, random respawn), Scrap (+2 Scrap)
local PLAYABLE_SPAWN_RADIUS = 1430
local WATER_LEVEL_Y = -4

local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include
terrainRayParams.FilterDescendantsInstances = { workspace.Terrain }

local function findRandomGroundPos()
	for _ = 1, 30 do
		local a = math.random() * math.pi * 2
		local d = math.sqrt(math.random()) * PLAYABLE_SPAWN_RADIUS
		local rx, rz = math.cos(a) * d, math.sin(a) * d
		local res = workspace:Raycast(Vector3.new(rx, 260, rz), Vector3.new(0, -340, 0), terrainRayParams)
		if res and res.Material ~= Enum.Material.Water and res.Normal.Y >= 0.78 and res.Position.Y > WATER_LEVEL_Y + 1.5 then
			return res.Position
		end
	end
	return nil
end

local SIMPLE_PICKUPS = {
	Stick = { stat = "Wood", action = "Pick Up Stick", minAmount = 1, maxAmount = 3, respawnMin = 45, respawnMax = 75, randomRespawn = true, yOffset = 0.35 },
	SmallRock = { stat = "Stone", action = "Pick Up Stone", minAmount = 1, maxAmount = 3, respawnMin = 45, respawnMax = 75, randomRespawn = true, yOffset = 0.45 },
	Scrap = { stat = "Scrap", action = "Collect Scrap", minAmount = 2, maxAmount = 2, respawnMin = 300, respawnMax = 360, randomRespawn = false },
}

local function setupSimplePickup(object, info)
	if alreadySetUp[object] then
		return
	end
	local part = object:IsA("Model") and (object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)) or object
	if not part or not part:IsA("BasePart") then
		return
	end
	alreadySetUp[object] = true

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = info.action
	prompt.HoldDuration = 0 -- 1-tap E!
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	prompt.Triggered:Connect(function(player)
		local stats = player:FindFirstChild("ResourceBag")
		local stat = stats and stats:FindFirstChild(info.stat)
		if stat then
			local amt = math.random(info.minAmount or 1, info.maxAmount or 1)
			stat.Value += amt
			local pRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local sId = (info.stat == "Wood") and "rbxassetid://9120808574"
				or ((info.stat == "Stone") and "rbxassetid://9118627392" or "rbxassetid://9116652038")
			playResourceSFX(pRoot, sId, 0.36, 1.42)
			noticeEvent:FireClient(player, ("+%d %s"):format(amt, info.stat))
		end
		local origParent = object.Parent
		object.Parent = nil
		local waitSec = math.random(info.respawnMin or 60, info.respawnMax or 90)
		task.delay(waitSec, function()
			if info.randomRespawn then
				local newPos = findRandomGroundPos()
				if newPos then
					local newCF = CFrame.new(newPos.X, newPos.Y + (info.yOffset or 0.4), newPos.Z) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
					if object:IsA("Model") then
						object:PivotTo(newCF)
					elseif object:IsA("BasePart") then
						object.CFrame = newCF
					end
				end
			end
			object.Parent = origParent
		end)
	end)
end

for tag, info in pairs(SIMPLE_PICKUPS) do
	for _, obj in ipairs(CollectionService:GetTagged(tag)) do
		setupSimplePickup(obj, info)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(obj)
		setupSimplePickup(obj, info)
	end)
end

-- Berry Bush: 1-tap E -> 1-3 Berries + random 30-60s cooldown per bush
local function setupBerryBush(bush)
	if alreadySetUp[bush] then
		return
	end
	local part = bush:IsA("Model") and (bush.PrimaryPart or bush:FindFirstChildWhichIsA("BasePart", true)) or bush
	if not part or not part:IsA("BasePart") then
		return
	end
	alreadySetUp[bush] = true

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick Berries"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	local busy = false
	prompt.Triggered:Connect(function(player)
		if busy then
			return
		end
		busy = true
		prompt.Enabled = false

		local amount = math.random(1, 3)
		local stats = player:FindFirstChild("ResourceBag")
		local stat = stats and stats:FindFirstChild("Berries")
		if stat then
			stat.Value += amount
		end
		local pRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		playResourceSFX(pRoot, "rbxassetid://9113836270", 0.35, 1.38)
		noticeEvent:FireClient(player, ("+%d %s"):format(amount, amount == 1 and "Berry" or "Berries"))

		-- Hide berry dots during cooldown
		for _, child in ipairs(bush:GetChildren()) do
			if child.Name == "BerryDot" and child:IsA("BasePart") then
				child.Transparency = 1
			end
		end

		local cooldown = math.random(30, 60)
		task.delay(cooldown, function()
			for _, child in ipairs(bush:GetChildren()) do
				if child.Name == "BerryDot" and child:IsA("BasePart") then
					child.Transparency = 0
				end
			end
			busy = false
			prompt.Enabled = true
		end)
	end)
end

for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
	setupBerryBush(bush)
end
CollectionService:GetInstanceAddedSignal("BerryBush"):Connect(setupBerryBush)
