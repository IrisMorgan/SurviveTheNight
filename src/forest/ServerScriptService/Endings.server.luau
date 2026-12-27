-- Endings (Script)
-- Location: Place "Forest" > ServerScriptService
-- Implements ALL 6 Endings with harder distant scavenging + readable hints:
--   1. Rescue Signal    : Inspect Radio Blueprint at LabBunker + 6 Radio Parts at RadioTower + defend Helipad 1 night
--   2. River Escape     : Find the Hidden Boat along the winding river + 5 Fuel + 2 Paddles + 2 Engine Parts
--   3. Walk Out         : Collect 8 Map Pieces and reach HighwayExit (North) before nightfall
--   4. The Origin       : Insert 4 Lab Keycards at LabBunker (Southeast) and extract the Origin Viral Sample
--   5. Burn the Nest    : [Secret] Follow glowing red spore trail South to ZombieNest, pour 8 Fuel & ignite at Night
--   6. Forest Survivor  : Survive 100 Nights

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local BadgeService = game:GetService("BadgeService")

local TARGET_NIGHTS = 100
local LOBBY_PLACE_ID = 90620116842428
local ENDING_SCREEN_SECONDS = 15

local REQ_RADIO_PARTS = 6
local REQ_BOAT_FUEL = 5
local REQ_BOAT_PADDLES = 2
local REQ_BOAT_ENGINE = 2
local REQ_MAP_PIECES = 8
local REQ_KEYCARDS = 4
local REQ_NEST_FUEL = 8

local DATA_STORE_NAME = "SurviveTheNight_PlayerData_v1"
local dataStore = nil
pcall(function()
	dataStore = DataStoreService:GetDataStore(DATA_STORE_NAME)
end)

local phase = ReplicatedStorage:WaitForChild("Phase")
local nightNumber = ReplicatedStorage:WaitForChild("NightNumber")
local targetNights = ReplicatedStorage:WaitForChild("TargetNights")
targetNights.Value = TARGET_NIGHTS

local remotes = ReplicatedStorage:WaitForChild("GameRemotes")
local endingEvent = remotes:WaitForChild("ShowEnding")
local noticeEvent = remotes:WaitForChild("Notice")

local endingState = ReplicatedStorage:FindFirstChild("EndingState")
if not endingState then
	endingState = Instance.new("Configuration")
	endingState.Name = "EndingState"
	endingState.Parent = ReplicatedStorage
end

local inv = {
	RadioParts = 0,
	Fuel = 0,
	Paddles = 0,
	EngineParts = 0,
	MapPieces = 0,
	Keycards = 0,
}

local prog = {
	blueprintSeen = false,
	radioInstalled = 0,     -- /6
	helipadArmed = false,
	helipadDefended = false,
	boatFuel = 0,           -- /5
	boatPaddle = 0,         -- /2
	boatEngine = 0,         -- /2
	bunkerCards = 0,        -- /4
	bunkerOpened = false,
	nestFuel = 0,           -- /8
	nestBurning = false,
}

local activeObjectiveText = ""
local finished = false

local function syncState()
	endingState:SetAttribute("RadioParts", inv.RadioParts)
	endingState:SetAttribute("Fuel", inv.Fuel)
	endingState:SetAttribute("Paddles", inv.Paddles)
	endingState:SetAttribute("EngineParts", inv.EngineParts)
	endingState:SetAttribute("MapPieces", inv.MapPieces)
	endingState:SetAttribute("Keycards", inv.Keycards)
	endingState:SetAttribute("BlueprintSeen", prog.blueprintSeen)
	endingState:SetAttribute("RadioInstalled", prog.radioInstalled)
	endingState:SetAttribute("BoatFuel", prog.boatFuel)
	endingState:SetAttribute("BoatPaddles", prog.boatPaddle)
	endingState:SetAttribute("BoatEngine", prog.boatEngine)
	endingState:SetAttribute("BunkerCards", prog.bunkerCards)
	endingState:SetAttribute("NestFuel", prog.nestFuel)
	endingState:SetAttribute("Objective", activeObjectiveText)
end
syncState()

local function setObjective(text)
	activeObjectiveText = text or ""
	syncState()
end

local function unlockLobbyAchievementForAll(achId, displayName)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			local unlockedNow = false
			if dataStore then
				pcall(function()
					dataStore:UpdateAsync("u_" .. player.UserId, function(old)
						local data = type(old) == "table" and old or {
							amethyst = 0,
							ownedClasses = { Survivor = true },
							equippedClass = "Survivor",
							unlockedAch = { FirstCamp = true },
							claimedAch = {},
						}
						if type(data.unlockedAch) ~= "table" then
							data.unlockedAch = { FirstCamp = true }
						end
						if not data.unlockedAch[achId] then
							data.unlockedAch[achId] = true
							unlockedNow = true
						end
						return data
					end)
				end)
			end
			if unlockedNow and player.Parent then
				noticeEvent:FireClient(player, ("Achievement Unlocked: %s! Claim in Lobby"):format(displayName))
			end
		end)
	end
end

local function finishGame(title, body, badgeId)
	if finished then
		return
	end
	finished = true
	setObjective("ESCAPED: " .. title)
	endingEvent:FireAllClients(title, body)

	if badgeId and badgeId ~= 0 then
		for _, player in ipairs(Players:GetPlayers()) do
			pcall(function()
				BadgeService:AwardBadge(player.UserId, badgeId)
			end)
		end
	end

	task.wait(ENDING_SCREEN_SECONDS)
	pcall(function()
		TeleportService:TeleportAsync(LOBBY_PLACE_ID, Players:GetPlayers())
	end)
end

-- =========================================================================
-- 1. KEY ITEM WORLD PICKUPS + BUNKER RADIO BLUEPRINT
-- =========================================================================

local hookedPickups = {}
local function hookKeyPickup(tag, invKey, label)
	local function attach(part)
		if hookedPickups[part] or not part:IsA("BasePart") then
			return
		end
		hookedPickups[part] = true
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Pick Up " .. label
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function(player)
			if finished then
				return
			end
			inv[invKey] += 1
			syncState()
			noticeEvent:FireAllClients(("%s found %s! (Team total: %d)"):format(player.DisplayName, label, inv[invKey]))
			if invKey == "MapPieces" and inv.MapPieces == REQ_MAP_PIECES then
				setObjective("MAP COMPLETE: Reach Highway 9 Exit (North) before dark!")
				noticeEvent:FireAllClients("All 8 Map Pieces collected! Escape at Highway 9 Exit (North) during Day or Dusk!")
			end
			part:Destroy()
		end)
	end
	for _, p in ipairs(CollectionService:GetTagged(tag)) do
		attach(p)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
end

hookKeyPickup("RadioPartSpawn", "RadioParts", "Radio Part")
hookKeyPickup("FuelSpawn", "Fuel", "Fuel Can")
hookKeyPickup("PaddleSpawn", "Paddles", "Boat Paddle")
hookKeyPickup("EnginePartSpawn", "EngineParts", "Boat Engine Part")
hookKeyPickup("MapPieceSpawn", "MapPieces", "Map Piece")
hookKeyPickup("KeycardSpawn", "Keycards", "Lab Keycard")

-- Radio Blueprint in LabBunker (required before repairing RadioTower!)
local radioPromptRef = nil
local function hookBlueprint(part)
	if hookedPickups[part] or not part:IsA("BasePart") then
		return
	end
	hookedPickups[part] = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Inspect Radio Blueprint"
	prompt.ObjectText = "Bunker Blueprint"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if finished then
			return
		end
		if not prog.blueprintSeen then
			prog.blueprintSeen = true
			syncState()
			prompt.ActionText = "Radio Blueprint Studied"
			if radioPromptRef and not prog.helipadArmed then
				radioPromptRef.ActionText = ("Install Radio Part (%d/%d)"):format(prog.radioInstalled, REQ_RADIO_PARTS)
			end
			setObjective("BLUEPRINT FOUND: Repair the Radio Tower (Southwest) with 6 Radio Parts!")
			noticeEvent:FireAllClients(("%s studied the Bunker Radio Blueprint! You can now repair the Radio Tower!"):format(player.DisplayName))
		else
			noticeEvent:FireClient(player, "Blueprint already studied! Bring 6 Radio Parts to the Southwest Radio Tower.")
		end
	end)
end
for _, p in ipairs(CollectionService:GetTagged("BlueprintSpawn")) do
	hookBlueprint(p)
end
CollectionService:GetInstanceAddedSignal("BlueprintSpawn"):Connect(hookBlueprint)

-- =========================================================================
-- 2. INTERACTABLE ENDING LANDMARKS
-- =========================================================================

local function makeLandmarkPrompt(parentPart, actionText, objectText, holdSec)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = actionText
	p.ObjectText = objectText
	p.HoldDuration = holdSec or 0.5
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.Parent = parentPart
	return p
end

local helipadPrompt = nil
local helipadCenter = nil

local function setupLandmarks()
	while not workspace:GetAttribute("PropsReady") do
		task.wait(0.2)
	end
	local landmarks = workspace:FindFirstChild("SpecialLandmarks")
	if not landmarks then
		return
	end

	-- ENDING 1: RESCUE SIGNAL (Bunker Blueprint + 6 Radio Parts at RadioTower + Helipad 1 Night)
	local radioTower = landmarks:FindFirstChild("RadioTower")
	local helipad = landmarks:FindFirstChild("Helipad")
	if helipad then
		local pad = helipad:FindFirstChild("Pad") or helipad:FindFirstChildWhichIsA("BasePart")
		if pad then
			helipadCenter = pad.Position
			helipadPrompt = makeLandmarkPrompt(pad, "Repair Radio Tower First", "Helipad (Northeast)", 1)
			helipadPrompt.Triggered:Connect(function(player)
				if finished then
					return
				end
				if not prog.helipadArmed then
					noticeEvent:FireClient(player, "Hint: Study the Radio Blueprint at Lab Bunker (SE), then bring 6 Radio Parts to Radio Tower (SW)!")
				elseif not prog.helipadDefended then
					noticeEvent:FireClient(player, "Survive 1 full night until dawn for the rescue helicopter!")
				else
					finishGame(
						"Rescue Signal",
						"The rescue helicopter touches down through the fog!\nYour team boards just as the horde closes in.",
						0
					)
				end
			end)
		end
	end

	if radioTower then
		local base = radioTower:FindFirstChild("BasePad") or radioTower:FindFirstChildWhichIsA("BasePart")
		if base then
			local rp = makeLandmarkPrompt(base, "Need Bunker Blueprint First", "Radio Tower (Southwest)", 1)
			radioPromptRef = rp
			rp.Triggered:Connect(function(player)
				if finished then
					return
				end
				if prog.helipadArmed then
					noticeEvent:FireClient(player, "Distress signal active! Defend the Northeast Helipad for 1 night!")
					return
				end
				if not prog.blueprintSeen then
					noticeEvent:FireClient(player, "Wiring is too complex! Hint: Inspect the Radio Blueprint near the Lab Bunker (Southeast) first.")
					return
				end
				if inv.RadioParts <= 0 then
					noticeEvent:FireClient(player, ("Need %d Radio Parts (%d/%d installed). Hint: Search distant villages, cabins & woods."):format(REQ_RADIO_PARTS, prog.radioInstalled, REQ_RADIO_PARTS))
					return
				end
				local needed = REQ_RADIO_PARTS - prog.radioInstalled
				local used = math.min(needed, inv.RadioParts)
				inv.RadioParts -= used
				prog.radioInstalled += used
				syncState()
				if prog.radioInstalled >= REQ_RADIO_PARTS then
					prog.helipadArmed = true
					rp.ActionText = "Distress Signal Active!"
					if helipadPrompt then
						helipadPrompt.ActionText = "Defend Helipad Until Dawn"
					end
					setObjective("RESCUE SIGNAL SENT: Survive 1 night & defend the Helipad (Northeast)!")
					noticeEvent:FireAllClients("RADIO REPAIRED! Rescue helicopter inbound — defend the Northeast Helipad through 1 night!")
				else
					rp.ActionText = ("Install Radio Part (%d/%d)"):format(prog.radioInstalled, REQ_RADIO_PARTS)
					noticeEvent:FireAllClients(("Radio Tower repaired (%d/%d parts)!"):format(prog.radioInstalled, REQ_RADIO_PARTS))
				end
			end)
		end
	end

	-- ENDING 2: RIVER ESCAPE (Hidden Boat spawned at a random stretch of the winding river!)
	-- Leave a helpful clue on the empty RiverDock pier pointing players to search along the riverbanks
	local oldDock = landmarks:FindFirstChild("RiverDock")
	if oldDock then
		local pier = oldDock:FindFirstChild("Pier") or oldDock:FindFirstChildWhichIsA("BasePart")
		local oldHull = oldDock:FindFirstChild("BoatHull")
		if oldHull and landmarks:FindFirstChild("HiddenRiverBoat") then
			oldHull:Destroy()
		end
		if pier and landmarks:FindFirstChild("HiddenRiverBoat") then
			local cluePrompt = makeLandmarkPrompt(pier, "Read Dock Note", "Empty River Dock", 0)
			cluePrompt.Triggered:Connect(function(player)
				noticeEvent:FireClient(player, "Dock Note: 'The boat drifted downriver! Follow the winding riverbanks to find it.'")
			end)
		end
	end

	local hiddenBoat = landmarks:FindFirstChild("HiddenRiverBoat") or oldDock
	if hiddenBoat then
		local boat = hiddenBoat:FindFirstChild("BoatHull") or hiddenBoat.PrimaryPart or hiddenBoat:FindFirstChildWhichIsA("BasePart")
		if boat then
			local bp = makeLandmarkPrompt(
				boat,
				("Repair Boat (Fuel 0/%d, Paddle 0/%d, Engine 0/%d)"):format(REQ_BOAT_FUEL, REQ_BOAT_PADDLES, REQ_BOAT_ENGINE),
				"Hidden River Boat",
				1
			)
			local function refreshBoatPrompt()
				if prog.boatFuel >= REQ_BOAT_FUEL and prog.boatPaddle >= REQ_BOAT_PADDLES and prog.boatEngine >= REQ_BOAT_ENGINE then
					bp.ActionText = "Escape by Boat!"
				else
					bp.ActionText = ("Repair Boat (Fuel %d/%d, Paddle %d/%d, Engine %d/%d)"):format(
						prog.boatFuel, REQ_BOAT_FUEL,
						prog.boatPaddle, REQ_BOAT_PADDLES,
						prog.boatEngine, REQ_BOAT_ENGINE
					)
				end
			end
			bp.Triggered:Connect(function(player)
				if finished then
					return
				end
				if prog.boatFuel >= REQ_BOAT_FUEL and prog.boatPaddle >= REQ_BOAT_PADDLES and prog.boatEngine >= REQ_BOAT_ENGINE then
					finishGame(
						"River Escape",
						"The rebuilt engine roars to life along the misty riverbank.\nYou steer the hidden boat down the dark current to freedom.",
						0
					)
					return
				end
				local delivered = false
				if prog.boatFuel < REQ_BOAT_FUEL and inv.Fuel > 0 then
					local use = math.min(REQ_BOAT_FUEL - prog.boatFuel, inv.Fuel)
					inv.Fuel -= use
					prog.boatFuel += use
					delivered = true
				end
				if prog.boatPaddle < REQ_BOAT_PADDLES and inv.Paddles > 0 then
					local use = math.min(REQ_BOAT_PADDLES - prog.boatPaddle, inv.Paddles)
					inv.Paddles -= use
					prog.boatPaddle += use
					delivered = true
				end
				if prog.boatEngine < REQ_BOAT_ENGINE and inv.EngineParts > 0 then
					local use = math.min(REQ_BOAT_ENGINE - prog.boatEngine, inv.EngineParts)
					inv.EngineParts -= use
					prog.boatEngine += use
					delivered = true
				end
				if not delivered then
					noticeEvent:FireClient(player, ("Need Fuel %d/%d, Paddles %d/%d, Engine %d/%d. Hint: Search Gas Stations, Cabins & distant villages!"):format(
						prog.boatFuel, REQ_BOAT_FUEL,
						prog.boatPaddle, REQ_BOAT_PADDLES,
						prog.boatEngine, REQ_BOAT_ENGINE
					))
					return
				end
				syncState()
				refreshBoatPrompt()
				if prog.boatFuel >= REQ_BOAT_FUEL and prog.boatPaddle >= REQ_BOAT_PADDLES and prog.boatEngine >= REQ_BOAT_ENGINE then
					setObjective("BOAT REPAIRED: Launch the Hidden River Boat to escape!")
					noticeEvent:FireAllClients("Hidden River Boat fully repaired! Press E at the boat to escape!")
				else
					noticeEvent:FireAllClients(("Boat progress: Fuel %d/%d, Paddles %d/%d, Engine %d/%d"):format(
						prog.boatFuel, REQ_BOAT_FUEL,
						prog.boatPaddle, REQ_BOAT_PADDLES,
						prog.boatEngine, REQ_BOAT_ENGINE
					))
				end
			end)
		end
	end

	-- ENDING 3: WALK OUT (HighwayExit — 8 Map Pieces + Daytime/Dusk)
	local highway = landmarks:FindFirstChild("HighwayExit")
	if highway then
		local gate = highway:FindFirstChild("ExitGate") or highway.PrimaryPart or highway:FindFirstChildWhichIsA("BasePart")
		if gate then
			local hp = makeLandmarkPrompt(gate, ("Walk Out (Need %d Map Pieces)"):format(REQ_MAP_PIECES), "Highway 9 Exit (North)", 1)
			hp.Triggered:Connect(function(player)
				if finished then
					return
				end
				if inv.MapPieces < REQ_MAP_PIECES then
					noticeEvent:FireClient(player, ("Need %d Map Pieces (%d/%d found). Hint: Search distant forest clearings, tents & cabins!"):format(REQ_MAP_PIECES, inv.MapPieces, REQ_MAP_PIECES))
					return
				end
				if phase.Value == "Night" then
					noticeEvent:FireClient(player, "The highway is overrun in the dark! Escape during Day or Dusk.")
					return
				end
				finishGame(
					"Walk Out",
					"With all 8 map pieces assembled, you slip past the rusted northern highway gate before dark.\nCivilization lies just beyond the treeline.",
					0
				)
			end)
		end
	end

	-- ENDING 4: THE ORIGIN (LabBunker — 4 Keycards -> Open BlastDoor -> Extract Sample)
	local labBunker = landmarks:FindFirstChild("LabBunker")
	if labBunker then
		local door = labBunker:FindFirstChild("BlastDoor") or labBunker:FindFirstChild("BunkerBody") or labBunker:FindFirstChildWhichIsA("BasePart")
		if door then
			local lp = makeLandmarkPrompt(door, ("Insert Keycards (0/%d)"):format(REQ_KEYCARDS), "Lab Bunker (Southeast)", 1)
			lp.Triggered:Connect(function(player)
				if finished then
					return
				end
				if prog.bunkerOpened then
					finishGame(
						"The Origin",
						"You unlock the subterranean vault and recover the original viral containment sample.\nNow the world knows what really happened in these woods.",
						0
					)
					return
				end
				if inv.Keycards <= 0 then
					noticeEvent:FireClient(player, ("Need %d Lab Keycards (%d/%d inserted). Hint: Look for glowing green cards in distant villages & cabins!"):format(REQ_KEYCARDS, prog.bunkerCards, REQ_KEYCARDS))
					return
				end
				local use = math.min(REQ_KEYCARDS - prog.bunkerCards, inv.Keycards)
				inv.Keycards -= use
				prog.bunkerCards += use
				syncState()
				if prog.bunkerCards >= REQ_KEYCARDS then
					prog.bunkerOpened = true
					door.Color = Color3.fromRGB(62, 224, 118)
					door.CanCollide = false
					door.Transparency = 0.65
					lp.ActionText = "Extract Origin Sample"
					setObjective("LAB BUNKER UNLOCKED: Extract the Viral Sample inside!")
					noticeEvent:FireAllClients("Lab Bunker unlocked! Extract the Origin Sample!")
				else
					lp.ActionText = ("Insert Keycards (%d/%d)"):format(prog.bunkerCards, REQ_KEYCARDS)
					noticeEvent:FireAllClients(("Lab Keycard inserted (%d/%d)!"):format(prog.bunkerCards, REQ_KEYCARDS))
				end
			end)
		end
	end

	-- ENDING 5 [SECRET]: BURN THE NEST (ZombieNest — 8 Fuel + Ignite at Night)
	local nest = landmarks:FindFirstChild("ZombieNest")
	if nest then
		local core = nest:FindFirstChild("NestCore") or nest.PrimaryPart or nest:FindFirstChildWhichIsA("BasePart")
		if core then
			local np = makeLandmarkPrompt(core, ("Pour Fuel on Nest (0/%d)"):format(REQ_NEST_FUEL), "Giant Infected Nest (Deep South)", 1)
			np.Triggered:Connect(function(player)
				if finished or prog.nestBurning then
					return
				end
				if prog.nestFuel < REQ_NEST_FUEL then
					if inv.Fuel <= 0 then
						noticeEvent:FireClient(player, ("Bring %d Fuel Cans to douse the Nest (%d/%d poured). Hint: Search Gas Stations, camps & cabins!"):format(REQ_NEST_FUEL, prog.nestFuel, REQ_NEST_FUEL))
						return
					end
					local use = math.min(REQ_NEST_FUEL - prog.nestFuel, inv.Fuel)
					inv.Fuel -= use
					prog.nestFuel += use
					syncState()
					if prog.nestFuel >= REQ_NEST_FUEL then
						np.ActionText = "Ignite the Nest! (Night Only)"
						setObjective("NEST DOUSED: Ignite the Giant Nest Tree at Night!")
						noticeEvent:FireAllClients("The Infected Nest is soaked in fuel! Ignite it during Night!")
					else
						np.ActionText = ("Pour Fuel on Nest (%d/%d)"):format(prog.nestFuel, REQ_NEST_FUEL)
						noticeEvent:FireAllClients(("Poured fuel on the Nest (%d/%d)!"):format(prog.nestFuel, REQ_NEST_FUEL))
					end
					return
				end

				if phase.Value ~= "Night" then
					noticeEvent:FireClient(player, "The Nest only opens its core at Night! Wait until Nightfall to burn it.")
					return
				end

				prog.nestBurning = true
				np.Enabled = false
				setObjective("BURNING THE NEST: Hold on as the inferno consumes the forest!")
				noticeEvent:FireAllClients("THE NEST IS BURNING! Screams echo across the entire forest!")

				local blaze = Instance.new("Fire")
				blaze.Size = 28
				blaze.Heat = 22
				blaze.Color = Color3.fromRGB(255, 112, 24)
				blaze.SecondaryColor = Color3.fromRGB(255, 24, 24)
				blaze.Parent = core

				local hordeEv = ServerStorage:FindFirstChild("HordeAlertEvent")
				if hordeEv then
					hordeEv:Fire(core.Position, 12)
				end

				task.delay(6, function()
					finishGame(
						"Burn the Nest (Secret Ending)",
						"Flames engulf the ancient infected tree as the night sky turns crimson.\nWith the nest reduced to ash, the forest finally falls silent.",
						0
					)
				end)
			end)
		end
	end
end

task.spawn(setupLandmarks)

-- =========================================================================
-- 3. NIGHT/DAWN MILESTONES, SURVIVOR CLASS QUESTS & HELIPAD DEFENSE
-- =========================================================================

phase.Changed:Connect(function(value)
	if finished then
		return
	end

	if value == "Night" and prog.helipadArmed and not prog.helipadDefended and helipadCenter then
		noticeEvent:FireAllClients("RESCUE NIGHT! Defend the Northeast Helipad until dawn!")
		local hordeEv = ServerStorage:FindFirstChild("HordeAlertEvent")
		if hordeEv then
			hordeEv:Fire(helipadCenter, 10)
		end
		return
	end

	if value ~= "Day" then
		return
	end

	-- Award SurviveNight quest progress (levels up Survivor class!)
	local progressEv = ServerStorage:FindFirstChild("ClassProgressEvent")
	if progressEv then
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and not c:GetAttribute("Downed") then
				progressEv:Fire(p, "SurviveNight", 1)
			end
		end
	end

	if prog.helipadArmed and not prog.helipadDefended then
		prog.helipadDefended = true
		if helipadPrompt then
			helipadPrompt.ActionText = "Board Rescue Helicopter!"
		end
		setObjective("HELICOPTER ARRIVED: Board at the Helipad (Northeast)!")
		if helipadCenter then
			for _, p in ipairs(Players:GetPlayers()) do
				local c = p.Character
				local r = c and c:FindFirstChild("HumanoidRootPart")
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 and not c:GetAttribute("Downed") then
					if (r.Position - helipadCenter).Magnitude <= 140 then
						finishGame(
							"Rescue Signal",
							"You held the Helipad through the nightmare!\nA rescue chopper descends through the morning mist and lifts you to safety.",
							0
						)
						return
					end
				end
			end
		end
		noticeEvent:FireAllClients("The rescue helicopter has arrived at the Helipad! Press E there to escape!")
	end

	local nightsSurvived = nightNumber.Value
	if nightsSurvived == 1 then
		unlockLobbyAchievementForAll("Survive1", "First Dawn")
	elseif nightsSurvived == 10 then
		unlockLobbyAchievementForAll("Survive10", "Forest Veteran")
	elseif nightsSurvived >= TARGET_NIGHTS then
		unlockLobbyAchievementForAll("Survive100", "100-Night Legend")
		finishGame(
			"Forest Survivor",
			("You survived all %d nights!\nYour camp in the deep forest has become a new home."):format(TARGET_NIGHTS),
			0
		)
	end
end)
