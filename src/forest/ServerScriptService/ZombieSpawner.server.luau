-- ZombieSpawner (Script)
-- Location: Place "Forest" > ServerScriptService
-- Features:
--   - Walker (Night 1+): 100 HP, 10.5 speed, 10 DMG
--   - Runner (Random Night 3-5+): 80 HP, 17.5 speed, 15 DMG
--   - Brute  (Random Night 7-13+): 260 HP, 8.2 speed, 30 DMG, 1.42x scale
--   - Night 50 Boss: FOREST STALKER LORD (2,500 HP, Boss HP Bar visible within 600 studs)
--   - Night 100 Boss: NIGHTMARE ALPHA (5,500 HP, Boss HP Bar visible within 700 studs)
--   - Gunshot sound aggro (100+ studs via ServerStorage.GunshotNoise) & Wood Fence smashing

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local template = ServerStorage:WaitForChild("Zombie")
local phase = ReplicatedStorage:WaitForChild("Phase")
local nightNumber = ReplicatedStorage:WaitForChild("NightNumber")

local remotes = ReplicatedStorage:WaitForChild("GameRemotes")
local noticeEvent = remotes:WaitForChild("Notice")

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
local hordeAlertEvent = getOrCreateBindable("HordeAlertEvent")
local adminSpawnZombieEvent = getOrCreateBindable("AdminSpawnZombie")

-- Randomized unlock nights per server run!
local RUNNER_UNLOCK_NIGHT = math.random(3, 5)
local BRUTE_UNLOCK_NIGHT = math.random(7, 13)

local MIN_DISTANCE, MAX_DISTANCE = 80, 150
local SPAWN_GAP = 1.4
local MAX_ZOMBIES = 40
local NIGHT_SIGHT = 250
local DAY_SIGHT = 40
local DAY_SPEED_MULTIPLIER = 0.5
local GUNSHOT_ALERT_DURATION = 14

local ZOMBIE_VARIANTS = {
	Walker = {
		hp = 100,
		speed = 10.5,
		damage = 10,
		range = 4.2,
		cooldown = 1.0,
		scale = 1.0,
		skinColor = Color3.fromRGB(78, 94, 74),
		clothColor = Color3.fromRGB(34, 38, 36),
		eyeColor = Color3.fromRGB(186, 255, 110),
		armPitch = 78,
	},
	Runner = {
		hp = 80,
		speed = 17.5,
		damage = 15,
		range = 4.0,
		cooldown = 0.7,
		scale = 0.94,
		skinColor = Color3.fromRGB(144, 134, 136),
		clothColor = Color3.fromRGB(64, 22, 24),
		eyeColor = Color3.fromRGB(255, 36, 42),
		armPitch = 92,
	},
	Brute = {
		hp = 260,
		speed = 8.2,
		damage = 30,
		range = 5.4,
		cooldown = 1.45,
		scale = 1.42,
		skinColor = Color3.fromRGB(52, 44, 46),
		clothColor = Color3.fromRGB(28, 24, 26),
		eyeColor = Color3.fromRGB(255, 116, 28),
		armPitch = 68,
	},
	Night50Boss = {
		isBoss = true,
		bossName = "FOREST STALKER LORD",
		bossRange = 600, -- visible within 500-700 studs
		hp = 2500,
		speed = 11.8,
		damage = 42,
		range = 7.5,
		cooldown = 1.25,
		scale = 2.15,
		skinColor = Color3.fromRGB(40, 24, 44),
		clothColor = Color3.fromRGB(18, 12, 24),
		eyeColor = Color3.fromRGB(235, 42, 255),
		auraColor = Color3.fromRGB(162, 28, 198),
		armPitch = 82,
	},
	Night100Boss = {
		isBoss = true,
		bossName = "NIGHTMARE ALPHA",
		bossRange = 700, -- visible within 500-700 studs
		hp = 5500,
		speed = 12.8,
		damage = 55,
		range = 8.5,
		cooldown = 1.15,
		scale = 2.65,
		skinColor = Color3.fromRGB(28, 14, 16),
		clothColor = Color3.fromRGB(14, 8, 10),
		eyeColor = Color3.fromRGB(255, 36, 24),
		auraColor = Color3.fromRGB(215, 24, 24),
		armPitch = 86,
	},
}

local zombieFolder = workspace:WaitForChild("Zombies")
local zombieStates = {} -- [Model] = { alertPos = Vector3?, alertUntil = number }

local function chooseVariant(night)
	local canRunner = night >= RUNNER_UNLOCK_NIGHT
	local canBrute = night >= BRUTE_UNLOCK_NIGHT

	if not canRunner and not canBrute then
		return "Walker"
	elseif canRunner and not canBrute then
		return (math.random() < 0.35) and "Runner" or "Walker"
	else
		local roll = math.random()
		if roll < 0.22 then
			return "Brute"
		elseif roll < 0.58 then
			return "Runner"
		else
			return "Walker"
		end
	end
end

local function addWeldedPart(parentPart, name, size, relCF, color, mat, shape)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.Slate
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CFrame = parentPart.CFrame * relCF
	p.Parent = parentPart

	local w = Instance.new("WeldConstraint")
	w.Part0 = parentPart
	w.Part1 = p
	w.Parent = p
	return p
end

local function attachHorrorFace(head, eyeColor, scale, variantName, isBoss)
	-- Remove friendly default Roblox face decal
	for _, child in ipairs(head:GetChildren()) do
		if child:IsA("Decal") or child:IsA("Texture") then
			child:Destroy()
		end
	end

	local socketColor = Color3.fromRGB(8, 6, 8)
	local toothColor = Color3.fromRGB(218, 206, 178)
	local bloodColor = Color3.fromRGB(92, 10, 14)

	-- 1. Sunken hollow black eye sockets + tiny piercing glowing pupils
	local eyePairs = {
		{ x = -0.24, y = 0.14, z = -0.58, s = 1.0 },
		{ x = 0.24, y = 0.14, z = -0.58, s = 1.0 },
	}
	if variantName == "Night100Boss" then
		-- 6-eyed Nightmare Alpha horror!
		table.insert(eyePairs, { x = -0.36, y = 0.34, z = -0.55, s = 0.72 })
		table.insert(eyePairs, { x = 0.36, y = 0.34, z = -0.55, s = 0.72 })
		table.insert(eyePairs, { x = -0.15, y = 0.38, z = -0.56, s = 0.65 })
		table.insert(eyePairs, { x = 0.15, y = 0.38, z = -0.56, s = 0.65 })
	end

	for idx, ep in ipairs(eyePairs) do
		local es = ep.s * scale
		addWeldedPart(
			head,
			"EyeSocket_" .. idx,
			Vector3.new(0.28, 0.24, 0.14) * es,
			CFrame.new(ep.x * scale, ep.y * scale, ep.z * scale),
			socketColor,
			Enum.Material.SmoothPlastic
		)
		addWeldedPart(
			head,
			"EyePupil_" .. idx,
			Vector3.new(0.11, 0.09, 0.08) * es,
			CFrame.new(ep.x * scale, ep.y * scale, (ep.z - 0.05) * scale),
			eyeColor,
			Enum.Material.Neon
		)
	end

	-- 2. Gaping blood-stained hollow mouth + jagged needle teeth
	local mouthH = (variantName == "Runner" or isBoss) and 0.34 or 0.24
	local mouthW = (variantName == "Runner" or isBoss) and 0.62 or 0.50
	addWeldedPart(
		head,
		"HollowMouth",
		Vector3.new(mouthW, mouthH, 0.16) * scale,
		CFrame.new(0, -0.25 * scale, -0.57 * scale),
		Color3.fromRGB(16, 4, 6),
		Enum.Material.SmoothPlastic
	)
	-- Blood smear below jaw
	addWeldedPart(
		head,
		"JawBlood",
		Vector3.new(mouthW * 0.85, 0.16, 0.10) * scale,
		CFrame.new(0, -0.44 * scale, -0.56 * scale),
		bloodColor,
		Enum.Material.SmoothPlastic
	)
	local toothCount = (variantName == "Runner" or isBoss) and 5 or 4
	for t = 1, toothCount do
		local frac = (t - (toothCount + 1) * 0.5) / math.max(1, toothCount * 0.5)
		local tx = frac * (mouthW * 0.42) * scale
		local topH = (0.09 + (t % 2) * 0.04) * scale
		addWeldedPart(
			head,
			"TopTooth_" .. t,
			Vector3.new(0.055 * scale, topH, 0.06 * scale),
			CFrame.new(tx, (-0.25 + mouthH * 0.35) * scale, -0.62 * scale),
			toothColor,
			Enum.Material.SmoothPlastic
		)
		addWeldedPart(
			head,
			"BotTooth_" .. t,
			Vector3.new(0.055 * scale, topH * 0.85, 0.06 * scale),
			CFrame.new(tx + 0.02 * scale, (-0.25 - mouthH * 0.35) * scale, -0.62 * scale),
			toothColor,
			Enum.Material.SmoothPlastic
		)
	end

	-- 3. Boss Skull & Antler / Crown Architecture
	if variantName == "Night50Boss" then
		-- Wendigo Forest Stalker Lord: Bleached deer skull snout + jagged branching antlers!
		local boneColor = Color3.fromRGB(205, 196, 174)
		local tendrilRed = Color3.fromRGB(220, 28, 42)
		head.Color = boneColor
		head.Material = Enum.Material.Slate
		addWeldedPart(head, "SkullSnout", Vector3.new(0.62, 0.48, 0.95) * scale, CFrame.new(0, -0.14 * scale, -0.82 * scale), boneColor, Enum.Material.Slate)
		for _, side in ipairs({ -1, 1 }) do
			local baseCF = CFrame.new(side * 0.42 * scale, 0.62 * scale, -0.05 * scale) * CFrame.Angles(math.rad(-14), 0, math.rad(-side * 28))
			addWeldedPart(head, "AntlerMain_" .. side, Vector3.new(0.18, 1.85, 0.18) * scale, baseCF * CFrame.new(0, 0.7 * scale, 0), boneColor, Enum.Material.Wood)
			addWeldedPart(head, "AntlerFork1_" .. side, Vector3.new(0.14, 1.05, 0.14) * scale, baseCF * CFrame.new(side * 0.34 * scale, 1.05 * scale, -0.22 * scale) * CFrame.Angles(math.rad(22), 0, math.rad(-side * 38)), boneColor, Enum.Material.Wood)
			addWeldedPart(head, "AntlerFork2_" .. side, Vector3.new(0.12, 0.85, 0.12) * scale, baseCF * CFrame.new(-side * 0.18 * scale, 1.38 * scale, 0.18 * scale) * CFrame.Angles(math.rad(-18), 0, math.rad(side * 30)), boneColor, Enum.Material.Wood)
			addWeldedPart(head, "AntlerTendril_" .. side, Vector3.new(0.08, 1.2, 0.08) * scale, baseCF * CFrame.new(0, 0.85 * scale, -0.1 * scale), tendrilRed, Enum.Material.Neon)
		end
	elseif variantName == "Night100Boss" then
		-- Nightmare Alpha: Obsidian cracked skull + jagged crown horns
		local hornCol = Color3.fromRGB(36, 18, 22)
		for i = -2, 2 do
			local ang = i * 24
			local hLen = (1.15 - math.abs(i) * 0.16) * scale
			addWeldedPart(
				head,
				"CrownHorn_" .. i,
				Vector3.new(0.18 * scale, hLen, 0.18 * scale),
				CFrame.new(i * 0.24 * scale, 0.68 * scale, -0.08 * scale) * CFrame.Angles(math.rad(-18), 0, math.rad(-ang)),
				hornCol,
				Enum.Material.Slate
			)
		end
	end

	local glow = Instance.new("PointLight")
	glow.Name = "EyeGlow"
	glow.Color = eyeColor
	glow.Brightness = isBoss and 2.8 or 0.95
	glow.Range = (isBoss and 18 or 6.5) * scale
	glow.Parent = head
end

local function attachHorrorBodyDetails(zombie, variantName, cfg)
	local scale = cfg.scale
	local torso = zombie:FindFirstChild("Torso")
	local rArm = zombie:FindFirstChild("Right Arm")
	local lArm = zombie:FindFirstChild("Left Arm")
	local boneCol = Color3.fromRGB(196, 186, 162)
	local bloodCol = Color3.fromRGB(88, 10, 14)
	local clawCol = Color3.fromRGB(28, 22, 22)

	-- 1. Elongated razor claws on BOTH hands
	for _, arm in ipairs({ rArm, lArm }) do
		if arm and arm:IsA("BasePart") then
			local clawLen = (variantName == "Runner" or cfg.isBoss) and 0.95 or 0.58
			for f = -1, 1 do
				addWeldedPart(
					arm,
					"Claw_" .. f,
					Vector3.new(0.08, clawLen, 0.08) * scale,
					CFrame.new(f * 0.22 * scale, -(1.0 + clawLen * 0.42) * scale, -0.14 * scale) * CFrame.Angles(math.rad(16), 0, 0),
					clawCol,
					Enum.Material.SmoothPlastic
				)
			end
			-- Dried blood stains on forearms
			addWeldedPart(
				arm,
				"ArmBlood",
				Vector3.new(0.88, 0.65, 0.88) * scale,
				CFrame.new(0, -0.58 * scale, 0),
				bloodCol,
				Enum.Material.Slate
			)
		end
	end

	if not torso or not torso:IsA("BasePart") then
		return
	end

	-- 2. Exposed pale ribcage & bloody cavity on chest
	addWeldedPart(torso, "ChestWound", Vector3.new(1.35, 1.15, 0.14) * scale, CFrame.new(0, 0.1 * scale, -0.50 * scale), Color3.fromRGB(48, 8, 12), Enum.Material.SmoothPlastic)
	for r = 1, 3 do
		local ry = (0.42 - (r - 1) * 0.34) * scale
		addWeldedPart(torso, "Rib_" .. r, Vector3.new(1.42, 0.13, 0.14) * scale, CFrame.new(0, ry, -0.54 * scale), boneCol, Enum.Material.Slate)
	end
	-- Protruding spine vertebrae down the back
	for s = 1, 4 do
		local sy = (0.62 - (s - 1) * 0.40) * scale
		local spikeD = (variantName == "Brute" or cfg.isBoss) and 0.48 or 0.22
		addWeldedPart(
			torso,
			"Spine_" .. s,
			Vector3.new(0.20, 0.22, spikeD) * scale,
			CFrame.new(0, sy, (0.52 + spikeD * 0.35) * scale) * CFrame.Angles(math.rad(-22), 0, 0),
			boneCol,
			Enum.Material.Slate
		)
	end

	-- 3. Variant-Specific Horror Details
	if variantName == "Walker" then
		-- Forest moss & decay patches on shoulder/back
		addWeldedPart(torso, "MossPatch", Vector3.new(0.85, 0.45, 0.95) * scale, CFrame.new(0.55 * scale, 0.72 * scale, 0.1 * scale), Color3.fromRGB(36, 56, 30), Enum.Material.Grass)
	elseif variantName == "Runner" then
		-- Dripping crimson blood particles while hunting
		local drip = Instance.new("ParticleEmitter")
		drip.Name = "BloodMist"
		drip.Color = ColorSequence.new(Color3.fromRGB(165, 14, 22))
		drip.Size = NumberSequence.new(0.25, 0.05)
		drip.Transparency = NumberSequence.new(0.2, 1)
		drip.Lifetime = NumberRange.new(0.4, 0.8)
		drip.Rate = 8
		drip.Speed = NumberRange.new(0.5, 2)
		drip.Parent = torso
	elseif variantName == "Brute" then
		-- Glowing infected orange pustules/boils + heavy jagged bone cleaver fused to Right Arm
		local boilPos = {
			Vector3.new(0.68, 0.65, -0.35),
			Vector3.new(-0.75, 0.25, -0.25),
			Vector3.new(0.45, -0.35, 0.45),
			Vector3.new(-0.55, 0.75, 0.32),
		}
		for i, bp in ipairs(boilPos) do
			addWeldedPart(torso, "Pustule_" .. i, Vector3.new(0.42, 0.42, 0.42) * scale, CFrame.new(bp * scale), Color3.fromRGB(255, 126, 26), Enum.Material.Neon, Enum.PartType.Ball)
		end
		if rArm and rArm:IsA("BasePart") then
			addWeldedPart(rArm, "FusedBoneClub", Vector3.new(0.55, 2.4, 0.65) * scale, CFrame.new(0, -1.65 * scale, -0.25 * scale) * CFrame.Angles(math.rad(15), 0, 0), boneCol, Enum.Material.Slate)
			addWeldedPart(rArm, "ClubBloodTip", Vector3.new(0.62, 0.85, 0.72) * scale, CFrame.new(0, -2.55 * scale, -0.45 * scale) * CFrame.Angles(math.rad(15), 0, 0), bloodCol, Enum.Material.SmoothPlastic)
		end
	elseif variantName == "Night50Boss" then
		-- Glowing corrupted Wendigo core inside exposed ribcage
		addWeldedPart(torso, "CorruptedCore", Vector3.new(0.75, 0.85, 0.42) * scale, CFrame.new(0, 0.1 * scale, -0.42 * scale), Color3.fromRGB(235, 32, 62), Enum.Material.Neon, Enum.PartType.Ball)
	elseif variantName == "Night100Boss" then
		-- Pulsing crimson Nightmare heart + huge arching skeletal bone-blade wings on back!
		addWeldedPart(torso, "NightmareHeart", Vector3.new(0.88, 0.96, 0.46) * scale, CFrame.new(0, 0.12 * scale, -0.42 * scale), Color3.fromRGB(255, 28, 28), Enum.Material.Neon, Enum.PartType.Ball)
		for _, side in ipairs({ -1, 1 }) do
			for b = 1, 3 do
				local bLen = (3.4 - b * 0.55) * scale
				local bPitch = math.rad(16 + b * 14)
				local bRoll = math.rad(side * (34 + b * 16))
				addWeldedPart(
					torso,
					("WingBlade_%d_%d"):format(side, b),
					Vector3.new(0.24 * scale, bLen, 0.34 * scale),
					CFrame.new(side * 0.75 * scale, (0.65 - b * 0.25) * scale, 0.65 * scale) * CFrame.Angles(bPitch, 0, bRoll) * CFrame.new(0, bLen * 0.42, 0),
					Color3.fromRGB(32, 16, 20),
					Enum.Material.Slate
				)
				addWeldedPart(
					torso,
					("WingEdge_%d_%d"):format(side, b),
					Vector3.new(0.10 * scale, bLen * 0.85, 0.10 * scale),
					CFrame.new(side * 0.75 * scale, (0.65 - b * 0.25) * scale, 0.65 * scale) * CFrame.Angles(bPitch, 0, bRoll) * CFrame.new(0, bLen * 0.45, -0.14 * scale),
					Color3.fromRGB(255, 36, 36),
					Enum.Material.Neon
				)
			end
		end
	end
end

local function styleZombie(zombie, variantName)
	local cfg = ZOMBIE_VARIANTS[variantName] or ZOMBIE_VARIANTS.Walker
	zombie.Name = variantName .. "Zombie"
	zombie:SetAttribute("ZombieType", variantName)

	local humanoid = zombie:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = cfg.hp
		humanoid.Health = cfg.hp
		humanoid.WalkSpeed = cfg.speed
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	for _, part in ipairs(zombie:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.Material = Enum.Material.Slate
			if part.Name == "Head" or part.Name == "Left Arm" or part.Name == "Right Arm" then
				part.Color = cfg.skinColor
			else
				part.Color = cfg.clothColor
			end
		end
	end

	local torso = zombie:FindFirstChild("Torso")
	if torso then
		local rShoulder = torso:FindFirstChild("Right Shoulder")
		local lShoulder = torso:FindFirstChild("Left Shoulder")
		local neck = torso:FindFirstChild("Neck")
		if rShoulder and rShoulder:IsA("Motor6D") then
			rShoulder.C0 = rShoulder.C0 * CFrame.Angles(math.rad(cfg.armPitch), 0, math.rad(10))
		end
		if lShoulder and lShoulder:IsA("Motor6D") then
			lShoulder.C0 = lShoulder.C0 * CFrame.Angles(math.rad(cfg.armPitch - 8), 0, math.rad(-10))
		end
		-- Uncanny crooked horror head tilt!
		if neck and neck:IsA("Motor6D") then
			local tiltDeg = (variantName == "Runner") and -18 or (variantName == "Walker" and (math.random() < 0.5 and 18 or -18) or 8)
			neck.C0 = neck.C0 * CFrame.Angles(math.rad(10), 0, math.rad(tiltDeg))
		end
	end

	if cfg.scale ~= 1.0 then
		pcall(function()
			zombie:ScaleTo(cfg.scale)
		end)
	end

	local head = zombie:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		attachHorrorFace(head, cfg.eyeColor, cfg.scale, variantName, cfg.isBoss)
		-- Crisp overhead HP bar so players always see exact remaining zombie HP!
		if humanoid and not cfg.isBoss then
			local bb = Instance.new("BillboardGui")
			bb.Name = "ZombieHPBar"
			bb.Size = UDim2.fromOffset(112, 26)
			bb.StudsOffset = Vector3.new(0, 2.35 * cfg.scale, 0)
			bb.MaxDistance = 60
			bb.AlwaysOnTop = false
			bb.Parent = head

			local bg = Instance.new("Frame")
			bg.Size = UDim2.new(1, 0, 0, 14)
			bg.Position = UDim2.fromOffset(0, 10)
			bg.BackgroundColor3 = Color3.fromRGB(22, 14, 16)
			bg.BorderSizePixel = 0
			bg.Parent = bb
			local crBg = Instance.new("UICorner")
			crBg.CornerRadius = UDim.new(0, 5)
			crBg.Parent = bg
			local stBg = Instance.new("UIStroke")
			stBg.Color = Color3.new(0, 0, 0)
			stBg.Thickness = 2
			stBg.Parent = bg

			local fill = Instance.new("Frame")
			fill.Name = "Fill"
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = Color3.fromRGB(78, 224, 112)
			fill.BorderSizePixel = 0
			fill.Parent = bg
			local crFill = Instance.new("UICorner")
			crFill.CornerRadius = UDim.new(0, 4)
			crFill.Parent = fill

			local hpLbl = Instance.new("TextLabel")
			hpLbl.Size = UDim2.fromScale(1, 1)
			hpLbl.BackgroundTransparency = 1
			hpLbl.Font = Enum.Font.FredokaOne
			hpLbl.TextSize = 12
			hpLbl.TextColor3 = Color3.new(1, 1, 1)
			hpLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
			hpLbl.TextStrokeTransparency = 0.15
			hpLbl.Text = ("%d / %d"):format(cfg.hp, cfg.hp)
			hpLbl.ZIndex = 3
			hpLbl.Parent = bg

			local function refreshHpBar()
				local cur = math.max(0, math.ceil(humanoid.Health))
				local mx = math.max(1, math.ceil(humanoid.MaxHealth))
				local frac = math.clamp(cur / mx, 0, 1)
				fill.Size = UDim2.fromScale(frac, 1)
				fill.BackgroundColor3 = (frac >= 0.5) and Color3.fromRGB(78, 224, 112)
					or ((frac > 0.25) and Color3.fromRGB(250, 204, 42) or Color3.fromRGB(232, 54, 58))
				hpLbl.Text = ("%d / %d"):format(cur, mx)
				if cur <= 0 then
					bb.Enabled = false
				end
			end
			humanoid.HealthChanged:Connect(refreshHpBar)
			humanoid.Died:Connect(function()
				bb.Enabled = false
			end)
		end
	end
	attachHorrorBodyDetails(zombie, variantName, cfg)

	if cfg.isBoss then
		zombie:SetAttribute("IsBoss", true)
		zombie:SetAttribute("BossName", cfg.bossName)
		zombie:SetAttribute("BossRange", cfg.bossRange or 600)
		CollectionService:AddTag(zombie, "BossZombie")

		if torso and torso:IsA("BasePart") then
			local aura = Instance.new("ParticleEmitter")
			aura.Name = "BossAura"
			aura.Texture = "rbxasset://textures/particles/smoke_main.dds"
			aura.Color = ColorSequence.new(cfg.auraColor or cfg.eyeColor, Color3.fromRGB(10, 4, 8))
			aura.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.28),
				NumberSequenceKeypoint.new(1, 1),
			})
			aura.Size = NumberSequence.new(4.2, 11)
			aura.Lifetime = NumberRange.new(1.6, 3.2)
			aura.Rate = 18
			aura.Speed = NumberRange.new(1.5, 4.5)
			aura.Parent = torso
		end
	end

	return cfg
end

local function getAliveCharacters()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not character:GetAttribute("Downed") and character:FindFirstChild("HumanoidRootPart") then
			table.insert(list, character)
		end
	end
	return list
end

local function findNearest(position, maxDistance)
	local nearest, nearestDistance = nil, maxDistance
	for _, character in ipairs(getAliveCharacters()) do
		local distance = (character.HumanoidRootPart.Position - position).Magnitude
		if distance < nearestDistance then
			nearest, nearestDistance = character, distance
		end
	end
	return nearest
end

-- Computes closest collidable surface point & distance on a PlayerStructure model
local function getStructureSurfaceInfo(struct, fromPos)
	local bestPt, bestDist = nil, math.huge
	if not struct or not struct.Parent then
		return nil, math.huge
	end
	for _, ch in ipairs(struct:GetDescendants()) do
		if ch:IsA("BasePart") and ch.CanCollide and ch.Transparency < 0.95 then
			local rel = ch.CFrame:PointToObjectSpace(fromPos)
			local half = ch.Size * 0.5
			local clamped = Vector3.new(
				math.clamp(rel.X, -half.X, half.X),
				math.clamp(rel.Y, -half.Y, half.Y),
				math.clamp(rel.Z, -half.Z, half.Z)
			)
			local worldPt = ch.CFrame:PointToWorldSpace(clamped)
			local d = (worldPt - fromPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPt = worldPt
			end
		end
	end
	if not bestPt then
		local core = struct:IsA("Model") and (struct.PrimaryPart or struct:FindFirstChildWhichIsA("BasePart", true)) or struct
		if core and core:IsA("BasePart") then
			bestPt = core.Position
			bestDist = (bestPt - fromPos).Magnitude
		end
	end
	return bestPt, bestDist
end

-- Resolves any hit BasePart inside PlayerStructures back to its tagged PlayerStructure model
local function getPlayerStructureAncestor(part)
	local curr = part
	while curr and curr ~= workspace do
		if CollectionService:HasTag(curr, "PlayerStructure") then
			return curr
		end
		curr = curr.Parent
	end
	return nil
end

-- Checks if a PlayerStructure physically blocks the direct straight line between zombie & target
local function findBlockingStructureOnRay(fromPos, toPos)
	local structuresFolder = workspace:FindFirstChild("PlayerStructures")
	if not structuresFolder or #structuresFolder:GetChildren() == 0 then
		return nil, nil
	end
	local p1 = fromPos + Vector3.new(0, 1.5, 0)
	local p2 = toPos + Vector3.new(0, 1.5, 0)
	local delta = p2 - p1
	if delta.Magnitude < 0.5 then
		return nil, nil
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { structuresFolder }
	local res = workspace:Raycast(p1, delta, rp)
	if res and res.Instance and res.Instance.CanCollide then
		local struct = getPlayerStructureAncestor(res.Instance)
		if struct then
			return struct, res.Position
		end
	end
	return nil, nil
end

-- Uses Roblox PathfindingService to check if zombie can genuinely walk AROUND an obstacle to reach the player!
local function computeBypassPath(fromPos, goalPos, agentScale)
	local s = agentScale or 1.0
	local path = PathfindingService:CreatePath({
		AgentRadius = math.clamp(2.1 * s, 1.8, 5.0),
		AgentHeight = math.clamp(5.0 * s, 4.5, 13.0),
		AgentCanJump = false,
		WaypointSpacing = 6,
	})
	local ok = pcall(function()
		path:ComputeAsync(fromPos, goalPos)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		local wps = path:GetWaypoints()
		if #wps >= 2 then
			return true, wps
		end
	end
	return false, nil
end

local function findSpawnPoint(originPos, minD, maxD)
	local angle = math.random() * math.pi * 2
	local distance = math.random(minD or MIN_DISTANCE, maxD or MAX_DISTANCE)
	local origin = originPos + Vector3.new(math.cos(angle) * distance, 160, math.sin(angle) * distance)

	local exclude = { zombieFolder }
	for _, char in ipairs(getAliveCharacters()) do
		table.insert(exclude, char)
	end
	for _, tree in ipairs(CollectionService:GetTagged("Tree")) do
		table.insert(exclude, tree)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude

	local result = workspace:Raycast(origin, Vector3.new(0, -400, 0), params)
	return result and (result.Position + Vector3.new(0, 4.0, 0))
end

gunshotNoise.Event:Connect(function(shotPos, _shooter, radius)
	local aggroRadius = tonumber(radius) or 100
	local untilTime = os.clock() + GUNSHOT_ALERT_DURATION
	for _, zombie in ipairs(zombieFolder:GetChildren()) do
		local root = zombie:FindFirstChild("HumanoidRootPart")
		local hum = zombie:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			if (root.Position - shotPos).Magnitude <= aggroRadius then
				local st = zombieStates[zombie]
				if st then
					st.alertPos = shotPos
					st.alertUntil = untilTime
				end
			end
		end
	end
end)

local ZOMBIE_SFX = {
	Growls = {
		"rbxassetid://121066883602737",
		"rbxassetid://130156156621885",
		"rbxassetid://129294628821291",
	},
	Attack = "rbxassetid://108790087307118",
	StructHit = "rbxassetid://9120892235",
	StructBreak = "rbxassetid://9120957469",
	Deaths = {
		"rbxassetid://9113636490",
		"rbxassetid://9113636491",
	},
	BossRoar = "rbxassetid://9113980319",
}

local function playZombieSFX(parentPart, soundId, vol, pitch, maxDist)
	if not parentPart or not parentPart.Parent then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = vol or 0.7
	s.PlaybackSpeed = pitch or 1.0
	s.RollOffMaxDistance = maxDist or 68
	s.Parent = parentPart
	s:Play()
	game:GetService("Debris"):AddItem(s, 4.5)
end

local function runZombie(zombie, cfg)
	local humanoid = zombie:FindFirstChildOfClass("Humanoid")
	local root = zombie:FindFirstChild("HumanoidRootPart")
	local head = zombie:FindFirstChild("Head") or root
	if not humanoid or not root then
		zombie:Destroy()
		return
	end

	local state = { alertPos = nil, alertUntil = 0 }
	zombieStates[zombie] = state
	local voicePitch = cfg.isBoss and 0.68 or (cfg.name == "Brute" and 0.78 or (cfg.name == "Runner" and 1.18 or 1.0))

	if cfg.isBoss then
		playZombieSFX(head, ZOMBIE_SFX.BossRoar, 1.15, 0.85, 240)
	end

	humanoid.Died:Connect(function()
		zombieStates[zombie] = nil
		local deathId = ZOMBIE_SFX.Deaths[math.random(1, #ZOMBIE_SFX.Deaths)]
		playZombieSFX(head, deathId, cfg.isBoss and 1.1 or 0.72, voicePitch * math.random(92, 106) / 100, cfg.isBoss and 180 or 72)
		if cfg.isBoss then
			noticeEvent:FireAllClients(("BOSS DEFEATED! %s has fallen!"):format(cfg.bossName or "Boss"))
		end
		task.delay(3, function()
			if zombie.Parent then
				zombie:Destroy()
			end
		end)
	end)

	local baseSpeed = cfg.speed
	local lastAttack = 0
	local nextGrowlTime = os.clock() + math.random(3, 9)
	local structCooldown = math.max(1.25, (cfg.cooldown or 1.0) * 1.2)
	local lockedStructure = nil
	local nextUnlockCheck = 0
	local bypassWaypoints = nil
	local wpIdx = 2
	local nextPathRecompute = 0
	local lastStuckPos = root.Position
	local stuckSeconds = 0
	local isSwingingStructure = false

	while zombie.Parent and humanoid.Health > 0 do
		local now = os.clock()
		local isAlerted = now < state.alertUntil
		local isDay = phase.Value == "Day"

		if now >= nextGrowlTime then
			nextGrowlTime = now + (cfg.isBoss and math.random(7, 12) or math.random(6, 14))
			if cfg.isBoss then
				playZombieSFX(head, ZOMBIE_SFX.BossRoar, 0.95, math.random(78, 92) / 100, 180)
			else
				local gId = ZOMBIE_SFX.Growls[math.random(1, #ZOMBIE_SFX.Growls)]
				playZombieSFX(head, gId, 0.48, voicePitch * math.random(90, 110) / 100, 62)
			end
		end

		-- Bosses and alerted zombies always hunt at full speed
		humanoid.WalkSpeed = (isDay and not isAlerted and not cfg.isBoss) and (baseSpeed * DAY_SPEED_MULTIPLIER) or baseSpeed

		local sightRange = cfg.isBoss and (cfg.bossRange or 650) or ((isDay and not isAlerted) and DAY_SIGHT or NIGHT_SIGHT)
		local target = findNearest(root.Position, sightRange)
		local goalPos = target and target.HumanoidRootPart.Position or (isAlerted and state.alertPos or nil)

		-- Validate existing structure lock
		if lockedStructure then
			if (not lockedStructure.Parent) or ((lockedStructure:GetAttribute("Health") or 0) <= 0) then
				lockedStructure = nil
				stuckSeconds = 0
			elseif not goalPos then
				lockedStructure = nil
			elseif now >= nextUnlockCheck then
				nextUnlockCheck = now + 1.8
				-- Release structure lock if target moved into clear open line-of-sight or opened a path around!
				local blockerNow = findBlockingStructureOnRay(root.Position, goalPos)
				if not blockerNow then
					lockedStructure = nil
					stuckSeconds = 0
				else
					local canGo, wps = computeBypassPath(root.Position, goalPos, cfg.scale)
					if canGo and wps then
						lockedStructure = nil
						bypassWaypoints = wps
						wpIdx = 2
						stuckSeconds = 0
					end
				end
			end
		end

		if lockedStructure then
			-- LOCKED ONTO BLOCKING STRUCTURE: march up, stop & face it, play attack animation on cooldown!
			local surfPt, surfDist = getStructureSurfaceInfo(lockedStructure, root.Position)
			if not surfPt then
				lockedStructure = nil
			elseif surfDist <= cfg.range + 1.8 then
				-- Stand ground, face structure, swing with full animation & real cooldown!
				humanoid:MoveTo(root.Position)
				local flatLook = Vector3.new(surfPt.X, root.Position.Y, surfPt.Z)
				if (flatLook - root.Position).Magnitude > 0.25 then
					root.CFrame = CFrame.lookAt(root.Position, flatLook)
				end
				if (not isSwingingStructure) and (now - lastAttack >= structCooldown) then
					lastAttack = now
					isSwingingStructure = true
					local swingTarget = lockedStructure
					zombie:SetAttribute("LastAttackTime", workspace:GetServerTimeNow())
					-- Sync damage delivery with the peak impact frame of the zombie claw/club slash animation!
					task.delay(0.20, function()
						isSwingingStructure = false
						if not zombie.Parent or humanoid.Health <= 0 then
							return
						end
						if swingTarget and swingTarget.Parent then
							local curHp = swingTarget:GetAttribute("Health")
							if curHp and curHp > 0 then
								local nextHp = curHp - cfg.damage
								swingTarget:SetAttribute("Health", nextHp)
								playZombieSFX(root, ZOMBIE_SFX.StructHit, 0.72, math.random(88, 108) / 100, 70)
								if nextHp <= 0 then
									playZombieSFX(root, ZOMBIE_SFX.StructBreak, 0.88, 0.95, 95)
									swingTarget:Destroy()
									if lockedStructure == swingTarget then
										lockedStructure = nil
									end
								end
							end
						end
					end)
				end
			else
				humanoid:MoveTo(surfPt)
			end
		elseif target and goalPos then
			local distToTarget = (goalPos - root.Position).Magnitude
			if distToTarget <= cfg.range then
				bypassWaypoints = nil
				stuckSeconds = 0
				humanoid:MoveTo(goalPos)
				if now - lastAttack >= cfg.cooldown then
					lastAttack = now
					zombie:SetAttribute("LastAttackTime", workspace:GetServerTimeNow())
					playZombieSFX(head, ZOMBIE_SFX.Attack, 0.72, voicePitch * math.random(92, 108) / 100, 58)
					local targetPlr = Players:GetPlayerFromCharacter(target)
					if not (targetPlr and targetPlr:GetAttribute("AdminGodMode") == true) then
						target.Humanoid:TakeDamage(cfg.damage)
					end
				end
			else
				local blocker = findBlockingStructureOnRay(root.Position, goalPos)
				if blocker then
					-- A structure lies between us and the player! First try to PATH AROUND IT cleanly without damaging it!
					if now >= nextPathRecompute or not bypassWaypoints then
						nextPathRecompute = now + 1.15
						local canBypass, wps = computeBypassPath(root.Position, goalPos, cfg.scale)
						if canBypass and wps then
							bypassWaypoints = wps
							wpIdx = 2
						else
							-- No open way around! Lock onto this exact blocking structure!
							bypassWaypoints = nil
							lockedStructure = blocker
							nextUnlockCheck = now + 2.2
						end
					end

					if not lockedStructure and bypassWaypoints then
						while wpIdx <= #bypassWaypoints and (bypassWaypoints[wpIdx].Position - root.Position).Magnitude <= 3.5 do
							wpIdx += 1
						end
						local nextWp = bypassWaypoints[wpIdx]
						if nextWp then
							humanoid:MoveTo(nextWp.Position)
						else
							bypassWaypoints = nil
							humanoid:MoveTo(goalPos)
						end
						-- Safety fallback: if physics still wedges zombie against the blocking structure, lock onto it
						if (root.Position - lastStuckPos).Magnitude < 0.75 then
							stuckSeconds += 0.25
							if stuckSeconds >= 1.5 then
								local _, sDist = getStructureSurfaceInfo(blocker, root.Position)
								if sDist <= cfg.range + 4.0 then
									lockedStructure = blocker
									bypassWaypoints = nil
									nextUnlockCheck = now + 2.2
								end
								stuckSeconds = 0
							end
						else
							stuckSeconds = 0
						end
						lastStuckPos = root.Position
					end
				else
					-- Direct clear path to player: walk straight without touching nearby structures!
					bypassWaypoints = nil
					stuckSeconds = 0
					lastStuckPos = root.Position
					humanoid:MoveTo(goalPos)
				end
			end
		elseif isAlerted and state.alertPos then
			local distAlert = (state.alertPos - root.Position).Magnitude
			if distAlert <= 8 then
				state.alertUntil = 0
				bypassWaypoints = nil
			else
				local blocker = findBlockingStructureOnRay(root.Position, state.alertPos)
				if blocker then
					if now >= nextPathRecompute or not bypassWaypoints then
						nextPathRecompute = now + 1.25
						local canBypass, wps = computeBypassPath(root.Position, state.alertPos, cfg.scale)
						if canBypass and wps then
							bypassWaypoints = wps
							wpIdx = 2
						else
							lockedStructure = blocker
							bypassWaypoints = nil
							nextUnlockCheck = now + 2.5
						end
					end
					if not lockedStructure and bypassWaypoints and bypassWaypoints[wpIdx] then
						if (bypassWaypoints[wpIdx].Position - root.Position).Magnitude <= 3.5 then
							wpIdx += 1
						end
						if bypassWaypoints[wpIdx] then
							humanoid:MoveTo(bypassWaypoints[wpIdx].Position)
						end
					end
				else
					bypassWaypoints = nil
					humanoid:MoveTo(state.alertPos)
				end
			end
		end
		task.wait(0.25)
	end
	zombieStates[zombie] = nil
end

local function spawnOneZombie(variantName, originPos, minD, maxD, alertTargetPos)
	local point = findSpawnPoint(originPos, minD, maxD)
	if not point then
		return nil
	end
	local zombie = template:Clone()
	local cfg = styleZombie(zombie, variantName)
	zombie:PivotTo(CFrame.new(point))
	zombie.Parent = zombieFolder
	pcall(function()
		zombie.HumanoidRootPart:SetNetworkOwner(nil)
	end)
	task.spawn(runZombie, zombie, cfg)
	if alertTargetPos then
		task.defer(function()
			local st = zombieStates[zombie]
			if st then
				st.alertPos = alertTargetPos
				st.alertUntil = os.clock() + 30
			end
		end)
	end
	return zombie
end

-- Owner-only Admin spawn hook (exact position spawn for fast testing!)
adminSpawnZombieEvent.Event:Connect(function(variantName, exactPos, count)
	if typeof(exactPos) ~= "Vector3" then
		return
	end
	local vName = ZOMBIE_VARIANTS[variantName] and variantName or "Walker"
	local n = math.clamp(tonumber(count) or 1, 1, 15)
	for i = 1, n do
		local ang = (i / n) * math.pi * 2
		local off = (n > 1) and Vector3.new(math.cos(ang) * 5.5, 0, math.sin(ang) * 5.5) or Vector3.zero
		local zombie = template:Clone()
		local cfg = styleZombie(zombie, vName)
		zombie:PivotTo(CFrame.new(exactPos + off + Vector3.new(0, 3.5, 0)))
		zombie.Parent = zombieFolder
		pcall(function()
			zombie.HumanoidRootPart:SetNetworkOwner(nil)
		end)
		task.spawn(runZombie, zombie, cfg)
	end
end)

-- Event horde surge for finale events (Helipad defense / Burn the Nest)
hordeAlertEvent.Event:Connect(function(centerPos, count)
	if typeof(centerPos) ~= "Vector3" then
		return
	end
	local night = math.max(1, nightNumber.Value)
	for _ = 1, math.min(count or 8, 12) do
		if #zombieFolder:GetChildren() < MAX_ZOMBIES + 6 then
			local v = chooseVariant(night)
			spawnOneZombie(v, centerPos, 65, 115, centerPos)
		end
		task.wait(0.35)
	end
end)

local function spawnWave()
	local night = nightNumber.Value

	-- Night 50 & Night 100 Boss Announcements & Spawns
	if night == 50 then
		noticeEvent:FireAllClients("NIGHT 50 BOSS: FOREST STALKER LORD HAS AWAKENED!")
		local chars = getAliveCharacters()
		if #chars > 0 then
			local anchor = chars[math.random(#chars)].HumanoidRootPart.Position
			spawnOneZombie("Night50Boss", anchor, 95, 150, anchor)
		end
	elseif night == 100 then
		noticeEvent:FireAllClients("NIGHT 100 FINAL BOSS: NIGHTMARE ALPHA HAS ARRIVED!")
		local chars = getAliveCharacters()
		if #chars > 0 then
			local anchor = chars[math.random(#chars)].HumanoidRootPart.Position
			spawnOneZombie("Night100Boss", anchor, 95, 150, anchor)
		end
	elseif night == 1 then
		noticeEvent:FireAllClients("Night 1 falls... Light a Campfire or Torch to survive!")
	elseif night == RUNNER_UNLOCK_NIGHT then
		noticeEvent:FireAllClients(("Night %d — Fast Runners have entered the forest!"):format(night))
	elseif night == BRUTE_UNLOCK_NIGHT then
		noticeEvent:FireAllClients(("Night %d — Massive Brutes have awakened in the dark!"):format(night))
	else
		noticeEvent:FireAllClients(("Night %d — Survive until dawn!"):format(night))
	end

	local total = 4 + night * 2 + #Players:GetPlayers() * 2
	for _ = 1, total do
		if phase.Value ~= "Night" then
			return
		end
		while #zombieFolder:GetChildren() >= MAX_ZOMBIES and phase.Value == "Night" do
			task.wait(2)
		end
		local characters = getAliveCharacters()
		if #characters > 0 and phase.Value == "Night" then
			local character = characters[math.random(#characters)]
			local variantName = chooseVariant(night)
			spawnOneZombie(variantName, character.HumanoidRootPart.Position)
		end
		task.wait(SPAWN_GAP)
	end
end

phase.Changed:Connect(function(value)
	local readyVal = ReplicatedStorage:FindFirstChild("GameReady")
	if readyVal and not readyVal.Value then
		return
	end
	if value == "Night" then
		task.spawn(spawnWave)
	elseif value == "Dusk" then
		noticeEvent:FireAllClients("Dusk approaches... Light a fire or find cover!")
	end
end)
