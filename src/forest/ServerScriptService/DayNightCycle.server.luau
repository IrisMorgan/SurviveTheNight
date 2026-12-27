-- DayNightCycle (Script)
-- Location: Place "Forest" > ServerScriptService
-- Manages 4-minute horror survival cycle (Day -> Dusk -> Night) with Dynamic Daily Weather
-- (Sunny, Rainy, Foggy, Overcast), realistic Clouds, clear sunny interiors, and perimeter-only edge fog!

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local adminCycleControl = ServerStorage:FindFirstChild("AdminCycleControl")
if not adminCycleControl then
	adminCycleControl = Instance.new("BindableEvent")
	adminCycleControl.Name = "AdminCycleControl"
	adminCycleControl.Parent = ServerStorage
end

local DAY_SECONDS = 140
local DUSK_SECONDS = 20
local NIGHT_SECONDS = 80

local phase = ReplicatedStorage:WaitForChild("Phase")
local nightNumber = ReplicatedStorage:WaitForChild("NightNumber")
local dayNumber = ReplicatedStorage:WaitForChild("DayNumber")

local weatherValue = ReplicatedStorage:FindFirstChild("Weather")
if not weatherValue then
	weatherValue = Instance.new("StringValue")
	weatherValue.Name = "Weather"
	weatherValue.Value = "Sunny"
	weatherValue.Parent = ReplicatedStorage
end

local remotes = ReplicatedStorage:FindFirstChild("GameRemotes")
local noticeEvent = remotes and remotes:FindFirstChild("Notice")

-- Base atmospheric lighting defaults
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.28
Lighting.EnvironmentDiffuseScale = 0.50
Lighting.EnvironmentSpecularScale = 0.16
Lighting.GeographicLatitude = 38

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if not atmosphere then
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
end

local colorCorrection = Lighting:FindFirstChild("HorrorColor")
if not colorCorrection then
	colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "HorrorColor"
	colorCorrection.Parent = Lighting
end

local bloom = Lighting:FindFirstChild("HorrorBloom")
if not bloom then
	bloom = Instance.new("BloomEffect")
	bloom.Name = "HorrorBloom"
	bloom.Threshold = 1.18
	bloom.Size = 20
	bloom.Parent = Lighting
end

local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
if not clouds then
	clouds = Instance.new("Clouds")
	clouds.Cover = 0.35
	clouds.Density = 0.45
	clouds.Color = Color3.fromRGB(238, 242, 246)
	clouds.Parent = workspace.Terrain
end

-- Weather-driven lighting profiles (Sunny = clear forest skies; Foggy = misty woods; Overcast = gloomy skies; Rainy = dark storm!)
local WEATHER_PROFILES = {
	Sunny = {
		announce = "Clear sunny skies today!",
		Day = {
			duration = 12,
			atmo = {
				Density = 0.15,
				Offset = 0.32,
				Haze = 0.70,
				Glare = 0.22,
				Color = Color3.fromRGB(196, 214, 232),
				Decay = Color3.fromRGB(132, 156, 180),
			},
			lighting = {
				Brightness = 2.25,
				Ambient = Color3.fromRGB(88, 96, 86),
				OutdoorAmbient = Color3.fromRGB(142, 152, 138),
				ExposureCompensation = 0.08,
				FogStart = 240,
				FogEnd = 1050,
				FogColor = Color3.fromRGB(186, 206, 224),
			},
			cc = {
				Brightness = 0.02,
				Contrast = 0.06,
				Saturation = 0.04,
				TintColor = Color3.fromRGB(255, 250, 238),
			},
			bloom = { Intensity = 0.24 },
			clouds = { Cover = 0.34, Density = 0.42, Color = Color3.fromRGB(246, 248, 250) },
		},
		Dusk = {
			duration = 14,
			atmo = {
				Density = 0.32,
				Offset = 0.14,
				Haze = 2.4,
				Glare = 0.16,
				Color = Color3.fromRGB(178, 98, 68),
				Decay = Color3.fromRGB(96, 46, 44),
			},
			lighting = {
				Brightness = 1.24,
				Ambient = Color3.fromRGB(68, 52, 50),
				OutdoorAmbient = Color3.fromRGB(118, 84, 70),
				ExposureCompensation = 0.04,
				FogStart = 90,
				FogEnd = 460,
				FogColor = Color3.fromRGB(132, 72, 56),
			},
			cc = {
				Brightness = 0.0,
				Contrast = 0.08,
				Saturation = -0.08,
				TintColor = Color3.fromRGB(255, 224, 204),
			},
			bloom = { Intensity = 0.34 },
			clouds = { Cover = 0.44, Density = 0.55, Color = Color3.fromRGB(188, 120, 96) },
		},
		Night = {
			duration = 12,
			atmo = {
				Density = 0.54,
				Offset = 0.04,
				Haze = 4.4,
				Glare = 0,
				Color = Color3.fromRGB(18, 24, 38),
				Decay = Color3.fromRGB(8, 12, 22),
			},
			lighting = {
				Brightness = 0.16,
				Ambient = Color3.fromRGB(16, 20, 30),
				OutdoorAmbient = Color3.fromRGB(26, 32, 46),
				ExposureCompensation = 0.0,
				FogStart = 28,
				FogEnd = 175,
				FogColor = Color3.fromRGB(14, 18, 28),
			},
			cc = {
				Brightness = 0.0,
				Contrast = 0.10,
				Saturation = -0.22,
				TintColor = Color3.fromRGB(216, 228, 246),
			},
			bloom = { Intensity = 0.46 },
			clouds = { Cover = 0.32, Density = 0.45, Color = Color3.fromRGB(32, 40, 58) },
		},
	},
	Overcast = {
		announce = "Dark overcast clouds gather over the forest...",
		Day = {
			duration = 12,
			atmo = {
				Density = 0.28,
				Offset = 0.16,
				Haze = 2.1,
				Glare = 0.0,
				Color = Color3.fromRGB(134, 144, 152),
				Decay = Color3.fromRGB(88, 98, 108),
			},
			lighting = {
				Brightness = 0.96,
				Ambient = Color3.fromRGB(56, 64, 70),
				OutdoorAmbient = Color3.fromRGB(82, 92, 100),
				ExposureCompensation = -0.08,
				FogStart = 110,
				FogEnd = 520,
				FogColor = Color3.fromRGB(120, 130, 138),
			},
			cc = {
				Brightness = -0.03,
				Contrast = 0.10,
				Saturation = -0.24,
				TintColor = Color3.fromRGB(216, 224, 236),
			},
			bloom = { Intensity = 0.12 },
			clouds = { Cover = 0.88, Density = 0.82, Color = Color3.fromRGB(118, 126, 136) },
		},
		Dusk = {
			duration = 14,
			atmo = {
				Density = 0.46,
				Offset = 0.06,
				Haze = 3.8,
				Glare = 0.02,
				Color = Color3.fromRGB(98, 72, 74),
				Decay = Color3.fromRGB(54, 40, 46),
			},
			lighting = {
				Brightness = 0.72,
				Ambient = Color3.fromRGB(44, 42, 48),
				OutdoorAmbient = Color3.fromRGB(68, 62, 68),
				ExposureCompensation = -0.06,
				FogStart = 48,
				FogEnd = 240,
				FogColor = Color3.fromRGB(78, 64, 68),
			},
			cc = {
				Brightness = -0.03,
				Contrast = 0.10,
				Saturation = -0.26,
				TintColor = Color3.fromRGB(220, 212, 224),
			},
			bloom = { Intensity = 0.24 },
			clouds = { Cover = 0.90, Density = 0.86, Color = Color3.fromRGB(76, 68, 74) },
		},
		Night = {
			duration = 12,
			atmo = {
				Density = 0.62,
				Offset = 0.02,
				Haze = 5.4,
				Glare = 0,
				Color = Color3.fromRGB(14, 18, 28),
				Decay = Color3.fromRGB(6, 8, 14),
			},
			lighting = {
				Brightness = 0.11,
				Ambient = Color3.fromRGB(12, 16, 24),
				OutdoorAmbient = Color3.fromRGB(18, 24, 34),
				ExposureCompensation = -0.02,
				FogStart = 18,
				FogEnd = 125,
				FogColor = Color3.fromRGB(10, 14, 22),
			},
			cc = {
				Brightness = -0.02,
				Contrast = 0.12,
				Saturation = -0.28,
				TintColor = Color3.fromRGB(208, 220, 238),
			},
			bloom = { Intensity = 0.44 },
			clouds = { Cover = 0.92, Density = 0.88, Color = Color3.fromRGB(20, 24, 32) },
		},
	},
	Foggy = {
		announce = "Thick mist rolls through the forest today...",
		Day = {
			duration = 12,
			atmo = {
				Density = 0.44,
				Offset = 0.05,
				Haze = 4.0,
				Glare = 0.02,
				Color = Color3.fromRGB(172, 182, 180),
				Decay = Color3.fromRGB(126, 138, 138),
			},
			lighting = {
				Brightness = 1.38,
				Ambient = Color3.fromRGB(76, 84, 82),
				OutdoorAmbient = Color3.fromRGB(110, 120, 118),
				ExposureCompensation = 0.0,
				FogStart = 32,
				FogEnd = 225,
				FogColor = Color3.fromRGB(158, 170, 168),
			},
			cc = {
				Brightness = 0.0,
				Contrast = 0.06,
				Saturation = -0.14,
				TintColor = Color3.fromRGB(234, 242, 240),
			},
			bloom = { Intensity = 0.18 },
			clouds = { Cover = 0.72, Density = 0.70, Color = Color3.fromRGB(184, 192, 192) },
		},
		Dusk = {
			duration = 14,
			atmo = {
				Density = 0.56,
				Offset = 0.03,
				Haze = 5.2,
				Glare = 0.08,
				Color = Color3.fromRGB(144, 84, 68),
				Decay = Color3.fromRGB(78, 42, 42),
			},
			lighting = {
				Brightness = 0.98,
				Ambient = Color3.fromRGB(60, 48, 50),
				OutdoorAmbient = Color3.fromRGB(98, 74, 68),
				ExposureCompensation = 0.0,
				FogStart = 22,
				FogEnd = 165,
				FogColor = Color3.fromRGB(108, 64, 56),
			},
			cc = {
				Brightness = 0.0,
				Contrast = 0.08,
				Saturation = -0.16,
				TintColor = Color3.fromRGB(246, 220, 208),
			},
			bloom = { Intensity = 0.34 },
			clouds = { Cover = 0.78, Density = 0.75, Color = Color3.fromRGB(126, 84, 76) },
		},
		Night = {
			duration = 12,
			atmo = {
				Density = 0.66,
				Offset = 0.02,
				Haze = 6.0,
				Glare = 0,
				Color = Color3.fromRGB(20, 26, 36),
				Decay = Color3.fromRGB(10, 14, 22),
			},
			lighting = {
				Brightness = 0.12,
				Ambient = Color3.fromRGB(14, 18, 26),
				OutdoorAmbient = Color3.fromRGB(22, 28, 38),
				ExposureCompensation = 0.0,
				FogStart = 14,
				FogEnd = 105,
				FogColor = Color3.fromRGB(14, 18, 26),
			},
			cc = {
				Brightness = 0.0,
				Contrast = 0.10,
				Saturation = -0.26,
				TintColor = Color3.fromRGB(214, 226, 242),
			},
			bloom = { Intensity = 0.48 },
			clouds = { Cover = 0.80, Density = 0.78, Color = Color3.fromRGB(24, 30, 40) },
		},
	},
	Rainy = {
		announce = "Rainstorm incoming! Seek shelter and stay alert.",
		Day = {
			duration = 12,
			atmo = {
				Density = 0.36,
				Offset = 0.10,
				Haze = 3.1,
				Glare = 0.0,
				Color = Color3.fromRGB(112, 128, 144),
				Decay = Color3.fromRGB(68, 82, 98),
			},
			lighting = {
				Brightness = 0.86,
				Ambient = Color3.fromRGB(48, 58, 68),
				OutdoorAmbient = Color3.fromRGB(72, 86, 100),
				ExposureCompensation = -0.09,
				FogStart = 55,
				FogEnd = 300,
				FogColor = Color3.fromRGB(98, 114, 130),
			},
			cc = {
				Brightness = -0.04,
				Contrast = 0.11,
				Saturation = -0.22,
				TintColor = Color3.fromRGB(204, 220, 240),
			},
			bloom = { Intensity = 0.20 },
			clouds = { Cover = 0.94, Density = 0.92, Color = Color3.fromRGB(82, 94, 108) },
		},
		Dusk = {
			duration = 14,
			atmo = {
				Density = 0.50,
				Offset = 0.05,
				Haze = 4.4,
				Glare = 0.0,
				Color = Color3.fromRGB(76, 82, 98),
				Decay = Color3.fromRGB(42, 48, 62),
			},
			lighting = {
				Brightness = 0.64,
				Ambient = Color3.fromRGB(36, 44, 56),
				OutdoorAmbient = Color3.fromRGB(56, 68, 84),
				ExposureCompensation = -0.08,
				FogStart = 34,
				FogEnd = 195,
				FogColor = Color3.fromRGB(64, 74, 88),
			},
			cc = {
				Brightness = -0.04,
				Contrast = 0.11,
				Saturation = -0.24,
				TintColor = Color3.fromRGB(198, 214, 236),
			},
			bloom = { Intensity = 0.28 },
			clouds = { Cover = 0.95, Density = 0.94, Color = Color3.fromRGB(54, 62, 76) },
		},
		Night = {
			duration = 12,
			atmo = {
				Density = 0.64,
				Offset = 0.02,
				Haze = 5.6,
				Glare = 0,
				Color = Color3.fromRGB(14, 20, 34),
				Decay = Color3.fromRGB(6, 10, 18),
			},
			lighting = {
				Brightness = 0.12,
				Ambient = Color3.fromRGB(12, 18, 28),
				OutdoorAmbient = Color3.fromRGB(18, 26, 40),
				ExposureCompensation = -0.02,
				FogStart = 16,
				FogEnd = 115,
				FogColor = Color3.fromRGB(12, 16, 26),
			},
			cc = {
				Brightness = -0.02,
				Contrast = 0.13,
				Saturation = -0.26,
				TintColor = Color3.fromRGB(202, 220, 246),
			},
			bloom = { Intensity = 0.48 },
			clouds = { Cover = 0.96, Density = 0.95, Color = Color3.fromRGB(18, 24, 34) },
		},
	},
}

local WEATHER_WEIGHTS = {
	{ name = "Sunny", weight = 32 },
	{ name = "Rainy", weight = 24 },
	{ name = "Foggy", weight = 22 },
	{ name = "Overcast", weight = 22 },
}

local weatherRng = Random.new()
local currentWeather = "Sunny"
local adminJumpPhase = nil -- "Day" | "Dusk" | "Night" | nil

local function rollNextDayWeather(prevWeather)
	local totalW = 0
	for _, entry in ipairs(WEATHER_WEIGHTS) do
		if entry.name ~= prevWeather then
			totalW += entry.weight
		end
	end
	local pick = weatherRng:NextNumber(0, totalW)
	local accum = 0
	for _, entry in ipairs(WEATHER_WEIGHTS) do
		if entry.name ~= prevWeather then
			accum += entry.weight
			if pick <= accum then
				return entry.name
			end
		end
	end
	return "Sunny"
end

local function moveClock(fromTime, toTime, duration)
	local span = (toTime - fromTime) % 24
	local startedAt = os.clock()
	while true do
		if adminJumpPhase ~= nil then
			return false
		end
		local alpha = math.min((os.clock() - startedAt) / duration, 1)
		Lighting.ClockTime = (fromTime + span * alpha) % 24
		if alpha >= 1 then
			return true
		end
		task.wait(0.1)
	end
end

local function setMood(moodName, instant)
	local profile = WEATHER_PROFILES[currentWeather] or WEATHER_PROFILES.Sunny
	local mood = profile[moodName]
	if not mood then
		return
	end
	Lighting:SetAttribute("BaseAtmoDensity", mood.atmo.Density)
	Lighting:SetAttribute("BaseAtmoHaze", mood.atmo.Haze)
	Lighting:SetAttribute("BaseAtmoOffset", mood.atmo.Offset)
	Lighting:SetAttribute("BaseFogStart", mood.lighting.FogStart)
	Lighting:SetAttribute("BaseFogEnd", mood.lighting.FogEnd)
	if instant then
		for k, v in pairs(mood.atmo) do
			atmosphere[k] = v
		end
		for k, v in pairs(mood.lighting) do
			Lighting[k] = v
		end
		for k, v in pairs(mood.cc) do
			colorCorrection[k] = v
		end
		for k, v in pairs(mood.bloom) do
			bloom[k] = v
		end
		if mood.clouds and clouds then
			for k, v in pairs(mood.clouds) do
				clouds[k] = v
			end
		end
		return
	end
	local info = TweenInfo.new(mood.duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(atmosphere, info, mood.atmo):Play()
	TweenService:Create(Lighting, info, mood.lighting):Play()
	TweenService:Create(colorCorrection, info, mood.cc):Play()
	TweenService:Create(bloom, info, mood.bloom):Play()
	if mood.clouds and clouds then
		TweenService:Create(clouds, info, mood.clouds):Play()
	end
end

dayNumber.Value = 1
currentWeather = "Sunny"
weatherValue.Value = currentWeather
Lighting.ClockTime = 9.0
setMood("Day", true)

adminCycleControl.Event:Connect(function(cmd, arg)
	if cmd == "Weather" and typeof(arg) == "string" and WEATHER_PROFILES[arg] then
		currentWeather = arg
		weatherValue.Value = arg
		setMood(phase.Value ~= "" and phase.Value or "Day", true)
	elseif cmd == "Phase" and (arg == "Day" or arg == "Dusk" or arg == "Night") then
		adminJumpPhase = arg
	elseif cmd == "SetDay" then
		local n = math.max(1, math.floor(tonumber(arg) or 1))
		dayNumber.Value = n
		nightNumber.Value = math.max(0, n - 1)
	end
end)

-- Hold Day 1 / match clock paused until ForestGenerator finishes loading the map and players!
do
	local readyVal = ReplicatedStorage:WaitForChild("GameReady", 60)
	if readyVal then
		while not readyVal.Value do
			task.wait(0.15)
		end
	end
end

local nextPhaseToRun = "Day"
local firstDayStarted = false
while true do
	local cur = adminJumpPhase or nextPhaseToRun
	adminJumpPhase = nil

	if cur == "Day" then
		if firstDayStarted then
			currentWeather = rollNextDayWeather(currentWeather)
			weatherValue.Value = currentWeather
			if not noticeEvent then
				remotes = ReplicatedStorage:FindFirstChild("GameRemotes")
				noticeEvent = remotes and remotes:FindFirstChild("Notice")
			end
			local prof = WEATHER_PROFILES[currentWeather]
			if noticeEvent and prof and prof.announce then
				noticeEvent:FireAllClients(("Day %d (%s): %s"):format(dayNumber.Value, currentWeather, prof.announce))
			end
		end
		local wasFirst = not firstDayStarted
		firstDayStarted = true
		phase.Value = "Day"
		setMood("Day", wasFirst)
		Lighting.ClockTime = 9.0
		local finished = moveClock(9.0, 16.2, DAY_SECONDS)
		if finished then
			nextPhaseToRun = "Dusk"
		end
	elseif cur == "Dusk" then
		firstDayStarted = true
		phase.Value = "Dusk"
		setMood("Dusk", false)
		Lighting.ClockTime = 16.2
		local finished = moveClock(16.2, 18.4, DUSK_SECONDS)
		if finished then
			nextPhaseToRun = "Night"
		end
	else
		firstDayStarted = true
		nightNumber.Value += 1
		phase.Value = "Night"
		setMood("Night", false)
		Lighting.ClockTime = 18.4
		local finished = moveClock(18.4, 5.8, NIGHT_SECONDS)
		if finished then
			dayNumber.Value += 1
			nextPhaseToRun = "Day"
		end
	end
end
