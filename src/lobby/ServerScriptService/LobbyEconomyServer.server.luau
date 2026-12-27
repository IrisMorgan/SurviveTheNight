-- LobbyEconomyServer (Script)
-- Location: Place "Lobby" > ServerScriptService
-- Features:
--   - Persistent Amethyst currency, owned classes, class levels (Lv.1-3), quest progress & achievements
--   - MarketplaceService Developer Product purchases with idempotent ProcessReceipt deduplication

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DATA_STORE_NAME = "SurviveTheNight_PlayerData_v1"
local RECEIPT_STORE_NAME = "SurviveTheNight_Receipts_v1"
local dataStore = nil
local receiptStore = nil
pcall(function()
	dataStore = DataStoreService:GetDataStore(DATA_STORE_NAME)
	receiptStore = DataStoreService:GetDataStore(RECEIPT_STORE_NAME)
end)

-- =========================================================================
-- DEVELOPER PRODUCTS CONFIG (Paste your Roblox Developer Product IDs here!)
-- Create 4 Developer Products in Creator Dashboard > Monetization > Developer Products
-- =========================================================================
local TOPUP_PACKS = {
	{ id = "Pack50",   productId = 0, amount = 50,   robux = 49,  tag = "Starter" },
	{ id = "Pack150",  productId = 0, amount = 150,  robux = 129, tag = "Popular" },
	{ id = "Pack400",  productId = 0, amount = 400,  robux = 299, tag = "Best Value" },
	{ id = "Pack1000", productId = 0, amount = 1000, robux = 699, tag = "Mega +25%" },
}

local PACK_BY_ID = {}
local PACK_BY_PRODUCT_ID = {}
for _, pack in ipairs(TOPUP_PACKS) do
	PACK_BY_ID[pack.id] = pack
	if pack.productId and pack.productId > 0 then
		PACK_BY_PRODUCT_ID[pack.productId] = pack
	end
end

-- =========================================================================
-- CLASSES & 3-LEVEL CUMULATIVE QUEST PROGRESSION
-- =========================================================================
local HUNTER_WEAPONS = {
	Sword = true,
	Spear = true,
	Blade = true,
}
local HUNTER_SWITCH_COST = 100

local CLASSES = {
	{
		id = "Survivor", name = "Survivor", price = 0, order = 1,
		questLabel = "Survive Nights",
		lv2Req = 30, lv3Req = 80,
		levels = {
			"Lv.1: Balanced starter + 2 Berries.",
			"Lv.2: Starts with Wood Club & 115 Max Stamina.",
			"Lv.3: +10% Speed & starts with a lit Torch.",
		},
	},
	{
		id = "Lumberjack", name = "Lumberjack", price = 50, order = 2,
		questLabel = "Chop Trees",
		lv2Req = 40, lv3Req = 100,
		levels = {
			"Lv.1: Starts with Wood Axe (+1 chop power).",
			"Lv.2: Upgrades starter weapon to Stone Axe.",
			"Lv.3: +15% faster axe swing speed & +2 chop power.",
		},
	},
	{
		id = "Hunter", name = "Hunter", price = 180, order = 3,
		questLabel = "Kill Zombies",
		lv2Req = 100, lv3Req = 200,
		levels = {
			"Lv.1: +8% speed. Choose Sword, Spear, or Blade!",
			"Lv.2: Starts with your chosen Hunter weapon & +12% speed.",
			"Lv.3: +15% speed & chosen weapon deals +10 bonus DMG.",
		},
	},
	{
		id = "Soldier", name = "Soldier", price = 300, order = 4,
		questLabel = "Gun Kills",
		lv2Req = 75, lv3Req = 190,
		levels = {
			"Lv.1: Starts with Pistol (6 ammo).",
			"Lv.2: Starts with Pistol + 12 reserve ammo (18 total).",
			"Lv.3: Starts with 24 ammo & +15% gun damage.",
		},
	},
	{
		id = "Samurai", name = "Samurai", price = 600, order = 5,
		questLabel = "Kill Zombies",
		lv2Req = 120, lv3Req = 250,
		levels = {
			"Lv.1: Starts with Katana (38 DMG, long reach) & +10% speed.",
			"Lv.2: +15% faster Katana swing speed & 115 Max HP.",
			"Lv.3: +15 Katana bonus DMG (53 DMG) & +15% speed.",
		},
	},
	{
		id = "Assassin", name = "Assassin", price = 750, order = 6,
		questLabel = "Kill Zombies",
		lv2Req = 120, lv3Req = 250,
		levels = {
			"Lv.1: Starts with Assassin Knife (ultra-fast), +15% speed & 125 Stamina.",
			"Lv.2: +20% speed & 35% Critical Strike chance (1.75x DMG).",
			"Lv.3: +25% speed, 50% Crit chance (2.0x DMG) & +10 Knife DMG.",
		},
	},
	{
		id = "Medic", name = "Medic", price = 800, order = 7,
		questLabel = "Heal / Revive Points",
		lv2Req = 70, lv3Req = 180,
		levels = {
			"Lv.1: 110 Max HP, 9s revive (normal 10s), starts with 1 Bandage.",
			"Lv.2: 120 Max HP, 8s revive, starts with 2 Bandages.",
			"Lv.3: 7s revive at 25% HP, +15 Medicine heal, 2 Bandages + 1 Medkit.",
		},
	},
}

local CLASS_MAP = {}
for _, c in ipairs(CLASSES) do
	CLASS_MAP[c.id] = c
end

local ACHIEVEMENTS = {
	{ id = "FirstCamp", name = "First Steps", desc = "Enter the Survive the Night lobby camp for the first time.", reward = 25, order = 1 },
	{ id = "Survive1", name = "First Dawn", desc = "Survive Night 1 in the forest.", reward = 40, order = 2 },
	{ id = "FirstClass", name = "Geared Up", desc = "Unlock at least 1 survival class.", reward = 30, order = 3 },
	{ id = "Survive10", name = "Forest Veteran", desc = "Survive 10 nights in a single run.", reward = 100, order = 4 },
	{ id = "TeamPlayer", name = "Stronger Together", desc = "Enter the forest with a party.", reward = 35, order = 5 },
	{ id = "Survive100", name = "100-Night Legend", desc = "Survive 100 nights to unlock the Forest Survivor ending.", reward = 300, order = 6 },
}

local ACH_MAP = {}
for _, a in ipairs(ACHIEVEMENTS) do
	ACH_MAP[a.id] = a
end

local remotes = ReplicatedStorage:FindFirstChild("LobbyRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "LobbyRemotes"
	remotes.Parent = ReplicatedStorage
end

local function makeRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local economyAction = makeRemote("EconomyAction")
local economyState = makeRemote("EconomyState")
local openClassShopEvent = makeRemote("OpenClassShop")
local lobbyNotice = makeRemote("LobbyNotice")

local playerData = {}

local function defaultClassLevels()
	local t = {}
	for _, c in ipairs(CLASSES) do
		t[c.id] = 1
	end
	return t
end

local function defaultClassProgress()
	local t = {}
	for _, c in ipairs(CLASSES) do
		t[c.id] = 0
	end
	return t
end

local function defaultData()
	return {
		amethyst = 0,
		ownedClasses = { Survivor = true },
		equippedClass = "Survivor",
		hunterWeapon = "",
		classLevels = defaultClassLevels(),
		classProgress = defaultClassProgress(),
		unlockedAch = { FirstCamp = true },
		claimedAch = {},
	}
end

local function normalizeData(saved)
	local data = defaultData()
	if type(saved) == "table" then
		data.amethyst = tonumber(saved.amethyst) or 0
		data.ownedClasses = type(saved.ownedClasses) == "table" and saved.ownedClasses or { Survivor = true }
		data.ownedClasses.Survivor = true
		data.equippedClass = CLASS_MAP[saved.equippedClass] and saved.equippedClass or "Survivor"
		data.hunterWeapon = HUNTER_WEAPONS[saved.hunterWeapon] and saved.hunterWeapon or ""
		data.unlockedAch = type(saved.unlockedAch) == "table" and saved.unlockedAch or {}
		data.unlockedAch.FirstCamp = true
		data.claimedAch = type(saved.claimedAch) == "table" and saved.claimedAch or {}
		if type(saved.classLevels) == "table" then
			for id, lv in pairs(saved.classLevels) do
				if CLASS_MAP[id] then
					data.classLevels[id] = math.clamp(math.floor(tonumber(lv) or 1), 1, 3)
				end
			end
		end
		if type(saved.classProgress) == "table" then
			for id, prog in pairs(saved.classProgress) do
				if CLASS_MAP[id] then
					data.classProgress[id] = math.max(0, math.floor(tonumber(prog) or 0))
				end
			end
		end
	end
	return data
end

local function loadData(player)
	local data = defaultData()
	if dataStore then
		local ok, saved = pcall(function()
			return dataStore:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data = normalizeData(saved)
		end
	end
	playerData[player] = data
	player:SetAttribute("EquippedClass", data.equippedClass)
	player:SetAttribute("ClassLevel", data.classLevels[data.equippedClass] or 1)
	player:SetAttribute("HunterWeapon", data.hunterWeapon or "")
	player:SetAttribute("Amethyst", data.amethyst)
	return data
end

local function saveData(player)
	local data = playerData[player]
	if not data or not dataStore then
		return
	end
	pcall(function()
		dataStore:SetAsync("u_" .. player.UserId, data)
	end)
end

local function sendState(player)
	local data = playerData[player]
	if not data then
		return
	end
	local eqLv = data.classLevels[data.equippedClass] or 1
	player:SetAttribute("EquippedClass", data.equippedClass)
	player:SetAttribute("ClassLevel", eqLv)
	player:SetAttribute("HunterWeapon", data.hunterWeapon or "")
	player:SetAttribute("Amethyst", data.amethyst)
	economyState:FireClient(player, {
		amethyst = data.amethyst,
		ownedClasses = data.ownedClasses,
		equippedClass = data.equippedClass,
		hunterWeapon = data.hunterWeapon or "",
		hunterSwitchCost = HUNTER_SWITCH_COST,
		classLevels = data.classLevels,
		classProgress = data.classProgress,
		unlockedAch = data.unlockedAch,
		claimedAch = data.claimedAch,
		classes = CLASSES,
		achievements = ACHIEVEMENTS,
		topupPacks = TOPUP_PACKS,
	})
end

-- =========================================================================
-- MARKETPLACESERVICE DEVELOPER PRODUCT RECEIPT HANDLER (IDEMPOTENT)
-- =========================================================================
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local pack = PACK_BY_PRODUCT_ID[receiptInfo.ProductId]
	if not pack then
		warn("Unknown Developer ProductId in ProcessReceipt:", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptKey = tostring(receiptInfo.PlayerId) .. "_" .. tostring(receiptInfo.PurchaseId)

	-- 1. Check if this PurchaseId was already granted
	if receiptStore then
		local okCheck, alreadyGranted = pcall(function()
			return receiptStore:GetAsync(receiptKey)
		end)
		if not okCheck then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if alreadyGranted then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	-- 2. Atomically credit Amethyst in player DataStore
	local newBalance = nil
	if dataStore then
		local okUpdate, err = pcall(function()
			dataStore:UpdateAsync("u_" .. receiptInfo.PlayerId, function(old)
				local d = normalizeData(old)
				d.amethyst += pack.amount
				newBalance = d.amethyst
				return d
			end)
		end)
		if not okUpdate then
			warn("Failed to credit Amethyst in ProcessReceipt:", err)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end

	-- 3. Record processed receipt so retries never double-credit
	if receiptStore then
		pcall(function()
			receiptStore:SetAsync(receiptKey, true)
		end)
	end

	-- 4. Update live in-server player state & notify client
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if player and playerData[player] then
		if newBalance then
			playerData[player].amethyst = newBalance
		else
			playerData[player].amethyst += pack.amount
		end
		sendState(player)
		lobbyNotice:FireClient(player, ("Purchased +%d Amethyst! Thank you!"):format(pack.amount))
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local unlockAchBindable = Instance.new("BindableEvent")
unlockAchBindable.Name = "UnlockAchievement"
unlockAchBindable.Parent = ReplicatedStorage
unlockAchBindable.Event:Connect(function(player, achId)
	local data = playerData[player]
	if data and ACH_MAP[achId] and not data.unlockedAch[achId] then
		data.unlockedAch[achId] = true
		sendState(player)
	end
end)

economyAction.OnServerEvent:Connect(function(player, action, id)
	local data = playerData[player]
	if not data then
		return
	end
	if action == "Refresh" then
		sendState(player)
	elseif action == "BuyOrEquipClass" and typeof(id) == "string" then
		local info = CLASS_MAP[id]
		if not info then
			return
		end
		if data.ownedClasses[id] then
			data.equippedClass = id
			local lv = data.classLevels[id] or 1
			local title = (id == "Hunter" and data.hunterWeapon ~= "") and (data.hunterWeapon .. " Hunter") or info.name
			lobbyNotice:FireClient(player, ("Equipped %s (Lv.%d)"):format(title, lv))
			sendState(player)
			return
		end
		if data.amethyst < info.price then
			lobbyNotice:FireClient(player, ("Not enough Amethyst (Need %d)"):format(info.price))
			return
		end
		data.amethyst -= info.price
		data.ownedClasses[id] = true
		data.equippedClass = id
		data.classLevels[id] = data.classLevels[id] or 1
		data.classProgress[id] = data.classProgress[id] or 0
		data.unlockedAch.FirstClass = true
		if id == "Hunter" then
			lobbyNotice:FireClient(player, "Unlocked Hunter! Pick your weapon (Sword, Spear, or Blade) for free!")
		else
			lobbyNotice:FireClient(player, ("Unlocked & equipped %s (Lv.1)!"):format(info.name))
		end
		sendState(player)
	elseif action == "SelectHunterWeapon" and typeof(id) == "string" then
		if not data.ownedClasses.Hunter then
			lobbyNotice:FireClient(player, "Unlock Hunter class first!")
			return
		end
		if not HUNTER_WEAPONS[id] then
			return
		end
		if data.hunterWeapon == id then
			lobbyNotice:FireClient(player, ("Already specialized as %s Hunter!"):format(id))
			return
		end
		if data.hunterWeapon ~= "" then
			if data.amethyst < HUNTER_SWITCH_COST then
				lobbyNotice:FireClient(player, ("Need %d Amethyst to change Hunter weapon!"):format(HUNTER_SWITCH_COST))
				return
			end
			data.amethyst -= HUNTER_SWITCH_COST
			data.hunterWeapon = id
			lobbyNotice:FireClient(player, ("Changed to %s Hunter (-%d Amethyst)!"):format(id, HUNTER_SWITCH_COST))
		else
			data.hunterWeapon = id
			lobbyNotice:FireClient(player, ("Specialized as %s Hunter!"):format(id))
		end
		sendState(player)
	elseif action == "ClaimAchievement" and typeof(id) == "string" then
		local ach = ACH_MAP[id]
		if not ach then
			return
		end
		if not data.unlockedAch[id] then
			lobbyNotice:FireClient(player, "Achievement not unlocked yet.")
			return
		end
		if data.claimedAch[id] then
			return
		end
		data.claimedAch[id] = true
		data.amethyst += ach.reward
		lobbyNotice:FireClient(player, ("Claimed +%d Amethyst from %s!"):format(ach.reward, ach.name))
		sendState(player)
	elseif (action == "PromptTopUp" or action == "TopUpNotice") and typeof(id) == "string" then
		local pack = PACK_BY_ID[id]
		if not pack then
			lobbyNotice:FireClient(player, "Invalid Amethyst pack.")
			return
		end
		if pack.productId and pack.productId > 0 then
			local ok, err = pcall(function()
				MarketplaceService:PromptProductPurchase(player, pack.productId)
			end)
			if not ok then
				warn("PromptProductPurchase failed:", err)
				lobbyNotice:FireClient(player, "Purchase prompt failed. Try again later.")
			end
		else
			lobbyNotice:FireClient(player, ("Pack +%d Amethyst (%d R$) — Set productId in LobbyEconomyServer to enable Robux checkout."):format(pack.amount, pack.robux))
		end
	end
end)

task.spawn(function()
	local classPad = workspace:WaitForChild("ClassShopPad", 15)
	local centerPart = classPad and (classPad:FindFirstChild("TriggerZone") or classPad:FindFirstChild("OuterRing"))
	if not centerPart then
		return
	end
	local insidePad = {}
	while true do
		local center = centerPart.Position
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local dx = root.Position.X - center.X
				local dz = root.Position.Z - center.Z
				local isIn = (dx * dx + dz * dz) <= (6.8 * 6.8) and math.abs(root.Position.Y - center.Y) <= 8
				if isIn and not insidePad[player] then
					insidePad[player] = true
					openClassShopEvent:FireClient(player)
				elseif not isIn and insidePad[player] then
					insidePad[player] = nil
				end
			else
				insidePad[player] = nil
			end
		end
		task.wait(0.15)
	end
end)

local function onPlayerAdded(player)
	loadData(player)
	sendState(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		saveData(p)
	end
end)
