-- PartyZoneServer (Script)
-- วางที่: Place "Lobby" > ServerScriptService
-- หน้าที่: ช่องปาร์ตี้สีเหลือง 4 ช่อง
--   - เดินเข้า -> วาร์ปเข้าไปข้างใน เดินเล่นได้ปกติแต่ออกนอกกรอบไม่ได้
--   - มีปุ่ม "ออก" ให้กดออกจากคิวได้ตลอดเวลาก่อนเริ่มวาร์ป
--   - คนแรกเลือกจำนวนผู้เล่น 1-6 (คลิกเป็นสีเหลือง) + กดตกลง -> นับถอยหลัง 30 วิ (ครบคนเหลือ 5 วิ)
--   - หมดเวลา -> จอมืด + "Teleport." -> "Teleport.." -> "Teleport..." แล้ววาร์ปไป Forest

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local GAME_PLACE_ID = 114549224382765 -- PlaceId ของ Place "Forest"
local DEFAULT_MAX = 4
local COUNTDOWN_NORMAL = 30
local COUNTDOWN_FULL = 5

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

local partyConfigPrompt = makeRemote("PartyConfigPrompt")
local partyConfigSubmit = makeRemote("PartyConfigSubmit")
local partyLeaveEvent = makeRemote("PartyLeave")
local partyZoneState = makeRemote("PartyZoneState") -- server -> client: ส่ง pad CFrame & size ให้ client กันเดินออก + โชว์ปุ่มออก
local partyTeleportFade = makeRemote("PartyTeleportFade")
local lobbyNotice = makeRemote("LobbyNotice")

local zonesFolder = workspace:WaitForChild("PartyZones")
local zones = {}
local playerZone = {}
local rejoinCooldown = {}

local function warpPlayerIntoZone(player, zone, slotIndex)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local pad = zone.pad
	local cols = 3
	local idx = slotIndex - 1
	local col = (idx % cols) - 1
	local row = math.floor(idx / cols) - 0.5
	local localOffset = Vector3.new(col * 2.8, 3.2, row * 2.6)
	root.CFrame = pad.CFrame * CFrame.new(localOffset)
end

local function pushPlayerOut(player, pad)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and pad then
		-- ดันออกมาด้านหน้าช่อง (หันหน้าเข้ากองไฟ)
		root.CFrame = pad.CFrame * CFrame.new(0, 3.2, 9.0)
	end
end

local function updateBoard(zone)
	local count = #zone.members
	if zone.status == "idle" then
		zone.countLabel.Text = ("0/%d"):format(DEFAULT_MAX)
		zone.timerLabel.Text = ""
	elseif zone.status == "configuring" then
		zone.countLabel.Text = ("%d/%d"):format(count, zone.maxPlayers)
		zone.timerLabel.Text = "Picking..."
	elseif zone.status == "countdown" then
		zone.countLabel.Text = ("%d/%d"):format(count, zone.maxPlayers)
		zone.timerLabel.Text = ("%ds"):format(math.max(0, zone.timeLeft))
	elseif zone.status == "teleporting" then
		zone.countLabel.Text = ("%d/%d"):format(count, zone.maxPlayers)
		zone.timerLabel.Text = "Teleport..."
	end
end

local function resetZone(zone)
	local oldMembers = table.clone(zone.members)
	zone.members = {}
	zone.host = nil
	zone.maxPlayers = DEFAULT_MAX
	zone.status = "idle"
	zone.timeLeft = 0
	zone.sessionId += 1

	for _, member in ipairs(oldMembers) do
		playerZone[member] = nil
		rejoinCooldown[member] = os.clock() + 2.2
		pushPlayerOut(member, zone.pad)
		partyConfigPrompt:FireClient(member, false)
		partyZoneState:FireClient(member, nil)
		partyTeleportFade:FireClient(member, false)
	end
	updateBoard(zone)
end

local function removePlayerFromZone(player)
	local zone = playerZone[player]
	if not zone or zone.status == "teleporting" then
		return
	end
	playerZone[player] = nil
	rejoinCooldown[player] = os.clock() + 2.2
	local idx = table.find(zone.members, player)
	if idx then
		table.remove(zone.members, idx)
	end
	pushPlayerOut(player, zone.pad)
	partyConfigPrompt:FireClient(player, false)
	partyZoneState:FireClient(player, nil)

	if #zone.members == 0 or (zone.status == "configuring" and zone.host == player) then
		resetZone(zone)
	else
		updateBoard(zone)
	end
end

local function runCountdown(zone, sessionId)
	zone.status = "countdown"
	zone.timeLeft = (#zone.members >= zone.maxPlayers) and COUNTDOWN_FULL or COUNTDOWN_NORMAL
	updateBoard(zone)

	while zone.sessionId == sessionId and zone.status == "countdown" do
		if #zone.members == 0 then
			resetZone(zone)
			return
		end
		if zone.timeLeft <= 0 then
			break
		end
		task.wait(1)
		if zone.sessionId ~= sessionId then
			return
		end
		zone.timeLeft -= 1
		updateBoard(zone)
	end

	if zone.sessionId ~= sessionId or #zone.members == 0 then
		return
	end

	zone.status = "teleporting"
	updateBoard(zone)

	local unlockAch = ReplicatedStorage:FindFirstChild("UnlockAchievement")
	local classTable = {}
	local levelTable = {}
	local hunterWeaponTable = {}
	for _, member in ipairs(zone.members) do
		partyZoneState:FireClient(member, nil) -- ซ่อนปุ่มออกตอนกำลังวาร์ป
		partyTeleportFade:FireClient(member, true)
		classTable[tostring(member.UserId)] = member:GetAttribute("EquippedClass") or "Survivor"
		levelTable[tostring(member.UserId)] = member:GetAttribute("ClassLevel") or 1
		hunterWeaponTable[tostring(member.UserId)] = member:GetAttribute("HunterWeapon") or ""
		if unlockAch then
			unlockAch:Fire(member, "TeamPlayer")
		end
	end

	task.wait(1.6)

	if zone.sessionId ~= sessionId or #zone.members == 0 then
		return
	end

	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({
		maxPlayers = zone.maxPlayers,
		partySize = #zone.members,
		classes = classTable,
		classLevels = levelTable,
		hunterWeapons = hunterWeaponTable,
	})

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(GAME_PLACE_ID, zone.members, options)
	end)
	if not ok then
		warn("Teleport failed:", err)
		for _, member in ipairs(zone.members) do
			lobbyNotice:FireClient(member, "Teleport failed (test in live Roblox after Publish)")
		end
		task.wait(1.5)
		resetZone(zone)
	end
end

local function tryEnterZone(player, zone)
	if playerZone[player] then
		return
	end
	if rejoinCooldown[player] and os.clock() < rejoinCooldown[player] then
		return
	end
	if zone.status == "idle" then
		zone.sessionId += 1
		zone.host = player
		zone.maxPlayers = DEFAULT_MAX
		zone.status = "configuring"
		zone.members = { player }
		playerZone[player] = zone
		warpPlayerIntoZone(player, zone, 1)
		updateBoard(zone)
		partyZoneState:FireClient(player, {
			cframe = zone.pad.CFrame,
			halfX = zone.pad.Size.X * 0.5 - 1.3,
			halfZ = zone.pad.Size.Z * 0.5 - 1.3,
		})
		partyConfigPrompt:FireClient(player, true)
	elseif zone.status == "countdown" then
		if #zone.members >= zone.maxPlayers then
			return
		end
		table.insert(zone.members, player)
		playerZone[player] = zone
		warpPlayerIntoZone(player, zone, #zone.members)
		partyZoneState:FireClient(player, {
			cframe = zone.pad.CFrame,
			halfX = zone.pad.Size.X * 0.5 - 1.3,
			halfZ = zone.pad.Size.Z * 0.5 - 1.3,
		})
		if #zone.members >= zone.maxPlayers and zone.timeLeft > COUNTDOWN_FULL then
			zone.timeLeft = COUNTDOWN_FULL
		end
		updateBoard(zone)
	end
end

local function setupZone(model)
	local pad = model:FindFirstChild("FloorPad")
	if not pad then
		return
	end
	local board = pad:FindFirstChild("ZoneBillboard")
	local countLabel = board and board:FindFirstChild("CountLabel")
	local timerLabel = board and board:FindFirstChild("TimerLabel")
	if not countLabel or not timerLabel then
		return
	end

	local zone = {
		model = model,
		pad = pad,
		halfX = pad.Size.X * 0.52,
		halfZ = pad.Size.Z * 0.52,
		countLabel = countLabel,
		timerLabel = timerLabel,
		host = nil,
		members = {},
		maxPlayers = DEFAULT_MAX,
		status = "idle",
		timeLeft = 0,
		sessionId = 0,
	}
	table.insert(zones, zone)
	updateBoard(zone)

	local vol = model:FindFirstChild("TouchVolume") or pad
	vol.Touched:Connect(function(hit)
		local character = hit and hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player then
			tryEnterZone(player, zone)
		end
	end)
end

for _, child in ipairs(zonesFolder:GetChildren()) do
	if child:IsA("Model") then
		setupZone(child)
	end
end

-- ลูปตรวจเข้าโซน + กันคนในโซนหลุดออกนอกกรอบ (เดินเล่นข้างในได้อิสระ แต่ออกนอกกรอบไม่ได้)
task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local activeZone = playerZone[player]
				if not activeZone then
					for _, zone in ipairs(zones) do
						local rel = zone.pad.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) <= zone.halfX and math.abs(rel.Z) <= zone.halfZ and rel.Y >= -2 and rel.Y <= 10 then
							tryEnterZone(player, zone)
							break
						end
					end
				else
					-- เซิร์ฟเวอร์เช็กซ้ำกันหลุดกรอบ
					local pad = activeZone.pad
					local maxX = pad.Size.X * 0.5 - 1.1
					local maxZ = pad.Size.Z * 0.5 - 1.1
					local rel = pad.CFrame:PointToObjectSpace(root.Position)
					if math.abs(rel.X) > maxX + 0.8 or math.abs(rel.Z) > maxZ + 0.8 then
						local clamped = Vector3.new(
							math.clamp(rel.X, -maxX, maxX),
							math.max(rel.Y, 3.0),
							math.clamp(rel.Z, -maxZ, maxZ)
						)
						local worldPos = pad.CFrame:PointToWorldSpace(clamped)
						root.CFrame = CFrame.new(worldPos) * (root.CFrame - root.CFrame.Position)
					end
				end
			end
		end
		task.wait(0.12)
	end
end)

partyConfigSubmit.OnServerEvent:Connect(function(player, count)
	local zone = playerZone[player]
	if not zone or zone.host ~= player or zone.status ~= "configuring" then
		return
	end
	if typeof(count) ~= "number" then
		return
	end
	zone.maxPlayers = math.clamp(math.floor(count), 1, 6)
	partyConfigPrompt:FireClient(player, false)
	task.spawn(runCountdown, zone, zone.sessionId)
end)

partyLeaveEvent.OnServerEvent:Connect(function(player)
	removePlayerFromZone(player)
end)

Players.PlayerRemoving:Connect(function(player)
	rejoinCooldown[player] = nil
	local zone = playerZone[player]
	playerZone[player] = nil
	if not zone then
		return
	end
	local idx = table.find(zone.members, player)
	if idx then
		table.remove(zone.members, idx)
	end
	if #zone.members == 0 or (zone.status == "configuring" and zone.host == player) then
		resetZone(zone)
	else
		updateBoard(zone)
	end
end)

TeleportService.TeleportInitFailed:Connect(function(player, _result, msg)
	local zone = playerZone[player]
	lobbyNotice:FireClient(player, "Teleport failed: " .. tostring(msg))
	if zone then
		resetZone(zone)
	end
end)
