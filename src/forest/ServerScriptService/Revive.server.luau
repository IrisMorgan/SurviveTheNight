-- Revive (Script)
-- Location: Place "Forest" > ServerScriptService
-- Features:
--   - Loads Equipped Lobby Class + Class Level (1-3) & Quest Progress from TeleportData / DataStore
--   - Live quest progression & mid-run Class Level Ups (saved back to SurviveTheNight_PlayerData_v1!)
--   - Medic Lv.1 (110 HP, 3s revive), Lv.2 (120 HP, 2s revive), Lv.3 (50% revive HP, +25 Berry heal)
--   - ToggleFlashlight toggles the SpotLight on a scavenged Flashlight Tool (no default free flashlight!)
--   - 0 HP = Downed (60s bleed-out bar) & Team Wipe Game Over (Lobby / Play Again preserving classes & levels)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")

local BLEED_OUT_SECONDS = 60
local DEFAULT_REVIVE_HOLD = 10
local DEFAULT_REVIVE_HEALTH = 0.05

local LOBBY_PLACE_ID = 90620116842428
local FOREST_PLACE_ID = 114549224382765
local AUTO_RETURN_SECONDS = 5

local DATA_STORE_NAME = "SurviveTheNight_PlayerData_v1"
local dataStore = nil
pcall(function()
	dataStore = DataStoreService:GetDataStore(DATA_STORE_NAME)
end)

local HUNTER_WEAPONS = {
	Sword = true,
	Spear = true,
	Blade = true,
}

local CLASS_QUESTS = {
	Survivor = {
		questType = "SurviveNight",
		questLabel = "Survive Nights",
		lv2Req = 30,
		lv3Req = 80,
		lv2Reward = "Wood Club + 115 Max Stamina",
		lv3Reward = "+10% Speed + Lit Torch",
	},
	Lumberjack = {
		questType = "ChopTree",
		questLabel = "Chop Trees",
		lv2Req = 40,
		lv3Req = 100,
		lv2Reward = "Upgraded to Stone Axe",
		lv3Reward = "+15% Faster Swing & +2 Chop Power",
	},
	Medic = {
		questType = "HealOrRevive",
		questLabel = "Heal / Revive",
		lv2Req = 70,
		lv3Req = 180,
		lv2Reward = "120 Max HP, 8s Revive & 2 Bandages",
		lv3Reward = "7s Revive (25% HP), +15 Medicine Heal & Medkit",
	},
	Hunter = {
		questType = "KillZombie",
		questLabel = "Kill Zombies",
		lv2Req = 100,
		lv3Req = 200,
		lv2Reward = "Starter Hunter Weapon & +12% Speed",
		lv3Reward = "+15% Speed & +10 Chosen Weapon DMG",
	},
	Soldier = {
		questType = "GunKillZombie",
		questLabel = "Gun Kills",
		lv2Req = 75,
		lv3Req = 190,
		lv2Reward = "Pistol + 12 Reserve Ammo (18)",
		lv3Reward = "24 Ammo & +15% Gun DMG",
	},
	Samurai = {
		questType = "KillZombie",
		questLabel = "Kill Zombies",
		lv2Req = 120,
		lv3Req = 250,
		lv2Reward = "+15% Katana Swing Speed & 115 Max HP",
		lv3Reward = "+15 Katana Bonus DMG & +15% Speed",
	},
	Assassin = {
		questType = "KillZombie",
		questLabel = "Kill Zombies",
		lv2Req = 120,
		lv3Req = 250,
		lv2Reward = "+20% Speed & 35% Crit Strike (1.75x)",
		lv3Reward = "+25% Speed, 50% Crit (2.0x) & +10 Knife DMG",
	},
}

local phase = ReplicatedStorage:WaitForChild("Phase")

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

local gameOverEvent = getOrCreateRemote("GameOverState")
local gameOverAction = getOrCreateRemote("GameOverAction")
local noticeEvent = getOrCreateRemote("Notice")
local toggleFlashlightEvent = getOrCreateRemote("ToggleFlashlight")
getOrCreateRemote("GunshotEffect")
getOrCreateRemote("OpenCrafting")

local function getOrCreateBindable(name)
	local b = ServerStorage:FindFirstChild(name)
	if not b then
		b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = ServerStorage
	end
	return b
end

local classProgressEvent = getOrCreateBindable("ClassProgressEvent")
local classLevelUpEvent = getOrCreateBindable("ClassLevelUpEvent")

local gameOver = false
local teleportStarted = false

-- Runtime cache: [Player] = { classId, hunterWeapon, levels = {...}, progress = {...}, dirty = bool }
local playerProfiles = {}

local function applyClassAttributes(player, profile)
	local cls = profile.classId
	local lv = math.clamp(profile.levels[cls] or 1, 1, 3)
	local prog = profile.progress[cls] or 0
	local q = CLASS_QUESTS[cls] or CLASS_QUESTS.Survivor
	local hw = profile.hunterWeapon or ""

	local displayName = cls
	if cls == "Hunter" and HUNTER_WEAPONS[hw] then
		displayName = hw .. " Hunter"
	end

	local maxHp = 100
	local speedMult = 1.0
	local maxStamina = 100
	local chopBonus = 0
	local swingSpeedMult = 1.0
	local meleeSwingMult = 1.0
	local reviveHold = DEFAULT_REVIVE_HOLD
	local reviveHpFrac = DEFAULT_REVIVE_HEALTH
	local medicineBonus = 0
	local hunterWeaponBonus = 0
	local samuraiKatanaBonus = 0
	local assassinKnifeBonus = 0
	local assassinCritChance = 0
	local assassinCritMult = 1.0
	local gunDmgMult = 1.0

	if cls == "Survivor" then
		if lv >= 2 then
			maxStamina = 115
		end
		if lv >= 3 then
			speedMult = 1.10
		end
	elseif cls == "Lumberjack" then
		chopBonus = (lv >= 3) and 2 or 1
		if lv >= 3 then
			swingSpeedMult = 0.85
		end
	elseif cls == "Medic" then
		maxHp = (lv >= 2) and 120 or 110
		reviveHold = (lv == 1 and 9) or (lv == 2 and 8) or 7
		reviveHpFrac = (lv >= 3) and 0.25 or DEFAULT_REVIVE_HEALTH
		medicineBonus = (lv >= 3) and 15 or 0
	elseif cls == "Hunter" then
		speedMult = (lv == 1 and 1.08) or (lv == 2 and 1.12) or 1.15
		if lv >= 3 then
			hunterWeaponBonus = 10
		end
	elseif cls == "Soldier" then
		if lv >= 3 then
			gunDmgMult = 1.15
		end
	elseif cls == "Samurai" then
		speedMult = (lv >= 3) and 1.15 or 1.10
		if lv >= 2 then
			maxHp = 115
			meleeSwingMult = 0.85
		end
		if lv >= 3 then
			samuraiKatanaBonus = 15
		end
	elseif cls == "Assassin" then
		maxStamina = 125
		speedMult = (lv == 1 and 1.15) or (lv == 2 and 1.20) or 1.25
		if lv == 2 then
			assassinCritChance = 0.35
			assassinCritMult = 1.75
		elseif lv >= 3 then
			assassinCritChance = 0.50
			assassinCritMult = 2.0
			assassinKnifeBonus = 10
		end
	end

	local nextTarget = (lv == 1 and q.lv2Req) or (lv == 2 and q.lv3Req) or 0

	player:SetAttribute("EquippedClass", cls)
	player:SetAttribute("ClassDisplayName", displayName)
	player:SetAttribute("HunterWeapon", hw)
	player:SetAttribute("ClassLevel", lv)
	player:SetAttribute("ClassQuestProgress", prog)
	player:SetAttribute("ClassQuestTarget", nextTarget)
	player:SetAttribute("ClassQuestLabel", q.questLabel)
	player:SetAttribute("ClassMaxHP", maxHp)
	player:SetAttribute("SpeedMultiplier", speedMult)
	player:SetAttribute("MaxStamina", maxStamina)
	player:SetAttribute("ChopBonus", chopBonus)
	player:SetAttribute("SwingSpeedMult", swingSpeedMult)
	player:SetAttribute("MeleeSwingSpeedMult", meleeSwingMult)
	player:SetAttribute("ReviveHoldSeconds", reviveHold)
	player:SetAttribute("ReviveHealthFrac", reviveHpFrac)
	player:SetAttribute("MedicineBonusHeal", medicineBonus)
	player:SetAttribute("HunterWeaponDamageBonus", hunterWeaponBonus)
	player:SetAttribute("SamuraiKatanaBonus", samuraiKatanaBonus)
	player:SetAttribute("AssassinKnifeBonus", assassinKnifeBonus)
	player:SetAttribute("AssassinCritChance", assassinCritChance)
	player:SetAttribute("AssassinCritMult", assassinCritMult)
	player:SetAttribute("GunDamageMult", gunDmgMult)
	player:SetAttribute("ClassLoaded", true)

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and not char:GetAttribute("Downed") then
		if hum.MaxHealth ~= maxHp then
			local diff = maxHp - hum.MaxHealth
			hum.MaxHealth = maxHp
			if diff > 0 then
				hum.Health = math.min(maxHp, hum.Health + diff)
			end
		end
	end
end

local function saveClassProgress(player)
	local profile = playerProfiles[player]
	if not profile or not profile.dirty or not dataStore then
		return
	end
	profile.dirty = false
	pcall(function()
		dataStore:UpdateAsync("u_" .. player.UserId, function(old)
			local d = type(old) == "table" and old or {
				amethyst = 0,
				ownedClasses = { Survivor = true },
				equippedClass = profile.classId,
				hunterWeapon = profile.hunterWeapon or "",
				unlockedAch = { FirstCamp = true },
				claimedAch = {},
			}
			d.classLevels = type(d.classLevels) == "table" and d.classLevels or {}
			d.classProgress = type(d.classProgress) == "table" and d.classProgress or {}
			for id, lv in pairs(profile.levels) do
				d.classLevels[id] = math.max(d.classLevels[id] or 1, lv)
			end
			for id, pr in pairs(profile.progress) do
				d.classProgress[id] = math.max(d.classProgress[id] or 0, pr)
			end
			return d
		end)
	end)
end

local function resolvePlayerProfile(player)
	local chosen = nil
	local tpLevel = nil
	local tpHunterWeapon = nil

	local okJoin, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if okJoin and type(joinData) == "table" and type(joinData.TeleportData) == "table" then
		local td = joinData.TeleportData
		if type(td.classes) == "table" then
			local fromTp = td.classes[tostring(player.UserId)]
			if CLASS_QUESTS[fromTp] then
				chosen = fromTp
			end
		end
		if type(td.classLevels) == "table" then
			local l = tonumber(td.classLevels[tostring(player.UserId)])
			if l then
				tpLevel = math.clamp(math.floor(l), 1, 3)
			end
		end
		if type(td.hunterWeapons) == "table" then
			local w = td.hunterWeapons[tostring(player.UserId)]
			if HUNTER_WEAPONS[w] then
				tpHunterWeapon = w
			end
		end
	end

	local levels = { Survivor = 1, Lumberjack = 1, Medic = 1, Hunter = 1, Soldier = 1, Samurai = 1, Assassin = 1 }
	local progress = { Survivor = 0, Lumberjack = 0, Medic = 0, Hunter = 0, Soldier = 0, Samurai = 0, Assassin = 0 }
	local savedWeapon = ""
	local amethystBal = 0

	if dataStore then
		local okDs, saved = pcall(function()
			return dataStore:GetAsync("u_" .. player.UserId)
		end)
		if okDs and type(saved) == "table" then
			amethystBal = math.max(0, math.floor(tonumber(saved.amethyst) or 0))
			if not chosen and CLASS_QUESTS[saved.equippedClass] then
				chosen = saved.equippedClass
			end
			if HUNTER_WEAPONS[saved.hunterWeapon] then
				savedWeapon = saved.hunterWeapon
			end
			if type(saved.classLevels) == "table" then
				for id, v in pairs(saved.classLevels) do
					if CLASS_QUESTS[id] then
						levels[id] = math.clamp(math.floor(tonumber(v) or 1), 1, 3)
					end
				end
			end
			if type(saved.classProgress) == "table" then
				for id, v in pairs(saved.classProgress) do
					if CLASS_QUESTS[id] then
						progress[id] = math.max(0, math.floor(tonumber(v) or 0))
					end
				end
			end
		end
	end

	chosen = chosen or "Survivor"
	if tpLevel and tpLevel > (levels[chosen] or 1) then
		levels[chosen] = tpLevel
	end

	local profile = {
		classId = chosen,
		hunterWeapon = tpHunterWeapon or savedWeapon,
		levels = levels,
		progress = progress,
		dirty = false,
	}
	playerProfiles[player] = profile
	player:SetAttribute("Amethyst", amethystBal)
	applyClassAttributes(player, profile)
	return profile
end

-- Quest Progress Listener for all 5 classes
classProgressEvent.Event:Connect(function(player, questType, amount)
	if not player or not player.Parent then
		return
	end
	local profile = playerProfiles[player]
	if not profile then
		return
	end
	local cls = profile.classId
	local q = CLASS_QUESTS[cls]
	if not q or q.questType ~= questType then
		return
	end
	local lv = profile.levels[cls] or 1
	if lv >= 3 then
		return
	end

	local add = math.max(1, math.floor(tonumber(amount) or 1))
	profile.progress[cls] = (profile.progress[cls] or 0) + add
	profile.dirty = true

	local newLv = lv
	if lv < 2 and profile.progress[cls] >= q.lv2Req then
		newLv = 2
	end
	if newLv < 3 and profile.progress[cls] >= q.lv3Req then
		newLv = 3
	end

	if newLv > lv then
		profile.levels[cls] = newLv
		applyClassAttributes(player, profile)
		local rewardText = (newLv == 2) and q.lv2Reward or q.lv3Reward
		noticeEvent:FireClient(player, ("CLASS LEVEL UP! %s Lv.%d: %s"):format(cls, newLv, rewardText))
		classLevelUpEvent:Fire(player, cls, newLv)
		task.spawn(saveClassProgress, player)
	else
		applyClassAttributes(player, profile)
	end
end)

local function isStanding(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and not character:GetAttribute("Downed")
end

local function teleportAllToLobby()
	if teleportStarted then
		return
	end
	teleportStarted = true
	for _, p in ipairs(Players:GetPlayers()) do
		saveClassProgress(p)
	end
	local list = Players:GetPlayers()
	if #list == 0 then
		return
	end
	gameOverEvent:FireAllClients("Teleporting", "Returning to Lobby...")
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(LOBBY_PLACE_ID, Players:GetPlayers())
		end)
		if ok then
			return
		end
		warn("Teleport to Lobby attempt " .. attempt .. " failed:", err)
		task.wait(1.5)
	end
	teleportStarted = false
end

local function teleportAllPlayAgain()
	if teleportStarted then
		return
	end
	teleportStarted = true
	local list = Players:GetPlayers()
	if #list == 0 then
		return
	end
	for _, p in ipairs(list) do
		saveClassProgress(p)
	end
	gameOverEvent:FireAllClients("Teleporting", "Starting New Run...")
	local classTable = {}
	local levelTable = {}
	local hunterWeaponTable = {}
	for _, p in ipairs(list) do
		classTable[tostring(p.UserId)] = p:GetAttribute("EquippedClass") or "Survivor"
		levelTable[tostring(p.UserId)] = p:GetAttribute("ClassLevel") or 1
		hunterWeaponTable[tostring(p.UserId)] = p:GetAttribute("HunterWeapon") or ""
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({
		maxPlayers = #list,
		classes = classTable,
		classLevels = levelTable,
		hunterWeapons = hunterWeaponTable,
	})
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(FOREST_PLACE_ID, Players:GetPlayers(), options)
		end)
		if ok then
			return
		end
		warn("Play Again teleport attempt " .. attempt .. " failed:", err)
		task.wait(1.5)
	end
	teleportStarted = false
end

gameOverAction.OnServerEvent:Connect(function(_player, choice)
	if not gameOver or teleportStarted then
		return
	end
	if choice == "Lobby" then
		task.spawn(teleportAllToLobby)
	elseif choice == "PlayAgain" then
		task.spawn(teleportAllPlayAgain)
	end
end)

-- Flashlight Toggle (ONLY works when holding a scavenged Flashlight Tool!)
local function setFlashlightToolState(tool, enabled)
	if not tool or tool:GetAttribute("Kind") ~= "flashlight" then
		return
	end
	local bat = tool:GetAttribute("Battery")
	local isOn = (enabled == true) and (bat == nil or bat > 0)
	local spot = tool:FindFirstChild("FlashlightBeam", true)
	if spot and spot:IsA("SpotLight") then
		spot.Enabled = isOn
	end
	local spill = tool:FindFirstChild("FlashlightSpill", true)
	if spill and spill:IsA("PointLight") then
		spill.Enabled = isOn
	end
	local lens = tool:FindFirstChild("Lens")
	if lens and lens:IsA("BasePart") then
		lens.Material = isOn and Enum.Material.Neon or Enum.Material.Glass
		lens.Color = isOn and Color3.fromRGB(255, 245, 200) or Color3.fromRGB(186, 206, 224)
	end
	tool:SetAttribute("FlashlightOn", isOn)
end

toggleFlashlightEvent.OnServerEvent:Connect(function(player, desiredState)
	local char = player.Character
	if not char or char:GetAttribute("Downed") then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("Kind") ~= "flashlight" then
		return
	end
	if typeof(desiredState) == "boolean" then
		setFlashlightToolState(tool, desiredState)
	else
		setFlashlightToolState(tool, not tool:GetAttribute("FlashlightOn"))
	end
end)

local function checkGameOver()
	if gameOver then
		return
	end
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end
	for _, player in ipairs(players) do
		if isStanding(player) then
			return
		end
	end

	gameOver = true
	task.spawn(function()
		for sec = AUTO_RETURN_SECONDS, 1, -1 do
			if teleportStarted then
				return
			end
			gameOverEvent:FireAllClients("Countdown", sec)
			task.wait(1)
		end
		if not teleportStarted then
			teleportAllToLobby()
		end
	end)
end

Players.CharacterAutoLoads = false
local waitingForMorning = {}

local spawnRng = Random.new()
local function getRandomSpawnCFrame()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	for _ = 1, 60 do
		local ang = spawnRng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(spawnRng:NextNumber()) * 1260
		local rx, rz = math.cos(ang) * dist, math.sin(ang) * dist
		local res = workspace:Raycast(Vector3.new(rx, 260, rz), Vector3.new(0, -340, 0), params)
		if res and res.Material ~= Enum.Material.Water and res.Normal.Y >= 0.75 then
			return CFrame.new(res.Position + Vector3.new(0, 4.5, 0))
		end
	end
	return CFrame.new(0, 40, 0)
end

local function setupCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")

	-- Apply class level passive stats
	local maxHp = player:GetAttribute("ClassMaxHP") or 100
	humanoid.MaxHealth = maxHp
	humanoid.Health = maxHp
	local speedMult = player:GetAttribute("SpeedMultiplier") or 1.0
	humanoid.WalkSpeed = 16 * speedMult

	-- Warp player to a completely random location in the forest!
	task.defer(function()
		if root and root.Parent then
			root.CFrame = getRandomSpawnCFrame()
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RevivePrompt"
	prompt.ActionText = "Revive"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = DEFAULT_REVIVE_HOLD
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = root

	local normalJumpPower = humanoid.JumpPower
	local normalJumpHeight = humanoid.JumpHeight
	local downedCount = 0
	local customHoldTokens = {}

	local function goDown()
		if character:GetAttribute("Downed") then
			return
		end
		character:SetAttribute("Downed", true)
		character:SetAttribute("DownedUntil", workspace:GetServerTimeNow() + BLEED_OUT_SECONDS)
		character:SetAttribute("BleedOutDuration", BLEED_OUT_SECONDS)
		-- Turn off held flashlight if downed
		local eqTool = character:FindFirstChildOfClass("Tool")
		if eqTool and eqTool:GetAttribute("Kind") == "flashlight" then
			setFlashlightToolState(eqTool, false)
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		prompt.Enabled = true
		task.defer(checkGameOver)

		downedCount += 1
		local thisTime = downedCount
		task.delay(BLEED_OUT_SECONDS, function()
			if character.Parent and character:GetAttribute("Downed") and downedCount == thisTime then
				prompt.Enabled = false
				character:SetAttribute("BledOut", true)
			end
		end)
	end

	local function revive(rescuer)
		if not character:GetAttribute("Downed") or character:GetAttribute("BledOut") then
			return
		end
		character:SetAttribute("Downed", false)
		character:SetAttribute("DownedUntil", 0)
		prompt.Enabled = false
		table.clear(customHoldTokens)
		local curSpeedMult = player:GetAttribute("SpeedMultiplier") or 1.0
		humanoid.WalkSpeed = 16 * curSpeedMult
		humanoid.JumpPower = normalJumpPower
		humanoid.JumpHeight = normalJumpHeight
		local reviveFrac = (rescuer and rescuer:GetAttribute("ReviveHealthFrac")) or DEFAULT_REVIVE_HEALTH
		humanoid.Health = humanoid.MaxHealth * reviveFrac
		if rescuer then
			noticeEvent:FireClient(player, "Revived by " .. rescuer.DisplayName .. "!")
			noticeEvent:FireClient(rescuer, "Revived " .. player.DisplayName .. "!")
			-- Award Medic quest progress (+5 points per teammate revive)
			classProgressEvent:Fire(rescuer, "HealOrRevive", 5)
		end
	end

	humanoid.HealthChanged:Connect(function(health)
		if character:GetAttribute("BledOut") then
			return
		end
		if health <= 0 then
			goDown()
		elseif character:GetAttribute("Downed") then
			humanoid.Health = 0
		end
	end)

	-- Server-authoritative faster revive for Medic (Lv.1 = 3s, Lv.2/3 = 2s)
	prompt.PromptButtonHoldBegan:Connect(function(rescuer)
		if rescuer == player then
			return
		end
		local holdTime = rescuer:GetAttribute("ReviveHoldSeconds") or DEFAULT_REVIVE_HOLD
		if holdTime >= DEFAULT_REVIVE_HOLD then
			return
		end
		local rescuerChar = rescuer.Character
		if not rescuerChar or rescuerChar:GetAttribute("Downed") then
			return
		end
		local token = (customHoldTokens[rescuer] or 0) + 1
		customHoldTokens[rescuer] = token
		task.delay(holdTime, function()
			if customHoldTokens[rescuer] ~= token then
				return
			end
			if not character.Parent or not character:GetAttribute("Downed") or character:GetAttribute("BledOut") then
				return
			end
			local rc = rescuer.Character
			local rRoot = rc and rc:FindFirstChild("HumanoidRootPart")
			local rHum = rc and rc:FindFirstChildOfClass("Humanoid")
			if rRoot and rHum and rHum.Health > 0 and not rc:GetAttribute("Downed") then
				if (rRoot.Position - root.Position).Magnitude <= 12 then
					revive(rescuer)
				end
			end
		end)
	end)

	prompt.PromptButtonHoldEnded:Connect(function(rescuer)
		customHoldTokens[rescuer] = nil
	end)

	prompt.Triggered:Connect(function(rescuer)
		if rescuer == player then
			return
		end
		local rescuerCharacter = rescuer.Character
		if not rescuerCharacter or rescuerCharacter:GetAttribute("Downed") then
			return
		end
		if character:GetAttribute("Downed") and not character:GetAttribute("BledOut") then
			revive(rescuer)
		end
	end)

	humanoid.Died:Connect(function()
		waitingForMorning[player] = true
		task.defer(checkGameOver)
	end)
end

local function onPlayerAdded(player)
	resolvePlayerProfile(player)
	while not workspace:GetAttribute("TerrainReady") do
		task.wait(0.1)
	end
	player.CharacterAdded:Connect(function(character)
		setupCharacter(player, character)
	end)
	if player.Character then
		setupCharacter(player, player.Character)
	else
		player:LoadCharacter()
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveClassProgress(player)
	playerProfiles[player] = nil
	waitingForMorning[player] = nil
	task.defer(checkGameOver)
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		saveClassProgress(p)
	end
end)

phase.Changed:Connect(function(value)
	if value ~= "Day" or gameOver then
		return
	end
	for player in pairs(waitingForMorning) do
		waitingForMorning[player] = nil
		if player.Parent then
			player:LoadCharacter()
		end
	end
end)
