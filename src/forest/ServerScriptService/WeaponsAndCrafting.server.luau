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
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local InsertService = game:GetService("InsertService")

local MAX_SLOTS = 24
local MAX_AMMO_STACK = 100
local SHOTGUN_SPAWN_CHANCE = 0.3
local AMMO_PER_PICKUP = 15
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
		-- Use crisp solid 3D procedural Iron Axe (previous mesh asset 13074348727 rendered as an invisible flat slab!)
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
		display = "Samurai Katana", kind = "melee", samuraiWeapon = true, infiniteDurability = true,
		modelIds = { 129287147968372 },
		damage = 38, range = 8.4, cooldown = 0.62,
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
		damage = 50, headshotMult = 1.75, range = 200, cooldown = 0.45,
		startAmmo = 6, magSize = 6, reloadTime = 1.6, durability = 500, noiseRange = 100,
		size = Vector3.new(0.3, 0.8, 1.2), color = Color3.fromRGB(30, 30, 30),
	},
	Shotgun = {
		display = "Shotgun", kind = "gun",
		modelIds = { 178785159 },
		damage = 90, headshotMult = 1.75, range = 40, cooldown = 1.2,
		startAmmo = 4, magSize = 4, reloadTime = 2.2, durability = 500, noiseRange = 135,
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
local reloadGunEvent = getOrCreateRemote("ReloadGun")
local noticeEvent = getOrCreateRemote("Notice")
local gunshotEffectEvent = getOrCreateRemote("GunshotEffect")
local openCraftingEvent = getOrCreateRemote("OpenCrafting")
local useMedicineEvent = getOrCreateRemote("UseMedicine")
local dropItemEvent = getOrCreateRemote("DropItem")
local resourceHitEffectEvent = getOrCreateRemote("ResourceHitEffect")
local zombieDamageEffectEvent = getOrCreateRemote("ZombieDamageEffect")
local adminCommandEvent = getOrCreateRemote("AdminCommand")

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
	return (k == "material" or k == "food" or k == "ammo")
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

local SFX = {
	PistolShot = "rbxassetid://127604219525464",
	ShotgunShot = "rbxassetid://105957452442584",
	PistolReload = "rbxassetid://139798971373512",
	ShotgunReload = "rbxassetid://9112910245",
	GunEmpty = "rbxassetid://83197609745840",
	SwordSlash = "rbxassetid://125132253621935",
	KnifeSlash = "rbxassetid://96278024968375",
	SpearThrust = "rbxassetid://93146951589332",
	AxeSwing = "rbxassetid://9126229255",
	ToolSwing = "rbxassetid://111254855668531",
	MeleeHit = "rbxassetid://135119591308242",
	BulletHit = "rbxassetid://114947970703916",
	CritHit = "rbxassetid://135728250570651",
	TreeChops = {
		"rbxassetid://9120808574",
		"rbxassetid://9120811299",
		"rbxassetid://9120809592",
	},
	TreeFall = "rbxassetid://6972249696",
	WoodSplinter = "rbxassetid://9120963881",
	RockHit = "rbxassetid://9118627392",
	PickaxeClink = "rbxassetid://9116652038",
	RockBreak = "rbxassetid://7158347304",
	RockCrumble = "rbxassetid://9118587698",
	BuildHammer = "rbxassetid://9114756916",
	DoorCreak = "rbxassetid://9120839174",
	HealBandage = "rbxassetid://71514529838332",
	ToolBreak = "rbxassetid://9120826936",
	CampfireLoop = "rbxassetid://9118030832",
}

local function playWorldSFX(posOrParent, soundId, vol, pitch, maxDist)
	if not soundId or soundId == "" then
		return
	end
	if typeof(posOrParent) == "Vector3" then
		local holder = Instance.new("Part")
		holder.Name = "SFXAnchor"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		holder.CFrame = CFrame.new(posOrParent)
		holder.Parent = workspace
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = vol or 0.7
		s.PlaybackSpeed = pitch or 1.0
		s.RollOffMaxDistance = maxDist or 85
		s.Parent = holder
		s:Play()
		Debris:AddItem(holder, 4.5)
	elseif typeof(posOrParent) == "Instance" and posOrParent.Parent then
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = vol or 0.7
		s.PlaybackSpeed = pitch or 1.0
		s.RollOffMaxDistance = maxDist or 85
		s.Parent = posOrParent
		s:Play()
		Debris:AddItem(s, 4.5)
	end
end

local function damageZombie(player, zombieHumanoid, amount, isGun, hitPos, isCrit)
	if not zombieHumanoid or zombieHumanoid.Health <= 0 then
		return
	end
	local wasAlive = zombieHumanoid.Health > 0
	local dealt = math.max(1, math.floor(amount + 0.5))
	zombieHumanoid:TakeDamage(dealt)
	local zModel = zombieHumanoid.Parent
	local popPos = hitPos
	if not popPos and zModel then
		local h = zModel:FindFirstChild("Head") or zModel:FindFirstChild("HumanoidRootPart")
		if h and h:IsA("BasePart") then
			popPos = h.Position + Vector3.new(0, 0.6, 0)
		end
	end
	if popPos then
		zombieDamageEffectEvent:FireAllClients(popPos, dealt, isCrit == true)
		playWorldSFX(popPos, isGun and SFX.BulletHit or SFX.MeleeHit, isGun and 0.65 or 0.75, math.random(92, 108) / 100, 70)
		if isCrit then
			local pRoot = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			playWorldSFX(pRoot or popPos, SFX.CritHit, 0.85, 1.22, 65)
		end
	end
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
			local chopId = SFX.TreeChops[math.random(1, #SFX.TreeChops)]
			playWorldSFX(hitPos, chopId, 0.82, math.random(92, 108) / 100, 75)
		end
		if hp > 0 then
			resourceHP[obj] = hp
		else
			resourceHP[obj] = nil
			if hitPos then
				playWorldSFX(hitPos, SFX.TreeFall, 0.9, 1.0, 110)
				playWorldSFX(hitPos, SFX.WoodSplinter, 0.72, 0.96, 85)
			end
			local stats = player:FindFirstChild("ResourceBag")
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
			playWorldSFX(hitPos, SFX.RockHit, 0.76, math.random(92, 110) / 100, 75)
			playWorldSFX(hitPos, SFX.PickaxeClink, 0.56, math.random(105, 122) / 100, 75)
		end
		if hp > 0 then
			resourceHP[obj] = hp
		else
			resourceHP[obj] = nil
			if hitPos then
				playWorldSFX(hitPos, SFX.RockBreak, 0.92, 1.0, 100)
				playWorldSFX(hitPos, SFX.RockCrumble, 0.65, 0.95, 80)
			end
			local stats = player:FindFirstChild("ResourceBag")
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

	local fireLoop = Instance.new("Sound")
	fireLoop.Name = "CampfireCrackle"
	fireLoop.SoundId = SFX.CampfireLoop
	fireLoop.Volume = 0.24
	fireLoop.Looped = true
	fireLoop.RollOffMaxDistance = 30
	fireLoop.Parent = core
	fireLoop:Play()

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
	local trimCol = (buildType == "IronHouse") and Color3.fromRGB(40, 44, 52)
		or ((buildType == "StoneHouse") and Color3.fromRGB(72, 54, 38) or Color3.fromRGB(62, 40, 24))
	local trimMat = (buildType == "IronHouse") and Enum.Material.Metal or Enum.Material.Wood

	local function part(name, size, cfOffset, mat, col, collide, shape)
		local p = Instance.new("Part")
		p.Name = name
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = (collide ~= false)
		p.Material = mat
		p.Color = col
		p.Size = size
		p.CFrame = baseCFrame * (typeof(cfOffset) == "CFrame" and cfOffset or CFrame.new(cfOffset))
		p.Parent = house
		return p
	end

	local function wedge(name, size, cfOffset, mat, col, collide)
		local p = Instance.new("WedgePart")
		p.Name = name
		p.Anchored = true
		p.CanCollide = (collide ~= false)
		p.Material = mat
		p.Color = col
		p.Size = size
		p.CFrame = baseCFrame * cfOffset
		p.Parent = house
		return p
	end

	local W, D, H = 16, 16, 10
	local floorTop = 1.0
	local wallTop = floorTop + H

	-- Solid raised floor + underground foundation skirt so uneven hills never leave floating edges
	local floor = part("Floor", Vector3.new(W, 1.0, D), Vector3.new(0, 0.5, 0), theme.floorMat, theme.floorCol, true)
	house.PrimaryPart = floor
	part("FoundationSkirt", Vector3.new(W + 0.6, 5.0, D + 0.6), Vector3.new(0, -2.52, 0), Enum.Material.Concrete, Color3.fromRGB(64, 66, 70), true)
	-- Paint strictly under the floor as non-grass Ground so 3D grass blades never poke indoors
	pcall(function()
		workspace.Terrain:FillBlock(baseCFrame * CFrame.new(0, -1.2, 0), Vector3.new(W - 1.2, 3.0, D - 1.2), Enum.Material.Ground)
	end)

	-- Helper: builds a 4-piece solid wall with a TRUE HOLLOW see-through glass window opening!
	local function addCutoutWindowWall(baseName, wallCenterOffset, runsAlongZ, span, wallH, thick, winW, winH, winYOffset)
		local halfSpan = span * 0.5
		local sideLen = (span - winW) * 0.5
		local winBot = winYOffset - winH * 0.5
		local winTop = winYOffset + winH * 0.5
		local topH = wallH - winTop
		local wallBaseY = floorTop

		if runsAlongZ then
			local xPos = wallCenterOffset.X
			local zCenter = wallCenterOffset.Z
			part(baseName .. "_A", Vector3.new(thick, wallH, sideLen), Vector3.new(xPos, wallBaseY + wallH * 0.5, zCenter - halfSpan + sideLen * 0.5), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_B", Vector3.new(thick, wallH, sideLen), Vector3.new(xPos, wallBaseY + wallH * 0.5, zCenter + halfSpan - sideLen * 0.5), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_Bot", Vector3.new(thick, winBot, winW), Vector3.new(xPos, wallBaseY + winBot * 0.5, zCenter), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_Top", Vector3.new(thick, topH, winW), Vector3.new(xPos, wallBaseY + winTop + topH * 0.5, zCenter), theme.wallMat, theme.wallCol, true)
			local wCF = CFrame.new(xPos, wallBaseY + winYOffset, zCenter) * CFrame.Angles(0, math.rad(90), 0)
			part("WinTop", Vector3.new(winW + 0.44, 0.24, thick + 0.18), wCF * CFrame.new(0, winH * 0.5 + 0.12, 0), trimMat, trimCol, true)
			part("WinSill", Vector3.new(winW + 0.72, 0.28, thick + 0.42), wCF * CFrame.new(0, -winH * 0.5 - 0.14, 0), trimMat, trimCol, true)
			part("WinLeft", Vector3.new(0.24, winH, thick + 0.18), wCF * CFrame.new(-winW * 0.5 - 0.12, 0, 0), trimMat, trimCol, true)
			part("WinRight", Vector3.new(0.24, winH, thick + 0.18), wCF * CFrame.new(winW * 0.5 + 0.12, 0, 0), trimMat, trimCol, true)
			part("WinBarV", Vector3.new(0.10, winH, 0.18), wCF, trimMat, trimCol, false)
			part("WinBarH", Vector3.new(winW, 0.10, 0.18), wCF, trimMat, trimCol, false)
			local g = part("WinGlass", Vector3.new(winW - 0.06, winH - 0.06, 0.12), wCF, Enum.Material.Glass, Color3.fromRGB(168, 212, 232), true)
			g.Transparency = 0.68
			g.Reflectance = 0.12
			g.CastShadow = false
		else
			local xCenter = wallCenterOffset.X
			local zPos = wallCenterOffset.Z
			part(baseName .. "_A", Vector3.new(sideLen, wallH, thick), Vector3.new(xCenter - halfSpan + sideLen * 0.5, wallBaseY + wallH * 0.5, zPos), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_B", Vector3.new(sideLen, wallH, thick), Vector3.new(xCenter + halfSpan - sideLen * 0.5, wallBaseY + wallH * 0.5, zPos), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_Bot", Vector3.new(winW, winBot, thick), Vector3.new(xCenter, wallBaseY + winBot * 0.5, zPos), theme.wallMat, theme.wallCol, true)
			part(baseName .. "_Top", Vector3.new(winW, topH, thick), Vector3.new(xCenter, wallBaseY + winTop + topH * 0.5, zPos), theme.wallMat, theme.wallCol, true)
			local wCF = CFrame.new(xCenter, wallBaseY + winYOffset, zPos)
			part("WinTop", Vector3.new(winW + 0.44, 0.24, thick + 0.18), wCF * CFrame.new(0, winH * 0.5 + 0.12, 0), trimMat, trimCol, true)
			part("WinSill", Vector3.new(winW + 0.72, 0.28, thick + 0.42), wCF * CFrame.new(0, -winH * 0.5 - 0.14, 0), trimMat, trimCol, true)
			part("WinLeft", Vector3.new(0.24, winH, thick + 0.18), wCF * CFrame.new(-winW * 0.5 - 0.12, 0, 0), trimMat, trimCol, true)
			part("WinRight", Vector3.new(0.24, winH, thick + 0.18), wCF * CFrame.new(winW * 0.5 + 0.12, 0, 0), trimMat, trimCol, true)
			part("WinBarV", Vector3.new(0.10, winH, 0.18), wCF, trimMat, trimCol, false)
			part("WinBarH", Vector3.new(winW, 0.10, 0.18), wCF, trimMat, trimCol, false)
			local g = part("WinGlass", Vector3.new(winW - 0.06, winH - 0.06, 0.12), wCF, Enum.Material.Glass, Color3.fromRGB(168, 212, 232), true)
			g.Transparency = 0.68
			g.Reflectance = 0.12
			g.CastShadow = false
		end
	end

	-- Back, Left, Right walls with REAL hollow transparent glass windows + corner pillars & ceiling rafters!
	addCutoutWindowWall("BackWall", Vector3.new(0, 0, -7.4), false, W, H, 1.2, 3.6, 3.0, 5.2)
	addCutoutWindowWall("LeftWall", Vector3.new(-7.4, 0, 0), true, D, H, 1.2, 3.6, 3.0, 5.2)
	addCutoutWindowWall("RightWall", Vector3.new(7.4, 0, 0), true, D, H, 1.2, 3.6, 3.0, 5.2)
	for _, cx in ipairs({ -7.8, 7.8 }) do
		for _, cz in ipairs({ -7.8, 7.8 }) do
			part("CornerPillar", Vector3.new(0.85, H + 0.6, 0.85), Vector3.new(cx, floorTop + H * 0.5, cz), trimMat, trimCol, false)
		end
	end
	for rz = -5.0, 5.0, 5.0 do
		part("CeilingBeam", Vector3.new(W - 1.2, 0.45, 0.42), Vector3.new(0, wallTop - 0.22, rz), trimMat, trimCol, false)
	end

	-- Front wall split around a 5-stud wide doorway + header + Real Hinged Swinging Door!
	local doorW, doorH = 5.0, 7.6
	part("FrontLeft", Vector3.new(5.5, H, 1.2), Vector3.new(-5.25, floorTop + H * 0.5, 7.4), theme.wallMat, theme.wallCol, true)
	part("FrontRight", Vector3.new(5.5, H, 1.2), Vector3.new(5.25, floorTop + H * 0.5, 7.4), theme.wallMat, theme.wallCol, true)
	part("DoorHeader", Vector3.new(5.4, H - doorH, 1.2), Vector3.new(0, floorTop + doorH + (H - doorH) * 0.5, 7.4), theme.wallMat, theme.wallCol, true)
	part("DoorFrameL", Vector3.new(0.32, doorH + 0.3, 1.32), Vector3.new(-doorW * 0.5 - 0.16, floorTop + doorH * 0.5 + 0.15, 7.4), trimMat, trimCol, true)
	part("DoorFrameR", Vector3.new(0.32, doorH + 0.3, 1.32), Vector3.new(doorW * 0.5 + 0.16, floorTop + doorH * 0.5 + 0.15, 7.4), trimMat, trimCol, true)
	part("DoorFrameTop", Vector3.new(doorW + 0.64, 0.32, 1.32), Vector3.new(0, floorTop + doorH + 0.16, 7.4), trimMat, trimCol, true)
	-- Entry threshold step + porch overhang awning
	part("EntryStep", Vector3.new(6.8, 0.55, 2.4), Vector3.new(0, 0.28, 8.9), trimMat, trimCol, true)
	part("EntryAwning", Vector3.new(7.4, 0.36, 2.8), CFrame.new(0, floorTop + 8.5, 8.9) * CFrame.Angles(math.rad(14), 0, 0), theme.roofMat, theme.roofCol, false)

	-- Hinged Door Leaf (toggles open/closed with E!)
	local swing = Instance.new("Model")
	swing.Name = "SwingDoor"
	swing.Parent = house
	local doorCenterCF = baseCFrame * CFrame.new(0, floorTop + doorH * 0.5, 7.4) * CFrame.Angles(0, math.pi, 0)
	local leafW, leafH = doorW - 0.14, doorH - 0.10
	local leafCol = (buildType == "IronHouse") and Color3.fromRGB(78, 86, 98) or Color3.fromRGB(92, 58, 34)
	local leaf = Instance.new("Part")
	leaf.Name = "DoorLeaf"
	leaf.Anchored = true
	leaf.CanCollide = true
	leaf.Material = (buildType == "IronHouse") and Enum.Material.Metal or Enum.Material.WoodPlanks
	leaf.Color = leafCol
	leaf.Size = Vector3.new(leafW, leafH, 0.42)
	leaf.CFrame = doorCenterCF
	leaf.Parent = swing
	local function doorDec(n, sz, rel, c, m, sh)
		local d = Instance.new("Part")
		d.Name = n
		if sh then d.Shape = sh end
		d.Anchored = true
		d.CanCollide = false
		d.Material = m
		d.Color = c
		d.Size = sz
		d.CFrame = doorCenterCF * rel
		d.Parent = swing
	end
	doorDec("BraceTop", Vector3.new(leafW - 0.24, 0.38, 0.48), CFrame.new(0, leafH * 0.28, 0), trimCol, trimMat)
	doorDec("BraceBot", Vector3.new(leafW - 0.24, 0.38, 0.48), CFrame.new(0, -leafH * 0.28, 0), trimCol, trimMat)
	doorDec("KnobOut", Vector3.new(0.28, 0.28, 0.28), CFrame.new(leafW * 0.36, -0.35, -0.34), Color3.fromRGB(210, 174, 78), Enum.Material.Metal, Enum.PartType.Ball)
	doorDec("KnobIn", Vector3.new(0.28, 0.28, 0.28), CFrame.new(leafW * 0.36, -0.35, 0.34), Color3.fromRGB(210, 174, 78), Enum.Material.Metal, Enum.PartType.Ball)
	local hingeCF = doorCenterCF * CFrame.new(-leafW * 0.5, 0, 0)
	local hingePin = Instance.new("Part")
	hingePin.Name = "HingePin"
	hingePin.Anchored = true
	hingePin.CanCollide = false
	hingePin.CanQuery = false
	hingePin.Transparency = 1
	hingePin.Size = Vector3.new(0.15, 0.15, 0.15)
	hingePin.CFrame = hingeCF
	hingePin.Parent = swing
	swing.PrimaryPart = hingePin
	swing.WorldPivot = hingeCF
	local doorPrompt = Instance.new("ProximityPrompt")
	doorPrompt.ActionText = "Open Door"
	doorPrompt.ObjectText = "Door"
	doorPrompt.HoldDuration = 0
	doorPrompt.MaxActivationDistance = 9
	doorPrompt.RequiresLineOfSight = false
	doorPrompt.Parent = leaf
	local dOpen, dBusy, dAng, dClosed = false, false, 0, nil
	doorPrompt.Triggered:Connect(function()
		if dBusy or not swing.Parent then return end
		if not dClosed then dClosed = swing:GetPivot() end
		dBusy = true
		dOpen = not dOpen
		doorPrompt.ActionText = dOpen and "Close Door" or "Open Door"
		playWorldSFX(leaf, SFX.DoorCreak, 0.55, dOpen and 0.96 or 1.08, 42)
		leaf.CanCollide = false
		local sAng, tAng = dAng, dOpen and -95 or 0
		task.spawn(function()
			for s = 1, 12 do
				if not swing.Parent then break end
				local a = s / 12
				local e = a * a * (3 - 2 * a)
				dAng = sAng + (tAng - sAng) * e
				swing:PivotTo(dClosed * CFrame.Angles(0, math.rad(dAng), 0))
				task.wait(0.018)
			end
			if leaf.Parent then leaf.CanCollide = not dOpen end
			dBusy = false
		end)
	end)

	-- Pitched Gable Roof with overhanging eaves & ridge cap (much cozier than a flat box!)
	local halfW = W * 0.5
	local pitchRad = math.rad(25)
	local ridgeH = halfW * math.tan(pitchRad)
	for _, zEnd in ipairs({ -7.4, 7.4 }) do
		wedge("GableL", Vector3.new(1.1, ridgeH, halfW), CFrame.new(-halfW * 0.5, wallTop + ridgeH * 0.5, zEnd) * CFrame.Angles(0, math.rad(90), 0), theme.wallMat, theme.wallCol, true)
		wedge("GableR", Vector3.new(1.1, ridgeH, halfW), CFrame.new(halfW * 0.5, wallTop + ridgeH * 0.5, zEnd) * CFrame.Angles(0, math.rad(-90), 0), theme.wallMat, theme.wallCol, true)
	end
	local slopeLen = (halfW + 1.8) / math.cos(pitchRad)
	local ridgeTopY = wallTop + ridgeH + 0.35
	local dxMid = slopeLen * 0.5 * math.cos(pitchRad)
	local dyMid = slopeLen * 0.5 * math.sin(pitchRad)
	part("RoofLeft", Vector3.new(slopeLen, 0.72, D + 2.6), CFrame.new(-dxMid, ridgeTopY - dyMid, 0) * CFrame.Angles(0, 0, pitchRad), theme.roofMat, theme.roofCol, true)
	part("RoofRight", Vector3.new(slopeLen, 0.72, D + 2.6), CFrame.new(dxMid, ridgeTopY - dyMid, 0) * CFrame.Angles(0, 0, -pitchRad), theme.roofMat, theme.roofCol, true)
	local roofRidge = part("RoofRidge", Vector3.new(1.0, 0.8, D + 2.8), Vector3.new(0, ridgeTopY + 0.12, 0), trimMat, trimCol, true)

	-- Cozy Built-in Interior: Wooden Cot w/ Blanket & Pillow, 4-Legged Table w/ Mug, Braided Rug & Iron Hanging Lantern!
	local cotBase = CFrame.new(-4.8, floorTop, -3.8)
	part("CotFrame", Vector3.new(3.2, 0.6, 5.8), cotBase * CFrame.new(0, 0.85, 0), Enum.Material.Wood, Color3.fromRGB(72, 46, 26), true)
	part("CotHeadboard", Vector3.new(3.2, 1.9, 0.24), cotBase * CFrame.new(0, 1.8, -2.85), Enum.Material.WoodPlanks, Color3.fromRGB(98, 66, 38), true)
	part("CotMattress", Vector3.new(2.95, 0.50, 5.4), cotBase * CFrame.new(0, 1.38, 0), Enum.Material.Fabric, Color3.fromRGB(222, 216, 206), false)
	part("CotBlanket", Vector3.new(3.05, 0.26, 3.8), cotBase * CFrame.new(0, 1.66, 0.75), Enum.Material.Fabric, Color3.fromRGB(124, 54, 46), false)
	part("CotPillow", Vector3.new(2.1, 0.38, 1.15), cotBase * CFrame.new(0, 1.82, -1.95), Enum.Material.Fabric, Color3.fromRGB(242, 238, 228), false)

	local tblBase = CFrame.new(4.6, floorTop, -4.4)
	part("ShelfTableTop", Vector3.new(3.6, 0.26, 2.6), tblBase * CFrame.new(0, 2.65, 0), Enum.Material.WoodPlanks, Color3.fromRGB(114, 78, 44), true)
	for _, lx in ipairs({ -1.5, 1.5 }) do
		for _, lz in ipairs({ -1.0, 1.0 }) do
			part("ShelfTableLeg", Vector3.new(0.24, 2.55, 0.24), tblBase * CFrame.new(lx, 1.28, lz), Enum.Material.Wood, Color3.fromRGB(72, 46, 28), true)
		end
	end
	part("TableMug", Vector3.new(0.42, 0.34, 0.34), tblBase * CFrame.new(-0.8, 3.0, 0.2) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.SmoothPlastic, Color3.fromRGB(220, 214, 200), false, Enum.PartType.Cylinder)
	part("TableBook", Vector3.new(0.95, 0.14, 1.2), tblBase * CFrame.new(0.65, 2.86, -0.15) * CFrame.Angles(0, math.rad(14), 0), Enum.Material.Fabric, Color3.fromRGB(64, 92, 68), false)

	-- Braided center floor rug
	part("RugOuter", Vector3.new(5.4, 0.05, 4.4), Vector3.new(0, floorTop + 0.025, 1.2), Enum.Material.Fabric, Color3.fromRGB(98, 48, 40), false)
	part("RugInner", Vector3.new(4.5, 0.06, 3.5), Vector3.new(0, floorTop + 0.032, 1.2), Enum.Material.Fabric, Color3.fromRGB(146, 98, 66), false)

	-- Detailed Hanging Iron Lantern from Roof Ridge
	local ironCol = Color3.fromRGB(36, 38, 44)
	part("LanternChain", Vector3.new(0.12, 3.6, 0.12), Vector3.new(0, ridgeTopY - 2.0, 0), Enum.Material.Metal, ironCol, false)
	part("LanternCap", Vector3.new(0.92, 0.18, 0.92), Vector3.new(0, ridgeTopY - 3.85, 0), Enum.Material.Metal, ironCol, false)
	part("LanternBase", Vector3.new(0.80, 0.16, 0.80), Vector3.new(0, ridgeTopY - 4.65, 0), Enum.Material.Metal, ironCol, false)
	local bulb = part("InteriorLamp", Vector3.new(0.46, 0.58, 0.46), Vector3.new(0, ridgeTopY - 4.25, 0), Enum.Material.Neon, Color3.fromRGB(255, 212, 128), false)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 198, 118)
	pl.Brightness = 1.9
	pl.Range = 30
	pl.Shadows = true
	pl:SetAttribute("BaseBrightness", 1.9)
	pl.Parent = bulb
	CollectionService:AddTag(pl, "FlickerLight")

	house.Parent = structuresFolder
	CollectionService:AddTag(house, "SurvivalHouse")
	attachStructureHP(house, roofRidge, theme.name, hp or 350, 3.5)
	return house
end

local BUILD_PLACEMENT_SPECS = {
	CraftingTable = { dist = 7.5,  radius = 3.2, clearance = 4.0 },
	Campfire      = { dist = 7.5,  radius = 2.8, clearance = 4.5 },
	WoodFence     = { dist = 8.0,  radius = 5.0, clearance = 3.0 },
	WoodHouse     = { dist = 15.5, radius = 9.2, clearance = 6.0 },
	StoneHouse    = { dist = 15.5, radius = 9.2, clearance = 6.0 },
	IronHouse     = { dist = 15.5, radius = 9.2, clearance = 6.0 },
}

local STRUCTURE_CHECK_FOLDERS = {
	"PlayerStructures",
	"Villages",
	"Cabins",
	"AbandonedTents",
	"SpecialLandmarks",
	"CustomStructures",
}

local function checkBuildPlacementClearance(pos, buildType)
	if math.sqrt(pos.X * pos.X + pos.Z * pos.Z) > 1445 then
		return false, "Too close to the map edge!"
	end
	if pos.Y <= -3.5 then
		return false, "Cannot place in water!"
	end
	local spec = BUILD_PLACEMENT_SPECS[buildType] or { dist = 7.5, radius = 3.2, clearance = 4.0 }
	local minGap = spec.radius + spec.clearance

	local function isBlockedByInstance(inst)
		local cf, sz
		if inst:IsA("Model") then
			cf, sz = inst:GetBoundingBox()
		elseif inst:IsA("BasePart") then
			cf, sz = inst.CFrame, inst.Size
		else
			return false
		end
		if sz.Magnitude < 1.5 then
			return false
		end
		local halfX = sz.X * 0.5
		local halfZ = sz.Z * 0.5
		local qx = math.max(0, math.abs(pos.X - cf.Position.X) - halfX)
		local qz = math.max(0, math.abs(pos.Z - cf.Position.Z) - halfZ)
		return (qx * qx + qz * qz) < (minGap * minGap)
	end

	for _, fname in ipairs(STRUCTURE_CHECK_FOLDERS) do
		local folder = workspace:FindFirstChild(fname)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if isBlockedByInstance(child) then
					return false, "Too close to another structure!"
				end
			end
		end
	end
	local horrorProps = workspace:FindFirstChild("HorrorProps")
	if horrorProps then
		for _, child in ipairs(horrorProps:GetChildren()) do
			if child.Name == "AbandonedCamp" and isBlockedByInstance(child) then
				return false, "Too close to an abandoned campsite!"
			end
		end
	end
	return true, nil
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
		local spec = BUILD_PLACEMENT_SPECS[info.buildType] or { dist = 7.5 }
		local targetXZ = root.Position + lookFlat * spec.dist
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		local res = workspace:Raycast(Vector3.new(targetXZ.X, root.Position.Y + 35, targetXZ.Z), Vector3.new(0, -90, 0), params)
		if not res or res.Material == Enum.Material.Water or res.Normal.Y < 0.78 then
			notice(player, "Cannot place " .. info.display .. " on water or steep slope!")
			return
		end

		local clearOk, blockReason = checkBuildPlacementClearance(res.Position, info.buildType)
		if not clearOk then
			notice(player, blockReason or ("Cannot place " .. info.display .. " here!"))
			return
		end

		placing = true
		local placeCF = CFrame.lookAt(res.Position, res.Position + lookFlat)
		playWorldSFX(res.Position, SFX.BuildHammer, 0.78, 1.0, 65)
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
		playWorldSFX(char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"), SFX.HealBandage, 0.65, 1.0, 35)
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
		do
			local swingId = SFX.ToolSwing
			local swingPitch = math.random(94, 108) / 100
			if weaponId == "AssassinKnife" then
				swingId = SFX.KnifeSlash
				swingPitch = math.random(106, 120) / 100
			elseif weaponId == "Spear" or weaponId == "StoneSpear" then
				swingId = SFX.SpearThrust
			elseif weaponId == "WoodAxe" or weaponId == "StoneAxe" or weaponId == "IronAxe" then
				swingId = SFX.AxeSwing
				swingPitch = math.random(80, 92) / 100
			elseif weaponId == "WoodSword" or weaponId == "StoneSword" or weaponId == "IronSword" or weaponId == "HunterSword" or weaponId == "HunterBlade" or weaponId == "Katana" then
				swingId = SFX.SwordSlash
			end
			playWorldSFX(root, swingId, 0.62, swingPitch, 55)
		end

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
					local zHead = zombie:FindFirstChild("Head")
					local hitPt = (zHead and didCrit) and zHead.Position or (zombieRoot.Position + Vector3.new(0, 1.3, 0))
					damageZombie(player, zombieHumanoid, dmg, false, hitPt, didCrit)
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

		if hitSomething and (not info.infiniteDurability) and (tool:GetAttribute("InfiniteDurability") ~= true) then
			local durability = (tool:GetAttribute("Durability") or 1) - 1
			tool:SetAttribute("Durability", durability)
			if durability <= 0 then
				playWorldSFX(root, SFX.ToolBreak, 0.85, 1.0, 55)
				notice(player, info.display .. " broke!")
				tool:Destroy()
			end
		end
	end)
end

-- Samurai Katana Waist Sheath: hangs cleanly at the left hip while idle/walking/running, quick-draws to hand on slash!
local function setupKatanaWaistSheath(tool, info)
	local waistWeld = nil
	local sayaModel = nil
	local sheathToken = 0
	local WAIST_C0 = CFrame.new(-1.02, -0.36, -0.52)
		* CFrame.Angles(0, math.rad(12), math.rad(8))
		* CFrame.Angles(math.rad(110), 0, 0)

	local function getRightGrip(char)
		local rh = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		return rh and rh:FindFirstChild("RightGrip")
	end

	local function cleanupSheath()
		sheathToken += 1
		if waistWeld then
			waistWeld:Destroy()
			waistWeld = nil
		end
		if sayaModel then
			sayaModel:Destroy()
			sayaModel = nil
		end
		tool:SetAttribute("KatanaDrawn", false)
	end

	local function setSheathed(char, sheathed)
		if not char or not char.Parent then
			return
		end
		local rg = getRightGrip(char)
		if sheathed then
			if rg then rg.Enabled = false end
			if waistWeld then waistWeld.Enabled = true end
			tool:SetAttribute("KatanaDrawn", false)
		else
			if waistWeld then waistWeld.Enabled = false end
			if rg then rg.Enabled = true end
			tool:SetAttribute("KatanaDrawn", true)
		end
	end

	tool.Equipped:Connect(function()
		cleanupSheath()
		local char = tool.Parent
		local handle = tool:FindFirstChild("Handle")
		local hipPart = char and (char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso"))
		if not char or not handle or not hipPart then
			return
		end

		-- Sleek dark lacquered samurai scabbard (Saya) anchored to left waist
		sayaModel = Instance.new("Model")
		sayaModel.Name = "KatanaSaya"
		local body = Instance.new("Part")
		body.Name = "SayaBody"
		body.Size = Vector3.new(0.18, 3.65, 0.28)
		body.Color = Color3.fromRGB(24, 20, 34)
		body.Material = Enum.Material.SmoothPlastic
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.Massless = true
		body.CFrame = hipPart.CFrame * WAIST_C0 * CFrame.new(0, 2.38, 0)
		body.Parent = sayaModel
		local wBody = Instance.new("Weld")
		wBody.Part0 = hipPart
		wBody.Part1 = body
		wBody.C0 = WAIST_C0 * CFrame.new(0, 2.38, 0)
		wBody.Parent = body

		local collar = Instance.new("Part")
		collar.Name = "SayaCollar"
		collar.Size = Vector3.new(0.24, 0.22, 0.34)
		collar.Color = Color3.fromRGB(168, 92, 246)
		collar.Material = Enum.Material.Metal
		collar.CanCollide = false
		collar.CanQuery = false
		collar.CanTouch = false
		collar.Massless = true
		collar.CFrame = body.CFrame * CFrame.new(0, -1.76, 0)
		collar.Parent = sayaModel
		local wCol = Instance.new("WeldConstraint")
		wCol.Part0 = body
		wCol.Part1 = collar
		wCol.Parent = collar

		local cap = Instance.new("Part")
		cap.Name = "SayaTip"
		cap.Size = Vector3.new(0.21, 0.24, 0.31)
		cap.Color = Color3.fromRGB(218, 178, 72)
		cap.Material = Enum.Material.Metal
		cap.CanCollide = false
		cap.CanQuery = false
		cap.CanTouch = false
		cap.Massless = true
		cap.CFrame = body.CFrame * CFrame.new(0, 1.78, 0)
		cap.Parent = sayaModel
		local wCap = Instance.new("WeldConstraint")
		wCap.Part0 = body
		wCap.Part1 = cap
		wCap.Parent = cap
		sayaModel.Parent = char

		waistWeld = Instance.new("Weld")
		waistWeld.Name = "KatanaWaistWeld"
		waistWeld.Part0 = hipPart
		waistWeld.Part1 = handle
		waistWeld.C0 = WAIST_C0
		waistWeld.C1 = CFrame.new()
		waistWeld.Parent = hipPart

		-- Wait 1 heartbeat for Roblox to create RightGrip, then tuck cleanly into hip sheath!
		local tok = sheathToken
		task.defer(function()
			if sheathToken == tok and tool.Parent == char then
				setSheathed(char, true)
			end
		end)
		task.delay(0.06, function()
			if sheathToken == tok and tool.Parent == char and tool:GetAttribute("KatanaDrawn") ~= true then
				setSheathed(char, true)
			end
		end)
	end)

	tool.Activated:Connect(function()
		local char = tool.Parent
		if not char or not char:FindFirstChildOfClass("Humanoid") or char:GetAttribute("Downed") then
			return
		end
		sheathToken += 1
		local myTok = sheathToken
		setSheathed(char, false)
		local holdDraw = math.max(0.75, (info.cooldown or 0.62) + 0.28)
		task.delay(holdDraw, function()
			if sheathToken == myTok and tool.Parent == char then
				setSheathed(char, true)
			end
		end)
	end)

	tool.Unequipped:Connect(cleanupSheath)
	tool.AncestryChanged:Connect(function(_, parent)
		if not parent then
			cleanupSheath()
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
	spot.Angle = 58
	spot.Range = 132
	spot.Brightness = 6.4
	spot.Color = Color3.fromRGB(255, 250, 232)
	spot.Shadows = true
	spot.Enabled = false
	spot.Parent = beamAtt

	local spill = Instance.new("PointLight")
	spill.Name = "FlashlightSpill"
	spill.Range = 18
	spill.Brightness = 1.0
	spill.Color = Color3.fromRGB(255, 246, 224)
	spill.Shadows = false
	spill.Enabled = false
	spill.Parent = beamAtt

	tool:SetAttribute("FlashlightOn", false)
	tool:SetAttribute("Battery", FLASHLIGHT_MAX_BATTERY)
	tool:SetAttribute("MaxBattery", FLASHLIGHT_MAX_BATTERY)
	tool:SetAttribute("Durability", 100)
	tool:SetAttribute("MaxDurability", 100)

	local function applyVisualState(isOn)
		spot.Enabled = isOn
		spill.Enabled = isOn
		if isOn then
			spot.Brightness = 6.4
			spill.Brightness = 1.0
			lens.Material = Enum.Material.Neon
			lens.Color = Color3.fromRGB(255, 248, 212)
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
						local lowFlick = (math.random() < 0.35)
						spot.Brightness = lowFlick and 3.4 or 6.0
						spill.Brightness = lowFlick and 0.45 or 0.90
						if not warnedLow and plr then
							warnedLow = true
							notice(plr, "Flashlight battery low (10% left)!")
						end
					else
						warnedLow = false
						spot.Brightness = 6.4
						spill.Brightness = 1.0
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

-- Verified exact orientation overrides for imported CustomModels.Weapons (prevents upside-down axes/swords or tilted pickaxes!)
local CUSTOM_WEAPON_OVERRIDES = {
	-- StoneAxe: local -X is axe head, +X is handle -> map head to +Y (UP), handle to -Y (DOWN), cutting edge to -Z (FORWARD)
	[99752614832635] = { rot = CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(0, 0, math.rad(-90)), gripFrac = 0.22 },
	-- Katana: curved blade -> map sharp convex edge to -Z (FORWARD), pommel to -Y, tip to +Y!
	[129287147968372] = { rot = CFrame.Angles(0, math.rad(-90), 0), gripFrac = 0.14 },
	-- IronSword: pommel->tip points along -X -> maps tip to +Y (UP), hilt to -Y (DOWN)
	[12086027881] = { rot = CFrame.Angles(0, 0, math.rad(-90)), gripFrac = 0.14 },
	-- StonePickaxe: already world-upright, but first Union part is tilted 15 deg -> use world-upright reference frame!
	[10580379395] = { useWorldRef = true, gripFrac = 0.20 },
	-- IronPickaxe: classic Roblox Tool w/ SpecialMesh + calibrated Tool.Grip -> preserve original Tool.Grip!
	[394619621] = { preserveToolGrip = true },
}

local function attachCustomWeaponVisual(tool, handle, modelIds, weaponId, info)
	if not modelIds or #modelIds == 0 then
		return false
	end
	local startIdx = math.random(1, #modelIds)
	local template = nil
	local selectedAssetId = nil
	for offset = 0, #modelIds - 1 do
		local id = modelIds[((startIdx - 1 + offset) % #modelIds) + 1]
		template = fetchWeaponVisualTemplate(id)
		if template then
			selectedAssetId = id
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

	local override = selectedAssetId and CUSTOM_WEAPON_OVERRIDES[selectedAssetId] or nil
	local rootPart = visual:FindFirstChild("Handle", true) or visibleParts[1]
	local refCF = (override and override.useWorldRef) and CFrame.new(origCFs[rootPart].Position) or origCFs[rootPart]

	local relCFs = {}
	for _, vp in ipairs(visualParts) do
		relCFs[vp] = refCF:ToObjectSpace(origCFs[vp])
	end

	local finalRelCFs = {}
	local isMelee = (info and info.kind == "melee")
	if isMelee and not (override and override.preserveToolGrip) then
		local cat, gripFrac = getMeleeGripCategory(weaponId)
		if override and override.gripFrac then
			gripFrac = override.gripFrac
		end
		-- 1. Align longest principal axis to vertical +Y (blade/head UP, hilt/handle DOWN)
		local alignRot = (override and override.rot) or CFrame.new()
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

		if not (override and override.rot) then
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
		-- Guns / Medicine / Preserved-Grip Tools: preserve author's Tool.Grip when present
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
			or Color3.fromRGB(124, 132, 146)
		local headMat = (id == "WoodAxe") and Enum.Material.Wood
			or (id == "StoneAxe") and Enum.Material.Slate
			or Enum.Material.Metal
		wPart("Shaft", Vector3.new(0.22, 3.25, 0.24), CFrame.new(0, 0, 0), (id == "IronAxe") and woodDark or woodMid, Enum.Material.Wood)
		wPart("GripWrap", Vector3.new(0.26, 0.88, 0.28), CFrame.new(0, -0.95, 0), leather, Enum.Material.Fabric)
		wPart("Collar", Vector3.new(0.32, 0.44, 0.36), CFrame.new(0, 1.20, 0), ironDark, Enum.Material.Metal)
		wPart("AxeNeck", Vector3.new(0.24, 0.72, 0.52), CFrame.new(0, 1.20, -0.32), headCol, headMat)
		wPart("AxeBit", Vector3.new(0.14, 1.18, 0.62), CFrame.new(0, 1.18, -0.70) * CFrame.Angles(math.rad(90), 0, 0), headCol, headMat, "WedgePart")
		if id == "IronAxe" then
			wPart("SteelEdge", Vector3.new(0.08, 1.16, 0.14), CFrame.new(0, 1.18, -1.02), steelBright, Enum.Material.Metal)
		end
		wPart("AxePoll", Vector3.new(0.26, 0.56, 0.30), CFrame.new(0, 1.20, 0.24), headCol, headMat)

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
		if info.infiniteDurability then
			tool:SetAttribute("InfiniteDurability", true)
		else
			tool:SetAttribute("Durability", info.durability)
			tool:SetAttribute("MaxDurability", info.durability)
		end
		setupMelee(tool, info, id)
		if id == "Katana" then
			setupKatanaWaistSheath(tool, info)
		end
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
		local magSize = info.magSize or info.startAmmo or 6
		local loadedAmmo = math.clamp(ammoOverride or info.startAmmo or magSize, 0, magSize)
		local gunMaxDur = info.durability or 500
		tool:SetAttribute("Ammo", loadedAmmo)
		tool:SetAttribute("MagSize", magSize)
		tool:SetAttribute("ReloadTime", info.reloadTime or 1.6)
		tool:SetAttribute("ReloadingUntil", 0)
		tool:SetAttribute("Durability", gunMaxDur)
		tool:SetAttribute("MaxDurability", gunMaxDur)
		tool.Unequipped:Connect(function()
			if (tool:GetAttribute("ReloadingUntil") or 0) > 0 then
				tool:SetAttribute("ReloadingUntil", 0)
			end
		end)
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
	local stats = player:FindFirstChild("ResourceBag")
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
	playWorldSFX(player.Character and player.Character:FindFirstChild("HumanoidRootPart"), SFX.BuildHammer, 0.55, 1.18, 45)
	notice(player, "Crafted " .. info.display .. "!")
end)

-- =========================================================================
-- STOCKPILEABLE RESERVE AMMO SYSTEM (collect without owning a gun! +15/box)
-- =========================================================================
local function createAmmoStackTool(count)
	local tool = Instance.new("Tool")
	tool.Name = ("Ammo (x%d)"):format(count)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Kind", "ammo")
	tool:SetAttribute("AmmoStack", true)
	tool:SetAttribute("Quantity", count)
	tool.ToolTip = ("Gun Ammo x%d (Auto-feeds any Pistol or Shotgun)"):format(count)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.7, 0.55, 0.7)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local function aPart(name, size, relCF, col, mat, shape)
		local p = Instance.new("Part")
		p.Name = name
		if shape then p.Shape = shape end
		p.Size = size
		p.Color = col
		p.Material = mat
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = handle.CFrame * relCF
		p.Parent = tool
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- Military olive ammo tin + gleaming brass bullet tips sticking out the top
	aPart("AmmoTin", Vector3.new(0.95, 0.58, 0.62), CFrame.new(0, -0.05, 0), Color3.fromRGB(64, 78, 52), Enum.Material.Metal)
	aPart("TinLatch", Vector3.new(0.18, 0.22, 0.66), CFrame.new(0, 0.08, 0), Color3.fromRGB(42, 46, 50), Enum.Material.Metal)
	aPart("GoldStripe", Vector3.new(0.97, 0.11, 0.64), CFrame.new(0, -0.02, 0), Color3.fromRGB(214, 174, 62), Enum.Material.Metal)
	for bi = -1, 1 do
		aPart("BrassCase_" .. bi, Vector3.new(0.32, 0.14, 0.14), CFrame.new(bi * 0.24, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(206, 168, 66), Enum.Material.Metal, Enum.PartType.Cylinder)
		aPart("CopperTip_" .. bi, Vector3.new(0.14, 0.13, 0.13), CFrame.new(bi * 0.24, 0.52, 0), Color3.fromRGB(196, 114, 64), Enum.Material.Metal, Enum.PartType.Ball)
	end
	return tool
end

local function findAllAmmoStackTools(player)
	local list = {}
	for _, t in ipairs(getTools(player)) do
		if t:GetAttribute("Kind") == "ammo" then
			table.insert(list, t)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("StackIndex") or 999) < (b:GetAttribute("StackIndex") or 999)
	end)
	return list
end

-- Split ReserveAmmo cleanly into stacks of MAX 100 rounds per slot (e.g. 101 -> x100 + x1 in 2 slots!)
local function syncReserveAmmoTool(player)
	if not player or not player.Parent then
		return
	end
	local total = math.max(0, math.floor(player:GetAttribute("ReserveAmmo") or 0))
	local existing = findAllAmmoStackTools(player)
	local needed = (total > 0) and math.ceil(total / MAX_AMMO_STACK) or 0
	local bag = player:FindFirstChildOfClass("Backpack")

	for i = 1, needed do
		local stackAmt = math.min(MAX_AMMO_STACK, total - (i - 1) * MAX_AMMO_STACK)
		local tool = existing[i]
		if tool then
			tool.Name = ("Ammo (x%d)"):format(stackAmt)
			tool:SetAttribute("Quantity", stackAmt)
			tool:SetAttribute("StackIndex", i)
			tool.ToolTip = ("Gun Ammo x%d (Max %d/slot)"):format(stackAmt, MAX_AMMO_STACK)
		elseif bag then
			local nt = createAmmoStackTool(stackAmt)
			nt:SetAttribute("StackIndex", i)
			nt.ToolTip = ("Gun Ammo x%d (Max %d/slot)"):format(stackAmt, MAX_AMMO_STACK)
			nt.Parent = bag
		end
	end
	for i = needed + 1, #existing do
		if existing[i] and existing[i].Parent then
			existing[i]:Destroy()
		end
	end
end

local function setReserveAmmo(player, newVal)
	local clamped = math.max(0, math.floor(newVal or 0))
	player:SetAttribute("ReserveAmmo", clamped)
	syncReserveAmmoTool(player)
end

local function isZombieHeadHit(hitPart, zombie, hitPos)
	if not hitPart or not zombie then
		return false
	end
	if hitPart.Name == "Head" then
		return true
	end
	if hitPart.Parent and hitPart.Parent.Name == "Head" then
		return true
	end
	local head = zombie:FindFirstChild("Head")
	if head and head:IsA("BasePart") and hitPos then
		local headRadius = math.max(1.25, head.Size.Y * 0.72)
		if (hitPos - head.Position).Magnitude <= headRadius then
			return true
		end
	end
	return false
end

-- Real Gun Reload Handler (PC: R key | Mobile: RELOAD button)
reloadGunEvent.OnServerEvent:Connect(function(player)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not hum or hum.Health <= 0 or not tool or tool:GetAttribute("Kind") ~= "gun" or character:GetAttribute("Downed") then
		return
	end
	local weaponId = tool:GetAttribute("WeaponId")
	local info = WEAPONS[weaponId]
	if not info then
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	if serverNow < (tool:GetAttribute("ReloadingUntil") or 0) then
		return
	end
	local magSize = tool:GetAttribute("MagSize") or info.magSize or 6
	local loaded = tool:GetAttribute("Ammo") or 0
	if loaded >= magSize then
		return notice(player, "Magazine is already full!")
	end
	local reserve = player:GetAttribute("ReserveAmmo") or 0
	if reserve <= 0 then
		return notice(player, "No reserve ammo to reload!")
	end

	local reloadDur = info.reloadTime or 1.6
	local reloadEnd = serverNow + reloadDur
	tool:SetAttribute("ReloadDuration", reloadDur)
	tool:SetAttribute("ReloadingUntil", reloadEnd)
	playWorldSFX(character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head"), (weaponId == "Shotgun") and SFX.ShotgunReload or SFX.PistolReload, 0.72, 1.0, 50)

	task.delay(reloadDur, function()
		if not tool or not tool.Parent or tool.Parent ~= character then
			if tool and tool.Parent then
				tool:SetAttribute("ReloadingUntil", 0)
			end
			return
		end
		if not hum.Parent or hum.Health <= 0 or character:GetAttribute("Downed") then
			tool:SetAttribute("ReloadingUntil", 0)
			return
		end
		if math.abs((tool:GetAttribute("ReloadingUntil") or 0) - reloadEnd) > 0.05 then
			return
		end
		local curLoaded = tool:GetAttribute("Ammo") or 0
		local curReserve = player:GetAttribute("ReserveAmmo") or 0
		local need = math.min(math.max(0, magSize - curLoaded), curReserve)
		if need > 0 then
			tool:SetAttribute("Ammo", curLoaded + need)
			setReserveAmmo(player, curReserve - need)
		end
		tool:SetAttribute("ReloadingUntil", 0)
	end)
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
	if workspace:GetServerTimeNow() < (tool:GetAttribute("ReloadingUntil") or 0) then
		return
	end
	local now = os.clock()
	if now - (lastShot[tool] or 0) < info.cooldown then
		return
	end
	local ammo = tool:GetAttribute("Ammo") or 0
	local reserve = player:GetAttribute("ReserveAmmo") or 0
	if ammo <= 0 then
		playWorldSFX(head, SFX.GunEmpty, 0.65, 1.0, 35)
		if reserve > 0 then
			return notice(player, "Press R to Reload!")
		end
		return notice(player, "Out of ammo!")
	end
	lastShot[tool] = now
	tool:SetAttribute("Ammo", ammo - 1)
	playWorldSFX(head, (weaponId == "Shotgun") and SFX.ShotgunShot or SFX.PistolShot, (weaponId == "Shotgun") and 1.05 or 0.90, math.random(95, 105) / 100, (weaponId == "Shotgun") and 220 or 185)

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
			local isHead = isZombieHeadHit(result.Instance, zombie, result.Position)
			local headMult = isHead and (info.headshotMult or 1.75) or 1.0
			local finalDmg = math.floor(info.damage * dmgMult * headMult + 0.5)
			damageZombie(player, humanoid, finalDmg, true, result.Position, isHead)
		end
	end

	gunshotNoise:Fire(head.Position, player, info.noiseRange or 100)
	gunshotEffectEvent:FireAllClients(head.Position, hitPos, weaponId)

	-- Gun durability (500 HP -> -1 per shot!)
	local curDur = (tool:GetAttribute("Durability") or (info.durability or 500)) - 1
	tool:SetAttribute("Durability", curDur)
	if curDur <= 0 then
		playWorldSFX(head, SFX.ToolBreak, 0.85, 1.0, 55)
		notice(player, info.display .. " broke!")
		tool:Destroy()
	end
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
		local stats = player:FindFirstChild("ResourceBag")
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
			local pStats = picker:FindFirstChild("ResourceBag")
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
	elseif kind == "ammo" then
		local reserve = math.max(0, math.floor(player:GetAttribute("ReserveAmmo") or 0))
		if reserve <= 0 then
			return
		end
		local dropAmt = math.min(5, reserve)
		local dropModel, promptPart = cloneToolVisualAsGroundModel(tool, dropPos, yaw, "Dropped_Ammo")
		setReserveAmmo(player, reserve - dropAmt)
		if not dropModel or not promptPart then
			return
		end
		dropModel.Parent = droppedFolder
		Debris:AddItem(dropModel, 300)

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = ("Pick Up Ammo (+%d)"):format(dropAmt)
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptPart
		local picked = false
		prompt.Triggered:Connect(function(picker)
			if picked or not dropModel.Parent then
				return
			end
			picked = true
			setReserveAmmo(picker, (picker:GetAttribute("ReserveAmmo") or 0) + dropAmt)
			notice(picker, ("+%d Ammo (Total Reserve: %d)"):format(dropAmt, picker:GetAttribute("ReserveAmmo") or 0))
			dropModel:Destroy()
		end)
		notice(player, ("Dropped %d Ammo"):format(dropAmt))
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

hookTagPickups("AmmoSpawn", "Pick Up Ammo (+15)", true, nil, function(player)
	local amount = AMMO_PER_PICKUP
	local newTotal = (player:GetAttribute("ReserveAmmo") or 0) + amount
	setReserveAmmo(player, newTotal)
	notice(player, ("+%d Ammo (Reserve: %d)"):format(amount, newTotal))
	return true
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
		local totalStart = (lv == 1 and 6) or (lv == 2 and 18) or 24
		local magCap = WEAPONS.Pistol.magSize or 6
		giveWeapon(player, "Pistol", math.min(totalStart, magCap))
		if totalStart > magCap then
			setReserveAmmo(player, (player:GetAttribute("ReserveAmmo") or 0) + (totalStart - magCap))
		end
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
		setReserveAmmo(player, (player:GetAttribute("ReserveAmmo") or 0) + bonusAmmo)
		for _, tool in ipairs(getTools(player)) do
			if tool:GetAttribute("Kind") == "gun" then
				return
			end
		end
		giveWeapon(player, "Pistol", WEAPONS.Pistol.magSize or 6)
	end
end)

-- =========================================================================
-- OWNER-ONLY ADMIN TESTING COMMANDS (strictly locked to Owner Hina_Mahiru!)
-- =========================================================================
local ADMIN_USERNAMES = {
	["Hina_Mahiru"] = true,
}
local ADMIN_USER_IDS = {}
task.spawn(function()
	for uname in pairs(ADMIN_USERNAMES) do
		local ok, uid = pcall(function()
			return Players:GetUserIdFromNameAsync(uname)
		end)
		if ok and uid then
			ADMIN_USER_IDS[uid] = true
		end
	end
end)

local function isOwnerAdmin(player)
	if not player then
		return false
	end
	if ADMIN_USERNAMES[player.Name] or ADMIN_USER_IDS[player.UserId] then
		return true
	end
	if game.CreatorId > 0 and player.UserId == game.CreatorId then
		return true
	end
	if RunService:IsStudio() and player.UserId < 0 then
		return true
	end
	return false
end

local adminCycleControl = getOrCreateBindable("AdminCycleControl")
local adminSpawnZombieEvent = getOrCreateBindable("AdminSpawnZombie")
local adminGodPlayers = {}

local WEAPON_ALIAS_MAP = {}
for wid, info in pairs(WEAPONS) do
	WEAPON_ALIAS_MAP[string.lower(wid)] = wid
	WEAPON_ALIAS_MAP[string.lower(string.gsub(info.display, "%s+", ""))] = wid
end

local function findTeleportSpot(key)
	local low = string.lower(key or "")
	if low == "center" or low == "spawn" then
		return Vector3.new(0, 40, 0)
	end
	local landmarks = workspace:FindFirstChild("SpecialLandmarks")
	local mapNames = {
		bunker = "LabBunker",
		lab = "LabBunker",
		tower = "RadioTower",
		radio = "RadioTower",
		helipad = "Helipad",
		heli = "Helipad",
		boat = "HiddenRiverBoat",
		highway = "HighwayExit",
		exit = "HighwayExit",
		nest = "ZombieNest",
	}
	if mapNames[low] and landmarks then
		local lm = landmarks:FindFirstChild(mapNames[low])
		if lm then
			return lm:GetPivot().Position + Vector3.new(0, 6, 14)
		end
	end
	if low == "cabin" then
		local f = workspace:FindFirstChild("Cabins")
		local c = f and f:GetChildren()[1]
		if c then return c:GetPivot().Position + Vector3.new(0, 5, 14) end
	elseif low == "village" then
		local f = workspace:FindFirstChild("Villages")
		local c = f and f:GetChildren()[1]
		if c then return c:GetPivot().Position + Vector3.new(0, 5, 16) end
	elseif low == "hospital" then
		local f = workspace:FindFirstChild("CustomStructures")
		if f then
			for _, ch in ipairs(f:GetChildren()) do
				if string.find(string.lower(ch.Name), "hospital") then
					return ch:GetPivot().Position + Vector3.new(0, 6, 18)
				end
			end
		end
	end
	return nil
end

local function executeAdminCommand(player, rawMsg)
	if not isOwnerAdmin(player) or typeof(rawMsg) ~= "string" then
		return
	end
	local trimmed = string.match(rawMsg, "^%s*(.-)%s*$")
	if not trimmed or trimmed == "" then
		return
	end
	local prefix = string.sub(trimmed, 1, 1)
	if prefix == "/" or prefix == "!" then
		trimmed = string.sub(trimmed, 2)
	end
	local args = {}
	for tok in string.gmatch(trimmed, "%S+") do
		table.insert(args, tok)
	end
	local cmd = string.lower(args[1] or "")
	if cmd == "" then
		return
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if cmd == "help" or cmd == "cmds" then
		notice(player, "Commands: /admin (F4) | /fly /tp /bring /give /ammo /mats /weather /day /dusk /night /setday /spawn /clear /god /heal /speed /endingitems")
	elseif cmd == "admin" or cmd == "panel" or cmd == "cmd" or cmd == "command" then
		adminCommandEvent:FireClient(player, "TogglePanel")
	elseif cmd == "give" then
		local targetKey = string.lower(args[2] or "")
		local qty = math.clamp(tonumber(args[3]) or 1, 1, 5)
		if targetKey == "all" or targetKey == "kit" then
			for _, id in ipairs({ "Pistol", "Shotgun", "StoneAxe", "IronSword", "Flashlight", "CraftingTable", "WoodHouse", "Medkit" }) do
				giveWeapon(player, id)
			end
			setReserveAmmo(player, (player:GetAttribute("ReserveAmmo") or 0) + 90)
			notice(player, "[Admin] Granted full test loadout + 90 Ammo!")
		else
			local wid = WEAPON_ALIAS_MAP[targetKey]
			if wid then
				local given = 0
				for _ = 1, qty do
					if giveWeapon(player, wid) then
						given += 1
					end
				end
				notice(player, ("[Admin] Gave %dx %s"):format(given, WEAPONS[wid].display))
			else
				notice(player, "[Admin] Unknown item. Try: Pistol, Shotgun, StoneAxe, IronSword, Katana, Flashlight, CraftingTable, WoodHouse, Medkit, all")
			end
		end
	elseif cmd == "ammo" then
		local amt = math.clamp(tonumber(args[2]) or 60, 1, 999)
		setReserveAmmo(player, (player:GetAttribute("ReserveAmmo") or 0) + amt)
		notice(player, ("[Admin] +%d Reserve Ammo (Total: %d)"):format(amt, player:GetAttribute("ReserveAmmo") or 0))
	elseif cmd == "mats" or cmd == "materials" then
		local amt = math.clamp(tonumber(args[2]) or 50, 1, 999)
		local stats = player:FindFirstChild("ResourceBag")
		if stats then
			for _, sn in ipairs({ "Wood", "Stone", "Scrap", "Berries" }) do
				local v = stats:FindFirstChild(sn)
				if v then v.Value += amt end
			end
			notice(player, ("[Admin] +%d Wood, Stone, Scrap & Berries!"):format(amt))
		end
	elseif cmd == "weather" then
		local wMap = { sunny = "Sunny", clear = "Sunny", rainy = "Rainy", rain = "Rainy", foggy = "Foggy", fog = "Foggy", overcast = "Overcast", cloudy = "Overcast" }
		local wName = wMap[string.lower(args[2] or "")]
		if wName then
			adminCycleControl:Fire("Weather", wName)
			notice(player, "[Admin] Weather changed to: " .. wName)
		else
			notice(player, "[Admin] Usage: /weather Sunny | Rainy | Foggy | Overcast")
		end
	elseif cmd == "day" or cmd == "dusk" or cmd == "night" or cmd == "phase" or cmd == "time" then
		local pArg = (cmd == "day" or cmd == "dusk" or cmd == "night") and cmd or string.lower(args[2] or "")
		local pMap = { day = "Day", dusk = "Dusk", night = "Night" }
		local pName = pMap[pArg]
		if pName then
			adminCycleControl:Fire("Phase", pName)
			notice(player, "[Admin] Skipped phase to: " .. pName)
		else
			notice(player, "[Admin] Usage: /day | /dusk | /night")
		end
	elseif cmd == "setday" or cmd == "setnight" then
		local n = math.clamp(math.floor(tonumber(args[2]) or 1), 1, 999)
		adminCycleControl:Fire("SetDay", n)
		notice(player, ("[Admin] Set Day/Night counter to %d"):format(n))
	elseif cmd == "spawn" then
		if not root then return end
		local vMap = {
			walker = "Walker",
			runner = "Runner",
			brute = "Brute",
			boss50 = "Night50Boss",
			night50boss = "Night50Boss",
			boss100 = "Night100Boss",
			night100boss = "Night100Boss",
		}
		local vName = vMap[string.lower(args[2] or "walker")] or "Walker"
		local cnt = math.clamp(tonumber(args[3]) or 1, 1, 10)
		local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		lookFlat = (lookFlat.Magnitude > 0.05) and lookFlat.Unit or Vector3.new(0, 0, -1)
		local spawnPos = root.Position + lookFlat * 24
		adminSpawnZombieEvent:Fire(vName, spawnPos, cnt)
		notice(player, ("[Admin] Spawned %dx %s"):format(cnt, vName))
	elseif cmd == "killzombies" or cmd == "clear" or cmd == "clearzombies" then
		local killed = 0
		for _, z in ipairs(zombieFolder:GetChildren()) do
			local zh = z:FindFirstChildOfClass("Humanoid")
			if zh and zh.Health > 0 then
				zh.Health = 0
				killed += 1
			end
		end
		notice(player, ("[Admin] Cleared %d zombies!"):format(killed))
	elseif cmd == "god" then
		local nextGod = not (adminGodPlayers[player] == true)
		adminGodPlayers[player] = nextGod
		player:SetAttribute("AdminGodMode", nextGod)
		if nextGod and hum then
			hum.Health = hum.MaxHealth
			player:SetAttribute("Hunger", player:GetAttribute("MaxHunger") or 100)
		end
		notice(player, "[Admin] God Mode: " .. (nextGod and "ON" or "OFF"))
	elseif cmd == "heal" then
		if hum then
			hum.Health = hum.MaxHealth
		end
		player:SetAttribute("Hunger", player:GetAttribute("MaxHunger") or 100)
		notice(player, "[Admin] Restored 100% HP & Hunger!")
	elseif cmd == "fly" then
		local nextFly
		local arg2 = string.lower(args[2] or "")
		if arg2 == "on" or arg2 == "true" then
			nextFly = true
		elseif arg2 == "off" or arg2 == "false" then
			nextFly = false
		else
			nextFly = not (player:GetAttribute("AdminFly") == true)
		end
		local flySpd = tonumber(args[2]) or tonumber(args[3])
		if flySpd then
			player:SetAttribute("AdminFlySpeed", math.clamp(flySpd, 20, 220))
		elseif not player:GetAttribute("AdminFlySpeed") then
			player:SetAttribute("AdminFlySpeed", 72)
		end
		player:SetAttribute("AdminFly", nextFly)
		notice(player, "[Command] Fly Mode: " .. (nextFly and "ON (WASD + Space/Shift)" or "OFF"))
	elseif cmd == "speed" then
		local mult = math.clamp(tonumber(args[2]) or 1.0, 0.5, 5.0)
		player:SetAttribute("SpeedMultiplier", mult)
		notice(player, ("[Command] Speed Multiplier set to %.2fx"):format(mult))
	elseif cmd == "tp" or cmd == "teleport" then
		if not root then return end
		-- 1) /tp mouse <x> <y> <z> OR /tp <x> <y> <z>
		local isMouse = (string.lower(args[2] or "") == "mouse" or string.lower(args[2] or "") == "pos")
		local numStart = isMouse and 3 or 2
		local tx, ty, tz = tonumber(args[numStart]), tonumber(args[numStart + 1]), tonumber(args[numStart + 2])
		if tx and ty and tz then
			tx = math.clamp(tx, -1620, 1620)
			ty = math.clamp(ty, -20, 650)
			tz = math.clamp(tz, -1620, 1620)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(tx, ty + 3.5, tz)
			if not isMouse then
				notice(player, ("[Command] Teleported to (%.0f, %.0f, %.0f)"):format(tx, ty, tz))
			end
			return
		end
		-- 2) /tp <PlayerName>
		local q = string.lower(args[2] or "")
		if q ~= "" then
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") then
					if string.find(string.lower(other.Name), q, 1, true) or string.find(string.lower(other.DisplayName), q, 1, true) then
						local oPos = other.Character.HumanoidRootPart.Position
						root.AssemblyLinearVelocity = Vector3.zero
						root.CFrame = CFrame.new(oPos + Vector3.new(3.5, 2.5, 0))
						notice(player, "[Command] Teleported to player: " .. other.DisplayName)
						return
					end
				end
			end
		end
		-- 3) /tp <Landmark>
		local dest = findTeleportSpot(args[2])
		if dest then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(dest)
			notice(player, "[Command] Teleported to " .. tostring(args[2]))
		else
			notice(player, "[Command] Usage: /tp <Place | Player | X Y Z>")
		end
	elseif cmd == "bring" then
		if not root then return end
		local q = string.lower(args[2] or "")
		local brought = 0
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") then
				if q == "all" or (q ~= "" and (string.find(string.lower(other.Name), q, 1, true) or string.find(string.lower(other.DisplayName), q, 1, true))) then
					other.Character.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
					other.Character.HumanoidRootPart.CFrame = root.CFrame * CFrame.new(4 + brought * 2.5, 2, -4)
					brought += 1
				end
			end
		end
		notice(player, brought > 0 and ("[Command] Brought %d player(s) to you!"):format(brought) or "[Command] Player not found for /bring")
	elseif cmd == "endingitems" then
		local es = ReplicatedStorage:FindFirstChild("EndingState")
		if es then
			es:SetAttribute("BlueprintSeen", true)
			es:SetAttribute("RadioParts", 6)
			es:SetAttribute("Fuel", 10)
			es:SetAttribute("Paddles", 2)
			es:SetAttribute("EngineParts", 2)
			es:SetAttribute("MapPieces", 8)
			es:SetAttribute("Keycards", 4)
			notice(player, "[Admin] Granted all Escape Ending items!")
		end
	end
end

adminCommandEvent.OnServerEvent:Connect(function(player, cmdStr)
	executeAdminCommand(player, cmdStr)
end)

-- Keep God Mode players invincible (full HP & Hunger)
task.spawn(function()
	while true do
		task.wait(0.25)
		for p, on in pairs(adminGodPlayers) do
			if on and p.Parent then
				local c = p.Character
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 and h.Health < h.MaxHealth then
					h.Health = h.MaxHealth
				end
				p:SetAttribute("Hunger", p:GetAttribute("MaxHunger") or 100)
			else
				adminGodPlayers[p] = nil
			end
		end
	end
end)

local function guardBackpack(player)
	if isOwnerAdmin(player) then
		player:SetAttribute("IsOwnerAdmin", true)
		player.Chatted:Connect(function(msg)
			local first = string.sub(msg or "", 1, 1)
			if first == "/" or first == "!" then
				executeAdminCommand(player, msg)
			end
		end)
	end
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
		task.delay(0.3, function()
			if player.Parent then
				syncReserveAmmoTool(player)
			end
		end)
	end
	if player:GetAttribute("ReserveAmmo") == nil then
		player:SetAttribute("ReserveAmmo", 0)
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook)
	end
end

Players.PlayerRemoving:Connect(function(player)
	adminGodPlayers[player] = nil
end)

Players.PlayerAdded:Connect(guardBackpack)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(guardBackpack, player)
end

Players.PlayerRemoving:Connect(function(player)
	welcomedPlayers[player] = nil
	lastDropTime[player] = nil
end)
