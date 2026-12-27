-- LobbyClient (LocalScript)
-- วางที่: Place "Lobby" > StarterPlayer > StarterPlayerScripts

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
player.CameraMaxZoomDistance = 68
player.CameraMinZoomDistance = 4
local remotes = ReplicatedStorage:WaitForChild("LobbyRemotes")
local economyAction = remotes:WaitForChild("EconomyAction")
local economyState = remotes:WaitForChild("EconomyState")
local openClassShopEvent = remotes:WaitForChild("OpenClassShop")
local partyConfigPrompt = remotes:WaitForChild("PartyConfigPrompt")
local partyConfigSubmit = remotes:WaitForChild("PartyConfigSubmit")
local partyLeaveEvent = remotes:WaitForChild("PartyLeave")
local partyZoneState = remotes:WaitForChild("PartyZoneState")
local partyTeleportFade = remotes:WaitForChild("PartyTeleportFade")
local lobbyNotice = remotes:WaitForChild("LobbyNotice")

local iconIdValue = ReplicatedStorage:FindFirstChild("AmethystIconId")

local COLORS = {
	panel = Color3.fromRGB(22, 20, 30),
	card = Color3.fromRGB(34, 30, 46),
	purple = Color3.fromRGB(178, 76, 255),
	purpleDark = Color3.fromRGB(108, 42, 178),
	yellow = Color3.fromRGB(250, 204, 21),
	green = Color3.fromRGB(58, 224, 96),
	red = Color3.fromRGB(222, 48, 54),
	gray = Color3.fromRGB(70, 68, 82),
	text = Color3.fromRGB(248, 244, 255),
	subtext = Color3.fromRGB(190, 182, 208),
}

local function make(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

local function addStroke(parent, color, thickness)
	return make("UIStroke", {
		Color = color or Color3.new(0, 0, 0),
		Thickness = thickness or 2.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function addTextStroke(parent, color, thickness)
	return make("UIStroke", {
		Color = color or Color3.new(0, 0, 0),
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	}, parent)
end

local function addCorner(parent, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

local gui = make("ScreenGui", {
	Name = "SurviveLobbyGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
}, player:WaitForChild("PlayerGui"))

-- Responsive UIScale helper (auto-scales cleanly for Mobile & Desktop!)
local scaledObjects = {}
local function attachResponsiveScale(obj, minScale, refHeight)
	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = obj
	table.insert(scaledObjects, { scale = sc, min = minScale or 0.52, ref = refHeight or 760 })
	return sc
end

local function updateResponsiveScales()
	local cam = workspace.CurrentCamera
	local vh = cam and cam.ViewportSize.Y or 800
	for _, entry in ipairs(scaledObjects) do
		entry.scale.Scale = math.clamp(vh / entry.ref, entry.min, 1.0)
	end
end

task.spawn(function()
	while not workspace.CurrentCamera do
		task.wait(0.05)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScales)
	updateResponsiveScales()
end)


-- =========================================================================
-- 1. LEFT HUD (NO BACKGROUNDS, LARGE CARTOON FREDOKAONE FONT)
-- =========================================================================

local leftHud = make("Frame", {
	Name = "LeftHud",
	Size = UDim2.fromOffset(124, 210),
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.44, 0),
	BackgroundTransparency = 1,
}, gui)
attachResponsiveScale(leftHud, 0.54, 780)

local function makeFloatingIconButton(name, labelText, emoji, posY)
	local btn = make("TextButton", {
		Name = name,
		Size = UDim2.fromOffset(118, 92),
		Position = UDim2.fromOffset(0, posY),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, leftHud)

	local icon = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 62),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = emoji,
		TextSize = 54,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.new(1, 1, 1),
	}, btn)

	local lbl = make("TextLabel", {
		Size = UDim2.new(1, 16, 0, 32),
		Position = UDim2.new(0, -8, 1, -30),
		BackgroundTransparency = 1,
		Text = labelText,
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		TextColor3 = Color3.new(1, 1, 1),
	}, btn)
	addTextStroke(lbl, Color3.new(0, 0, 0), 3.2)

	btn.MouseEnter:Connect(function()
		TweenService:Create(icon, TweenInfo.new(0.12), { TextSize = 60 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(icon, TweenInfo.new(0.12), { TextSize = 54 }):Play()
	end)
	return btn
end

local classesBtn = makeFloatingIconButton("ClassesBtn", "classes", "⚔️", 0)
local achieveBtn = makeFloatingIconButton("AchieveBtn", "achievement", "🏅", 104)

local achBadge = make("TextLabel", {
	Size = UDim2.fromOffset(26, 26),
	Position = UDim2.new(0.5, 16, 0, 2),
	BackgroundColor3 = Color3.fromRGB(235, 58, 68),
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 16,
	Text = "!",
	Visible = false,
}, achieveBtn)
addCorner(achBadge, 13)
addStroke(achBadge, Color3.new(0, 0, 0), 2.5)

-- มุมซ้ายล่าง: อเมทิสต์ (ไม่มีพื้นหลัง ไม่มีข้อความ มีแค่รูปอเมทิสต์ + ตัวเลข + ปุ่ม + สีเขียว)
local currencyWrap = make("Frame", {
	Name = "AmethystHUD",
	Size = UDim2.fromOffset(72, 72),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 12, 1, -10),
	BackgroundTransparency = 1,
}, gui)
attachResponsiveScale(currencyWrap, 0.58, 760)

local amethystImg = make("ImageLabel", {
	Name = "AmethystImage",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = "",
	ScaleType = Enum.ScaleType.Fit,
	Visible = false,
	ZIndex = 2,
}, currencyWrap)

local fallbackCluster = make("Frame", {
	Name = "FallbackAmethyst",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, currencyWrap)

local function shard(w, h, px, py, rot, col, z)
	local f = make("Frame", {
		Size = UDim2.fromOffset(w, h),
		Position = UDim2.fromOffset(px, py),
		Rotation = rot,
		BackgroundColor3 = col,
		ZIndex = z,
	}, fallbackCluster)
	addCorner(f, 6)
	addStroke(f, Color3.fromRGB(24, 6, 40), 2.5)
	return f
end
shard(20, 39, 10, 26, -28, Color3.fromRGB(132, 38, 214), 2)
shard(20, 39, 46, 26, 28, Color3.fromRGB(132, 38, 214), 2)
shard(26, 54, 25, 9, 0, Color3.fromRGB(178, 68, 255), 3)
shard(15, 29, 18, 34, -14, Color3.fromRGB(204, 114, 255), 4)
shard(15, 29, 43, 34, 14, Color3.fromRGB(162, 54, 238), 4)

local DEFAULT_AMETHYST_ICON = "rbxassetid://91120331642779"

local function syncAmethystIcon()
	local id = iconIdValue and iconIdValue.Value or ""
	if id == "" then
		id = DEFAULT_AMETHYST_ICON
	elseif not string.find(id, "rbxassetid://") and tonumber(id) then
		id = "rbxassetid://" .. id
	end
	amethystImg.Image = id
	amethystImg.Visible = true
	fallbackCluster.Visible = false
end
syncAmethystIcon()
if iconIdValue then
	iconIdValue.Changed:Connect(syncAmethystIcon)
end

local amethystCountLabel = make("TextLabel", {
	Size = UDim2.new(1, 20, 0, 36),
	Position = UDim2.new(0, -10, 0.5, -16),
	BackgroundTransparency = 1,
	Text = "0",
	Font = Enum.Font.FredokaOne,
	TextSize = 30,
	TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 6,
}, currencyWrap)
addTextStroke(amethystCountLabel, Color3.new(0, 0, 0), 3.2)

local plusBtn = make("TextButton", {
	Name = "TopUpPlusBtn",
	Size = UDim2.fromOffset(34, 34),
	Position = UDim2.new(0, -5, 1, -30),
	BackgroundTransparency = 1,
	Text = "+",
	Font = Enum.Font.FredokaOne,
	TextSize = 38,
	TextColor3 = COLORS.green,
	ZIndex = 8,
}, currencyWrap)
addTextStroke(plusBtn, Color3.new(0, 0, 0), 3.2)

-- แจ้งเตือนด้านบน
local noticeLabel = make("TextLabel", {
	Size = UDim2.new(0, 560, 0, 36),
	Position = UDim2.new(0.5, -280, 0, 56),
	BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne,
	TextSize = 22,
	TextColor3 = Color3.fromRGB(235, 178, 255),
	Text = "",
}, gui)
addTextStroke(noticeLabel, Color3.new(0, 0, 0), 2.5)

local noticeCounter = 0
lobbyNotice.OnClientEvent:Connect(function(msg)
	noticeCounter += 1
	local myId = noticeCounter
	noticeLabel.Text = msg
	task.delay(3.5, function()
		if noticeCounter == myId then
			noticeLabel.Text = ""
		end
	end)
end)

-- =========================================================================
-- 2. RED "ออก" (EXIT) BUTTON AT BOTTOM-CENTER WHEN INSIDE A TELEPORT ZONE
-- =========================================================================

local exitZoneBtn = make("TextButton", {
	Name = "ExitPartyZoneBtn",
	Size = UDim2.fromOffset(168, 48),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	BackgroundColor3 = COLORS.red,
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 28,
	Text = "Exit",
	Visible = false,
	ZIndex = 20,
}, gui)
addCorner(exitZoneBtn, 12)
addStroke(exitZoneBtn, Color3.fromRGB(18, 18, 22), 4)
addTextStroke(exitZoneBtn, Color3.new(0, 0, 0), 2.5)
attachResponsiveScale(exitZoneBtn, 0.68, 700)

exitZoneBtn.MouseButton1Click:Connect(function()
	partyLeaveEvent:FireServer()
end)

-- =========================================================================
-- 3. MODALS: CLASS SHOP, ACHIEVEMENTS, AND TOP-UP STORE (+)
-- =========================================================================

local function makeModal(name, titleText, accentColor)
	local panel = make("Frame", {
		Name = name,
		Size = UDim2.fromOffset(500, 390),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundColor3 = COLORS.panel,
		Visible = false,
		ZIndex = 10,
	}, gui)
	attachResponsiveScale(panel, 0.58, 620)
	addCorner(panel, 16)
	addStroke(panel, accentColor, 3)

	local t = make("TextLabel", {
		Size = UDim2.new(1, -60, 0, 46),
		Position = UDim2.fromOffset(18, 6),
		BackgroundTransparency = 1,
		Text = titleText,
		Font = Enum.Font.FredokaOne,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = accentColor,
		ZIndex = 11,
	}, panel)
	addTextStroke(t, Color3.new(0, 0, 0), 2)

	local closeBtn = make("TextButton", {
		Size = UDim2.fromOffset(38, 38),
		Position = UDim2.new(1, -46, 0, 8),
		BackgroundColor3 = Color3.fromRGB(215, 48, 56),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		Text = "X",
		ZIndex = 12,
	}, panel)
	addCorner(closeBtn, 10)
	addStroke(closeBtn, Color3.new(0, 0, 0), 2)
	addTextStroke(closeBtn, Color3.new(0, 0, 0), 2)
	closeBtn.MouseButton1Click:Connect(function()
		panel.Visible = false
	end)

	local scroll = make("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -68),
		Position = UDim2.fromOffset(12, 56),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ZIndex = 11,
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	return panel, scroll
end

local classModal, classList = makeModal("ClassShopModal", "CLASS SHOP", COLORS.purple)
local achModal, achList = makeModal("AchievementModal", "ACHIEVEMENTS", COLORS.yellow)
local topupModal, topupList = makeModal("TopUpModal", "AMETHYST SHOP", COLORS.green)

local TOPUP_PACKS = {
	{ id = "Pack50",   amount = 50,   robux = 49,  tag = "Starter" },
	{ id = "Pack150",  amount = 150,  robux = 129, tag = "Popular" },
	{ id = "Pack400",  amount = 400,  robux = 299, tag = "Best Value" },
	{ id = "Pack1000", amount = 1000, robux = 699, tag = "Mega +25%" },
}
for i, pack in ipairs(TOPUP_PACKS) do
	local card = make("Frame", {
		Size = UDim2.new(1, -8, 0, 72),
		BackgroundColor3 = COLORS.card,
		LayoutOrder = i,
		ZIndex = 12,
	}, topupList)
	addCorner(card, 12)
	addStroke(card, COLORS.purple, 2)

	make("TextLabel", {
		Size = UDim2.new(1, -155, 0, 30),
		Position = UDim2.fromOffset(16, 10),
		BackgroundTransparency = 1,
		Text = ("+%d Amethyst"):format(pack.amount),
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(224, 168, 255),
		ZIndex = 13,
	}, card)

	make("TextLabel", {
		Size = UDim2.new(1, -155, 0, 22),
		Position = UDim2.fromOffset(16, 40),
		BackgroundTransparency = 1,
		Text = pack.tag,
		Font = Enum.Font.FredokaOne,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.subtext,
		ZIndex = 13,
	}, card)

	local buyBtn = make("TextButton", {
		Size = UDim2.fromOffset(128, 44),
		Position = UDim2.new(1, -142, 0.5, -22),
		BackgroundColor3 = COLORS.green,
		TextColor3 = Color3.fromRGB(16, 28, 18),
		Font = Enum.Font.FredokaOne,
		TextSize = 19,
		Text = ("R$ %d"):format(pack.robux),
		ZIndex = 13,
	}, card)
	addCorner(buyBtn, 10)
	buyBtn.MouseButton1Click:Connect(function()
		economyAction:FireServer("PromptTopUp", pack.id)
	end)
end

local function closeAllModals()
	classModal.Visible = false
	achModal.Visible = false
	topupModal.Visible = false
end

classesBtn.MouseButton1Click:Connect(function()
	local open = not classModal.Visible
	closeAllModals()
	classModal.Visible = open
end)

achieveBtn.MouseButton1Click:Connect(function()
	local open = not achModal.Visible
	closeAllModals()
	achModal.Visible = open
end)

plusBtn.MouseButton1Click:Connect(function()
	local open = not topupModal.Visible
	closeAllModals()
	topupModal.Visible = open
end)

openClassShopEvent.OnClientEvent:Connect(function()
	closeAllModals()
	classModal.Visible = true
end)

local function clearList(scroll)
	for _, c in ipairs(scroll:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
end

economyState.OnClientEvent:Connect(function(state)
	amethystCountLabel.Text = tostring(state.amethyst or 0)

	clearList(classList)
	local classes = state.classes or {}
	table.sort(classes, function(a, b) return (a.order or 0) < (b.order or 0) end)
	for _, info in ipairs(classes) do
		local owned = state.ownedClasses and state.ownedClasses[info.id]
		local equipped = state.equippedClass == info.id
		local lv = (state.classLevels and state.classLevels[info.id]) or 1
		local prog = (state.classProgress and state.classProgress[info.id]) or 0
		local hunterWeapon = state.hunterWeapon or ""
		local switchCost = state.hunterSwitchCost or 100
		local isHunterOwned = (info.id == "Hunter" and owned)

		local displayName = info.name
		if info.id == "Hunter" and hunterWeapon ~= "" then
			displayName = hunterWeapon .. " Hunter"
		end

		local levels = info.levels or {}
		local currentPerk = levels[lv] or info.desc or ""
		local questText = ""
		if lv == 1 then
			questText = ("Quest (%s: %d/%d) -> %s"):format(info.questLabel or "Progress", math.min(prog, info.lv2Req or 30), info.lv2Req or 30, levels[2] or "Lv.2 Upgrade")
		elseif lv == 2 then
			questText = ("Quest (%s: %d/%d) -> %s"):format(info.questLabel or "Progress", math.min(prog, info.lv3Req or 80), info.lv3Req or 80, levels[3] or "Lv.3 Upgrade")
		else
			questText = "MAX LEVEL — All class perks unlocked!"
		end

		local cardHeight = isHunterOwned and 152 or 98
		local card = make("Frame", {
			Size = UDim2.new(1, -8, 0, cardHeight),
			BackgroundColor3 = COLORS.card,
			LayoutOrder = info.order or 1,
			ZIndex = 12,
		}, classList)
		addCorner(card, 12)
		addStroke(card, equipped and COLORS.purple or Color3.fromRGB(60, 54, 78), 2)

		make("TextLabel", {
			Size = UDim2.new(1, -150, 0, 24),
			Position = UDim2.fromOffset(14, 8),
			BackgroundTransparency = 1,
			Text = ("%s  [Lv.%d/3]"):format(displayName, lv),
			Font = Enum.Font.FredokaOne,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = lv >= 3 and COLORS.yellow or COLORS.text,
			ZIndex = 13,
		}, card)

		make("TextLabel", {
			Size = UDim2.new(1, -150, 0, 26),
			Position = UDim2.fromOffset(14, 33),
			BackgroundTransparency = 1,
			Text = currentPerk,
			Font = Enum.Font.FredokaOne,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COLORS.subtext,
			ZIndex = 13,
		}, card)

		make("TextLabel", {
			Size = UDim2.new(1, -150, 0, 28),
			Position = UDim2.fromOffset(14, 62),
			BackgroundTransparency = 1,
			Text = questText,
			Font = Enum.Font.FredokaOne,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = lv >= 3 and COLORS.green or Color3.fromRGB(238, 198, 108),
			ZIndex = 13,
		}, card)

		local actionBtn = make("TextButton", {
			Size = UDim2.fromOffset(124, 42),
			Position = UDim2.new(1, -136, 0, 26),
			BackgroundColor3 = equipped and COLORS.green or (owned and COLORS.purpleDark or COLORS.purple),
			TextColor3 = equipped and Color3.fromRGB(14, 24, 16) or Color3.new(1, 1, 1),
			Font = Enum.Font.FredokaOne,
			TextSize = 16,
			Text = equipped and "Equipped" or (owned and "Equip" or ("Buy " .. info.price)),
			ZIndex = 13,
		}, card)
		addCorner(actionBtn, 10)
		actionBtn.MouseButton1Click:Connect(function()
			economyAction:FireServer("BuyOrEquipClass", info.id)
		end)

		if isHunterOwned then
			make("TextLabel", {
				Size = UDim2.new(1, -28, 0, 18),
				Position = UDim2.fromOffset(14, 96),
				BackgroundTransparency = 1,
				Text = (hunterWeapon == "")
					and "Choose Weapon Specialty (FREE first pick):"
					or ("Weapon Specialty (Switch costs %d Amethyst):"):format(switchCost),
				Font = Enum.Font.FredokaOne,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(218, 182, 255),
				ZIndex = 13,
			}, card)

			local wRow = make("Frame", {
				Size = UDim2.new(1, -28, 0, 30),
				Position = UDim2.fromOffset(14, 116),
				BackgroundTransparency = 1,
				ZIndex = 13,
			}, card)
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 8),
			}, wRow)

			for _, wName in ipairs({ "Sword", "Spear", "Blade" }) do
				local isSelected = (hunterWeapon == wName)
				local wBtn = make("TextButton", {
					Size = UDim2.fromOffset(124, 28),
					BackgroundColor3 = isSelected and COLORS.yellow or Color3.fromRGB(54, 48, 72),
					TextColor3 = isSelected and Color3.fromRGB(22, 18, 10) or Color3.new(1, 1, 1),
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					Text = isSelected and (wName .. " *") or wName,
					ZIndex = 14,
				}, wRow)
				addCorner(wBtn, 8)
				wBtn.MouseButton1Click:Connect(function()
					economyAction:FireServer("SelectHunterWeapon", wName)
				end)
			end
		end
	end

	clearList(achList)
	local unclaimed = 0
	local achs = state.achievements or {}
	table.sort(achs, function(a, b) return (a.order or 0) < (b.order or 0) end)
	for _, ach in ipairs(achs) do
		local unlocked = state.unlockedAch and state.unlockedAch[ach.id]
		local claimed = state.claimedAch and state.claimedAch[ach.id]
		if unlocked and not claimed then
			unclaimed += 1
		end
		local card = make("Frame", {
			Size = UDim2.new(1, -8, 0, 74),
			BackgroundColor3 = COLORS.card,
			LayoutOrder = ach.order or 1,
			ZIndex = 12,
		}, achList)
		addCorner(card, 12)
		addStroke(card, (unlocked and not claimed) and COLORS.yellow or Color3.fromRGB(60, 54, 78), 2)

		make("TextLabel", {
			Size = UDim2.new(1, -155, 0, 26),
			Position = UDim2.fromOffset(14, 10),
			BackgroundTransparency = 1,
			Text = ach.name,
			Font = Enum.Font.FredokaOne,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COLORS.text,
			ZIndex = 13,
		}, card)

		make("TextLabel", {
			Size = UDim2.new(1, -155, 0, 30),
			Position = UDim2.fromOffset(14, 36),
			BackgroundTransparency = 1,
			Text = ach.desc,
			Font = Enum.Font.FredokaOne,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COLORS.subtext,
			ZIndex = 13,
		}, card)

		local btn = make("TextButton", {
			Size = UDim2.fromOffset(130, 42),
			Position = UDim2.new(1, -142, 0.5, -21),
			BackgroundColor3 = claimed and COLORS.gray or (unlocked and COLORS.yellow or Color3.fromRGB(52, 48, 66)),
			TextColor3 = (unlocked and not claimed) and Color3.fromRGB(24, 18, 10) or Color3.new(1, 1, 1),
			Font = Enum.Font.FredokaOne,
			TextSize = 16,
			Text = claimed and "Claimed ✓" or (unlocked and ("Claim +" .. ach.reward) or ("+" .. ach.reward)),
			ZIndex = 13,
		}, card)
		addCorner(btn, 10)
		if unlocked and not claimed then
			btn.MouseButton1Click:Connect(function()
				economyAction:FireServer("ClaimAchievement", ach.id)
			end)
		end
	end

	achBadge.Visible = unclaimed > 0
	achBadge.Text = tostring(unclaimed)
end)

-- =========================================================================
-- 4. CENTER PARTY SIZE PICKER (1 - 6, CLICK -> YELLOW, CONFIRM)
-- =========================================================================

local pickerFrame = make("Frame", {
	Name = "PartySizePicker",
	Size = UDim2.fromOffset(400, 210),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.48),
	BackgroundColor3 = Color3.fromRGB(20, 22, 28),
	Visible = false,
	ZIndex = 15,
}, gui)
attachResponsiveScale(pickerFrame, 0.62, 650)
addCorner(pickerFrame, 16)
addStroke(pickerFrame, COLORS.yellow, 3)

make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 44),
	Position = UDim2.fromOffset(0, 12),
	BackgroundTransparency = 1,
	Text = "Players",
	Font = Enum.Font.FredokaOne,
	TextSize = 28,
	TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 16,
}, pickerFrame)

local selectedCount = 4
local numButtons = {}

local function refreshNumButtons()
	for n, b in ipairs(numButtons) do
		if n == selectedCount then
			b.BackgroundColor3 = COLORS.yellow
			b.TextColor3 = Color3.fromRGB(24, 20, 10)
		else
			b.BackgroundColor3 = Color3.fromRGB(52, 54, 66)
			b.TextColor3 = Color3.new(1, 1, 1)
		end
	end
end

local row = make("Frame", {
	Size = UDim2.new(1, -36, 0, 56),
	Position = UDim2.fromOffset(18, 66),
	BackgroundTransparency = 1,
	ZIndex = 16,
}, pickerFrame)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 10),
}, row)

for n = 1, 6 do
	local b = make("TextButton", {
		Size = UDim2.fromOffset(50, 50),
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		Text = tostring(n),
		ZIndex = 17,
	}, row)
	addCorner(b, 10)
	addStroke(b, Color3.new(0, 0, 0), 2)
	b.MouseButton1Click:Connect(function()
		selectedCount = n
		refreshNumButtons()
	end)
	numButtons[n] = b
end
refreshNumButtons()

local confirmBtn = make("TextButton", {
	Size = UDim2.fromOffset(180, 46),
	Position = UDim2.new(0.5, -90, 1, -64),
	BackgroundColor3 = COLORS.green,
	TextColor3 = Color3.fromRGB(14, 24, 16),
	Font = Enum.Font.FredokaOne,
	TextSize = 24,
	Text = "Confirm",
	ZIndex = 17,
}, pickerFrame)
addCorner(confirmBtn, 12)
addStroke(confirmBtn, Color3.new(0, 0, 0), 2)

confirmBtn.MouseButton1Click:Connect(function()
	partyConfigSubmit:FireServer(selectedCount)
end)

partyConfigPrompt.OnClientEvent:Connect(function(show)
	if show then
		closeAllModals()
		selectedCount = 4
		refreshNumButtons()
	end
	pickerFrame.Visible = show == true
end)

-- =========================================================================
-- 5. FREE WALK INSIDE PARTY ZONE (SOFT CONTAINMENT) + EXIT BUTTON SYNC
-- =========================================================================

local activeZoneBounds = nil
partyZoneState.OnClientEvent:Connect(function(bounds)
	activeZoneBounds = bounds
	exitZoneBtn.Visible = bounds ~= nil
end)

-- =========================================================================
-- 6. TELEPORT FADE-TO-BLACK + "Teleport." -> "Teleport.." -> "Teleport..."
-- =========================================================================

local fadeOverlay = make("Frame", {
	Name = "TeleportFade",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 50,
}, gui)

local teleportText = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 70),
	Position = UDim2.new(0, 0, 0.5, -35),
	BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne,
	TextSize = 48,
	TextColor3 = Color3.new(1, 1, 1),
	TextTransparency = 1,
	Text = "Teleport.",
	ZIndex = 51,
}, fadeOverlay)

local fadingActive = false
partyTeleportFade.OnClientEvent:Connect(function(active)
	if active then
		if fadingActive then
			return
		end
		fadingActive = true
		pickerFrame.Visible = false
		exitZoneBtn.Visible = false
		closeAllModals()
		fadeOverlay.Visible = true
		fadeOverlay.BackgroundTransparency = 1
		teleportText.TextTransparency = 1

		TweenService:Create(fadeOverlay, TweenInfo.new(1.2), { BackgroundTransparency = 0 }):Play()
		TweenService:Create(teleportText, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()

		task.spawn(function()
			local frames = { "Teleport.", "Teleport..", "Teleport..." }
			local idx = 1
			while fadingActive do
				teleportText.Text = frames[idx]
				idx = (idx % #frames) + 1
				task.wait(0.45)
			end
		end)
	else
		fadingActive = false
		TweenService:Create(fadeOverlay, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(teleportText, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.delay(0.45, function()
			if not fadingActive then
				fadeOverlay.Visible = false
			end
		end)
	end
end)

-- =========================================================================
-- 7. RENDER STEPPED: ZONE CONTAINMENT + YELLOW TELEPORT WAVE ANIMATION ONLY
-- =========================================================================

task.spawn(function()
	local zonesFolder = workspace:WaitForChild("PartyZones", 10)
	local yellowWaves = {}
	if zonesFolder then
		for idx, zoneModel in ipairs(zonesFolder:GetChildren()) do
			local floorPad = zoneModel:FindFirstChild("FloorPad")
			if floorPad then
				local auras = {}
				for _, child in ipairs(zoneModel:GetChildren()) do
					if string.sub(child.Name, 1, 4) == "Aura" then
						table.insert(auras, { part = child })
					end
				end
				local w, d = floorPad.Size.X, floorPad.Size.Z
				local waveEdges = {}
				local edgeSpecs = {
					{ Vector3.new(w, 0.16, 0.22), CFrame.new(0, 0, d * 0.5) },
					{ Vector3.new(w, 0.16, 0.22), CFrame.new(0, 0, -d * 0.5) },
					{ Vector3.new(0.22, 0.16, d), CFrame.new(-w * 0.5, 0, 0) },
					{ Vector3.new(0.22, 0.16, d), CFrame.new(w * 0.5, 0, 0) },
				}
				for eIdx, spec in ipairs(edgeSpecs) do
					local bar = Instance.new("Part")
					bar.Name = "YellowWaveEdge_" .. eIdx
					bar.Anchored = true
					bar.CanCollide = false
					bar.Material = Enum.Material.Neon
					bar.Color = Color3.fromRGB(255, 236, 130)
					bar.Size = spec[1]
					bar.CFrame = floorPad.CFrame * spec[2]
					bar.Transparency = 0.65
					bar.Parent = zoneModel
					table.insert(waveEdges, { part = bar, localOffset = spec[2] })
				end
				table.insert(yellowWaves, {
					floor = floorPad,
					edges = waveEdges,
					auras = auras,
					offset = idx * 0.25,
				})
			end
		end
	end

	RunService.RenderStepped:Connect(function()
		local t = os.clock()

		-- 1. กันผู้เล่นเดินออกนอกกรอบสีเหลืองแบบนุ่มนวล (เดินข้างในได้อิสระ)
		if activeZoneBounds then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root then
				local cf = activeZoneBounds.cframe
				local hx = activeZoneBounds.halfX
				local hz = activeZoneBounds.halfZ
				local rel = cf:PointToObjectSpace(root.Position)
				if math.abs(rel.X) > hx or math.abs(rel.Z) > hz then
					local clamped = Vector3.new(
						math.clamp(rel.X, -hx, hx),
						rel.Y,
						math.clamp(rel.Z, -hz, hz)
					)
					local worldPos = cf:PointToWorldSpace(clamped)
					root.CFrame = CFrame.new(worldPos) * (root.CFrame - root.CFrame.Position)
				end
			end
		end

		-- 2. คลื่นกรอบสีเหลืองโปร่งบางใน Teleport Zone ทั้ง 4 ช่อง
		for _, z in ipairs(yellowWaves) do
			local p = (t * 0.55 + z.offset) % 1
			local rise = CFrame.new(0, 0.15 + p * 4.2, 0)
			local tr = 0.55 + p * 0.43
			for _, e in ipairs(z.edges) do
				e.part.CFrame = z.floor.CFrame * rise * e.localOffset
				e.part.Transparency = tr
			end
			local breathe = math.sin(t * 2.4 + z.offset * 6)
			for _, a in ipairs(z.auras) do
				a.part.Transparency = 0.87 + breathe * 0.04
			end
		end
	end)
end)

-- =========================================================================
-- 8. LOBBY HORROR ATMOSPHERE (DEEP FOG, GLOWING BORDER ZOMBIE EYES, MIST)
-- =========================================================================

task.spawn(function()
	local Lighting = game:GetService("Lighting")
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.28
	Lighting.Brightness = 0.26
	Lighting.Ambient = Color3.fromRGB(10, 12, 18)
	Lighting.OutdoorAmbient = Color3.fromRGB(18, 22, 34)
	Lighting.FogStart = 24
	Lighting.FogEnd = 190
	Lighting.FogColor = Color3.fromRGB(12, 16, 24)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.55
	atmo.Offset = 0.05
	atmo.Haze = 4.2
	atmo.Color = Color3.fromRGB(20, 24, 36)
	atmo.Decay = Color3.fromRGB(8, 10, 18)

	if not Lighting:FindFirstChild("LobbyHorrorCC") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "LobbyHorrorCC"
		cc.Brightness = -0.04
		cc.Contrast = 0.16
		cc.Saturation = -0.26
		cc.TintColor = Color3.fromRGB(214, 224, 244)
		cc.Parent = Lighting
	end

	if not Lighting:FindFirstChild("LobbyHorrorBloom") then
		local bl = Instance.new("BloomEffect")
		bl.Name = "LobbyHorrorBloom"
		bl.Intensity = 0.65
		bl.Size = 22
		bl.Threshold = 1.05
		bl.Parent = Lighting
	end

	-- Add glowing crimson/pale eyes to the silhouette zombies lurking outside the fence
	local ambientZombies = workspace:FindFirstChild("AmbientZombies")
	if ambientZombies then
		local eyePalette = {
			Color3.fromRGB(255, 42, 46),
			Color3.fromRGB(255, 138, 36),
			Color3.fromRGB(255, 42, 46),
			Color3.fromRGB(188, 255, 118),
		}
		for idx, zModel in ipairs(ambientZombies:GetChildren()) do
			local head = zModel:FindFirstChild("Head")
			if head and head:IsA("BasePart") and not head:FindFirstChild("LeftEye") then
				local eyeCol = eyePalette[((idx - 1) % #eyePalette) + 1]
				local facingCF = CFrame.lookAt(head.Position, Vector3.new(0, head.Position.Y, 0))
				for _, info in ipairs({
					{ name = "LeftEye", off = Vector3.new(-0.24, 0.14, -0.62) },
					{ name = "RightEye", off = Vector3.new(0.24, 0.14, -0.62) },
				}) do
					local eye = Instance.new("Part")
					eye.Name = info.name
					eye.Material = Enum.Material.Neon
					eye.Color = eyeCol
					eye.Size = Vector3.new(0.22, 0.16, 0.14)
					eye.Anchored = true
					eye.CanCollide = false
					eye.CFrame = facingCF * CFrame.new(info.off)
					eye.Parent = head
				end
				local glow = Instance.new("PointLight")
				glow.Color = eyeCol
				glow.Brightness = 0.9
				glow.Range = 7
				glow.Parent = head
			end
		end
	end

	-- Ring of creeping ground mist around the outer border forest
	local mistFolder = Instance.new("Folder")
	mistFolder.Name = "LobbyPerimeterMist"
	mistFolder.Parent = workspace
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local r = 74
		local pad = Instance.new("Part")
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanQuery = false
		pad.Transparency = 1
		pad.Size = Vector3.new(28, 1, 28)
		pad.CFrame = CFrame.new(math.cos(ang) * r, 1.2, math.sin(ang) * r)
		pad.Parent = mistFolder

		local em = Instance.new("ParticleEmitter")
		em.Texture = "rbxasset://textures/particles/smoke_main.dds"
		em.Color = ColorSequence.new(Color3.fromRGB(110, 126, 146), Color3.fromRGB(48, 56, 72))
		em.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.72),
			NumberSequenceKeypoint.new(0.75, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 8),
			NumberSequenceKeypoint.new(0.5, 14),
			NumberSequenceKeypoint.new(1, 18),
		})
		em.Lifetime = NumberRange.new(6, 10)
		em.Rate = 3
		em.Speed = NumberRange.new(0.4, 1.2)
		em.SpreadAngle = Vector2.new(80, 80)
		em.RotSpeed = NumberRange.new(-8, 8)
		em.Parent = pad
	end

	-- Subtle campfire flicker to contrast warm safe refuge vs dark haunted woods
	local campfire = workspace:FindFirstChild("Campfire")
	if campfire then
		local fireLights = {}
		for _, desc in ipairs(campfire:GetDescendants()) do
			if desc:IsA("PointLight") then
				table.insert(fireLights, { light = desc, base = desc.Brightness })
			end
		end
		if #fireLights > 0 then
			while true do
				local t = os.clock()
				for i, entry in ipairs(fireLights) do
					if entry.light.Parent then
						local flicker = 1 + math.sin(t * 9 + i) * 0.1 + math.sin(t * 17.5 + i * 2) * 0.06
						entry.light.Brightness = entry.base * flicker
					end
				end
				task.wait(0.08)
			end
		end
	end
end)

economyAction:FireServer("Refresh")
