-- ForestGenerator (Script)
-- Location: Place "Forest" > ServerScriptService
-- Realistic multi-octave noise heightmap via Terrain:WriteVoxels (smooth hills, ridged mountains,
-- irregular pits/gullies/valleys, winding river, organic ponds, seamless 360° mountain rim).

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Match Loading Gate: freeze gameplay & display full-screen Loading screen until map + players are ready!
local gameReadyVal = ReplicatedStorage:FindFirstChild("GameReady")
if not gameReadyVal then
	gameReadyVal = Instance.new("BoolValue")
	gameReadyVal.Name = "GameReady"
	gameReadyVal.Parent = ReplicatedStorage
end
gameReadyVal.Value = false

local loadingStatusVal = ReplicatedStorage:FindFirstChild("LoadingStatus")
if not loadingStatusVal then
	loadingStatusVal = Instance.new("StringValue")
	loadingStatusVal.Name = "LoadingStatus"
	loadingStatusVal.Parent = ReplicatedStorage
end
loadingStatusVal.Value = "Generating forest terrain..."

local loadingProgressVal = ReplicatedStorage:FindFirstChild("LoadingProgress")
if not loadingProgressVal then
	loadingProgressVal = Instance.new("NumberValue")
	loadingProgressVal.Name = "LoadingProgress"
	loadingProgressVal.Parent = ReplicatedStorage
end
loadingProgressVal.Value = 0.08

local expectedPartySize = 1
local frozenRoots = {}

local function freezeCharacterWhileLoading(char)
	if gameReadyVal.Value or not char then
		return
	end
	task.spawn(function()
		local r = char:WaitForChild("HumanoidRootPart", 8)
		local h = char:WaitForChild("Humanoid", 8)
		if gameReadyVal.Value then
			return
		end
		if r then
			r.Anchored = true
			frozenRoots[r] = true
		end
		if h then
			h.WalkSpeed = 0
			h.JumpPower = 0
		end
	end)
end

local function trackJoiningPlayer(plr)
	pcall(function()
		local jd = plr:GetJoinData()
		local td = jd and jd.TeleportData
		if type(td) == "table" and tonumber(td.partySize) then
			expectedPartySize = math.max(expectedPartySize, math.clamp(math.floor(tonumber(td.partySize)), 1, 6))
		end
	end)
	if not gameReadyVal.Value then
		if plr.Character then
			freezeCharacterWhileLoading(plr.Character)
		end
		plr.CharacterAdded:Connect(freezeCharacterWhileLoading)
	end
end

Players.PlayerAdded:Connect(trackJoiningPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	trackJoiningPlayer(p)
end

local terrain = workspace.Terrain
pcall(function()
	terrain.WaterWaveSize = 0.22
	terrain.WaterWaveSpeed = 8
	terrain.WaterReflectance = 0.25
	terrain.WaterTransparency = 0.52
	terrain.WaterColor = Color3.fromRGB(16, 38, 40)
	-- Moody woodland terrain palette (readable lush green in Day, eerie dark at Night)
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(64, 96, 52))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(60, 90, 48))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(70, 56, 44))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(74, 78, 84))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(96, 88, 74))
end)

local rng = Random.new()
local SEED_A = rng:NextNumber(-5000, 5000)
local SEED_B = rng:NextNumber(-5000, 5000)
local SEED_C = rng:NextNumber(-5000, 5000)

local WORLD_RADIUS = 1760
local PLAYABLE_RADIUS = 1480
local BARRIER_RADIUS = 1500
local WATER_Y = -4

-- River curve parameters (random orientation & meander every server)
local riverAngle = rng:NextNumber(0, math.pi * 2)
local rCos, rSin = math.cos(riverAngle), math.sin(riverAngle)
local riverFreq = rng:NextNumber(0.0020, 0.0032)
local riverAmp = rng:NextNumber(140, 260)
local riverPhase = rng:NextNumber(0, math.pi * 2)

-- Elongated gully orientation (random angle so gullies/valleys feel organic)
local gullyAngle = rng:NextNumber(0, math.pi * 2)
local gCos, gSin = math.cos(gullyAngle), math.sin(gullyAngle)

-- 5 Organic Ponds (irregular noise-warped basins)
local ponds = {}
for i = 1, 5 do
	local a = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(240, PLAYABLE_RADIUS - 240)
	table.insert(ponds, {
		x = math.cos(a) * d,
		z = math.sin(a) * d,
		r = rng:NextNumber(34, 56),
	})
end

local function smoothstep(edge0, edge1, x)
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Continuous realistic heightmap (returns surfaceY, riverMask)
local function sampleHeight(x, z)
	local dist = math.sqrt(x * x + z * z)

	-- 1. Broad rolling forest hills (3-octave fBm)
	local n1 = math.noise(x * 0.0012 + SEED_A, z * 0.0012 + SEED_B)
	local n2 = math.noise(x * 0.0032 + SEED_B, z * 0.0032 + SEED_C)
	local n3 = math.noise(x * 0.0085 + SEED_C, z * 0.0085 + SEED_A)
	local h = n1 * 24 + n2 * 9.5 + n3 * 2.8 + 10

	-- 2. Natural interior ridged mountains (sharp organic crests, NOT balls!)
	local mMask = smoothstep(0.18, 0.62, math.noise(x * 0.00085 + SEED_C, z * 0.00085 + SEED_A) + 0.15)
	if mMask > 0.001 then
		local r1 = 1 - math.abs(math.noise(x * 0.0018 + SEED_A, z * 0.0018 + SEED_C))
		local r2 = 1 - math.abs(math.noise(x * 0.0042 + SEED_B, z * 0.0042 + SEED_A))
		local ridge = (r1 * r1 * r1) * 62 + (r2 * r2) * 16
		h += ridge * mMask
	end

	-- 3. Irregular pits, small hollows & elongated gullies/valleys (natural erosion)
	-- Domain warp so gullies curve organically
	local wx = x + math.noise(x * 0.003 + SEED_A, z * 0.003 + SEED_B) * 65
	local wz = z + math.noise(x * 0.003 + SEED_C, z * 0.003 + SEED_A) * 65
	local gx = wx * gCos - wz * gSin
	local gz = wx * gSin + wz * gCos
	-- Stretched noise creates long narrow valleys/trenches + varied widths
	local gullyNoise = math.noise(gx * 0.0055 + SEED_B, gz * 0.0016 + SEED_C)
	if gullyNoise < -0.28 then
		local depth = smoothstep(-0.28, -0.68, gullyNoise)
		h -= depth * 18
	end
	-- Small natural depressions / irregular hollows
	local pitNoise = math.noise(wx * 0.011 + SEED_C, wz * 0.011 + SEED_B)
	if pitNoise < -0.36 then
		local pDepth = smoothstep(-0.36, -0.72, pitNoise)
		h -= pDepth * 10
	end

	-- 4. Winding River carving smoothly across the forest
	local along = x * rCos + z * rSin
	local across = -x * rSin + z * rCos
	local meander = math.sin(along * riverFreq + riverPhase) * riverAmp + math.cos(along * riverFreq * 2.15) * 55
	local rDist = math.abs(across - meander)
	local rHalfW = 24 + math.noise(along * 0.006 + SEED_A, SEED_B) * 11
	local riverMask = 0
	if rDist < rHalfW + 34 then
		riverMask = 1 - smoothstep(rHalfW * 0.55, rHalfW + 34, rDist)
		local riverBed = WATER_Y - 8.5 + math.noise(x * 0.02, z * 0.02) * 2
		h = h * (1 - riverMask) + riverBed * riverMask
	end

	-- 5. Organic Irregular Ponds
	for _, pond in ipairs(ponds) do
		local dx, dz = x - pond.x, z - pond.z
		local pDist = math.sqrt(dx * dx + dz * dz)
		local warpR = pond.r * (1 + math.noise(x * 0.025 + SEED_A, z * 0.025 + SEED_B) * 0.35)
		if pDist < warpR + 26 then
			local pMask = 1 - smoothstep(warpR * 0.5, warpR + 26, pDist)
			local pondBed = WATER_Y - 7.5
			h = h * (1 - pMask) + pondBed * pMask
			if pMask > riverMask then
				riverMask = pMask
			end
		end
	end

	-- 6. Seamless Towering 360° Perimeter Mountain Range (hides map edge completely!)
	if dist > PLAYABLE_RADIUS - 40 then
		local rimT = smoothstep(PLAYABLE_RADIUS - 40, WORLD_RADIUS - 20, dist)
		local rimRidge = 1 - math.abs(math.noise(x * 0.0024 + SEED_B, z * 0.0024 + SEED_C))
		local rimDetail = math.noise(x * 0.006 + SEED_A, z * 0.006 + SEED_B) * 18
		local mountainBoost = rimT * (75 + (rimRidge * rimRidge) * 115 + rimDetail)
		-- Suppress river inside outer wall so edge stays closed
		h = math.max(h, 8) + mountainBoost
	end

	return h, riverMask, dist
end

-- =========================================================================
-- 1. WRITE VOXELS IN FAST CHUNKS (ONLY ALLOCATING NEEDED HEIGHT PER CHUNK)
-- =========================================================================

local VOX = 4
local CHUNK_VOX = 32 -- 128 x 128 studs per chunk
local CHUNK_STUDS = CHUNK_VOX * VOX
local HALF_CHUNKS = math.ceil((WORLD_RADIUS + 40) / CHUNK_STUDS)

local chunksDone = 0
for cx = -HALF_CHUNKS, HALF_CHUNKS - 1 do
	for cz = -HALF_CHUNKS, HALF_CHUNKS - 1 do
		local x0 = cx * CHUNK_STUDS
		local z0 = cz * CHUNK_STUDS
		local midX = x0 + CHUNK_STUDS * 0.5
		local midZ = z0 + CHUNK_STUDS * 0.5
		if (midX * midX + midZ * midZ) <= (WORLD_RADIUS + CHUNK_STUDS) ^ 2 then
			-- Pre-sample chunk height grid (32 x 32)
			local hGrid = table.create(CHUNK_VOX * CHUNK_VOX)
			local mGrid = table.create(CHUNK_VOX * CHUNK_VOX)
			local minH, maxH = 1e9, -1e9
			local idx = 0
			for ix = 1, CHUNK_VOX do
				local wx = x0 + (ix - 0.5) * VOX
				for iz = 1, CHUNK_VOX do
					local wz = z0 + (iz - 0.5) * VOX
					local h, rMask, dist = sampleHeight(wx, wz)
					idx += 1
					hGrid[idx] = h
					mGrid[idx] = rMask
					if dist <= WORLD_RADIUS + 36 then
						if h < minH then minH = h end
						if h > maxH then maxH = h end
					end
				end
			end

			if maxH > -1e8 then
				local yMinVox = math.floor((math.min(minH, WATER_Y) - 12) / VOX)
				local yMaxVox = math.ceil((math.max(maxH, WATER_Y) + 4) / VOX)
				local yCount = math.max(2, yMaxVox - yMinVox + 1)

				local mats = table.create(CHUNK_VOX)
				local occs = table.create(CHUNK_VOX)
				for ix = 1, CHUNK_VOX do
					local colM = table.create(yCount)
					local colO = table.create(yCount)
					for iy = 1, yCount do
						colM[iy] = table.create(CHUNK_VOX, Enum.Material.Air)
						colO[iy] = table.create(CHUNK_VOX, 0)
					end
					mats[ix] = colM
					occs[ix] = colO
				end

				for ix = 1, CHUNK_VOX do
					local wx = x0 + (ix - 0.5) * VOX
					for iz = 1, CHUNK_VOX do
						local wz = z0 + (iz - 0.5) * VOX
						local distSq = wx * wx + wz * wz
						if distSq <= (WORLD_RADIUS + 20) ^ 2 then
							local gIdx = (ix - 1) * CHUNK_VOX + iz
							local h = hGrid[gIdx]
							local rMask = mGrid[gIdx]

							-- Estimate local slope from neighbors for realistic Rock cliffs vs Grass
							local hR = (ix < CHUNK_VOX) and hGrid[gIdx + CHUNK_VOX] or h
							local hF = (iz < CHUNK_VOX) and hGrid[gIdx + 1] or h
							local slope = math.max(math.abs(hR - h), math.abs(hF - h)) / VOX

							local topMat = Enum.Material.Grass
							if h < WATER_Y + 1.2 then
								topMat = (rMask > 0.35) and Enum.Material.Sand or Enum.Material.Ground
							elseif slope > 0.72 or h > 72 then
								topMat = Enum.Material.Rock
							elseif slope > 0.48 and h > 42 then
								topMat = Enum.Material.Ground
							end

							for iy = 1, yCount do
								local wy = (yMinVox + iy - 1) * VOX + 2
								local diff = h - wy
								if diff >= 2 then
									mats[ix][iy][iz] = (diff > 6) and Enum.Material.Rock or topMat
									occs[ix][iy][iz] = 1
								elseif diff > -2 then
									mats[ix][iy][iz] = topMat
									occs[ix][iy][iz] = math.clamp((diff + 2) / 4, 0.05, 1)
								elseif wy <= WATER_Y + 1 and rMask > 0.2 then
									mats[ix][iy][iz] = Enum.Material.Water
									occs[ix][iy][iz] = math.clamp((WATER_Y + 1 - wy) / 2, 0.2, 1)
								end
							end
						end
					end
				end

				local region = Region3.new(
					Vector3.new(x0, yMinVox * VOX, z0),
					Vector3.new(x0 + CHUNK_STUDS, (yMaxVox + 1) * VOX, z0 + CHUNK_STUDS)
				)
				terrain:WriteVoxels(region, VOX, mats, occs)

				chunksDone += 1
				if chunksDone % 8 == 0 then
					task.wait()
				end
			end
		end
	end
end

-- =========================================================================
-- 2. INVISIBLE CIRCULAR MAP BOUNDARY + SNAP POIs TO TERRAIN
-- =========================================================================

local boundaryFolder = Instance.new("Folder")
boundaryFolder.Name = "InvisibleMapBoundary"
boundaryFolder.Parent = workspace

local WALL_SEGS = 64
for i = 1, WALL_SEGS do
	local a1 = ((i - 1) / WALL_SEGS) * math.pi * 2
	local a2 = (i / WALL_SEGS) * math.pi * 2
	local x1, z1 = math.cos(a1) * BARRIER_RADIUS, math.sin(a1) * BARRIER_RADIUS
	local x2, z2 = math.cos(a2) * BARRIER_RADIUS, math.sin(a2) * BARRIER_RADIUS
	local mx, mz = (x1 + x2) * 0.5, (z1 + z2) * 0.5
	local segLen = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2) + 8
	local wall = Instance.new("Part")
	wall.Name = "MapBarrier_" .. i
	wall.Anchored = true
	wall.CanCollide = true
	wall.Transparency = 1
	wall.Size = Vector3.new(10, 340, segLen)
	wall.CFrame = CFrame.lookAt(Vector3.new(mx, 120, mz), Vector3.new(x2, 120, z2))
	wall.Parent = boundaryFolder
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { terrain }

local function sampleGround(x, z, allowSteep)
	local res = workspace:Raycast(Vector3.new(x, 260, z), Vector3.new(0, -340, 0), rayParams)
	if not res or res.Material == Enum.Material.Water then
		return nil
	end
	if not allowSteep and res.Normal.Y < 0.78 then
		return nil
	end
	return res.Position, res.Normal
end

local horrorPropsFolder = Instance.new("Folder")
horrorPropsFolder.Name = "HorrorProps"
horrorPropsFolder.Parent = workspace

local function spawnGroundMist(pos, sizeXZ, rate)
	local pad = Instance.new("Part")
	pad.Name = "GroundMist"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Size = Vector3.new(sizeXZ or 26, 1, sizeXZ or 26)
	pad.CFrame = CFrame.new(pos.X, pos.Y + 0.8, pos.Z)
	pad.Parent = horrorPropsFolder

	local mist = Instance.new("ParticleEmitter")
	mist.Name = "FogEmitter"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(145, 160, 172), Color3.fromRGB(80, 92, 108))
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.72),
		NumberSequenceKeypoint.new(0.75, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 7),
		NumberSequenceKeypoint.new(0.5, 13),
		NumberSequenceKeypoint.new(1, 17),
	})
	mist.Lifetime = NumberRange.new(6, 11)
	mist.Rate = rate or 3.5
	mist.Speed = NumberRange.new(0.4, 1.4)
	mist.SpreadAngle = Vector2.new(85, 85)
	mist.RotSpeed = NumberRange.new(-10, 10)
	mist.Rotation = NumberRange.new(0, 360)
	mist.LightEmission = 0.05
	mist.LightInfluence = 0.85
	mist:SetAttribute("BaseRate", rate or 3.5)
	mist.Parent = pad
	CollectionService:AddTag(mist, "WeatherMist")
end

local function makeFlickerLantern(pos, lightColor, brightness, range, tagName)
	local post = Instance.new("Model")
	post.Name = "HauntedLantern"

	local pole = Instance.new("Part")
	pole.Name = "Pole"
	pole.Anchored = true
	pole.Material = Enum.Material.Wood
	pole.Color = Color3.fromRGB(48, 36, 26)
	pole.Size = Vector3.new(0.55, 8.5, 0.55)
	pole.CFrame = CFrame.new(pos.X, pos.Y + 4.1, pos.Z) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
	pole.Parent = post

	local arm = Instance.new("Part")
	arm.Name = "Arm"
	arm.Anchored = true
	arm.Material = Enum.Material.Wood
	arm.Color = Color3.fromRGB(48, 36, 26)
	arm.Size = Vector3.new(2.2, 0.35, 0.35)
	arm.CFrame = pole.CFrame * CFrame.new(0.9, 3.8, 0)
	arm.Parent = post

	local bulb = Instance.new("Part")
	bulb.Name = "LanternGlass"
	bulb.Anchored = true
	bulb.CanCollide = false
	bulb.Material = Enum.Material.Neon
	bulb.Color = lightColor
	bulb.Size = Vector3.new(0.75, 1.0, 0.75)
	bulb.CFrame = pole.CFrame * CFrame.new(1.75, 3.1, 0)
	bulb.Parent = post

	local light = Instance.new("PointLight")
	light.Name = "LampLight"
	light.Color = lightColor
	light.Brightness = brightness
	light.Range = range
	light.Shadows = true
	light.Parent = bulb
	light:SetAttribute("BaseBrightness", brightness)
	CollectionService:AddTag(light, tagName or "FlickerLight")

	post.PrimaryPart = pole
	post.Parent = horrorPropsFolder
	return post
end

local levelTerrainSmooth
local buildExtinguishedCampfire
local computeWorldAABB

local function dressPOIForHorror(folderName, child, pos)
	if folderName == "Villages" or folderName == "Cabins" then
		local ang = rng:NextNumber(0, math.pi * 2)
		local lp = sampleGround(pos.X + math.cos(ang) * 14, pos.Z + math.sin(ang) * 14, true)
		if lp then
			makeFlickerLantern(lp, Color3.fromRGB(255, 168, 76), 1.6, 30, "FlickerLight")
		end
		spawnGroundMist(pos, 32, 3.5)
	elseif folderName == "AbandonedTents" then
		local pitPos = sampleGround(pos.X + 5.5, pos.Z + 4.5, true) or Vector3.new(pos.X + 5.5, pos.Y, pos.Z + 4.5)
		buildExtinguishedCampfire(horrorPropsFolder, pitPos, 5.2)
	elseif folderName == "SpecialLandmarks" then
		if child.Name == "RadioTower" then
			local beacon = child:FindFirstChild("Beacon")
			if beacon and beacon:IsA("BasePart") then
				beacon.Material = Enum.Material.Neon
				beacon.Color = Color3.fromRGB(255, 36, 36)
				local redLight = Instance.new("PointLight")
				redLight.Color = Color3.fromRGB(255, 36, 36)
				redLight.Brightness = 3.2
				redLight.Range = 55
				redLight:SetAttribute("BaseBrightness", 3.2)
				redLight.Parent = beacon
				CollectionService:AddTag(redLight, "PulseRedLight")
			end
			spawnGroundMist(pos, 36, 4.0)
		elseif child.Name == "LabBunker" then
			local door = child:FindFirstChild("BlastDoor") or child:FindFirstChild("BunkerBody")
			if door and door:IsA("BasePart") then
				local labLight = Instance.new("PointLight")
				labLight.Color = Color3.fromRGB(98, 255, 132)
				labLight.Brightness = 1.9
				labLight.Range = 36
				labLight.Shadows = true
				labLight:SetAttribute("BaseBrightness", 1.9)
				labLight.Parent = door
				CollectionService:AddTag(labLight, "FlickerLight")
			end
			spawnGroundMist(pos, 34, 4.2)
		else
			makeFlickerLantern(pos + Vector3.new(10, 0, 10), Color3.fromRGB(220, 175, 110), 1.4, 28, "FlickerLight")
			spawnGroundMist(pos, 30, 3.2)
		end
	end
end

local poiProtected = {}

-- Samples natural height across a footprint (center + 8 perimeter points) to find a flush, mound-free elevation
local function computeFlushTargetY(cx, cz, halfW, halfD)
	local pts = {
		{ 0, 0 },
		{ halfW, 0 }, { -halfW, 0 }, { 0, halfD }, { 0, -halfD },
		{ halfW * 0.72, halfD * 0.72 }, { -halfW * 0.72, halfD * 0.72 },
		{ halfW * 0.72, -halfD * 0.72 }, { -halfW * 0.72, -halfD * 0.72 },
	}
	local sumY, minY, maxY = 0, math.huge, -math.huge
	for _, off in ipairs(pts) do
		local h = sampleHeight(cx + off[1], cz + off[2])
		sumY += h
		if h < minY then minY = h end
		if h > maxY then maxY = h end
	end
	return sumY / #pts, minY, maxY
end

-- Smoothly grades terrain flush with surroundings using ReadVoxels/WriteVoxels + cosine feathering:
-- ZERO raised brown dirt mounds, ZERO sharp voxel ledges, ZERO tall grass blades poking through indoor floors!
levelTerrainSmooth = function(cx, targetY, cz, halfW, halfD, yaw, featherDist, clearanceH, innerMat, isCircle)
	local fDist = math.max(8, featherDist or 14)
	local maxExtent = isCircle and (halfW + fDist + 6) or (math.sqrt(halfW * halfW + halfD * halfD) + fDist + 6)
	local _, minSurrY, maxSurrY = computeFlushTargetY(cx, cz, maxExtent * 0.75, maxExtent * 0.75)

	local x0 = math.floor((cx - maxExtent) / 4) * 4
	local x1 = math.ceil((cx + maxExtent) / 4) * 4
	local z0 = math.floor((cz - maxExtent) / 4) * 4
	local z1 = math.ceil((cz + maxExtent) / 4) * 4
	local y0 = math.floor((math.min(targetY, minSurrY) - 8) / 4) * 4
	local y1 = math.ceil((math.max(targetY, maxSurrY) + math.max(18, (clearanceH or 20) + 6)) / 4) * 4

	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1))
	local ok, mats, occs = pcall(function()
		return terrain:ReadVoxels(region, 4)
	end)
	if not ok or not mats or not mats[1] or not mats[1][1] then
		return targetY
	end

	local nx = #mats
	local ny = #mats[1]
	local nz = #mats[1][1]
	local cosY = math.cos(-(yaw or 0))
	local sinY = math.sin(-(yaw or 0))
	local useMat = innerMat or Enum.Material.LeafyGrass

	for ix = 1, nx do
		local wx = x0 + (ix - 0.5) * 4
		local dx = wx - cx
		for iz = 1, nz do
			local wz = z0 + (iz - 0.5) * 4
			local dz = wz - cz
			local edgeDist
			if isCircle then
				edgeDist = math.max(0, math.sqrt(dx * dx + dz * dz) - halfW)
			else
				local lx = dx * cosY - dz * sinY
				local lz = dx * sinY + dz * cosY
				local qx = math.max(0, math.abs(lx) - halfW)
				local qz = math.max(0, math.abs(lz) - halfD)
				edgeDist = math.sqrt(qx * qx + qz * qz)
			end

			if edgeDist < fDist then
				local origH, rMask = sampleHeight(wx, wz)
				if origH > WATER_Y + 1.5 and rMask <= 0.25 then
					local blend = 1 - smoothstep(0, fDist, edgeDist)
					local finalH = origH + (targetY - origH) * blend
					local colMat
					if edgeDist <= 1.2 then
						colMat = useMat
					else
						colMat = (origH > 72) and Enum.Material.Rock or Enum.Material.Grass
					end
					for iy = 1, ny do
						local wy = y0 + (iy - 0.5) * 4
						local diff = finalH - wy
						if diff >= 2 then
							mats[ix][iy][iz] = (diff > 6) and Enum.Material.Rock or colMat
							occs[ix][iy][iz] = 1
						elseif diff > -2 then
							mats[ix][iy][iz] = colMat
							occs[ix][iy][iz] = math.clamp((diff + 2) / 4, 0.05, 1)
						else
							mats[ix][iy][iz] = Enum.Material.Air
							occs[ix][iy][iz] = 0
						end
					end
				end
			end
		end
	end

	pcall(function()
		terrain:WriteVoxels(region, 4, mats, occs)
	end)
	local exact = sampleGround(cx, cz, true)
	return exact and exact.Y or targetY
end

local function levelTerrainPad(cx, cy, cz, radius, clearanceH, mat)
	local avgY = computeFlushTargetY(cx, cz, radius * 0.85, radius * 0.85)
	local flushY = math.min(cy or avgY, avgY + 0.25)
	return levelTerrainSmooth(cx, flushY, cz, radius, radius, 0, 16, clearanceH, mat or Enum.Material.LeafyGrass, true)
end

local function levelTerrainBox(cx, targetY, cz, halfW, halfD, yaw, featherDist, clearanceH, mat)
	return levelTerrainSmooth(cx, targetY, cz, halfW, halfD, yaw, featherDist or 14, clearanceH, mat or Enum.Material.LeafyGrass, false)
end

-- Cold, extinguished campfire model: scorched dirt clearing (no green grass!), ash bed, charred stone ring & burnt firewood logs (ZERO glowing red ball!)
buildExtinguishedCampfire = function(parent, pos, dirtRadius)
	local pitY = pos.Y
	if dirtRadius and dirtRadius > 0 then
		local avgY = computeFlushTargetY(pos.X, pos.Z, dirtRadius * 0.75, dirtRadius * 0.75)
		pitY = levelTerrainSmooth(pos.X, avgY, pos.Z, dirtRadius, dirtRadius, 0, 7, 10, Enum.Material.Ground, true)
	end

	local pit = Instance.new("Model")
	pit.Name = "ExtinguishedCampfire"

	-- Flush dark ash & soot bed in center of firepit
	local ashBed = Instance.new("Part")
	ashBed.Name = "AshBed"
	ashBed.Shape = Enum.PartType.Cylinder
	ashBed.Anchored = true
	ashBed.CanCollide = false
	ashBed.Material = Enum.Material.Sand
	ashBed.Color = Color3.fromRGB(34, 32, 32)
	ashBed.Size = Vector3.new(0.22, 3.5, 3.5)
	ashBed.CFrame = CFrame.new(pos.X, pitY + 0.04, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ashBed.Parent = pit
	pit.PrimaryPart = ashBed

	-- Inner charcoal soot mound (flat, dead, dark charcoal)
	local sootCore = Instance.new("Part")
	sootCore.Name = "CharcoalAsh"
	sootCore.Shape = Enum.PartType.Cylinder
	sootCore.Anchored = true
	sootCore.CanCollide = false
	sootCore.Material = Enum.Material.Slate
	sootCore.Color = Color3.fromRGB(22, 20, 20)
	sootCore.Size = Vector3.new(0.32, 2.2, 2.2)
	sootCore.CFrame = CFrame.new(pos.X, pitY + 0.09, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	sootCore.Parent = pit

	-- Organic ring of soot-darkened campfire stones
	local stoneCount = 8
	for s = 1, stoneCount do
		local a = (s / stoneCount) * math.pi * 2 + rng:NextNumber(-0.14, 0.14)
		local rOff = 2.05 + rng:NextNumber(-0.18, 0.18)
		local sx = pos.X + math.cos(a) * rOff
		local sz = pos.Z + math.sin(a) * rOff
		local sp = sampleGround(sx, sz, true)
		local sy = sp and sp.Y or pitY
		local shade = rng:NextInteger(44, 62)
		local st = Instance.new("Part")
		st.Name = "FireStone_" .. s
		st.Anchored = true
		st.CanCollide = false
		st.Material = Enum.Material.Slate
		st.Color = Color3.fromRGB(shade, shade, shade + 3)
		st.Size = Vector3.new(rng:NextNumber(0.85, 1.25), rng:NextNumber(0.55, 0.85), rng:NextNumber(0.8, 1.15))
		st.CFrame = CFrame.new(sx, sy + st.Size.Y * 0.34, sz)
			* CFrame.Angles(rng:NextNumber(-0.18, 0.18), a + rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.18, 0.18))
		st.Parent = pit
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = st
	end

	-- Crisscrossed burnt / charred firewood logs (extinguished, blackened in the middle, scorched bark on outer ends)
	local logSpecs = {
		{ yaw = 0.25, tilt = 10, len = 2.8, dia = 0.42, ox = 0.05, oy = 0.28, oz = 0.0 },
		{ yaw = 1.38, tilt = 16, len = 2.5, dia = 0.38, ox = -0.10, oy = 0.36, oz = 0.08 },
		{ yaw = 2.42, tilt = 13, len = 2.6, dia = 0.40, ox = 0.12, oy = 0.32, oz = -0.12 },
		{ yaw = 3.95, tilt = 20, len = 2.2, dia = 0.34, ox = -0.18, oy = 0.44, oz = -0.05 },
		{ yaw = 5.10, tilt = 8, len = 1.9, dia = 0.30, ox = 0.22, oy = 0.22, oz = 0.20 },
	}
	for i, ls in ipairs(logSpecs) do
		local logCF = CFrame.new(pos.X + ls.ox, pitY + ls.oy, pos.Z + ls.oz)
			* CFrame.Angles(0, ls.yaw + rng:NextNumber(-0.18, 0.18), math.rad(ls.tilt))

		-- Main scorched dark wood log
		local burntLog = Instance.new("Part")
		burntLog.Name = "CharredLog_" .. i
		burntLog.Shape = Enum.PartType.Cylinder
		burntLog.Anchored = true
		burntLog.CanCollide = false
		burntLog.Material = Enum.Material.Wood
		burntLog.Color = Color3.fromRGB(36, 26, 20)
		burntLog.Size = Vector3.new(ls.len, ls.dia, ls.dia)
		burntLog.CFrame = logCF
		burntLog.Parent = pit

		-- Heavily charred black center/burned tip where fire used to burn
		local charSection = Instance.new("Part")
		charSection.Name = "BurntChar_" .. i
		charSection.Shape = Enum.PartType.Cylinder
		charSection.Anchored = true
		charSection.CanCollide = false
		charSection.Material = Enum.Material.Slate
		charSection.Color = Color3.fromRGB(16, 15, 16)
		charSection.Size = Vector3.new(ls.len * 0.54, ls.dia * 1.03, ls.dia * 1.03)
		charSection.CFrame = logCF * CFrame.new(rng:NextNumber(-0.18, 0.18), 0, 0)
		charSection.Parent = pit
	end

	-- Scattered broken charcoal chunks & ash pieces inside the stone ring
	for c = 1, 6 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(0.25, 1.35)
		local chunk = Instance.new("Part")
		chunk.Name = "CharcoalChunk_" .. c
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.Material = Enum.Material.Slate
		chunk.Color = (c % 2 == 0) and Color3.fromRGB(18, 17, 18) or Color3.fromRGB(30, 28, 28)
		chunk.Size = Vector3.new(rng:NextNumber(0.26, 0.52), rng:NextNumber(0.16, 0.30), rng:NextNumber(0.22, 0.44))
		chunk.CFrame = CFrame.new(pos.X + math.cos(ang) * rad, pitY + 0.16, pos.Z + math.sin(ang) * rad)
			* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 6), rng:NextNumber(0, 3))
		chunk.Parent = pit
	end

	pit.Parent = parent
	return pit, pitY
end

-- Detects tiny protruding under-floor supports/debris on Creator Store models so the main floor sits flush on terrain
local function computeModelFloorTrim(model, bboxCF, bboxSize)
	local bboxBottomY = bboxCF.Position.Y - bboxSize.Y * 0.5
	local parts = {}
	local totalArea = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "UprightRoot" and d.Transparency < 0.85 then
			local cf, sz = d.CFrame, d.Size
			local halfY = (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) * 0.5
			local halfX = (math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z) * 0.5
			local halfZ = (math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) * 0.5
			local area = (halfX * 2) * (halfZ * 2)
			totalArea += area
			table.insert(parts, { bottomY = cf.Position.Y - halfY, area = area })
		end
	end
	if #parts < 4 or totalArea <= 1 then
		return 0
	end
	table.sort(parts, function(a, b)
		return a.bottomY < b.bottomY
	end)
	local accum = 0
	local mainFloorY = bboxBottomY
	for _, info in ipairs(parts) do
		accum += info.area
		if accum >= totalArea * 0.14 then
			mainFloorY = info.bottomY
			break
		end
	end
	local diff = mainFloorY - bboxBottomY
	if diff > 0.35 then
		return math.min(diff, bboxSize.Y * 0.65)
	end
	return 0
end

-- Exact physical bottom trim for imported CSG/Mesh tents & buildings:
-- Fixes hollow rotated Union OBBs floating 6+ studs WITHOUT EVER burying multi-story houses whose ground floor sits at minV.Y!
local function computeExactMeshBottomTrim(model)
	local _, sz, minV = computeWorldAABB(model)
	if sz.Y < 1 or sz.X < 1 or sz.Z < 1 then
		return 0
	end

	-- Save & temporarily enable CanQuery on all opaque visual parts for accurate CSG/Mesh upward raycasting
	local savedQuery = {}
	local regularPartBottoms = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "UprightRoot" and d.Transparency < 0.85 then
			savedQuery[d] = d.CanQuery
			d.CanQuery = true
			if d.ClassName == "Part" or d.ClassName == "WedgePart" or d.ClassName == "CornerWedgePart" then
				local cf, ps = d.CFrame, d.Size
				local hy = (math.abs(cf.RightVector.Y) * ps.X + math.abs(cf.UpVector.Y) * ps.Y + math.abs(cf.LookVector.Y) * ps.Z) * 0.5
				table.insert(regularPartBottoms, cf.Position.Y - hy)
			end
		end
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }

	local hitYs = {}
	local gridN = 9
	local castLen = sz.Y + 8
	for ix = 0, gridN - 1 do
		local fx = (ix + 0.5) / gridN
		local rx = minV.X + fx * sz.X
		for iz = 0, gridN - 1 do
			local fz = (iz + 0.5) / gridN
			local rz = minV.Z + fz * sz.Z
			local res = workspace:Raycast(Vector3.new(rx, minV.Y - 4, rz), Vector3.new(0, castLen, 0), rp)
			if res and res.Instance and res.Instance.Name ~= "UprightRoot" and res.Instance.Transparency < 0.85 then
				table.insert(hitYs, res.Position.Y)
			end
		end
	end

	for part, prevQ in pairs(savedQuery) do
		if part.Parent then
			part.CanQuery = prevQ
		end
	end

	-- Use the VERY LOWEST physical geometry hit (index 1, NEVER 8%-10% percentile which skips ground floors on multi-story buildings!)
	local bestBottomY = minV.Y
	if #hitYs >= 1 then
		table.sort(hitYs)
		bestBottomY = hitYs[1]
	end

	-- Guard against rotated hollow CSG UnionOperation (e.g. Tent 295872867 / 516532273) extending >1.2 studs below the VERY LOWEST regular Part!
	if #regularPartBottoms >= 3 then
		table.sort(regularPartBottoms)
		local lowestRegY = regularPartBottoms[1]
		if (lowestRegY - minV.Y) > 1.2 and lowestRegY > bestBottomY then
			bestBottomY = lowestRegY
		end
	end

	return math.clamp(bestBottomY - minV.Y, 0, sz.Y * 0.65)
end

local function addFloorFoundationSkirt(model, padY)
	local floor = model:FindFirstChild("Floor", true)
	if floor and floor:IsA("BasePart") then
		local floorBot = floor.Position.Y - floor.Size.Y * 0.5
		local skirt = Instance.new("Part")
		skirt.Name = "FoundationSkirt"
		skirt.Anchored = true
		skirt.CanCollide = true
		skirt.Material = Enum.Material.Concrete
		skirt.Color = Color3.fromRGB(64, 62, 58)
		skirt.Size = Vector3.new(floor.Size.X + 0.6, 10, floor.Size.Z + 0.6)
		skirt.CFrame = CFrame.new(floor.Position.X, math.min(padY, floorBot) - 5.05, floor.Position.Z) * (floor.CFrame - floor.Position)
		skirt.Parent = model
	end
end

-- Unified Ground Pickup Builders (exact match to held Tools — organic stones, real scrap metal, forked stick & tactical flashlight!)
local function addGroundPiece(parent, name, size, cf, col, mat, shape, sphereMesh, reflectance)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.Reflectance = reflectance or 0
	p.Parent = parent
	if sphereMesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	return p
end

local function buildGroundStickModel(pos, yaw, scale)
	local s = scale or 1.45
	local m = Instance.new("Model")
	m.Name = "Stick"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.22 * s, pos.Z) * CFrame.Angles(0, yaw, 0)
	local main = addGroundPiece(m, "MainBranch", Vector3.new(1.55 * s, 0.24 * s, 0.24 * s), baseCF, Color3.fromRGB(116, 76, 42), Enum.Material.Wood, Enum.PartType.Cylinder)
	addGroundPiece(m, "CrookSegment", Vector3.new(0.85 * s, 0.20 * s, 0.20 * s), baseCF * CFrame.new(0.95 * s, 0.04 * s, 0.12 * s) * CFrame.Angles(0, math.rad(-18), math.rad(6)), Color3.fromRGB(104, 66, 36), Enum.Material.Wood, Enum.PartType.Cylinder)
	addGroundPiece(m, "SideTwig", Vector3.new(0.65 * s, 0.13 * s, 0.13 * s), baseCF * CFrame.new(-0.18 * s, 0.06 * s, -0.22 * s) * CFrame.Angles(0, math.rad(36), math.rad(10)), Color3.fromRGB(128, 86, 48), Enum.Material.Wood, Enum.PartType.Cylinder)
	addGroundPiece(m, "BarkEnd", Vector3.new(0.06 * s, 0.21 * s, 0.21 * s), baseCF * CFrame.new(-0.77 * s, 0, 0), Color3.fromRGB(168, 128, 84), Enum.Material.Wood, Enum.PartType.Cylinder)
	m.PrimaryPart = main
	return m
end

local function buildGroundStoneModel(pos, yaw, scale)
	local s = scale or 1.55
	local m = Instance.new("Model")
	m.Name = "SmallRock"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.26 * s, pos.Z) * CFrame.Angles(0, yaw, 0)
	local main = addGroundPiece(m, "StoneMain", Vector3.new(0.84 * s, 0.52 * s, 0.72 * s), baseCF * CFrame.Angles(0.08, 0.2, 0.06), Color3.fromRGB(118, 122, 130), Enum.Material.Slate, nil, true)
	addGroundPiece(m, "StoneLobe1", Vector3.new(0.58 * s, 0.42 * s, 0.54 * s), baseCF * CFrame.new(0.28 * s, -0.04 * s, -0.16 * s) * CFrame.Angles(0.25, 0.7, 0.15), Color3.fromRGB(98, 102, 110), Enum.Material.Rock, nil, true)
	addGroundPiece(m, "StoneLobe2", Vector3.new(0.48 * s, 0.36 * s, 0.46 * s), baseCF * CFrame.new(-0.26 * s, 0.06 * s, 0.14 * s) * CFrame.Angles(-0.2, 0.4, 0.25), Color3.fromRGB(134, 138, 146), Enum.Material.Slate, nil, true)
	m.PrimaryPart = main
	return m
end

local function buildGroundScrapModel(pos, yaw, scale)
	local s = scale or 1.5
	local m = Instance.new("Model")
	m.Name = "ScrapPile"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.24 * s, pos.Z) * CFrame.Angles(0, yaw, 0)
	local pipe = addGroundPiece(m, "ScrapPipe", Vector3.new(1.05 * s, 0.24 * s, 0.24 * s), baseCF * CFrame.new(-0.08 * s, 0.04 * s, 0.14 * s) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(114, 78, 56), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	local gearCF = baseCF * CFrame.new(0.24 * s, 0.02 * s, -0.18 * s) * CFrame.Angles(0, 0, math.rad(90))
	addGroundPiece(m, "ScrapGear", Vector3.new(0.14 * s, 0.62 * s, 0.62 * s), gearCF, Color3.fromRGB(124, 130, 138), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "GearHub", Vector3.new(0.17 * s, 0.22 * s, 0.22 * s), gearCF, Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	for ti = 0, 3 do
		addGroundPiece(m, "GearTooth_" .. ti, Vector3.new(0.74 * s, 0.11 * s, 0.14 * s), baseCF * CFrame.new(0.24 * s, 0.02 * s, -0.18 * s) * CFrame.Angles(0, math.rad(ti * 45), 0), Color3.fromRGB(112, 118, 126), Enum.Material.Metal)
	end
	addGroundPiece(m, "ScrapRebar", Vector3.new(1.12 * s, 0.11 * s, 0.11 * s), baseCF * CFrame.new(0.06 * s, 0.14 * s, -0.02 * s) * CFrame.Angles(0, math.rad(-42), math.rad(8)), Color3.fromRGB(86, 92, 100), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
	addGroundPiece(m, "ScrapNut", Vector3.new(0.14 * s, 0.22 * s, 0.22 * s), baseCF * CFrame.new(-0.34 * s, 0.02 * s, -0.22 * s) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(168, 118, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	m.PrimaryPart = pipe
	return m
end

local function buildGroundFlashlightModel(pos, yaw)
	local m = Instance.new("Model")
	m.Name = "FlashlightPickup"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.34, pos.Z) * CFrame.Angles(0, yaw, 0)
	local barrel = addGroundPiece(m, "BodyBarrel", Vector3.new(1.18, 0.32, 0.32), baseCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(54, 58, 66), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "KnurledGrip", Vector3.new(0.68, 0.35, 0.35), baseCF * CFrame.new(0, 0, 0.14) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 30, 36), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
	addGroundPiece(m, "AccentRing", Vector3.new(0.08, 0.36, 0.36), baseCF * CFrame.new(0, 0, -0.34) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(196, 148, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "HeadFlare", Vector3.new(0.18, 0.44, 0.44), baseCF * CFrame.new(0, 0, -0.48) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "HeadBezel", Vector3.new(0.28, 0.54, 0.54), baseCF * CFrame.new(0, 0, -0.68) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(32, 36, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "ReflectorCup", Vector3.new(0.08, 0.44, 0.44), baseCF * CFrame.new(0, 0, -0.78) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(218, 224, 232), Enum.Material.Metal, Enum.PartType.Cylinder, false, 0.45)
	addGroundPiece(m, "Lens", Vector3.new(0.06, 0.42, 0.42), baseCF * CFrame.new(0, 0, -0.83) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(186, 206, 224), Enum.Material.Glass, Enum.PartType.Cylinder)
	addGroundPiece(m, "TailCap", Vector3.new(0.18, 0.37, 0.37), baseCF * CFrame.new(0, 0, 0.62) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 32, 38), Enum.Material.Metal, Enum.PartType.Cylinder)
	addGroundPiece(m, "PowerSwitch", Vector3.new(0.12, 0.10, 0.22), baseCF * CFrame.new(0, 0.19, -0.20), Color3.fromRGB(212, 54, 48), Enum.Material.SmoothPlastic)
	local gl = Instance.new("PointLight")
	gl.Color = Color3.fromRGB(255, 236, 160)
	gl.Brightness = 0.9
	gl.Range = 9
	gl.Parent = barrel
	m.PrimaryPart = barrel
	return m
end

local function buildGroundBandageModel(pos, yaw)
	local m = Instance.new("Model")
	m.Name = "BandagePickup"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.32, pos.Z) * CFrame.Angles(0, yaw, 0)
	local roll = addGroundPiece(m, "BandageRoll", Vector3.new(0.92, 0.56, 0.56), baseCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(242, 240, 236), Enum.Material.Fabric, Enum.PartType.Cylinder)
	addGroundPiece(m, "CoreHole", Vector3.new(0.95, 0.18, 0.18), baseCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(168, 162, 152), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	addGroundPiece(m, "RedBand", Vector3.new(0.32, 0.59, 0.59), baseCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(206, 44, 48), Enum.Material.Fabric, Enum.PartType.Cylinder)
	addGroundPiece(m, "CrossH", Vector3.new(0.24, 0.08, 0.08), baseCF * CFrame.new(0, 0.30, 0), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
	addGroundPiece(m, "CrossV", Vector3.new(0.08, 0.08, 0.24), baseCF * CFrame.new(0, 0.30, 0), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
	local gl = Instance.new("PointLight")
	gl.Color = Color3.fromRGB(255, 165, 165)
	gl.Brightness = 0.85
	gl.Range = 8
	gl.Parent = roll
	m.PrimaryPart = roll
	return m
end

local function buildGroundMedkitModel(pos, yaw)
	local m = Instance.new("Model")
	m.Name = "MedkitPickup"
	local baseCF = CFrame.new(pos.X, pos.Y + 0.48, pos.Z) * CFrame.Angles(0, yaw, 0)
	local box = addGroundPiece(m, "CaseBody", Vector3.new(1.38, 0.84, 0.58), baseCF, Color3.fromRGB(218, 42, 46), Enum.Material.SmoothPlastic)
	addGroundPiece(m, "TrimBand", Vector3.new(1.40, 0.12, 0.60), baseCF * CFrame.new(0, 0.06, 0), Color3.fromRGB(244, 244, 244), Enum.Material.SmoothPlastic)
	addGroundPiece(m, "TopHandle", Vector3.new(0.54, 0.18, 0.14), baseCF * CFrame.new(0, 0.50, 0), Color3.fromRGB(238, 238, 240), Enum.Material.Plastic)
	addGroundPiece(m, "LatchL", Vector3.new(0.16, 0.18, 0.62), baseCF * CFrame.new(-0.42, 0.08, 0), Color3.fromRGB(62, 66, 74), Enum.Material.Metal)
	addGroundPiece(m, "LatchR", Vector3.new(0.16, 0.18, 0.62), baseCF * CFrame.new(0.42, 0.08, 0), Color3.fromRGB(62, 66, 74), Enum.Material.Metal)
	for _, zSide in ipairs({ -0.30, 0.30 }) do
		addGroundPiece(m, "CrossH", Vector3.new(0.42, 0.14, 0.04), baseCF * CFrame.new(0, -0.08, zSide), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
		addGroundPiece(m, "CrossV", Vector3.new(0.14, 0.42, 0.04), baseCF * CFrame.new(0, -0.08, zSide), Color3.fromRGB(252, 252, 252), Enum.Material.SmoothPlastic)
	end
	local gl = Instance.new("PointLight")
	gl.Color = Color3.fromRGB(255, 110, 110)
	gl.Brightness = 0.95
	gl.Range = 9
	gl.Parent = box
	m.PrimaryPart = box
	return m
end

local function makeStructPart(parent, name, size, cf, col, mat, canCollide, shape)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat or Enum.Material.WoodPlanks
	p.Anchored = true
	p.CanCollide = (canCollide ~= false)
	p.Parent = parent
	return p
end

local function makeStructWedge(parent, name, size, cf, col, mat, canCollide)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat or Enum.Material.WoodPlanks
	p.Anchored = true
	p.CanCollide = (canCollide ~= false)
	p.Parent = parent
	return p
end

local function addFlickerCeilingLight(parent, cf, size, bulbCol, lightCol, brightness, range)
	local bulb = makeStructPart(parent, "CeilingLamp", size, cf, bulbCol, Enum.Material.Neon, false)
	local pl = Instance.new("PointLight")
	pl.Color = lightCol
	pl.Brightness = brightness
	pl.Range = range
	pl.Shadows = true
	pl:SetAttribute("BaseBrightness", brightness)
	pl.Parent = bulb
	CollectionService:AddTag(pl, "FlickerLight")
	return bulb
end

-- Detailed Hanging Iron Lantern Chandelier (replaces plain neon ceiling block!)
local function addHangingLanternFixture(parent, ceilY, x, z, lightCol, brightness, range)
	local ironCol = Color3.fromRGB(36, 38, 44)
	local brassCol = Color3.fromRGB(168, 134, 68)
	local topCF = CFrame.new(x, ceilY, z)
	makeStructPart(parent, "LanternMount", Vector3.new(0.85, 0.16, 0.85), topCF * CFrame.new(0, -0.08, 0), ironCol, Enum.Material.Metal, false)
	makeStructPart(parent, "LanternRod", Vector3.new(0.12, 1.35, 0.12), topCF * CFrame.new(0, -0.78, 0), ironCol, Enum.Material.Metal, false)
	makeStructPart(parent, "LanternCap", Vector3.new(0.95, 0.18, 0.95), topCF * CFrame.new(0, -1.46, 0), ironCol, Enum.Material.Metal, false)
	makeStructPart(parent, "LanternBase", Vector3.new(0.82, 0.16, 0.82), topCF * CFrame.new(0, -2.26, 0), ironCol, Enum.Material.Metal, false)
	for _, ox in ipairs({ -0.34, 0.34 }) do
		for _, oz in ipairs({ -0.34, 0.34 }) do
			makeStructPart(parent, "LanternBar", Vector3.new(0.08, 0.82, 0.08), topCF * CFrame.new(ox, -1.86, oz), brassCol, Enum.Material.Metal, false)
		end
	end
	local bulb = makeStructPart(parent, "LanternCore", Vector3.new(0.46, 0.58, 0.46), topCF * CFrame.new(0, -1.86, 0), Color3.fromRGB(255, 214, 134), Enum.Material.Neon, false)
	local pl = Instance.new("PointLight")
	pl.Color = lightCol or Color3.fromRGB(255, 186, 98)
	pl.Brightness = brightness or 1.65
	pl.Range = range or 28
	pl.Shadows = true
	pl:SetAttribute("BaseBrightness", brightness or 1.65)
	pl.Parent = bulb
	CollectionService:AddTag(pl, "FlickerLight")
	return bulb
end

-- Framed See-Through Window with thin cross mullions, sill & optional interior curtains (wallCF +Z points inward)
local function addFramedWindow(parent, wallCF, winW, winH, trimCol, addCurtains, curtainCol, wallDepth)
	local frameT = 0.24
	local frameD = (wallDepth or 1.2) + 0.18
	makeStructPart(parent, "WinTop", Vector3.new(winW + frameT * 2, frameT, frameD), wallCF * CFrame.new(0, winH * 0.5 + frameT * 0.5, 0), trimCol, Enum.Material.Wood, true)
	makeStructPart(parent, "WinSill", Vector3.new(winW + frameT * 2 + 0.36, frameT + 0.06, frameD + 0.32), wallCF * CFrame.new(0, -winH * 0.5 - frameT * 0.5, 0), trimCol, Enum.Material.Wood, true)
	makeStructPart(parent, "WinLeft", Vector3.new(frameT, winH, frameD), wallCF * CFrame.new(-winW * 0.5 - frameT * 0.5, 0, 0), trimCol, Enum.Material.Wood, true)
	makeStructPart(parent, "WinRight", Vector3.new(frameT, winH, frameD), wallCF * CFrame.new(winW * 0.5 + frameT * 0.5, 0, 0), trimCol, Enum.Material.Wood, true)
	-- Crisp thin cross mullions
	makeStructPart(parent, "WinMullionV", Vector3.new(0.10, winH, 0.18), wallCF, trimCol, Enum.Material.Wood, false)
	makeStructPart(parent, "WinMullionH", Vector3.new(winW, 0.10, 0.18), wallCF, trimCol, Enum.Material.Wood, false)
	-- True clear see-through window glass (CanCollide = true to block zombies, Transparency = 0.68 so you see clearly outside!)
	local glass = makeStructPart(parent, "WinGlass", Vector3.new(winW - 0.06, winH - 0.06, 0.12), wallCF, Color3.fromRGB(168, 212, 232), Enum.Material.Glass, true)
	glass.Transparency = 0.68
	glass.Reflectance = 0.12
	glass.CastShadow = false
	if addCurtains then
		local cCol = curtainCol or Color3.fromRGB(132, 62, 54)
		local inZ = frameD * 0.5 + 0.12
		makeStructPart(parent, "CurtainRod", Vector3.new(winW + 1.5, 0.10, 0.10), wallCF * CFrame.new(0, winH * 0.5 + 0.42, inZ), Color3.fromRGB(48, 44, 42), Enum.Material.Metal, false)
		makeStructPart(parent, "CurtainL", Vector3.new(0.72, winH + 0.72, 0.16), wallCF * CFrame.new(-winW * 0.5 - 0.24, -0.05, inZ + 0.04), cCol, Enum.Material.Fabric, false)
		makeStructPart(parent, "CurtainR", Vector3.new(0.72, winH + 0.72, 0.16), wallCF * CFrame.new(winW * 0.5 + 0.24, -0.05, inZ + 0.04), cCol, Enum.Material.Fabric, false)
	end
end

-- Splits a solid wall part into 4 framed segments around a genuine hollow see-through window opening!
local function cutWindowOpeningInWall(parent, wallPart, alongOffset, winCenterY, winW, winH, trimCol, addCurtains, curtainCol, inwardFacingSign)
	if not (wallPart and wallPart:IsA("BasePart")) then
		return
	end
	local pos = wallPart.Position
	local sz = wallPart.Size
	local col = wallPart.Color
	local mat = wallPart.Material
	local baseName = wallPart.Name
	local wallBotY = pos.Y - sz.Y * 0.5
	local wallTopY = pos.Y + sz.Y * 0.5
	local winBotY = math.clamp(winCenterY - winH * 0.5, wallBotY + 0.6, wallTopY - 1.2)
	local winTopY = math.clamp(winCenterY + winH * 0.5, winBotY + 0.8, wallTopY - 0.5)
	local actualWinH = winTopY - winBotY
	local actualWinCY = (winBotY + winTopY) * 0.5
	local runsAlongZ = (sz.Z > sz.X)

	if runsAlongZ then
		local thickX = sz.X
		local spanZ = sz.Z
		local winCZ = pos.Z + alongOffset
		local wallMinZ = pos.Z - spanZ * 0.5
		local wallMaxZ = pos.Z + spanZ * 0.5
		local winMinZ = math.clamp(winCZ - winW * 0.5, wallMinZ + 0.8, wallMaxZ - 1.6)
		local winMaxZ = math.clamp(winCZ + winW * 0.5, winMinZ + 1.0, wallMaxZ - 0.8)
		local actualWinW = winMaxZ - winMinZ
		local actualWinCZ = (winMinZ + winMaxZ) * 0.5

		-- Side A (-Z) & Side B (+Z) full-height piers
		local lenA = winMinZ - wallMinZ
		if lenA > 0.1 then
			makeStructPart(parent, baseName .. "_A", Vector3.new(thickX, sz.Y, lenA), CFrame.new(pos.X, pos.Y, wallMinZ + lenA * 0.5), col, mat, true)
		end
		local lenB = wallMaxZ - winMaxZ
		if lenB > 0.1 then
			makeStructPart(parent, baseName .. "_B", Vector3.new(thickX, sz.Y, lenB), CFrame.new(pos.X, pos.Y, winMaxZ + lenB * 0.5), col, mat, true)
		end
		-- Lower sill wall & Upper header wall strictly spanning the window width
		local botH = winBotY - wallBotY
		if botH > 0.1 then
			makeStructPart(parent, baseName .. "_Bot", Vector3.new(thickX, botH, actualWinW), CFrame.new(pos.X, wallBotY + botH * 0.5, actualWinCZ), col, mat, true)
		end
		local topH = wallTopY - winTopY
		if topH > 0.1 then
			makeStructPart(parent, baseName .. "_Top", Vector3.new(thickX, topH, actualWinW), CFrame.new(pos.X, winTopY + topH * 0.5, actualWinCZ), col, mat, true)
		end
		-- Center glass + mullions + frame + interior curtains (+Z of winCF points inward along inwardFacingSign * X)
		local yaw = (inwardFacingSign >= 0) and math.rad(90) or math.rad(-90)
		addFramedWindow(parent, CFrame.new(pos.X, actualWinCY, actualWinCZ) * CFrame.Angles(0, yaw, 0), actualWinW, actualWinH, trimCol, addCurtains, curtainCol, thickX)
	else
		local thickZ = sz.Z
		local spanX = sz.X
		local winCX = pos.X + alongOffset
		local wallMinX = pos.X - spanX * 0.5
		local wallMaxX = pos.X + spanX * 0.5
		local winMinX = math.clamp(winCX - winW * 0.5, wallMinX + 0.8, wallMaxX - 1.6)
		local winMaxX = math.clamp(winCX + winW * 0.5, winMinX + 1.0, wallMaxX - 0.8)
		local actualWinW = winMaxX - winMinX
		local actualWinCX = (winMinX + winMaxX) * 0.5

		local lenA = winMinX - wallMinX
		if lenA > 0.1 then
			makeStructPart(parent, baseName .. "_A", Vector3.new(lenA, sz.Y, thickZ), CFrame.new(wallMinX + lenA * 0.5, pos.Y, pos.Z), col, mat, true)
		end
		local lenB = wallMaxX - winMaxX
		if lenB > 0.1 then
			makeStructPart(parent, baseName .. "_B", Vector3.new(lenB, sz.Y, thickZ), CFrame.new(winMaxX + lenB * 0.5, pos.Y, pos.Z), col, mat, true)
		end
		local botH = winBotY - wallBotY
		if botH > 0.1 then
			makeStructPart(parent, baseName .. "_Bot", Vector3.new(actualWinW, botH, thickZ), CFrame.new(actualWinCX, wallBotY + botH * 0.5, pos.Z), col, mat, true)
		end
		local topH = wallTopY - winTopY
		if topH > 0.1 then
			makeStructPart(parent, baseName .. "_Top", Vector3.new(actualWinW, topH, thickZ), CFrame.new(actualWinCX, winTopY + topH * 0.5, pos.Z), col, mat, true)
		end
		local yaw = (inwardFacingSign >= 0) and 0 or math.pi
		addFramedWindow(parent, CFrame.new(actualWinCX, actualWinCY, pos.Z) * CFrame.Angles(0, yaw, 0), actualWinW, actualWinH, trimCol, addCurtains, curtainCol, thickZ)
	end
	wallPart:Destroy()
end

-- Cozy Wooden Bed with corner posts, headboard, footboard, quilt, pillow & nightstand
local function addCozyBed(parent, baseCF, quiltCol)
	local darkWood = Color3.fromRGB(68, 44, 26)
	local midWood = Color3.fromRGB(104, 70, 40)
	local qCol = quiltCol or Color3.fromRGB(122, 52, 46)
	-- Main frame & legs
	makeStructPart(parent, "BedBase", Vector3.new(3.6, 0.65, 6.4), baseCF * CFrame.new(0, 0.95, 0), darkWood, Enum.Material.Wood, true)
	for _, px in ipairs({ -1.65, 1.65 }) do
		makeStructPart(parent, "BedPostHead", Vector3.new(0.32, 3.3, 0.32), baseCF * CFrame.new(px, 1.65, -3.1), darkWood, Enum.Material.Wood, true)
		makeStructPart(parent, "BedPostFoot", Vector3.new(0.32, 2.2, 0.32), baseCF * CFrame.new(px, 1.1, 3.1), darkWood, Enum.Material.Wood, true)
	end
	makeStructPart(parent, "BedHeadboard", Vector3.new(3.4, 2.1, 0.24), baseCF * CFrame.new(0, 2.1, -3.1), midWood, Enum.Material.WoodPlanks, true)
	makeStructPart(parent, "BedFootboard", Vector3.new(3.4, 1.1, 0.24), baseCF * CFrame.new(0, 1.5, 3.1), midWood, Enum.Material.WoodPlanks, true)
	-- Mattress, sheet fold, stitched quilt & soft pillow
	makeStructPart(parent, "BedMattress", Vector3.new(3.3, 0.56, 6.0), baseCF * CFrame.new(0, 1.54, 0), Color3.fromRGB(224, 218, 206), Enum.Material.Fabric, false)
	makeStructPart(parent, "BedQuilt", Vector3.new(3.42, 0.30, 4.35), baseCF * CFrame.new(0, 1.82, 0.85), qCol, Enum.Material.Fabric, false)
	makeStructPart(parent, "BedQuiltTrim", Vector3.new(3.46, 0.16, 0.55), baseCF * CFrame.new(0, 1.92, -1.05), Color3.fromRGB(204, 186, 152), Enum.Material.Fabric, false)
	makeStructPart(parent, "BedPillow", Vector3.new(2.3, 0.42, 1.25), baseCF * CFrame.new(0, 2.02, -2.15) * CFrame.Angles(math.rad(8), 0, 0), Color3.fromRGB(242, 238, 228), Enum.Material.Fabric, false)
end

-- Detailed 4-legged Wooden Table with runner, mug, journal & tabletop lantern + 4-legged Chair
local function addWoodTableAndChair(parent, tableCF, chairRelCF)
	local darkWood = Color3.fromRGB(72, 46, 28)
	local topWood = Color3.fromRGB(118, 82, 48)
	makeStructPart(parent, "TableTop", Vector3.new(3.4, 0.28, 4.8), tableCF * CFrame.new(0, 2.75, 0), topWood, Enum.Material.WoodPlanks, true)
	makeStructPart(parent, "TableApron", Vector3.new(2.9, 0.42, 4.3), tableCF * CFrame.new(0, 2.42, 0), darkWood, Enum.Material.Wood, false)
	for _, lx in ipairs({ -1.45, 1.45 }) do
		for _, lz in ipairs({ -2.1, 2.1 }) do
			makeStructPart(parent, "TableLeg", Vector3.new(0.28, 2.65, 0.28), tableCF * CFrame.new(lx, 1.32, lz), darkWood, Enum.Material.Wood, true)
		end
	end
	-- Cozy tabletop props: woven cloth runner, ceramic mug, open survival notebook, small desk candle
	makeStructPart(parent, "TableRunner", Vector3.new(1.3, 0.04, 4.86), tableCF * CFrame.new(0, 2.91, 0), Color3.fromRGB(132, 58, 48), Enum.Material.Fabric, false)
	makeStructPart(parent, "TableMug", Vector3.new(0.46, 0.36, 0.36), tableCF * CFrame.new(-0.75, 3.12, 0.95) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 212, 198), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	makeStructPart(parent, "TableBook", Vector3.new(0.95, 0.14, 1.25), tableCF * CFrame.new(0.65, 2.98, -0.75) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(64, 92, 68), Enum.Material.Fabric, false)
	makeStructPart(parent, "TablePlate", Vector3.new(0.08, 0.92, 0.92), tableCF * CFrame.new(-0.55, 2.94, -0.85) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(224, 220, 212), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	local candle = makeStructPart(parent, "TableCandle", Vector3.new(0.55, 0.24, 0.24), tableCF * CFrame.new(0.35, 3.18, 1.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(246, 236, 206), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	local flame = makeStructPart(parent, "CandleFlame", Vector3.new(0.16, 0.24, 0.16), candle.CFrame * CFrame.new(0.36, 0, 0), Color3.fromRGB(255, 182, 72), Enum.Material.Neon, false, Enum.PartType.Ball)
	local cl = Instance.new("PointLight")
	cl.Color = Color3.fromRGB(255, 174, 82)
	cl.Brightness = 0.85
	cl.Range = 14
	cl:SetAttribute("BaseBrightness", 0.85)
	cl.Parent = flame
	CollectionService:AddTag(cl, "FlickerLight")

	if chairRelCF then
		local chCF = tableCF * chairRelCF
		makeStructPart(parent, "ChairSeat", Vector3.new(1.6, 0.20, 1.6), chCF * CFrame.new(0, 1.55, 0), topWood, Enum.Material.Wood, true)
		for _, cx in ipairs({ -0.66, 0.66 }) do
			for _, cz in ipairs({ -0.66, 0.66 }) do
				makeStructPart(parent, "ChairLeg", Vector3.new(0.18, 1.55, 0.18), chCF * CFrame.new(cx, 0.78, cz), darkWood, Enum.Material.Wood, false)
			end
		end
		makeStructPart(parent, "ChairBackL", Vector3.new(0.18, 1.85, 0.18), chCF * CFrame.new(-0.66, 2.50, 0.66), darkWood, Enum.Material.Wood, false)
		makeStructPart(parent, "ChairBackR", Vector3.new(0.18, 1.85, 0.18), chCF * CFrame.new(0.66, 2.50, 0.66), darkWood, Enum.Material.Wood, false)
		makeStructPart(parent, "ChairBackTop", Vector3.new(1.52, 0.34, 0.16), chCF * CFrame.new(0, 3.18, 0.66), topWood, Enum.Material.Wood, false)
		makeStructPart(parent, "ChairBackMid", Vector3.new(1.36, 0.22, 0.14), chCF * CFrame.new(0, 2.45, 0.66), topWood, Enum.Material.Wood, false)
	end
end

-- Detailed Multi-Shelf Bookcase populated with colorful books
local function addPopulatedBookshelf(parent, baseCF)
	local darkWood = Color3.fromRGB(68, 44, 26)
	local midWood = Color3.fromRGB(98, 66, 38)
	local w, h, d = 4.4, 6.2, 1.5
	makeStructPart(parent, "ShelfBack", Vector3.new(w, h, 0.22), baseCF * CFrame.new(0, h * 0.5, -d * 0.5 + 0.11), darkWood, Enum.Material.Wood, true)
	makeStructPart(parent, "ShelfSideL", Vector3.new(0.24, h, d), baseCF * CFrame.new(-w * 0.5 + 0.12, h * 0.5, 0), darkWood, Enum.Material.Wood, true)
	makeStructPart(parent, "ShelfSideR", Vector3.new(0.24, h, d), baseCF * CFrame.new(w * 0.5 - 0.12, h * 0.5, 0), darkWood, Enum.Material.Wood, true)
	local shelfYs = { 0.35, 1.85, 3.35, 4.85, 6.08 }
	local bookColors = {
		Color3.fromRGB(134, 42, 42),
		Color3.fromRGB(48, 86, 62),
		Color3.fromRGB(48, 68, 108),
		Color3.fromRGB(142, 102, 46),
		Color3.fromRGB(92, 54, 84),
	}
	for sIdx, sy in ipairs(shelfYs) do
		makeStructPart(parent, "ShelfBoard_" .. sIdx, Vector3.new(w - 0.2, 0.22, d), baseCF * CFrame.new(0, sy, 0), midWood, Enum.Material.Wood, false)
		if sIdx <= 4 then
			local bx = -1.65
			for b = 1, 6 do
				local bw = 0.34
				local bh = 0.78 + ((sIdx + b) % 3) * 0.16
				local bCol = bookColors[((sIdx * 3 + b) % #bookColors) + 1]
				makeStructPart(parent, "Book_" .. sIdx .. "_" .. b, Vector3.new(bw, bh, 0.92), baseCF * CFrame.new(bx, sy + 0.11 + bh * 0.5, 0.08), bCol, Enum.Material.SmoothPlastic, false)
				bx += 0.54 + ((b % 2) * 0.08)
			end
		end
	end
end

-- Detailed Cobblestone Fireplace with recessed firebox, mantle shelf, hearth logs & cozy fire
local function addStoneFireplace(parent, baseCF, ceilHeight)
	local stoneMain = Color3.fromRGB(92, 94, 98)
	local stoneDark = Color3.fromRGB(58, 60, 66)
	local hearthCol = Color3.fromRGB(76, 78, 84)
	local mantleWood = Color3.fromRGB(78, 48, 28)
	local chimH = math.max(8.8, (ceilHeight or 10) - 0.2)

	-- Hearth stone base slab
	makeStructPart(parent, "HearthSlab", Vector3.new(6.4, 0.42, 3.2), baseCF * CFrame.new(0, 0.21, 0.45), hearthCol, Enum.Material.Cobblestone, true)
	-- Left/right brick/stone piers + back firebox wall
	makeStructPart(parent, "FireplaceBack", Vector3.new(5.4, 4.4, 0.8), baseCF * CFrame.new(0, 2.4, -0.75), stoneDark, Enum.Material.Brick, true)
	makeStructPart(parent, "FireplacePierL", Vector3.new(1.35, 4.4, 2.2), baseCF * CFrame.new(-2.05, 2.4, 0), stoneMain, Enum.Material.Cobblestone, true)
	makeStructPart(parent, "FireplacePierR", Vector3.new(1.35, 4.4, 2.2), baseCF * CFrame.new(2.05, 2.4, 0), stoneMain, Enum.Material.Cobblestone, true)
	makeStructPart(parent, "FireplaceLintel", Vector3.new(5.6, 1.0, 2.3), baseCF * CFrame.new(0, 4.15, 0), stoneMain, Enum.Material.Cobblestone, true)
	-- Tapered upper chimney breast reaching ceiling
	local upperH = math.max(3.5, chimH - 4.7)
	makeStructPart(parent, "ChimneyBreast", Vector3.new(4.2, upperH, 1.85), baseCF * CFrame.new(0, 4.65 + upperH * 0.5, -0.15), stoneMain, Enum.Material.Cobblestone, true)
	-- Timber mantle shelf + cozy decor (brass lantern/frame/books)
	makeStructPart(parent, "FireplaceMantle", Vector3.new(6.2, 0.36, 2.75), baseCF * CFrame.new(0, 4.82, 0.15), mantleWood, Enum.Material.Wood, true)
	makeStructPart(parent, "MantleClock", Vector3.new(1.15, 1.1, 0.55), baseCF * CFrame.new(0, 5.55, 0.45), Color3.fromRGB(64, 42, 26), Enum.Material.Wood, false)
	makeStructPart(parent, "ClockFace", Vector3.new(0.62, 0.62, 0.10), baseCF * CFrame.new(0, 5.62, 0.72), Color3.fromRGB(238, 228, 198), Enum.Material.SmoothPlastic, false)
	makeStructPart(parent, "MantleJar", Vector3.new(0.45, 0.78, 0.45), baseCF * CFrame.new(-1.85, 5.38, 0.45), Color3.fromRGB(82, 124, 96), Enum.Material.Glass, false)
	makeStructPart(parent, "MantleCandlestick", Vector3.new(0.24, 0.85, 0.24), baseCF * CFrame.new(1.95, 5.42, 0.45), Color3.fromRGB(196, 162, 74), Enum.Material.Metal, false)
	-- Firebox firewood logs + crackling embers
	makeStructPart(parent, "HearthLog1", Vector3.new(2.2, 0.42, 0.42), baseCF * CFrame.new(-0.1, 0.65, 0.15) * CFrame.Angles(0, math.rad(14), math.rad(6)), Color3.fromRGB(52, 34, 22), Enum.Material.Wood, false, Enum.PartType.Cylinder)
	makeStructPart(parent, "HearthLog2", Vector3.new(2.1, 0.40, 0.40), baseCF * CFrame.new(0.12, 0.82, 0.05) * CFrame.Angles(0, math.rad(-22), math.rad(-8)), Color3.fromRGB(44, 28, 18), Enum.Material.Wood, false, Enum.PartType.Cylinder)
	local ember = makeStructPart(parent, "HearthEmber", Vector3.new(1.85, 0.35, 0.95), baseCF * CFrame.new(0, 0.55, 0.10), Color3.fromRGB(246, 102, 32), Enum.Material.Neon, false)
	local fire = Instance.new("Fire")
	fire.Size = 2.6
	fire.Heat = 4.5
	fire.Color = Color3.fromRGB(255, 152, 52)
	fire.SecondaryColor = Color3.fromRGB(236, 72, 24)
	fire.Parent = ember
	local el = Instance.new("PointLight")
	el.Color = Color3.fromRGB(255, 134, 58)
	el.Brightness = 1.75
	el.Range = 26
	el.Shadows = true
	el:SetAttribute("BaseBrightness", 1.75)
	el.Parent = ember
	CollectionService:AddTag(el, "FlickerLight")
end

-- Braided 2-tone Cozy Floor Rug
local function addBraidedRug(parent, baseCF, w, d, outerCol, innerCol)
	makeStructPart(parent, "RugBorder", Vector3.new(w, 0.05, d), baseCF * CFrame.new(0, 0.025, 0), outerCol or Color3.fromRGB(98, 46, 38), Enum.Material.Fabric, false)
	makeStructPart(parent, "RugCenter", Vector3.new(w - 0.9, 0.06, d - 0.9), baseCF * CFrame.new(0, 0.032, 0), innerCol or Color3.fromRGB(142, 92, 62), Enum.Material.Fabric, false)
end

-- Framed Wall Painting
local function addFramedWallArt(parent, wallCF, w, h, artCol)
	makeStructPart(parent, "ArtFrame", Vector3.new(w, h, 0.16), wallCF, Color3.fromRGB(64, 42, 24), Enum.Material.Wood, false)
	makeStructPart(parent, "ArtCanvas", Vector3.new(w - 0.36, h - 0.36, 0.19), wallCF, artCol or Color3.fromRGB(76, 108, 92), Enum.Material.Fabric, false)
	makeStructPart(parent, "ArtHorizon", Vector3.new(w - 0.42, (h - 0.42) * 0.42, 0.21), wallCF * CFrame.new(0, -(h - 0.42) * 0.26, 0), Color3.fromRGB(48, 66, 44), Enum.Material.Fabric, false)
end

-- Adds pitched timber gable roof, front porch awning, warm porch lantern, corner trim & ceiling rafters to prebuilt flat-roofed Cabins/Houses
local function dressPrebuiltHouseArchitecture(child, fx, floorTopY, ceilY, fz, W, D, isCabin)
	local halfW, halfD = W * 0.5, D * 0.5
	local wallH = math.max(8, ceilY - floorTopY)
	local trimCol = isCabin and Color3.fromRGB(58, 38, 24) or Color3.fromRGB(68, 48, 32)
	local roofCol = isCabin and Color3.fromRGB(58, 38, 24) or Color3.fromRGB(72, 46, 34)
	local wallPart = child:FindFirstChild("BackWall")
	local wallCol = (wallPart and wallPart:IsA("BasePart")) and wallPart.Color or Color3.fromRGB(110, 76, 48)
	local wallMat = (wallPart and wallPart:IsA("BasePart")) and wallPart.Material or Enum.Material.WoodPlanks
	local baseCF = CFrame.new(fx, floorTopY, fz)

	-- 1. Interior dark-wood corner pillars, floor baseboards & exposed ceiling rafters
	for _, cx in ipairs({ -halfW + 0.72, halfW - 0.72 }) do
		for _, cz in ipairs({ -halfD + 0.72, halfD - 0.72 }) do
			makeStructPart(child, "InteriorCornerBeam", Vector3.new(0.42, wallH, 0.42), baseCF * CFrame.new(cx, wallH * 0.5, cz), trimCol, Enum.Material.Wood, false)
		end
	end
	makeStructPart(child, "BaseboardBack", Vector3.new(W - 1.4, 0.45, 0.16), baseCF * CFrame.new(0, 0.22, -halfD + 0.68), trimCol, Enum.Material.Wood, false)
	makeStructPart(child, "BaseboardLeft", Vector3.new(0.16, 0.45, D - 1.4), baseCF * CFrame.new(-halfW + 0.68, 0.22, 0), trimCol, Enum.Material.Wood, false)
	makeStructPart(child, "BaseboardRight", Vector3.new(0.16, 0.45, D - 1.4), baseCF * CFrame.new(halfW - 0.68, 0.22, 0), trimCol, Enum.Material.Wood, false)
	for rz = -halfD + 3.2, halfD - 3.0, 4.2 do
		makeStructPart(child, "CeilingRafter", Vector3.new(W - 1.4, 0.48, 0.42), CFrame.new(fx, ceilY - 0.24, fz + rz), trimCol, Enum.Material.Wood, false)
	end

	-- 2. Exterior corner log/timber posts & decorative stone wainscot trim
	for _, ex in ipairs({ -halfW - 0.12, halfW + 0.12 }) do
		for _, ez in ipairs({ -halfD - 0.12, halfD + 0.12 }) do
			makeStructPart(child, "ExtCornerPost", Vector3.new(0.72, wallH + 0.8, 0.72), baseCF * CFrame.new(ex, wallH * 0.5, ez), trimCol, Enum.Material.Wood, false)
		end
	end

	-- 3. REAL Cut-Out See-Through Windows on Left, Right & Front walls (ZERO solid wood behind the glass!)
	local winY = floorTopY + 5.2
	local winZ = 0.6
	local curtCol = isCabin and Color3.fromRGB(118, 52, 44) or Color3.fromRGB(68, 98, 114)
	local leftWall = child:FindFirstChild("LeftWall")
	local rightWall = child:FindFirstChild("RightWall")
	if leftWall and leftWall:IsA("BasePart") then
		cutWindowOpeningInWall(child, leftWall, winZ, winY, 3.8, 3.2, trimCol, true, curtCol, 1)
	end
	if rightWall and rightWall:IsA("BasePart") then
		cutWindowOpeningInWall(child, rightWall, winZ, winY, 3.8, 3.2, trimCol, true, curtCol, -1)
	end
	local frontLeft = child:FindFirstChild("FrontLeft")
	local frontRight = child:FindFirstChild("FrontRight")
	if frontLeft and frontLeft:IsA("BasePart") and frontLeft.Size.X >= 5.5 then
		cutWindowOpeningInWall(child, frontLeft, 0, winY, 2.6, 2.8, trimCol, false, curtCol, -1)
	end
	if frontRight and frontRight:IsA("BasePart") and frontRight.Size.X >= 5.5 then
		cutWindowOpeningInWall(child, frontRight, 0, winY, 2.6, 2.8, trimCol, false, curtCol, -1)
	end

	-- 4. Pitched Gable Roof built cleanly above existing flat Roof slab (so house has a true cozy cabin silhouette!)
	local roofPart = child:FindFirstChild("Roof")
	local roofTopY = (roofPart and roofPart:IsA("BasePart")) and (roofPart.Position.Y + roofPart.Size.Y * 0.5) or (ceilY + 1.2)
	local pitchRad = math.rad(25)
	local ridgeH = halfW * math.tan(pitchRad)
	for _, zEnd in ipairs({ -halfD, halfD }) do
		makeStructWedge(child, "GableL", Vector3.new(1.0, ridgeH, halfW), CFrame.new(fx - halfW * 0.5, roofTopY + ridgeH * 0.5, fz + zEnd) * CFrame.Angles(0, math.rad(90), 0), wallCol, wallMat, true)
		makeStructWedge(child, "GableR", Vector3.new(1.0, ridgeH, halfW), CFrame.new(fx + halfW * 0.5, roofTopY + ridgeH * 0.5, fz + zEnd) * CFrame.Angles(0, math.rad(-90), 0), wallCol, wallMat, true)
	end
	local overhangX = 2.2
	local slopeLen = (halfW + overhangX) / math.cos(pitchRad)
	local roofLenZ = D + 3.4
	local ridgeTopY = roofTopY + ridgeH + 0.35
	local dxMid = slopeLen * 0.5 * math.cos(pitchRad)
	local dyMid = slopeLen * 0.5 * math.sin(pitchRad)
	makeStructPart(child, "PitchedRoofL", Vector3.new(slopeLen, 0.72, roofLenZ), CFrame.new(fx - dxMid, ridgeTopY - dyMid, fz) * CFrame.Angles(0, 0, pitchRad), roofCol, Enum.Material.Wood, true)
	makeStructPart(child, "PitchedRoofR", Vector3.new(slopeLen, 0.72, roofLenZ), CFrame.new(fx + dxMid, ridgeTopY - dyMid, fz) * CFrame.Angles(0, 0, -pitchRad), roofCol, Enum.Material.Wood, true)
	makeStructPart(child, "PitchedRidge", Vector3.new(1.05, 0.85, roofLenZ + 0.25), CFrame.new(fx, ridgeTopY + 0.14, fz), trimCol, Enum.Material.Wood, true)
	-- Exterior stone chimney poking above the pitched roof!
	makeStructPart(child, "RoofChimney", Vector3.new(2.4, ridgeH + 3.8, 2.4), CFrame.new(fx + halfW - 3.8, roofTopY + (ridgeH + 3.8) * 0.5, fz - halfD + 2.2), Color3.fromRGB(84, 86, 92), Enum.Material.Cobblestone, true)
	makeStructPart(child, "ChimneyCap", Vector3.new(2.9, 0.35, 2.9), CFrame.new(fx + halfW - 3.8, roofTopY + ridgeH + 3.95, fz - halfD + 2.2), Color3.fromRGB(58, 60, 66), Enum.Material.Slate, false)

	-- 5. Welcoming Front Entry Awning & Warm Porch Lantern (+Z doorway side)
	local porchZ = fz + halfD + 2.2
	makeStructPart(child, "PorchAwning", Vector3.new(9.2, 0.42, 4.0), CFrame.new(fx, floorTopY + 8.6, porchZ) * CFrame.Angles(math.rad(14), 0, 0), roofCol, Enum.Material.Wood, true)
	makeStructPart(child, "PorchPostL", Vector3.new(0.45, 8.2, 0.45), CFrame.new(fx - 4.1, floorTopY + 4.1, fz + halfD + 3.7), trimCol, Enum.Material.Wood, true)
	makeStructPart(child, "PorchPostR", Vector3.new(0.45, 8.2, 0.45), CFrame.new(fx + 4.1, floorTopY + 4.1, fz + halfD + 3.7), trimCol, Enum.Material.Wood, true)
	makeStructPart(child, "PorchStep", Vector3.new(7.4, 0.48, 2.8), CFrame.new(fx, floorTopY - 0.18, fz + halfD + 2.0), trimCol, Enum.Material.WoodPlanks, true)
	-- Warm wall-mounted porch sconce beside front door
	makeStructPart(child, "PorchSconceArm", Vector3.new(0.22, 0.22, 0.65), CFrame.new(fx + 3.75, floorTopY + 6.7, fz + halfD + 0.9), Color3.fromRGB(40, 42, 48), Enum.Material.Metal, false)
	local porchLamp = makeStructPart(child, "PorchLampBulb", Vector3.new(0.42, 0.56, 0.42), CFrame.new(fx + 3.75, floorTopY + 6.32, fz + halfD + 1.12), Color3.fromRGB(255, 206, 122), Enum.Material.Neon, false)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 184, 96)
	pl.Brightness = 1.45
	pl.Range = 22
	pl:SetAttribute("BaseBrightness", 1.45)
	pl.Parent = porchLamp
	CollectionService:AddTag(pl, "FlickerLight")
end

-- Real 95-degree hinged swinging door with frame trim, panels & doorknobs (solid, never ghosted!)
local function attachHingedDoor(parentModel, doorW, doorH, centerCF, doorCol, frameCol, isGlassDoor)
	local trimT = 0.36
	local trimD = 1.28
	makeStructPart(parentModel, "FrameLeft", Vector3.new(trimT, doorH + trimT, trimD), centerCF * CFrame.new(-doorW * 0.5 - trimT * 0.5, trimT * 0.5, 0), frameCol, Enum.Material.Wood, true)
	makeStructPart(parentModel, "FrameRight", Vector3.new(trimT, doorH + trimT, trimD), centerCF * CFrame.new(doorW * 0.5 + trimT * 0.5, trimT * 0.5, 0), frameCol, Enum.Material.Wood, true)
	makeStructPart(parentModel, "FrameTop", Vector3.new(doorW + trimT * 2, trimT, trimD), centerCF * CFrame.new(0, doorH * 0.5 + trimT * 0.5, 0), frameCol, Enum.Material.Wood, true)

	local swing = Instance.new("Model")
	swing.Name = "SwingDoor"
	swing.Parent = parentModel

	local leafW = doorW - 0.14
	local leafH = doorH - 0.10
	local leafD = 0.42
	local leaf = makeStructPart(swing, "DoorLeaf", Vector3.new(leafW, leafH, leafD), centerCF, doorCol, isGlassDoor and Enum.Material.Glass or Enum.Material.WoodPlanks, true)
	if isGlassDoor then
		leaf.Transparency = 0.35
		makeStructPart(swing, "DoorRailTop", Vector3.new(leafW, 0.45, leafD + 0.08), centerCF * CFrame.new(0, leafH * 0.5 - 0.22, 0), frameCol, Enum.Material.Metal, false)
		makeStructPart(swing, "DoorRailBot", Vector3.new(leafW, 0.9, leafD + 0.08), centerCF * CFrame.new(0, -leafH * 0.5 + 0.45, 0), frameCol, Enum.Material.Metal, false)
		makeStructPart(swing, "PushBarOut", Vector3.new(leafW * 0.72, 0.22, 0.22), centerCF * CFrame.new(0, -0.25, -leafD * 0.5 - 0.14), Color3.fromRGB(204, 210, 218), Enum.Material.Metal, false)
		makeStructPart(swing, "PushBarIn", Vector3.new(leafW * 0.72, 0.22, 0.22), centerCF * CFrame.new(0, -0.25, leafD * 0.5 + 0.14), Color3.fromRGB(204, 210, 218), Enum.Material.Metal, false)
	else
		makeStructPart(swing, "DoorBraceTop", Vector3.new(leafW - 0.24, 0.42, leafD + 0.08), centerCF * CFrame.new(0, leafH * 0.28, 0), frameCol, Enum.Material.Wood, false)
		makeStructPart(swing, "DoorBraceBot", Vector3.new(leafW - 0.24, 0.42, leafD + 0.08), centerCF * CFrame.new(0, -leafH * 0.28, 0), frameCol, Enum.Material.Wood, false)
		local knobCol = Color3.fromRGB(204, 168, 72)
		makeStructPart(swing, "KnobOut", Vector3.new(0.28, 0.28, 0.28), centerCF * CFrame.new(leafW * 0.36, -0.35, -leafD * 0.5 - 0.18), knobCol, Enum.Material.Metal, false, Enum.PartType.Ball)
		makeStructPart(swing, "KnobIn", Vector3.new(0.28, 0.28, 0.28), centerCF * CFrame.new(leafW * 0.36, -0.35, leafD * 0.5 + 0.18), knobCol, Enum.Material.Metal, false, Enum.PartType.Ball)
	end

	local hingeCF = centerCF * CFrame.new(-leafW * 0.5, 0, 0)
	local hingePin = makeStructPart(swing, "HingePin", Vector3.new(0.15, 0.15, 0.15), hingeCF, frameCol, Enum.Material.Metal, false)
	hingePin.Transparency = 1
	hingePin.CanQuery = false
	hingePin.CanTouch = false
	swing.PrimaryPart = hingePin
	swing.WorldPivot = hingeCF

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Door"
	prompt.ObjectText = isGlassDoor and "Door" or "Door"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = leaf

	local isOpen = false
	local busy = false
	local closedPivot = nil
	local currentAngle = 0

	prompt.Triggered:Connect(function()
		if busy or not swing.Parent then
			return
		end
		if not closedPivot then
			closedPivot = swing:GetPivot()
		end
		busy = true
		isOpen = not isOpen
		prompt.ActionText = isOpen and "Close Door" or "Open Door"
		do
			local ds = Instance.new("Sound")
			ds.SoundId = "rbxassetid://9120839174"
			ds.Volume = 0.55
			ds.PlaybackSpeed = isOpen and 0.96 or 1.08
			ds.RollOffMaxDistance = 42
			ds.Parent = leaf
			ds:Play()
			game:GetService("Debris"):AddItem(ds, 2.2)
		end
		leaf.CanCollide = false
		local startAng = currentAngle
		local targetAng = isOpen and -95 or 0
		task.spawn(function()
			local steps = 14
			for s = 1, steps do
				if not swing.Parent then
					break
				end
				local alpha = s / steps
				local ease = alpha * alpha * (3 - 2 * alpha)
				currentAngle = startAng + (targetAng - startAng) * ease
				swing:PivotTo(closedPivot * CFrame.Angles(0, math.rad(currentAngle), 0))
				task.wait(0.018)
			end
			if leaf.Parent then
				leaf.CanCollide = not isOpen
			end
			busy = false
		end)
	end)
end

-- Converts the solid prebuilt LabBunker block into a real 2-room enterable horror research bunker:
-- 1) Enterable Staff Observation Wing (unlocked side security door + lab desks, terminals, server racks & Blueprint)
-- 2) Inner Origin Containment Vault behind the keycard-locked BlastDoor (glowing green Viral Containment Core!)
local function rebuildEnterableLabBunker(bunkerModel)
	local body = bunkerModel:FindFirstChild("BunkerBody")
	if not body or not body:IsA("BasePart") then
		return
	end
	local origCenter = body.Position
	local w, h, d = body.Size.X, body.Size.Y, body.Size.Z
	local baseY = origCenter.Y - h * 0.5
	local originCF = CFrame.new(origCenter.X, baseY, origCenter.Z)
	local oldBlast = bunkerModel:FindFirstChild("BlastDoor")
	if oldBlast then oldBlast:Destroy() end
	body:Destroy()

	local wallCol = Color3.fromRGB(78, 84, 86)
	local darkCol = Color3.fromRGB(48, 54, 58)
	local floorCol = Color3.fromRGB(64, 68, 70)
	local floorTop = 1.0

	-- Solid floor & roof
	local floor = makeStructPart(bunkerModel, "Floor", Vector3.new(w, 1.0, d), originCF * CFrame.new(0, 0.5, 0), floorCol, Enum.Material.Concrete, true)
	bunkerModel.PrimaryPart = floor
	makeStructPart(bunkerModel, "Roof", Vector3.new(w + 2.0, 1.4, d + 2.0), originCF * CFrame.new(0, floorTop + h + 0.7, 0), darkCol, Enum.Material.Concrete, true)
	-- Roof ventilation units
	makeStructPart(bunkerModel, "RoofVent1", Vector3.new(5.5, 2.2, 4.2), originCF * CFrame.new(-8, floorTop + h + 2.4, 4), Color3.fromRGB(58, 62, 66), Enum.Material.CorrodedMetal, true)
	makeStructPart(bunkerModel, "RoofVent2", Vector3.new(4.2, 1.8, 4.2), originCF * CFrame.new(9, floorTop + h + 2.2, -3), Color3.fromRGB(58, 62, 66), Enum.Material.CorrodedMetal, true)

	-- Back & Right solid concrete walls
	makeStructPart(bunkerModel, "BackWall", Vector3.new(w, h, 1.4), originCF * CFrame.new(0, floorTop + h * 0.5, d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "RightWall", Vector3.new(1.4, h, d), originCF * CFrame.new(w * 0.5, floorTop + h * 0.5, 0), wallCol, Enum.Material.Concrete, true)

	-- Left wall (-X) with enterable Staff Security Doorway (6.0 wide x 8.4 tall) into Observation Wing
	local sideDoorW, sideDoorH = 6.0, 8.4
	local sideDoorZ = -5.0
	local leftFrontLen = (d * 0.5 + sideDoorZ) - sideDoorW * 0.5
	local leftBackLen = (d * 0.5 - sideDoorZ) - sideDoorW * 0.5
	makeStructPart(bunkerModel, "LeftWallFront", Vector3.new(1.4, h, leftFrontLen), originCF * CFrame.new(-w * 0.5, floorTop + h * 0.5, -d * 0.5 + leftFrontLen * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "LeftWallBack", Vector3.new(1.4, h, leftBackLen), originCF * CFrame.new(-w * 0.5, floorTop + h * 0.5, d * 0.5 - leftBackLen * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "LeftWallHeader", Vector3.new(1.4, h - sideDoorH, sideDoorW + 0.4), originCF * CFrame.new(-w * 0.5, floorTop + sideDoorH + (h - sideDoorH) * 0.5, sideDoorZ), wallCol, Enum.Material.Concrete, true)
	attachHingedDoor(bunkerModel, sideDoorW, sideDoorH, originCF * CFrame.new(-w * 0.5, floorTop + sideDoorH * 0.5, sideDoorZ) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(98, 138, 132), darkCol, true)

	-- Front wall (-Z) framing the 10x10 BlastDoor (centered at x = 4 into Origin Vault)
	local blastX = 4.0
	local blastW, blastH = 10.0, 10.0
	local frontLeftW = (w * 0.5 + blastX) - blastW * 0.5
	local frontRightW = (w * 0.5 - blastX) - blastW * 0.5
	makeStructPart(bunkerModel, "FrontLeft", Vector3.new(frontLeftW, h, 1.4), originCF * CFrame.new(-w * 0.5 + frontLeftW * 0.5, floorTop + h * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "FrontRight", Vector3.new(frontRightW, h, 1.4), originCF * CFrame.new(w * 0.5 - frontRightW * 0.5, floorTop + h * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "FrontHeader", Vector3.new(blastW + 0.4, h - blastH, 1.4), originCF * CFrame.new(blastX, floorTop + blastH + (h - blastH) * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	-- Keycard-locked BlastDoor (Exact name preserved for Endings.server.luau!)
	local blastDoor = makeStructPart(bunkerModel, "BlastDoor", Vector3.new(blastW, blastH, 1.2), originCF * CFrame.new(blastX, floorTop + blastH * 0.5, -d * 0.5 - 0.1), Color3.fromRGB(58, 66, 72), Enum.Material.DiamondPlate, true)
	makeStructPart(bunkerModel, "HazardStripe", Vector3.new(blastW + 2.4, 0.7, 1.6), originCF * CFrame.new(blastX, floorTop + blastH + 0.45, -d * 0.5 - 0.15), Color3.fromRGB(214, 168, 34), Enum.Material.Metal, false)

	-- Reinforced observation partition separating Staff Observation Wing (x < -6) from Containment Vault (x > -6)
	local divX = -6.0
	makeStructPart(bunkerModel, "ObsBaseWall", Vector3.new(1.0, 4.0, d - 1.6), originCF * CFrame.new(divX, floorTop + 2.0, 0), darkCol, Enum.Material.Concrete, true)
	makeStructPart(bunkerModel, "ObsTopWall", Vector3.new(1.0, h - 9.0, d - 1.6), originCF * CFrame.new(divX, floorTop + 9.0 + (h - 9.0) * 0.5, 0), darkCol, Enum.Material.Concrete, true)
	local obsGlass = makeStructPart(bunkerModel, "ObsGlass", Vector3.new(0.4, 5.0, d - 2.4), originCF * CFrame.new(divX, floorTop + 6.5, 0), Color3.fromRGB(110, 178, 164), Enum.Material.Glass, true)
	obsGlass.Transparency = 0.55

	-- Staff Observation Wing Furniture (enterable immediately!)
	local bpDesk = makeStructPart(bunkerModel, "BlueprintDeskAnchor", Vector3.new(4.6, 2.9, 3.0), originCF * CFrame.new(-12.0, floorTop + 1.45, -9.5), Color3.fromRGB(64, 72, 76), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "LabMonitor", Vector3.new(2.2, 1.5, 0.35), originCF * CFrame.new(-10.5, floorTop + 3.65, -10.5) * CFrame.Angles(0, math.rad(-14), 0), Color3.fromRGB(36, 42, 46), Enum.Material.Metal, false)
	makeStructPart(bunkerModel, "LabScreen", Vector3.new(1.85, 1.15, 0.12), originCF * CFrame.new(-10.5, floorTop + 3.65, -10.3) * CFrame.Angles(0, math.rad(-14), 0), Color3.fromRGB(64, 232, 148), Enum.Material.Neon, false)
	makeStructPart(bunkerModel, "ServerRack1", Vector3.new(2.8, 7.5, 2.6), originCF * CFrame.new(-14.6, floorTop + 3.75, 8.8), Color3.fromRGB(38, 42, 46), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "ServerLED1", Vector3.new(0.25, 4.8, 0.35), originCF * CFrame.new(-13.15, floorTop + 4.4, 8.8), Color3.fromRGB(62, 236, 118), Enum.Material.Neon, false)
	makeStructPart(bunkerModel, "ServerRack2", Vector3.new(2.8, 7.5, 2.6), originCF * CFrame.new(-14.6, floorTop + 3.75, 5.4), Color3.fromRGB(38, 42, 46), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "ServerLED2", Vector3.new(0.25, 4.8, 0.35), originCF * CFrame.new(-13.15, floorTop + 4.4, 5.4), Color3.fromRGB(238, 62, 54), Enum.Material.Neon, false)
	makeStructPart(bunkerModel, "FileCabinet", Vector3.new(2.4, 4.8, 2.6), originCF * CFrame.new(-9.0, floorTop + 2.4, 10.6), Color3.fromRGB(72, 78, 82), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "TippedLabChair", Vector3.new(2.0, 2.0, 2.0), originCF * CFrame.new(-10.5, floorTop + 1.0, 2.2) * CFrame.Angles(math.rad(78), math.rad(35), 0), Color3.fromRGB(52, 56, 62), Enum.Material.Metal, false)
	addFlickerCeilingLight(bunkerModel, originCF * CFrame.new(-11.8, floorTop + h - 0.35, 0), Vector3.new(1.2, 0.3, 8.0), Color3.fromRGB(168, 255, 206), Color3.fromRGB(122, 245, 168), 1.7, 28)

	-- Inner Origin Containment Vault Furniture (visible through ObsGlass & enterable when BlastDoor opens!)
	makeStructPart(bunkerModel, "VaultPedestal", Vector3.new(6.8, 1.4, 6.8), originCF * CFrame.new(5.5, floorTop + 0.7, 2.5), darkCol, Enum.Material.DiamondPlate, true)
	local tube = makeStructPart(bunkerModel, "ContainmentGlass", Vector3.new(7.4, 4.4, 4.4), originCF * CFrame.new(5.5, floorTop + 5.1, 2.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(126, 232, 186), Enum.Material.Glass, true, Enum.PartType.Cylinder)
	tube.Transparency = 0.55
	local core = makeStructPart(bunkerModel, "OriginViralCore", Vector3.new(5.2, 1.8, 1.8), originCF * CFrame.new(5.5, floorTop + 5.1, 2.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(68, 255, 118), Enum.Material.Neon, false, Enum.PartType.Cylinder)
	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(72, 255, 126)
	coreLight.Brightness = 2.4
	coreLight.Range = 32
	coreLight.Shadows = true
	coreLight:SetAttribute("BaseBrightness", 2.4)
	coreLight.Parent = core
	CollectionService:AddTag(coreLight, "FlickerLight")
	makeStructPart(bunkerModel, "VaultCap", Vector3.new(5.6, 1.0, 5.6), originCF * CFrame.new(5.5, floorTop + 9.2, 2.5), darkCol, Enum.Material.Metal, true)
	-- Biohazard benches & floor stain
	makeStructPart(bunkerModel, "BioBenchR", Vector3.new(2.8, 3.0, 12.0), originCF * CFrame.new(14.8, floorTop + 1.5, 2.5), Color3.fromRGB(70, 76, 80), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "BioBenchB", Vector3.new(12.0, 3.0, 2.8), originCF * CFrame.new(5.5, floorTop + 1.5, 11.4), Color3.fromRGB(70, 76, 80), Enum.Material.Metal, true)
	makeStructPart(bunkerModel, "BioSpill", Vector3.new(5.4, 0.05, 4.2), originCF * CFrame.new(1.2, floorTop + 0.03, -4.5) * CFrame.Angles(0, math.rad(22), 0), Color3.fromRGB(74, 16, 18), Enum.Material.SmoothPlastic, false)
	local redBeacon = makeStructPart(bunkerModel, "VaultAlarm", Vector3.new(1.4, 0.6, 1.4), originCF * CFrame.new(15.5, floorTop + h - 1.5, -10.0), Color3.fromRGB(255, 42, 42), Enum.Material.Neon, false)
	local rl = Instance.new("PointLight")
	rl.Color = Color3.fromRGB(255, 42, 42)
	rl.Brightness = 1.6
	rl.Range = 26
	rl:SetAttribute("BaseBrightness", 1.6)
	rl.Parent = redBeacon
	CollectionService:AddTag(rl, "PulseRedLight")

	-- Ensure bpDesk & blastDoor remain valid references
	local _ = bpDesk
	local _2 = blastDoor
end

-- Furnishes prebuilt empty Village, Cabin & AbandonedTent interiors in Survive the Night horror style (always leaving wide clear walkways!)
local function furnishPrebuiltBuilding(folderName, child)
	if folderName == "AbandonedTents" then
		local floor = child:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			local baseCF = floor.CFrame
			local ft = floor.Size.Y * 0.5
			makeStructPart(child, "SleepingBag", Vector3.new(2.4, 0.42, 5.8), baseCF * CFrame.new(-2.1, ft + 0.21, 0.4), Color3.fromRGB(62, 82, 108), Enum.Material.Fabric, false)
			makeStructPart(child, "TentPillow", Vector3.new(1.8, 0.35, 1.1), baseCF * CFrame.new(-2.1, ft + 0.52, -1.9), Color3.fromRGB(194, 190, 178), Enum.Material.Fabric, false)
			local lantern = makeStructPart(child, "CampLantern", Vector3.new(0.65, 0.85, 0.65), baseCF * CFrame.new(2.2, ft + 0.45, -2.6), Color3.fromRGB(255, 176, 82), Enum.Material.Neon, false)
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 164, 72)
			pl.Brightness = 1.25
			pl.Range = 18
			pl:SetAttribute("BaseBrightness", 1.25)
			pl.Parent = lantern
			CollectionService:AddTag(pl, "FlickerLight")
		end
		return
	end

	if folderName ~= "Villages" and folderName ~= "Cabins" then
		return
	end

	local floor = child:FindFirstChild("Floor")
	local doorHeader = child:FindFirstChild("DoorHeader")
	local roof = child:FindFirstChild("Roof")
	if not (floor and floor:IsA("BasePart")) then
		return
	end

	local W = floor.Size.X
	local D = floor.Size.Z
	local fx, fy, fz = floor.Position.X, floor.Position.Y, floor.Position.Z
	local floorTopY = fy + floor.Size.Y * 0.5
	local ceilY = roof and (roof.Position.Y - roof.Size.Y * 0.5) or (floorTopY + 9.5)
	local baseCF = CFrame.new(fx, floorTopY, fz)

	-- Attach a real hinged swinging door under DoorHeader (doorway is at +Z, swings inward toward -Z)
	if doorHeader and doorHeader:IsA("BasePart") and not child:FindFirstChild("SwingDoor", true) then
		local doorW = math.clamp(doorHeader.Size.X, 4.4, 7.2)
		local doorTopY = doorHeader.Position.Y - doorHeader.Size.Y * 0.5
		local doorH = math.max(5.8, doorTopY - floorTopY)
		local isGlass = string.find(child.Name, "GasStation") ~= nil or string.find(child.Name, "Police") ~= nil
		local doorCol = isGlass and Color3.fromRGB(118, 146, 152) or Color3.fromRGB(88, 56, 34)
		local frameCol = isGlass and Color3.fromRGB(64, 70, 76) or Color3.fromRGB(52, 34, 22)
		attachHingedDoor(
			child,
			doorW,
			doorH,
			CFrame.new(fx, floorTopY + doorH * 0.5, doorHeader.Position.Z) * CFrame.Angles(0, math.pi, 0),
			doorCol,
			frameCol,
			isGlass
		)
	end

	local lowName = string.lower(child.Name)
	local halfW, halfD = W * 0.5, D * 0.5
	local woodDark = Color3.fromRGB(72, 48, 30)
	local woodMid = Color3.fromRGB(102, 70, 42)
	local metalCol = Color3.fromRGB(68, 74, 80)

	if string.find(lowName, "police") then
		-- Police Station: reception desk, jail bars in back-right corner, evidence lockers, crimson stain
		makeStructPart(child, "PoliceDesk", Vector3.new(6.4, 3.2, 2.4), baseCF * CFrame.new(-halfW + 5.2, 1.6, 2.0), woodDark, Enum.Material.Wood, true)
		makeStructPart(child, "DeskMonitor", Vector3.new(1.6, 1.2, 0.35), baseCF * CFrame.new(-halfW + 4.2, 3.8, 1.6), Color3.fromRGB(40, 44, 48), Enum.Material.Metal, false)
		makeStructPart(child, "EvidenceLocker1", Vector3.new(2.2, 6.4, 2.4), baseCF * CFrame.new(-halfW + 2.2, 3.2, -halfD + 3.2), metalCol, Enum.Material.Metal, true)
		makeStructPart(child, "EvidenceLocker2", Vector3.new(2.2, 6.4, 2.4), baseCF * CFrame.new(-halfW + 2.2, 3.2, -halfD + 6.0), metalCol, Enum.Material.Metal, true)
		-- Holding cell bars (back-right corner, open front so players can inspect)
		for bi = 0, 4 do
			makeStructPart(child, "CellBar_" .. bi, Vector3.new(0.28, ceilY - floorTopY - 0.4, 0.28), baseCF * CFrame.new(halfW - 8.2 + bi * 1.4, (ceilY - floorTopY) * 0.5, -halfD + 7.2), Color3.fromRGB(52, 56, 62), Enum.Material.Metal, true)
		end
		makeStructPart(child, "CellCot", Vector3.new(5.4, 1.4, 2.6), baseCF * CFrame.new(halfW - 4.2, 0.7, -halfD + 2.6), metalCol, Enum.Material.Metal, true)
		makeStructPart(child, "CellMattress", Vector3.new(5.0, 0.45, 2.3), baseCF * CFrame.new(halfW - 4.2, 1.62, -halfD + 2.6), Color3.fromRGB(168, 172, 166), Enum.Material.Fabric, false)
		makeStructPart(child, "TippedChair", Vector3.new(1.8, 1.8, 1.8), baseCF * CFrame.new(-5.5, 0.9, -2.5) * CFrame.Angles(math.rad(82), math.rad(25), 0), woodDark, Enum.Material.Wood, false)
		makeStructPart(child, "FloorStain", Vector3.new(3.8, 0.04, 3.0), baseCF * CFrame.new(3.8, 0.02, 2.4) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(78, 16, 18), Enum.Material.SmoothPlastic, false)
		addFlickerCeilingLight(child, CFrame.new(fx, ceilY - 0.3, fz), Vector3.new(6.0, 0.28, 1.1), Color3.fromRGB(190, 232, 255), Color3.fromRGB(172, 224, 255), 1.75, 30)
	elseif string.find(lowName, "gasstation") then
		-- Gas Station: checkout counter, cash register, convenience shelf, beverage cooler, oil drum
		makeStructPart(child, "CheckoutCounter", Vector3.new(2.4, 3.2, 6.2), baseCF * CFrame.new(-halfW + 3.4, 1.6, -1.0), Color3.fromRGB(116, 86, 56), Enum.Material.Wood, true)
		makeStructPart(child, "CashRegister", Vector3.new(1.4, 1.0, 1.4), baseCF * CFrame.new(-halfW + 3.4, 3.7, 0.4), Color3.fromRGB(54, 58, 62), Enum.Material.Metal, false)
		makeStructPart(child, "SnackShelf", Vector3.new(2.0, 5.4, 6.4), baseCF * CFrame.new(halfW - 2.4, 2.7, -1.2), Color3.fromRGB(84, 88, 94), Enum.Material.Metal, true)
		makeStructPart(child, "CoolerFridge", Vector3.new(4.4, 6.2, 2.4), baseCF * CFrame.new(halfW - 4.0, 3.1, -halfD + 2.2), Color3.fromRGB(184, 194, 198), Enum.Material.Metal, true)
		makeStructPart(child, "CoolerGlass", Vector3.new(3.8, 4.6, 0.18), baseCF * CFrame.new(halfW - 4.0, 3.4, -halfD + 3.45), Color3.fromRGB(130, 192, 212), Enum.Material.Neon, false)
		makeStructPart(child, "OilDrum", Vector3.new(3.4, 2.2, 2.2), baseCF * CFrame.new(-halfW + 2.6, 1.7, -halfD + 2.6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(134, 38, 34), Enum.Material.CorrodedMetal, true, Enum.PartType.Cylinder)
		addFlickerCeilingLight(child, CFrame.new(fx, ceilY - 0.3, fz), Vector3.new(5.5, 0.25, 1.0), Color3.fromRGB(255, 236, 186), Color3.fromRGB(255, 224, 162), 1.65, 26)
	elseif string.find(lowName, "shop") then
		-- General Store: sales counter, wooden supply racks, stacked crates, overturned stool
		makeStructPart(child, "ShopCounter", Vector3.new(2.4, 3.2, 6.8), baseCF * CFrame.new(-halfW + 3.4, 1.6, -1.0), woodMid, Enum.Material.WoodPlanks, true)
		makeStructPart(child, "SupplyRackR", Vector3.new(2.0, 5.8, 7.2), baseCF * CFrame.new(halfW - 2.3, 2.9, -1.4), woodDark, Enum.Material.Wood, true)
		makeStructPart(child, "SupplyBox1", Vector3.new(1.5, 1.2, 1.6), baseCF * CFrame.new(halfW - 2.3, 6.4, -3.2), Color3.fromRGB(138, 108, 72), Enum.Material.WoodPlanks, false)
		makeStructPart(child, "SupplyCrate1", Vector3.new(2.6, 2.6, 2.6), baseCF * CFrame.new(-halfW + 3.0, 1.3, -halfD + 2.6), woodMid, Enum.Material.WoodPlanks, true)
		makeStructPart(child, "SupplyCrate2", Vector3.new(2.2, 2.2, 2.2), baseCF * CFrame.new(-halfW + 3.1, 3.7, -halfD + 2.7) * CFrame.Angles(0, math.rad(16), 0), woodDark, Enum.Material.WoodPlanks, false)
		makeStructPart(child, "TippedStool", Vector3.new(1.5, 1.8, 1.5), baseCF * CFrame.new(4.2, 0.75, 2.6) * CFrame.Angles(math.rad(86), math.rad(40), 0), woodDark, Enum.Material.Wood, false)
		addFlickerCeilingLight(child, CFrame.new(fx, ceilY - 0.35, fz), Vector3.new(1.2, 0.9, 1.2), Color3.fromRGB(255, 198, 104), Color3.fromRGB(255, 182, 86), 1.55, 26)
	elseif string.find(lowName, "cabin") then
		-- Cozy Upgraded Hunter/Forest Cabin: pitched gable roof, framed windows w/ curtains, detailed stone fireplace, posted bed, 4-legged dining table & chair, populated bookcase, braided rug & hanging iron lantern!
		dressPrebuiltHouseArchitecture(child, fx, floorTopY, ceilY, fz, W, D, true)
		addStoneFireplace(child, baseCF * CFrame.new(halfW - 4.0, 0, -halfD + 1.85), ceilY - floorTopY)
		addCozyBed(child, baseCF * CFrame.new(-halfW + 3.0, 0, -halfD + 4.0), Color3.fromRGB(128, 52, 44))
		-- Small bedside nightstand + lantern book
		makeStructPart(child, "Nightstand", Vector3.new(1.8, 2.0, 1.8), baseCF * CFrame.new(-halfW + 6.0, 1.0, -halfD + 2.0), woodDark, Enum.Material.Wood, true)
		makeStructPart(child, "NightstandLamp", Vector3.new(0.45, 0.62, 0.45), baseCF * CFrame.new(-halfW + 6.0, 2.31, -halfD + 2.0), Color3.fromRGB(255, 206, 128), Enum.Material.Neon, false)
		-- 4-legged dining/work table + chair on right-front side (keeping center AmmoSpawn at (0, 1.5, -2) completely clear!)
		addWoodTableAndChair(child, baseCF * CFrame.new(halfW - 3.1, 0, 2.6), CFrame.new(-2.1, 0, 0) * CFrame.Angles(0, math.rad(-90), 0))
		-- Populated bookcase on left-front corner + banded supply chest
		addPopulatedBookshelf(child, baseCF * CFrame.new(-halfW + 3.2, 0, halfD - 2.0) * CFrame.Angles(0, math.rad(180), 0))
		makeStructPart(child, "CabinChest", Vector3.new(2.8, 1.7, 1.9), baseCF * CFrame.new(-halfW + 2.6, 0.85, 2.8), woodMid, Enum.Material.WoodPlanks, true)
		makeStructPart(child, "ChestBandL", Vector3.new(0.18, 1.74, 1.96), baseCF * CFrame.new(-halfW + 1.7, 0.85, 2.8), Color3.fromRGB(52, 56, 62), Enum.Material.Metal, false)
		makeStructPart(child, "ChestBandR", Vector3.new(0.18, 1.74, 1.96), baseCF * CFrame.new(-halfW + 3.5, 0.85, 2.8), Color3.fromRGB(52, 56, 62), Enum.Material.Metal, false)
		-- Framed landscape painting on back wall & warm braided floor rug
		addFramedWallArt(child, baseCF * CFrame.new(-0.5, 5.6, -halfD + 0.72), 3.4, 2.3, Color3.fromRGB(82, 114, 96))
		addBraidedRug(child, baseCF * CFrame.new(0, 0, 1.2), 6.6, 5.0, Color3.fromRGB(108, 48, 38), Color3.fromRGB(152, 102, 64))
		addHangingLanternFixture(child, ceilY, fx, fz, Color3.fromRGB(255, 194, 110), 1.65, 29)
	else
		-- Cozy Upgraded Village House: pitched gable roof, framed curtained windows, detailed hearth, posted bed, 4-legged dining table & chairs, populated bookcase, wall painting & hanging iron lantern!
		dressPrebuiltHouseArchitecture(child, fx, floorTopY, ceilY, fz, W, D, false)
		addStoneFireplace(child, baseCF * CFrame.new(halfW - 3.6, 0, -halfD + 1.85), ceilY - floorTopY)
		addCozyBed(child, baseCF * CFrame.new(-halfW + 2.8, 0, -halfD + 3.9), Color3.fromRGB(64, 92, 118))
		addWoodTableAndChair(child, baseCF * CFrame.new(halfW - 2.9, 0, 2.3), CFrame.new(-2.0, 0, 0) * CFrame.Angles(0, math.rad(-90), 0))
		addPopulatedBookshelf(child, baseCF * CFrame.new(-halfW + 2.9, 0, halfD - 1.9) * CFrame.Angles(0, math.rad(180), 0))
		addFramedWallArt(child, baseCF * CFrame.new(-0.6, 5.4, -halfD + 0.72), 3.0, 2.1, Color3.fromRGB(92, 112, 128))
		addBraidedRug(child, baseCF * CFrame.new(0, 0, 1.0), 5.8, 4.6, Color3.fromRGB(88, 52, 48), Color3.fromRGB(146, 114, 82))
		addHangingLanternFixture(child, ceilY, fx, fz, Color3.fromRGB(255, 196, 116), 1.60, 27)
	end
end

local function snapFolderToTerrain(folderName, protectRadius)
	local folder = workspace:FindFirstChild(folderName)
	if not folder then
		return
	end
	local children = folder:GetChildren()

	-- Group clustered Village buildings onto ONE smooth, grass-blended level plaza per village (no brown mound!)
	local villagePadY = {}
	if folderName == "Villages" then
		local clusters = {}
		for _, child in ipairs(children) do
			if child:IsA("Model") then
				local bcf = child:GetBoundingBox()
				local placedCluster = nil
				for _, cl in ipairs(clusters) do
					local dx = bcf.Position.X - cl.cx
					local dz = bcf.Position.Z - cl.cz
					if dx * dx + dz * dz <= 115 * 115 then
						placedCluster = cl
						break
					end
				end
				if placedCluster then
					table.insert(placedCluster.items, child)
					local sx, sz = 0, 0
					for _, it in ipairs(placedCluster.items) do
						local icf = it:GetBoundingBox()
						sx += icf.Position.X
						sz += icf.Position.Z
					end
					placedCluster.cx = sx / #placedCluster.items
					placedCluster.cz = sz / #placedCluster.items
				else
					table.insert(clusters, { cx = bcf.Position.X, cz = bcf.Position.Z, items = { child } })
				end
			end
		end
		for _, cl in ipairs(clusters) do
			local gp = sampleGround(cl.cx, cl.cz, true)
			if gp then
				local maxR = 26
				for _, it in ipairs(cl.items) do
					local icf, isz = it:GetBoundingBox()
					local d = math.sqrt((icf.Position.X - cl.cx) ^ 2 + (icf.Position.Z - cl.cz) ^ 2) + math.max(isz.X, isz.Z) * 0.55
					if d > maxR then
						maxR = d
					end
				end
				local padY = levelTerrainPad(cl.cx, gp.Y, cl.cz, maxR + 4, 26, Enum.Material.LeafyGrass)
				for _, it in ipairs(cl.items) do
					villagePadY[it] = padY
				end
			end
		end
	end

	for _, child in ipairs(children) do
		if child:IsA("Model") then
			if child.Name == "LabBunker" then
				rebuildEnterableLabBunker(child)
			end
			local bboxCF, bboxSize = child:GetBoundingBox()
			local cf = child:GetPivot()
			local pos = sampleGround(bboxCF.Position.X, bboxCF.Position.Z, true)
			if pos then
				local padY = villagePadY[child]
				if not padY then
					if child.Name == "Helipad" then
						local padR = math.max(protectRadius * 0.65, math.max(bboxSize.X, bboxSize.Z) * 0.55)
						padY = levelTerrainPad(bboxCF.Position.X, pos.Y, bboxCF.Position.Z, padR, bboxSize.Y, Enum.Material.Concrete)
					elseif folderName == "Cabins" or child.Name == "LabBunker" then
						local avgY = computeFlushTargetY(bboxCF.Position.X, bboxCF.Position.Z, bboxSize.X * 0.5, bboxSize.Z * 0.5)
						padY = levelTerrainBox(bboxCF.Position.X, avgY, bboxCF.Position.Z, bboxSize.X * 0.5 + 1.5, bboxSize.Z * 0.5 + 1.5, 0, 14, bboxSize.Y + 8, Enum.Material.LeafyGrass)
					elseif folderName == "AbandonedTents" then
						-- Gentle flush LeafyGrass patch strictly under the tent tarp (ZERO brown mound!)
						local avgY = computeFlushTargetY(bboxCF.Position.X, bboxCF.Position.Z, bboxSize.X * 0.45, bboxSize.Z * 0.45)
						padY = levelTerrainBox(bboxCF.Position.X, avgY, bboxCF.Position.Z, bboxSize.X * 0.5, bboxSize.Z * 0.5, 0, 10, bboxSize.Y + 4, Enum.Material.LeafyGrass)
					else
						padY = pos.Y
					end
				end
				-- Align the TRUE bottom of the model (never bounding-box center!) flush onto padY!
				local bottomY = bboxCF.Position.Y - bboxSize.Y * 0.5
				local dy = (padY - 0.08) - bottomY
				child:PivotTo(cf + Vector3.new(0, dy, 0))
				if folderName == "Villages" or folderName == "Cabins" or child.Name == "LabBunker" then
					addFloorFoundationSkirt(child, padY)
					-- Paint strictly under the floor as non-grass Ground so tall 3D grass blades NEVER poke up through indoor floors!
					local fl = child:FindFirstChild("Floor", true)
					if fl and fl:IsA("BasePart") then
						pcall(function()
							terrain:FillBlock(CFrame.new(fl.Position.X, padY - 1.2, fl.Position.Z), Vector3.new(math.max(4, fl.Size.X - 0.6), 3.2, math.max(4, fl.Size.Z - 0.6)), Enum.Material.Ground)
						end)
					end
				end
				furnishPrebuiltBuilding(folderName, child)
				local finalPos = Vector3.new(bboxCF.Position.X, padY, bboxCF.Position.Z)
				table.insert(poiProtected, { x = finalPos.X, z = finalPos.Z, r = math.max(protectRadius, math.max(bboxSize.X, bboxSize.Z) * 0.65) })
				dressPOIForHorror(folderName, child, finalPos)
			end
		elseif child:IsA("BasePart") then
			local cf = child.CFrame
			local pos = sampleGround(cf.Position.X, cf.Position.Z, true)
			if pos then
				if folderName == "ScrapPiles" then
					local scrapModel = buildGroundScrapModel(pos, rng:NextNumber(0, math.pi * 2), 1.65)
					scrapModel.Parent = folder
					CollectionService:AddTag(scrapModel, "Scrap")
					child:Destroy()
					table.insert(poiProtected, { x = pos.X, z = pos.Z, r = protectRadius })
					dressPOIForHorror(folderName, scrapModel, pos)
				else
					local dy = pos.Y - (cf.Position.Y - child.Size.Y * 0.5)
					child.CFrame = cf + Vector3.new(0, dy, 0)
					table.insert(poiProtected, { x = pos.X, z = pos.Z, r = protectRadius })
					dressPOIForHorror(folderName, child, pos)
				end
			end
		end
	end
end

snapFolderToTerrain("Villages", 28)
snapFolderToTerrain("Cabins", 24)
snapFolderToTerrain("AbandonedTents", 16)
snapFolderToTerrain("SpecialLandmarks", 34)
snapFolderToTerrain("ScrapPiles", 6)

-- Signal TerrainReady so players can spawn safely onto the natural terrain!
workspace:SetAttribute("TerrainReady", true)

local function isClearOfPOIs(x, z, pad)
	for _, p in ipairs(poiProtected) do
		local dx, dz = x - p.x, z - p.z
		if (dx * dx + dz * dz) < (p.r + pad) * (p.r + pad) then
			return false
		end
	end
	return true
end

local function randomPointInCircle(maxR)
	local a = rng:NextNumber(0, math.pi * 2)
	local d = math.sqrt(rng:NextNumber()) * maxR
	return math.cos(a) * d, math.sin(a) * d
end

-- =========================================================================
-- 2B. CUSTOM MODEL LOADER (TREES & RANDOM ENTERABLE STRUCTURES)
-- =========================================================================
local TREE_MODEL_IDS = {
	3755594081, 4649946363, 139664456469994, 15799943463, 5324013703,
}

local HOUSE_MODEL_IDS = {
	16703737576, 17385388938, 6555077252, 17041074973, 874263859,
	9282478298, 13636385150, 229631785, 9287691688, 10267454900,
	539121004, 9060065139, 6194772244, 13162893155,
}

local TENT_MODEL_IDS = {
	113988419746213, 295872867, 516532273, 95676065810911, 10411805870,
}

local HOSPITAL_MODEL_IDS = {
	12535583093, 64574752, 8069852631,
}

local function sanitizeModel(rootInst)
	for _, d in ipairs(rootInst:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	if rootInst:IsA("BasePart") then
		rootInst.Anchored = true
	end
end

-- Computes true world-axis-aligned bounding box ignoring any tilted PrimaryPart
computeWorldAABB = function(model)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "UprightRoot" then
			found = true
			local cf, sz = d.CFrame, d.Size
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
	end
	if not found then
		return Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
	end
	local minV = Vector3.new(minX, minY, minZ)
	local maxV = Vector3.new(maxX, maxY, maxZ)
	return (minV + maxV) * 0.5, (maxV - minV), minV, maxV
end

-- Attaches a world-upright invisible root PrimaryPart so sloped tent panels/roofs NEVER tilt the placed model!
local function attachUprightRoot(model)
	local old = model:FindFirstChild("UprightRoot")
	if old then old:Destroy() end
	local center, size = computeWorldAABB(model)
	if size.Magnitude <= 0.01 then
		return
	end
	local root = Instance.new("Part")
	root.Name = "UprightRoot"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = CFrame.new(center)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root
	model.WorldPivot = CFrame.new(center)
end

local function wrapAsModel(inst, name)
	local m
	if inst:IsA("Model") then
		m = inst
		m.Name = name
	else
		m = Instance.new("Model")
		m.Name = name
		inst.Parent = m
	end
	attachUprightRoot(m)
	return m
end

local function loadCustomAsset(category, assetId)
	-- 1. Prefer pre-imported model inside ServerStorage.CustomModels.<category>.<assetId>
	local cm = ServerStorage:FindFirstChild("CustomModels")
	local catFolder = cm and cm:FindFirstChild(category)
	local pre = catFolder and catFolder:FindFirstChild(tostring(assetId))
	if pre then
		local copy = pre:Clone()
		sanitizeModel(copy)
		return wrapAsModel(copy, category .. "_" .. tostring(assetId))
	end
	-- 2. Fallback: Load dynamically via InsertService:LoadAsset
	local ok, container = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if ok and container then
		local picked = container:FindFirstChildWhichIsA("Model")
			or container:FindFirstChildWhichIsA("BasePart")
			or container:GetChildren()[1]
		if picked then
			picked.Parent = nil
			sanitizeModel(picked)
			container:Destroy()
			return wrapAsModel(picked, category .. "_" .. tostring(assetId))
		end
		container:Destroy()
	end
	return nil
end

local function shuffleCopy(list)
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function isDoorLikeName(name)
	local low = string.lower(name or "")
	-- NEVER match wall headers, doorframes, trims, tent tarps/canopies, roofs, floors, furniture, or posts!
	if string.find(low, "header") ~= nil
		or string.find(low, "frame") ~= nil
		or string.find(low, "trim") ~= nil
		or string.find(low, "lintel") ~= nil
		or string.find(low, "wall") ~= nil
		or string.find(low, "post") ~= nil
		or string.find(low, "sill") ~= nil
		or string.find(low, "arch") ~= nil
		or string.find(low, "step") ~= nil
		or string.find(low, "tent") ~= nil
		or string.find(low, "tarp") ~= nil
		or string.find(low, "canopy") ~= nil
		or string.find(low, "canvas") ~= nil
		or string.find(low, "roof") ~= nil
		or string.find(low, "floor") ~= nil
		or string.find(low, "ceiling") ~= nil
		or string.find(low, "cloth") ~= nil
		or string.find(low, "fabric") ~= nil
		or string.find(low, "sheet") ~= nil
		or string.find(low, "pole") ~= nil
		or string.find(low, "stake") ~= nil
		or string.find(low, "rope") ~= nil
		or string.find(low, "crate") ~= nil
		or string.find(low, "box") ~= nil
		or string.find(low, "bed") ~= nil
	then
		return false
	end
	return string.find(low, "door") ~= nil
		or string.find(low, "gate") ~= nil
end

-- Verifies players can genuinely WALK INSIDE imported structures:
-- 1) Strips invisible hitboxes & detects named doors (NEVER on Tents — tents stay permanently open & opaque!)
-- 2) Runs real hollow-interior + ground-level doorway raycast check (auto-rescues unnamed door panels for Houses/Hospitals only)
-- 3) Adds horror survival interior props if an enterable custom building is completely empty
local function ensureEnterableStructure(model, category)
	if model:GetAttribute("ProceduralEnterable") == true then
		return true
	end

	local isTent = (category == "Tents")
	local partCount = 0
	local rawNamedDoorParts = {}
	local doorParts = {}
	local doorSet = {}
	local hasBuiltInSwingDoor = (model:FindFirstChild("SwingDoor", true) ~= nil)
	local function isNonSolidDecorName(name)
		local low = string.lower(name or "")
		return string.find(low, "rug") ~= nil
			or string.find(low, "carpet") ~= nil
			or string.find(low, "curtain") ~= nil
			or string.find(low, "cobweb") ~= nil
			or string.find(low, "web") ~= nil
			or string.find(low, "vine") ~= nil
			or string.find(low, "moss") ~= nil
			or string.find(low, "grass") ~= nil
			or string.find(low, "leaf") ~= nil
			or string.find(low, "leaves") ~= nil
			or string.find(low, "bush") ~= nil
			or string.find(low, "blood") ~= nil
			or string.find(low, "stain") ~= nil
			or string.find(low, "decal") ~= nil
			or string.find(low, "paper") ~= nil
			or string.find(low, "poster") ~= nil
			or string.find(low, "light") ~= nil
			or string.find(low, "lamp") ~= nil
			or string.find(low, "bulb") ~= nil
	end

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "UprightRoot" then
			partCount += 1
			d.Anchored = true
			if d.Transparency >= 0.85 then
				d.CanCollide = false
			else
				-- Fix Creator Store structural walls/floors/furniture that accidentally shipped with CanCollide = false!
				if (not d.CanCollide) and (not isNonSolidDecorName(d.Name)) then
					local maxDim = math.max(d.Size.X, d.Size.Y, d.Size.Z)
					local minDim = math.min(d.Size.X, d.Size.Y, d.Size.Z)
					if maxDim >= 2.2 and minDim >= 0.08 then
						d.CanCollide = true
					end
				end
				if (not isTent) and (not hasBuiltInSwingDoor) and (isDoorLikeName(d.Name) or (d.Parent and isDoorLikeName(d.Parent.Name))) then
					table.insert(rawNamedDoorParts, d)
				end
			end
		end
	end
	if partCount == 0 then
		return false
	end

	local _, size = computeWorldAABB(model)
	if size.X < 5 or size.Y < 4 or size.Z < 5 or size.X > 260 or size.Z > 260 then
		return false
	end
	if partCount == 1 and size.X >= 8 and size.Z >= 8 then
		return false
	end

	-- TENTS: NEVER add "Open/Close Door" prompts and NEVER make tent fabric/tarps turn invisible!
	-- Keep tent poles/walls SOLID while verifying entrance stays genuinely walkable (only disable oversized Box-collision CSG unions & add solid angled side colliders!).
	if isTent then
		local prevParent = model.Parent
		local savedPivot = model:GetPivot()
		model:PivotTo(CFrame.new(0, 3600, 0))
		model.Parent = workspace

		local tCenter, tSz, tMinV = computeWorldAABB(model)
		local tFloorTrim = computeExactMeshBottomTrim(model)
		model:SetAttribute("TrueFloorTrim", tFloorTrim)
		local tFloorY = tMinV.Y + tFloorTrim

		-- Keep regular poles, frames, crates & walls SOLID; test if oversized CSG unions block the tent entrance!
		local opT = OverlapParams.new()
		opT.FilterType = Enum.RaycastFilterType.Include
		opT.FilterDescendantsInstances = { model }

		local centerClear = true
		local centerHits = workspace:GetPartBoundsInBox(CFrame.new(tCenter.X, tFloorY + 2.6, tCenter.Z), Vector3.new(2.4, 3.8, 2.4), opT)
		local blockingUnions = {}
		for _, p in ipairs(centerHits) do
			if p.Name ~= "UprightRoot" and p.CanCollide and p.Transparency < 0.85 then
				if p:IsA("UnionOperation") or p:IsA("MeshPart") then
					blockingUnions[p] = true
					centerClear = false
				end
			end
		end
		-- Only disable CanCollide on hollow CSG/Mesh unions whose convex hull blocks walking inside the tent, AND add solid sloped side walls!
		if not centerClear then
			for uPart in pairs(blockingUnions) do
				uPart.CanCollide = false
			end
			-- Add two thin invisible solid sloped A-frame side colliders so players CANNOT walk through the tent sides while walking smoothly into the open entrance!
			local runAlongZ = (tSz.Z >= tSz.X)
			local spanLen = math.max(4, (runAlongZ and tSz.Z or tSz.X) * 0.86)
			local halfSpanW = math.max(2.4, (runAlongZ and tSz.X or tSz.Z) * 0.44)
			local tentH = math.clamp((tMinV.Y + tSz.Y) - tFloorY, 4.5, 9.5)
			local slopeLen = math.sqrt(halfSpanW * halfSpanW + tentH * tentH) * 0.92
			local slopeAng = math.atan2(halfSpanW, tentH)
			for _, sideSign in ipairs({ -1, 1 }) do
				local wallCol = Instance.new("Part")
				wallCol.Name = "TentSideCollider_" .. (sideSign < 0 and "L" or "R")
				wallCol.Anchored = true
				wallCol.CanCollide = true
				wallCol.CanQuery = false
				wallCol.CanTouch = false
				wallCol.CastShadow = false
				wallCol.Transparency = 1
				if runAlongZ then
					wallCol.Size = Vector3.new(0.45, slopeLen, spanLen)
					wallCol.CFrame = CFrame.new(tCenter.X + sideSign * halfSpanW * 0.56, tFloorY + tentH * 0.48, tCenter.Z)
						* CFrame.Angles(0, 0, sideSign * slopeAng)
				else
					wallCol.Size = Vector3.new(spanLen, slopeLen, 0.45)
					wallCol.CFrame = CFrame.new(tCenter.X, tFloorY + tentH * 0.48, tCenter.Z + sideSign * halfSpanW * 0.56)
						* CFrame.Angles(-sideSign * slopeAng, 0, 0)
				end
				wallCol.Parent = model
			end
		end

		model.Parent = prevParent
		model:PivotTo(savedPivot)
		return true
	end

	-- Temporarily park high above the map to run exact Roblox collision hollow + doorway tests!
	local prevParent = model.Parent
	local savedPivot = model:GetPivot()
	model:PivotTo(CFrame.new(0, 3600, 0))
	model.Parent = workspace

	local center, sz, minV = computeWorldAABB(model)
	local floorTrim = computeExactMeshBottomTrim(model)
	model:SetAttribute("TrueFloorTrim", floorTrim)
	local floorY = minV.Y + floorTrim

	-- Strictly verify candidate named door parts: ONLY real upright standing door leaves (NEVER fallen doors lying flat on the floor, doorframe posts, or lintels!)
	local function getWorldExtents(part)
		local cf, ps = part.CFrame, part.Size
		local wX = math.abs(cf.RightVector.X) * ps.X + math.abs(cf.UpVector.X) * ps.Y + math.abs(cf.LookVector.X) * ps.Z
		local wY = math.abs(cf.RightVector.Y) * ps.X + math.abs(cf.UpVector.Y) * ps.Y + math.abs(cf.LookVector.Y) * ps.Z
		local wZ = math.abs(cf.RightVector.Z) * ps.X + math.abs(cf.UpVector.Z) * ps.Y + math.abs(cf.LookVector.Z) * ps.Z
		return wX, wY, wZ
	end

	local function isStandingDoorLeaf(part)
		local wX, wY, wZ = getWorldExtents(part)
		local hMax = math.max(wX, wZ)
		local hMin = math.min(wX, wZ)
		local botY = part.Position.Y - wY * 0.5
		return wY >= 4.2 and wY <= 11.5
			and hMax >= 2.0 and hMax <= 7.8
			and hMin <= 1.8
			and wY > hMin * 2.2
			and botY <= floorY + 3.2
	end

	local standingLeaves = {}
	for _, rpPart in ipairs(rawNamedDoorParts) do
		if isStandingDoorLeaf(rpPart) then
			table.insert(standingLeaves, rpPart)
			table.insert(doorParts, rpPart)
			doorSet[rpPart] = true
		end
	end
	-- Attach tiny knobs/handles ONLY if physically touching a verified standing door leaf
	if #standingLeaves > 0 then
		for _, rpPart in ipairs(rawNamedDoorParts) do
			if not doorSet[rpPart] then
				local wX, wY, wZ = getWorldExtents(rpPart)
				if math.max(wX, wY, wZ) <= 1.6 then
					local pPos = rpPart.Position
					for _, leaf in ipairs(standingLeaves) do
						local lwX, lwY, lwZ = getWorldExtents(leaf)
						local lp = leaf.Position
						if math.abs(pPos.X - lp.X) <= lwX * 0.5 + 0.85
							and math.abs(pPos.Y - lp.Y) <= lwY * 0.5 + 0.85
							and math.abs(pPos.Z - lp.Z) <= lwZ * 0.5 + 0.85
						then
							table.insert(doorParts, rpPart)
							doorSet[rpPart] = true
							break
						end
					end
				end
			end
		end
	end

	-- Temporarily open verified standing door parts during reachability probe
	local origCollide = {}
	for _, dp in ipairs(doorParts) do
		origCollide[dp] = dp.CanCollide
		dp.CanCollide = false
	end

	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { model }

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }

	local function hasSolidInBox(boxCF, boxSize)
		local hits = workspace:GetPartBoundsInBox(boxCF, boxSize, op)
		for _, p in ipairs(hits) do
			if p.Name ~= "UprightRoot" and p.CanCollide and p.Transparency < 0.85 then
				return true
			end
		end
		return false
	end

	local function raycastSolid(origin, dir)
		local curOrigin = origin
		local remDir = dir
		for _ = 1, 8 do
			if remDir.Magnitude < 0.05 then
				return nil
			end
			local res = workspace:Raycast(curOrigin, remDir, rp)
			if not res then
				return nil
			end
			local p = res.Instance
			if p and p:IsA("BasePart") and p.Name ~= "UprightRoot" and p.CanCollide and p.Transparency < 0.85 then
				return p, res.Position
			end
			local step = res.Position + remDir.Unit * 0.15
			remDir = (origin + dir) - step
			curOrigin = step
		end
		return nil
	end

	-- TEST 1: Must have a hollow walkable interior volume!
	local isTent = (category == "Tents")
	local probeW = isTent and 2.1 or 3.0
	local probeH = isTent and 3.5 or 4.6
	local offX = math.min(sz.X * 0.22, 6)
	local offZ = math.min(sz.Z * 0.22, 6)
	local interiorCandidates = {
		Vector3.new(center.X, floorY + probeH * 0.5 + 0.7, center.Z),
		Vector3.new(center.X + offX, floorY + probeH * 0.5 + 0.7, center.Z),
		Vector3.new(center.X - offX, floorY + probeH * 0.5 + 0.7, center.Z),
		Vector3.new(center.X, floorY + probeH * 0.5 + 0.7, center.Z + offZ),
		Vector3.new(center.X, floorY + probeH * 0.5 + 0.7, center.Z - offZ),
	}
	local openInteriorPt = nil
	for _, pt in ipairs(interiorCandidates) do
		if not hasSolidInBox(CFrame.new(pt), Vector3.new(probeW, probeH, probeW)) then
			openInteriorPt = pt
			break
		end
	end

	if not openInteriorPt then
		model.Parent = prevParent
		model:PivotTo(savedPivot)
		return false
	end

	-- TEST 2: Must have a ground-level walkable doorway from outside into openInteriorPt!
	local heights = isTent
		and { floorY + 1.4, floorY + 2.6, floorY + 3.6 }
		or { floorY + 1.5, floorY + 3.0, floorY + 4.4 }

	local faces = {
		{ n = Vector3.new(0, 0, -1), t = Vector3.new(1, 0, 0), halfN = sz.Z * 0.5, halfT = sz.X * 0.5 },
		{ n = Vector3.new(0, 0,  1), t = Vector3.new(1, 0, 0), halfN = sz.Z * 0.5, halfT = sz.X * 0.5 },
		{ n = Vector3.new(-1, 0, 0), t = Vector3.new(0, 0, 1), halfN = sz.X * 0.5, halfT = sz.Z * 0.5 },
		{ n = Vector3.new( 1, 0, 0), t = Vector3.new(0, 0, 1), halfN = sz.X * 0.5, halfT = sz.Z * 0.5 },
	}

	local function testWalkableEntry(collectBlockers)
		local blockers = collectBlockers and {} or nil
		for _, f in ipairs(faces) do
			local scanMax = math.max(0, f.halfT - 2.0)
			local offsets = { 0 }
			local s = 2.0
			while s <= scanMax do
				table.insert(offsets, s)
				table.insert(offsets, -s)
				s += 2.0
			end
			local penetrate = math.min(f.halfN * 0.88, 12) + 2.6
			for _, off in ipairs(offsets) do
				local clearAll = true
				for _, lane in ipairs({ -0.65, 0.65 }) do
					local baseOut = Vector3.new(center.X, 0, center.Z) + f.n * (f.halfN + 2.4) + f.t * (off + lane)
					for _, yH in ipairs(heights) do
						local o = Vector3.new(baseOut.X, yH, baseOut.Z)
						local hitP = raycastSolid(o, -f.n * penetrate)
						if hitP then
							clearAll = false
							if blockers then
								blockers[hitP] = f.halfT * 2
							end
						end
					end
				end
				if clearAll then
					local insidePt = Vector3.new(center.X, heights[2], center.Z) + f.n * math.max(0, f.halfN - (penetrate - 2.4)) + f.t * off
					local toCore = Vector3.new(openInteriorPt.X, heights[2], openInteriorPt.Z) - insidePt
					if toCore.Magnitude < 2.0 or (not raycastSolid(insidePt, toCore)) then
						return true, blockers
					end
				end
			end
		end
		return false, blockers
	end

	local isEnterable, blockers = testWalkableEntry(true)

	-- AUTO-DOOR RESCUE: If building is hollow inside but an unnamed door panel sits in the doorway, rescue it into a toggleable door!
	if (not isEnterable) and blockers and (not hasBuiltInSwingDoor) then
		local rescued = {}
		for part, faceW in pairs(blockers) do
			if not doorSet[part] then
				local cf, ps = part.CFrame, part.Size
				local wX = math.abs(cf.RightVector.X) * ps.X + math.abs(cf.UpVector.X) * ps.Y + math.abs(cf.LookVector.X) * ps.Z
				local wY = math.abs(cf.RightVector.Y) * ps.X + math.abs(cf.UpVector.Y) * ps.Y + math.abs(cf.LookVector.Y) * ps.Z
				local wZ = math.abs(cf.RightVector.Z) * ps.X + math.abs(cf.UpVector.Z) * ps.Y + math.abs(cf.LookVector.Z) * ps.Z
				local horizMax = math.max(wX, wZ)
				local horizMin = math.min(wX, wZ)
				local partBot = cf.Position.Y - wY * 0.5
				-- Must look like an individual door leaf (never an entire solid front wall!)
				if wY >= 4.2 and wY <= 12.5 and horizMax >= 2.0 and horizMax <= 10.5 and horizMin <= 2.4 and horizMax < faceW * 0.55 and partBot <= floorY + 2.4 then
					table.insert(rescued, part)
					origCollide[part] = part.CanCollide
					part.CanCollide = false
				end
			end
		end
		if #rescued > 0 then
			isEnterable = testWalkableEntry(false)
			if isEnterable then
				for _, rpPart in ipairs(rescued) do
					table.insert(standingLeaves, rpPart)
					table.insert(doorParts, rpPart)
					doorSet[rpPart] = true
				end
			else
				for _, rpPart in ipairs(rescued) do
					rpPart.CanCollide = origCollide[rpPart]
				end
			end
		end
	end

	if not isEnterable then
		for dp, wasCol in pairs(origCollide) do
			if dp.Parent then dp.CanCollide = wasCol end
		end
		model.Parent = prevParent
		model:PivotTo(savedPivot)
		return false
	end

	-- If an enterable custom House/Hospital has a completely bare interior, furnish it subtly in Survive the Night horror style!
	if category == "Houses" or category == "Hospitals" then
		local interiorHits = workspace:GetPartBoundsInBox(
			CFrame.new(center.X, floorY + 3.2, center.Z),
			Vector3.new(math.max(4, sz.X * 0.55), 5.0, math.max(4, sz.Z * 0.55)),
			op
		)
		local propCount = 0
		for _, p in ipairs(interiorHits) do
			if p.Name ~= "UprightRoot" and p.Transparency < 0.85 then
				propCount += 1
			end
		end
		if propCount < 3 then
			local baseCF = CFrame.new(openInteriorPt.X, floorY, openInteriorPt.Z)
			if category == "Hospitals" then
				makeStructPart(model, "HorrorMedBed", Vector3.new(3.0, 1.8, 6.0), baseCF * CFrame.new(2.6, 0.9, 0), Color3.fromRGB(168, 174, 170), Enum.Material.Metal, true)
				makeStructPart(model, "HorrorFloorStain", Vector3.new(3.2, 0.04, 2.6), baseCF * CFrame.new(-1.8, 0.03, 0.5), Color3.fromRGB(78, 16, 18), Enum.Material.SmoothPlastic, false)
				addFlickerCeilingLight(model, CFrame.new(openInteriorPt.X, floorY + math.min(sz.Y - 1.5, 9.5), openInteriorPt.Z), Vector3.new(4.5, 0.25, 0.9), Color3.fromRGB(178, 240, 255), Color3.fromRGB(162, 232, 255), 1.6, 26)
			else
				makeStructPart(model, "HorrorSupplyCrate", Vector3.new(2.4, 2.2, 2.4), baseCF * CFrame.new(2.4, 1.1, 0), Color3.fromRGB(108, 76, 44), Enum.Material.WoodPlanks, true)
				addFlickerCeilingLight(model, baseCF * CFrame.new(2.4, 2.65, 0), Vector3.new(0.7, 0.85, 0.7), Color3.fromRGB(255, 184, 88), Color3.fromRGB(255, 168, 76), 1.4, 24)
			end
		end
	end

	model.Parent = prevParent
	model:PivotTo(savedPivot)

	-- For third-party Creator Store Houses/Hospitals without our built-in SwingDoor, swing ONLY verified upright standing door leaves (clustered per doorway)!
	if (not isTent) and (not hasBuiltInSwingDoor) and #standingLeaves > 0 then
		-- Group standing leaves into per-doorway clusters (within 6 studs) so distant doors swing independently
		local clusters = {}
		for _, leaf in ipairs(standingLeaves) do
			local placed = false
			for _, cl in ipairs(clusters) do
				if (leaf.Position - cl.mainLeaf.Position).Magnitude <= 6.0 then
					table.insert(cl.parts, leaf)
					if leaf.Size.Magnitude > cl.mainLeaf.Size.Magnitude then
						cl.mainLeaf = leaf
					end
					placed = true
					break
				end
			end
			if not placed then
				table.insert(clusters, { mainLeaf = leaf, parts = { leaf } })
			end
		end
		-- Attach touching hardware (knobs/handles) from doorParts to their nearest door cluster
		for _, dp in ipairs(doorParts) do
			local already = false
			for _, cl in ipairs(clusters) do
				for _, cp in ipairs(cl.parts) do
					if cp == dp then
						already = true
						break
					end
				end
				if already then break end
			end
			if not already then
				local bestCl, bestD = nil, 5.0
				for _, cl in ipairs(clusters) do
					local d = (dp.Position - cl.mainLeaf.Position).Magnitude
					if d < bestD then
						bestD = d
						bestCl = cl
					end
				end
				if bestCl then
					table.insert(bestCl.parts, dp)
				end
			end
		end

		for _, cl in ipairs(clusters) do
			local mainDoor = cl.mainLeaf
			local clParts = cl.parts
			-- Restore solid collision on verified closed door leaves
			for _, dp in ipairs(clParts) do
				dp.CanCollide = true
			end
			local isOpen = false
			local busy = false
			local currentAngle = 0
			local closedCFrames = nil
			local hingePivot = nil

			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Open Door"
			prompt.ObjectText = "Door"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = mainDoor

			prompt.Triggered:Connect(function()
				if busy or not mainDoor.Parent then
					return
				end
				if not closedCFrames then
					-- Compute true world-vertical hinge edge on the standing leaf AFTER model is placed on terrain!
					local wX, _, wZ = getWorldExtents(mainDoor)
					local edgeShift = (wX >= wZ)
						and Vector3.new(-wX * 0.5, 0, 0)
						or Vector3.new(0, 0, -wZ * 0.5)
					hingePivot = CFrame.new(mainDoor.Position + edgeShift)
					closedCFrames = {}
					for _, dp in ipairs(clParts) do
						if dp.Parent then
							closedCFrames[dp] = hingePivot:ToObjectSpace(dp.CFrame)
						end
					end
				end
				busy = true
				isOpen = not isOpen
				prompt.ActionText = isOpen and "Close Door" or "Open Door"
				for _, dp in ipairs(clParts) do
					if dp.Parent then
						dp.CanCollide = false
					end
				end
				local startAng = currentAngle
				local targetAng = isOpen and -92 or 0
				task.spawn(function()
					local steps = 12
					for s = 1, steps do
						if not mainDoor.Parent then
							break
						end
						local alpha = s / steps
						local ease = alpha * alpha * (3 - 2 * alpha)
						currentAngle = startAng + (targetAng - startAng) * ease
						local rotCF = hingePivot * CFrame.Angles(0, math.rad(currentAngle), 0)
						for dp, relCF in pairs(closedCFrames) do
							if dp.Parent then
								dp.CFrame = rotCF * relCF
							end
						end
						task.wait(0.018)
					end
					for _, dp in ipairs(clParts) do
						if dp.Parent then
							dp.CanCollide = not isOpen
						end
					end
					busy = false
				end)
			end)
		end
	end

	return true
end

local customStructuresFolder = Instance.new("Folder")
customStructuresFolder.Name = "CustomStructures"
customStructuresFolder.Parent = workspace

local hospitalAnchors = {}

local function buildFallbackHospital()
	local m = Instance.new("Model")
	m.Name = "AbandonedHospital"
	m:SetAttribute("ProceduralEnterable", true)
	local w, d, h = 36, 28, 14
	local floorTop = 1.4
	local wallCol = Color3.fromRGB(148, 152, 148)
	local brickTrim = Color3.fromRGB(98, 74, 68)
	local trimCol = Color3.fromRGB(64, 70, 74)
	local floorCol = Color3.fromRGB(114, 120, 118)
	local redCol = Color3.fromRGB(196, 36, 42)

	-- Solid concrete foundation strictly below Floor underside (ZERO coplanar floor z-fighting!)
	local found = makeStructPart(m, "Foundation", Vector3.new(w + 1.0, 3.8, d + 1.0), CFrame.new(0, floorTop - 2.32, 0), trimCol, Enum.Material.Concrete, true)
	m.PrimaryPart = found
	m:SetAttribute("FoundationDepth", 2.82)
	makeStructPart(m, "Floor", Vector3.new(w, 0.4, d), CFrame.new(0, floorTop - 0.2, 0), floorCol, Enum.Material.Concrete, true)
	-- Entry ramp / steps
	makeStructPart(m, "EntryStep1", Vector3.new(10.0, 0.7, 2.8), CFrame.new(0, 0.35, -d * 0.5 - 2.4), trimCol, Enum.Material.Concrete, true)
	makeStructPart(m, "EntryStep2", Vector3.new(9.6, 1.35, 1.8), CFrame.new(0, 0.68, -d * 0.5 - 1.0), trimCol, Enum.Material.Concrete, true)

	-- Roof, cornice & weathered brick base band
	makeStructPart(m, "Roof", Vector3.new(w + 2.4, 1.2, d + 2.4), CFrame.new(0, floorTop + h + 0.6, 0), trimCol, Enum.Material.Concrete, true)
	makeStructPart(m, "BackWall", Vector3.new(w, h, 1.2), CFrame.new(0, floorTop + h * 0.5, d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(m, "LeftWall", Vector3.new(1.2, h, d), CFrame.new(-w * 0.5, floorTop + h * 0.5, 0), wallCol, Enum.Material.Concrete, true)
	makeStructPart(m, "RightWall", Vector3.new(1.2, h, d), CFrame.new(w * 0.5, floorTop + h * 0.5, 0), wallCol, Enum.Material.Concrete, true)
	-- Exterior weathered lower brick wainscot
	makeStructPart(m, "WainscotBack", Vector3.new(w + 0.3, 3.2, 0.25), CFrame.new(0, floorTop + 1.6, d * 0.5 + 0.62), brickTrim, Enum.Material.Brick, false)
	makeStructPart(m, "WainscotLeft", Vector3.new(0.25, 3.2, d + 0.3), CFrame.new(-w * 0.5 - 0.62, floorTop + 1.6, 0), brickTrim, Enum.Material.Brick, false)
	makeStructPart(m, "WainscotRight", Vector3.new(0.25, 3.2, d + 0.3), CFrame.new(w * 0.5 + 0.62, floorTop + 1.6, 0), brickTrim, Enum.Material.Brick, false)

	-- Front wall with wide entrance (7.6 wide x 8.6 tall) + real hinged hospital glass door
	local doorW, doorH = 7.6, 8.6
	local sideW = (w - doorW) * 0.5
	makeStructPart(m, "FrontLeft", Vector3.new(sideW, h, 1.2), CFrame.new(-(doorW * 0.5 + sideW * 0.5), floorTop + h * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(m, "FrontRight", Vector3.new(sideW, h, 1.2), CFrame.new(doorW * 0.5 + sideW * 0.5, floorTop + h * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	makeStructPart(m, "FrontHeader", Vector3.new(doorW + 0.4, h - doorH, 1.2), CFrame.new(0, floorTop + doorH + (h - doorH) * 0.5, -d * 0.5), wallCol, Enum.Material.Concrete, true)
	attachHingedDoor(m, doorW, doorH, CFrame.new(0, floorTop + doorH * 0.5, -d * 0.5), Color3.fromRGB(122, 164, 176), trimCol, true)

	-- Boarded-up quarantined exterior horror windows (front & sides)
	local boardCol = Color3.fromRGB(84, 58, 36)
	for _, wx in ipairs({ -11.5, 11.5 }) do
		local winCF = CFrame.new(wx, floorTop + 6.6, -d * 0.5 - 0.65)
		makeStructPart(m, "FrontWinGlass", Vector3.new(4.8, 3.8, 0.18), winCF, Color3.fromRGB(28, 38, 42), Enum.Material.Glass, false)
		makeStructPart(m, "FrontWinBoard1", Vector3.new(5.4, 0.52, 0.24), winCF * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, 0, math.rad(28)), boardCol, Enum.Material.WoodPlanks, false)
		makeStructPart(m, "FrontWinBoard2", Vector3.new(5.4, 0.52, 0.24), winCF * CFrame.new(0, 0, -0.12) * CFrame.Angles(0, 0, math.rad(-28)), boardCol, Enum.Material.WoodPlanks, false)
	end
	for _, sideX in ipairs({ -w * 0.5 - 0.65, w * 0.5 + 0.65 }) do
		for _, wz in ipairs({ -6.5, 6.5 }) do
			local winCF = CFrame.new(sideX, floorTop + 6.6, wz)
			makeStructPart(m, "SideWinGlass", Vector3.new(0.18, 3.8, 4.8), winCF, Color3.fromRGB(28, 38, 42), Enum.Material.Glass, false)
			makeStructPart(m, "SideWinBoard", Vector3.new(0.26, 0.55, 5.2), winCF * CFrame.Angles(math.rad(16), 0, 0), boardCol, Enum.Material.WoodPlanks, false)
		end
	end

	-- Glowing Red Cross Rooftop Sign
	makeStructPart(m, "SignBoard", Vector3.new(11, 4.6, 0.6), CFrame.new(0, floorTop + h + 3.2, -d * 0.5 + 0.5), Color3.fromRGB(214, 218, 214), Enum.Material.SmoothPlastic, false)
	makeStructPart(m, "CrossV", Vector3.new(1.15, 3.3, 0.8), CFrame.new(0, floorTop + h + 3.2, -d * 0.5 + 0.4), redCol, Enum.Material.Neon, false)
	makeStructPart(m, "CrossH", Vector3.new(3.3, 1.15, 0.8), CFrame.new(0, floorTop + h + 3.2, -d * 0.5 + 0.4), redCol, Enum.Material.Neon, false)

	-- INTERIOR ROOM 1: Reception & Waiting Area (wide clear entrance aisle!)
	makeStructPart(m, "ReceptionDeskMain", Vector3.new(8.2, 3.3, 2.2), CFrame.new(-10.5, floorTop + 1.65, -6.5), Color3.fromRGB(98, 78, 60), Enum.Material.Wood, true)
	makeStructPart(m, "ReceptionDeskSide", Vector3.new(2.2, 3.3, 4.4), CFrame.new(-13.5, floorTop + 1.65, -9.5), Color3.fromRGB(98, 78, 60), Enum.Material.Wood, true)
	makeStructPart(m, "ReceptionMonitor", Vector3.new(1.8, 1.3, 0.35), CFrame.new(-9.2, floorTop + 3.95, -6.4) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(40, 44, 48), Enum.Material.Metal, false)
	makeStructPart(m, "ReceptionScreen", Vector3.new(1.5, 0.95, 0.12), CFrame.new(-9.15, floorTop + 3.95, -6.6) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(112, 224, 236), Enum.Material.Neon, false)
	makeStructPart(m, "WaitingBench", Vector3.new(6.2, 1.6, 2.0), CFrame.new(11.5, floorTop + 0.8, -11.4), Color3.fromRGB(72, 82, 88), Enum.Material.Metal, true)
	makeStructPart(m, "TippedWaitChair", Vector3.new(1.8, 1.9, 1.8), CFrame.new(7.4, floorTop + 0.9, -7.8) * CFrame.Angles(math.rad(82), math.rad(-32), 0), Color3.fromRGB(72, 82, 88), Enum.Material.Metal, false)
	makeStructPart(m, "EntryBloodSmear", Vector3.new(4.2, 0.04, 3.0), CFrame.new(-2.2, floorTop + 0.03, -6.8) * CFrame.Angles(0, math.rad(14), 0), Color3.fromRGB(82, 16, 18), Enum.Material.SmoothPlastic, false)

	-- INTERIOR ROOM 2: Pharmacy / Supply Corner (right side)
	makeStructPart(m, "MedShelf1", Vector3.new(2.0, 6.4, 5.4), CFrame.new(15.8, floorTop + 3.2, -5.2), Color3.fromRGB(154, 162, 166), Enum.Material.Metal, true)
	makeStructPart(m, "MedBox1", Vector3.new(1.4, 0.9, 1.8), CFrame.new(15.6, floorTop + 4.4, -6.2), Color3.fromRGB(224, 228, 226), Enum.Material.SmoothPlastic, false)
	makeStructPart(m, "MedBox2", Vector3.new(1.4, 0.9, 1.8), CFrame.new(15.6, floorTop + 4.4, -4.0), Color3.fromRGB(186, 46, 48), Enum.Material.SmoothPlastic, false)
	makeStructPart(m, "StaffLocker1", Vector3.new(2.2, 6.8, 2.2), CFrame.new(15.6, floorTop + 3.4, 1.2), Color3.fromRGB(74, 86, 92), Enum.Material.Metal, true)
	makeStructPart(m, "StaffLocker2", Vector3.new(2.2, 6.8, 2.2), CFrame.new(15.6, floorTop + 3.4, 3.8), Color3.fromRGB(74, 86, 92), Enum.Material.Metal, true)
	makeStructPart(m, "BiohazardBin", Vector3.new(1.8, 2.6, 1.8), CFrame.new(15.4, floorTop + 1.3, 6.6), Color3.fromRGB(178, 34, 36), Enum.Material.Plastic, true)

	-- INTERIOR ROOM 3: Quarantine Patient Ward (back half — wide walkthrough doorway!)
	makeStructPart(m, "WardDividerL", Vector3.new(11.0, 9.2, 1.0), CFrame.new(-11.8, floorTop + 4.6, 1.2), wallCol, Enum.Material.Concrete, true)
	makeStructPart(m, "WardDividerR", Vector3.new(8.5, 9.2, 1.0), CFrame.new(10.0, floorTop + 4.6, 1.2), wallCol, Enum.Material.Concrete, true)
	for i = 0, 2 do
		local bx = -13.2 + i * 7.2
		makeStructPart(m, "BedFrame_" .. i, Vector3.new(3.4, 1.6, 6.6), CFrame.new(bx, floorTop + 0.8, 9.2), Color3.fromRGB(92, 98, 104), Enum.Material.Metal, true)
		makeStructPart(m, "Mattress_" .. i, Vector3.new(3.1, 0.55, 6.2), CFrame.new(bx, floorTop + 1.88, 9.2), Color3.fromRGB(204, 208, 200), Enum.Material.Fabric, true)
		makeStructPart(m, "Pillow_" .. i, Vector3.new(2.3, 0.42, 1.2), CFrame.new(bx, floorTop + 2.32, 11.4), Color3.fromRGB(224, 224, 218), Enum.Material.Fabric, false)
		makeStructPart(m, "Nightstand_" .. i, Vector3.new(1.8, 2.2, 1.8), CFrame.new(bx + 2.8, floorTop + 1.1, 11.2), Color3.fromRGB(132, 138, 140), Enum.Material.Metal, true)
		-- Stainless steel IV drip pole + pale glowing fluid bag
		makeStructPart(m, "IVPole_" .. i, Vector3.new(0.22, 6.4, 0.22), CFrame.new(bx - 2.1, floorTop + 3.2, 11.0), Color3.fromRGB(186, 192, 198), Enum.Material.Metal, false)
		makeStructPart(m, "IVBag_" .. i, Vector3.new(0.55, 0.9, 0.3), CFrame.new(bx - 1.8, floorTop + 5.7, 11.0), Color3.fromRGB(182, 232, 240), Enum.Material.Glass, false)
	end
	-- Overturned metal gurney in back-right ward corner + crimson stain
	makeStructPart(m, "TippedGurney", Vector3.new(3.0, 1.2, 6.2), CFrame.new(10.8, floorTop + 1.4, 9.6) * CFrame.Angles(0, math.rad(18), math.rad(72)), Color3.fromRGB(118, 126, 130), Enum.Material.Metal, true)
	makeStructPart(m, "WardBloodStain", Vector3.new(3.8, 0.04, 3.2), CFrame.new(8.2, floorTop + 0.03, 9.2) * CFrame.Angles(0, math.rad(-25), 0), Color3.fromRGB(76, 14, 16), Enum.Material.SmoothPlastic, false)

	-- Flickering clinical fluorescent ceiling lights
	addFlickerCeilingLight(m, CFrame.new(0, floorTop + h - 0.3, -5.5), Vector3.new(6.8, 0.3, 1.2), Color3.fromRGB(180, 242, 255), Color3.fromRGB(162, 232, 255), 1.85, 32)
	addFlickerCeilingLight(m, CFrame.new(-3, floorTop + h - 0.3, 7.5), Vector3.new(6.8, 0.3, 1.2), Color3.fromRGB(180, 242, 255), Color3.fromRGB(162, 232, 255), 1.75, 30)
	return m
end

local function buildFallbackHouse(styleIdx)
	local m = Instance.new("Model")
	m:SetAttribute("ProceduralEnterable", true)
	local isStone = (styleIdx % 3 == 2)
	local isCabin = (styleIdx % 3 == 0)
	m.Name = isStone and "StoneCottage" or (isCabin and "RangerCabin" or "ForestFarmhouse")

	local w = isCabin and 22 or 20
	local d = isCabin and 18 or 16
	local h = 11.2
	local floorTop = 1.6
	local wallTop = floorTop + h
	local wallMat = isStone and Enum.Material.Cobblestone or Enum.Material.WoodPlanks
	local wallCol = isStone and Color3.fromRGB(108, 112, 118) or (isCabin and Color3.fromRGB(82, 54, 34) or Color3.fromRGB(114, 84, 56))
	local roofCol = isStone and Color3.fromRGB(58, 62, 70) or Color3.fromRGB(64, 42, 28)
	local trimCol = Color3.fromRGB(54, 36, 22)

	-- Raised solid stone foundation strictly below Floor underside (ZERO overlapping double floor textures!)
	local found = makeStructPart(m, "Foundation", Vector3.new(w + 0.8, 3.6, d + 0.8), CFrame.new(0, floorTop - 2.22, 0), Color3.fromRGB(74, 76, 80), Enum.Material.Cobblestone, true)
	m.PrimaryPart = found
	m:SetAttribute("FoundationDepth", 2.42)
	makeStructPart(m, "Floor", Vector3.new(w, 0.4, d), CFrame.new(0, floorTop - 0.2, 0), Color3.fromRGB(76, 54, 36), Enum.Material.WoodPlanks, true)

	-- Front porch deck + smooth entry steps (foundation strictly below Porch underside)
	makeStructPart(m, "PorchFoundation", Vector3.new(w, 3.4, 5), CFrame.new(0, floorTop - 2.08, -d * 0.5 - 2.5), Color3.fromRGB(68, 52, 38), Enum.Material.Wood, true)
	makeStructPart(m, "Porch", Vector3.new(w, 0.35, 5), CFrame.new(0, floorTop - 0.18, -d * 0.5 - 2.5), Color3.fromRGB(92, 66, 42), Enum.Material.WoodPlanks, true)
	makeStructPart(m, "PorchStep1", Vector3.new(6.8, 0.8, 2.2), CFrame.new(0, 0.4, -d * 0.5 - 6.1), trimCol, Enum.Material.WoodPlanks, true)
	makeStructPart(m, "PorchStep2", Vector3.new(6.8, 0.8, 1.3), CFrame.new(0, 1.15, -d * 0.5 - 5.4), trimCol, Enum.Material.WoodPlanks, true)
	makeStructPart(m, "PorchPostL", Vector3.new(0.85, h, 0.85), CFrame.new(-w * 0.5 + 0.8, floorTop + h * 0.5, -d * 0.5 - 4.5), roofCol, Enum.Material.Wood, true)
	makeStructPart(m, "PorchPostR", Vector3.new(0.85, h, 0.85), CFrame.new(w * 0.5 - 0.8, floorTop + h * 0.5, -d * 0.5 - 4.5), roofCol, Enum.Material.Wood, true)

	-- Back & Side walls with REAL hollow cut-out see-through windows (no wood blocking glass!)
	makeStructPart(m, "BackWall", Vector3.new(w, h, 1), CFrame.new(0, floorTop + h * 0.5, d * 0.5), wallCol, wallMat, true)
	local fbLeft = makeStructPart(m, "LeftWall", Vector3.new(1, h, d), CFrame.new(-w * 0.5, floorTop + h * 0.5, 0), wallCol, wallMat, true)
	local fbRight = makeStructPart(m, "RightWall", Vector3.new(1, h, d), CFrame.new(w * 0.5, floorTop + h * 0.5, 0), wallCol, wallMat, true)
	local fbCurtCol = isStone and Color3.fromRGB(68, 92, 118) or Color3.fromRGB(128, 56, 46)
	cutWindowOpeningInWall(m, fbLeft, 0, floorTop + 5.6, 3.8, 3.2, trimCol, true, fbCurtCol, 1)
	cutWindowOpeningInWall(m, fbRight, 0, floorTop + 5.6, 3.8, 3.2, trimCol, true, fbCurtCol, -1)

	-- Front wall with framed doorway (5.0 wide x 8.0 tall) + solid FrontHeader + Hinged Door
	local doorW, doorH = 5.0, 8.0
	local sw = (w - doorW) * 0.5
	makeStructPart(m, "FrontLeft", Vector3.new(sw, h, 1), CFrame.new(-(doorW * 0.5 + sw * 0.5), floorTop + h * 0.5, -d * 0.5), wallCol, wallMat, true)
	makeStructPart(m, "FrontRight", Vector3.new(sw, h, 1), CFrame.new(doorW * 0.5 + sw * 0.5, floorTop + h * 0.5, -d * 0.5), wallCol, wallMat, true)
	makeStructPart(m, "FrontHeader", Vector3.new(doorW + 0.4, h - doorH, 1), CFrame.new(0, floorTop + doorH + (h - doorH) * 0.5, -d * 0.5), wallCol, wallMat, true)
	attachHingedDoor(m, doorW, doorH, CFrame.new(0, floorTop + doorH * 0.5, -d * 0.5), Color3.fromRGB(92, 58, 34), trimCol, false)

	-- Sealed Front & Back Triangular Gable Walls + Pitched Roof
	local halfW = w * 0.5
	local pitchRad = math.rad(26)
	local ridgeH = halfW * math.tan(pitchRad)
	for _, zWall in ipairs({ -d * 0.5, d * 0.5 }) do
		makeStructWedge(m, "GableL", Vector3.new(1.0, ridgeH, halfW), CFrame.new(-halfW * 0.5, wallTop + ridgeH * 0.5, zWall) * CFrame.Angles(0, math.rad(90), 0), wallCol, wallMat, true)
		makeStructWedge(m, "GableR", Vector3.new(1.0, ridgeH, halfW), CFrame.new(halfW * 0.5, wallTop + ridgeH * 0.5, zWall) * CFrame.Angles(0, math.rad(-90), 0), wallCol, wallMat, true)
	end
	local overhangX = 2.0
	local slopeLen = (halfW + overhangX) / math.cos(pitchRad)
	local roofLenZ = d + 6.8
	local roofZCenter = -2.2
	local ridgeTopY = wallTop + ridgeH + 0.35
	local dxMid = slopeLen * 0.5 * math.cos(pitchRad)
	local dyMid = slopeLen * 0.5 * math.sin(pitchRad)
	makeStructPart(m, "RoofLeft", Vector3.new(slopeLen, 0.75, roofLenZ), CFrame.new(-dxMid, ridgeTopY - dyMid, roofZCenter) * CFrame.Angles(0, 0, pitchRad), roofCol, Enum.Material.Wood, true)
	makeStructPart(m, "RoofRight", Vector3.new(slopeLen, 0.75, roofLenZ), CFrame.new(dxMid, ridgeTopY - dyMid, roofZCenter) * CFrame.Angles(0, 0, -pitchRad), roofCol, Enum.Material.Wood, true)
	makeStructPart(m, "RoofRidge", Vector3.new(1.1, 0.85, roofLenZ + 0.2), CFrame.new(0, ridgeTopY + 0.15, roofZCenter), trimCol, Enum.Material.Wood, true)

	if isStone then
		makeStructPart(m, "Chimney", Vector3.new(2.6, h + 7.5, 2.6), CFrame.new(w * 0.5 + 0.8, floorTop + (h + 7.5) * 0.5 - 1.0, 2), Color3.fromRGB(82, 86, 92), Enum.Material.Cobblestone, true)
	end

	-- Cozy Detailed Interior Architecture & Furniture (keeping central walkway wide open!)
	local baseInCF = CFrame.new(0, floorTop, 0)
	local curtCol = isStone and Color3.fromRGB(68, 92, 118) or Color3.fromRGB(128, 56, 46)
	-- Interior corner pillars, baseboards, ceiling rafters & curtained interior windows
	for _, cx in ipairs({ -w * 0.5 + 0.62, w * 0.5 - 0.62 }) do
		for _, cz in ipairs({ -d * 0.5 + 0.62, d * 0.5 - 0.62 }) do
			makeStructPart(m, "InCornerBeam", Vector3.new(0.42, h, 0.42), baseInCF * CFrame.new(cx, h * 0.5, cz), trimCol, Enum.Material.Wood, false)
		end
	end
	for rz = -d * 0.5 + 3.0, d * 0.5 - 2.8, 4.0 do
		makeStructPart(m, "CeilingBeam", Vector3.new(w - 1.2, 0.45, 0.42), CFrame.new(0, wallTop - 0.25, rz), trimCol, Enum.Material.Wood, false)
	end
	-- Cozy hearth on back-left, posted bed on back-right, 4-legged dining table + chair on front-left, populated bookcase & braided rug
	addStoneFireplace(m, baseInCF * CFrame.new(-w * 0.5 + 4.0, 0, d * 0.5 - 1.8) * CFrame.Angles(0, math.rad(180), 0), h)
	addCozyBed(m, baseInCF * CFrame.new(w * 0.5 - 3.0, 0, d * 0.5 - 4.0) * CFrame.Angles(0, math.rad(180), 0), isStone and Color3.fromRGB(64, 92, 118) or Color3.fromRGB(122, 52, 46))
	addWoodTableAndChair(m, baseInCF * CFrame.new(-w * 0.5 + 3.0, 0, -2.0), CFrame.new(2.0, 0, 0) * CFrame.Angles(0, math.rad(90), 0))
	addPopulatedBookshelf(m, baseInCF * CFrame.new(w * 0.5 - 3.0, 0, -d * 0.5 + 1.8))
	addFramedWallArt(m, baseInCF * CFrame.new(0.8, 5.6, d * 0.5 - 0.65) * CFrame.Angles(0, math.rad(180), 0), 3.2, 2.2, Color3.fromRGB(82, 114, 96))
	addBraidedRug(m, baseInCF * CFrame.new(0, 0, 0.6), 6.0, 4.8, Color3.fromRGB(102, 48, 38), Color3.fromRGB(148, 102, 66))
	addHangingLanternFixture(m, wallTop, 0, 0, Color3.fromRGB(255, 194, 112), 1.65, 28)
	return m
end

local function buildFallbackTent(styleIdx)
	local m = Instance.new("Model")
	m:SetAttribute("ProceduralEnterable", true)
	local isMil = (styleIdx % 2 == 0)
	m.Name = isMil and "FieldCampTent" or "SurvivorCanvasTent"
	local canvasCol = isMil and Color3.fromRGB(64, 82, 54) or Color3.fromRGB(152, 118, 78)
	local poleCol = Color3.fromRGB(82, 58, 36)
	local floor = makeStructPart(m, "TarpFloor", Vector3.new(10, 0.8, 12), CFrame.new(0, 0.05, 0), Color3.fromRGB(54, 58, 52), Enum.Material.Fabric, true)
	m.PrimaryPart = floor
	m:SetAttribute("FoundationDepth", 0.35)
	makeStructPart(m, "CanvasLeft", Vector3.new(0.35, 8.6, 12.2), CFrame.new(-2.8, 3.9, 0) * CFrame.Angles(0, 0, math.rad(-32)), canvasCol, Enum.Material.Fabric, true)
	makeStructPart(m, "CanvasRight", Vector3.new(0.35, 8.6, 12.2), CFrame.new(2.8, 3.9, 0) * CFrame.Angles(0, 0, math.rad(32)), canvasCol, Enum.Material.Fabric, true)
	makeStructPart(m, "CanvasBack", Vector3.new(9.2, 6.8, 0.35), CFrame.new(0, 3.6, 6), canvasCol, Enum.Material.Fabric, true)
	makeStructPart(m, "RidgePole", Vector3.new(0.35, 0.35, 12.8), CFrame.new(0, 7.35, 0), poleCol, Enum.Material.Wood, false)
	makeStructPart(m, "FrontPole", Vector3.new(0.3, 7.2, 0.3), CFrame.new(0, 3.7, -6.1), poleCol, Enum.Material.Wood, false)
	makeStructPart(m, "BackPole", Vector3.new(0.3, 7.2, 0.3), CFrame.new(0, 3.7, 6.1), poleCol, Enum.Material.Wood, false)
	-- Interior camping furniture & flickering lantern
	makeStructPart(m, "SleepingBag", Vector3.new(2.8, 0.45, 6.2), CFrame.new(-2.2, 0.68, 1.6), Color3.fromRGB(68, 92, 128), Enum.Material.Fabric, false)
	makeStructPart(m, "TentPillow", Vector3.new(2.0, 0.35, 1.1), CFrame.new(-2.2, 1.0, 4.0), Color3.fromRGB(198, 194, 186), Enum.Material.Fabric, false)
	makeStructPart(m, "SupplyCrate", Vector3.new(2.2, 1.8, 2.2), CFrame.new(2.4, 1.35, 3.4), Color3.fromRGB(98, 72, 42), Enum.Material.WoodPlanks, true)
	addFlickerCeilingLight(m, CFrame.new(2.4, 2.65, 3.4), Vector3.new(0.6, 0.8, 0.6), Color3.fromRGB(255, 182, 84), Color3.fromRGB(255, 166, 74), 1.3, 20)
	return m
end

local function buildWatchtower()
	local m = Instance.new("Model")
	m.Name = "ForestWatchtower"
	local woodCol = Color3.fromRGB(92, 62, 38)
	local darkCol = Color3.fromRGB(62, 42, 26)
	local deckY = 22

	local base = makeStructPart(m, "BasePad", Vector3.new(12, 0.8, 12), CFrame.new(0, 0.4, 0), darkCol, Enum.Material.WoodPlanks, true)
	m.PrimaryPart = base
	m:SetAttribute("FoundationDepth", 4.0)
	-- 4 Corner Stilts extending 4 studs underground so tower plants solidly on natural grass without any dirt mound!
	for _, sx in ipairs({ -4.8, 4.8 }) do
		for _, sz in ipairs({ -4.8, 4.8 }) do
			makeStructPart(m, "Post", Vector3.new(1.1, deckY + 13, 1.1), CFrame.new(sx, (deckY + 5) * 0.5, sz), woodCol, Enum.Material.Wood, true)
		end
	end
	makeStructPart(m, "LookoutDeck", Vector3.new(12.4, 0.9, 12.4), CFrame.new(0, deckY, 0), woodCol, Enum.Material.WoodPlanks, true)
	makeStructPart(m, "RailBack", Vector3.new(11.6, 0.6, 0.5), CFrame.new(0, deckY + 3.4, 5.6), darkCol, Enum.Material.Wood, true)
	makeStructPart(m, "RailLeft", Vector3.new(0.5, 0.6, 11.6), CFrame.new(-5.6, deckY + 3.4, 0), darkCol, Enum.Material.Wood, true)
	makeStructPart(m, "RailRight", Vector3.new(0.5, 0.6, 11.6), CFrame.new(5.6, deckY + 3.4, 0), darkCol, Enum.Material.Wood, true)
	makeStructPart(m, "TowerRoof", Vector3.new(13.6, 0.9, 13.6), CFrame.new(0, deckY + 9.2, 0), darkCol, Enum.Material.Wood, true)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "ClimbLadder"
	ladder.Size = Vector3.new(2, deckY + 3, 2)
	ladder.CFrame = CFrame.new(0, (deckY - 1) * 0.5, -5.8)
	ladder.Color = darkCol
	ladder.Material = Enum.Material.Wood
	ladder.Anchored = true
	ladder.Parent = m
	addFlickerCeilingLight(m, CFrame.new(0, deckY + 8.0, 0), Vector3.new(0.9, 1.1, 0.9), Color3.fromRGB(255, 186, 86), Color3.fromRGB(255, 178, 82), 2.0, 36)
	return m
end

local function buildWreckedCar()
	local m = Instance.new("Model")
	m.Name = "AbandonedCar"
	local paint = ({
		Color3.fromRGB(78, 42, 38),
		Color3.fromRGB(48, 62, 54),
		Color3.fromRGB(54, 58, 68),
		Color3.fromRGB(92, 68, 42),
	})[rng:NextInteger(1, 4)]
	local chassis = makeStructPart(m, "Chassis", Vector3.new(6.4, 2.0, 13.2), CFrame.new(0, 1.8, 0), paint, Enum.Material.CorrodedMetal, true)
	m.PrimaryPart = chassis
	makeStructPart(m, "Cabin", Vector3.new(5.8, 2.2, 6.4), CFrame.new(0, 3.7, 0.4), paint, Enum.Material.CorrodedMetal, true)
	makeStructPart(m, "Windshield", Vector3.new(5.2, 1.6, 0.3), CFrame.new(0, 3.6, -2.8) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(36, 44, 48), Enum.Material.Glass, false)
	for _, wx in ipairs({ -3.2, 3.2 }) do
		for _, wz in ipairs({ -4.0, 4.0 }) do
			makeStructPart(m, "Wheel", Vector3.new(1.0, 2.2, 2.2), CFrame.new(wx, 1.1, wz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(24, 24, 26), Enum.Material.Rubber, true, Enum.PartType.Cylinder)
		end
	end
	local tail = makeStructPart(m, "Taillight", Vector3.new(1.1, 0.45, 0.25), CFrame.new(-2.1, 2.2, 6.65), Color3.fromRGB(220, 34, 34), Enum.Material.Neon, false)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(220, 36, 36)
	pl.Brightness = 0.85
	pl.Range = 14
	pl:SetAttribute("BaseBrightness", 0.85)
	pl.Parent = tail
	CollectionService:AddTag(pl, "FlickerLight")
	return m
end

local function placeStructureModelOnTerrain(model, category, minDistFromCenter, maxDistFromCenter, minSpacing)
	-- Use true world-axis AABB so sloped panels NEVER skew footprint or tilt the building!
	local aabbCenter, bboxSize = computeWorldAABB(model)
	local circumR = math.sqrt((bboxSize.X * 0.5) ^ 2 + (bboxSize.Z * 0.5) ^ 2) + 2
	local footprintR = math.clamp(circumR, 8, 76)
	local halfW = math.max(3, bboxSize.X * 0.5)
	local halfD = math.max(3, bboxSize.Z * 0.5)

	-- Sample candidate spots and pick the FLATTEST natural meadow so ground stays level & blended (NO bulging mounds!)
	local bestCandidate = nil
	local validFound = 0
	for _ = 1, 75 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(minDistFromCenter, maxDistFromCenter)
		local sx, sz = math.cos(ang) * dist, math.sin(ang) * dist
		if isClearOfPOIs(sx, sz, footprintR + minSpacing) then
			local gp = sampleGround(sx, sz, false)
			if gp and gp.Y > WATER_Y + 3.5 then
				local avgY, minY, maxY = computeFlushTargetY(gp.X, gp.Z, halfW, halfD)
				local relief = maxY - minY
				validFound += 1
				if (not bestCandidate) or relief < bestCandidate.relief then
					bestCandidate = { gp = gp, avgY = avgY, minY = minY, relief = relief }
				end
				if relief <= 1.25 or validFound >= 14 then
					break
				end
			end
		end
	end

	if bestCandidate then
		local gp = bestCandidate.gp
		local yaw = rng:NextNumber(0, math.pi * 2)
		local padY

		if category == "Houses" or category == "Hospitals" then
			-- Smooth grass-blended rectangular pad strictly under building footprint, then inset Ground strictly below padY so NO grass or dirt mound pokes indoors!
			padY = levelTerrainBox(gp.X, bestCandidate.avgY, gp.Z, halfW + 1.4, halfD + 1.4, yaw, 16, bboxSize.Y + 10, Enum.Material.LeafyGrass)
			pcall(function()
				terrain:FillBlock(CFrame.new(gp.X, padY - 2.0, gp.Z) * CFrame.Angles(0, yaw, 0), Vector3.new(math.max(4, bboxSize.X - 1.6), 3.4, math.max(4, bboxSize.Z - 1.6)), Enum.Material.Ground)
			end)
		elseif category == "Tents" then
			-- Flush, natural green forest floor strictly under tent tarp (ZERO dirt hill!)
			padY = levelTerrainBox(gp.X, bestCandidate.avgY, gp.Z, halfW + 0.5, halfD + 0.5, yaw, 10, bboxSize.Y + 4, Enum.Material.LeafyGrass)
		else
			-- Cars & Watchtowers sit directly on natural grass with ZERO terrain carving!
			padY = bestCandidate.minY
		end

		-- Pure upright Y-only rotation relative to world AABB center (GUARANTEED 0° pitch & 0° roll!)
		local pivot = model:GetPivot()
		local uprightRefCF = CFrame.new(aabbCenter)
		local localPivotOffset = uprightRefCF:ToObjectSpace(pivot)
		local foundDepth = model:GetAttribute("FoundationDepth") or 0
		local sinkDepth = foundDepth
		if foundDepth == 0 then
			local trueTrim = model:GetAttribute("TrueFloorTrim")
			if trueTrim ~= nil then
				sinkDepth = trueTrim + (category == "Tents" and 0.22 or 0.14)
			elseif category == "Houses" or category == "Hospitals" or category == "Tents" then
				sinkDepth = 0.14
			else
				sinkDepth = 0.18
			end
		end

		local targetCenterY = padY + (bboxSize.Y * 0.5) - sinkDepth
		local targetUprightCF = CFrame.new(gp.X, targetCenterY, gp.Z) * CFrame.Angles(0, yaw, 0)
		model:PivotTo(targetUprightCF * localPivotOffset)
		model.Parent = customStructuresFolder

		local finalPos = Vector3.new(gp.X, padY, gp.Z)
		table.insert(poiProtected, { x = finalPos.X, z = finalPos.Z, r = footprintR + 8 })
		spawnGroundMist(finalPos, math.clamp(footprintR * 1.35, 24, 52), 3.4)
		if category ~= "Cars" then
			local lanternPos = sampleGround(finalPos.X + math.cos(yaw) * (footprintR + 4), finalPos.Z + math.sin(yaw) * (footprintR + 4), true)
			if lanternPos then
				local lCol = (category == "Hospitals") and Color3.fromRGB(162, 232, 255) or Color3.fromRGB(255, 168, 76)
				makeFlickerLantern(lanternPos, lCol, 1.7, 32, "FlickerLight")
			end
		end
		if category == "Hospitals" then
			table.insert(hospitalAnchors, { pos = finalPos, r = footprintR })
		end
		return true
	end

	model:Destroy()
	return false
end

local function placeRandomStructures(category, idPool, targetCount, minDistFromCenter, maxDistFromCenter, minSpacing, fallbackBuilder)
	local shuffled = shuffleCopy(idPool)
	local placed = 0
	for _, assetId in ipairs(shuffled) do
		if placed >= targetCount then
			break
		end
		local model = loadCustomAsset(category, assetId)
		if model then
			if not ensureEnterableStructure(model, category) then
				model:Destroy()
			elseif placeStructureModelOnTerrain(model, category, minDistFromCenter, maxDistFromCenter, minSpacing) then
				placed += 1
			end
		end
	end
	-- Fill any remaining slots with rich enterable procedural horror structures so map ALWAYS has Houses, Tents & Hospital!
	local idx = 1
	while placed < targetCount and fallbackBuilder do
		local fb = fallbackBuilder(idx)
		idx += 1
		if fb and ensureEnterableStructure(fb, category) and placeStructureModelOnTerrain(fb, category, minDistFromCenter, maxDistFromCenter, minSpacing) then
			placed += 1
		else
			if fb then fb:Destroy() end
			break
		end
	end
end

-- Spawn a RANDOM SUBSET per match (never all in one map!): 1 Hospital, 4 Houses, 4 Tents, 2 Watchtowers, 4 Wrecked Cars
loadingStatusVal.Value = "Building structures & landmarks..."
loadingProgressVal.Value = 0.44
placeRandomStructures("Hospitals", HOSPITAL_MODEL_IDS, 1, 260, PLAYABLE_RADIUS - 260, 45, buildFallbackHospital)
placeRandomStructures("Houses", HOUSE_MODEL_IDS, 4, 180, PLAYABLE_RADIUS - 200, 32, buildFallbackHouse)
placeRandomStructures("Tents", TENT_MODEL_IDS, 4, 150, PLAYABLE_RADIUS - 180, 22, buildFallbackTent)
for _ = 1, 2 do
	placeStructureModelOnTerrain(buildWatchtower(), "Watchtowers", 220, PLAYABLE_RADIUS - 240, 26)
end
for _ = 1, 4 do
	placeStructureModelOnTerrain(buildWreckedCar(), "Cars", 130, PLAYABLE_RADIUS - 180, 14)
end

-- Preload Custom Tree Templates (blended dark bark, lush foliage, ZERO invisible collision boxes blocking movement!)
local pineTemplates = {}
local backupTreeTemplates = {}
for _, treeId in ipairs(TREE_MODEL_IDS) do
	local tm = loadCustomAsset("Trees", treeId)
	if tm then
		local _, sz = computeWorldAABB(tm)
		if sz.Y >= 2 and sz.Y <= 260 then
			local baseParts = {}
			local hasNonPineName = false
			local hasPineName = false
			for _, d in ipairs(tm:GetDescendants()) do
				if d.Name ~= "UprightRoot" then
					local lowName = string.lower(d.Name)
					if string.find(lowName, "pine") or string.find(lowName, "spruce") or string.find(lowName, "fir") or string.find(lowName, "conifer") or string.find(lowName, "evergreen") then
						hasPineName = true
					end
					if string.find(lowName, "oak") or string.find(lowName, "bush") or string.find(lowName, "shrub") or string.find(lowName, "birch") or string.find(lowName, "maple") or string.find(lowName, "palm") or string.find(lowName, "willow") or string.find(lowName, "dead") then
						hasNonPineName = true
					end
					if d:IsA("BasePart") then
						table.insert(baseParts, d)
					end
				end
			end
			local multiPart = (#baseParts >= 2)

			-- Bake any non-zero SpecialMesh.Offset directly into Part.CFrame so visible mesh & physical AABB/trunk match 100%!
			for _, d in ipairs(baseParts) do
				local sm = d:FindFirstChildOfClass("SpecialMesh")
				if sm and sm.Offset.Magnitude > 0.05 then
					d.CFrame = d.CFrame * CFrame.new(sm.Offset)
					sm.Offset = Vector3.zero
				end
			end
			_, sz = computeWorldAABB(tm)

			local trunkParts = {}
			local compactTrunkPart = nil
			for _, d in ipairs(baseParts) do
				local low = string.lower(d.Name)
				local isNamedTrunk = string.find(low, "trunk") ~= nil
					or string.find(low, "bark") ~= nil
					or string.find(low, "wood") ~= nil
					or string.find(low, "log") ~= nil
					or string.find(low, "stem") ~= nil
					or string.find(low, "stump") ~= nil
				local isNamedFoliage = string.find(low, "leaf") ~= nil
					or string.find(low, "leaves") ~= nil
					or string.find(low, "branch") ~= nil
					or string.find(low, "foliage") ~= nil
					or string.find(low, "needle") ~= nil
					or string.find(low, "pine") ~= nil
					or string.find(low, "canopy") ~= nil
					or string.find(low, "crown") ~= nil
				local hasDecal = d:FindFirstChildOfClass("Decal") ~= nil
				local looksLikeTrunk = isNamedTrunk
					or (multiPart and (not isNamedFoliage) and (not hasDecal) and d.Transparency <= 0.05 and d.Size.Y > math.max(d.Size.X, d.Size.Z) * 1.25)
				if looksLikeTrunk then
					table.insert(trunkParts, d)
					if (not d:IsA("MeshPart")) and math.max(d.Size.X, d.Size.Z) <= 10 and d.Size.Y >= 8 then
						compactTrunkPart = d
					end
				end
				local isFoliage = (not looksLikeTrunk) and (
					isNamedFoliage
					or d.Transparency > 0.05
					or hasDecal
					or d:FindFirstChildOfClass("Texture") ~= nil
					or d:FindFirstChildOfClass("SurfaceAppearance") ~= nil
				)

				-- GUARANTEE players can walk smoothly past/through EVERY tree type (ZERO invisible MeshPart/foliage collision walls!)
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = looksLikeTrunk
				d.Reflectance = 0
				d.CastShadow = true

				if looksLikeTrunk then
					-- Tone down overly bright/pale bark so trunks blend naturally into the shadowed canopy
					d.Color = d.Color:Lerp(Color3.fromRGB(48, 36, 26), 0.78)
					if d.Material == Enum.Material.SmoothPlastic or d.Material == Enum.Material.Plastic then
						d.Material = Enum.Material.Wood
					end
					local tintedSurface = false
					for _, child in ipairs(d:GetChildren()) do
						if child:IsA("Decal") or child:IsA("Texture") then
							child.Color3 = Color3.fromRGB(88, 72, 58)
							tintedSurface = true
						elseif child:IsA("SurfaceAppearance") then
							pcall(function()
								child.Color = Color3.fromRGB(78, 62, 48)
							end)
							tintedSurface = true
						elseif child:IsA("SpecialMesh") then
							child.VertexColor = Vector3.new(0.38, 0.31, 0.25)
							tintedSurface = true
						end
					end
					if multiPart and (not tintedSurface) and d:IsA("MeshPart") and d.TextureID ~= "" then
						local okSa, newSa = pcall(function()
							return AssetService:CreateSurfaceAppearanceAsync({ ColorMap = d.TextureContent })
						end)
						if okSa and newSa then
							pcall(function()
								newSa.Color = Color3.fromRGB(78, 62, 48)
								newSa.Parent = d
							end)
						else
							pcall(function()
								d.TextureID = ""
							end)
							d.Material = Enum.Material.Wood
							d.Color = Color3.fromRGB(54, 41, 30)
						end
					end
				elseif isFoliage then
					d.Color = d.Color:Lerp(Color3.fromRGB(24, 48, 26), 0.40)
					if d.Transparency > 0.04 and d.Transparency < 0.85 then
						d.Transparency = 0.02
					end
					if d:IsA("MeshPart") then
						pcall(function()
							d.DoubleSided = true
						end)
					end
					for _, child in ipairs(d:GetChildren()) do
						if child:IsA("Decal") or child:IsA("Texture") then
							child.Transparency = 0
							child.Color3 = Color3.fromRGB(162, 200, 156)
						elseif child:IsA("SurfaceAppearance") then
							pcall(function()
								child.Color = Color3.fromRGB(162, 200, 156)
							end)
						elseif child:IsA("SpecialMesh") then
							child.VertexColor = Vector3.new(0.66, 0.84, 0.64)
						end
					end
				end
			end

			-- Measure exact ground-level trunk XZ center & trunk diameter once per tree template so solid TrunkCollider fits the REAL visible trunk!
			local trunkOffX, trunkOffZ, trunkDia = 0, 0, 3.4
			do
				local prevP = tm.Parent
				local savedPiv = tm:GetPivot()
				tm:PivotTo(CFrame.new(0, 3600, 0))
				tm.Parent = workspace
				local tc, tsz, tmin = computeWorldAABB(tm)

				if compactTrunkPart then
					-- Direct exact measurement for Part trunks (e.g. SpecialMesh trees whose offset was just baked!)
					local sm = compactTrunkPart:FindFirstChildOfClass("SpecialMesh")
					local scXZ = sm and math.max(sm.Scale.X, sm.Scale.Z) or 1.0
					trunkOffX = compactTrunkPart.Position.X - tc.X
					trunkOffZ = compactTrunkPart.Position.Z - tc.Z
					trunkDia = math.clamp(math.max(compactTrunkPart.Size.X, compactTrunkPart.Size.Z) * scXZ * 0.94, 2.4, 6.4)
				else
					-- Fine 25x25 upward raycast STRICTLY on trunk parts (ignoring Leaves!) keeping only lowest ground-contact stump hits!
					local queryTargets = (#trunkParts > 0) and trunkParts or baseParts
					local savedQ = {}
					for _, d in ipairs(baseParts) do
						savedQ[d] = d.CanQuery
						d.CanQuery = false
					end
					for _, d in ipairs(queryTargets) do
						d.CanQuery = true
					end
					local trp = RaycastParams.new()
					trp.FilterType = Enum.RaycastFilterType.Include
					trp.FilterDescendantsInstances = queryTargets
					local hits = {}
					local minHitY = math.huge
					local gridN = 25
					for ix = 0, gridN - 1 do
						local rx = tmin.X + ((ix + 0.5) / gridN) * tsz.X
						for iz = 0, gridN - 1 do
							local rz = tmin.Z + ((iz + 0.5) / gridN) * tsz.Z
							local res = workspace:Raycast(Vector3.new(rx, tmin.Y - 3, rz), Vector3.new(0, tsz.Y + 6, 0), trp)
							if res then
								table.insert(hits, res.Position)
								if res.Position.Y < minHitY then
									minHitY = res.Position.Y
								end
							end
						end
					end
					for d, pq in pairs(savedQ) do
						d.CanQuery = pq
					end
					if #hits >= 1 then
						local sumX, sumZ, cnt = 0, 0, 0
						local minHX, maxHX, minHZ, maxHZ = math.huge, -math.huge, math.huge, -math.huge
						local baseBandY = minHitY + 1.35
						for _, hp in ipairs(hits) do
							if hp.Y <= baseBandY then
								sumX += hp.X
								sumZ += hp.Z
								cnt += 1
								if hp.X < minHX then minHX = hp.X end
								if hp.X > maxHX then maxHX = hp.X end
								if hp.Z < minHZ then minHZ = hp.Z end
								if hp.Z > maxHZ then maxHZ = hp.Z end
							end
						end
						if cnt >= 1 then
							trunkOffX = (sumX / cnt) - tc.X
							trunkOffZ = (sumZ / cnt) - tc.Z
							local estSpan = ((maxHX - minHX) + (maxHZ - minHZ)) * 0.5
							trunkDia = math.clamp(math.max(estSpan * 0.92, 3.2), 2.8, 6.4)
						end
					end
				end

				tm.Parent = prevP
				tm:PivotTo(savedPiv)
			end

			local aspect = sz.Y / math.max(1, math.max(sz.X, sz.Z))
			local isConicalPine = hasPineName or ((not hasNonPineName) and aspect >= 1.24)
			local entry = { model = tm, height = sz.Y, trunkOffX = trunkOffX, trunkOffZ = trunkOffZ, trunkDia = trunkDia }
			if isConicalPine then
				table.insert(pineTemplates, entry)
			else
				table.insert(backupTreeTemplates, entry)
			end
		else
			tm:Destroy()
		end
	end
end

local customTreeTemplates = (#pineTemplates > 0) and pineTemplates or backupTreeTemplates
if #pineTemplates > 0 then
	for _, b in ipairs(backupTreeTemplates) do
		b.model:Destroy()
	end
end

-- =========================================================================
-- 3. POPULATE PINE FOREST & RESOURCES
-- =========================================================================

local natureFolder = Instance.new("Folder")
natureFolder.Name = "ProceduralNature"
natureFolder.Parent = workspace

local treesFolder = Instance.new("Folder")
treesFolder.Name = "Trees"
treesFolder.Parent = natureFolder

local rocksFolder = Instance.new("Folder")
rocksFolder.Name = "Rocks"
rocksFolder.Parent = natureFolder

local sticksFolder = Instance.new("Folder")
sticksFolder.Name = "Sticks"
sticksFolder.Parent = natureFolder

local smallRocksFolder = Instance.new("Folder")
smallRocksFolder.Name = "SmallRocks"
smallRocksFolder.Parent = natureFolder

local bushesFolder = Instance.new("Folder")
bushesFolder.Name = "BerryBushes"
bushesFolder.Parent = natureFolder

-- 14 Abandoned Campsites (placed BEFORE trees so camps have a clean non-green dirt clearing, cold burnt wood campfire & deserted gear!)
local campCount = 0
for _ = 1, 110 do
	if campCount >= 14 then
		break
	end
	local cx, cz = randomPointInCircle(PLAYABLE_RADIUS - 110)
	if isClearOfPOIs(cx, cz, 14) then
		local pos = sampleGround(cx, cz, false)
		if pos and pos.Y > WATER_Y + 3 then
			local camp = Instance.new("Model")
			camp.Name = "AbandonedCamp"

			-- Paint non-green trampled dirt clearing (radius ~9.5 studs) + build cold burnt-log firepit (ZERO red neon ball!)
			local firePit, campY = buildExtinguishedCampfire(camp, pos, 9.2)
			camp.PrimaryPart = firePit.PrimaryPart

			local baseYaw = rng:NextNumber(0, math.pi * 2)
			local function placeCampProp(offX, offZ, yLift, size, col, mat, shape, extraRot, collide)
				local rx = pos.X + offX * math.cos(baseYaw) - offZ * math.sin(baseYaw)
				local rz = pos.Z + offX * math.sin(baseYaw) + offZ * math.cos(baseYaw)
				local gp = sampleGround(rx, rz, true)
				local py = (gp and gp.Y or campY) + yLift
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = (collide ~= false)
				if shape then
					p.Shape = shape
				end
				p.Material = mat
				p.Color = col
				p.Size = size
				p.CFrame = CFrame.new(rx, py, rz) * CFrame.Angles(0, baseYaw, 0) * (extraRot or CFrame.new())
				p.Parent = camp
				return p
			end

			-- 1. Primary weathered sitting log beside the dead firepit
			local log1 = placeCampProp(4.9, 0.8, 0.56, Vector3.new(5.4, 1.25, 1.25), Color3.fromRGB(68, 46, 30), Enum.Material.Wood, Enum.PartType.Cylinder, CFrame.Angles(0, math.rad(78), 0), true)
			log1.Name = "LogSeat"

			-- 2. Second smaller weathered chopping stump / seat across the pit
			local stump = placeCampProp(-3.8, -3.2, 0.65, Vector3.new(1.5, 1.65, 1.65), Color3.fromRGB(76, 54, 34), Enum.Material.Wood, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)), true)
			stump.Name = "CampStump"

			-- 3. Abandoned unrolled sleeping mat + crooked faded pillow (someone stayed here & left in a hurry!)
			local matCol = (campCount % 2 == 0) and Color3.fromRGB(62, 76, 88) or Color3.fromRGB(78, 72, 54)
			local sleepMat = placeCampProp(-4.6, 3.6, 0.14, Vector3.new(2.5, 0.24, 5.4), matCol, Enum.Material.Fabric, nil, CFrame.Angles(0, math.rad(28), 0), false)
			sleepMat.Name = "AbandonedBedroll"
			local pillow = placeCampProp(-5.6, 1.8, 0.34, Vector3.new(1.6, 0.32, 0.95), Color3.fromRGB(168, 162, 150), Enum.Material.Fabric, nil, CFrame.Angles(0, math.rad(16), math.rad(6)), false)
			pillow.Name = "AbandonedPillow"

			-- 4. Knocked-over wooden supply crate & abandoned backpack
			local crate = placeCampProp(1.8, -5.2, 0.95, Vector3.new(2.3, 1.9, 2.3), Color3.fromRGB(92, 64, 38), Enum.Material.WoodPlanks, nil, CFrame.Angles(math.rad(14), math.rad(32), math.rad(18)), true)
			crate.Name = "AbandonedCrate"
			local pack = placeCampProp(-1.2, 5.2, 0.42, Vector3.new(1.5, 0.72, 1.9), Color3.fromRGB(64, 72, 52), Enum.Material.Fabric, nil, CFrame.Angles(math.rad(8), math.rad(-42), math.rad(12)), false)
			pack.Name = "AbandonedBackpack"

			-- 5. Dead / extinguished camp lantern tipped on its side (NO light, dark glass — deserted!)
			local deadLantern = placeCampProp(3.4, 3.2, 0.26, Vector3.new(0.85, 0.56, 0.56), Color3.fromRGB(48, 52, 56), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.Angles(0, math.rad(40), 0), false)
			deadLantern.Name = "DeadLantern"

			-- 6. Leftover split firewood pile & scattered empty tin cans
			for wIdx = 0, 2 do
				local fw = placeCampProp(4.6 + (wIdx - 1) * 0.38, -2.8, 0.18 + (wIdx == 1 and 0.22 or 0), Vector3.new(2.1, 0.34, 0.34), Color3.fromRGB(82, 56, 36), Enum.Material.Wood, Enum.PartType.Cylinder, CFrame.Angles(0, math.rad(12 + wIdx * 5), 0), false)
				fw.Name = "LeftoverFirewood_" .. wIdx
			end
			for cIdx = 1, 2 do
				local can = placeCampProp(2.5 + cIdx * 0.9, -2.2 + cIdx * 0.4, 0.18, Vector3.new(0.46, 0.34, 0.34), Color3.fromRGB(118, 120, 124), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder, CFrame.Angles(0, rng:NextNumber(0, 6), (cIdx == 1) and math.rad(90) or 0), false)
				can.Name = "EmptyCan_" .. cIdx
			end

			camp.Parent = horrorPropsFolder
			table.insert(poiProtected, { x = pos.X, z = pos.Z, r = 11.5 })
			campCount += 1
		end
	end
end

-- 960 Dense Interior Trees + 780 Towering Perimeter Mountain Trees (covering the entire map-edge mountains!)
loadingStatusVal.Value = "Planting dense forest..."
loadingProgressVal.Value = 0.68
local PYRAMID_QUADS = {
	{ off = Vector3.new(-0.5, 0,  0.5), yaw = 0 },
	{ off = Vector3.new( 0.5, 0,  0.5), yaw = math.pi * 0.5 },
	{ off = Vector3.new( 0.5, 0, -0.5), yaw = math.pi },
	{ off = Vector3.new(-0.5, 0, -0.5), yaw = math.pi * 1.5 },
}

local function spawnSingleForestTree(groundPos, minH, maxH, sinkDepth, isBackdropRim)
	local model
	if #customTreeTemplates > 0 then
		local tpl = customTreeTemplates[rng:NextInteger(1, #customTreeTemplates)]
		model = tpl.model:Clone()
		model.Name = isBackdropRim and "RimMountainTree" or "PineTree"
		local targetH = rng:NextNumber(minH, maxH)
		local scaleFactor = math.clamp(targetH / math.max(1, tpl.height), 0.35, 3.8)
		pcall(function()
			model:ScaleTo(scaleFactor)
		end)
		local aabbCenter, bboxSize = computeWorldAABB(model)
		local pivot = model:GetPivot()
		local uprightRefCF = CFrame.new(aabbCenter)
		local localPivotOffset = uprightRefCF:ToObjectSpace(pivot)
		local treeYaw = rng:NextNumber(0, math.pi * 2)
		local targetCenterY = groundPos.Y + (bboxSize.Y * 0.5) - sinkDepth
		local targetUprightCF = CFrame.new(groundPos.X, targetCenterY, groundPos.Z) * CFrame.Angles(0, treeYaw, 0)
		model:PivotTo(targetUprightCF * localPivotOffset)
		if isBackdropRim then
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
					d.CastShadow = false
				end
			end
		else
			-- Solid vertical Trunk Collider & Chop Hitbox aligned cleanly to the REAL trunk center (solid trunk, zero invisible leaf walls!)
			local offX = (tpl.trunkOffX or 0) * scaleFactor
			local offZ = (tpl.trunkOffZ or 0) * scaleFactor
			local rotOff = CFrame.Angles(0, treeYaw, 0):VectorToWorldSpace(Vector3.new(offX, 0, offZ))
			local trunkX = groundPos.X + rotOff.X
			local trunkZ = groundPos.Z + rotOff.Z
			local dia = math.clamp((tpl.trunkDia or 3.4) * scaleFactor, 2.8, 6.8)

			local chopHitbox = Instance.new("Part")
			chopHitbox.Name = "ChopHitbox"
			chopHitbox.Shape = Enum.PartType.Cylinder
			chopHitbox.Size = Vector3.new(18, dia, dia)
			chopHitbox.CFrame = CFrame.new(trunkX, groundPos.Y + 7.5, trunkZ) * CFrame.Angles(0, 0, math.rad(90))
			chopHitbox.Transparency = 1
			chopHitbox.Anchored = true
			chopHitbox.CanCollide = true
			chopHitbox.CanTouch = false
			chopHitbox.CanQuery = true
			chopHitbox.CastShadow = false
			chopHitbox.Parent = model
		end
	else
		-- Seamless 6-Tier Conifer Spruce/Pine Tree using CornerWedgePart pyramids (razor-sharp tip, zero boxy pole!)
		local h = rng:NextNumber(minH, maxH)
		local leanX = rng:NextNumber(-0.035, 0.035)
		local leanZ = rng:NextNumber(-0.035, 0.035)
		model = Instance.new("Model")
		model.Name = isBackdropRim and "RimMountainTree" or "PineTree"

		local barkCol = Color3.fromRGB(rng:NextInteger(50, 66), rng:NextInteger(35, 47), rng:NextInteger(24, 34))
		local trunkH = h * 0.56
		local trunkD = math.max(1.7, h * 0.058)
		local baseCF = CFrame.new(groundPos.X, groundPos.Y - sinkDepth, groundPos.Z) * CFrame.Angles(leanX, rng:NextNumber(0, math.pi * 2), leanZ)

		local trunk = Instance.new("Part")
		trunk.Name = "Trunk"
		trunk.Shape = Enum.PartType.Cylinder
		trunk.Anchored = true
		trunk.CanCollide = not isBackdropRim
		trunk.CanQuery = not isBackdropRim
		trunk.CanTouch = false
		trunk.CastShadow = not isBackdropRim
		trunk.Material = Enum.Material.Wood
		trunk.Color = barkCol
		trunk.Size = Vector3.new(trunkH, trunkD, trunkD)
		trunk.CFrame = baseCF * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90))
		trunk.Parent = model
		model.PrimaryPart = trunk

		local baseR = rng:NextInteger(14, 24)
		local baseG = rng:NextInteger(38, 56)
		local baseB = rng:NextInteger(20, 30)
		local numTiers = isBackdropRim and 4 or 6
		for t = 0, numTiers - 1 do
			local frac = t / math.max(1, numTiers - 1)
			local baseY = h * (0.16 + frac * 0.58)
			local tierH = h * (0.31 - frac * 0.03)
			local centerY = baseY + tierH * 0.5
			local halfW = h * (0.25 * ((1 - frac * 0.72) ^ 1.05))
			local tierYaw = (t % 2) * (math.pi * 0.25) + t * 0.16
			local tierCF = baseCF * CFrame.new(0, centerY, 0) * CFrame.Angles(0, tierYaw, 0)
			local col = Color3.fromRGB(
				math.clamp(baseR + math.floor(frac * 12), 12, 54),
				math.clamp(baseG + math.floor(frac * 18), 32, 88),
				math.clamp(baseB + math.floor(frac * 9), 16, 46)
			)
			for k = 1, 4 do
				local q = PYRAMID_QUADS[k]
				local cw = Instance.new("CornerWedgePart")
				cw.Name = ("PineTier_%d_%d"):format(t, k)
				cw.Anchored = true
				cw.CanCollide = false
				cw.CanQuery = false
				cw.CanTouch = false
				cw.CastShadow = not isBackdropRim
				cw.Material = Enum.Material.Grass
				cw.Color = col
				cw.Size = Vector3.new(halfW, tierH, halfW)
				cw.CFrame = tierCF * CFrame.new(q.off * halfW) * CFrame.Angles(0, q.yaw, 0)
				cw.Parent = model
			end
		end
	end

	model.Parent = treesFolder
	if not isBackdropRim then
		CollectionService:AddTag(model, "Tree")
	end
	return model
end

local treeCount = 0
for _ = 1, 2800 do
	if treeCount >= 960 then
		break
	end
	local tx, tz = randomPointInCircle(PLAYABLE_RADIUS - 30)
	if isClearOfPOIs(tx, tz, 8) then
		local groundPos, norm = sampleGround(tx, tz, true)
		if groundPos and groundPos.Y > WATER_Y + 2 and norm and norm.Y >= 0.64 then
			spawnSingleForestTree(groundPos, 30, 50, 2.8, false)
			treeCount += 1
			if treeCount % 50 == 0 then
				task.wait()
			end
		end
	end
end

-- Dense 360° Mountain-Rim Forest Wall (blankets outer border & mountain slopes so bare mountains are completely covered!)
local rimTreeCount = 0
local RIM_RINGS = {
	{ rMin = PLAYABLE_RADIUS - 115, rMax = PLAYABLE_RADIUS - 25, count = 210, minH = 38, maxH = 58, backdrop = false },
	{ rMin = PLAYABLE_RADIUS - 20,  rMax = PLAYABLE_RADIUS + 75, count = 290, minH = 44, maxH = 68, backdrop = true },
	{ rMin = PLAYABLE_RADIUS + 70,  rMax = WORLD_RADIUS - 35,    count = 300, minH = 48, maxH = 74, backdrop = true },
}
for _, ring in ipairs(RIM_RINGS) do
	for i = 1, ring.count do
		local baseAng = ((i - 0.5) / ring.count) * math.pi * 2 + rng:NextNumber(-0.025, 0.025)
		local r = rng:NextNumber(ring.rMin, ring.rMax)
		local tx, tz = math.cos(baseAng) * r, math.sin(baseAng) * r
		-- Leave HighwayExit corridor (0, -1380) accessible
		local distHighway = math.sqrt(tx * tx + (tz + 1380) ^ 2)
		if distHighway > 42 and isClearOfPOIs(tx, tz, 8) then
			local groundPos = sampleGround(tx, tz, true)
			if groundPos and groundPos.Y > WATER_Y + 1 then
				spawnSingleForestTree(groundPos, ring.minH, ring.maxH, 5.2, ring.backdrop)
				rimTreeCount += 1
				if rimTreeCount % 50 == 0 then
					task.wait()
				end
			end
		end
	end
end

-- Thick 360° Perimeter Fog Bank Wall along the outer treeline & mountain slopes (blocks view toward the mountains!)
local function spawnMountainFogWall(pos, sizeXZ, sizeRangeMin, sizeRangeMax, rate)
	local pad = Instance.new("Part")
	pad.Name = "PerimeterFogBank"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Size = Vector3.new(sizeXZ, 8, sizeXZ)
	pad.CFrame = CFrame.new(pos.X, pos.Y + 6, pos.Z)
	pad.Parent = horrorPropsFolder

	local mist = Instance.new("ParticleEmitter")
	mist.Name = "MountainFog"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(172, 184, 182), Color3.fromRGB(118, 130, 134))
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 0.36),
		NumberSequenceKeypoint.new(0.75, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeRangeMin),
		NumberSequenceKeypoint.new(0.5, (sizeRangeMin + sizeRangeMax) * 0.5),
		NumberSequenceKeypoint.new(1, sizeRangeMax),
	})
	mist.Lifetime = NumberRange.new(8, 14)
	mist.Rate = rate
	mist.Speed = NumberRange.new(0.8, 2.4)
	mist.SpreadAngle = Vector2.new(90, 65)
	mist.RotSpeed = NumberRange.new(-6, 6)
	mist.Rotation = NumberRange.new(0, 360)
	mist.LightEmission = 0.04
	mist.LightInfluence = 0.9
	mist.Parent = pad
end

for fi = 1, 56 do
	local ang = (fi / 56) * math.pi * 2
	-- Inner treeline mist ring
	local r1 = PLAYABLE_RADIUS - 42
	local fx1, fz1 = math.cos(ang) * r1, math.sin(ang) * r1
	if math.sqrt(fx1 * fx1 + (fz1 + 1380) ^ 2) > 46 then
		local gp1 = sampleGround(fx1, fz1, true)
		if gp1 then
			spawnMountainFogWall(gp1, 64, 34, 62, 4.2)
		end
	end
	-- Mid-mountain high fog curtain ring
	if fi % 2 == 0 then
		local r2 = PLAYABLE_RADIUS + 85
		local fx2, fz2 = math.cos(ang) * r2, math.sin(ang) * r2
		local gp2 = sampleGround(fx2, fz2, true)
		if gp2 then
			spawnMountainFogWall(gp2 + Vector3.new(0, 18, 0), 82, 48, 86, 3.8)
		end
	end
end

-- 150 Large Mineable Boulders (organic multi-lobe rounded woodland rock clusters, ZERO boxy cubes!)
local rockCount = 0
for _ = 1, 520 do
	if rockCount >= 150 then
		break
	end
	local rx, rz = randomPointInCircle(PLAYABLE_RADIUS - 40)
	if isClearOfPOIs(rx, rz, 6) then
		local pos = sampleGround(rx, rz, false)
		if pos and pos.Y > WATER_Y + 1 then
			local s = rng:NextNumber(3.8, 6.8)
			local yaw = rng:NextNumber(0, 6.28)
			local bCol1 = Color3.fromRGB(rng:NextInteger(64, 84), rng:NextInteger(68, 88), rng:NextInteger(74, 94))
			local bCol2 = Color3.fromRGB(rng:NextInteger(54, 72), rng:NextInteger(58, 76), rng:NextInteger(64, 82))
			local boulder = Instance.new("Model")
			boulder.Name = "Boulder"
			local baseCF = CFrame.new(pos.X, pos.Y + s * 0.28, pos.Z) * CFrame.Angles(0, yaw, 0)
			local main = addGroundPiece(boulder, "RockMain", Vector3.new(s * 1.25, s * 0.82, s * 1.05), baseCF, bCol1, Enum.Material.Slate, nil, true)
			main.CanCollide = true
			local l1 = addGroundPiece(boulder, "RockLobe1", Vector3.new(s * 0.85, s * 0.65, s * 0.78), baseCF * CFrame.new(s * 0.38, -s * 0.08, -s * 0.22) * CFrame.Angles(0.2, 0.7, 0.15), bCol2, Enum.Material.Rock, nil, true)
			l1.CanCollide = true
			local l2 = addGroundPiece(boulder, "RockLobe2", Vector3.new(s * 0.72, s * 0.56, s * 0.68), baseCF * CFrame.new(-s * 0.34, -s * 0.10, s * 0.24) * CFrame.Angles(-0.18, 0.4, 0.2), bCol1, Enum.Material.Slate, nil, true)
			l2.CanCollide = true
			boulder.PrimaryPart = main
			boulder.Parent = rocksFolder
			CollectionService:AddTag(boulder, "Rock")
			rockCount += 1
		end
	end
end
task.wait()

-- 620 Random Sticks (forked wooden branch matching held Wood Tool — 1-tap E -> +1-3 Wood, random respawn!)
local stickCount = 0
for _ = 1, 1600 do
	if stickCount >= 620 then
		break
	end
	local sx, sz = randomPointInCircle(PLAYABLE_RADIUS - 40)
	local pos = sampleGround(sx, sz, false)
	if pos and pos.Y > WATER_Y + 1.5 then
		local stick = buildGroundStickModel(pos, rng:NextNumber(0, 6.28), rng:NextNumber(1.3, 1.65))
		stick.Parent = sticksFolder
		CollectionService:AddTag(stick, "Stick")
		stickCount += 1
		if stickCount % 80 == 0 then
			task.wait()
		end
	end
end

-- 480 Random Small Stones (organic 3-lobe rounded stone cluster matching held Stone Tool — 1-tap E -> +1-3 Stone!)
local smallCount = 0
for _ = 1, 1300 do
	if smallCount >= 480 then
		break
	end
	local rx, rz = randomPointInCircle(PLAYABLE_RADIUS - 40)
	local pos = sampleGround(rx, rz, false)
	if pos and pos.Y > WATER_Y + 1 then
		local pebble = buildGroundStoneModel(pos, rng:NextNumber(0, 6.28), rng:NextNumber(1.4, 1.75))
		pebble.Parent = smallRocksFolder
		CollectionService:AddTag(pebble, "SmallRock")
		smallCount += 1
		if smallCount % 80 == 0 then
			task.wait()
		end
	end
end

-- 26 Extra Realistic Scrap Metal Pickups (pipe + gear + rebar matching held Scrap Tool!)
local scrapFolder = workspace:FindFirstChild("ScrapPiles")
if not scrapFolder then
	scrapFolder = Instance.new("Folder")
	scrapFolder.Name = "ScrapPiles"
	scrapFolder.Parent = workspace
end
local extraScrapCount = 0
for _ = 1, 220 do
	if extraScrapCount >= 26 then
		break
	end
	local sx, sz = randomPointInCircle(PLAYABLE_RADIUS - 80)
	local pos = sampleGround(sx, sz, false)
	if pos and pos.Y > WATER_Y + 1.5 then
		local scrapModel = buildGroundScrapModel(pos, rng:NextNumber(0, 6.28), 1.55)
		scrapModel.Parent = scrapFolder
		CollectionService:AddTag(scrapModel, "Scrap")
		extraScrapCount += 1
	end
end
task.wait()

-- 130 Random Berry Bushes (1-tap E -> 1-3 Berries, random 30-60s cooldown)
local bushCount = 0
for _ = 1, 450 do
	if bushCount >= 130 then
		break
	end
	local bx, bz = randomPointInCircle(PLAYABLE_RADIUS - 40)
	if isClearOfPOIs(bx, bz, 5) then
		local pos = sampleGround(bx, bz, false)
		if pos and pos.Y > WATER_Y + 2 then
			local bush = Instance.new("Model")
			bush.Name = "BerryBush"

			local main = Instance.new("Part")
			main.Name = "BushBody"
			main.Shape = Enum.PartType.Ball
			main.Anchored = true
			main.Material = Enum.Material.Grass
			main.Color = Color3.fromRGB(24, 62, 30)
			main.Size = Vector3.new(4.5, 3.5, 4.5)
			main.CFrame = CFrame.new(pos.X, pos.Y + 1.4, pos.Z)
			main.Parent = bush
			bush.PrimaryPart = main

			for bIdx = 1, 5 do
				local ang = (bIdx / 5) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local berry = Instance.new("Part")
				berry.Name = "BerryDot"
				berry.Shape = Enum.PartType.Ball
				berry.Anchored = true
				berry.CanCollide = false
				berry.Material = Enum.Material.SmoothPlastic
				berry.Color = Color3.fromRGB(196, 28, 66)
				berry.Size = Vector3.new(0.62, 0.62, 0.62)
				berry.CFrame = CFrame.new(pos.X + math.cos(ang) * 1.9, pos.Y + rng:NextNumber(1.3, 2.5), pos.Z + math.sin(ang) * 1.9)
				berry.Parent = bush
			end

			bush.Parent = bushesFolder
			CollectionService:AddTag(bush, "BerryBush")
			bushCount += 1
			if bushCount % 60 == 0 then
				task.wait()
			end
		end
	end
end

-- =========================================================================
-- 4. HORROR STORYTELLING PROPS: GRAVES, ABANDONED CAMPS, WARNING SIGNS & MIST
-- =========================================================================

-- 45 Drifting Ground Mist Patches in hollows & woods
local mistCount = 0
for _ = 1, 140 do
	if mistCount >= 45 then
		break
	end
	local mx, mz = randomPointInCircle(PLAYABLE_RADIUS - 60)
	local pos = sampleGround(mx, mz, true)
	if pos and pos.Y > WATER_Y - 1 then
		spawnGroundMist(pos, rng:NextNumber(22, 38), rng:NextNumber(2.8, 4.5))
		mistCount += 1
	end
end
task.wait()

-- 18 Creepy Old Grave Clusters (crooked stone headstones & wooden crosses)
local graveClusters = 0
for _ = 1, 90 do
	if graveClusters >= 18 then
		break
	end
	local gx, gz = randomPointInCircle(PLAYABLE_RADIUS - 80)
	if isClearOfPOIs(gx, gz, 12) then
		local center = sampleGround(gx, gz, false)
		if center and center.Y > WATER_Y + 3 then
			local cluster = Instance.new("Model")
			cluster.Name = "GraveCluster"
			local count = rng:NextInteger(3, 6)
			for g = 1, count do
				local ox = rng:NextNumber(-10, 10)
				local oz = rng:NextNumber(-10, 10)
				local gp = sampleGround(center.X + ox, center.Z + oz, false)
				if gp then
					local yaw = rng:NextNumber(0, math.pi * 2)
					local tiltX = rng:NextNumber(-0.22, 0.22)
					local tiltZ = rng:NextNumber(-0.18, 0.18)

					-- Dirt mound
					local mound = Instance.new("Part")
					mound.Name = "DirtMound"
					mound.Anchored = true
					mound.CanCollide = false
					mound.Material = Enum.Material.Ground
					mound.Color = Color3.fromRGB(44, 34, 26)
					mound.Size = Vector3.new(2.8, 0.65, 5.4)
					mound.CFrame = CFrame.new(gp.X, gp.Y + 0.15, gp.Z) * CFrame.Angles(0, yaw, 0)
					mound.Parent = cluster

					if g % 2 == 0 then
						-- Crooked wooden cross
						local vBar = Instance.new("Part")
						vBar.Name = "CrossV"
						vBar.Anchored = true
						vBar.Material = Enum.Material.Wood
						vBar.Color = Color3.fromRGB(58, 46, 38)
						vBar.Size = Vector3.new(0.35, 3.8, 0.35)
						vBar.CFrame = CFrame.new(gp.X, gp.Y + 1.8, gp.Z) * CFrame.Angles(tiltX, yaw, tiltZ) * CFrame.new(0, 0, -2.4)
						vBar.Parent = cluster

						local hBar = Instance.new("Part")
						hBar.Name = "CrossH"
						hBar.Anchored = true
						hBar.Material = Enum.Material.Wood
						hBar.Color = Color3.fromRGB(58, 46, 38)
						hBar.Size = Vector3.new(2.1, 0.32, 0.32)
						hBar.CFrame = vBar.CFrame * CFrame.new(0, 0.75, 0)
						hBar.Parent = cluster
					else
						-- Weathered stone headstone
						local stone = Instance.new("Part")
						stone.Name = "Headstone"
						stone.Anchored = true
						stone.Material = Enum.Material.Slate
						stone.Color = Color3.fromRGB(78, 82, 86)
						stone.Size = Vector3.new(2.2, 3.1, 0.6)
						stone.CFrame = CFrame.new(gp.X, gp.Y + 1.4, gp.Z) * CFrame.Angles(tiltX, yaw, tiltZ) * CFrame.new(0, 0, -2.4)
						stone.Parent = cluster
					end
				end
			end
			cluster.Parent = horrorPropsFolder
			spawnGroundMist(center, 24, 3.4)
			graveClusters += 1
		end
	end
end
task.wait()

-- (Abandoned Campsites with dirt clearings & cold burnt-log campfires are spawned before trees above so trees never clip into them.)

-- 16 Eerie Warning Signs scattered across the haunted woods (English + FredokaOne)
local WARNING_TEXTS = {
	"TURN BACK",
	"STAY IN THE LIGHT",
	"DON'T LOOK BACK",
	"THEY HEAR GUNSHOTS",
	"RUN AT DUSK",
	"NO ONE ESCAPED",
	"BEWARE THE BRUTE",
	"KEEP MOVING",
}
local signCount = 0
for _ = 1, 90 do
	if signCount >= 16 then
		break
	end
	local sx, sz = randomPointInCircle(PLAYABLE_RADIUS - 90)
	if isClearOfPOIs(sx, sz, 10) then
		local pos = sampleGround(sx, sz, false)
		if pos and pos.Y > WATER_Y + 3 then
			local signModel = Instance.new("Model")
			signModel.Name = "WarningSign"
			local yaw = rng:NextNumber(0, math.pi * 2)
			local tilt = rng:NextNumber(-0.14, 0.14)

			local post = Instance.new("Part")
			post.Name = "Post"
			post.Anchored = true
			post.Material = Enum.Material.Wood
			post.Color = Color3.fromRGB(56, 42, 30)
			post.Size = Vector3.new(0.45, 5.2, 0.45)
			post.CFrame = CFrame.new(pos.X, pos.Y + 2.4, pos.Z) * CFrame.Angles(tilt, yaw, rng:NextNumber(-0.1, 0.1))
			post.Parent = signModel

			local board = Instance.new("Part")
			board.Name = "Board"
			board.Anchored = true
			board.Material = Enum.Material.Wood
			board.Color = Color3.fromRGB(68, 50, 36)
			board.Size = Vector3.new(4.8, 1.75, 0.28)
			board.CFrame = post.CFrame * CFrame.new(0, 1.45, 0.25) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12))
			board.Parent = signModel

			local sg = Instance.new("SurfaceGui")
			sg.Face = Enum.NormalId.Front
			sg.CanvasSize = Vector2.new(320, 110)
			sg.LightInfluence = 0.7
			sg.Parent = board

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextScaled = true
			lbl.TextColor3 = Color3.fromRGB(196, 36, 38)
			lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
			lbl.TextStrokeTransparency = 0.25
			lbl.Text = WARNING_TEXTS[(signCount % #WARNING_TEXTS) + 1]
			lbl.Parent = sg

			signModel.PrimaryPart = post
			signModel.Parent = horrorPropsFolder
			signCount += 1
		end
	end
end

-- =========================================================================
-- 5. ENDING LANDMARKS (HIGHWAY EXIT, GIANT ZOMBIE NEST) & SCAVENGE PICKUPS
-- =========================================================================

local landmarksFolder = workspace:FindFirstChild("SpecialLandmarks")
if not landmarksFolder then
	landmarksFolder = Instance.new("Folder")
	landmarksFolder.Name = "SpecialLandmarks"
	landmarksFolder.Parent = workspace
end

-- 5A. Highway Exit Gate (Ending 3: Walk Out — North perimeter)
do
	local hx, hz = 0, -1380
	local hPos = sampleGround(hx, hz, true)
	if hPos then
		local padY = levelTerrainPad(hPos.X, hPos.Y, hPos.Z, 28, 22, Enum.Material.Asphalt)
		hPos = Vector3.new(hPos.X, padY, hPos.Z)

		local highway = Instance.new("Model")
		highway.Name = "HighwayExit"

		local road = Instance.new("Part")
		road.Name = "RoadStrip"
		road.Anchored = true
		road.Material = Enum.Material.Asphalt
		road.Color = Color3.fromRGB(48, 50, 54)
		road.Size = Vector3.new(26, 0.8, 36)
		road.CFrame = CFrame.new(hPos.X, hPos.Y + 0.3, hPos.Z)
		road.Parent = highway

		-- Gate posts + crossbar + overhead green highway sign
		for _, sx in ipairs({ -11, 11 }) do
			local pillar = Instance.new("Part")
			pillar.Name = "GatePillar"
			pillar.Anchored = true
			pillar.Material = Enum.Material.Metal
			pillar.Color = Color3.fromRGB(92, 96, 102)
			pillar.Size = Vector3.new(1.4, 15, 1.4)
			pillar.CFrame = CFrame.new(hPos.X + sx, hPos.Y + 7.5, hPos.Z - 12)
			pillar.Parent = highway
		end

		local header = Instance.new("Part")
		header.Name = "SignBoard"
		header.Anchored = true
		header.Material = Enum.Material.Metal
		header.Color = Color3.fromRGB(24, 96, 54)
		header.Size = Vector3.new(24, 4.4, 0.8)
		header.CFrame = CFrame.new(hPos.X, hPos.Y + 13.8, hPos.Z - 12)
		header.Parent = highway

		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.CanvasSize = Vector2.new(520, 110)
		sg.Parent = header
		local sl = Instance.new("TextLabel")
		sl.Size = UDim2.fromScale(1, 1)
		sl.BackgroundTransparency = 1
		sl.Font = Enum.Font.FredokaOne
		sl.TextScaled = true
		sl.TextColor3 = Color3.new(1, 1, 1)
		sl.Text = "HIGHWAY 9  -  EXIT"
		sl.Parent = sg

		local gate = Instance.new("Part")
		gate.Name = "ExitGate"
		gate.Anchored = true
		gate.Material = Enum.Material.CorrodedMetal
		gate.Color = Color3.fromRGB(76, 72, 68)
		gate.Size = Vector3.new(20.5, 8.5, 0.7)
		gate.CFrame = CFrame.new(hPos.X, hPos.Y + 4.4, hPos.Z - 12)
		gate.Parent = highway

		local lamp = Instance.new("PointLight")
		lamp.Color = Color3.fromRGB(162, 255, 180)
		lamp.Brightness = 1.6
		lamp.Range = 42
		lamp:SetAttribute("BaseBrightness", 1.6)
		lamp.Parent = header
		CollectionService:AddTag(lamp, "FlickerLight")

		highway.PrimaryPart = gate
		highway.Parent = landmarksFolder
		table.insert(poiProtected, { x = hPos.X, z = hPos.Z, r = 30 })
	end
end

-- 5B. Giant Infected Nest Tree + Crimson Spore Trail (Secret Ending 5: Burn the Nest — Deep South)
do
	local nx, nz = -40, 1180
	local nPos = sampleGround(nx, nz, true)
	if nPos then
		local nest = Instance.new("Model")
		nest.Name = "ZombieNest"

		-- Massive gnarled charred black trunk
		local trunk = Instance.new("Part")
		trunk.Name = "NestCore"
		trunk.Shape = Enum.PartType.Cylinder
		trunk.Anchored = true
		trunk.Material = Enum.Material.Slate
		trunk.Color = Color3.fromRGB(28, 18, 22)
		trunk.Size = Vector3.new(64, 14, 14)
		trunk.CFrame = CFrame.new(nPos.X, nPos.Y + 30, nPos.Z) * CFrame.Angles(0, 0, math.rad(90))
		trunk.Parent = nest
		nest.PrimaryPart = trunk

		-- Twisted monstrous branches & glowing crimson egg sacs
		for b = 1, 8 do
			local ang = (b / 8) * math.pi * 2
			local limb = Instance.new("Part")
			limb.Name = "NestLimb_" .. b
			limb.Shape = Enum.PartType.Cylinder
			limb.Anchored = true
			limb.Material = Enum.Material.Slate
			limb.Color = Color3.fromRGB(34, 18, 22)
			limb.Size = Vector3.new(26, 3.8, 3.8)
			limb.CFrame = CFrame.new(nPos.X, nPos.Y + 24 + (b % 3) * 8, nPos.Z)
				* CFrame.Angles(0, ang, 0)
				* CFrame.Angles(0, 0, 0.55)
				* CFrame.new(11, 0, 0)
			limb.Parent = nest

			local sac = Instance.new("Part")
			sac.Name = "EggSac_" .. b
			sac.Shape = Enum.PartType.Ball
			sac.Anchored = true
			sac.Material = Enum.Material.Neon
			sac.Color = Color3.fromRGB(196, 22, 34)
			sac.Size = Vector3.new(4.2, 5.2, 4.2)
			sac.CFrame = CFrame.new(nPos.X + math.cos(ang) * 8.5, nPos.Y + 2.6 + (b % 2) * 2.2, nPos.Z + math.sin(ang) * 8.5)
			sac.Parent = nest
		end

		local nestLight = Instance.new("PointLight")
		nestLight.Color = Color3.fromRGB(255, 28, 38)
		nestLight.Brightness = 3.0
		nestLight.Range = 56
		nestLight:SetAttribute("BaseBrightness", 3.0)
		nestLight.Parent = trunk
		CollectionService:AddTag(nestLight, "PulseRedLight")

		local spores = Instance.new("ParticleEmitter")
		spores.Texture = "rbxasset://textures/particles/smoke_main.dds"
		spores.Color = ColorSequence.new(Color3.fromRGB(168, 20, 28), Color3.fromRGB(48, 8, 12))
		spores.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		})
		spores.Size = NumberSequence.new(8, 22)
		spores.Lifetime = NumberRange.new(5, 9)
		spores.Rate = 6
		spores.Speed = NumberRange.new(1, 3)
		spores.Parent = trunk

		nest.Parent = landmarksFolder
		table.insert(poiProtected, { x = nPos.X, z = nPos.Z, r = 34 })

		-- Glowing crimson zombie trail leading players from South clearing (0, 740) -> ZombieNest (-40, 1180)
		for step = 1, 18 do
			local frac = step / 19
			local tx = nx * frac + math.sin(frac * math.pi * 3) * 32
			local tz = 720 + (nz - 720) * frac
			local tp = sampleGround(tx, tz, true)
			if tp then
				local patch = Instance.new("Part")
				patch.Name = "NestTrail_" .. step
				patch.Shape = Enum.PartType.Ball
				patch.Anchored = true
				patch.CanCollide = false
				patch.Material = Enum.Material.Neon
				patch.Color = Color3.fromRGB(178, 24, 34)
				patch.Size = Vector3.new(2.6, 0.45, 2.6)
				patch.CFrame = CFrame.new(tp.X, tp.Y + 0.18, tp.Z)
				patch.Parent = horrorPropsFolder

				local pLight = Instance.new("PointLight")
				pLight.Color = Color3.fromRGB(220, 32, 42)
				pLight.Brightness = 0.85
				pLight.Range = 12
				pLight.Parent = patch
			end
		end
	end
end

-- 5C. Hidden River Boat (spawns at a RANDOM hidden riverbank along the winding river!)
local hiddenBoatPos = Vector3.new(-600, 0, -600)
do
	local placed = false
	for _ = 1, 40 do
		local along = rng:NextNumber(-880, 880)
		local meander = math.sin(along * riverFreq + riverPhase) * riverAmp + math.cos(along * riverFreq * 2.15) * 55
		local rHalfW = 24 + math.noise(along * 0.006 + SEED_A, SEED_B) * 11
		local side = (rng:NextInteger(0, 1) == 0) and 1 or -1
		local across = meander + side * (rHalfW + 10)
		local bx = along * rCos - across * rSin
		local bz = along * rSin + across * rCos
		if (bx * bx + bz * bz) < (PLAYABLE_RADIUS - 140) ^ 2 then
			local gp = sampleGround(bx, bz, true)
			if gp and gp.Y > WATER_Y + 0.5 then
				hiddenBoatPos = gp
				local boatModel = Instance.new("Model")
				boatModel.Name = "HiddenRiverBoat"

				local hull = Instance.new("Part")
				hull.Name = "BoatHull"
				hull.Anchored = true
				hull.Material = Enum.Material.WoodPlanks
				hull.Color = Color3.fromRGB(98, 66, 38)
				hull.Size = Vector3.new(6.5, 2.2, 13.5)
				hull.CFrame = CFrame.new(gp.X, gp.Y + 1.1, gp.Z) * CFrame.Angles(0, riverAngle + math.rad(rng:NextNumber(-20, 20)), 0)
				hull.Parent = boatModel
				boatModel.PrimaryPart = hull

				local seat1 = Instance.new("Part")
				seat1.Name = "Seat"
				seat1.Anchored = true
				seat1.Material = Enum.Material.Wood
				seat1.Color = Color3.fromRGB(76, 50, 28)
				seat1.Size = Vector3.new(5.8, 0.5, 1.4)
				seat1.CFrame = hull.CFrame * CFrame.new(0, 0.9, 1.5)
				seat1.Parent = boatModel

				local engine = Instance.new("Part")
				engine.Name = "OutboardMotor"
				engine.Anchored = true
				engine.Material = Enum.Material.CorrodedMetal
				engine.Color = Color3.fromRGB(64, 68, 72)
				engine.Size = Vector3.new(2.0, 2.6, 2.0)
				engine.CFrame = hull.CFrame * CFrame.new(0, 1.1, -6.2)
				engine.Parent = boatModel

				-- Subtle lantern on the bow so explorers walking along the riverbank can spot it
				local bowLight = Instance.new("PointLight")
				bowLight.Color = Color3.fromRGB(255, 188, 92)
				bowLight.Brightness = 1.35
				bowLight.Range = 26
				bowLight:SetAttribute("BaseBrightness", 1.35)
				bowLight.Parent = hull
				CollectionService:AddTag(bowLight, "FlickerLight")

				boatModel.Parent = landmarksFolder
				table.insert(poiProtected, { x = gp.X, z = gp.Z, r = 18 })
				placed = true
				break
			end
		end
	end
	-- Fallback near existing RiverDock if random riverbank raycast didn't hit dry land
	if not placed then
		local rd = landmarksFolder:FindFirstChild("RiverDock")
		if rd then
			hiddenBoatPos = rd:GetPivot().Position
		end
	end
end

-- 5D. Radio Blueprint inside LabBunker's enterable Observation Room (MUST be inspected before repairing RadioTower!)
do
	local bunker = landmarksFolder:FindFirstChild("LabBunker")
	if bunker then
		local tablePart = bunker:FindFirstChild("BlueprintDeskAnchor", true)
		if not (tablePart and tablePart:IsA("BasePart")) then
			local bPos = bunker:GetPivot().Position
			local bpGround = sampleGround(bPos.X - 10, bPos.Z - 10, true) or bPos
			tablePart = Instance.new("Part")
			tablePart.Name = "BlueprintDesk"
			tablePart.Anchored = true
			tablePart.Material = Enum.Material.Metal
			tablePart.Color = Color3.fromRGB(66, 74, 78)
			tablePart.Size = Vector3.new(4.2, 2.8, 2.6)
			tablePart.CFrame = CFrame.new(bpGround.X, bpGround.Y + 1.4, bpGround.Z)
			tablePart.Parent = horrorPropsFolder
		end

		local sheet = Instance.new("Part")
		sheet.Name = "RadioBlueprint"
		sheet.Anchored = true
		sheet.CanCollide = false
		sheet.Material = Enum.Material.Neon
		sheet.Color = Color3.fromRGB(72, 212, 255)
		sheet.Size = Vector3.new(2.8, 0.14, 1.9)
		sheet.CFrame = tablePart.CFrame * CFrame.new(0, tablePart.Size.Y * 0.5 + 0.08, 0)
		sheet.Parent = horrorPropsFolder

		local bl = Instance.new("PointLight")
		bl.Color = Color3.fromRGB(80, 220, 255)
		bl.Brightness = 1.4
		bl.Range = 14
		bl.Parent = sheet
		CollectionService:AddTag(sheet, "BlueprintSpawn")
	end
end

-- 5E. Scavengeable Pickups: Flashlights, Medicine & Far-Scattered Harder Ending Key Items
local pickupsFolder = Instance.new("Folder")
pickupsFolder.Name = "ScavengePickups"
pickupsFolder.Parent = workspace

local function collectPOIAnchors(folderNames)
	local anchors = {}
	for _, fn in ipairs(folderNames) do
		local folder = workspace:FindFirstChild(fn)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				local cf = child:IsA("Model") and child:GetPivot() or (child:IsA("BasePart") and child.CFrame)
				if cf then
					table.insert(anchors, { name = child.Name, pos = cf.Position })
				end
			end
		end
	end
	return anchors
end

local function getLandmarkPos(name)
	local m = landmarksFolder:FindFirstChild(name)
	return m and m:GetPivot().Position or nil
end

local function spawnPickupPart(name, tag, pos, size, color, material, glowColor)
	local gp = sampleGround(pos.X, pos.Z, true)
	if not gp then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Material = material or Enum.Material.Metal
	p.Color = color
	p.Size = size
	p.CFrame = CFrame.new(gp.X, gp.Y + size.Y * 0.5 + 0.35, gp.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	p.Parent = pickupsFolder

	if glowColor then
		local gl = Instance.new("PointLight")
		gl.Color = glowColor
		gl.Brightness = 1.1
		gl.Range = 10
		gl.Parent = p
	end

	CollectionService:AddTag(p, tag)
	return p
end

local allPOIAnchors = collectPOIAnchors({ "Villages", "Cabins", "AbandonedTents", "CustomStructures" })

local function jitterAround(pos, minR, maxR)
	local a = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(minR, maxR)
	return Vector3.new(pos.X + math.cos(a) * d, pos.Y, pos.Z + math.sin(a) * d)
end

-- Helper: chooses a random ground spot FAR from target landmarks AND well-spaced from siblings
local function findDistantSpot(avoidList, minAvoidDist, placedList, minSpacing, preferPOIs)
	for attempt = 1, 90 do
		local cand
		if preferPOIs and attempt <= 35 and #allPOIAnchors > 0 then
			local a = allPOIAnchors[rng:NextInteger(1, #allPOIAnchors)]
			cand = jitterAround(a.pos, 10, 48)
		else
			local rx, rz = randomPointInCircle(PLAYABLE_RADIUS - 110)
			cand = Vector3.new(rx, 0, rz)
		end

		local tooClose = false
		for _, av in ipairs(avoidList) do
			if av then
				local dx, dz = cand.X - av.X, cand.Z - av.Z
				if (dx * dx + dz * dz) < (minAvoidDist * minAvoidDist) then
					tooClose = true
					break
				end
			end
		end
		if not tooClose then
			for _, prev in ipairs(placedList) do
				local dx, dz = cand.X - prev.X, cand.Z - prev.Z
				if (dx * dx + dz * dz) < (minSpacing * minSpacing) then
					tooClose = true
					break
				end
			end
		end
		if not tooClose then
			local gp = sampleGround(cand.X, cand.Z, false)
			if gp and gp.Y > WATER_Y + 2 then
				table.insert(placedList, gp)
				return gp
			end
		end
	end
	local rx, rz = randomPointInCircle(PLAYABLE_RADIUS - 140)
	local fb = Vector3.new(rx, 0, rz)
	table.insert(placedList, fb)
	return fb
end

local function spawnModelPickup(builderFn, tag, pos)
	local gp = sampleGround(pos.X, pos.Z, true)
	if not gp then
		return nil
	end
	local m = builderFn(gp, rng:NextNumber(0, math.pi * 2))
	m.Parent = pickupsFolder
	CollectionService:AddTag(m, tag)
	return m
end

-- 16 Scavengeable Tactical Flashlights (exact match to held Flashlight Tool, spread across POIs + woods)
for i = 1, 16 do
	local base = (i <= #allPOIAnchors) and jitterAround(allPOIAnchors[i].pos, 6, 18) or nil
	if not base then
		local rx, rz = randomPointInCircle(PLAYABLE_RADIUS - 120)
		base = Vector3.new(rx, 0, rz)
	end
	spawnModelPickup(buildGroundFlashlightModel, "FlashlightSpawn", base)
end

-- 14 Scavengeable Bandages & 6 Medkits (+ bonus Hospital medical supply!) matching held Medicine Tools
do
	local medPlaced = {}
	for _, hInfo in ipairs(hospitalAnchors) do
		for _ = 1, 3 do
			local pt = jitterAround(hInfo.pos, 4, math.max(10, hInfo.r * 0.65))
			spawnModelPickup(buildGroundBandageModel, "BandageSpawn", pt)
		end
		for _ = 1, 2 do
			local pt = jitterAround(hInfo.pos, 4, math.max(10, hInfo.r * 0.65))
			spawnModelPickup(buildGroundMedkitModel, "MedkitSpawn", pt)
		end
	end
	for _ = 1, 14 do
		local pt = findDistantSpot({}, 0, medPlaced, 140, true)
		spawnModelPickup(buildGroundBandageModel, "BandageSpawn", pt)
	end
	for _ = 1, 6 do
		local pt = findDistantSpot({}, 0, medPlaced, 240, true)
		spawnModelPickup(buildGroundMedkitModel, "MedkitSpawn", pt)
	end
end

local radioPos = getLandmarkPos("RadioTower")
local highwayPos = getLandmarkPos("HighwayExit")
local bunkerPos = getLandmarkPos("LabBunker")
local nestPos = getLandmarkPos("ZombieNest")

-- 9 Radio Parts (need 6 + LabBunker Blueprint for Rescue Signal; NEVER spawns near RadioTower!)
do
	local list = {}
	for _ = 1, 9 do
		local pt = findDistantSpot({ radioPos }, 520, list, 220, true)
		spawnPickupPart("RadioPart", "RadioPartSpawn", pt, Vector3.new(1.5, 1.0, 1.2), Color3.fromRGB(64, 198, 255), Enum.Material.Metal, Color3.fromRGB(80, 210, 255))
	end
end

-- 14 Fuel Cans (need 5 for River Boat, 8 for Burn the Nest; NEVER spawns near Boat or Nest!)
do
	local list = {}
	for _ = 1, 14 do
		local pt = findDistantSpot({ hiddenBoatPos, nestPos }, 420, list, 180, true)
		spawnPickupPart("FuelCan", "FuelSpawn", pt, Vector3.new(1.2, 1.6, 0.8), Color3.fromRGB(218, 42, 42), Enum.Material.Metal, Color3.fromRGB(255, 92, 64))
	end
end

-- 4 Boat Paddles (need 2 for River Escape; far from Hidden Boat!)
do
	local list = {}
	for _ = 1, 4 do
		local pt = findDistantSpot({ hiddenBoatPos }, 500, list, 260, true)
		spawnPickupPart("BoatPaddle", "PaddleSpawn", pt, Vector3.new(0.35, 0.25, 4.6), Color3.fromRGB(162, 114, 62), Enum.Material.Wood, Color3.fromRGB(255, 212, 128))
	end
end

-- 4 Boat Engine Parts (need 2 for River Escape; far from Hidden Boat!)
do
	local list = {}
	for _ = 1, 4 do
		local pt = findDistantSpot({ hiddenBoatPos }, 500, list, 260, true)
		spawnPickupPart("EnginePart", "EnginePartSpawn", pt, Vector3.new(1.4, 1.2, 1.2), Color3.fromRGB(196, 152, 62), Enum.Material.Metal, Color3.fromRGB(255, 198, 86))
	end
end

-- 11 Map Pieces (need 8 for Walk Out; NEVER spawns near HighwayExit!)
do
	local list = {}
	for _ = 1, 11 do
		local pt = findDistantSpot({ highwayPos }, 520, list, 200, false)
		spawnPickupPart("MapPiece", "MapPieceSpawn", pt, Vector3.new(1.5, 0.16, 1.1), Color3.fromRGB(238, 222, 178), Enum.Material.SmoothPlastic, Color3.fromRGB(255, 240, 175))
	end
end

-- 6 Lab Keycards (need 4 for The Origin; NEVER spawns near LabBunker!)
do
	local list = {}
	for _ = 1, 6 do
		local pt = findDistantSpot({ bunkerPos }, 560, list, 240, true)
		spawnPickupPart("LabKeycard", "KeycardSpawn", pt, Vector3.new(1.0, 0.16, 0.65), Color3.fromRGB(92, 255, 138), Enum.Material.Neon, Color3.fromRGB(92, 255, 138))
	end
end

workspace:SetAttribute("PropsReady", true)

-- Wait for arriving party members (brief smooth grace for solo/Studio so Loading screen finishes cleanly)
loadingStatusVal.Value = "Waiting for players..."
loadingProgressVal.Value = 0.90
do
	local waitStart = os.clock()
	local maxWait = (expectedPartySize > 1) and 8.0 or 1.4
	while (os.clock() - waitStart) < maxWait do
		local curPlayers = Players:GetPlayers()
		local allSpawned = (#curPlayers >= expectedPartySize)
		if allSpawned then
			for _, p in ipairs(curPlayers) do
				if not (p.Character and p.Character:FindFirstChild("HumanoidRootPart")) then
					allSpawned = false
					break
				end
			end
		end
		if allSpawned and (os.clock() - waitStart) >= 0.8 then
			break
		end
		loadingProgressVal.Value = math.min(0.98, 0.90 + ((os.clock() - waitStart) / math.max(0.5, maxWait)) * 0.08)
		task.wait(0.15)
	end
end

-- Place every loaded player safely onto finished spawn ground, unfreeze, and START the match!
local spawnGround = sampleGround(0, 0, true) or Vector3.new(0, 12, 0)
for idx, p in ipairs(Players:GetPlayers()) do
	local ch = p.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	if r then
		local ang = ((idx - 1) / math.max(1, #Players:GetPlayers())) * math.pi * 2
		local sp = sampleGround(math.cos(ang) * 4.5, math.sin(ang) * 4.5, true) or spawnGround
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = CFrame.new(sp + Vector3.new(0, 3.6, 0))
		r.Anchored = false
		frozenRoots[r] = nil
	end
	if h then
		h.WalkSpeed = 16
		h.JumpPower = 50
	end
end
for r in pairs(frozenRoots) do
	if r and r.Parent then
		r.Anchored = false
	end
end
table.clear(frozenRoots)

loadingStatusVal.Value = "Starting match..."
loadingProgressVal.Value = 1.0
gameReadyVal.Value = true



