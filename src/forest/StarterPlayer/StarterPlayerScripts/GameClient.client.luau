-- GameClient (LocalScript)
-- Location: Place "Forest" > StarterPlayer > StarterPlayerScripts
-- 100% English + FredokaOne Font + CameraMaxZoom 68 + Boss HP Bar (500-700 studs)
-- + Class Level/Quest HUD + Tiered Crafting (Hand vs Crafting Table) + Scavenge-Only Flashlight
-- + Ending Items/Objective HUD + Horror Vignette, Flickering Lights, Night Lightning & Gunshot Flash

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
player.CameraMaxZoomDistance = 68
player.CameraMinZoomDistance = 4
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
task.spawn(function()
	for _ = 1, 6 do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		task.wait(0.35)
	end
end)
local mouse = player:GetMouse()

local remotes = ReplicatedStorage:WaitForChild("GameRemotes")
local craftEvent = remotes:WaitForChild("Craft")
local shootEvent = remotes:WaitForChild("Shoot")
local eatBerryEvent = remotes:WaitForChild("EatBerry")
local noticeEvent = remotes:WaitForChild("Notice")
local endingEvent = remotes:WaitForChild("ShowEnding")
local gameOverEvent = remotes:WaitForChild("GameOverState")
local gameOverAction = remotes:WaitForChild("GameOverAction")
local gunshotEffectEvent = remotes:WaitForChild("GunshotEffect")
local openCraftingEvent = remotes:WaitForChild("OpenCrafting")
local useMedicineEvent = remotes:WaitForChild("UseMedicine")
local dropItemEvent = remotes:WaitForChild("DropItem")
local resourceHitEffectEvent = remotes:WaitForChild("ResourceHitEffect")

local recipeFolder = ReplicatedStorage:WaitForChild("Recipes")
local dayNumber = ReplicatedStorage:WaitForChild("DayNumber")
local nightNumber = ReplicatedStorage:WaitForChild("NightNumber")
local phase = ReplicatedStorage:WaitForChild("Phase")
local zombieFolder = workspace:WaitForChild("Zombies")

local COLORS = {
	panel = Color3.fromRGB(20, 22, 24),
	accent = Color3.fromRGB(214, 118, 42),
	green = Color3.fromRGB(54, 198, 96),
	red = Color3.fromRGB(220, 48, 54),
	text = Color3.fromRGB(248, 244, 236),
	amber = Color3.fromRGB(255, 168, 72),
	locked = Color3.fromRGB(64, 66, 74),
}

local function make(className, props, parent)
	local obj = Instance.new(className)
	for key, value in pairs(props) do
		obj[key] = value
	end
	obj.Parent = parent
	return obj
end

local function addStroke(parent, col, thick)
	return make("UIStroke", {
		Color = col or Color3.new(0, 0, 0),
		Thickness = thick or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function addTextStroke(parent, col, thick)
	return make("UIStroke", {
		Color = col or Color3.new(0, 0, 0),
		Thickness = thick or 2.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	}, parent)
end

local function makeLabel(props, parent)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = COLORS.text,
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
	}, parent)
	for key, value in pairs(props) do
		label[key] = value
	end
	addTextStroke(label, Color3.new(0, 0, 0), 2.5)
	return label
end

local gui = make("ScreenGui", { Name = "GameGui", ResetOnSpawn = false, IgnoreGuiInset = true }, player:WaitForChild("PlayerGui"))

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

-- ===== Horror Dynamic Edge Vignette (pure UIGradient — zero external assets!) =====
local vignetteHolder = make("Frame", {
	Name = "HorrorVignette",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 1,
}, gui)

local vignetteEdges = {}
local function makeVignetteEdge(name, size, pos, rot)
	local f = make("Frame", {
		Name = name,
		Size = size,
		Position = pos,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, vignetteHolder)
	make("UIGradient", {
		Rotation = rot,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, f)
	table.insert(vignetteEdges, f)
end

makeVignetteEdge("TopEdge", UDim2.new(1, 0, 0.24, 0), UDim2.new(0, 0, 0, 0), 90)
makeVignetteEdge("BottomEdge", UDim2.new(1, 0, 0.24, 0), UDim2.new(0, 0, 0.76, 0), -90)
makeVignetteEdge("LeftEdge", UDim2.new(0.18, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0)
makeVignetteEdge("RightEdge", UDim2.new(0.18, 0, 1, 0), UDim2.new(0.82, 0, 0, 0), 180)

-- ===== Top: Day / Phase + Boss HP Bar (directly underneath Day Bar!) =====
local dayLabel = makeLabel({
	Size = UDim2.new(0, 380, 0, 34),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	TextSize = 26,
	ZIndex = 5,
}, gui)

-- Boss HP Bar positioned right below the Day bar (ONLY visible within 500-700 studs of an alive Boss!)
local bossBarWrap = make("Frame", {
	Name = "BossHpWrap",
	Size = UDim2.fromOffset(420, 44),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 48),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 8,
}, gui)
attachResponsiveScale(bossBarWrap, 0.65, 760)

local bossNameLabel = makeLabel({
	Size = UDim2.new(1, 0, 0, 20),
	Position = UDim2.fromOffset(0, 0),
	TextSize = 17,
	TextColor3 = Color3.fromRGB(255, 86, 92),
	Text = "BOSS",
	ZIndex = 9,
}, bossBarWrap)

local bossBarBg = make("Frame", {
	Size = UDim2.new(1, 0, 0, 22),
	Position = UDim2.fromOffset(0, 21),
	BackgroundColor3 = Color3.fromRGB(26, 12, 16),
	ZIndex = 9,
}, bossBarWrap)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, bossBarBg)
addStroke(bossBarBg, Color3.fromRGB(255, 52, 58), 2.5)

local bossBarFill = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(214, 28, 42),
	ZIndex = 10,
}, bossBarBg)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, bossBarFill)

local bossHpText = makeLabel({
	Size = UDim2.fromScale(1, 1),
	Text = "2500 / 2500",
	TextSize = 14,
	ZIndex = 11,
}, bossBarBg)

-- Top-Right: Class Level + Quest Progress, HP & Hunger Vitals, Ending Key Items, Objective & Discovery-Only Hints Button
local classBadge = makeLabel({
	Size = UDim2.new(0, 420, 0, 22),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 12),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(214, 182, 255),
	Text = "Survivor Lv.1",
	ZIndex = 5,
}, gui)

local endingItemsLabel = makeLabel({
	Size = UDim2.new(0, 460, 0, 20),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 100),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(160, 232, 255),
	Text = "",
	ZIndex = 5,
}, gui)

local objectiveLabel = makeLabel({
	Size = UDim2.new(0, 520, 0, 22),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 122),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 224, 118),
	Text = "",
	ZIndex = 5,
}, gui)

-- Discovery-Only Hints (H) button: hidden until player discovers an escape landmark!
local hintsButton = make("TextButton", {
	Name = "DiscoveredHintsBtn",
	Size = UDim2.new(0, 116, 0, 34),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 148),
	BackgroundColor3 = Color3.fromRGB(52, 112, 168),
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 17,
	Text = "Hints (H)",
	Visible = false,
	ZIndex = 6,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, hintsButton)
addStroke(hintsButton, Color3.new(0, 0, 0), 2.5)

local function updateDayAndPhase()
	local p = phase.Value
	if p == "Night" then
		dayLabel.Text = ("Night %d  -  SURVIVE"):format(math.max(1, nightNumber.Value))
		dayLabel.TextColor3 = Color3.fromRGB(238, 72, 76)
	elseif p == "Dusk" then
		dayLabel.Text = ("Day %d  -  DUSK"):format(math.max(1, dayNumber.Value))
		dayLabel.TextColor3 = COLORS.amber
	else
		dayLabel.Text = ("Day %d  -  DAY"):format(math.max(1, dayNumber.Value))
		dayLabel.TextColor3 = COLORS.text
	end
end

local function updateClassBadge()
	local cls = player:GetAttribute("ClassDisplayName") or player:GetAttribute("EquippedClass") or "Survivor"
	local lv = player:GetAttribute("ClassLevel") or 1
	local prog = player:GetAttribute("ClassQuestProgress") or 0
	local target = player:GetAttribute("ClassQuestTarget") or 0
	local qLabel = player:GetAttribute("ClassQuestLabel") or ""
	if lv >= 3 or target <= 0 then
		classBadge.Text = ("%s [MAX Lv.3]"):format(cls)
		classBadge.TextColor3 = Color3.fromRGB(250, 214, 92)
	else
		classBadge.Text = ("%s [Lv.%d]  |  %s: %d/%d"):format(cls, lv, qLabel, math.min(prog, target), target)
		classBadge.TextColor3 = Color3.fromRGB(214, 182, 255)
	end
end

dayNumber.Changed:Connect(updateDayAndPhase)
nightNumber.Changed:Connect(updateDayAndPhase)
phase.Changed:Connect(updateDayAndPhase)
for _, attr in ipairs({ "EquippedClass", "ClassDisplayName", "ClassLevel", "ClassQuestProgress", "ClassQuestTarget" }) do
	player:GetAttributeChangedSignal(attr):Connect(updateClassBadge)
end
updateDayAndPhase()
updateClassBadge()

-- Forward declaration for live Hints Modal refresh
local refreshHintsModal = function() end

-- Watch shared EndingState for Key Items & Escape Objectives
task.spawn(function()
	local es = ReplicatedStorage:WaitForChild("EndingState", 15)
	if not es then
		return
	end
	local function refreshEndingHud()
		local items = {}
		local rp = es:GetAttribute("RadioParts") or 0
		local fu = es:GetAttribute("Fuel") or 0
		local pa = es:GetAttribute("Paddles") or 0
		local ep = es:GetAttribute("EngineParts") or 0
		local mp = es:GetAttribute("MapPieces") or 0
		local kc = es:GetAttribute("Keycards") or 0
		local bp = es:GetAttribute("BlueprintSeen") == true
		if bp then table.insert(items, "Blueprint: OK") end
		if rp > 0 then table.insert(items, ("Radio: %d"):format(rp)) end
		if fu > 0 then table.insert(items, ("Fuel: %d"):format(fu)) end
		if pa > 0 then table.insert(items, ("Paddle: %d"):format(pa)) end
		if ep > 0 then table.insert(items, ("Engine: %d"):format(ep)) end
		if mp > 0 then table.insert(items, ("Map: %d/8"):format(mp)) end
		if kc > 0 then table.insert(items, ("Keycard: %d/4"):format(kc)) end
		endingItemsLabel.Text = table.concat(items, "   ")
		objectiveLabel.Text = tostring(es:GetAttribute("Objective") or "")
		refreshHintsModal()
	end
	es.AttributeChanged:Connect(refreshEndingHud)
	refreshEndingHud()
end)

-- ===== Revive Prompt Dynamic Hold Sync (Default 10s, Medic Lv.1=9s, Lv.2=8s, Lv.3=7s) =====
ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.Name == "RevivePrompt" then
		local hold = player:GetAttribute("ReviveHoldSeconds") or 10
		prompt.HoldDuration = hold
		if hold < 10 then
			prompt.ActionText = ("Revive (Medic %ds)"):format(math.floor(hold))
		else
			prompt.ActionText = "Revive (10s)"
		end
	end
end)

local DEFAULT_AMETHYST_ICON = "rbxassetid://91120331642779"

-- ===== Bottom-Right: Amethyst Icon + Balance =====
local amethystHud = make("Frame", {
	Name = "AmethystHUD",
	Size = UDim2.fromOffset(180, 36),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -14),
	BackgroundTransparency = 1,
	ZIndex = 7,
}, gui)
attachResponsiveScale(amethystHud, 0.72, 720)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 7),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, amethystHud)

local amethystIconImg = make("ImageLabel", {
	Name = "AmethystIcon",
	Size = UDim2.fromOffset(32, 32),
	BackgroundTransparency = 1,
	Image = DEFAULT_AMETHYST_ICON,
	ScaleType = Enum.ScaleType.Fit,
	LayoutOrder = 1,
	Visible = true,
	ZIndex = 8,
}, amethystHud)

local amethystHudLabel = makeLabel({
	Size = UDim2.fromOffset(0, 32),
	AutomaticSize = Enum.AutomaticSize.X,
	Text = "0",
	TextSize = 22,
	TextColor3 = Color3.fromRGB(224, 168, 255),
	TextXAlignment = Enum.TextXAlignment.Right,
	LayoutOrder = 2,
	ZIndex = 8,
}, amethystHud)

local forestIconIdVal = ReplicatedStorage:FindFirstChild("AmethystIconId")
local function syncForestAmethystIcon()
	local id = forestIconIdVal and forestIconIdVal.Value or ""
	if id == "" then
		id = DEFAULT_AMETHYST_ICON
	elseif not string.find(id, "rbxassetid://") and tonumber(id) then
		id = "rbxassetid://" .. id
	end
	amethystIconImg.Image = id
	amethystIconImg.Visible = true
end
syncForestAmethystIcon()
if forestIconIdVal then
	forestIconIdVal.Changed:Connect(syncForestAmethystIcon)
end

local function refreshForestAmethyst()
	amethystHudLabel.Text = tostring(player:GetAttribute("Amethyst") or 0)
end
player:GetAttributeChangedSignal("Amethyst"):Connect(refreshForestAmethyst)
refreshForestAmethyst()

-- ===== Top-Right: HP & Hunger Vitals (below Class Badge) =====
local vitalsFrame = make("Frame", {
	Name = "VitalsCluster",
	Size = UDim2.fromOffset(244, 58),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 38),
	BackgroundTransparency = 1,
	ClipsDescendants = false,
	ZIndex = 6,
}, gui)
attachResponsiveScale(vitalsFrame, 0.72, 720)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	VerticalAlignment = Enum.VerticalAlignment.Top,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, vitalsFrame)

local function buildHeartIcon(parent)
	-- White outer silhouette (ZIndex 8)
	local white = Color3.new(1, 1, 1)
	local wL = make("Frame", { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(0, 2), BackgroundColor3 = white, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, wL)
	local wR = make("Frame", { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(11, 2), BackgroundColor3 = white, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, wR)
	make("Frame", { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(5, 8), Rotation = 45, BackgroundColor3 = white, BorderSizePixel = 0, ZIndex = 8 }, parent)

	-- Red heart interior (ZIndex 9)
	local red = Color3.fromRGB(232, 34, 46)
	local rL = make("Frame", { Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(2, 4), BackgroundColor3 = red, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, rL)
	local rR = make("Frame", { Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(13, 4), BackgroundColor3 = red, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, rR)
	make("Frame", { Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(7, 9), Rotation = 45, BackgroundColor3 = red, BorderSizePixel = 0, ZIndex = 9 }, parent)
end

local function buildGreenAppleIcon(parent)
	-- Dark outline behind apple
	local dark = Color3.fromRGB(20, 32, 16)
	local oL = make("Frame", { Size = UDim2.fromOffset(14, 17), Position = UDim2.fromOffset(2, 7), BackgroundColor3 = dark, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, oL)
	local oR = make("Frame", { Size = UDim2.fromOffset(14, 17), Position = UDim2.fromOffset(10, 7), BackgroundColor3 = dark, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, oR)

	-- Green apple body
	local green = Color3.fromRGB(82, 206, 68)
	local aL = make("Frame", { Size = UDim2.fromOffset(11, 14), Position = UDim2.fromOffset(3, 8), BackgroundColor3 = green, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, aL)
	local aR = make("Frame", { Size = UDim2.fromOffset(11, 14), Position = UDim2.fromOffset(12, 8), BackgroundColor3 = green, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, aR)

	-- Brown stem + bright green leaf
	make("Frame", { Size = UDim2.fromOffset(3, 7), Position = UDim2.fromOffset(12, 2), Rotation = 10, BackgroundColor3 = Color3.fromRGB(118, 72, 34), BorderSizePixel = 0, ZIndex = 10 }, parent)
	local leaf = make("Frame", { Size = UDim2.fromOffset(8, 5), Position = UDim2.fromOffset(14, 3), Rotation = -25, BackgroundColor3 = Color3.fromRGB(124, 236, 98), BorderSizePixel = 0, ZIndex = 10 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, leaf)
end

local function buildLightningIcon(parent)
	-- Dark outline behind bolt
	local dark = Color3.fromRGB(32, 24, 6)
	make("Frame", { Size = UDim2.fromOffset(9, 14), Position = UDim2.fromOffset(9, 1), Rotation = 24, BackgroundColor3 = dark, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("Frame", { Size = UDim2.fromOffset(13, 6), Position = UDim2.fromOffset(7, 10), Rotation = 0, BackgroundColor3 = dark, BorderSizePixel = 0, ZIndex = 8 }, parent)
	make("Frame", { Size = UDim2.fromOffset(9, 14), Position = UDim2.fromOffset(9, 11), Rotation = 24, BackgroundColor3 = dark, BorderSizePixel = 0, ZIndex = 8 }, parent)

	-- Bright yellow lightning bolt
	local yellow = Color3.fromRGB(255, 224, 38)
	make("Frame", { Size = UDim2.fromOffset(5, 12), Position = UDim2.fromOffset(11, 2), Rotation = 24, BackgroundColor3 = yellow, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("Frame", { Size = UDim2.fromOffset(10, 4), Position = UDim2.fromOffset(8, 11), Rotation = 0, BackgroundColor3 = yellow, BorderSizePixel = 0, ZIndex = 9 }, parent)
	make("Frame", { Size = UDim2.fromOffset(5, 12), Position = UDim2.fromOffset(11, 12), Rotation = 24, BackgroundColor3 = yellow, BorderSizePixel = 0, ZIndex = 9 }, parent)
end

local function createVitalRow(parentFrame, order, barColor, iconBuilder, initText, barW, valW, labelMode)
	local bw = barW or 212
	local vw = valW or 0
	local mode = labelMode or "right"
	local barH = (mode == "center") and 22 or 20
	local rowW = (mode == "right") and (32 + bw + 8 + vw) or (32 + bw)

	local row = make("Frame", {
		Size = UDim2.fromOffset(rowW, 26),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		LayoutOrder = order,
		ZIndex = 7,
	}, parentFrame)

	local iconBox = make("Frame", {
		Size = UDim2.fromOffset(26, 26),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 7,
	}, row)
	iconBuilder(iconBox)

	local bg = make("Frame", {
		Size = UDim2.fromOffset(bw, barH),
		Position = UDim2.fromOffset(32, math.floor((26 - barH) * 0.5)),
		BackgroundColor3 = Color3.fromRGB(22, 24, 28),
		ClipsDescendants = false,
		ZIndex = 7,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 7) }, bg)
	local stroke = addStroke(bg, Color3.new(0, 0, 0), 2.5)

	local trail = nil
	if mode == "center" then
		trail = make("Frame", {
			Name = "DamageTrail",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			ZIndex = 8,
		}, bg)
		make("UICorner", { CornerRadius = UDim.new(0, 5) }, trail)
	end

	local fill = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = barColor,
		ZIndex = 9,
	}, bg)
	make("UICorner", { CornerRadius = UDim.new(0, 5) }, fill)

	local valLbl = nil
	if mode == "center" then
		valLbl = makeLabel({
			Size = UDim2.fromScale(1, 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Text = initText or "100",
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 12,
		}, bg)
	elseif mode == "right" then
		valLbl = makeLabel({
			Size = UDim2.fromOffset(vw, 26),
			Position = UDim2.fromOffset(32 + bw + 8, 0),
			Text = initText or "",
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 10,
		}, row)
	end

	return bg, fill, valLbl, stroke, trail
end

local hpBarBg, hpFill, hpValueLabel, _, hpDamageTrail = createVitalRow(vitalsFrame, 1, Color3.fromRGB(224, 42, 48), buildHeartIcon, "100", 212, 0, "center")
local hpValueScale = make("UIScale", { Scale = 1 }, hpValueLabel)
local hungerBarBg, hungerFill, _, hungerStroke = createVitalRow(vitalsFrame, 2, Color3.fromRGB(148, 88, 42), buildGreenAppleIcon, "", 212, 0, "none")

-- HP damage trail (white -> black delayed drain) & tossed-away "-N" popup state
local trackedHpHum = nil
local prevDisplayHp = nil
local prevHpFrac = 1
local hpTrailFrac = 1
local hpTrailStartFrac = 1
local hpTrailHoldUntil = 0
local hpTrailAnimStart = 0
local HP_TRAIL_HOLD = 0.28
local HP_TRAIL_DUR = 0.64
local hpNumPunchUntil = 0
local activeHpDmgPops = {}

local function spawnHpDamagePop(lossAmount)
	local lbl = make("TextLabel", {
		Name = "HpLossPop",
		Size = UDim2.fromOffset(64, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 22, 0.5, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		Text = "-" .. tostring(lossAmount),
		TextSize = 18,
		TextColor3 = Color3.fromRGB(255, 108, 108),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Rotation = -10,
		ZIndex = 10, -- Emerges from right behind the centered HP number (ZIndex 12)
	}, hpBarBg)
	local st = addTextStroke(lbl, Color3.new(0, 0, 0), 2.6)
	local sc = make("UIScale", { Scale = 0.25 }, lbl)

	table.insert(activeHpDmgPops, {
		label = lbl,
		stroke = st,
		scale = sc,
		born = os.clock(),
		duration = 0.72,
		startX = 22 + math.random(-2, 3),
		startY = math.random(-2, 2),
		vx = 78 + math.random(0, 14),
		vy = -90 - math.random(0, 16),
		gravity = 340,
		rotStart = -10,
		rotEnd = 36 + math.random(0, 14),
	})
end

-- ===== Bottom-Center (above Hotbar): Auto-Show Stamina Bar (only visible while sprinting / recovering) =====
local staminaWrap = make("Frame", {
	Name = "CenterStaminaBar",
	Size = UDim2.fromOffset(284, 26),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -86),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 7,
}, gui)
attachResponsiveScale(staminaWrap, 0.72, 720)
local staminaBarBg, staminaFill, staminaValueLabel, staminaStroke = createVitalRow(staminaWrap, 1, Color3.fromRGB(250, 204, 21), buildLightningIcon, "100%", 190, 54, "right")

-- Craft Button: HIDDEN on PC (use C key or E on Crafting Table); Mobile shows a Crafting Table icon button above Drop!
local isMobileTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local craftButton = make("TextButton", {
	Name = "MobileCraftBtn",
	Size = UDim2.fromOffset(54, 54),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -24, 0.34, 0),
	BackgroundColor3 = Color3.fromRGB(96, 62, 34),
	Text = "",
	Visible = isMobileTouch,
	ZIndex = 7,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, craftButton)
addStroke(craftButton, Color3.new(0, 0, 0), 2.5)

-- Drawn Crafting Table Icon inside Mobile Craft Button
local tblTop = make("Frame", {
	Size = UDim2.fromOffset(36, 12),
	Position = UDim2.fromOffset(9, 10),
	BackgroundColor3 = Color3.fromRGB(196, 144, 86),
	BorderSizePixel = 0,
	ZIndex = 8,
}, craftButton)
make("UICorner", { CornerRadius = UDim.new(0, 3) }, tblTop)
addStroke(tblTop, Color3.fromRGB(48, 28, 12), 1.5)
-- Grid lines on tabletop
make("Frame", { Size = UDim2.fromOffset(2, 10), Position = UDim2.fromOffset(11, 1), BackgroundColor3 = Color3.fromRGB(92, 56, 26), BorderSizePixel = 0, ZIndex = 9 }, tblTop)
make("Frame", { Size = UDim2.fromOffset(2, 10), Position = UDim2.fromOffset(23, 1), BackgroundColor3 = Color3.fromRGB(92, 56, 26), BorderSizePixel = 0, ZIndex = 9 }, tblTop)
-- Table apron & legs
make("Frame", { Size = UDim2.fromOffset(30, 8), Position = UDim2.fromOffset(12, 23), BackgroundColor3 = Color3.fromRGB(134, 88, 48), BorderSizePixel = 0, ZIndex = 8 }, craftButton)
make("Frame", { Size = UDim2.fromOffset(6, 16), Position = UDim2.fromOffset(12, 30), BackgroundColor3 = Color3.fromRGB(110, 70, 36), BorderSizePixel = 0, ZIndex = 8 }, craftButton)
make("Frame", { Size = UDim2.fromOffset(6, 16), Position = UDim2.fromOffset(36, 30), BackgroundColor3 = Color3.fromRGB(110, 70, 36), BorderSizePixel = 0, ZIndex = 8 }, craftButton)
make("Frame", { Size = UDim2.fromOffset(20, 4), Position = UDim2.fromOffset(17, 38), BackgroundColor3 = Color3.fromRGB(122, 78, 42), BorderSizePixel = 0, ZIndex = 8 }, craftButton)

-- ===== Notice Banner =====
local noticeLabel = makeLabel({
	Size = UDim2.new(0, 620, 0, 32),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 96),
	TextColor3 = Color3.fromRGB(255, 214, 102),
	Text = "",
	ZIndex = 6,
}, gui)

local noticeCount = 0
noticeEvent.OnClientEvent:Connect(function(text)
	noticeCount += 1
	local myCount = noticeCount
	noticeLabel.Text = text
	task.delay(3.5, function()
		if noticeCount == myCount then
			noticeLabel.Text = ""
		end
	end)
end)

-- ===== Tiered Crafting Panel (Hand Crafting vs Crafting Table) =====
local craftPanel = make("Frame", {
	Size = UDim2.fromOffset(370, 420),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.06,
	Visible = false,
	ZIndex = 10,
}, gui)
attachResponsiveScale(craftPanel, 0.56, 620)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, craftPanel)
addStroke(craftPanel, COLORS.accent, 3)

local craftHeader = make("Frame", {
	Size = UDim2.new(1, -24, 0, 36),
	Position = UDim2.fromOffset(12, 10),
	BackgroundTransparency = 1,
	ZIndex = 11,
}, craftPanel)
makeLabel({
	Size = UDim2.new(1, -40, 1, 0),
	Text = "CRAFTING",
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 12,
}, craftHeader)
local craftClose = make("TextButton", {
	Size = UDim2.fromOffset(32, 32),
	Position = UDim2.new(1, -32, 0, 2),
	BackgroundColor3 = Color3.fromRGB(215, 48, 56),
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 20,
	Text = "X",
	ZIndex = 12,
}, craftHeader)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, craftClose)
addStroke(craftClose, Color3.new(0, 0, 0), 2)
craftClose.MouseButton1Click:Connect(function() craftPanel.Visible = false end)

local craftScroll = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -60),
	Position = UDim2.fromOffset(12, 50),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 5,
	ZIndex = 11,
}, craftPanel)
make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, craftScroll)

makeLabel({
	Size = UDim2.new(1, -6, 0, 22),
	Text = "STARTER (HAND CRAFT)",
	TextSize = 15,
	TextColor3 = COLORS.green,
	TextXAlignment = Enum.TextXAlignment.Left,
	LayoutOrder = 0,
	ZIndex = 12,
}, craftScroll)

local tableSectionHeader = makeLabel({
	Size = UDim2.new(1, -6, 0, 24),
	Text = "CRAFTING TABLE (Locked - Place a Crafting Table)",
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 168, 96),
	TextXAlignment = Enum.TextXAlignment.Left,
	LayoutOrder = 9,
	ZIndex = 12,
}, craftScroll)

local tableRecipeButtons = {}

local recipes = recipeFolder:GetChildren()
table.sort(recipes, function(a, b)
	return (a:GetAttribute("Order") or 0) < (b:GetAttribute("Order") or 0)
end)
for _, recipe in ipairs(recipes) do
	local costs = {}
	for _, key in ipairs({ "Wood", "Stone", "Scrap" }) do
		local amount = recipe:GetAttribute(key)
		if amount then
			table.insert(costs, ("%s %d"):format(key, amount))
		end
	end
	local statTag = recipe:GetAttribute("TagText")
	if not statTag then
		if recipe:GetAttribute("Kind") == "build" then
			statTag = ("HP %d"):format(recipe:GetAttribute("Health") or 120)
		else
			statTag = ("DMG %d"):format(recipe:GetAttribute("Damage") or 0)
		end
	end
	local tier = recipe:GetAttribute("Tier") or "table"
	local activeCol = (tier == "hand") and Color3.fromRGB(64, 154, 88)
		or (recipe:GetAttribute("Kind") == "build" and Color3.fromRGB(98, 128, 66) or COLORS.accent)

	local button = make("TextButton", {
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundColor3 = activeCol,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		Text = ("%s (%s)\n%s"):format(
			recipe:GetAttribute("Display"),
			statTag,
			table.concat(costs, " + ")
		),
		LayoutOrder = recipe:GetAttribute("Order") or 1,
		ZIndex = 12,
	}, craftScroll)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, button)
	addStroke(button, Color3.new(0, 0, 0), 2)
	button.MouseButton1Click:Connect(function()
		craftEvent:FireServer(recipe.Name)
	end)
	if tier ~= "hand" then
		table.insert(tableRecipeButtons, { btn = button, activeColor = activeCol })
	end
end

local function checkNearCraftingTable()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, tbl in ipairs(CollectionService:GetTagged("CraftingTable")) do
		if tbl.Parent then
			local p = tbl:IsA("Model") and (tbl.PrimaryPart or tbl:FindFirstChildWhichIsA("BasePart")) or tbl
			if p and p:IsA("BasePart") and (p.Position - root.Position).Magnitude <= 18 then
				return true
			end
		end
	end
	return false
end

local function refreshCraftingLockState()
	local unlocked = checkNearCraftingTable()
	if unlocked then
		tableSectionHeader.Text = "CRAFTING TABLE (UNLOCKED)"
		tableSectionHeader.TextColor3 = COLORS.green
	else
		tableSectionHeader.Text = "CRAFTING TABLE (Place & stand near one)"
		tableSectionHeader.TextColor3 = Color3.fromRGB(255, 168, 96)
	end
	for _, entry in ipairs(tableRecipeButtons) do
		entry.btn.BackgroundColor3 = unlocked and entry.activeColor or COLORS.locked
		entry.btn.TextTransparency = unlocked and 0 or 0.35
	end
end

local hintsPanel
local function toggleCraft()
	craftPanel.Visible = not craftPanel.Visible
	if craftPanel.Visible then
		if hintsPanel then
			hintsPanel.Visible = false
		end
		refreshCraftingLockState()
	end
end

-- ===== Escape Hints Modal (Readable Clues + Live Progress for All 6 Endings) =====
hintsPanel = make("Frame", {
	Size = UDim2.fromOffset(470, 440),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.05,
	Visible = false,
	ZIndex = 10,
}, gui)
attachResponsiveScale(hintsPanel, 0.56, 620)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, hintsPanel)
addStroke(hintsPanel, Color3.fromRGB(82, 162, 232), 3)

local hintsHeader = make("Frame", {
	Size = UDim2.new(1, -24, 0, 36),
	Position = UDim2.fromOffset(12, 10),
	BackgroundTransparency = 1,
	ZIndex = 11,
}, hintsPanel)
makeLabel({
	Size = UDim2.new(1, -40, 1, 0),
	Text = "ESCAPE HINTS & CLUES",
	TextSize = 23,
	TextColor3 = Color3.fromRGB(162, 214, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 12,
}, hintsHeader)
local hintsClose = make("TextButton", {
	Size = UDim2.fromOffset(32, 32),
	Position = UDim2.new(1, -32, 0, 2),
	BackgroundColor3 = Color3.fromRGB(215, 48, 56),
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 20,
	Text = "X",
	ZIndex = 12,
}, hintsHeader)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, hintsClose)
addStroke(hintsClose, Color3.new(0, 0, 0), 2)
hintsClose.MouseButton1Click:Connect(function() hintsPanel.Visible = false end)

local hintsScroll = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -60),
	Position = UDim2.fromOffset(12, 50),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 5,
	ZIndex = 11,
}, hintsPanel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, hintsScroll)

local discoveredEndings = {}
local hasAnyDiscovered = false
local hintCards = {}
local hintCardFrames = {}
local HINT_DEFS = {
	{
		id = "Rescue",
		title = "RESCUE SIGNAL (Helicopter)",
		accent = Color3.fromRGB(255, 198, 92),
		clue = "First inspect the Radio Blueprint at the Lab Bunker (Southeast). Collect 6 Radio Parts scattered across distant villages & cabins, install them at Radio Tower (Southwest), then defend Helipad (Northeast) for 1 night.",
	},
	{
		id = "River",
		title = "RIVER ESCAPE (Hidden Boat)",
		accent = Color3.fromRGB(108, 206, 255),
		clue = "Follow the winding riverbanks to the Hidden Boat. Repair it with 5 Fuel Cans, 2 Paddles, and 2 Engine Parts (search distant Gas Stations, Villages & Cabins).",
	},
	{
		id = "WalkOut",
		title = "WALK OUT (Highway 9 North)",
		accent = Color3.fromRGB(152, 232, 138),
		clue = "Search distant clearings, tents & cabins for 8 Map Pieces. Once you have all 8, return to Highway 9 Exit (North) during Day or Dusk.",
	},
	{
		id = "Origin",
		title = "THE ORIGIN (Lab Bunker SE)",
		accent = Color3.fromRGB(118, 255, 182),
		clue = "Find 4 glowing green Lab Keycards hidden in faraway cabins and villages. Insert them at the Lab Bunker (Southeast) to unlock the vault and extract the Origin Viral Sample.",
	},
	{
		id = "Nest",
		title = "BURN THE NEST (Secret - Deep South)",
		accent = Color3.fromRGB(255, 108, 108),
		clue = "Pour 8 Fuel Cans around the roots of the Giant Infected Tree, then ignite the nest at Night.",
	},
}

for idx, def in ipairs(HINT_DEFS) do
	local card = make("Frame", {
		Size = UDim2.new(1, -8, 0, 108),
		BackgroundColor3 = Color3.fromRGB(30, 34, 44),
		BackgroundTransparency = 0.08,
		LayoutOrder = idx,
		Visible = false,
		ZIndex = 12,
	}, hintsScroll)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, card)
	addStroke(card, def.accent, 2)

	makeLabel({
		Size = UDim2.new(1, -16, 0, 22),
		Position = UDim2.fromOffset(8, 5),
		Text = def.title,
		TextSize = 16,
		TextColor3 = def.accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 13,
	}, card)

	local progLbl = makeLabel({
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.fromOffset(8, 27),
		Text = "",
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 232, 148),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 13,
	}, card)

	makeLabel({
		Size = UDim2.new(1, -16, 0, 58),
		Position = UDim2.fromOffset(8, 46),
		Text = def.clue,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(224, 228, 238),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		ZIndex = 13,
	}, card)

	hintCards[def.id] = progLbl
	hintCardFrames[def.id] = card
end

local function discoverEnding(endingId, labelText)
	if discoveredEndings[endingId] then
		return
	end
	discoveredEndings[endingId] = true
	hasAnyDiscovered = true
	hintsButton.Visible = true
	if hintCardFrames[endingId] then
		hintCardFrames[endingId].Visible = true
	end
	refreshHintsModal()
	noticeCount += 1
	local myCount = noticeCount
	noticeLabel.Text = ("Discovered %s! Press H for Escape Hint."):format(labelText)
	task.delay(4.0, function()
		if noticeCount == myCount then
			noticeLabel.Text = ""
		end
	end)
end

refreshHintsModal = function()
	for id, frame in pairs(hintCardFrames) do
		frame.Visible = (discoveredEndings[id] == true)
	end
	local es = ReplicatedStorage:FindFirstChild("EndingState")
	if not es then
		return
	end
	local bp = es:GetAttribute("BlueprintSeen") == true
	local rInst = es:GetAttribute("RadioInstalled") or 0
	local rBag = es:GetAttribute("RadioParts") or 0
	local bFuel = es:GetAttribute("BoatFuel") or 0
	local bPad = es:GetAttribute("BoatPaddles") or 0
	local bEng = es:GetAttribute("BoatEngine") or 0
	local fBag = es:GetAttribute("Fuel") or 0
	local pBag = es:GetAttribute("Paddles") or 0
	local eBag = es:GetAttribute("EngineParts") or 0
	local maps = es:GetAttribute("MapPieces") or 0
	local bCards = es:GetAttribute("BunkerCards") or 0
	local cBag = es:GetAttribute("Keycards") or 0
	local nFuel = es:GetAttribute("NestFuel") or 0

	if hintCards.Rescue then
		hintCards.Rescue.Text = ("Progress: Blueprint [%s] | Radio %d/6 (Bag: %d)"):format(bp and "FOUND" or "MISSING", rInst, rBag)
	end
	if hintCards.River then
		hintCards.River.Text = ("Progress: Fuel %d/5 (Bag:%d) | Paddle %d/2 (Bag:%d) | Engine %d/2 (Bag:%d)"):format(bFuel, fBag, bPad, pBag, bEng, eBag)
	end
	if hintCards.WalkOut then
		hintCards.WalkOut.Text = ("Progress: Map Pieces %d/8"):format(maps)
	end
	if hintCards.Origin then
		hintCards.Origin.Text = ("Progress: Keycards %d/4 (Bag: %d)"):format(bCards, cBag)
	end
	if hintCards.Nest then
		hintCards.Nest.Text = ("Progress: Nest Fuel %d/8 (Bag: %d)"):format(nFuel, fBag)
	end
end
refreshHintsModal()
nightNumber.Changed:Connect(refreshHintsModal)

local function toggleHints()
	if not hasAnyDiscovered then
		return
	end
	hintsPanel.Visible = not hintsPanel.Visible
	if hintsPanel.Visible then
		craftPanel.Visible = false
		refreshHintsModal()
	end
end

openCraftingEvent.OnClientEvent:Connect(function()
	hintsPanel.Visible = false
	craftPanel.Visible = true
	refreshCraftingLockState()
end)

craftButton.MouseButton1Click:Connect(toggleCraft)
hintsButton.MouseButton1Click:Connect(toggleHints)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.C then
		toggleCraft()
	elseif input.KeyCode == Enum.KeyCode.H then
		toggleHints()
	elseif input.KeyCode == Enum.KeyCode.Backspace then
		dropItemEvent:FireServer()
	end
end)

-- ===== Consumable, Cooldown & Combat Animation State =====
local eatAnimUntil = 0
local lastEatClick = 0
local medHold = nil -- { tool, weaponId, display, duration, startTime, input }
local swingAnim = nil -- { style, startTime, duration, combo }
local swingCombo = 0
local lastComboTime = 0
local gunRecoilUntil = 0
local gunRecoilPower = 0
local toolCooldownEnd = setmetatable({}, { __mode = "k" })
local toolCooldownDur = setmetatable({}, { __mode = "k" })

local DEFAULT_WEAPON_COOLDOWNS = {
	AssassinKnife = 0.42,
	Katana = 0.62,
	HunterSword = 0.70,
	IronSword = 0.70,
	WoodSword = 0.72,
	StoneSword = 0.74,
	Torch = 0.72,
	Club = 0.78,
	Spear = 0.82,
	StoneSpear = 0.84,
	WoodAxe = 0.85,
	StoneAxe = 0.86,
	IronAxe = 0.90,
	WoodPickaxe = 0.85,
	Pickaxe = 0.86,
	IronPickaxe = 0.86,
	HunterBlade = 0.95,
	Pistol = 0.45,
	Shotgun = 1.20,
}

local function getEffectiveToolCooldown(tool)
	if not tool then
		return 0.75
	end
	local wid = tool:GetAttribute("WeaponId") or ""
	local base = tool:GetAttribute("Cooldown") or DEFAULT_WEAPON_COOLDOWNS[wid] or 0.75
	if tool:GetAttribute("CanChop") == true then
		base *= (player:GetAttribute("SwingSpeedMult") or 1.0)
	end
	if tool:GetAttribute("SamuraiWeapon") == true and player:GetAttribute("EquippedClass") == "Samurai" then
		base *= (player:GetAttribute("MeleeSwingSpeedMult") or 1.0)
	end
	return math.max(0.24, base)
end

local function classifyWeaponStyle(kind, wid)
	if kind == "torch" then
		return "torch"
	elseif kind == "build" then
		return "build"
	elseif kind == "gun" then
		return (wid == "Shotgun") and "shotgun" or "pistol"
	elseif kind == "flashlight" then
		return "flashlight"
	elseif kind == "food" then
		return "food"
	elseif kind == "medicine" then
		return (wid == "Medkit") and "medkit" or "bandage"
	elseif kind == "material" then
		return "material"
	elseif kind == "melee" then
		if wid == "Spear" or wid == "StoneSpear" then
			return "spear"
		elseif wid == "AssassinKnife" then
			return "knife"
		elseif wid == "Katana" then
			return "katana"
		elseif wid == "HunterBlade" then
			return "blade"
		elseif wid == "WoodSword" or wid == "StoneSword" or wid == "IronSword" or wid == "HunterSword" then
			return "sword"
		elseif wid == "WoodAxe" or wid == "StoneAxe" or wid == "IronAxe" then
			return "axe"
		elseif wid == "WoodPickaxe" or wid == "Pickaxe" or wid == "IronPickaxe" then
			return "pickaxe"
		elseif wid == "Club" then
			return "club"
		end
		return "axe"
	end
	return nil
end

local function triggerToolAnim(tool, cooldownSec)
	local kind = tool:GetAttribute("Kind")
	local wid = tool:GetAttribute("WeaponId") or ""
	local now = os.clock()
	local style = classifyWeaponStyle(kind, wid)
	if not style then
		return
	end
	-- Reset combo cleanly if player paused swinging
	if (now - lastComboTime) > 1.85 then
		swingCombo = 0
	end
	lastComboTime = now

	if kind == "melee" or kind == "torch" then
		local maxCombo = (style == "sword" or style == "katana" or style == "knife") and 3
			or ((style == "axe" or style == "blade" or style == "spear") and 2 or 1)
		swingCombo = (swingCombo % maxCombo) + 1
		local cd = cooldownSec or getEffectiveToolCooldown(tool)
		-- Span nearly the entire cooldown so windup -> impact -> follow-through -> recovery flows seamlessly!
		local dur = math.clamp(cd * 0.94, 0.30, 0.96)
		swingAnim = { tool = tool, style = style, startTime = now, duration = dur, combo = swingCombo }
	elseif kind == "build" then
		swingAnim = { tool = tool, style = "build", startTime = now, duration = 0.36, combo = 1 }
	end
end

-- ===== Floating 3D Brown Resource Chop / Mine HP Popups ("1 HP", "2 HP" scattering randomly L/R/U/D!) =====
local activeWorldPops = {}

local function spawnResourceHitPopup(hitPos, dealt, kind)
	if typeof(hitPos) ~= "Vector3" then
		return
	end
	local char = player.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	if myRoot and (myRoot.Position - hitPos).Magnitude > 110 then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "ResourceHitPopAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.12, 0.12, 0.12)
	anchor.CFrame = CFrame.new(hitPos)
	anchor.Parent = workspace

	-- Subtle burst of wood splinters / stone chips right at the impact point
	local chips = Instance.new("ParticleEmitter")
	chips.Color = (kind == "Rock")
		and ColorSequence.new(Color3.fromRGB(168, 174, 184), Color3.fromRGB(92, 96, 106))
		or ColorSequence.new(Color3.fromRGB(154, 98, 48), Color3.fromRGB(88, 54, 26))
	chips.Size = NumberSequence.new(0.22, 0.06)
	chips.Transparency = NumberSequence.new(0.05, 1)
	chips.Lifetime = NumberRange.new(0.25, 0.48)
	chips.Speed = NumberRange.new(4, 9)
	chips.SpreadAngle = Vector2.new(80, 80)
	chips.Acceleration = Vector3.new(0, -24, 0)
	chips.Rate = 0
	chips.Parent = anchor
	chips:Emit(7)

	local bb = Instance.new("BillboardGui")
	bb.Name = "HitPopGui"
	bb.Size = UDim2.fromOffset(120, 44)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 95
	bb.StudsOffsetWorldSpace = Vector3.zero
	bb.Parent = anchor

	local isRock = (kind == "Rock")
	local txtColor = isRock and Color3.fromRGB(186, 194, 206) or Color3.fromRGB(172, 110, 56)
	local strokeColor = isRock and Color3.fromRGB(24, 26, 32) or Color3.fromRGB(46, 24, 10)
	local amt = math.max(1, math.floor(tonumber(dealt) or 1))

	local lbl = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		Text = ("%d HP"):format(amt),
		TextSize = 24,
		TextColor3 = txtColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 10,
	}, bb)
	local st = addTextStroke(lbl, strokeColor, 3.0)
	local sc = make("UIScale", { Scale = 0.30 }, lbl)

	-- Random fling in ALL directions (Left, Right, Up, Down) relative to the player's camera view!
	local cam = workspace.CurrentCamera
	local rightVec = cam and Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z) or Vector3.new(1, 0, 0)
	if rightVec.Magnitude < 0.05 then
		rightVec = Vector3.new(1, 0, 0)
	else
		rightVec = rightVec.Unit
	end
	local forwardVec = cam and Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) or Vector3.new(0, 0, -1)
	if forwardVec.Magnitude < 0.05 then
		forwardVec = Vector3.new(0, 0, -1)
	else
		forwardVec = forwardVec.Unit
	end

	-- Pick random fling mode: 1=Up-Left, 2=Up-Right, 3=Down-Left, 4=Down-Right, 5=High-Up, 6=Low-Down
	local mode = math.random(1, 6)
	local vx, vy
	if mode == 1 then
		vx = -(3.4 + math.random() * 3.4)
		vy = 3.8 + math.random() * 3.2
	elseif mode == 2 then
		vx = (3.4 + math.random() * 3.4)
		vy = 3.8 + math.random() * 3.2
	elseif mode == 3 then
		vx = -(3.6 + math.random() * 3.2)
		vy = -(1.4 + math.random() * 2.8)
	elseif mode == 4 then
		vx = (3.6 + math.random() * 3.2)
		vy = -(1.4 + math.random() * 2.8)
	elseif mode == 5 then
		vx = (math.random() - 0.5) * 3.2
		vy = 5.4 + math.random() * 3.0
	else
		vx = (math.random() - 0.5) * 3.4
		vy = -(2.4 + math.random() * 2.6)
	end
	local vz = -0.8 - math.random() * 1.4 -- pop slightly toward camera so bark never hides it
	local initVel = rightVec * vx + Vector3.new(0, vy, 0) + forwardVec * vz
	local rotSign = (vx >= 0) and 1 or -1

	table.insert(activeWorldPops, {
		anchor = anchor,
		bb = bb,
		label = lbl,
		stroke = st,
		scale = sc,
		born = os.clock(),
		duration = 0.78,
		offset = Vector3.new((math.random() - 0.5) * 0.35, (math.random() - 0.5) * 0.35, 0),
		vel = initVel,
		gravity = (vy >= 0) and -11.0 or -4.2,
		rotStart = -rotSign * math.random(4, 12),
		rotEnd = rotSign * math.random(18, 42),
	})
end

resourceHitEffectEvent.OnClientEvent:Connect(spawnResourceHitPopup)

local useProgressBg = make("Frame", {
	Name = "UseProgressBar",
	Size = UDim2.fromOffset(264, 30),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -120),
	BackgroundColor3 = Color3.fromRGB(22, 24, 28),
	Visible = false,
	ZIndex = 14,
}, gui)
attachResponsiveScale(useProgressBg, 0.72, 720)
make("UICorner", { CornerRadius = UDim.new(0, 9) }, useProgressBg)
addStroke(useProgressBg, Color3.new(0, 0, 0), 2.5)

local useProgressFill = make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = COLORS.green,
	ZIndex = 15,
}, useProgressBg)
make("UICorner", { CornerRadius = UDim.new(0, 7) }, useProgressFill)

local useProgressText = makeLabel({
	Size = UDim2.fromScale(1, 1),
	Text = "",
	TextSize = 16,
	ZIndex = 16,
}, useProgressBg)

local function cancelMedHold(notifyServer)
	if medHold then
		medHold = nil
		useProgressBg.Visible = false
		if notifyServer then
			useMedicineEvent:FireServer("Cancel")
		end
	end
end

-- PC Left-Click Hold & Mobile Touch Hold for Bandage (1.5s) and Medkit (3.0s)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if medHold then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local held = char and char:FindFirstChildOfClass("Tool")
	if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
		return
	end
	if not held or held:GetAttribute("Kind") ~= "medicine" then
		return
	end
	if hum.Health >= hum.MaxHealth then
		useMedicineEvent:FireServer("Start")
		return
	end
	local dur = held:GetAttribute("UseDuration") or 1.5
	local wid = held:GetAttribute("WeaponId") or "Bandage"
	medHold = {
		tool = held,
		weaponId = wid,
		display = held.Name,
		duration = dur,
		startTime = os.clock(),
		input = input,
	}
	useProgressFill.BackgroundColor3 = (wid == "Medkit") and Color3.fromRGB(224, 62, 68) or COLORS.green
	useProgressFill.Size = UDim2.fromScale(0, 1)
	useProgressBg.Visible = true
	useMedicineEvent:FireServer("Start")
end)

UserInputService.InputEnded:Connect(function(input)
	if medHold and (input == medHold.input or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		cancelMedHold(true)
	end
end)

-- ===== Equipped Item HP / Durability / Build HP / Ammo / Food / Material / Medicine Counter =====
local itemStatusLabel = makeLabel({
	Size = UDim2.new(0, 340, 0, 28),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -56),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 18,
	Visible = false,
	ZIndex = 6,
}, gui)

local function formatToolStatus(tool)
	local kind = tool:GetAttribute("Kind")
	local dur = tool:GetAttribute("Durability")
	local maxDur = tool:GetAttribute("MaxDurability")
	if kind == "flashlight" then
		local isOn = tool:GetAttribute("FlashlightOn") == true
		local bat = math.max(0, math.ceil(tool:GetAttribute("Battery") or 0))
		local maxBat = math.max(1, tool:GetAttribute("MaxBattery") or 300)
		local mins = math.floor(bat / 60)
		local secs = bat % 60
		local pct = math.clamp(math.ceil((bat / maxBat) * 100), 0, 100)
		return ("%s  |  Battery: %d:%02d (%d%%)"):format(isOn and "ON" or "OFF", mins, secs, pct)
	elseif kind == "gun" then
		local ammo = tool:GetAttribute("Ammo") or 0
		if dur and maxDur then
			return ("Ammo: %d  |  HP: %d/%d"):format(ammo, dur, maxDur)
		end
		return ("Ammo: %d"):format(ammo)
	elseif kind == "build" then
		local hp = tool:GetAttribute("StructureHP") or 120
		return ("Build HP: %d"):format(hp)
	elseif kind == "food" then
		local qty = tool:GetAttribute("Quantity") or 1
		local restore = tool:GetAttribute("HungerRestore") or 25
		return ("x%d  |  +%d Hunger (Click/Tap)"):format(qty, restore)
	elseif kind == "material" then
		local qty = tool:GetAttribute("Quantity") or 1
		return ("x%d  |  Crafting Material"):format(qty)
	elseif kind == "medicine" then
		local wid = tool:GetAttribute("WeaponId")
		local baseHeal = (wid == "Medkit") and 75 or 30
		local bonus = player:GetAttribute("MedicineBonusHeal") or 0
		local holdSec = tool:GetAttribute("UseDuration") or 1.5
		return ("+%d HP  |  Hold %.1fs"):format(baseHeal + bonus, holdSec)
	elseif dur and maxDur then
		return ("Item HP: %d/%d"):format(dur, maxDur)
	end
	return ""
end

-- ===== Custom 3D-Icon Hotbar (No Top Slot Numbers, No Text Names, Bottom-Right xN Multiplier!) =====
local hotbarWrap = make("Frame", {
	Name = "CustomHotbar",
	Size = UDim2.fromOffset(0, 62),
	AutomaticSize = Enum.AutomaticSize.X,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	BackgroundTransparency = 1,
	ZIndex = 10,
}, gui)
attachResponsiveScale(hotbarWrap, 0.72, 720)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 7),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, hotbarWrap)

local hotbarOrder = {} -- ordered list of Tool instances (stable across equip/unequip!)
local hotbarSlots = {} -- [tool] = { btn, stroke, vp, worldModel, cam, countLbl, barBg, barFill, onDot }

local function populateToolViewport(tool, slot)
	if not slot or not slot.worldModel or not slot.worldModel.Parent then
		return
	end
	slot.worldModel:ClearAllChildren()

	local visParts = {}
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			table.insert(visParts, d)
		end
	end
	if #visParts == 0 then
		local fallback = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart", true)
		if fallback then
			table.insert(visParts, fallback)
		end
	end
	if #visParts == 0 then
		return
	end

	local refPart = tool:FindFirstChild("Handle") or visParts[1]
	local refCF = refPart.CFrame

	-- Compute local-space AABB across all visible parts
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local relList = {}
	for _, orig in ipairs(visParts) do
		local rel = refCF:ToObjectSpace(orig.CFrame)
		local sz = orig.Size
		local hx = (math.abs(rel.RightVector.X) * sz.X + math.abs(rel.UpVector.X) * sz.Y + math.abs(rel.LookVector.X) * sz.Z) * 0.5
		local hy = (math.abs(rel.RightVector.Y) * sz.X + math.abs(rel.UpVector.Y) * sz.Y + math.abs(rel.LookVector.Y) * sz.Z) * 0.5
		local hz = (math.abs(rel.RightVector.Z) * sz.X + math.abs(rel.UpVector.Z) * sz.Y + math.abs(rel.LookVector.Z) * sz.Z) * 0.5
		local p = rel.Position
		if p.X - hx < minX then minX = p.X - hx end
		if p.X + hx > maxX then maxX = p.X + hx end
		if p.Y - hy < minY then minY = p.Y - hy end
		if p.Y + hy > maxY then maxY = p.Y + hy end
		if p.Z - hz < minZ then minZ = p.Z - hz end
		if p.Z + hz > maxZ then maxZ = p.Z + hz end
		table.insert(relList, { orig = orig, rel = rel })
	end

	local center = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	local extX, extY, extZ = math.max(0.1, maxX - minX), math.max(0.1, maxY - minY), math.max(0.1, maxZ - minZ)
	local radius = math.sqrt(extX * extX + extY * extY + extZ * extZ) * 0.5

	-- Clean iconic display angle so every weapon, axe head, sword, pickaxe, stick, stone, scrap, berry & flashlight pops in full profile!
	local kind = tool:GetAttribute("Kind")
	local rotCF
	if kind == "flashlight" or kind == "gun" then
		rotCF = CFrame.Angles(math.rad(-14), math.rad(42), math.rad(-18))
	elseif kind == "melee" or kind == "torch" then
		-- If weapon blade/head extends along Z (forward), rotate 90° around Y so full side silhouette faces the hotbar camera!
		local baseSideRot = (extZ > extX * 1.15) and CFrame.Angles(0, math.rad(90), 0) or CFrame.new()
		rotCF = CFrame.Angles(math.rad(-8), math.rad(18), math.rad(-28)) * baseSideRot
	else
		rotCF = CFrame.Angles(math.rad(-22), math.rad(38), math.rad(6))
	end

	local previewModel = Instance.new("Model")
	previewModel.Name = "Preview"
	for _, entry in ipairs(relList) do
		local c = entry.orig:Clone()
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("WeldConstraint") or ch:IsA("Weld") or ch:IsA("Motor6D") or ch:IsA("ProximityPrompt") or ch:IsA("LuaSourceContainer") or ch:IsA("SpotLight") or ch:IsA("PointLight") or ch:IsA("SurfaceLight") or ch:IsA("Fire") or ch:IsA("Attachment") then
				ch:Destroy()
			end
		end
		if c.Transparency >= 0.95 then
			c.Transparency = 0
		end
		c.Anchored = true
		c.CanCollide = false
		c.CastShadow = false
		local centeredRel = CFrame.new(-center) * entry.rel
		c.CFrame = rotCF * centeredRel
		c.Parent = previewModel
	end
	previewModel.Parent = slot.worldModel

	local fov = 36
	slot.cam.FieldOfView = fov
	local dist = math.max(1.1, (radius / math.sin(math.rad(fov * 0.5))) * 0.92)
	slot.cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, dist), Vector3.zero)
end

local function updateHotbarSlotState(tool)
	local slot = hotbarSlots[tool]
	if not slot then
		return
	end
	local char = player.Character
	local isEquipped = (char ~= nil and tool.Parent == char)
	slot.btn.BackgroundColor3 = isEquipped and Color3.fromRGB(48, 54, 66) or Color3.fromRGB(22, 26, 32)
	slot.btn.BackgroundTransparency = isEquipped and 0.06 or 0.22
	slot.stroke.Color = isEquipped and Color3.fromRGB(255, 212, 86) or Color3.fromRGB(10, 12, 16)
	slot.stroke.Thickness = isEquipped and 3.0 or 2.2

	local kind = tool:GetAttribute("Kind")
	if kind == "material" or kind == "food" then
		local qty = tool:GetAttribute("Quantity") or 1
		slot.countLbl.Text = "x" .. tostring(qty)
		slot.countLbl.TextColor3 = Color3.new(1, 1, 1)
		slot.countLbl.Visible = true
	elseif kind == "gun" then
		local ammo = tool:GetAttribute("Ammo") or 0
		slot.countLbl.Text = tostring(ammo)
		slot.countLbl.TextColor3 = Color3.fromRGB(255, 216, 110)
		slot.countLbl.Visible = true
	else
		slot.countLbl.Visible = false
	end

	-- Bottom micro-bar for Flashlight 5-min Battery or damaged Melee/Torch durability
	if kind == "flashlight" then
		local bat = math.max(0, tool:GetAttribute("Battery") or 0)
		local maxBat = math.max(1, tool:GetAttribute("MaxBattery") or 300)
		local frac = math.clamp(bat / maxBat, 0, 1)
		slot.barBg.Visible = true
		slot.barFill.Size = UDim2.fromScale(frac, 1)
		slot.barFill.BackgroundColor3 = (frac > 0.5) and Color3.fromRGB(78, 224, 112)
			or ((frac > 0.2) and Color3.fromRGB(250, 204, 42) or Color3.fromRGB(232, 54, 58))
		slot.onDot.Visible = (tool:GetAttribute("FlashlightOn") == true)
	elseif (kind == "melee" or kind == "torch") then
		local dur = tool:GetAttribute("Durability")
		local maxDur = tool:GetAttribute("MaxDurability")
		if dur and maxDur and maxDur > 0 and dur < maxDur then
			local frac = math.clamp(dur / maxDur, 0, 1)
			slot.barBg.Visible = true
			slot.barFill.Size = UDim2.fromScale(frac, 1)
			slot.barFill.BackgroundColor3 = (frac > 0.5) and Color3.fromRGB(78, 224, 112)
				or ((frac > 0.25) and Color3.fromRGB(250, 198, 42) or Color3.fromRGB(232, 54, 58))
		else
			slot.barBg.Visible = false
		end
		slot.onDot.Visible = false
	else
		slot.barBg.Visible = false
		slot.onDot.Visible = false
	end
end

local function toggleEquipTool(tool)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
		return
	end
	if tool.Parent == char then
		hum:UnequipTools()
	elseif tool.Parent == player:FindFirstChildOfClass("Backpack") then
		hum:EquipTool(tool)
	end
end

local function rebuildHotbar()
	local bag = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local present = {}
	if bag then
		for _, item in ipairs(bag:GetChildren()) do
			if item:IsA("Tool") then
				present[item] = true
			end
		end
	end
	if char then
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Tool") then
				present[item] = true
			end
		end
	end

	-- Remove destroyed/dropped tools from order & UI
	for i = #hotbarOrder, 1, -1 do
		local t = hotbarOrder[i]
		if not present[t] then
			table.remove(hotbarOrder, i)
			local slot = hotbarSlots[t]
			if slot then
				if slot.btn then slot.btn:Destroy() end
				hotbarSlots[t] = nil
			end
		end
	end

	-- Append newly gained tools in arrival order
	local function addNewFrom(container)
		if not container then return end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and not hotbarSlots[item] then
				table.insert(hotbarOrder, item)
				local btn = make("TextButton", {
					Name = "Slot_" .. item.Name,
					Size = UDim2.fromOffset(60, 60),
					BackgroundColor3 = Color3.fromRGB(22, 26, 32),
					BackgroundTransparency = 0.22,
					Text = "",
					AutoButtonColor = false,
					ZIndex = 11,
				}, hotbarWrap)
				make("UICorner", { CornerRadius = UDim.new(0, 10) }, btn)
				local stroke = addStroke(btn, Color3.fromRGB(10, 12, 16), 2.2)

				local vp = make("ViewportFrame", {
					Name = "Icon3D",
					Size = UDim2.fromScale(0.90, 0.90),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.48),
					BackgroundTransparency = 1,
					Ambient = Color3.fromRGB(226, 230, 238),
					LightColor = Color3.fromRGB(255, 252, 244),
					LightDirection = Vector3.new(-1, -1.2, -1),
					ZIndex = 12,
				}, btn)
				local wm = Instance.new("WorldModel")
				wm.Parent = vp
				local cam = Instance.new("Camera")
				cam.Parent = vp
				vp.CurrentCamera = cam

				-- Bottom-right stack multiplier (e.g. x3, x6) — NO top slot numbers, NO text names!
				local countLbl = make("TextLabel", {
					Name = "Count",
					Size = UDim2.fromOffset(44, 18),
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -4, 1, -3),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 15,
					TextColor3 = Color3.new(1, 1, 1),
					TextXAlignment = Enum.TextXAlignment.Right,
					TextYAlignment = Enum.TextYAlignment.Bottom,
					Text = "",
					Visible = false,
					ZIndex = 14,
				}, btn)
				addTextStroke(countLbl, Color3.new(0, 0, 0), 2.2)

				-- Bottom micro progress bar (Flashlight battery / Melee durability)
				local barBg = make("Frame", {
					Name = "MicroBarBg",
					Size = UDim2.new(1, -12, 0, 4),
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -4),
					BackgroundColor3 = Color3.fromRGB(16, 18, 22),
					BorderSizePixel = 0,
					Visible = false,
					ZIndex = 13,
				}, btn)
				make("UICorner", { CornerRadius = UDim.new(1, 0) }, barBg)
				local barFill = make("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.fromRGB(78, 224, 112),
					BorderSizePixel = 0,
					ZIndex = 14,
				}, barBg)
				make("UICorner", { CornerRadius = UDim.new(1, 0) }, barFill)

				-- Warm indicator dot when Flashlight is switched ON
				local onDot = make("Frame", {
					Name = "OnDot",
					Size = UDim2.fromOffset(8, 8),
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -6, 0, 6),
					BackgroundColor3 = Color3.fromRGB(255, 228, 92),
					BorderSizePixel = 0,
					Visible = false,
					ZIndex = 14,
				}, btn)
				make("UICorner", { CornerRadius = UDim.new(1, 0) }, onDot)
				addStroke(onDot, Color3.new(0, 0, 0), 1.4)

				-- Subtle translucent cooldown sweep overlay on active melee/gun hotbar slots
				local cdOverlay = make("Frame", {
					Name = "CooldownSweep",
					Size = UDim2.fromScale(1, 0),
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					BackgroundColor3 = Color3.fromRGB(8, 10, 14),
					BackgroundTransparency = 0.44,
					BorderSizePixel = 0,
					Visible = false,
					ZIndex = 13,
				}, btn)
				make("UICorner", { CornerRadius = UDim.new(0, 10) }, cdOverlay)

				local slot = {
					btn = btn,
					stroke = stroke,
					vp = vp,
					worldModel = wm,
					cam = cam,
					countLbl = countLbl,
					barBg = barBg,
					barFill = barFill,
					onDot = onDot,
					cdOverlay = cdOverlay,
				}
				hotbarSlots[item] = slot
				populateToolViewport(item, slot)

				-- Refresh 3D icon if custom visuals attach right after tool creation
				local refreshQueued = false
				item.DescendantAdded:Connect(function(desc)
					if desc:IsA("BasePart") and not refreshQueued then
						refreshQueued = true
						task.delay(0.08, function()
							refreshQueued = false
							if hotbarSlots[item] == slot then
								populateToolViewport(item, slot)
							end
						end)
					end
				end)

				btn.MouseButton1Click:Connect(function()
					toggleEquipTool(item)
				end)
			end
		end
	end
	addNewFrom(bag)
	addNewFrom(char)

	for idx, t in ipairs(hotbarOrder) do
		local slot = hotbarSlots[t]
		if slot then
			slot.btn.LayoutOrder = idx
			updateHotbarSlotState(t)
		end
	end
end

-- Silent PC number keys 1-9, 0 still equip slots 1-10 even though slot numbers are hidden!
local SLOT_KEY_INDEX = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	local slotIdx = SLOT_KEY_INDEX[input.KeyCode]
	if slotIdx and hotbarOrder[slotIdx] then
		toggleEquipTool(hotbarOrder[slotIdx])
	end
end)

local function watchTool(tool)
	if not tool:IsA("Tool") then
		return
	end
	local function showStatus()
		local txt = formatToolStatus(tool)
		itemStatusLabel.Text = txt
		itemStatusLabel.Visible = (txt ~= "")
	end
	for _, attr in ipairs({ "Ammo", "Durability", "MaxDurability", "StructureHP", "Quantity", "Battery", "MaxBattery", "FlashlightOn" }) do
		tool:GetAttributeChangedSignal(attr):Connect(function()
			updateHotbarSlotState(tool)
			if tool.Parent == player.Character then
				showStatus()
			end
		end)
	end
	tool.Equipped:Connect(function()
		showStatus()
		rebuildHotbar()
	end)
	tool.Unequipped:Connect(function()
		if medHold and medHold.tool == tool then
			cancelMedHold(true)
		end
		if swingAnim and swingAnim.tool == tool then
			swingAnim = nil
		end
		local char = player.Character
		local other = char and char:FindFirstChildOfClass("Tool")
		if not other or other == tool then
			itemStatusLabel.Visible = false
		end
		rebuildHotbar()
	end)
	local kind = tool:GetAttribute("Kind")
	if kind == "gun" then
		tool.Activated:Connect(function()
			local now = os.clock()
			if now < (toolCooldownEnd[tool] or 0) then
				return
			end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
				return
			end
			local ammo = tool:GetAttribute("Ammo") or 0
			local cd = getEffectiveToolCooldown(tool)
			if ammo > 0 then
				toolCooldownEnd[tool] = now + cd
				toolCooldownDur[tool] = cd
				local isShotgun = (tool:GetAttribute("WeaponId") == "Shotgun")
				gunRecoilPower = isShotgun and 1.0 or 0.62
				gunRecoilUntil = now + (isShotgun and 0.30 or 0.20)
			end
			shootEvent:FireServer(mouse.Hit.Position)
		end)
	elseif kind == "melee" or kind == "torch" or kind == "build" then
		tool.Activated:Connect(function()
			local now = os.clock()
			if now < (toolCooldownEnd[tool] or 0) then
				return
			end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
				return
			end
			local cd = getEffectiveToolCooldown(tool)
			toolCooldownEnd[tool] = now + cd
			toolCooldownDur[tool] = cd
			triggerToolAnim(tool, cd)
		end)
	elseif kind == "food" then
		-- Left-Click (PC) or Tap (Mobile) eats the equipped food item with eating animation!
		tool.Activated:Connect(function()
			local now = os.clock()
			if now - lastEatClick < 0.75 then
				return
			end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
				return
			end
			lastEatClick = now
			local maxH = player:GetAttribute("MaxHunger") or 100
			local curH = player:GetAttribute("Hunger")
			if curH == nil then curH = maxH end
			if curH < maxH - 0.1 then
				eatAnimUntil = now + 0.80
			end
			eatBerryEvent:FireServer()
		end)
	end
end

local backpack = player:WaitForChild("Backpack")
local function watchContainerForHotbar(container)
	if not container then
		return
	end
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") and not item:GetAttribute("WatchedByClient") then
			item:SetAttribute("WatchedByClient", true)
			watchTool(item)
		end
	end
	container.ChildAdded:Connect(function(item)
		if item:IsA("Tool") then
			if not item:GetAttribute("WatchedByClient") then
				item:SetAttribute("WatchedByClient", true)
				watchTool(item)
			end
			rebuildHotbar()
		end
	end)
	container.ChildRemoved:Connect(function(item)
		if item:IsA("Tool") then
			task.defer(rebuildHotbar)
		end
	end)
end

local function watchBackpack(bag)
	watchContainerForHotbar(bag)
	if player.Character then
		watchContainerForHotbar(player.Character)
	end
	rebuildHotbar()
end
watchBackpack(backpack)
player.CharacterAdded:Connect(function(newChar)
	cancelMedHold(false)
	itemStatusLabel.Visible = false
	watchContainerForHotbar(newChar)
	watchBackpack(player:WaitForChild("Backpack"))
end)

-- ===== Gunshot Muzzle Flash & Bullet Tracer in the Dark =====
gunshotEffectEvent.OnClientEvent:Connect(function(origin, hitPos, weaponId)
	if typeof(origin) ~= "Vector3" or typeof(hitPos) ~= "Vector3" then
		return
	end
	local flashPart = Instance.new("Part")
	flashPart.Anchored = true
	flashPart.CanCollide = false
	flashPart.CanQuery = false
	flashPart.CanTouch = false
	flashPart.Transparency = 1
	flashPart.Size = Vector3.new(0.2, 0.2, 0.2)
	flashPart.CFrame = CFrame.new(origin)
	flashPart.Parent = workspace

	local muzzle = Instance.new("PointLight")
	muzzle.Color = Color3.fromRGB(255, 206, 120)
	muzzle.Brightness = (weaponId == "Shotgun") and 7 or 4.5
	muzzle.Range = (weaponId == "Shotgun") and 34 or 22
	muzzle.Parent = flashPart
	Debris:AddItem(flashPart, 0.09)

	local dist = (hitPos - origin).Magnitude
	if dist > 1 then
		local beam = Instance.new("Part")
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.Material = Enum.Material.Neon
		beam.Color = Color3.fromRGB(255, 226, 140)
		beam.Transparency = 0.25
		beam.Size = Vector3.new(0.08, 0.08, math.min(dist, 160))
		beam.CFrame = CFrame.lookAt(origin, hitPos) * CFrame.new(0, 0, -math.min(dist, 160) * 0.5)
		beam.Parent = workspace
		TweenService:Create(beam, TweenInfo.new(0.08), { Transparency = 1 }):Play()
		Debris:AddItem(beam, 0.1)
	end
end)

-- ===== Downed 60-Second Bleed-Out Bar at Bottom Center =====
local downedBarBg = make("Frame", {
	Name = "DownedBar",
	Size = UDim2.fromOffset(360, 30),
	Position = UDim2.new(0.5, -180, 1, -68),
	BackgroundColor3 = Color3.fromRGB(28, 18, 20),
	Visible = false,
	ZIndex = 15,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, downedBarBg)
addStroke(downedBarBg, Color3.new(0, 0, 0), 3)

local downedBarFill = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = COLORS.red,
	ZIndex = 16,
}, downedBarBg)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, downedBarFill)

local downedBarText = makeLabel({
	Size = UDim2.fromScale(1, 1),
	Text = "DOWNED - 60s",
	TextSize = 18,
	ZIndex = 17,
}, downedBarBg)

RunService.RenderStepped:Connect(function()
	local char = player.Character
	if char and char:GetAttribute("Downed") and not char:GetAttribute("BledOut") then
		local untilT = char:GetAttribute("DownedUntil") or 0
		local dur = char:GetAttribute("BleedOutDuration") or 60
		local left = math.max(0, untilT - workspace:GetServerTimeNow())
		downedBarBg.Visible = true
		downedBarFill.Size = UDim2.fromScale(math.clamp(left / dur, 0, 1), 1)
		downedBarText.Text = ("DOWNED - Waiting for Revive (%ds)"):format(math.ceil(left))
	else
		downedBarBg.Visible = false
	end
end)

-- ===== Team Wipe Game Over Screen =====
local gameOverCover = make("Frame", {
	Name = "GameOverOverlay",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.25,
	Visible = false,
	ZIndex = 30,
}, gui)

makeLabel({
	Size = UDim2.new(1, 0, 0, 64),
	Position = UDim2.new(0, 0, 0.30, 0),
	TextSize = 54,
	TextColor3 = COLORS.red,
	Text = "GAME OVER",
	ZIndex = 31,
}, gameOverCover)

local gameOverSub = makeLabel({
	Size = UDim2.new(1, 0, 0, 40),
	Position = UDim2.new(0, 0, 0.30, 68),
	TextSize = 26,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "Returning to Lobby in 5s...",
	ZIndex = 31,
}, gameOverCover)

local btnRow = make("Frame", {
	Size = UDim2.fromOffset(420, 64),
	Position = UDim2.new(0.5, -210, 0.30, 130),
	BackgroundTransparency = 1,
	ZIndex = 31,
}, gameOverCover)

local lobbyBtn = make("TextButton", {
	Size = UDim2.fromOffset(195, 58),
	Position = UDim2.fromOffset(0, 0),
	BackgroundColor3 = COLORS.red,
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 26,
	Text = "Lobby",
	ZIndex = 32,
}, btnRow)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, lobbyBtn)
addStroke(lobbyBtn, Color3.new(0, 0, 0), 4)
addTextStroke(lobbyBtn, Color3.new(0, 0, 0), 2.5)
lobbyBtn.MouseButton1Click:Connect(function()
	gameOverAction:FireServer("Lobby")
end)

local playAgainBtn = make("TextButton", {
	Size = UDim2.fromOffset(195, 58),
	Position = UDim2.fromOffset(225, 0),
	BackgroundColor3 = COLORS.green,
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.FredokaOne,
	TextSize = 26,
	Text = "Play Again",
	ZIndex = 32,
}, btnRow)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, playAgainBtn)
addStroke(playAgainBtn, Color3.new(0, 0, 0), 4)
addTextStroke(playAgainBtn, Color3.new(0, 0, 0), 2.5)
playAgainBtn.MouseButton1Click:Connect(function()
	gameOverAction:FireServer("PlayAgain")
end)

gameOverEvent.OnClientEvent:Connect(function(mode, payload)
	craftPanel.Visible = false
	hintsPanel.Visible = false
	downedBarBg.Visible = false
	gameOverCover.Visible = true
	if mode == "Countdown" then
		gameOverSub.Text = ("Returning to Lobby in %ds..."):format(tonumber(payload) or 0)
		btnRow.Visible = true
	elseif mode == "Teleporting" then
		gameOverSub.Text = tostring(payload or "Teleporting...")
		btnRow.Visible = false
	end
end)

-- ===== Ending Overlay =====
endingEvent.OnClientEvent:Connect(function(title, body)
	local cover = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, gui)
	local titleLabel = makeLabel({
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.new(0, 0, 0.35, 0),
		TextSize = 46,
		TextColor3 = Color3.fromRGB(255, 210, 120),
		Text = title,
		TextTransparency = 1,
		ZIndex = 41,
	}, cover)
	local bodyLabel = makeLabel({
		Size = UDim2.new(0.8, 0, 0, 120),
		Position = UDim2.new(0.1, 0, 0.35, 70),
		TextSize = 24,
		TextWrapped = true,
		Text = body,
		TextTransparency = 1,
		ZIndex = 41,
	}, cover)
	local fade = TweenInfo.new(2.5)
	TweenService:Create(cover, fade, { BackgroundTransparency = 0 }):Play()
	task.wait(1.5)
	TweenService:Create(titleLabel, fade, { TextTransparency = 0 }):Play()
	task.wait(1.2)
	TweenService:Create(bodyLabel, fade, { TextTransparency = 0 }):Play()
end)

-- ===== Sprint, Stamina, Scavenge-Only Flashlight Button & Horror Proximity Loop =====
local WALK_SPEED = 16
local SPRINT_SPEED = 26
local DRAIN_RATE = 22
local REGEN_RATE = 18
local REGEN_DELAY = 0.8

local stamina = 100
local exhausted = false
local wantSprintKey = false
local mobileSprintToggled = false
local lastDrainTime = 0
local isSprinting = false

-- Mobile Drop Item Button: right side near vertical middle of screen, directly ABOVE the Jump button!
-- (PC players select an item on hotbar and press Backspace to drop 1 unit at a time)
local mobileDropBtn = make("TextButton", {
	Name = "MobileDropBtn",
	Size = UDim2.fromOffset(58, 58),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -24, 0.52, 0),
	BackgroundColor3 = Color3.fromRGB(168, 48, 54),
	Text = "",
	Visible = isMobileTouch,
	ZIndex = 7,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, mobileDropBtn)
local mobileDropStroke = addStroke(mobileDropBtn, Color3.new(0, 0, 0), 2.5)

-- Crisp drawn Drop-Item icon (downward arrow into open tray) inside Mobile Drop Button
local dropIconParts = {}
local function addDropPiece(size, pos, rot, cornerRadius)
	local p = make("Frame", {
		Size = size,
		Position = pos,
		Rotation = rot or 0,
		BackgroundColor3 = Color3.fromRGB(250, 246, 244),
		BorderSizePixel = 0,
		ZIndex = 8,
	}, mobileDropBtn)
	make("UICorner", { CornerRadius = UDim.new(cornerRadius or 0, 2) }, p)
	table.insert(dropIconParts, p)
	return p
end
-- Arrow shaft + chevron head pointing down
addDropPiece(UDim2.fromOffset(6, 20), UDim2.fromOffset(26, 8), 0, 0)
addDropPiece(UDim2.fromOffset(14, 5), UDim2.fromOffset(17, 22), 40, 0)
addDropPiece(UDim2.fromOffset(14, 5), UDim2.fromOffset(27, 22), -40, 0)
-- Open tray at bottom
addDropPiece(UDim2.fromOffset(30, 5), UDim2.fromOffset(14, 38), 0, 0)
addDropPiece(UDim2.fromOffset(5, 11), UDim2.fromOffset(14, 32), 0, 0)
addDropPiece(UDim2.fromOffset(5, 11), UDim2.fromOffset(39, 32), 0, 0)
local mobileDropLbl = makeLabel({
	Size = UDim2.new(1, 0, 0, 14),
	Position = UDim2.new(0, 0, 1, -15),
	Text = "DROP",
	TextSize = 11,
	TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 9,
}, mobileDropBtn)
mobileDropBtn.MouseButton1Click:Connect(function()
	dropItemEvent:FireServer()
end)

-- Reposition Roblox's mobile Jump button slightly left & directly below MobileDropBtn!
local function repositionMobileJumpButton()
	if not isMobileTouch then
		return
	end
	local pg = player:FindFirstChild("PlayerGui")
	local touchGui = pg and pg:FindFirstChild("TouchGui")
	local ctrl = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jumpBtn = ctrl and ctrl:FindFirstChild("JumpButton")
	if jumpBtn and jumpBtn:IsA("GuiObject") then
		jumpBtn.AnchorPoint = Vector2.new(1, 0.5)
		jumpBtn.Position = UDim2.new(1, -56, 0.74, 0)
	end
end

if isMobileTouch then
	task.spawn(function()
		local pg = player:WaitForChild("PlayerGui")
		pg.ChildAdded:Connect(function(ch)
			if ch.Name == "TouchGui" then
				task.defer(repositionMobileJumpButton)
				task.delay(0.25, repositionMobileJumpButton)
			end
		end)
		player.CharacterAdded:Connect(function()
			task.delay(0.35, repositionMobileJumpButton)
		end)
		if workspace.CurrentCamera then
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				task.delay(0.15, repositionMobileJumpButton)
			end)
		end
		for _ = 1, 10 do
			repositionMobileJumpButton()
			task.wait(0.4)
		end
	end)
end

-- Sprint Button: HIDDEN on PC (use Shift key); Mobile shows Running Icon cleanly to the left of Jump!
local mobileSprintBtn = make("TextButton", {
	Name = "MobileSprintBtn",
	Size = UDim2.fromOffset(54, 54),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -138, 0.74, 0),
	BackgroundColor3 = Color3.fromRGB(48, 54, 64),
	Text = "",
	Visible = isMobileTouch,
	ZIndex = 7,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, mobileSprintBtn)
local mobileSprintStroke = addStroke(mobileSprintBtn, Color3.new(0, 0, 0), 2.5)

-- Drawn crisp Running-Person Icon inside Mobile Sprint Button (zero external image asset dependencies)
local sprintIconParts = {}
local function addRunnerPiece(size, pos, rot, cornerRadius)
	local p = make("Frame", {
		Size = size,
		Position = pos,
		Rotation = rot or 0,
		BackgroundColor3 = Color3.fromRGB(244, 246, 250),
		BorderSizePixel = 0,
		ZIndex = 8,
	}, mobileSprintBtn)
	make("UICorner", { CornerRadius = UDim.new(cornerRadius or 1, 0) }, p)
	table.insert(sprintIconParts, p)
	return p
end
-- Head
addRunnerPiece(UDim2.fromOffset(10, 10), UDim2.fromOffset(29, 7), 0, 1)
-- Forward-leaning torso
addRunnerPiece(UDim2.fromOffset(6, 16), UDim2.fromOffset(25, 16), 24, 1)
-- Front raised arm & back trailing arm
addRunnerPiece(UDim2.fromOffset(12, 4), UDim2.fromOffset(29, 20), -18, 1)
addRunnerPiece(UDim2.fromOffset(11, 4), UDim2.fromOffset(15, 21), -28, 1)
-- Front striding thigh + shin
addRunnerPiece(UDim2.fromOffset(13, 5), UDim2.fromOffset(26, 30), 22, 1)
addRunnerPiece(UDim2.fromOffset(5, 11), UDim2.fromOffset(35, 34), 10, 1)
-- Back pushing leg
addRunnerPiece(UDim2.fromOffset(14, 5), UDim2.fromOffset(13, 33), -34, 1)
-- Speed lines behind runner
addRunnerPiece(UDim2.fromOffset(9, 3), UDim2.fromOffset(7, 15), 0, 1)
addRunnerPiece(UDim2.fromOffset(11, 3), UDim2.fromOffset(5, 22), 0, 1)
addRunnerPiece(UDim2.fromOffset(7, 3), UDim2.fromOffset(8, 29), 0, 1)

local function refreshMobileSprintVisual(flashRed)
	if mobileSprintToggled then
		mobileSprintBtn.BackgroundColor3 = Color3.fromRGB(238, 188, 42)
		mobileSprintStroke.Color = flashRed and Color3.fromRGB(255, 68, 68) or Color3.fromRGB(255, 232, 110)
		for _, p in ipairs(sprintIconParts) do
			p.BackgroundColor3 = Color3.fromRGB(24, 20, 14)
		end
	else
		mobileSprintBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 64)
		mobileSprintStroke.Color = Color3.new(0, 0, 0)
		for _, p in ipairs(sprintIconParts) do
			p.BackgroundColor3 = Color3.fromRGB(244, 246, 250)
		end
	end
end

mobileSprintBtn.MouseButton1Click:Connect(function()
	mobileSprintToggled = not mobileSprintToggled
	refreshMobileSprintVisual(false)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and (input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift) then
		wantSprintKey = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		wantSprintKey = false
	end
end)

local dangerFactor = 0
local nearestZombieDist = 999
local nearestZombieType = nil

-- ===== Short-Range Night Surroundings Light (~2 Roblox Arms, ZERO Self-Glow!) & Grass Footsteps =====
local GRASS_FOOTSTEP_ID = "rbxassetid://507863105"
local nightRimLights = {}

local function updatePersonalNightLight()
	local p = phase.Value
	for _, sl in ipairs(nightRimLights) do
		if sl and sl.Parent then
			if p == "Night" then
				sl.Enabled = true
				sl.Range = 8.5 -- ~2 Roblox arm lengths beyond the perimeter attachment
				sl.Brightness = 0.72
			elseif p == "Dusk" then
				sl.Enabled = true
				sl.Range = 7.0
				sl.Brightness = 0.25
			else
				sl.Enabled = false
			end
		end
	end
end
phase.Changed:Connect(updatePersonalNightLight)

local function setupCharacterAtmosphere(char)
	if not char then
		return
	end
	task.spawn(function()
		local root = char:WaitForChild("HumanoidRootPart", 8)
		local hum = char:WaitForChild("Humanoid", 8)
		if not root or not hum then
			return
		end

		-- 1. Outward-only perimeter lights (~2 Roblox arms) placed 2 studs OUTSIDE torso so character body stays dark!
		for _, ch in ipairs(root:GetChildren()) do
			if ch.Name == "PersonalNightLight" or string.sub(ch.Name, 1, 9) == "NightRim_" then
				ch:Destroy()
			end
		end
		nightRimLights = {}
		local rimSpecs = {
			{ name = "NightRim_Front", cf = CFrame.new(0, 0.5, -2.0) * CFrame.Angles(math.rad(-22), 0, 0) },
			{ name = "NightRim_Back", cf = CFrame.new(0, 0.5, 2.0) * CFrame.Angles(0, math.rad(180), 0) * CFrame.Angles(math.rad(-22), 0, 0) },
			{ name = "NightRim_Left", cf = CFrame.new(-2.0, 0.5, 0) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-22), 0, 0) },
			{ name = "NightRim_Right", cf = CFrame.new(2.0, 0.5, 0) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(-22), 0, 0) },
		}
		for _, spec in ipairs(rimSpecs) do
			local att = Instance.new("Attachment")
			att.Name = spec.name
			att.CFrame = spec.cf
			att.Parent = root

			local sl = Instance.new("SpotLight")
			sl.Name = "RimSpot"
			sl.Face = Enum.NormalId.Front
			sl.Angle = 115
			sl.Color = Color3.fromRGB(168, 186, 214)
			sl.Range = 8.5
			sl.Brightness = 0.72
			sl.Shadows = false
			sl.Enabled = false
			sl.Parent = att
			table.insert(nightRimLights, sl)
		end
		updatePersonalNightLight()

		-- 2. Replace default Roblox plastic footsteps with forest grass footsteps
		local runSound = root:WaitForChild("Running", 6)
		if runSound and runSound:IsA("Sound") then
			local function applyMaterialFootstep()
				if runSound.SoundId ~= GRASS_FOOTSTEP_ID then
					runSound.SoundId = GRASS_FOOTSTEP_ID
				end
				local mat = hum.FloorMaterial
				if mat == Enum.Material.Wood or mat == Enum.Material.WoodPlanks then
					runSound.Volume = 0.38
					runSound.PlaybackSpeed = isSprinting and 1.38 or 1.05
				elseif mat == Enum.Material.Concrete or mat == Enum.Material.Metal or mat == Enum.Material.Rock or mat == Enum.Material.Slate then
					runSound.Volume = 0.40
					runSound.PlaybackSpeed = isSprinting and 1.42 or 1.10
				else
					-- Grass, LeafyGrass, Ground, Mud, Forest floor
					runSound.Volume = 0.48
					runSound.PlaybackSpeed = isSprinting and 1.28 or 0.92
				end
			end
			applyMaterialFootstep()
			hum:GetPropertyChangedSignal("FloorMaterial"):Connect(applyMaterialFootstep)
			hum.Running:Connect(function(speed)
				if speed > 0.5 then
					applyMaterialFootstep()
				end
			end)
		end
	end)
end

if player.Character then
	setupCharacterAtmosphere(player.Character)
end
player.CharacterAdded:Connect(setupCharacterAtmosphere)

local LANDMARK_DISCOVERY = {
	RadioTower = { id = "Rescue", label = "Radio Tower" },
	Helipad = { id = "Rescue", label = "Helipad" },
	RadioBlueprint = { id = "Rescue", label = "Radio Blueprint" },
	HiddenRiverBoat = { id = "River", label = "Hidden River Boat" },
	RiverDock = { id = "River", label = "Empty River Dock" },
	HighwayExit = { id = "WalkOut", label = "Highway 9 Exit" },
	LabBunker = { id = "Origin", label = "Lab Bunker" },
	ZombieNest = { id = "Nest", label = "Infected Zombie Nest" },
}

local function getLandmarkPos(obj)
	if obj:IsA("BasePart") then
		return obj.Position
	elseif obj:IsA("Model") then
		local p = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
		return p and p.Position or nil
	end
	return nil
end

-- Check zombie proximity + Boss HP Bar proximity (500-700 studs) + Landmark Discovery + Crafting Table proximity
task.spawn(function()
	while true do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local bestDist = 999
		local bestType = nil
		local activeBoss = nil
		local activeBossDist = 9999

		if root then
			local myPos = root.Position
			for _, zombie in ipairs(zombieFolder:GetChildren()) do
				local zr = zombie:FindFirstChild("HumanoidRootPart")
				local zh = zombie:FindFirstChildOfClass("Humanoid")
				if zr and zh and zh.Health > 0 then
					local d = (zr.Position - myPos).Magnitude
					if d < bestDist then
						bestDist = d
						bestType = zombie:GetAttribute("ZombieType")
					end
					if zombie:GetAttribute("IsBoss") then
						local bossRange = zombie:GetAttribute("BossRange") or 600
						if d <= bossRange and d < activeBossDist then
							activeBoss = zombie
							activeBossDist = d
						end
					end
				end
			end

			-- Check escape landmark discovery (shows Hints button & unlocks ONLY that landmark's clue!)
			local landmarks = workspace:FindFirstChild("SpecialLandmarks")
			if landmarks then
				for _, lm in ipairs(landmarks:GetChildren()) do
					local mapInfo = LANDMARK_DISCOVERY[lm.Name]
					if mapInfo and not discoveredEndings[mapInfo.id] then
						local pos = getLandmarkPos(lm)
						if pos and (pos - myPos).Magnitude <= 75 then
							discoverEnding(mapInfo.id, mapInfo.label)
						end
					end
				end
			end
		end

		nearestZombieDist = bestDist
		nearestZombieType = bestType

		-- Update Boss HP Bar directly below Day bar (only for players within 500-700 studs)
		if activeBoss then
			local bHum = activeBoss:FindFirstChildOfClass("Humanoid")
			if bHum and bHum.Health > 0 and bHum.MaxHealth > 0 then
				bossBarWrap.Visible = true
				bossNameLabel.Text = tostring(activeBoss:GetAttribute("BossName") or "BOSS")
				local frac = math.clamp(bHum.Health / bHum.MaxHealth, 0, 1)
				bossBarFill.Size = UDim2.fromScale(frac, 1)
				bossHpText.Text = ("%d / %d HP"):format(math.ceil(bHum.Health), math.ceil(bHum.MaxHealth))
				noticeLabel.Position = UDim2.new(0.5, 0, 0, 100)
			else
				bossBarWrap.Visible = false
				noticeLabel.Position = UDim2.new(0.5, 0, 0, 56)
			end
		else
			bossBarWrap.Visible = false
			noticeLabel.Position = UDim2.new(0.5, 0, 0, 56)
		end

		if craftPanel.Visible then
			refreshCraftingLockState()
		end

		task.wait(0.16)
	end
end)

-- Flicker haunted lanterns, torches, campfires & pulsing red RadioTower/Nest lights
task.spawn(function()
	while true do
		local t = os.clock()
		for i, light in ipairs(CollectionService:GetTagged("FlickerLight")) do
			if light:IsA("Light") and light.Parent then
				local base = light:GetAttribute("BaseBrightness") or 1.4
				local wave = math.sin(t * 7.5 + i * 2.1) * 0.12 + math.sin(t * 19.3 + i) * 0.08
				local sputter = (math.sin(t * 2.7 + i * 4.7) > 0.94) and 0.25 or 1.0
				light.Brightness = math.max(0.08, base * (1 + wave) * sputter)
			end
		end
		for _, light in ipairs(CollectionService:GetTagged("PulseRedLight")) do
			if light:IsA("Light") and light.Parent then
				local base = light:GetAttribute("BaseBrightness") or 3.0
				local pulse = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * 2.6))
				light.Brightness = base * pulse
			end
		end
		task.wait(0.08)
	end
end)

-- Occasional distant eerie lightning flash during Night
task.spawn(function()
	while true do
		task.wait(math.random(32, 55))
		if phase.Value == "Night" then
			local origBright = Lighting.Brightness
			local origAmbient = Lighting.OutdoorAmbient
			Lighting.Brightness = 1.65
			Lighting.OutdoorAmbient = Color3.fromRGB(115, 132, 162)
			task.wait(0.08)
			Lighting.Brightness = origBright
			Lighting.OutdoorAmbient = origAmbient
			task.wait(0.07)
			if math.random() < 0.55 then
				Lighting.Brightness = 1.15
				Lighting.OutdoorAmbient = Color3.fromRGB(92, 108, 138)
				task.wait(0.06)
				Lighting.Brightness = origBright
				Lighting.OutdoorAmbient = origAmbient
			end
		end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	local t = os.clock()

	-- Highlight Mobile Drop button when holding an item (dimmed when empty-handed)
	local heldTool = char and char:FindFirstChildOfClass("Tool")
	if isMobileTouch then
		local hasHeld = (heldTool ~= nil)
		mobileDropBtn.BackgroundColor3 = hasHeld and Color3.fromRGB(178, 48, 54) or Color3.fromRGB(48, 52, 60)
		mobileDropBtn.BackgroundTransparency = hasHeld and 0.08 or 0.45
		mobileDropStroke.Color = hasHeld and Color3.fromRGB(255, 190, 190) or Color3.new(0, 0, 0)
		mobileDropLbl.TextTransparency = hasHeld and 0 or 0.45
		for _, dp in ipairs(dropIconParts) do
			dp.BackgroundTransparency = hasHeld and 0 or 0.45
		end
	end

	-- Dynamic Horror Vignette + Crimson Zombie Danger Pulse
	local targetDanger = math.clamp(1 - (nearestZombieDist - 6) / 22, 0, 1)
	dangerFactor += (targetDanger - dangerFactor) * math.min(1, dt * 6)
	local pulse = 0.5 + 0.5 * math.sin(t * (5.5 + dangerFactor * 5))
	local baseDark = (phase.Value == "Night") and 0.48 or (phase.Value == "Dusk" and 0.68 or 0.90)
	local vigTrans = math.clamp(baseDark - dangerFactor * (0.24 + pulse * 0.12), 0.18, 0.92)
	local vigColor = Color3.new(0, 0, 0):Lerp(Color3.fromRGB(130, 8, 14), dangerFactor * (0.55 + pulse * 0.45))
	for _, edge in ipairs(vignetteEdges) do
		edge.BackgroundColor3 = vigColor
		edge.BackgroundTransparency = vigTrans
	end

	-- Update Top-Right HP (centered integer + white->black damage trail + tossed -N popup) & Hunger (no number)
	if hum and hum.MaxHealth > 0 then
		local hp = math.max(0, hum.Health)
		local maxHp = hum.MaxHealth
		local curFrac = math.clamp(hp / maxHp, 0, 1)
		local curDisplayHp = math.ceil(hp)

		hpFill.Size = UDim2.fromScale(curFrac, 1)
		hpFill.Visible = curFrac > 0.002
		hpValueLabel.Text = tostring(curDisplayHp)

		if hum ~= trackedHpHum or prevDisplayHp == nil then
			trackedHpHum = hum
			prevDisplayHp = curDisplayHp
			prevHpFrac = curFrac
			hpTrailFrac = curFrac
			hpTrailStartFrac = curFrac
			hpTrailHoldUntil = 0
			hpTrailAnimStart = 0
		elseif curDisplayHp < prevDisplayHp then
			local loss = prevDisplayHp - curDisplayHp
			hpTrailFrac = math.max(hpTrailFrac, prevHpFrac)
			hpTrailStartFrac = hpTrailFrac
			hpTrailHoldUntil = t + HP_TRAIL_HOLD
			hpTrailAnimStart = t + HP_TRAIL_HOLD
			hpNumPunchUntil = t + 0.16
			spawnHpDamagePop(loss)
			prevDisplayHp = curDisplayHp
			prevHpFrac = curFrac
		elseif curDisplayHp > prevDisplayHp then
			hpTrailFrac = curFrac
			hpTrailStartFrac = curFrac
			hpTrailHoldUntil = 0
			prevDisplayHp = curDisplayHp
			prevHpFrac = curFrac
		else
			prevHpFrac = curFrac
		end

		if hpDamageTrail then
			if hpTrailFrac > curFrac + 0.001 then
				hpDamageTrail.Visible = true
				if t < hpTrailHoldUntil then
					hpDamageTrail.Size = UDim2.fromScale(hpTrailFrac, 1)
					hpDamageTrail.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				else
					local p = math.clamp((t - hpTrailAnimStart) / HP_TRAIL_DUR, 0, 1)
					local colorP = math.clamp(p * 1.15, 0, 1)
					local easeColor = colorP * colorP * (3 - 2 * colorP)
					hpDamageTrail.BackgroundColor3 = Color3.fromRGB(255, 255, 255):Lerp(Color3.fromRGB(22, 24, 28), easeColor)

					local sizeP = math.clamp((p - 0.18) / 0.82, 0, 1)
					local easeSize = sizeP * sizeP * (3 - 2 * sizeP)
					hpTrailFrac = hpTrailStartFrac + (curFrac - hpTrailStartFrac) * easeSize
					hpDamageTrail.Size = UDim2.fromScale(hpTrailFrac, 1)
					if p >= 1 then
						hpTrailFrac = curFrac
						hpDamageTrail.Size = UDim2.fromScale(curFrac, 1)
						hpDamageTrail.Visible = curFrac > 0.002
					end
				end
			else
				hpTrailFrac = curFrac
				hpDamageTrail.Size = UDim2.fromScale(curFrac, 1)
				hpDamageTrail.Visible = curFrac > 0.002
				hpDamageTrail.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			end
		end

		if t < hpNumPunchUntil then
			local k = (hpNumPunchUntil - t) / 0.16
			hpValueScale.Scale = 1 + 0.22 * k
		else
			hpValueScale.Scale = 1
		end
	end

	-- Step 3D floating brown HP popups (scattering randomly Left / Right / Up / Down from tree chop point!)
	for i = #activeWorldPops, 1, -1 do
		local pop = activeWorldPops[i]
		local age = t - pop.born
		if age >= pop.duration or not pop.anchor or not pop.anchor.Parent then
			if pop.anchor and pop.anchor.Parent then
				pop.anchor:Destroy()
			end
			table.remove(activeWorldPops, i)
		else
			-- Smooth damped velocity + gravity arc
			local drag = math.exp(-dt * 2.4)
			pop.vel = Vector3.new(pop.vel.X * drag, pop.vel.Y + pop.gravity * dt, pop.vel.Z * drag)
			pop.offset += pop.vel * dt
			pop.bb.StudsOffsetWorldSpace = pop.offset

			local p = age / pop.duration
			pop.label.Rotation = pop.rotStart + (pop.rotEnd - pop.rotStart) * (1 - (1 - p) * (1 - p))
			if age < 0.09 then
				pop.scale.Scale = 0.30 + 0.98 * (age / 0.09)
			elseif age < 0.22 then
				pop.scale.Scale = 1.28 - 0.28 * ((age - 0.09) / 0.13)
			else
				pop.scale.Scale = 1.0 - 0.20 * ((age - 0.22) / math.max(0.01, pop.duration - 0.22))
			end
			local fade = math.clamp((p - 0.56) / 0.44, 0, 1)
			pop.label.TextTransparency = fade
			if pop.stroke then
				pop.stroke.Transparency = fade
			end
		end
	end

	-- Update hotbar cooldown sweep overlays
	for toolObj, slot in pairs(hotbarSlots) do
		if slot.cdOverlay and slot.cdOverlay.Parent then
			local endT = toolCooldownEnd[toolObj] or 0
			local dur = toolCooldownDur[toolObj] or 0.75
			if t < endT and dur > 0 then
				local remFrac = math.clamp((endT - t) / dur, 0, 1)
				slot.cdOverlay.Visible = true
				slot.cdOverlay.Size = UDim2.fromScale(1, remFrac)
			else
				slot.cdOverlay.Visible = false
			end
		end
	end

	-- Perimeter Map-Edge Fog Intensifier: thickens mist smoothly near outer mountains & restores cleanly when returning inward!
	do
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if root and atmo then
			local rDist = math.sqrt(root.Position.X * root.Position.X + root.Position.Z * root.Position.Z)
			local edgeRaw = math.clamp((rDist - 1080) / 380, 0, 1)
			local edgeT = edgeRaw * edgeRaw * (3 - 2 * edgeRaw)
			if edgeT > 0.005 or atmo:GetAttribute("EdgeFogActive") == true then
				local baseDens = Lighting:GetAttribute("BaseAtmoDensity") or 0.50
				local baseHaze = Lighting:GetAttribute("BaseAtmoHaze") or 4.6
				local baseOff = Lighting:GetAttribute("BaseAtmoOffset") or 0.05
				local baseFogEnd = Lighting:GetAttribute("BaseFogEnd") or 210
				local targetDens = baseDens + (math.max(baseDens, 0.80) - baseDens) * edgeT
				local targetHaze = baseHaze + (math.max(baseHaze, 8.2) - baseHaze) * edgeT
				local targetOff = baseOff * (1 - edgeT)
				local targetFogEnd = baseFogEnd + (math.min(baseFogEnd, 92) - baseFogEnd) * edgeT
				local lerpK = math.min(1, dt * 4.5)
				atmo.Density += (targetDens - atmo.Density) * lerpK
				atmo.Haze += (targetHaze - atmo.Haze) * lerpK
				atmo.Offset += (targetOff - atmo.Offset) * lerpK
				Lighting.FogEnd += (targetFogEnd - Lighting.FogEnd) * lerpK
				if edgeT > 0.005 then
					atmo:SetAttribute("EdgeFogActive", true)
				elseif math.abs(atmo.Density - baseDens) < 0.006 and math.abs(atmo.Haze - baseHaze) < 0.05 then
					atmo.Density = baseDens
					atmo.Haze = baseHaze
					atmo.Offset = baseOff
					Lighting.FogEnd = baseFogEnd
					atmo:SetAttribute("EdgeFogActive", false)
				end
			end
		end
	end

	-- Step tossed-away "-N" HP damage popups (even if player just got downed/killed)
	for i = #activeHpDmgPops, 1, -1 do
		local pop = activeHpDmgPops[i]
		local age = t - pop.born
		if age >= pop.duration or not pop.label or not pop.label.Parent then
			if pop.label and pop.label.Parent then
				pop.label:Destroy()
			end
			table.remove(activeHpDmgPops, i)
		else
			local dx = pop.vx * age
			local dy = pop.vy * age + 0.5 * pop.gravity * age * age
			pop.label.Position = UDim2.new(0.5, math.floor(pop.startX + dx), 0.5, math.floor(pop.startY + dy))
			if age > 0.07 then
				pop.label.ZIndex = 14
			end
			local p = age / pop.duration
			pop.label.Rotation = pop.rotStart + (pop.rotEnd - pop.rotStart) * (1 - (1 - p) * (1 - p))
			if age < 0.09 then
				pop.scale.Scale = 0.25 + 0.99 * (age / 0.09)
			elseif age < 0.20 then
				pop.scale.Scale = 1.24 - 0.24 * ((age - 0.09) / 0.11)
			else
				pop.scale.Scale = 1.0 - 0.15 * ((age - 0.20) / math.max(0.01, pop.duration - 0.20))
			end
			local fade = math.clamp((p - 0.52) / 0.48, 0, 1)
			pop.label.TextTransparency = fade
			if pop.stroke then
				pop.stroke.Transparency = fade
			end
		end
	end

	local maxHunger = player:GetAttribute("MaxHunger") or 100
	local curHunger = player:GetAttribute("Hunger")
	if curHunger == nil then
		curHunger = maxHunger
	end
	local hungerFrac = math.clamp(curHunger / math.max(1, maxHunger), 0, 1)
	local hungrySlow = (hungerFrac <= 0.20)
	hungerFill.Size = UDim2.fromScale(hungerFrac, 1)
	hungerFill.Visible = hungerFrac > 0.002
	if hungrySlow then
		hungerFill.BackgroundColor3 = Color3.fromRGB(184, 74, 34)
		hungerStroke.Color = Color3.fromRGB(220, 96, 46)
	else
		hungerFill.BackgroundColor3 = Color3.fromRGB(148, 88, 42)
		hungerStroke.Color = Color3.new(0, 0, 0)
	end

	if not hum or hum.Health <= 0 or char:GetAttribute("Downed") then
		cancelMedHold(true)
		isSprinting = false
		if mobileSprintToggled then
			mobileSprintToggled = false
			refreshMobileSprintVisual(false)
		end
		staminaWrap.Visible = false
		if hum then
			hum.CameraOffset = Vector3.zero
		end
		return
	end

	-- Update Bandage (1.5s) / Medkit (3.0s) Hold-to-Use Progress Bar
	if medHold then
		if heldTool ~= medHold.tool or not medHold.tool or medHold.tool.Parent ~= char then
			cancelMedHold(true)
		else
			local elapsed = t - medHold.startTime
			local frac = math.clamp(elapsed / math.max(0.1, medHold.duration), 0, 1)
			local left = math.max(0, medHold.duration - elapsed)
			useProgressBg.Visible = true
			useProgressFill.Size = UDim2.fromScale(frac, 1)
			local actionLabel = (medHold.weaponId == "Medkit") and "Using Medkit" or "Applying Bandage"
			useProgressText.Text = ("%s... %.1fs"):format(actionLabel, left)
			if elapsed >= medHold.duration then
				medHold = nil
				useProgressBg.Visible = false
				useMedicineEvent:FireServer("Complete")
			end
		end
	end

	-- Subtle camera dread tremor when a zombie or boss is dangerously close
	local isHeavy = (nearestZombieType == "Brute" or nearestZombieType == "Night50Boss" or nearestZombieType == "Night100Boss")
	local shakeThreshold = isHeavy and 28 or 15
	if nearestZombieDist < shakeThreshold then
		local intensity = math.clamp(1 - nearestZombieDist / shakeThreshold, 0, 1) * (isHeavy and 0.28 or 0.13)
		hum.CameraOffset = Vector3.new(
			(math.random() - 0.5) * 2 * intensity,
			(math.random() - 0.5) * 2 * intensity,
			0
		)
	else
		hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, math.min(1, dt * 12))
	end

	local isUsingMed = (medHold ~= nil)
	local maxStam = player:GetAttribute("MaxStamina") or 100
	local moving = hum.MoveDirection.Magnitude > 0.1
	local wants = (not isUsingMed) and (wantSprintKey or mobileSprintToggled) and moving
	if wants and not exhausted and stamina > 0 then
		isSprinting = true
		stamina = math.max(0, stamina - DRAIN_RATE * dt)
		lastDrainTime = t
		if stamina <= 0 then
			exhausted = true
			isSprinting = false
		end
	else
		isSprinting = false
		if t - lastDrainTime >= REGEN_DELAY then
			stamina = math.min(maxStam, stamina + REGEN_RATE * dt)
			if exhausted and stamina >= 20 then
				exhausted = false
			end
		end
	end

	local speedMult = player:GetAttribute("SpeedMultiplier") or 1.0
	local hungerSpeedMult = hungrySlow and 0.80 or 1.0
	local medSpeedMult = isUsingMed and 0.60 or 1.0 -- -40% movement speed while using Bandage/Medkit
	local targetSpeed = (isSprinting and SPRINT_SPEED or WALK_SPEED) * speedMult * hungerSpeedMult * medSpeedMult
	if math.abs(hum.WalkSpeed - targetSpeed) > 0.05 then
		hum.WalkSpeed = targetSpeed
	end
	if cam then
		local targetFov = isSprinting and 78 or 70
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, dt * 10)
	end

	-- Center Stamina Bar: ONLY visible while sprinting, exhausted, or regenerating; auto-hides when full!
	local showStamina = isSprinting or exhausted or (stamina < maxStam - 0.5)
	staminaWrap.Visible = showStamina
	local flashRed = exhausted and (math.sin(t * 16) > 0)
	if showStamina then
		local stamFrac = math.clamp(stamina / math.max(1, maxStam), 0, 1)
		staminaFill.Size = UDim2.fromScale(stamFrac, 1)
		staminaValueLabel.Text = ("%d%%"):format(math.ceil(stamFrac * 100))
		if exhausted then
			-- Flash red when stamina ran out until it recovers!
			staminaFill.BackgroundColor3 = flashRed and Color3.fromRGB(235, 42, 48) or Color3.fromRGB(130, 26, 30)
			staminaBarBg.BackgroundColor3 = flashRed and Color3.fromRGB(82, 18, 22) or Color3.fromRGB(22, 24, 28)
			staminaStroke.Color = flashRed and Color3.fromRGB(255, 68, 68) or Color3.new(0, 0, 0)
			staminaValueLabel.TextColor3 = flashRed and Color3.fromRGB(255, 92, 92) or COLORS.text
		else
			staminaFill.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
			staminaBarBg.BackgroundColor3 = Color3.fromRGB(22, 24, 28)
			staminaStroke.Color = Color3.new(0, 0, 0)
			staminaValueLabel.TextColor3 = COLORS.text
		end
	end
	if isMobileTouch then
		refreshMobileSprintVisual(flashRed)
	end
end)

-- ===== Fluid Multi-Joint Player Animations for EVERY Item (R6 & R15) & Zombie/Boss Animations =====
local zombieAnimSeeds = setmetatable({}, { __mode = "k" })

local function smoothStep(edge0, edge1, x)
	local k = math.clamp((x - edge0) / math.max(0.0001, edge1 - edge0), 0, 1)
	return k * k * (3 - 2 * k)
end

local function lerpNum(a, b, alpha)
	return a + (b - a) * alpha
end

local function lerpVec3(a, b, alpha)
	return a:Lerp(b, alpha)
end

-- Smoothed per-joint animation state (eliminates sudden snapping between idle, windup, strike & recovery!)
local animPose = {
	rSh = Vector3.zero,
	rEl = 0,
	rWr = Vector3.zero,
	lSh = Vector3.zero,
	lEl = 0,
	lWr = Vector3.zero,
	waist = Vector3.zero,
	neck = Vector3.zero,
	rBlend = 0,
	lBlend = 0,
	wBlend = 0,
	nBlend = 0,
	lastStep = os.clock(),
}

local function computeIdlePose(style, t)
	local breathe = math.sin(t * 2.5)
	local sway = math.sin(t * 1.9)
	if style == "sword" then
		-- Ready knightly sword guard (right hand slightly forward/low, left hand lightly poised)
		return {
			rSh = Vector3.new(40 + breathe * 2.5, 14 + sway * 2, -10),
			rEl = 34 + breathe * 2,
			rWr = Vector3.new(-16, 0, 8),
			lSh = Vector3.new(22 + breathe * 2, -14, 10),
			lEl = 28,
			lWr = Vector3.zero,
			waist = Vector3.new(0, -6, 0),
			useLeft = false,
			useWaist = true,
		}
	elseif style == "katana" then
		-- Two-handed Samurai chudan guard
		return {
			rSh = Vector3.new(54 + breathe * 2, 24, -14),
			rEl = 44,
			rWr = Vector3.new(-18, 0, 12),
			lSh = Vector3.new(50 + breathe * 2, -36, 18),
			lEl = 44,
			lWr = Vector3.new(-10, 0, -10),
			waist = Vector3.new(0, -10, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "blade" then
		-- Heavy two-handed greatsword stance
		return {
			rSh = Vector3.new(48 + breathe * 2, 18, -14),
			rEl = 48,
			rWr = Vector3.new(-20, 0, 10),
			lSh = Vector3.new(44 + breathe * 2, -32, 18),
			lEl = 46,
			lWr = Vector3.zero,
			waist = Vector3.new(-4, -12, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "knife" then
		-- Agile tucked assassin dagger stance
		return {
			rSh = Vector3.new(36 + breathe * 3, 18, -12),
			rEl = 68 + breathe * 2,
			rWr = Vector3.new(-14, 0, 12),
			lSh = Vector3.new(44 - breathe * 2, -22, 14),
			lEl = 54,
			lWr = Vector3.zero,
			waist = Vector3.new(-4, -12, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "axe" then
		-- Sturdy two-handed lumberjack ready carry
		return {
			rSh = Vector3.new(46 + breathe * 2.5, 16, -10),
			rEl = 42 + breathe * 1.5,
			rWr = Vector3.new(-14, 0, 6),
			lSh = Vector3.new(40 + breathe * 2, -30, 16),
			lEl = 46,
			lWr = Vector3.zero,
			waist = Vector3.new(0, -8, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "pickaxe" then
		-- Mining pickaxe ready grip
		return {
			rSh = Vector3.new(50 + breathe * 2.5, 14, -10),
			rEl = 46,
			rWr = Vector3.new(-16, 0, 6),
			lSh = Vector3.new(42 + breathe * 2, -28, 15),
			lEl = 46,
			lWr = Vector3.zero,
			waist = Vector3.new(0, -6, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "spear" then
		-- Classic two-handed spear guard (angled forward)
		return {
			rSh = Vector3.new(34 + breathe * 2, 10, -10),
			rEl = 58,
			rWr = Vector3.new(-48, 0, 0),
			lSh = Vector3.new(66 + breathe * 2, -34, 16),
			lEl = 28,
			lWr = Vector3.new(-22, 0, 0),
			waist = Vector3.new(0, -16, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "club" then
		-- Heavy club rested near right shoulder
		return {
			rSh = Vector3.new(60 + breathe * 2.5, 12, -16),
			rEl = 62,
			rWr = Vector3.new(-10, 0, 8),
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.new(0, -6, 0),
			useLeft = false,
			useWaist = true,
		}
	elseif style == "torch" then
		-- Raised horror explorer torch carry
		return {
			rSh = Vector3.new(88 + sway * 3, 10, -6),
			rEl = 30,
			rWr = Vector3.new(-8, 0, 0),
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.zero,
			useLeft = false,
			useWaist = false,
		}
	elseif style == "flashlight" then
		-- Steady forward tactical flashlight hold
		return {
			rSh = Vector3.new(80 + breathe * 1.8, 4, 0),
			rEl = 16,
			rWr = Vector3.new(-10, 0, 0),
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.zero,
			useLeft = false,
			useWaist = false,
		}
	elseif style == "shotgun" then
		local recoilFrac = math.clamp((gunRecoilUntil - t) / 0.28, 0, 1)
		local kick = recoilFrac * recoilFrac * 30 * gunRecoilPower
		return {
			rSh = Vector3.new(80 + kick, 10, -4),
			rEl = 26 + kick * 0.45,
			rWr = Vector3.new(kick * 0.6, 0, 0),
			lSh = Vector3.new(70 + kick * 0.75, -34, 16),
			lEl = 34 + kick * 0.3,
			lWr = Vector3.zero,
			waist = Vector3.new(kick * 0.25, -8, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "pistol" then
		local recoilFrac = math.clamp((gunRecoilUntil - t) / 0.20, 0, 1)
		local kick = recoilFrac * recoilFrac * 26 * gunRecoilPower
		return {
			rSh = Vector3.new(86 + kick, 4, 0),
			rEl = 14 + kick * 0.4,
			rWr = Vector3.new(kick * 0.75, 0, 0),
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.zero,
			useLeft = false,
			useWaist = false,
		}
	elseif style == "build" then
		return {
			rSh = Vector3.new(56 + breathe * 2, 22, -10),
			rEl = 52,
			rWr = Vector3.zero,
			lSh = Vector3.new(56 + breathe * 2, -22, 10),
			lEl = 52,
			lWr = Vector3.zero,
			waist = Vector3.zero,
			useLeft = true,
			useWaist = false,
		}
	elseif style == "food" or style == "bandage" or style == "medkit" or style == "material" then
		return {
			rSh = Vector3.new(40 + breathe * 2, 14, -6),
			rEl = 48,
			rWr = Vector3.zero,
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.zero,
			useLeft = false,
			useWaist = false,
		}
	end
	return nil
end

local function computeSwingPose(anim, p)
	local style = anim.style
	local combo = anim.combo or 1

	if style == "sword" or style == "katana" then
		local isKatana = (style == "katana")
		if combo == 1 then
			-- Hit 1: High-right windup -> snappy diagonal slash to low-left
			local w = smoothStep(0.00, 0.24, p)
			local s = smoothStep(0.22, 0.56, p)
			local r = smoothStep(0.56, 1.00, p)
			local phaseVal = (p < 0.24) and (-w) or ((p < 0.56) and (-1 + 2.0 * s) or (1 - r))
			local pitch = 92 - phaseVal * 62
			local yaw = 14 + phaseVal * 44
			local roll = -16 - phaseVal * 26
			local el = 52 - math.max(0, phaseVal) * 34
			local wrP = 18 - phaseVal * 56
			return {
				rSh = Vector3.new(pitch, yaw, roll),
				rEl = el,
				rWr = Vector3.new(wrP, 0, -phaseVal * 22),
				lSh = isKatana and Vector3.new(pitch * 0.78, -32 + phaseVal * 28, 16) or Vector3.new(30 + phaseVal * 16, -18, 12),
				lEl = isKatana and (el * 0.85) or 34,
				lWr = Vector3.zero,
				waist = Vector3.new(-math.max(0, phaseVal) * 8, phaseVal * 26, 0),
				useLeft = true,
				useWaist = true,
			}
		elseif combo == 2 then
			-- Hit 2: Low-left cross-body windup -> crisp upward-right backhand slash
			local w = smoothStep(0.00, 0.24, p)
			local s = smoothStep(0.22, 0.58, p)
			local r = smoothStep(0.58, 1.00, p)
			local phaseVal = (p < 0.24) and (-w) or ((p < 0.58) and (-1 + 2.0 * s) or (1 - r))
			local pitch = 66 + phaseVal * 56
			local yaw = 30 - phaseVal * 58
			local roll = 20 - phaseVal * 36
			local el = 46 - math.max(0, phaseVal) * 28
			local wrP = -10 - phaseVal * 40
			return {
				rSh = Vector3.new(pitch, yaw, roll),
				rEl = el,
				rWr = Vector3.new(wrP, 0, phaseVal * 26),
				lSh = isKatana and Vector3.new(pitch * 0.76, -24 - phaseVal * 22, 14) or Vector3.new(34 - phaseVal * 14, -14, 10),
				lEl = isKatana and (el * 0.85) or 32,
				lWr = Vector3.zero,
				waist = Vector3.new(-math.max(0, phaseVal) * 6, -phaseVal * 26, 0),
				useLeft = true,
				useWaist = true,
			}
		else
			-- Hit 3: Decisive overhead downward cleave
			local pitch, el, wrP, lean
			if p < 0.28 then
				local k = smoothStep(0.00, 0.28, p)
				pitch = lerpNum(60, 152, k)
				el = lerpNum(38, 56, k)
				wrP = lerpNum(-10, 26, k)
				lean = lerpNum(0, 10, k)
			elseif p < 0.58 then
				local k = smoothStep(0.28, 0.58, p)
				pitch = lerpNum(152, 16, k)
				el = lerpNum(56, 12, k)
				wrP = lerpNum(26, -56, k)
				lean = lerpNum(10, -14, k)
			else
				local k = smoothStep(0.58, 1.00, p)
				pitch = lerpNum(16, 44, k)
				el = lerpNum(12, 36, k)
				wrP = lerpNum(-56, -16, k)
				lean = lerpNum(-14, 0, k)
			end
			return {
				rSh = Vector3.new(pitch, 12, -8),
				rEl = el,
				rWr = Vector3.new(wrP, 0, 6),
				lSh = Vector3.new(math.clamp(pitch * 0.72, 18, 118), -32, 16),
				lEl = math.clamp(el * 0.9, 14, 52),
				lWr = Vector3.zero,
				waist = Vector3.new(lean, 10 * math.sin(p * math.pi), 0),
				useLeft = true,
				useWaist = true,
			}
		end
	elseif style == "blade" then
		-- Heavy greatsword: wide sweeping cleave + crushing overhead slam
		if combo == 1 then
			local w = smoothStep(0.00, 0.30, p)
			local s = smoothStep(0.28, 0.64, p)
			local r = smoothStep(0.64, 1.00, p)
			local c = (p < 0.30) and (-w) or ((p < 0.64) and (-1 + 2.0 * s) or (1 - r))
			return {
				rSh = Vector3.new(78 - c * 36, 12 + c * 52, -20 - c * 22),
				rEl = 48 - math.max(0, c) * 32,
				rWr = Vector3.new(-10 - c * 46, 0, -c * 24),
				lSh = Vector3.new(66 - c * 28, -32 + c * 44, 18),
				lEl = 44 - math.max(0, c) * 26,
				lWr = Vector3.zero,
				waist = Vector3.new(-math.max(0, c) * 10, c * 34, 0),
				useLeft = true,
				useWaist = true,
			}
		else
			local pitch, el, wrP, lean
			if p < 0.34 then
				local k = smoothStep(0.00, 0.34, p)
				pitch, el, wrP, lean = lerpNum(52, 160, k), lerpNum(46, 60, k), lerpNum(-16, 30, k), lerpNum(0, 12, k)
			elseif p < 0.64 then
				local k = smoothStep(0.34, 0.64, p)
				pitch, el, wrP, lean = lerpNum(160, 12, k), lerpNum(60, 10, k), lerpNum(30, -58, k), lerpNum(12, -16, k)
			else
				local k = smoothStep(0.64, 1.00, p)
				pitch, el, wrP, lean = lerpNum(12, 48, k), lerpNum(10, 48, k), lerpNum(-58, -20, k), lerpNum(-16, 0, k)
			end
			return {
				rSh = Vector3.new(pitch, 16, -12),
				rEl = el,
				rWr = Vector3.new(wrP, 0, 6),
				lSh = Vector3.new(math.clamp(pitch * 0.78, 16, 126), -34, 18),
				lEl = math.clamp(el * 0.9, 12, 54),
				lWr = Vector3.zero,
				waist = Vector3.new(lean, 0, 0),
				useLeft = true,
				useWaist = true,
			}
		end
	elseif style == "axe" then
		-- Lumberjack Axe: Combo 1 = Heavy Overhead Chop, Combo 2 = Sideways Timber Hack!
		if combo == 1 then
			local pitch, el, wrP, lean
			if p < 0.30 then
				local k = smoothStep(0.00, 0.30, p)
				pitch = lerpNum(50, 154, k)
				el = lerpNum(42, 56, k)
				wrP = lerpNum(-14, 28, k)
				lean = lerpNum(0, 11, k)
			elseif p < 0.58 then
				local k = smoothStep(0.30, 0.58, p)
				pitch = lerpNum(154, 16, k)
				el = lerpNum(56, 12, k)
				wrP = lerpNum(28, -56, k)
				lean = lerpNum(11, -15, k)
			else
				local k = smoothStep(0.58, 1.00, p)
				pitch = lerpNum(16, 46, k)
				el = lerpNum(12, 42, k)
				wrP = lerpNum(-56, -14, k)
				lean = lerpNum(-15, 0, k)
			end
			return {
				rSh = Vector3.new(pitch, 14, -10),
				rEl = el,
				rWr = Vector3.new(wrP, 0, 4),
				lSh = Vector3.new(math.clamp(pitch * 0.72, 16, 114), -30, 16),
				lEl = math.clamp(el * 0.88, 14, 52),
				lWr = Vector3.zero,
				waist = Vector3.new(lean, 0, 0),
				useLeft = true,
				useWaist = true,
			}
		else
			-- Horizontal-diagonal timber hack right into tree bark!
			local yaw, pitch, el, wrP, wrR, twist
			if p < 0.30 then
				local k = smoothStep(0.00, 0.30, p)
				yaw = lerpNum(16, -40, k)
				pitch = lerpNum(48, 86, k)
				el = lerpNum(42, 56, k)
				wrP = lerpNum(-14, 16, k)
				wrR = lerpNum(6, -34, k)
				twist = lerpNum(-8, -26, k)
			elseif p < 0.58 then
				local k = smoothStep(0.30, 0.58, p)
				yaw = lerpNum(-40, 50, k)
				pitch = lerpNum(86, 54, k)
				el = lerpNum(56, 14, k)
				wrP = lerpNum(16, -46, k)
				wrR = lerpNum(-34, 24, k)
				twist = lerpNum(-26, 28, k)
			else
				local k = smoothStep(0.58, 1.00, p)
				yaw = lerpNum(50, 16, k)
				pitch = lerpNum(54, 46, k)
				el = lerpNum(14, 42, k)
				wrP = lerpNum(-46, -14, k)
				wrR = lerpNum(24, 6, k)
				twist = lerpNum(28, -8, k)
			end
			return {
				rSh = Vector3.new(pitch, yaw, -18),
				rEl = el,
				rWr = Vector3.new(wrP, 0, wrR),
				lSh = Vector3.new(pitch * 0.78, yaw - 36, 16),
				lEl = math.clamp(el * 0.85, 16, 52),
				lWr = Vector3.zero,
				waist = Vector3.new(-6 * math.sin(p * math.pi), twist, 0),
				useLeft = true,
				useWaist = true,
			}
		end
	elseif style == "pickaxe" or style == "club" then
		local isClub = (style == "club")
		local pitch, el, wrP, lean
		if p < 0.30 then
			local k = smoothStep(0.00, 0.30, p)
			pitch = lerpNum(54, 162, k)
			el = lerpNum(48, 60, k)
			wrP = lerpNum(-14, 30, k)
			lean = lerpNum(0, 12, k)
		elseif p < 0.58 then
			local k = smoothStep(0.30, 0.58, p)
			pitch = lerpNum(162, 14, k)
			el = lerpNum(60, 10, k)
			wrP = lerpNum(30, -58, k)
			lean = lerpNum(12, -16, k)
		else
			local k = smoothStep(0.58, 1.00, p)
			pitch = lerpNum(14, 52, k)
			el = lerpNum(10, 48, k)
			wrP = lerpNum(-58, -14, k)
			lean = lerpNum(-16, 0, k)
		end
		return {
			rSh = Vector3.new(pitch, isClub and 18 or 12, -10),
			rEl = el,
			rWr = Vector3.new(wrP, 0, 4),
			lSh = isClub and Vector3.new(28, -16, 10) or Vector3.new(math.clamp(pitch * 0.74, 16, 118), -28, 16),
			lEl = isClub and 30 or math.clamp(el * 0.88, 14, 52),
			lWr = Vector3.zero,
			waist = Vector3.new(lean, isClub and (16 * math.sin(p * math.pi)) or 0, 0),
			useLeft = not isClub,
			useWaist = true,
		}
	elseif style == "spear" then
		-- Two-handed spear chamber & explosive forward lunge!
		local lunge
		if p < 0.26 then
			lunge = -smoothStep(0.00, 0.26, p)
		elseif p < 0.56 then
			lunge = -1 + 2.25 * smoothStep(0.26, 0.56, p)
		else
			lunge = 1.25 * (1 - smoothStep(0.56, 1.00, p))
		end
		local lift = (combo == 2) and 14 or 0
		return {
			rSh = Vector3.new(44 + lunge * 52 + lift, 10 + lunge * 6, -8),
			rEl = math.clamp(56 - lunge * 46, 6, 94),
			rWr = Vector3.new(-52 - lunge * 16, 0, 0),
			lSh = Vector3.new(64 + lunge * 24 + lift * 0.6, -34 + lunge * 8, 16),
			lEl = math.clamp(34 - lunge * 22, 8, 66),
			lWr = Vector3.new(-22, 0, 0),
			waist = Vector3.new(-lunge * 10, -14 + lunge * 36, 0),
			useLeft = true,
			useWaist = true,
		}
	elseif style == "knife" then
		-- Rapid 3-hit Assassin Knife combo (flick left -> cross right -> quick forward stab!)
		local s = math.sin(p * math.pi)
		if combo == 3 then
			local lunge = (p < 0.24) and (-smoothStep(0, 0.24, p)) or ((p < 0.56) and (-1 + 2.2 * smoothStep(0.24, 0.56, p)) or (1.2 * (1 - smoothStep(0.56, 1.0, p))))
			return {
				rSh = Vector3.new(64 + lunge * 34, 14, -8),
				rEl = math.clamp(64 - lunge * 50, 8, 92),
				rWr = Vector3.new(-40 - lunge * 22, 0, 8),
				lSh = Vector3.new(48, -24, 14),
				lEl = 54,
				lWr = Vector3.zero,
				waist = Vector3.new(-lunge * 8, lunge * 22, 0),
				useLeft = true,
				useWaist = true,
			}
		else
			local dir = (combo == 1) and 1 or -1
			return {
				rSh = Vector3.new(66 + s * 28, 14 + dir * s * 42, -dir * s * 24),
				rEl = math.clamp(62 - s * 40, 14, 72),
				rWr = Vector3.new(-24 - s * 34, 0, -dir * s * 26),
				lSh = Vector3.new(46 + s * 14, -22, 14),
				lEl = 54,
				lWr = Vector3.zero,
				waist = Vector3.new(-s * 6, dir * s * 20, 0),
				useLeft = true,
				useWaist = true,
			}
		end
	elseif style == "torch" then
		local s = math.sin(p * math.pi)
		return {
			rSh = Vector3.new(88 - s * 36, 10 + s * 34, -6 - s * 16),
			rEl = 30 - s * 16,
			rWr = Vector3.new(-10 - s * 28, 0, 0),
			lSh = Vector3.zero,
			lEl = 0,
			lWr = Vector3.zero,
			waist = Vector3.new(-s * 6, s * 18, 0),
			useLeft = false,
			useWaist = true,
		}
	elseif style == "build" then
		local dip = math.sin(p * math.pi)
		return {
			rSh = Vector3.new(66 - dip * 36, 20, -8),
			rEl = 48 - dip * 24,
			rWr = Vector3.new(-dip * 22, 0, 0),
			lSh = Vector3.new(64 - dip * 34, -20, 8),
			lEl = 48 - dip * 24,
			lWr = Vector3.zero,
			waist = Vector3.new(-dip * 12, 0, 0),
			useLeft = true,
			useWaist = true,
		}
	end
	return nil
end

RunService.Stepped:Connect(function()
	local t = os.clock()
	local dt = math.clamp(t - animPose.lastStep, 0.001, 0.08)
	animPose.lastStep = t
	local serverNow = workspace:GetServerTimeNow()
	local char = player.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")

	-- 1. LOCAL PLAYER FLUID MULTI-JOINT ANIMATIONS (ALL Weapons, Tools, Guns, Consumables & Buildables!)
	if char and not char:GetAttribute("Downed") then
		local torso = char:FindFirstChild("Torso")
		local upperTorso = char:FindFirstChild("UpperTorso")
		local rArmUpper = char:FindFirstChild("RightUpperArm")
		local rArmLower = char:FindFirstChild("RightLowerArm")
		local rHand = char:FindFirstChild("RightHand")
		local lArmUpper = char:FindFirstChild("LeftUpperArm")
		local lArmLower = char:FindFirstChild("LeftLowerArm")
		local lHand = char:FindFirstChild("LeftHand")
		local head = char:FindFirstChild("Head")

		local rShoulder = (torso and torso:FindFirstChild("Right Shoulder")) or (rArmUpper and rArmUpper:FindFirstChild("RightShoulder"))
		local lShoulder = (torso and torso:FindFirstChild("Left Shoulder")) or (lArmUpper and lArmUpper:FindFirstChild("LeftShoulder"))
		local rElbow = rArmLower and rArmLower:FindFirstChild("RightElbow")
		local rWrist = rHand and rHand:FindFirstChild("RightWrist")
		local lElbow = lArmLower and lArmLower:FindFirstChild("LeftElbow")
		local lWrist = lHand and lHand:FindFirstChild("LeftWrist")
		local neck = (torso and torso:FindFirstChild("Neck")) or (head and head:FindFirstChild("Neck"))
		local waist = upperTorso and upperTorso:FindFirstChild("Waist")
		local isR6 = (torso ~= nil)

		local heldTool = char:FindFirstChildOfClass("Tool")
		local heldKind = heldTool and heldTool:GetAttribute("Kind")
		local heldId = heldTool and heldTool:GetAttribute("WeaponId") or ""

		if swingAnim and (t - swingAnim.startTime) >= swingAnim.duration then
			swingAnim = nil
		end

		local eating = (t < eatAnimUntil)
		local healing = (medHold ~= nil)
		local target = nil
		local activeStyle = heldTool and classifyWeaponStyle(heldKind, heldId) or nil

		if swingAnim then
			local p = math.clamp((t - swingAnim.startTime) / math.max(0.05, swingAnim.duration), 0, 1)
			target = computeSwingPose(swingAnim, p)
		elseif eating then
			local chew = math.sin(t * 22) * 10
			target = {
				rSh = Vector3.new(112 + chew, 28, -20),
				rEl = 78 + chew * 0.4,
				rWr = Vector3.new(-12, 0, 12),
				lSh = Vector3.zero,
				lEl = 0,
				lWr = Vector3.zero,
				waist = Vector3.zero,
				neck = Vector3.new(-10 + chew * 0.45, 0, 0),
				useLeft = false,
				useWaist = false,
				useNeck = true,
			}
		elseif healing and medHold then
			if medHold.weaponId == "Bandage" then
				local wrap = math.sin(t * 11) * 20
				target = {
					rSh = Vector3.new(72 + wrap, 38 + wrap * 0.45, -24),
					rEl = 64 + wrap * 0.3,
					rWr = Vector3.zero,
					lSh = Vector3.new(66, -36, 26),
					lEl = 62,
					lWr = Vector3.zero,
					waist = Vector3.new(-6, 0, 0),
					useLeft = true,
					useWaist = true,
				}
			else
				local apply = math.sin(t * 8) * 13
				target = {
					rSh = Vector3.new(62 + apply, 30, -18),
					rEl = 58 + apply * 0.35,
					rWr = Vector3.zero,
					lSh = Vector3.new(58 + apply * 0.4, -28, 18),
					lEl = 56,
					lWr = Vector3.zero,
					waist = Vector3.new(-8, 0, 0),
					useLeft = true,
					useWaist = true,
				}
			end
		elseif activeStyle then
			target = computeIdlePose(activeStyle, t)
		end

		-- Silky-smooth exponential damping (faster snap during swings, gentle glide during idle & equip!)
		local dampRate = swingAnim and 30 or 14
		local alpha = 1 - math.exp(-dt * dampRate)

		if target then
			animPose.rBlend = lerpNum(animPose.rBlend, 1, alpha)
			animPose.lBlend = lerpNum(animPose.lBlend, target.useLeft and 1 or 0, alpha)
			animPose.wBlend = lerpNum(animPose.wBlend, target.useWaist and 1 or 0, alpha)
			animPose.nBlend = lerpNum(animPose.nBlend, target.useNeck and 1 or 0, alpha)

			animPose.rSh = lerpVec3(animPose.rSh, target.rSh or Vector3.zero, alpha)
			animPose.rEl = lerpNum(animPose.rEl, target.rEl or 0, alpha)
			animPose.rWr = lerpVec3(animPose.rWr, target.rWr or Vector3.zero, alpha)
			if target.useLeft then
				animPose.lSh = lerpVec3(animPose.lSh, target.lSh or Vector3.zero, alpha)
				animPose.lEl = lerpNum(animPose.lEl, target.lEl or 0, alpha)
				animPose.lWr = lerpVec3(animPose.lWr, target.lWr or Vector3.zero, alpha)
			end
			if target.useWaist then
				animPose.waist = lerpVec3(animPose.waist, target.waist or Vector3.zero, alpha)
			end
			if target.useNeck then
				animPose.neck = lerpVec3(animPose.neck, target.neck or Vector3.zero, alpha)
			end
		else
			local fadeAlpha = 1 - math.exp(-dt * 12)
			animPose.rBlend = lerpNum(animPose.rBlend, 0, fadeAlpha)
			animPose.lBlend = lerpNum(animPose.lBlend, 0, fadeAlpha)
			animPose.wBlend = lerpNum(animPose.wBlend, 0, fadeAlpha)
			animPose.nBlend = lerpNum(animPose.nBlend, 0, fadeAlpha)
		end

		-- Apply blended multi-joint CFrames cleanly on top of Roblox's Animator output
		if animPose.rBlend > 0.01 and rShoulder then
			local p, y, r = animPose.rSh.X, animPose.rSh.Y, animPose.rSh.Z
			local rShCF = isR6
				and (CFrame.Angles(0, math.rad(y), 0) * CFrame.Angles(math.rad(r), 0, math.rad(p)))
				or (CFrame.Angles(0, math.rad(y), 0) * CFrame.Angles(math.rad(p), 0, math.rad(r)))
			rShoulder.Transform = rShoulder.Transform:Lerp(rShCF, animPose.rBlend)
			if rElbow then
				rElbow.Transform = rElbow.Transform:Lerp(CFrame.Angles(math.rad(animPose.rEl), 0, 0), animPose.rBlend)
			end
			if rWrist then
				local wrCF = CFrame.Angles(math.rad(animPose.rWr.X), math.rad(animPose.rWr.Y), math.rad(animPose.rWr.Z))
				rWrist.Transform = rWrist.Transform:Lerp(wrCF, animPose.rBlend)
			end
		end

		if animPose.lBlend > 0.01 and lShoulder then
			local p, y, r = animPose.lSh.X, animPose.lSh.Y, animPose.lSh.Z
			local lShCF = isR6
				and (CFrame.Angles(0, math.rad(y), 0) * CFrame.Angles(math.rad(-r), 0, math.rad(-p)))
				or (CFrame.Angles(0, math.rad(y), 0) * CFrame.Angles(math.rad(p), 0, math.rad(-r)))
			lShoulder.Transform = lShoulder.Transform:Lerp(lShCF, animPose.lBlend)
			if lElbow then
				lElbow.Transform = lElbow.Transform:Lerp(CFrame.Angles(math.rad(animPose.lEl), 0, 0), animPose.lBlend)
			end
			if lWrist then
				local wrCF = CFrame.Angles(math.rad(animPose.lWr.X), math.rad(animPose.lWr.Y), math.rad(animPose.lWr.Z))
				lWrist.Transform = lWrist.Transform:Lerp(wrCF, animPose.lBlend)
			end
		end

		if animPose.wBlend > 0.01 and waist then
			local wCF = CFrame.Angles(math.rad(animPose.waist.X), math.rad(animPose.waist.Y), math.rad(animPose.waist.Z))
			waist.Transform = waist.Transform:Lerp(wCF, animPose.wBlend)
		end

		if animPose.nBlend > 0.01 and neck then
			local nCF = CFrame.Angles(math.rad(animPose.neck.X), math.rad(animPose.neck.Y), math.rad(animPose.neck.Z))
			neck.Transform = neck.Transform:Lerp(nCF, animPose.nBlend)
		end
	else
		animPose.rBlend = 0
		animPose.lBlend = 0
		animPose.wBlend = 0
		animPose.nBlend = 0
	end

	-- 2. NEARBY ZOMBIE & BOSS PROCEDURAL FULL-BODY ANIMATIONS (Walk, Sprint, Stomp, Twitch, Attack Lunge)
	local myPos = myRoot and myRoot.Position
	for _, zombie in ipairs(zombieFolder:GetChildren()) do
		local zRoot = zombie:FindFirstChild("HumanoidRootPart")
		local zHum = zombie:FindFirstChildOfClass("Humanoid")
		local zTorso = zombie:FindFirstChild("Torso")
		if zRoot and zHum and zHum.Health > 0 and zTorso then
			if (not myPos) or (zRoot.Position - myPos).Magnitude <= 170 then
				local seed = zombieAnimSeeds[zombie]
				if not seed then
					seed = math.random() * 100
					zombieAnimSeeds[zombie] = seed
				end

				local zType = zombie:GetAttribute("ZombieType") or "Walker"
				local isBoss = zombie:GetAttribute("IsBoss") == true
				local vel = zRoot.AssemblyLinearVelocity
				local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local moveAmp = math.clamp(horizSpeed / math.max(1, zHum.WalkSpeed), 0, 1)

				-- Attack lunge pulse synced from server LastAttackTime
				local lastAtk = zombie:GetAttribute("LastAttackTime") or 0
				local atkAge = serverNow - lastAtk
				local atkCurve = 0
				if atkAge >= 0 and atkAge < 0.42 then
					local ap = atkAge / 0.42
					if ap < 0.25 then
						atkCurve = -0.65 * smoothStep(0, 0.25, ap) -- wind up
					elseif ap < 0.65 then
						atkCurve = -0.65 + 1.65 * smoothStep(0.25, 0.65, ap) -- violent claw slash/slam
					else
						atkCurve = 1.0 - smoothStep(0.65, 1.0, ap)
					end
				end

				local freq, legAmp, hunchDeg, swayDeg, armBob, bobY
				if zType == "Runner" then
					freq = 12.2
					legAmp = 48
					hunchDeg = 22
					swayDeg = 8
					armBob = 26
					bobY = 0.22
				elseif zType == "Brute" then
					freq = 4.4
					legAmp = 32
					hunchDeg = 12
					swayDeg = 10
					armBob = 16
					bobY = 0.34
				elseif isBoss then
					freq = 3.9
					legAmp = 28
					hunchDeg = 10
					swayDeg = 7
					armBob = 14
					bobY = 0.40
				else
					-- Walker: creepy asymmetrical shambling limp
					freq = 5.4
					legAmp = 30
					hunchDeg = 11
					swayDeg = 9
					armBob = 14
					bobY = 0.14
				end

				local cycle = t * freq + seed
				local stride = math.sin(cycle) * moveAmp
				local stomp = math.abs(math.cos(cycle)) * moveAmp
				local idleBreath = math.sin(t * 2.2 + seed)

				local rHip = zTorso:FindFirstChild("Right Hip")
				local lHip = zTorso:FindFirstChild("Left Hip")
				local rSh = zTorso:FindFirstChild("Right Shoulder")
				local lSh = zTorso:FindFirstChild("Left Shoulder")
				local zNeck = zTorso:FindFirstChild("Neck")
				local rootJoint = zRoot:FindFirstChild("RootJoint")

				-- Identity C0 axes on Zombie template: +X swings hanging limb forward, -X hunches torso forward
				if rHip and rHip:IsA("Motor6D") then
					rHip.Transform = CFrame.Angles(math.rad(stride * legAmp), 0, 0)
				end
				if lHip and lHip:IsA("Motor6D") then
					local leftMult = (zType == "Walker") and 0.62 or 1.0 -- Walker drags left leg!
					lHip.Transform = CFrame.Angles(math.rad(-stride * legAmp * leftMult), 0, 0)
				end

				local atkArmPitch = -atkCurve * ((zType == "Brute" or isBoss) and 76 or 58)
				if rSh and rSh:IsA("Motor6D") then
					local armSwing = -stride * armBob + idleBreath * 5
					local clubHeave = (zType == "Brute") and (math.sin(cycle) * 14 * moveAmp) or 0
					rSh.Transform = CFrame.Angles(math.rad(armSwing + clubHeave + atkArmPitch), 0, math.rad(atkCurve * 12))
				end
				if lSh and lSh:IsA("Motor6D") then
					local armSwing = stride * armBob - idleBreath * 5
					local lAtk = (zType == "Brute") and (atkArmPitch * 0.45) or (atkArmPitch * 0.92)
					lSh.Transform = CFrame.Angles(math.rad(armSwing + lAtk), 0, math.rad(-atkCurve * 12))
				end

				if zNeck and zNeck:IsA("Motor6D") then
					local twitch = (math.sin(t * 7.3 + seed * 3) > 0.92) and (math.sin(t * 41 + seed) * 18) or 0
					local headRoll = math.sin(t * 1.9 + seed) * 10 + twitch
					local headYaw = math.sin(t * 1.3 + seed * 2) * (isBoss and 14 or 8)
					local headPitch = -atkCurve * 18 + idleBreath * 4
					zNeck.Transform = CFrame.Angles(math.rad(headPitch), math.rad(headYaw), math.rad(headRoll))
				end

				if rootJoint and rootJoint:IsA("Motor6D") then
					local torsoHunch = -(hunchDeg * (0.45 + 0.55 * moveAmp) + atkCurve * 16)
					local torsoRoll = math.sin(cycle) * swayDeg * moveAmp
					local torsoYaw = (zType == "Runner") and (stride * 14) or (stride * 6)
					local yOffset = stomp * bobY + idleBreath * (isBoss and 0.14 or 0.04)
					rootJoint.Transform = CFrame.new(0, yOffset, 0) * CFrame.Angles(math.rad(torsoHunch), math.rad(torsoYaw), math.rad(torsoRoll))
				end
			end
		end
	end
end)
