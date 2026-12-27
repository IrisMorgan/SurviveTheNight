-- WeaponsAndCrafting (Script)
-- Location: Place "Forest" > ServerScriptService
-- Features:
--   - Tiered Crafting:
--       * Starter Hand Crafting (anywhere): Crafting Table (150 HP), Campfire (100 HP), Torch
--       * Crafting Table Recipes (within 18 studs of a placed Crafting Table):
--         Wood Club, Wood Axe, Wood Pickaxe, Stone Axe, Stone Pickaxe, Wood Spear, Stone Spear,
--         Iron Axe, Wood Fence (120 HP), Wood House (350 HP), Stone House (750 HP), Iron House (1500 HP)
--   - ALL crafted/placed structures have HP (tagged "PlayerStructure") & show a floating HP bar when damaged
--   - Hunter Weapon Specialization: Sword, Spear, Knife, Blade (+10 DMG at Hunter Lv.3)
--   - Medicine Tools: Bandage (+30 HP) & Medkit (+75 HP) with Medic Lv.3 +15 bonus heal & starter kits
--   - Scavengeable Flashlight, Pistol, Shotgun, Ammo, Bandage, and Medkit pickups

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local InsertService = game:GetService("InsertService")

local MAX_SLOTS = 12
local SHOTGUN_SPAWN_CHANCE = 0.3
local AMMO_PER_PICKUP = { 3, 6 }
local CRAFTING_TABLE_RANGE = 18

local WEAPONS = {
	-- ===== STARTER HAND CRAFTING (tier = "hand") =====
	CraftingTable = {
		display = "Crafting Table", kind = "build", buildType = "CraftingTable", tier = "hand", order = 1,
		hp = 150, tagText = "HP 150 - Workbench", cooldown = 0.5,
		size = Vector3.new(1.4, 1.0, 1.0), color = Color3.fromRGB(134, 92, 52),
		recipe = { Wood = 6 },
	},
	Campfire = {
		display = "Campfire", kind = "build", buildType = "Campfire", tier = "hand", order = 2,
		hp = 100, tagText = "HP 100 - Light", cooldown = 0.5,
		size = Vector3.new(1.2, 0.7, 1.2), color = Color3.fromRGB(178, 86, 36),
		recipe = { Wood = 4, Stone = 2 },
	},
	Torch = {
		display = "Torch", kind = "torch", tier = "hand", order = 3,
		tagText = "Light / 30 HP", damage = 12, range = 5.5, cooldown = 0.72, durability = 30,
		canChop = false, canMine = false,
		size = Vector3.new(0.28, 2.6, 0.28), color = Color3.fromRGB(118, 76, 40),
		recipe = { Wood = 2 },
	},

	-- ===== CRAFTING TABLE RECIPES (tier = "table") =====
	Club = {
		display = "Wood Club", kind = "melee", tier = "table", order = 10,
		damage = 20, range = 6.5, cooldown = 0.78, durability = 40,
		canChop = true, chopPower = 1, canMine = false,
		size = Vector3.new(0.4, 3.0, 0.4), color = Color3.fromRGB(110, 75, 40),
		recipe = { Wood = 4 },
	},
	WoodSword = {
		display = "Wood Sword", kind = "melee", tier = "table", order = 11, hunterType = "Sword",
		modelIds = { 13571092884, 17837372738 },
		damage = 24, range = 7.2, cooldown = 0.72, durability = 45,
		canChop = false, canMine = false,
		size = Vector3.new(0.24, 3.8, 0.48), color = Color3.fromRGB(142, 100, 56),
		recipe = { Wood = 5 },
	},
	WoodAxe = {
		display = "Wood Axe", kind = "melee", tier = "table", order = 12,
		modelIds = { 15256500102 },
		damage = 22, range = 6.5, cooldown = 0.85, durability = 45,
		canChop = true, chopPower = 2, canMine = false,
		size = Vector3.new(0.38, 3.1, 1.0), color = Color3.fromRGB(126, 86, 48),
		recipe = { Wood = 4, Stone = 1 },
	},
	WoodPickaxe = {
		display = "Wood Pickaxe", kind = "melee", tier = "table", order = 13,
		modelIds = { 12533929566 },
		damage = 18, range = 6.5, cooldown = 0.85, durability = 40,
		canChop = false, canMine = true, minePower = 1,
		size = Vector3.new(0.38, 3.0, 1.3), color = Color3.fromRGB(132, 94, 54),
		recipe = { Wood = 4, Stone = 1 },
	},
	StoneSword = {
		display = "Stone Sword", kind = "melee", tier = "table", order = 14, hunterType = "Sword",
		modelIds = { 14295216647 },
		damage = 32, range = 7.4, cooldown = 0.74, durability = 60,
		canChop = false, canMine = false,
		size = Vector3.new(0.25, 4.0, 0.50), color = Color3.fromRGB(134, 138, 146),
		recipe = { Wood = 3, Stone = 3 },
	},
	StoneAxe = {
		display = "Stone Axe", kind = "melee", tier = "table", order = 15,
		modelIds = { 99752614832635 },
		damage = 30, range = 6.5, cooldown = 0.86, durability = 55,
		canChop = true, chopPower = 2, canMine = false,
		size = Vector3.new(0.4, 3.2, 1.2), color = Color3.fromRGB(130, 130, 135),
		recipe = { Wood = 3, Stone = 2 },
	},
	Pickaxe = {
		display = "Stone Pickaxe", kind = "melee", tier = "table", order = 16,
		modelIds = { 10580379395 },
		damage = 24, range = 6.5, cooldown = 0.86, durability = 55,
		canChop = false, canMine = true, minePower = 2,
		size = Vector3.new(0.4, 3.2, 1.5), color = Color3.fromRGB(115, 122, 136),
		recipe = { Wood = 3, Stone = 3 },
	},
	Spear = {
		display = "Wood Spear", kind = "melee", tier = "table", order = 17, hunterType = "Spear",
		modelIds = { 8865050093 },
		damage = 28, range = 9.5, cooldown = 0.82, durability = 45,
		canChop = false, canMine = false,
		size = Vector3.new(0.3, 6.0, 0.3), color = Color3.fromRGB(150, 110, 60),
		recipe = { Wood = 5, Stone = 1 },
	},
	StoneSpear = {
		display = "Stone Spear", kind = "melee", tier = "table", order = 18, hunterType = "Spear",
		modelIds = { 8865050093 },
		damage = 36, range = 9.5, cooldown = 0.84, durability = 60,
		canChop = false, canMine = false,
		size = Vector3.new(0.32, 6.2, 0.36), color = Color3.fromRGB(136, 138, 146),
		recipe = { Wood = 4, Stone = 3 },
	},
	IronSword = {
		display = "Iron Sword", kind = "melee", tier = "table", order = 19, hunterType = "Sword",
		modelIds = { 12086027881, 14370060688 },
		damage = 44, range = 7.8, cooldown = 0.70, durability = 85,
		canChop = false, canMine = false,
		size = Vector3.new(0.26, 4.3, 0.54), color = Color3.fromRGB(186, 192, 204),
		recipe = { Wood = 2, Scrap = 4 },
	},
	IronAxe = {
		display = "Iron Axe", kind = "melee", tier = "table", order = 20,
		modelIds = { 13074348727 },
		damage = 45, range = 7.0, cooldown = 0.90, durability = 85,
		canChop = true, chopPower = 3, canMine = true, minePower = 2,
		size = Vector3.new(0.4, 3.4, 1.4), color = Color3.fromRGB(70, 75, 85),
		recipe = { Wood = 2, Scrap = 4 },
	},
	IronPickaxe = {
		display = "Iron Pickaxe", kind = "melee", tier = "table", order = 21,
		modelIds = { 394619621 },
		damage = 34, range = 6.8, cooldown = 0.86, durability = 90,
		canChop = false, canMine = true, minePower = 3,
		size = Vector3.new(0.4, 3.3, 1.5), color = Color3.fromRGB(82, 88, 100),
		recipe = { Wood = 2, Scrap = 4 },
	},
	WoodFence = {
		display = "Wood Fence", kind = "build", buildType = "WoodFence", tier = "table", order = 22,
		hp = 120, tagText = "HP 120 - Barricade", cooldown = 0.6,
		size = Vector3.new(1.2, 1.8, 0.4), color = Color3.fromRGB(116, 78, 44),
		recipe = { Wood = 5 },
	},
	WoodHouse = {
		display = "Wood House", kind = "build", buildType = "WoodHouse", tier = "table", order = 23,
		hp = 350, tagText = "HP 350 - Shelter", cooldown = 0.8,
		size = Vector3.new(1.6, 1.4, 1.6), color = Color3.fromRGB(122, 82, 46),
		recipe = { Wood = 18 },
	},
	StoneHouse = {
		display = "Stone House", kind = "build", buildType = "StoneHouse", tier = "table", order = 24,
		hp = 750, tagText = "HP 750 - Fortified", cooldown = 0.8,
		size = Vector3.new(1.6, 1.4, 1.6), color = Color3.fromRGB(108, 112, 120),
		recipe = { Wood = 8, Stone = 18 },
	},
	IronHouse = {
		display = "Iron House", kind = "build", buildType = "IronHouse", tier = "table", order = 25,
		hp = 1500, tagText = "HP 1500 - Bunker", cooldown = 0.8,
		size = Vector3.new(1.6, 1.4, 1.6), color = Color3.fromRGB(64, 70, 78),
		recipe = { Wood = 6, Stone = 10, Scrap = 16 },
	},

	-- ===== CLASS SPECIALTY WEAPONS (HUNTER / SAMURAI / ASSASSIN) =====
	HunterSword = {
		display = "Hunter Sword", kind = "melee", hunterType = "Sword",
		modelIds = { 14370060688, 12086027881 },
		damage = 32, range = 7.6, cooldown = 0.70, durability = 70,
		canChop = false, canMine = false,
		size = Vector3.new(0.24, 4.2, 0.52), color = Color3.fromRGB(178, 184, 194),
	},
	HunterBlade = {
		display = "Hunter Blade", kind = "melee", hunterType = "Blade",
		modelIds = { 7004608388 },
		damage = 38, range = 8.0, cooldown = 0.95, durability = 65,
		canChop = false, canMine = false,
		size = Vector3.new(0.28, 4.8, 0.68), color = Color3.fromRGB(112, 116, 128),
	},
	Katana = {
		display = "Samurai Katana", kind = "melee", samuraiWeapon = true,
		modelIds = { 129287147968372 },
		damage = 38, range = 8.4, cooldown = 0.62, durability = 95,
		canChop = false, canMine = false,
		size = Vector3.new(0.22, 4.8, 0.44), color = Color3.fromRGB(214, 220, 232),
	},
	AssassinKnife = {
		display = "Assassin Knife", kind = "melee", assassinWeapon = true,
		modelIds = { 13566650492 },
		damage = 24, range = 5.8, cooldown = 0.42, durability = 95,
		canChop = false, canMine = false,
		size = Vector3.new(0.18, 2.1, 0.36), color = Color3.fromRGB(164, 170, 182),
	},

	-- ===== MEDICINE ITEMS (MEDIC STARTERS + SCAVENGEABLE) =====
	Bandage = {
		display = "Bandage", kind = "medicine",
		modelIds = { 12857564167 },
		heal = 30, questPts = 2, useDuration = 1.5,
		size = Vector3.new(0.9, 0.45, 0.65), color = Color3.fromRGB(242, 240, 236),
	},
	Medkit = {
		display = "Medkit", kind = "medicine",
		modelIds = { 17323610744 },
		heal = 75, questPts = 4, useDuration = 3.0,
		size = Vector3.new(1.4, 0.85, 1.0), color = Color3.fromRGB(220, 44, 48),
	},

	-- ===== SCAVENGE-ONLY ITEMS =====
	Flashlight = {
		display = "Flashlight", kind = "flashlight",
		durability = 100,
		size = Vector3.new(0.4, 0.4, 1.5), color = Color3.fromRGB(52, 56, 64),
	},
	Pistol = {
		display = "Pistol", kind = "gun",
		modelIds = { 8640678553 },
		damage = 40, range = 200, cooldown = 0.45, startAmmo = 6, noiseRange = 100,
		size = Vector3.new(0.3, 0.8, 1.2), color = Color3.fromRGB(30, 30, 30),
	},
	Shotgun = {
		display = "Shotgun", kind = "gun",
		modelIds = { 178785159 },
		damage = 90, range = 40, cooldown = 1.2, startAmmo = 4, noiseRange = 135,
		size = Vector3.new(0.3, 0.6, 3.0), color = Color3.fromRGB(60, 40, 25),
	},
}

local HUNTER_WEAPON_MAP = {
	Sword = "HunterSword",
	Spear = "Spear",
	Blade = "HunterBlade",
}

local remotes = ReplicatedStorage:WaitForChild("GameRemotes")
local function getOrCreateRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local craftEvent = getOrCreateRemote("Craft")
local shootEvent = getOrCreateRemote("Shoot")
local noticeEvent = getOrCreateRemote("Notice")
local gunshotEffectEvent = getOrCreateRemote("GunshotEffect")
local openCraftingEvent = getOrCreateRemote("OpenCrafting")
local useMedicineEvent = getOrCreateRemote("UseMedicine")
local dropItemEvent = getOrCreateRemote("DropItem")
local resourceHitEffectEvent = getOrCreateRemote("ResourceHitEffect")

local droppedFolder = workspace:FindFirstChild("DroppedItems")
if not droppedFolder then
	droppedFolder = Instance.new("Folder")
	droppedFolder.Name = "DroppedItems"
	droppedFolder.Parent = workspace
end

local function getOrCreateBindable(name)
	local b = ServerStorage:FindFirstChild(name)
	if not b then
		b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = ServerStorage
	end
	return b
end
local gunshotNoise = getOrCreateBindable("GunshotNoise")
local classProgressEvent = getOrCreateBindable("ClassProgressEvent")
local classLevelUpEvent = getOrCreateBindable("ClassLevelUpEvent")

local structuresFolder = workspace:FindFirstChild("PlayerStructures")
if not structuresFolder then
	structuresFolder = Instance.new("Folder")
	structuresFolder.Name = "PlayerStructures"
	structuresFolder.Parent = workspace
end

-- Publish Recipes to ReplicatedStorage for GameClient
local recipeFolder = ReplicatedStorage:FindFirstChild("Recipes")
if recipeFolder then
	recipeFolder:Destroy()
end
recipeFolder = Instance.new("Folder")
recipeFolder.Name = "Recipes"
for id, info in pairs(WEAPONS) do
	if info.recipe then
		local entry = Instance.new("Configuration")
		entry.Name = id
		entry:SetAttribute("Display", info.display)
		entry:SetAttribute("Order", info.order)
		entry:SetAttribute("Kind", info.kind)
		entry:SetAttribute("Tier", info.tier or "table")
		if info.tagText then
			entry:SetAttribute("TagText", info.tagText)
		end
		if info.damage then
			entry:SetAttribute("Damage", info.damage)
		end
		if info.hp then
			entry:SetAttribute("Health", info.hp)
		end
		if info.durability then
			entry:SetAttribute("Durability", info.durability)
		end
		for material, amount in pairs(info.recipe) do
			entry:SetAttribute(material, amount)
		end
		entry.Parent = recipeFolder
	end
end
recipeFolder.Parent = ReplicatedStorage

local zombieFolder = workspace:WaitForChild("Zombies")

local function notice(player, text)
	noticeEvent:FireClient(player, text)
end

local function getTools(player)
	local tools = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") then
				table.insert(tools, item)
			end
		end
	end
	local character = player.Character
	local equipped = character and character:FindFirstChildOfClass("Tool")
	if equipped then
		table.insert(tools, equipped)
	end
	return tools
end

local function isStackableResourceTool(tool)
	if not tool or not tool:IsA("Tool") then
		return false
	end
	local k = tool:GetAttribute("Kind")
	return (k == "material" or k == "food")
end

local function countInventorySlots(player)
	local count = 0
	for _, item in ipairs(getTools(player)) do
		if not isStackableResourceTool(item) then
			count += 1
		end
	end
	return count
end

local function hasFreeSlot(player)
	return countInventorySlots(player) < MAX_SLOTS
end

local function isNearCraftingTable(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, tbl in ipairs(CollectionService:GetTagged("CraftingTable")) do
		if tbl.Parent then
			local part = tbl:IsA("Model") and (tbl.PrimaryPart or tbl:FindFirstChildWhichIsA("BasePart")) or tbl
			if part and part:IsA("BasePart") then
				if (part.Position - root.Position).Magnitude <= CRAFTING_TABLE_RANGE then
					return true
				end
			end
		end
	end
	return false
end

local function getZombieFromPart(part)
	local model = part:FindFirstAncestorOfClass("Model")
	while model and model.Parent ~= zombieFolder do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return model
end

local function damageZombie(player, zombieHumanoid, amount, isGun)
	if not zombieHumanoid or zombieHumanoid.Health <= 0 then
		return
	end
	local wasAlive = zombieHumanoid.Health > 0
	zombieHumanoid:TakeDamage(amount)
	if wasAlive and zombieHumanoid.Health <= 0 then
		classProgressEvent:Fire(player, "KillZombie", 1)
		if isGun then
			classProgressEvent:Fire(player, "GunKillZombie", 1)
		end
	end
end

local function findTaggedResource(part)
	local curr = part
	while curr and curr ~= workspace do
		if CollectionService:HasTag(curr, "Tree") then
			return curr, "Tree"
		elseif CollectionService:HasTag(curr, "Rock") then
			return curr, "Rock"
		end
		curr = curr.Parent
	end
	return nil, nil
end

local resourceHP = {}

local function hitResource(player, obj, kind, info, hitPos)
	if kind == "Tree" then
		if not info.canChop then
			notice(player, "Use an Axe or Club to chop trees!")
			return false
		end
		local chopBonus = player:GetAttribute("ChopBonus") or 0
		local dealt = (info.chopPower or 1) + chopBonus
		local hp = (resourceHP[obj] or 5) - dealt
		if hitPos then
			resourceHitEffectEvent:FireAllClients(hitPos, dealt, "Tree")
		end
		if hp > 0 then
			resourceHP[obj] = hp
		else
			resourceHP[obj] = nil
			local stats = player:FindFirstChild("leaderstats")
			local wood = stats and stats:FindFirstChild("Wood")
			if wood then
				wood.Value += 3
			end
			notice(player, "+3 Wood")
			classProgressEvent:Fire(player, "ChopTree", 1)
			local origParent = obj.Parent
			obj.Parent = nil
			task.delay(480, function()
				obj.Parent = origParent
			end)
		end
		return true
	elseif kind == "Rock" then
		if not info.canMine then
			notice(player, "Need a Pickaxe to mine rocks!")
			return false
		end
		local dealt = info.minePower or 1
		local hp = (resourceHP[obj] or 6) - dealt
		if hitPos then
			resourceHitEffectEvent:FireAllClients(hitPos, dealt, "Rock")
		end
		if hp > 0 then
			resourceHP[obj] = hp
		else
			resourceHP[obj] = nil
			local stats = player:FindFirstChild("leaderstats")
			local stone = stats and stats:FindFirstChild("Stone")
			if stone then
				stone.Value += 2
			end
			notice(player, "+2 Stone")
			local origParent = obj.Parent
			obj.Parent = nil
			task.delay(240, function()
				obj.Parent = origParent
			end)
		end
		return true
	end
	return false
end

-- =========================================================================
-- UNIVERSAL STRUCTURE HP BAR & BUILDABLE STRUCTURES
-- =========================================================================

local function attachStructureHP(model, anchorPart, displayName, maxHp, yOffset)
	model:SetAttribute("Health", maxHp)
	model:SetAttribute("MaxHealth", maxHp)
	CollectionService:AddTag(model, "PlayerStructure")

	local bb = Instance.new("BillboardGui")
	bb.Name = "StructureHPBar"
	bb.Size = UDim2.fromOffset(140, 32)
	bb.StudsOffset = Vector3.new(0, yOffset or 4, 0)
	bb.MaxDistance = 65
	bb.Enabled = false
	bb.Parent = anchorPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = ("%s (%d/%d)"):format(displayName, maxHp, maxHp)
	lbl.Parent = bb

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 0, 10)
	bg.Position = UDim2.fromOffset(0, 18)
	bg.BackgroundColor3 = Color3.fromRGB(28, 18, 20)
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(72, 214, 104)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	model:GetAttributeChangedSignal("Health"):Connect(function()
		local cur = math.max(0, model:GetAttribute("Health") or 0)
		local frac = math.clamp(cur / maxHp, 0, 1)
		bb.Enabled = (cur < maxHp)
		lbl.Text = ("%s (%d/%d HP)"):format(displayName, math.ceil(cur), maxHp)
		fill.Size = UDim2.fromScale(frac, 1)
		fill.BackgroundColor3 = (frac > 0.5) and Color3.fromRGB(72, 214, 104)
			or ((frac > 0.25) and Color3.fromRGB(246, 184, 42) or Color3.fromRGB(224, 52, 54))
	end)
end

local function buildCraftingTable(baseCFrame, hp)
	local model = Instance.new("Model")
	model.Name = "CraftingTable"

	local top = Instance.new("Part")
	top.Name = "TableTop"
	top.Anchored = true
	top.Material = Enum.Material.WoodPlanks
	top.Color = Color3.fromRGB(132, 92, 52)
	top.Size = Vector3.new(5.6, 0.55, 3.6)
	top.CFrame = baseCFrame * CFrame.new(0, 3.1, 0)
	top.Parent = model
	model.PrimaryPart = top

	for _, lx in ipairs({ -2.3, 2.3 }) do
		for _, lz in ipairs({ -1.3, 1.3 }) do
			local leg = Instance.new("Part")
			leg.Name = "Leg"
			leg.Anchored = true
			leg.Material = Enum.Material.Wood
			leg.Color = Color3.fromRGB(92, 62, 34)
			leg.Size = Vector3.new(0.55, 3.0, 0.55)
			leg.CFrame = baseCFrame * CFrame.new(lx, 1.5, lz)
			leg.Parent = model
		end
	end

	local lamp = Instance.new("Part")
	lamp.Name = "BenchLamp"
	lamp.Anchored = true
	lamp.CanCollide = false
	lamp.Material = Enum.Material.Neon
	lamp.Color = Color3.fromRGB(255, 198, 108)
	lamp.Size = Vector3.new(0.5, 0.7, 0.5)
	lamp.CFrame = baseCFrame * CFrame.new(2.1, 3.7, -1.1)
	lamp.Parent = model

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 192, 104)
	pl.Brightness = 1.4
	pl.Range = 22
	pl:SetAttribute("BaseBrightness", 1.4)
	pl.Parent = lamp
	CollectionService:AddTag(pl, "FlickerLight")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Use Crafting Table"
	prompt.ObjectText = "Workbench"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = top
	prompt.Triggered:Connect(function(player)
		openCraftingEvent:FireClient(player)
	end)

	model.Parent = structuresFolder
	CollectionService:AddTag(model, "CraftingTable")
	attachStructureHP(model, top, "Crafting Table", hp or 150, 3)
	return model
end

local function buildCampfire(baseCFrame, hp)
	local camp = Instance.new("Model")
	camp.Name = "PlayerCampfire"

	for s = 1, 8 do
		local a = (s / 8) * math.pi * 2
		local st = Instance.new("Part")
		st.Name = "Stone_" .. s
		st.Anchored = true
		st.Material = Enum.Material.Slate
		st.Color = Color3.fromRGB(78, 80, 86)
		st.Size = Vector3.new(1.1, 0.8, 1.0)
		st.CFrame = baseCFrame * CFrame.new(math.cos(a) * 2.1, 0.35, math.sin(a) * 2.1) * CFrame.Angles(0, a, 0)
		st.Parent = camp
	end

	for i = 1, 3 do
		local log = Instance.new("Part")
		log.Name = "FireLog_" .. i
		log.Shape = Enum.PartType.Cylinder
		log.Anchored = true
		log.CanCollide = false
		log.Material = Enum.Material.Wood
		log.Color = Color3.fromRGB(62, 42, 26)
		log.Size = Vector3.new(3.2, 0.6, 0.6)
		log.CFrame = baseCFrame * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, (i / 3) * math.pi, math.rad(14))
		log.Parent = camp
	end

	local core = Instance.new("Part")
	core.Name = "FlameCore"
	core.Shape = Enum.PartType.Ball
	core.Anchored = true
	core.CanCollide = false
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(255, 138, 42)
	core.Size = Vector3.new(1.7, 1.4, 1.7)
	core.CFrame = baseCFrame * CFrame.new(0, 0.8, 0)
	core.Parent = camp
	camp.PrimaryPart = core

	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 10
	fire.Color = Color3.fromRGB(255, 146, 48)
	fire.SecondaryColor = Color3.fromRGB(255, 72, 24)
	fire.Parent = core

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 152, 66)
	light.Brightness = 2.6
	light.Range = 46
	light.Shadows = true
	light:SetAttribute("BaseBrightness", 2.6)
	light.Parent = core
	CollectionService:AddTag(light, "FlickerLight")

	camp.Parent = structuresFolder
	CollectionService:AddTag(camp, "Campfire")
	attachStructureHP(camp, core, "Campfire", hp or 100, 3.2)
	return camp
end

local function buildWoodFence(baseCFrame, hp)
	local fence = Instance.new("Model")
	fence.Name = "WoodFence"

	local core = Instance.new("Part")
	core.Name = "BarricadeCore"
	core.Anchored = true
	core.CanCollide = true
	core.Material = Enum.Material.WoodPlanks
	core.Color = Color3.fromRGB(92, 62, 36)
	core.Size = Vector3.new(9.5, 5.2, 1.1)
	core.CFrame = baseCFrame * CFrame.new(0, 2.5, 0)
	core.Parent = fence
	fence.PrimaryPart = core

	for i = -3, 3 do
		local post = Instance.new("Part")
		post.Name = "Stake_" .. i
		post.Anchored = true
		post.CanCollide = false
		post.Material = Enum.Material.Wood
		post.Color = Color3.fromRGB(72, 48, 28)
		post.Size = Vector3.new(0.75, 6.2, 0.75)
		post.CFrame = baseCFrame * CFrame.new(i * 1.45, 2.9, 0) * CFrame.Angles(math.rad(-8), 0, 0)
		post.Parent = fence
	end

	for _, yOff in ipairs({ 1.6, 3.6 }) do
		local rail = Instance.new("Part")
		rail.Name = "Rail"
		rail.Anchored = true
		rail.CanCollide = false
		rail.Material = Enum.Material.Wood
		rail.Color = Color3.fromRGB(108, 72, 42)
		rail.Size = Vector3.new(9.8, 0.7, 0.35)
		rail.CFrame = baseCFrame * CFrame.new(0, yOff, 0.58)
		rail.Parent = fence
	end

	fence.Parent = structuresFolder
	CollectionService:AddTag(fence, "WoodFence")
	attachStructureHP(fence, core, "Wood Fence", hp or 120, 4.2)
	return fence
end

local HOUSE_THEMES = {
	WoodHouse = {
		name = "Wood House",
		wallMat = Enum.Material.WoodPlanks,
		wallCol = Color3.fromRGB(110, 74, 42),
		roofMat = Enum.Material.Wood,
		roofCol = Color3.fromRGB(74, 48, 28),
		floorMat = Enum.Material.WoodPlanks,
		floorCol = Color3.fromRGB(92, 62, 36),
	},
	StoneHouse = {
		name = "Stone House",
		wallMat = Enum.Material.Cobblestone,
		wallCol = Color3.fromRGB(104, 108, 114),
		roofMat = Enum.Material.Slate,
		roofCol = Color3.fromRGB(72, 76, 82),
		floorMat = Enum.Material.Concrete,
		floorCol = Color3.fromRGB(88, 90, 94),
	},
	IronHouse = {
		name = "Iron House",
		wallMat = Enum.Material.DiamondPlate,
		wallCol = Color3.fromRGB(66, 72, 82),
		roofMat = Enum.Material.Metal,
		roofCol = Color3.fromRGB(48, 52, 60),
		floorMat = Enum.Material.Metal,
		floorCol = Color3.fromRGB(58, 62, 70),
	},
}

local function buildSurvivalHouse(baseCFrame, buildType, hp)
	local theme = HOUSE_THEMES[buildType] or HOUSE_THEMES.WoodHouse
	local house = Instance.new("Model")
	house.Name = buildType

	local function part(name, size, offset, mat, col, collide)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = (collide ~= false)
		p.Material = mat
		p.Color = col
		p.Size = size
		p.CFrame = baseCFrame * CFrame.new(offset)
		p.Parent = house
		return p
	end

	-- 16x16 enclosed shelter with front doorway facing the builder
	local floor = part("Floor", Vector3.new(16, 1.0, 16), Vector3.new(0, 0.5, 0), theme.floorMat, theme.floorCol, true)
	house.PrimaryPart = floor

	-- Back, Left, Right solid walls (height 10)
	part("BackWall", Vector3.new(16, 10, 1.2), Vector3.new(0, 5.8, -7.4), theme.wallMat, theme.wallCol, true)
	part("LeftWall", Vector3.new(1.2, 10, 16), Vector3.new(-7.4, 5.8, 0), theme.wallMat, theme.wallCol, true)
	part("RightWall", Vector3.new(1.2, 10, 16), Vector3.new(7.4, 5.8, 0), theme.wallMat, theme.wallCol, true)

	-- Front wall split around a 5-stud wide doorway + header
	part("FrontLeft", Vector3.new(5.5, 10, 1.2), Vector3.new(-5.25, 5.8, 7.4), theme.wallMat, theme.wallCol, true)
	part("FrontRight", Vector3.new(5.5, 10, 1.2), Vector3.new(5.25, 5.8, 7.4), theme.wallMat, theme.wallCol, true)
	part("DoorHeader", Vector3.new(5.2, 2.8, 1.2), Vector3.new(0, 9.4, 7.4), theme.wallMat, theme.wallCol, true)

	-- Roof
	local roof = part("Roof", Vector3.new(17.6, 1.1, 17.6), Vector3.new(0, 11.2, 0), theme.roofMat, theme.roofCol, true)

	-- Warm interior hanging lantern
	local bulb = part("InteriorLamp", Vector3.new(0.8, 0.9, 0.8), Vector3.new(0, 9.8, 0), Enum.Material.Neon, Color3.fromRGB(255, 204, 118), false)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 198, 118)
	pl.Brightness = 1.8
	pl.Range = 28
	pl:SetAttribute("BaseBrightness", 1.8)
	pl.Parent = bulb
	CollectionService:AddTag(pl, "FlickerLight")

	house.Parent = structuresFolder
	CollectionService:AddTag(house, "SurvivalHouse")
	attachStructureHP(house, roof, theme.name, hp or 350, 3.5)
	return house
end

local function setupBuilder(tool, info)
	local placing = false
	tool.Activated:Connect(function()
		if placing then
			return
		end
		local character = tool.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not root or not player or character:GetAttribute("Downed") then
			return
		end

		local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if lookFlat.Magnitude < 0.01 then
			lookFlat = Vector3.new(0, 0, -1)
		else
			lookFlat = lookFlat.Unit
		end
		local isHouse = (info.buildType == "WoodHouse" or info.buildType == "StoneHouse" or info.buildType == "IronHouse")
		local dist = isHouse and 14.5 or 7.5
		local targetXZ = root.Position + lookFlat * dist
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		local res = workspace:Raycast(Vector3.new(targetXZ.X, root.Position.Y + 35, targetXZ.Z), Vector3.new(0, -90, 0), params)
		if not res or res.Material == Enum.Material.Water then
			notice(player, "Cannot place " .. info.display .. " here!")
			return
		end

		placing = true
		local placeCF = CFrame.lookAt(res.Position, res.Position + lookFlat)
		if info.buildType == "CraftingTable" then
			buildCraftingTable(placeCF, info.hp)
			notice(player, "Placed Crafting Table (150 HP)! Stand nearby or press E to craft.")
		elseif info.buildType == "Campfire" then
			buildCampfire(placeCF, info.hp)
			notice(player, "Lit a Campfire (100 HP)!")
		elseif isHouse then
			buildSurvivalHouse(placeCF, info.buildType, info.hp)
			notice(player, ("Built %s (%d HP)!"):format(info.display, info.hp or 350))
		else
			buildWoodFence(placeCF, info.hp)
			notice(player, "Placed Wood Fence (120 HP)!")
		end
		tool:Destroy()
	end)
end

local activeMedicineUse = {}

Players.PlayerRemoving:Connect(function(player)
	activeMedicineUse[player] = nil
end)

useMedicineEvent.OnServerEvent:Connect(function(player, action)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local held = char and char:FindFirstChildOfClass("Tool")

	if action == "Cancel" then
		activeMedicineUse[player] = nil
		return
	end

	if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
		activeMedicineUse[player] = nil
		return
	end

	if action == "Start" then
		if not held or held:GetAttribute("Kind") ~= "medicine" then
			return
		end
		local id = held:GetAttribute("WeaponId")
		local info = id and WEAPONS[id]
		if not info then
			return
		end
		if hum.Health >= hum.MaxHealth then
			notice(player, "Health is already full!")
			return
		end
		activeMedicineUse[player] = {
			tool = held,
			info = info,
			startTime = os.clock(),
		}
	elseif action == "Complete" then
		local rec = activeMedicineUse[player]
		if not rec or rec.tool ~= held or not held or held.Parent ~= char then
			activeMedicineUse[player] = nil
			return
		end
		local reqDur = rec.info.useDuration or 1.5
		if os.clock() - rec.startTime < (reqDur - 0.15) then
			return
		end
		activeMedicineUse[player] = nil
		if hum.Health >= hum.MaxHealth then
			notice(player, "Health is already full!")
			return
		end
		local bonus = player:GetAttribute("MedicineBonusHeal") or 0
		local totalHeal = (rec.info.heal or 30) + bonus
		hum.Health = math.min(hum.MaxHealth, hum.Health + totalHeal)
		notice(player, ("Used %s (+%d HP)"):format(rec.info.display, totalHeal))
		classProgressEvent:Fire(player, "HealOrRevive", rec.info.questPts or 2)
		held:Destroy()
	end
end)

local function setupMedicine(tool, info)
	tool:SetAttribute("UseDuration", info.useDuration or 1.5)
	tool:SetAttribute("HealAmount", info.heal or 30)
	tool.Unequipped:Connect(function()
		for p, rec in pairs(activeMedicineUse) do
			if rec.tool == tool then
				activeMedicineUse[p] = nil
			end
		end
	end)
end

local function setupMelee(tool, info, weaponId)
	local lastSwing = 0
	tool.Activated:Connect(function()
		local character = tool.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not root or not player or character:GetAttribute("Downed") then
			return
		end

		local cd = info.cooldown
		if info.canChop then
			cd = cd * (player:GetAttribute("SwingSpeedMult") or 1.0)
		end
		if info.samuraiWeapon and player:GetAttribute("EquippedClass") == "Samurai" then
			cd = cd * (player:GetAttribute("MeleeSwingSpeedMult") or 1.0)
		end
		local now = os.clock()
		if now - lastSwing < math.max(0.18, cd - 0.03) then
			return
		end
		lastSwing = now
		tool:SetAttribute("LastSwingTime", workspace:GetServerTimeNow())

		local hitSomething = false
		local dmg = info.damage or 12
		local didCrit = false
		-- Hunter Lv.3 +10 bonus DMG with their chosen specialty weapon!
		if info.hunterType and player:GetAttribute("EquippedClass") == "Hunter" then
			local chosen = player:GetAttribute("HunterWeapon") or ""
			if chosen == "" then
				chosen = "Spear"
			end
			if info.hunterType == chosen then
				dmg += (player:GetAttribute("HunterWeaponDamageBonus") or 0)
			end
		end
		-- Samurai Lv.3 +15 Katana bonus DMG!
		if info.samuraiWeapon and player:GetAttribute("EquippedClass") == "Samurai" then
			dmg += (player:GetAttribute("SamuraiKatanaBonus") or 0)
		end
		-- Assassin Knife Lv.2/Lv.3 Crit Strike & Lv.3 +10 DMG!
		if info.assassinWeapon and player:GetAttribute("EquippedClass") == "Assassin" then
			dmg += (player:GetAttribute("AssassinKnifeBonus") or 0)
			local critChance = player:GetAttribute("AssassinCritChance") or 0
			local critMult = player:GetAttribute("AssassinCritMult") or 1.0
			if critChance > 0 and math.random() < critChance then
				dmg = math.floor(dmg * critMult + 0.5)
				didCrit = true
			end
		end

		-- 1. Check Zombie hits in front swing arc
		for _, zombie in ipairs(zombieFolder:GetChildren()) do
			local zombieRoot = zombie:FindFirstChild("HumanoidRootPart")
			local zombieHumanoid = zombie:FindFirstChildOfClass("Humanoid")
			if zombieRoot and zombieHumanoid and zombieHumanoid.Health > 0 then
				local offset = zombieRoot.Position - root.Position
				local inFront = offset.Magnitude > 0 and root.CFrame.LookVector:Dot(offset.Unit) > 0.25
				if offset.Magnitude <= info.range and inFront then
					damageZombie(player, zombieHumanoid, dmg, false)
					hitSomething = true
				end
			end
		end
		if didCrit and hitSomething then
			notice(player, ("CRITICAL STRIKE! (%d DMG)"):format(dmg))
		end

		-- 2. Check physical Tree / Rock contact
		if info.canChop or info.canMine then
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { character, zombieFolder }
			local swingCenter = root.CFrame * CFrame.new(0, 0, -4.2)
			local hitParts = workspace:GetPartBoundsInBox(swingCenter, Vector3.new(5.2, 6.0, 6.4), params)
			local hitObj, hitKind = nil, nil
			for _, p in ipairs(hitParts) do
				local obj, kind = findTaggedResource(p)
				if obj then
					hitObj, hitKind = obj, kind
					break
				end
			end
			if hitObj then
				-- Compute exact bark/surface impact point for floating brown HP popups
				local hitPos = nil
				local rParams = RaycastParams.new()
				rParams.FilterType = Enum.RaycastFilterType.Include
				rParams.FilterDescendantsInstances = { hitObj }
				local rayOrigin = root.Position + Vector3.new(0, 0.45, 0)
				local rayRes = workspace:Raycast(rayOrigin, root.CFrame.LookVector * 9.5, rParams)
				if rayRes then
					hitPos = rayRes.Position
				else
					local refPart = hitObj:FindFirstChild("ChopHitbox") or (hitObj:IsA("Model") and (hitObj.PrimaryPart or hitObj:FindFirstChildWhichIsA("BasePart", true))) or hitObj
					if refPart and refPart:IsA("BasePart") then
						local toPlayer = Vector3.new(root.Position.X - refPart.Position.X, 0, root.Position.Z - refPart.Position.Z)
						local dir = (toPlayer.Magnitude > 0.05) and toPlayer.Unit or -root.CFrame.LookVector
						hitPos = Vector3.new(refPart.Position.X, root.Position.Y + 0.4, refPart.Position.Z) + dir * 1.65
					else
						hitPos = root.Position + root.CFrame.LookVector * 3.8 + Vector3.new(0, 0.4, 0)
					end
				end
				if hitResource(player, hitObj, hitKind, info, hitPos) then
					hitSomething = true
				end
			end
		end

		if hitSomething then
			local durability = (tool:GetAttribute("Durability") or 1) - 1
			tool:SetAttribute("Durability", durability)
			if durability <= 0 then
				notice(player, info.display .. " broke!")
				tool:Destroy()
			end
		end
	end)
end

local FLASHLIGHT_MAX_BATTERY = 300 -- 5 minutes (300 seconds) of continuous use

local function setupFlashlightTool(tool, handle)
	local lens = Instance.new("Part")
	lens.Name = "Lens"
	lens.Shape = Enum.PartType.Cylinder
	lens.Size = Vector3.new(0.06, 0.42, 0.42)
	lens.Color = Color3.fromRGB(186, 206, 224)
	lens.Material = Enum.Material.Glass
	lens.CanCollide = false
	lens.CanTouch = false
	lens.CanQuery = false
	lens.Massless = true
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.83) * CFrame.Angles(0, math.rad(90), 0)
	lens.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = lens
	weld.Parent = lens

	-- Place SpotLight ahead of the lens on unrotated handle so beam shines straight forward & never lights player's body
	local beamAtt = Instance.new("Attachment")
	beamAtt.Name = "BeamOrigin"
	beamAtt.Position = Vector3.new(0, 0, -1.12)
	beamAtt.Parent = handle

	local spot = Instance.new("SpotLight")
	spot.Name = "FlashlightBeam"
	spot.Face = Enum.NormalId.Front
	spot.Angle = 48
	spot.Range = 95
	spot.Brightness = 4.2
	spot.Color = Color3.fromRGB(255, 246, 224)
	spot.Shadows = true
	spot.Enabled = false
	spot.Parent = beamAtt

	tool:SetAttribute("FlashlightOn", false)
	tool:SetAttribute("Battery", FLASHLIGHT_MAX_BATTERY)
	tool:SetAttribute("MaxBattery", FLASHLIGHT_MAX_BATTERY)
	tool:SetAttribute("Durability", 100)
	tool:SetAttribute("MaxDurability", 100)

	local function applyVisualState(isOn)
		spot.Enabled = isOn
		if isOn then
			spot.Brightness = 4.2
			lens.Material = Enum.Material.Neon
			lens.Color = Color3.fromRGB(255, 245, 200)
		else
			lens.Material = Enum.Material.Glass
			lens.Color = Color3.fromRGB(186, 206, 224)
		end
		tool:SetAttribute("FlashlightOn", isOn)
	end

	-- Left-Click (PC) or Tap Screen (Mobile) toggles Flashlight ON / OFF
	tool.Activated:Connect(function()
		local char = tool.Parent
		local player = char and Players:GetPlayerFromCharacter(char)
		if char and char:GetAttribute("Downed") then
			return
		end
		local currentlyOn = (tool:GetAttribute("FlashlightOn") == true)
		if not currentlyOn then
			local bat = tool:GetAttribute("Battery") or 0
			if bat <= 0 then
				applyVisualState(false)
				if player then
					notice(player, "Flashlight battery is dead!")
				end
				return
			end
			applyVisualState(true)
		else
			applyVisualState(false)
		end
	end)

	-- Auto-turn OFF when put away so battery never drains inside backpack
	tool.Unequipped:Connect(function()
		if tool:GetAttribute("FlashlightOn") == true then
			applyVisualState(false)
		end
	end)

	-- 5-minute (300s) Battery drain loop (only while equipped & switched ON)
	task.spawn(function()
		local warnedLow = false
		while tool:IsDescendantOf(game) do
			task.wait(0.5)
			if not tool:IsDescendantOf(game) then
				break
			end
			if tool:GetAttribute("FlashlightOn") == true then
				local char = tool.Parent
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
					applyVisualState(false)
				else
					local maxBat = tool:GetAttribute("MaxBattery") or FLASHLIGHT_MAX_BATTERY
					local bat = math.max(0, (tool:GetAttribute("Battery") or 0) - 0.5)
					tool:SetAttribute("Battery", bat)
					tool:SetAttribute("Durability", math.ceil((bat / math.max(1, maxBat)) * 100))
					local plr = Players:GetPlayerFromCharacter(char)
					if bat <= 0 then
						applyVisualState(false)
						if plr then
							notice(plr, "Flashlight battery depleted!")
						end
					elseif bat <= 30 then
						-- Horror low-battery flicker during final 30 seconds
						spot.Brightness = (math.random() < 0.35) and 2.1 or 4.0
						if not warnedLow and plr then
							warnedLow = true
							notice(plr, "Flashlight battery low (10% left)!")
						end
					else
						warnedLow = false
						spot.Brightness = 4.2
					end
				end
			end
		end
	end)
end

local function setupTorchTool(tool, handle, info)
	local tip = Instance.new("Part")
	tip.Name = "FlameTip"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.new(0.55, 0.55, 0.55)
	tip.Color = Color3.fromRGB(255, 148, 42)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = handle.CFrame * CFrame.new(0, 1.45, 0)
	tip.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = tip
	weld.Parent = tip

	local fire = Instance.new("Fire")
	fire.Size = 2.4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 150, 48)
	fire.SecondaryColor = Color3.fromRGB(255, 76, 24)
	fire.Parent = tip

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 162, 74)
	light.Brightness = 1.9
	light.Range = 30
	light.Shadows = true
	light:SetAttribute("BaseBrightness", 1.9)
	light.Parent = tip
	CollectionService:AddTag(light, "FlickerLight")

	tool:SetAttribute("Durability", info.durability)
	tool:SetAttribute("MaxDurability", info.durability)
	setupMelee(tool, info, "Torch")
end

local weaponVisualCache = {} -- [assetId] = Instance or false

local function ensureArchivable(inst)
	pcall(function()
		inst.Archivable = true
	end)
	for _, d in ipairs(inst:GetDescendants()) do
		pcall(function()
			d.Archivable = true
		end)
	end
end

local function stripScriptsAndPrepVisual(inst)
	ensureArchivable(inst)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	if inst:IsA("BasePart") then
		inst.Anchored = false
		inst.CanCollide = false
		inst.CanTouch = false
		inst.CanQuery = false
		inst.Massless = true
	end
end

local function fetchWeaponVisualTemplate(assetId)
	if weaponVisualCache[assetId] ~= nil then
		return weaponVisualCache[assetId] or nil
	end
	-- 1. Check pre-imported Studio folder ServerStorage.CustomModels.Weapons
	local cm = ServerStorage:FindFirstChild("CustomModels")
	local wFolder = cm and cm:FindFirstChild("Weapons")
	local localAsset = wFolder and wFolder:FindFirstChild(tostring(assetId))
	if localAsset then
		ensureArchivable(localAsset)
		local copy = localAsset:Clone()
		if copy then
			stripScriptsAndPrepVisual(copy)
			weaponVisualCache[assetId] = copy
			return copy
		end
	end
	-- 2. Fallback: Load via InsertService:LoadAsset(assetId) — keep ALL non-script children so ungrouped multi-part weapons never lose parts!
	local ok, container = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if ok and container then
		ensureArchivable(container)
		local kids = {}
		for _, ch in ipairs(container:GetChildren()) do
			if not ch:IsA("LuaSourceContainer") then
				table.insert(kids, ch)
			end
		end
		local picked = nil
		if #kids == 1 then
			picked = kids[1]
			picked.Parent = nil
		elseif #kids > 1 then
			picked = Instance.new("Model")
			picked.Name = "Asset_" .. tostring(assetId)
			for _, ch in ipairs(kids) do
				ch.Parent = picked
			end
		end
		container:Destroy()
		if picked then
			stripScriptsAndPrepVisual(picked)
			weaponVisualCache[assetId] = picked
			return picked
		end
	end
	weaponVisualCache[assetId] = false
	return nil
end

local function computePartsLocalAABB(parts, cfMap)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, vp in ipairs(parts) do
		local cf = cfMap[vp]
		local sz = vp.Size
		local hx = (math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z) * 0.5
		local hy = (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) * 0.5
		local hz = (math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) * 0.5
		local p = cf.Position
		if p.X - hx < minX then minX = p.X - hx end
		if p.X + hx > maxX then maxX = p.X + hx end
		if p.Y - hy < minY then minY = p.Y - hy end
		if p.Y + hy > maxY then maxY = p.Y + hy end
		if p.Z - hz < minZ then minZ = p.Z - hz end
		if p.Z + hz > maxZ then maxZ = p.Z + hz end
	end
	return minX, maxX, minY, maxY, minZ, maxZ
end

local function getMeleeGripCategory(weaponId)
	if weaponId == "WoodSword" or weaponId == "StoneSword" or weaponId == "IronSword" or weaponId == "HunterSword" or weaponId == "HunterBlade" or weaponId == "Katana" then
		return "sword", 0.13
	elseif weaponId == "AssassinKnife" then
		return "knife", 0.18
	elseif weaponId == "WoodAxe" or weaponId == "StoneAxe" or weaponId == "IronAxe" then
		return "axe", 0.20
	elseif weaponId == "WoodPickaxe" or weaponId == "Pickaxe" or weaponId == "IronPickaxe" then
		return "pickaxe", 0.20
	elseif weaponId == "Spear" or weaponId == "StoneSpear" then
		return "spear", 0.35
	end
	return "melee", 0.20
end

local function attachCustomWeaponVisual(tool, handle, modelIds, weaponId, info)
	if not modelIds or #modelIds == 0 then
		return false
	end
	local startIdx = math.random(1, #modelIds)
	local template = nil
	for offset = 0, #modelIds - 1 do
		local id = modelIds[((startIdx - 1 + offset) % #modelIds) + 1]
		template = fetchWeaponVisualTemplate(id)
		if template then
			break
		end
	end
	if not template then
		return false
	end

	ensureArchivable(template)
	local visual = template:Clone()
	if not visual then
		return false
	end

	local visualParts = {}
	local visibleParts = {}
	if visual:IsA("BasePart") then
		table.insert(visualParts, visual)
		if visual.Transparency < 0.95 then
			table.insert(visibleParts, visual)
		end
	else
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(visualParts, d)
				if d.Transparency < 0.95 then
					table.insert(visibleParts, d)
				end
			end
		end
	end
	-- Must have at least 1 genuinely visible part — otherwise fall back cleanly to procedural model (never a bare Handle box!)
	if #visibleParts == 0 then
		visual:Destroy()
		return false
	end

	-- CRITICAL: Snapshot EVERY part's original world CFrame BEFORE destroying old joints or moving ANY part!
	local origCFs = {}
	for _, vp in ipairs(visualParts) do
		origCFs[vp] = vp.CFrame
	end
	-- Remove pre-existing Weld/Motor6D/WeldConstraint so moving one part can NEVER yank or corrupt sibling parts!
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end

	local rootPart = visual:FindFirstChild("Handle", true) or visibleParts[1]
	local refCF = origCFs[rootPart]

	local relCFs = {}
	for _, vp in ipairs(visualParts) do
		relCFs[vp] = refCF:ToObjectSpace(origCFs[vp])
	end

	local finalRelCFs = {}
	local isMelee = (info and info.kind == "melee")
	if isMelee then
		local cat, gripFrac = getMeleeGripCategory(weaponId)
		-- 1. Align longest principal axis to vertical +Y (blade/head UP, hilt/handle DOWN)
		local alignRot = CFrame.new()
		local function applyRot(rot)
			local mapped = {}
			for _, vp in ipairs(visualParts) do
				mapped[vp] = rot * relCFs[vp]
			end
			return mapped
		end

		local aligned = applyRot(alignRot)
		local minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
		local extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ

		if extX > extY * 1.15 and extX >= extZ then
			alignRot = CFrame.Angles(0, 0, math.rad(90))
			aligned = applyRot(alignRot)
			minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
			extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ
		elseif extZ > extY * 1.15 and extZ >= extX then
			alignRot = CFrame.Angles(math.rad(90), 0, 0)
			aligned = applyRot(alignRot)
			minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
			extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ
		end

		-- 2. Verify hilt is at -Y (bottom) and blade/axe head is at +Y (top) using multi-part names/geometry
		if #visibleParts >= 2 then
			local bladeSum, bladeN = 0, 0
			local hiltSum, hiltN = 0, 0
			local totalH = math.max(0.1, maxY - minY)
			for _, vp in ipairs(visibleParts) do
				local low = string.lower(vp.Name)
				local py = aligned[vp].Position.Y
				local cf = aligned[vp]
				local hy = math.abs(cf.RightVector.Y) * vp.Size.X + math.abs(cf.UpVector.Y) * vp.Size.Y + math.abs(cf.LookVector.Y) * vp.Size.Z
				if string.find(low, "blade") or string.find(low, "tip") or string.find(low, "edge") or string.find(low, "axe") or string.find(low, "pick") or string.find(low, "head") or string.find(low, "spike") or string.find(low, "spear") then
					bladeSum += py
					bladeN += 1
				elseif hy < totalH * 0.55 and (string.find(low, "grip") or string.find(low, "hilt") or string.find(low, "pommel") or string.find(low, "tsuka") or string.find(low, "handle")) then
					hiltSum += py
					hiltN += 1
				end
			end
			local needFlip = false
			if bladeN > 0 and hiltN > 0 and (bladeSum / bladeN) < (hiltSum / hiltN) then
				needFlip = true
			elseif (cat == "axe" or cat == "pickaxe") and bladeN == 0 then
				-- Axe/pickaxe heavy head is much wider horizontally than the narrow shaft bottom
				local midY = (minY + maxY) * 0.5
				local topW, botW = 0, 0
				for _, vp in ipairs(visibleParts) do
					local cf = aligned[vp]
					local wx = math.abs(cf.RightVector.X) * vp.Size.X + math.abs(cf.UpVector.X) * vp.Size.Y + math.abs(cf.LookVector.X) * vp.Size.Z
					local wz = math.abs(cf.RightVector.Z) * vp.Size.X + math.abs(cf.UpVector.Z) * vp.Size.Y + math.abs(cf.LookVector.Z) * vp.Size.Z
					local hw = math.max(wx, wz)
					if cf.Position.Y >= midY then
						if hw > topW then topW = hw end
					else
						if hw > botW then botW = hw end
					end
				end
				if botW > topW * 1.35 then
					needFlip = true
				end
			end
			if needFlip then
				alignRot = CFrame.Angles(0, 0, math.pi) * alignRot
				aligned = applyRot(alignRot)
				minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
				extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ
			end
		end

		-- 3. Ensure blade / axe head faces forward (-Z) rather than sideways (+X/-X) or backward (+Z)
		if (cat == "axe" or cat == "pickaxe" or cat == "sword" or cat == "knife") and extX > extZ * 1.25 then
			alignRot = CFrame.Angles(0, math.rad(90), 0) * alignRot
			aligned = applyRot(alignRot)
			minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
			extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ
		end
		if cat == "axe" and #visibleParts >= 2 then
			local midY = (minY + maxY) * 0.5
			local topZ, topN, botZ, botN = 0, 0, 0, 0
			for _, vp in ipairs(visibleParts) do
				local p = aligned[vp].Position
				if p.Y >= midY then
					topZ += p.Z
					topN += 1
				else
					botZ += p.Z
					botN += 1
				end
			end
			if topN > 0 and botN > 0 and (topZ / topN) > (botZ / botN) + 0.12 then
				alignRot = CFrame.Angles(0, math.pi, 0) * alignRot
				aligned = applyRot(alignRot)
				minX, maxX, minY, maxY, minZ, maxZ = computePartsLocalAABB(visibleParts, aligned)
				extX, extY, extZ = maxX - minX, maxY - minY, maxZ - minZ
			end
		end

		-- 4. Compute exact HILT / HANDLE grip position so the hand ALWAYS grabs the handle (NEVER the middle of the blade!)
		local totalH = math.max(0.2, maxY - minY)
		local gripX = (minX + maxX) * 0.5
		local gripZ = (minZ + maxZ) * 0.5
		local gripY = minY + totalH * gripFrac

		-- For multi-part models, refine grip center from dedicated grip/hilt part or lower shaft
		if #visibleParts >= 2 then
			local bestGripPart = nil
			for _, vp in ipairs(visibleParts) do
				local low = string.lower(vp.Name)
				local cf = aligned[vp]
				local hy = math.abs(cf.RightVector.Y) * vp.Size.X + math.abs(cf.UpVector.Y) * vp.Size.Y + math.abs(cf.LookVector.Y) * vp.Size.Z
				if hy < totalH * 0.45 and cf.Position.Y <= minY + totalH * 0.42 then
					if string.find(low, "grip") or string.find(low, "hilt") or string.find(low, "tsuka") or string.find(low, "handle") then
						bestGripPart = vp
						break
					end
				end
			end
			if bestGripPart then
				local p = aligned[bestGripPart].Position
				gripX = p.X
				gripY = math.clamp(p.Y, minY + totalH * 0.06, minY + totalH * 0.34)
				gripZ = p.Z
			elseif cat == "axe" or cat == "pickaxe" then
				-- Center horizontally on the lower shaft rather than the protruding axe/pick head
				local sx, sz, sn = 0, 0, 0
				for _, vp in ipairs(visibleParts) do
					local p = aligned[vp].Position
					if p.Y <= minY + totalH * 0.45 then
						sx += p.X
						sz += p.Z
						sn += 1
					end
				end
				if sn > 0 then
					gripX = sx / sn
					gripZ = sz / sn
				end
			end
		end

		local shiftCF = CFrame.new(-gripX, -gripY, -gripZ)
		for _, vp in ipairs(visualParts) do
			finalRelCFs[vp] = shiftCF * aligned[vp]
		end
		tool.Grip = CFrame.new(0, 0, 0)
	else
		-- Guns / Medicine: preserve author's Tool.Grip when present
		if visual:IsA("Tool") then
			tool.Grip = visual.Grip
		end
		for _, vp in ipairs(visualParts) do
			finalRelCFs[vp] = relCFs[vp]
		end
	end

	local holder = Instance.new("Model")
	holder.Name = "CustomVisual"
	holder.Parent = tool

	for _, vp in ipairs(visualParts) do
		vp.Name = (vp == rootPart) and "VisualRoot" or vp.Name
		vp.CFrame = handle.CFrame * finalRelCFs[vp]
		vp.Anchored = false
		vp.CanCollide = false
		vp.CanTouch = false
		vp.CanQuery = false
		vp.Massless = true
		vp.Parent = holder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = vp
		weld.Parent = vp
	end
	visual:Destroy()

	-- Hide the fallback box handle so only the custom 3D model is visible
	handle.Size = Vector3.new(0.45, 0.45, 0.45)
	handle.Transparency = 1
	return true
end

local function buildProceduralWeaponVisual(tool, handle, id, info)
	local holder = Instance.new("Model")
	holder.Name = "ProceduralVisual"
	holder.Parent = tool

	local function wPart(name, size, relCF, color, mat, classOrShape)
		local p
		if classOrShape == "WedgePart" then
			p = Instance.new("WedgePart")
		else
			p = Instance.new("Part")
			if classOrShape then
				p.Shape = classOrShape
			end
		end
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = handle.CFrame * relCF
		p.Parent = holder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	local woodDark = Color3.fromRGB(92, 58, 30)
	local woodMid = Color3.fromRGB(128, 84, 44)
	local leather = Color3.fromRGB(58, 36, 22)
	local ironDark = Color3.fromRGB(62, 66, 74)
	local steelBright = Color3.fromRGB(196, 204, 216)
	local goldAccent = Color3.fromRGB(214, 174, 62)

	-- 1. SWORDS (WoodSword, StoneSword, IronSword, HunterSword)
	if id == "WoodSword" or id == "StoneSword" or id == "IronSword" or id == "HunterSword" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -1.35, 0)
		local bladeCol = (id == "WoodSword") and Color3.fromRGB(152, 108, 60)
			or (id == "StoneSword") and Color3.fromRGB(134, 138, 146)
			or (id == "HunterSword") and Color3.fromRGB(186, 194, 206)
			or steelBright
		local bladeMat = (id == "WoodSword") and Enum.Material.Wood
			or (id == "StoneSword") and Enum.Material.Slate
			or Enum.Material.Metal
		local guardCol = (id == "WoodSword") and woodDark
			or (id == "HunterSword") and goldAccent
			or ironDark
		local bladeLen = (id == "IronSword" or id == "HunterSword") and 2.85 or 2.45

		wPart("Pommel", Vector3.new(0.32, 0.24, 0.32), CFrame.new(0, -1.85, 0), guardCol, Enum.Material.Metal, Enum.PartType.Ball)
		wPart("Grip", Vector3.new(0.20, 0.92, 0.24), CFrame.new(0, -1.32, 0), leather, Enum.Material.Fabric)
		wPart("Crossguard", Vector3.new(0.28, 0.18, 1.08), CFrame.new(0, -0.80, 0), guardCol, Enum.Material.Metal)
		wPart("BladeCore", Vector3.new(0.11, bladeLen, 0.36), CFrame.new(0, -0.72 + bladeLen * 0.5, 0), bladeCol, bladeMat)
		wPart("BladeFuller", Vector3.new(0.14, bladeLen * 0.72, 0.10), CFrame.new(0, -0.72 + bladeLen * 0.42, 0), guardCol, Enum.Material.Metal)
		wPart("BladeTip", Vector3.new(0.11, 0.56, 0.36), CFrame.new(0, -0.72 + bladeLen + 0.28, 0), bladeCol, bladeMat, "WedgePart")

	-- 2. SAMURAI KATANA
	elseif id == "Katana" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -1.55, 0)
		wPart("Kashira", Vector3.new(0.22, 0.16, 0.26), CFrame.new(0, -2.18, 0), goldAccent, Enum.Material.Metal)
		wPart("Tsuka", Vector3.new(0.18, 1.16, 0.24), CFrame.new(0, -1.55, 0), Color3.fromRGB(36, 22, 32), Enum.Material.Fabric)
		for i = 0, 3 do
			wPart("Wrap_" .. i, Vector3.new(0.20, 0.08, 0.26), CFrame.new(0, -1.92 + i * 0.24, 0), Color3.fromRGB(168, 30, 38), Enum.Material.Fabric)
		end
		wPart("Tsuba", Vector3.new(0.56, 0.10, 0.56), CFrame.new(0, -0.92, 0), goldAccent, Enum.Material.Metal)
		wPart("KatanaSpine", Vector3.new(0.08, 3.35, 0.14), CFrame.new(0, 0.78, 0.06), Color3.fromRGB(130, 138, 152), Enum.Material.Metal)
		wPart("KatanaEdge", Vector3.new(0.05, 3.40, 0.14), CFrame.new(0, 0.80, -0.08), Color3.fromRGB(232, 238, 246), Enum.Material.Metal)
		wPart("Kissaki", Vector3.new(0.07, 0.54, 0.26), CFrame.new(0, 2.74, -0.01), Color3.fromRGB(232, 238, 246), Enum.Material.Metal, "WedgePart")

	-- 3. ASSASSIN KNIFE
	elseif id == "AssassinKnife" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.58, 0)
		wPart("PommelRing", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, -1.04, 0), ironDark, Enum.Material.Metal, Enum.PartType.Ball)
		wPart("Grip", Vector3.new(0.16, 0.66, 0.22), CFrame.new(0, -0.64, 0), Color3.fromRGB(26, 24, 30), Enum.Material.Fabric)
		wPart("Guard", Vector3.new(0.22, 0.12, 0.56), CFrame.new(0, -0.28, 0), Color3.fromRGB(142, 26, 36), Enum.Material.Metal)
		wPart("DaggerBlade", Vector3.new(0.08, 1.12, 0.26), CFrame.new(0, 0.32, 0), Color3.fromRGB(178, 186, 198), Enum.Material.Metal)
		wPart("CrimsonVein", Vector3.new(0.10, 0.85, 0.07), CFrame.new(0, 0.26, 0), Color3.fromRGB(185, 22, 34), Enum.Material.Neon)
		wPart("DaggerTip", Vector3.new(0.08, 0.44, 0.26), CFrame.new(0, 1.10, 0), Color3.fromRGB(196, 204, 218), Enum.Material.Metal, "WedgePart")

	-- 4. HUNTER HEAVY BLADE
	elseif id == "HunterBlade" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -1.55, 0)
		wPart("Pommel", Vector3.new(0.30, 0.28, 0.34), CFrame.new(0, -2.18, 0), ironDark, Enum.Material.Metal)
		wPart("Grip", Vector3.new(0.22, 1.15, 0.26), CFrame.new(0, -1.52, 0), leather, Enum.Material.Fabric)
		wPart("Guard", Vector3.new(0.32, 0.24, 1.16), CFrame.new(0, -0.88, 0), ironDark, Enum.Material.Metal)
		wPart("HeavyBlade", Vector3.new(0.13, 3.10, 0.56), CFrame.new(0, 0.72, -0.04), Color3.fromRGB(96, 102, 114), Enum.Material.Metal)
		wPart("CleaverEdge", Vector3.new(0.07, 3.12, 0.18), CFrame.new(0, 0.72, -0.34), Color3.fromRGB(196, 202, 212), Enum.Material.Metal)
		wPart("BladeTip", Vector3.new(0.13, 0.68, 0.64), CFrame.new(0, 2.60, -0.06), Color3.fromRGB(116, 122, 134), Enum.Material.Metal, "WedgePart")

	-- 5. AXES (WoodAxe, StoneAxe, IronAxe)
	elseif id == "WoodAxe" or id == "StoneAxe" or id == "IronAxe" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.95, 0)
		local headCol = (id == "WoodAxe") and Color3.fromRGB(142, 98, 52)
			or (id == "StoneAxe") and Color3.fromRGB(124, 126, 134)
			or Color3.fromRGB(168, 176, 188)
		local headMat = (id == "WoodAxe") and Enum.Material.Wood
			or (id == "StoneAxe") and Enum.Material.Slate
			or Enum.Material.Metal
		wPart("Shaft", Vector3.new(0.22, 3.15, 0.24), CFrame.new(0, 0, 0), woodMid, Enum.Material.Wood)
		wPart("GripWrap", Vector3.new(0.26, 0.85, 0.28), CFrame.new(0, -0.95, 0), leather, Enum.Material.Fabric)
		wPart("Collar", Vector3.new(0.32, 0.42, 0.34), CFrame.new(0, 1.18, 0), ironDark, Enum.Material.Metal)
		wPart("AxeNeck", Vector3.new(0.24, 0.68, 0.48), CFrame.new(0, 1.18, -0.30), headCol, headMat)
		wPart("AxeBit", Vector3.new(0.14, 1.06, 0.56), CFrame.new(0, 1.18, -0.66) * CFrame.Angles(math.rad(90), 0, 0), headCol, headMat, "WedgePart")
		wPart("AxePoll", Vector3.new(0.26, 0.52, 0.28), CFrame.new(0, 1.18, 0.22), headCol, headMat)

	-- 6. PICKAXES (WoodPickaxe, Pickaxe, IronPickaxe)
	elseif id == "WoodPickaxe" or id == "Pickaxe" or id == "IronPickaxe" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.95, 0)
		local headCol = (id == "WoodPickaxe") and Color3.fromRGB(142, 98, 52)
			or (id == "Pickaxe") and Color3.fromRGB(118, 124, 136)
			or Color3.fromRGB(172, 180, 194)
		local headMat = (id == "WoodPickaxe") and Enum.Material.Wood
			or (id == "Pickaxe") and Enum.Material.Slate
			or Enum.Material.Metal
		wPart("Shaft", Vector3.new(0.22, 3.15, 0.22), CFrame.new(0, 0, 0), woodMid, Enum.Material.Wood)
		wPart("GripWrap", Vector3.new(0.26, 0.85, 0.26), CFrame.new(0, -0.95, 0), leather, Enum.Material.Fabric)
		wPart("HeadHub", Vector3.new(0.36, 0.38, 0.52), CFrame.new(0, 1.32, 0), headCol, headMat)
		wPart("FrontSpike", Vector3.new(0.22, 0.32, 0.92), CFrame.new(0, 1.20, -0.64) * CFrame.Angles(math.rad(-14), 0, 0), headCol, headMat, "WedgePart")
		wPart("BackSpike", Vector3.new(0.22, 0.32, 0.88), CFrame.new(0, 1.20, 0.62) * CFrame.Angles(math.rad(-14), math.rad(180), 0), headCol, headMat, "WedgePart")

	-- 7. SPEARS (Spear, StoneSpear)
	elseif id == "Spear" or id == "StoneSpear" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.55, 0)
		local tipCol = (id == "StoneSpear") and Color3.fromRGB(148, 152, 162) or Color3.fromRGB(184, 146, 92)
		local tipMat = (id == "StoneSpear") and Enum.Material.Slate or Enum.Material.Wood
		wPart("LongShaft", Vector3.new(0.19, 5.2, 0.19), CFrame.new(0, -0.2, 0), woodMid, Enum.Material.Wood)
		wPart("GripLeather", Vector3.new(0.24, 0.95, 0.24), CFrame.new(0, -0.55, 0), leather, Enum.Material.Fabric)
		wPart("Binding", Vector3.new(0.28, 0.32, 0.28), CFrame.new(0, 2.38, 0), leather, Enum.Material.Fabric)
		wPart("SpearBase", Vector3.new(0.14, 0.45, 0.34), CFrame.new(0, 2.72, 0), tipCol, tipMat)
		wPart("SpearPoint", Vector3.new(0.14, 0.95, 0.34), CFrame.new(0, 3.42, 0), tipCol, tipMat, "WedgePart")

	-- 8. WOOD CLUB
	elseif id == "Club" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -1.05, 0)
		wPart("ClubHandle", Vector3.new(0.24, 1.35, 0.24), CFrame.new(0, -0.82, 0), woodDark, Enum.Material.Wood)
		wPart("ClubWrap", Vector3.new(0.28, 0.65, 0.28), CFrame.new(0, -1.05, 0), leather, Enum.Material.Fabric)
		wPart("ClubHead", Vector3.new(0.48, 1.55, 0.48), CFrame.new(0, 0.58, 0), woodMid, Enum.Material.Wood)
		wPart("IronBand", Vector3.new(0.52, 0.18, 0.52), CFrame.new(0, 0.96, 0), ironDark, Enum.Material.Metal)
		wPart("IronStudF", Vector3.new(0.14, 0.14, 0.62), CFrame.new(0, 0.96, 0), steelBright, Enum.Material.Metal)
		wPart("IronStudS", Vector3.new(0.62, 0.14, 0.14), CFrame.new(0, 0.96, 0), steelBright, Enum.Material.Metal)

	-- 9. PISTOL
	elseif id == "Pistol" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.22, 0.32)
		wPart("Grip", Vector3.new(0.24, 0.72, 0.32), CFrame.new(0, -0.24, 0.34) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(40, 36, 34), Enum.Material.SmoothPlastic)
		wPart("TriggerGuard", Vector3.new(0.14, 0.22, 0.32), CFrame.new(0, -0.06, 0.04), ironDark, Enum.Material.Metal)
		wPart("Frame", Vector3.new(0.26, 0.22, 1.18), CFrame.new(0, 0.12, -0.08), Color3.fromRGB(46, 48, 54), Enum.Material.Metal)
		wPart("Slide", Vector3.new(0.28, 0.24, 1.24), CFrame.new(0, 0.28, -0.10), Color3.fromRGB(30, 32, 36), Enum.Material.Metal)
		wPart("Barrel", Vector3.new(0.14, 0.14, 0.22), CFrame.new(0, 0.26, -0.76), Color3.fromRGB(20, 20, 22), Enum.Material.Metal)
		wPart("FrontSight", Vector3.new(0.06, 0.08, 0.08), CFrame.new(0, 0.42, -0.64), Color3.fromRGB(230, 230, 230), Enum.Material.Neon)

	-- 10. SHOTGUN
	elseif id == "Shotgun" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, -0.14, 0.65)
		wPart("Stock", Vector3.new(0.28, 0.46, 1.12), CFrame.new(0, -0.10, 1.12) * CFrame.Angles(math.rad(10), 0, 0), woodDark, Enum.Material.Wood)
		wPart("Receiver", Vector3.new(0.30, 0.38, 0.88), CFrame.new(0, 0.12, 0.18), Color3.fromRGB(40, 42, 46), Enum.Material.Metal)
		wPart("Barrel", Vector3.new(0.16, 0.16, 1.95), CFrame.new(0, 0.24, -1.16), Color3.fromRGB(32, 34, 38), Enum.Material.Metal)
		wPart("MagTube", Vector3.new(0.14, 0.14, 1.65), CFrame.new(0, 0.07, -1.02), Color3.fromRGB(50, 52, 58), Enum.Material.Metal)
		wPart("PumpGrip", Vector3.new(0.26, 0.24, 0.72), CFrame.new(0, 0.04, -0.92), woodMid, Enum.Material.Wood)
		wPart("BeadSight", Vector3.new(0.06, 0.07, 0.07), CFrame.new(0, 0.35, -2.06), Color3.fromRGB(255, 198, 72), Enum.Material.Neon)

	-- 11. BANDAGE
	elseif id == "Bandage" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, 0, 0)
		wPart("Roll", Vector3.new(0.74, 0.42, 0.42), CFrame.new(0, 0, 0), Color3.fromRGB(242, 240, 234), Enum.Material.Fabric, Enum.PartType.Cylinder)
		wPart("ClothTail", Vector3.new(0.58, 0.08, 0.46), CFrame.new(0, -0.16, -0.26), Color3.fromRGB(234, 230, 222), Enum.Material.Fabric)
		wPart("CrossH", Vector3.new(0.28, 0.08, 0.06), CFrame.new(0, 0.02, -0.22), Color3.fromRGB(214, 38, 42), Enum.Material.SmoothPlastic)
		wPart("CrossV", Vector3.new(0.08, 0.28, 0.06), CFrame.new(0, 0.02, -0.22), Color3.fromRGB(214, 38, 42), Enum.Material.SmoothPlastic)

	-- 12. MEDKIT
	elseif id == "Medkit" then
		handle.Transparency = 1
		tool.Grip = CFrame.new(0, 0.18, 0)
		wPart("CaseBody", Vector3.new(1.36, 0.86, 0.56), CFrame.new(0, 0, 0), Color3.fromRGB(212, 36, 42), Enum.Material.SmoothPlastic)
		wPart("TrimBand", Vector3.new(1.40, 0.12, 0.60), CFrame.new(0, 0.06, 0), Color3.fromRGB(244, 244, 244), Enum.Material.SmoothPlastic)
		wPart("TopHandle", Vector3.new(0.54, 0.18, 0.14), CFrame.new(0, 0.52, 0), Color3.fromRGB(238, 238, 240), Enum.Material.Plastic)
		wPart("LatchL", Vector3.new(0.16, 0.18, 0.62), CFrame.new(-0.42, 0.08, 0), ironDark, Enum.Material.Metal)
		wPart("LatchR", Vector3.new(0.16, 0.18, 0.62), CFrame.new(0.42, 0.08, 0), ironDark, Enum.Material.Metal)
		for _, zSide in ipairs({ -0.30, 0.30 }) do
			wPart("CrossH", Vector3.new(0.42, 0.14, 0.04), CFrame.new(0, -0.08, zSide), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
			wPart("CrossV", Vector3.new(0.14, 0.42, 0.04), CFrame.new(0, -0.08, zSide), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
		end

	-- 13. TACTICAL METAL FLASHLIGHT HOUSING (matches ground FlashlightPickup 100%, handle orientation preserved!)
	elseif id == "Flashlight" then
		handle.Transparency = 1
		wPart("BodyBarrel", Vector3.new(1.18, 0.32, 0.32), CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(54, 58, 66), Enum.Material.Metal, Enum.PartType.Cylinder)
		wPart("KnurledGrip", Vector3.new(0.68, 0.35, 0.35), CFrame.new(0, 0, 0.14) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 30, 36), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
		wPart("AccentRing", Vector3.new(0.08, 0.36, 0.36), CFrame.new(0, 0, -0.34) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(196, 148, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
		wPart("HeadFlare", Vector3.new(0.18, 0.44, 0.44), CFrame.new(0, 0, -0.48) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, Enum.PartType.Cylinder)
		wPart("HeadBezel", Vector3.new(0.28, 0.54, 0.54), CFrame.new(0, 0, -0.68) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(32, 36, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
		local cup = wPart("ReflectorCup", Vector3.new(0.08, 0.44, 0.44), CFrame.new(0, 0, -0.78) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(218, 224, 232), Enum.Material.Metal, Enum.PartType.Cylinder)
		cup.Reflectance = 0.45
		wPart("TailCap", Vector3.new(0.18, 0.37, 0.37), CFrame.new(0, 0, 0.62) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 32, 38), Enum.Material.Metal, Enum.PartType.Cylinder)
		wPart("PowerSwitch", Vector3.new(0.12, 0.10, 0.22), CFrame.new(0, 0.19, -0.20), Color3.fromRGB(212, 54, 48), Enum.Material.SmoothPlastic)

	-- 14. TORCH DETAILS (wrapped grip + iron fire cage around handle)
	elseif id == "Torch" then
		tool.Grip = CFrame.new(0, -0.65, 0)
		wPart("TorchGrip", Vector3.new(0.34, 0.75, 0.34), CFrame.new(0, -0.65, 0), leather, Enum.Material.Fabric)
		wPart("FireCage", Vector3.new(0.46, 0.28, 0.46), CFrame.new(0, 1.18, 0), ironDark, Enum.Material.Metal)

	-- 15. BUILDABLE BLUEPRINT ITEMS
	elseif info.kind == "build" then
		handle.Transparency = 1
		local bCol = info.color or woodMid
		wPart("BuildBase", Vector3.new(1.15, 0.75, 0.95), CFrame.new(0, 0, 0), bCol, Enum.Material.WoodPlanks)
		wPart("BuildTop", Vector3.new(1.26, 0.18, 1.06), CFrame.new(0, 0.42, 0), woodDark, Enum.Material.Wood)
		wPart("Strap", Vector3.new(0.16, 0.82, 1.02), CFrame.new(0, 0.04, 0), Color3.fromRGB(228, 198, 128), Enum.Material.Fabric)
	else
		holder:Destroy()
	end
end

local function createTool(id, ammoOverride)
	local info = WEAPONS[id]
	local tool = Instance.new("Tool")
	tool.Name = info.display
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", id)
	tool:SetAttribute("Kind", info.kind)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = info.size
	handle.Color = info.color
	handle.Material = (info.kind == "gun" or info.kind == "flashlight" or info.hunterType == "Sword" or info.hunterType == "Blade" or info.samuraiWeapon or info.assassinWeapon)
		and Enum.Material.Metal
		or (info.kind == "medicine" and Enum.Material.SmoothPlastic or Enum.Material.Wood)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local attachedCustom = false
	if info.modelIds then
		local ok, res = pcall(attachCustomWeaponVisual, tool, handle, info.modelIds, id, info)
		attachedCustom = (ok and res == true)
	end
	if not attachedCustom then
		pcall(buildProceduralWeaponVisual, tool, handle, id, info)
	end

	-- Sync exact server cooldown & weapon flags onto Tool attributes for fluid client animations & cooldown indicator
	if info.cooldown then
		tool:SetAttribute("Cooldown", info.cooldown)
	end
	if info.canChop then
		tool:SetAttribute("CanChop", true)
	end
	if info.canMine then
		tool:SetAttribute("CanMine", true)
	end
	if info.samuraiWeapon then
		tool:SetAttribute("SamuraiWeapon", true)
	end

	if info.kind == "melee" then
		tool:SetAttribute("Durability", info.durability)
		tool:SetAttribute("MaxDurability", info.durability)
		setupMelee(tool, info, id)
	elseif info.kind == "torch" then
		setupTorchTool(tool, handle, info)
	elseif info.kind == "flashlight" then
		setupFlashlightTool(tool, handle)
	elseif info.kind == "medicine" then
		tool:SetAttribute("Durability", 1)
		tool:SetAttribute("MaxDurability", 1)
		setupMedicine(tool, info)
	elseif info.kind == "build" then
		tool:SetAttribute("StructureHP", info.hp or 120)
		setupBuilder(tool, info)
	else
		tool:SetAttribute("Ammo", ammoOverride or info.startAmmo)
		tool:SetAttribute("Durability", 100)
		tool:SetAttribute("MaxDurability", 100)
	end
	return tool
end

local function giveWeapon(player, id, ammoOverride)
	if not WEAPONS[id] then
		return false
	end
	if not hasFreeSlot(player) then
		notice(player, ("Inventory full (%d slots)"):format(MAX_SLOTS))
		return false
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return false
	end
	createTool(id, ammoOverride).Parent = backpack
	return true
end

craftEvent.OnServerEvent:Connect(function(player, id)
	if typeof(id) ~= "string" then
		return
	end
	local info = WEAPONS[id]
	if not info or not info.recipe then
		return
	end
	if info.tier ~= "hand" and not isNearCraftingTable(player) then
		return notice(player, "Stand near a Crafting Table to craft " .. info.display .. "!")
	end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	for material, amount in pairs(info.recipe) do
		local value = stats:FindFirstChild(material)
		if not value or value.Value < amount then
			return notice(player, "Not enough materials!")
		end
	end
	if not hasFreeSlot(player) then
		return notice(player, ("Inventory full (%d slots)"):format(MAX_SLOTS))
	end
	for material, amount in pairs(info.recipe) do
		stats[material].Value -= amount
	end
	giveWeapon(player, id)
	notice(player, "Crafted " .. info.display .. "!")
end)

local lastShot = {}
shootEvent.OnServerEvent:Connect(function(player, target)
	if typeof(target) ~= "Vector3" then
		return
	end
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local head = character and character:FindFirstChild("Head")
	if not tool or not head or tool:GetAttribute("Kind") ~= "gun" or character:GetAttribute("Downed") then
		return
	end
	local weaponId = tool:GetAttribute("WeaponId")
	local info = WEAPONS[weaponId]
	if not info then
		return
	end
	local now = os.clock()
	if now - (lastShot[tool] or 0) < info.cooldown then
		return
	end
	local ammo = tool:GetAttribute("Ammo") or 0
	if ammo <= 0 then
		return notice(player, "Out of ammo!")
	end
	lastShot[tool] = now
	tool:SetAttribute("Ammo", ammo - 1)

	local direction = target - head.Position
	if direction.Magnitude < 0.1 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(head.Position, direction.Unit * info.range, params)
	local hitPos = result and result.Position or (head.Position + direction.Unit * math.min(info.range, 160))

	if result then
		local zombie = getZombieFromPart(result.Instance)
		local humanoid = zombie and zombie:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local dmgMult = player:GetAttribute("GunDamageMult") or 1.0
			damageZombie(player, humanoid, math.floor(info.damage * dmgMult + 0.5), true)
		end
	end

	gunshotNoise:Fire(head.Position, player, info.noiseRange or 100)
	gunshotEffectEvent:FireAllClients(head.Position, hitPos, weaponId)
end)

-- =========================================================================
-- DROP ITEM SYSTEM (1 UNIT AT A TIME — PC Backspace & Mobile Drop Button!)
-- =========================================================================
local lastDropTime = {}

local function cloneToolVisualAsGroundModel(tool, dropPos, yaw, modelName)
	local m = Instance.new("Model")
	m.Name = modelName or "DroppedItem"
	local refPart = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart", true)
	if not refPart then
		m:Destroy()
		return nil
	end
	local refCF = refPart.CFrame

	local parts = {}
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end

	-- Compute local vertical bounds of visible parts so dropped item rests cleanly ON the floor
	local minY = math.huge
	local maxY = -math.huge
	local hasVis = false
	for _, p in ipairs(parts) do
		if p.Transparency < 0.95 then
			hasVis = true
			local rel = refCF:ToObjectSpace(p.CFrame)
			local hy = (math.abs(rel.RightVector.Y) * p.Size.X + math.abs(rel.UpVector.Y) * p.Size.Y + math.abs(rel.LookVector.Y) * p.Size.Z) * 0.5
			if rel.Position.Y - hy < minY then minY = rel.Position.Y - hy end
			if rel.Position.Y + hy > maxY then maxY = rel.Position.Y + hy end
		end
	end
	if not hasVis then
		minY, maxY = -0.3, 0.3
	end

	local liftY = math.max(0.18, -minY + 0.08)
	local baseCF = CFrame.new(dropPos.X, dropPos.Y + liftY, dropPos.Z) * CFrame.Angles(0, yaw, 0)
	local primary = nil

	for _, orig in ipairs(parts) do
		local c = orig:Clone()
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("WeldConstraint") or ch:IsA("Weld") or ch:IsA("Motor6D") or ch:IsA("ProximityPrompt") or ch:IsA("Script") or ch:IsA("LocalScript") or ch:IsA("Fire") or ch:IsA("SpotLight") or ch:IsA("PointLight") or ch:IsA("SurfaceLight") then
				ch:Destroy()
			elseif ch:IsA("Attachment") then
				for _, sub in ipairs(ch:GetChildren()) do
					if sub:IsA("SpotLight") or sub:IsA("PointLight") or sub:IsA("Fire") then
						sub:Destroy()
					end
				end
			end
		end
		if c.Name == "Lens" then
			c.Material = Enum.Material.Glass
			c.Color = Color3.fromRGB(186, 206, 224)
		end
		c.Anchored = true
		c.CanCollide = false
		c.CanTouch = false
		c.CanQuery = true
		c.Massless = false
		local rel = refCF:ToObjectSpace(orig.CFrame)
		c.CFrame = baseCF * rel
		c.Parent = m
		if (not primary and c.Transparency < 0.95) or c == refPart then
			primary = c
		end
	end

	if not primary then
		primary = m:FindFirstChildWhichIsA("BasePart")
	end
	if not primary then
		m:Destroy()
		return nil
	end
	m.PrimaryPart = primary
	return m, primary
end

dropItemEvent.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastDropTime[player] or 0) < 0.25 then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not hum or hum.Health <= 0 or not root or not tool or char:GetAttribute("Downed") then
		return
	end
	lastDropTime[player] = now

	-- Find ground/floor right in front of the player
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if forward.Magnitude < 0.05 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end
	local targetXZ = root.Position + forward * 4.2 + Vector3.new(math.random(-10, 10) * 0.06, 0, math.random(-10, 10) * 0.06)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, zombieFolder, droppedFolder }
	local res = workspace:Raycast(Vector3.new(targetXZ.X, root.Position.Y + 4, targetXZ.Z), Vector3.new(0, -40, 0), rayParams)
	local dropPos = res and res.Position or Vector3.new(targetXZ.X, root.Position.Y - 2.6, targetXZ.Z)
	local yaw = math.random() * math.pi * 2

	local kind = tool:GetAttribute("Kind")
	if kind == "material" or kind == "food" then
		-- Drop EXACTLY 1 unit at a time (never the whole stack!)
		local statName = (kind == "food") and (tool:GetAttribute("FoodId") or "Berries") or tool:GetAttribute("MaterialId")
		local stats = player:FindFirstChild("leaderstats")
		local stat = statName and stats and stats:FindFirstChild(statName)
		if not stat or stat.Value <= 0 then
			return
		end

		local dropModel, promptPart = cloneToolVisualAsGroundModel(tool, dropPos, yaw, "Dropped_" .. statName)
		stat.Value -= 1
		if not dropModel or not promptPart then
			return
		end

		dropModel.Parent = droppedFolder
		Debris:AddItem(dropModel, 300)

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Pick Up " .. statName
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptPart
		local picked = false
		prompt.Triggered:Connect(function(picker)
			if picked or not dropModel.Parent then
				return
			end
			local pStats = picker:FindFirstChild("leaderstats")
			local pStat = pStats and pStats:FindFirstChild(statName)
			if pStat then
				picked = true
				pStat.Value += 1
				notice(picker, "+1 " .. statName)
				dropModel:Destroy()
			end
		end)
		notice(player, "Dropped 1 " .. statName)
		return
	end

	-- Drop single equipment / weapon / flashlight / medicine / buildable tool preserving live state
	local weaponId = tool:GetAttribute("WeaponId")
	local info = weaponId and WEAPONS[weaponId]
	if not info then
		return
	end
	local savedAmmo = tool:GetAttribute("Ammo")
	local savedDur = tool:GetAttribute("Durability")
	local savedMaxDur = tool:GetAttribute("MaxDurability")
	local savedBat = tool:GetAttribute("Battery")
	local savedMaxBat = tool:GetAttribute("MaxBattery")
	local displayName = info.display

	local dropModel, promptPart = cloneToolVisualAsGroundModel(tool, dropPos, yaw, "Dropped_" .. weaponId)
	tool:Destroy()
	if not dropModel or not promptPart then
		return
	end

	-- Subtle ground glow so dropped tools are easy to spot at night
	local gl = Instance.new("PointLight")
	gl.Color = (kind == "flashlight") and Color3.fromRGB(255, 236, 160) or Color3.fromRGB(220, 224, 236)
	gl.Brightness = 0.75
	gl.Range = 8
	gl.Parent = promptPart

	dropModel.Parent = droppedFolder
	Debris:AddItem(dropModel, 300)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick Up " .. displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPart
	local picked = false
	prompt.Triggered:Connect(function(picker)
		if picked or not dropModel.Parent then
			return
		end
		if not hasFreeSlot(picker) then
			notice(picker, ("Inventory full (%d slots)"):format(MAX_SLOTS))
			return
		end
		local bag = picker:FindFirstChildOfClass("Backpack")
		if not bag then
			return
		end
		picked = true
		local newTool = createTool(weaponId, savedAmmo)
		if savedDur ~= nil then newTool:SetAttribute("Durability", savedDur) end
		if savedMaxDur ~= nil then newTool:SetAttribute("MaxDurability", savedMaxDur) end
		if savedBat ~= nil then newTool:SetAttribute("Battery", savedBat) end
		if savedMaxBat ~= nil then newTool:SetAttribute("MaxBattery", savedMaxBat) end
		newTool.Parent = bag
		notice(picker, "Picked up " .. displayName)
		dropModel:Destroy()
	end)
	notice(player, "Dropped " .. displayName)
end)

-- =========================================================================
-- WORLD WEAPON, FLASHLIGHT & MEDICINE PICKUPS
-- =========================================================================
local pickupHooked = {}
local function makePickup(obj, actionText, destroyOnPickup, onPickup)
	if pickupHooked[obj] then
		return
	end
	local promptPart = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)) or obj
	if not promptPart or not promptPart:IsA("BasePart") then
		return
	end
	pickupHooked[obj] = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPart
	prompt.Triggered:Connect(function(player)
		if onPickup(player) then
			prompt:Destroy()
			if destroyOnPickup then
				obj:Destroy()
			end
		end
	end)
end

local function hookTagPickups(tag, actionText, destroyObj, chance, onPickup)
	local function attach(obj)
		if chance and math.random() >= chance then
			return
		end
		makePickup(obj, actionText, destroyObj, onPickup)
	end
	for _, obj in ipairs(CollectionService:GetTagged(tag)) do
		attach(obj)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
end

hookTagPickups("PistolSpawn", "Pick Up Pistol", false, nil, function(player)
	return giveWeapon(player, "Pistol")
end)

hookTagPickups("ShotgunSpawn", "Pick Up Shotgun", false, SHOTGUN_SPAWN_CHANCE, function(player)
	return giveWeapon(player, "Shotgun")
end)

hookTagPickups("FlashlightSpawn", "Pick Up Flashlight", true, nil, function(player)
	-- If player already owns a Flashlight with drained battery, recharge it to 100% (5:00)!
	for _, t in ipairs(getTools(player)) do
		if t:GetAttribute("Kind") == "flashlight" then
			local maxBat = t:GetAttribute("MaxBattery") or FLASHLIGHT_MAX_BATTERY
			local curBat = t:GetAttribute("Battery") or maxBat
			if curBat < maxBat - 5 then
				t:SetAttribute("Battery", maxBat)
				t:SetAttribute("Durability", 100)
				notice(player, "Flashlight battery recharged to 100% (5:00)!")
				return true
			end
		end
	end
	local ok = giveWeapon(player, "Flashlight")
	if ok then
		notice(player, "Picked up Flashlight! Equip & Click/Tap to toggle (5 min battery).")
	end
	return ok
end)

hookTagPickups("BandageSpawn", "Pick Up Bandage", true, nil, function(player)
	local ok = giveWeapon(player, "Bandage")
	if ok then
		notice(player, "Picked up Bandage (+30 HP)!")
	end
	return ok
end)

hookTagPickups("MedkitSpawn", "Pick Up Medkit", true, nil, function(player)
	local ok = giveWeapon(player, "Medkit")
	if ok then
		notice(player, "Picked up Medkit (+75 HP)!")
	end
	return ok
end)

hookTagPickups("AmmoSpawn", "Pick Up Ammo", false, nil, function(player)
	for _, tool in ipairs(getTools(player)) do
		if tool:GetAttribute("Kind") == "gun" then
			local amount = math.random(AMMO_PER_PICKUP[1], AMMO_PER_PICKUP[2])
			tool:SetAttribute("Ammo", (tool:GetAttribute("Ammo") or 0) + amount)
			notice(player, ("+%d Ammo (%s)"):format(amount, tool.Name))
			return true
		end
	end
	notice(player, "You need a gun first to pick up ammo!")
	return false
end)

-- =========================================================================
-- 3-LEVEL CLASS STARTER KITS & MID-RUN UPGRADE REWARDS
-- =========================================================================
local welcomedPlayers = {}

local function getHunterWeaponId(player)
	local hw = player:GetAttribute("HunterWeapon") or ""
	return HUNTER_WEAPON_MAP[hw] or "Spear"
end

local function grantClassKit(player)
	local waited = 0
	while not player:GetAttribute("ClassLoaded") and waited < 5 do
		task.wait(0.1)
		waited += 0.1
	end
	local cls = player:GetAttribute("EquippedClass") or "Survivor"
	local disp = player:GetAttribute("ClassDisplayName") or cls
	local lv = player:GetAttribute("ClassLevel") or 1

	if cls == "Survivor" then
		if lv >= 2 then
			giveWeapon(player, "Club")
		end
		if lv >= 3 then
			giveWeapon(player, "Torch")
		end
	elseif cls == "Lumberjack" then
		if lv >= 2 then
			giveWeapon(player, "StoneAxe")
		else
			giveWeapon(player, "WoodAxe")
		end
	elseif cls == "Medic" then
		-- Lv.1: 1 Bandage | Lv.2: 2 Bandages | Lv.3: 2 Bandages + 1 Medkit
		giveWeapon(player, "Bandage")
		if lv >= 2 then
			giveWeapon(player, "Bandage")
		end
		if lv >= 3 then
			giveWeapon(player, "Medkit")
		end
	elseif cls == "Hunter" then
		if lv >= 2 then
			giveWeapon(player, getHunterWeaponId(player))
		end
	elseif cls == "Soldier" then
		local ammo = (lv == 1 and 6) or (lv == 2 and 18) or 24
		giveWeapon(player, "Pistol", ammo)
	elseif cls == "Samurai" then
		giveWeapon(player, "Katana")
	elseif cls == "Assassin" then
		giveWeapon(player, "AssassinKnife")
	end

	if not welcomedPlayers[player] then
		welcomedPlayers[player] = true
		task.delay(1.8, function()
			if player.Parent then
				notice(player, ("Class: %s (Lv.%d) — Survive the Night!"):format(disp, lv))
			end
		end)
	end
end

classLevelUpEvent.Event:Connect(function(player, cls, newLv)
	if not player or not player.Parent then
		return
	end
	if cls == "Lumberjack" and newLv == 2 then
		giveWeapon(player, "StoneAxe")
	elseif cls == "Medic" and newLv == 2 then
		giveWeapon(player, "Bandage")
	elseif cls == "Medic" and newLv == 3 then
		giveWeapon(player, "Medkit")
	elseif cls == "Hunter" and newLv == 2 then
		giveWeapon(player, getHunterWeaponId(player))
	elseif cls == "Survivor" and newLv == 2 then
		giveWeapon(player, "Club")
	elseif cls == "Survivor" and newLv == 3 then
		giveWeapon(player, "Torch")
	elseif cls == "Soldier" then
		local bonusAmmo = (newLv == 2) and 12 or 6
		for _, tool in ipairs(getTools(player)) do
			if tool:GetAttribute("Kind") == "gun" then
				tool:SetAttribute("Ammo", (tool:GetAttribute("Ammo") or 0) + bonusAmmo)
				return
			end
		end
		giveWeapon(player, "Pistol", newLv == 2 and 18 or 24)
	end
end)

local function guardBackpack(player)
	local function hook()
		local backpack = player:WaitForChild("Backpack")
		backpack.ChildAdded:Connect(function(item)
			if item:IsA("Tool") and (not isStackableResourceTool(item)) and countInventorySlots(player) > MAX_SLOTS then
				task.defer(function()
					item:Destroy()
				end)
				notice(player, ("Inventory full (%d slots)"):format(MAX_SLOTS))
			end
		end)
		task.spawn(grantClassKit, player)
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook)
	end
end

Players.PlayerAdded:Connect(guardBackpack)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(guardBackpack, player)
end

Players.PlayerRemoving:Connect(function(player)
	welcomedPlayers[player] = nil
	lastDropTime[player] = nil
end)
