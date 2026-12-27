-- DayNightCycle (Script)
-- Location: Place "Forest" > ServerScriptService
-- Manages 4-minute horror survival cycle (Day -> Dusk -> Night) with eerie fog,
-- desaturated atmosphere, blood-amber dusk, and pitch-dark moonlit nights.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DAY_SECONDS = 140
local DUSK_SECONDS = 20
local NIGHT_SECONDS = 80

local phase = ReplicatedStorage:WaitForChild("Phase")
local nightNumber = ReplicatedStorage:WaitForChild("NightNumber")
local dayNumber = ReplicatedStorage:WaitForChild("DayNumber")

-- Base horror lighting defaults
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.28
Lighting.EnvironmentDiffuseScale = 0.48
Lighting.EnvironmentSpecularScale = 0.14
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

local MOODS = {
	Day = {
		duration = 12,
		atmo = {
			Density = 0.50,
			Offset = 0.05,
			Haze = 4.6,
			Glare = 0.03,
			Color = Color3.fromRGB(164, 174, 170),
			Decay = Color3.fromRGB(118, 130, 128),
		},
		lighting = {
			Brightness = 1.65,
			Ambient = Color3.fromRGB(76, 86, 80),
			OutdoorAmbient = Color3.fromRGB(112, 124, 118),
			ExposureCompensation = 0.04,
			FogStart = 30,
			FogEnd = 210,
			FogColor = Color3.fromRGB(152, 164, 160),
		},
		cc = {
			Brightness = 0.0,
			Contrast = 0.08,
			Saturation = -0.08,
			TintColor = Color3.fromRGB(238, 245, 240),
		},
		bloom = {
			Intensity = 0.18,
		},
	},
	Dusk = {
		duration = 14,
		atmo = {
			Density = 0.56,
			Offset = 0.04,
			Haze = 5.2,
			Glare = 0.10,
			Color = Color3.fromRGB(148, 82, 64),
			Decay = Color3.fromRGB(78, 38, 40),
		},
		lighting = {
			Brightness = 1.12,
			Ambient = Color3.fromRGB(64, 48, 50),
			OutdoorAmbient = Color3.fromRGB(106, 76, 68),
			ExposureCompensation = 0.03,
			FogStart = 24,
			FogEnd = 170,
			FogColor = Color3.fromRGB(104, 58, 50),
		},
		cc = {
			Brightness = 0.0,
			Contrast = 0.08,
			Saturation = -0.14,
			TintColor = Color3.fromRGB(255, 222, 206),
		},
		bloom = {
			Intensity = 0.36,
		},
	},
	Night = {
		duration = 12,
		atmo = {
			Density = 0.64,
			Offset = 0.02,
			Haze = 5.6,
			Glare = 0,
			Color = Color3.fromRGB(18, 22, 34),
			Decay = Color3.fromRGB(8, 10, 18),
		},
		lighting = {
			Brightness = 0.14,
			Ambient = Color3.fromRGB(14, 18, 26),
			OutdoorAmbient = Color3.fromRGB(22, 28, 40),
			ExposureCompensation = 0.0,
			FogStart = 14,
			FogEnd = 115,
			FogColor = Color3.fromRGB(12, 16, 24),
		},
		cc = {
			Brightness = 0.0,
			Contrast = 0.12,
			Saturation = -0.26,
			TintColor = Color3.fromRGB(214, 226, 244),
		},
		bloom = {
			Intensity = 0.52,
		},
	},
}

local function moveClock(fromTime, toTime, duration)
	local span = (toTime - fromTime) % 24
	local startedAt = os.clock()
	while true do
		local alpha = math.min((os.clock() - startedAt) / duration, 1)
		Lighting.ClockTime = (fromTime + span * alpha) % 24
		if alpha >= 1 then
			break
		end
		task.wait(0.1)
	end
end

local function setMood(moodName, instant)
	local mood = MOODS[moodName]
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
		return
	end
	local info = TweenInfo.new(mood.duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(atmosphere, info, mood.atmo):Play()
	TweenService:Create(Lighting, info, mood.lighting):Play()
	TweenService:Create(colorCorrection, info, mood.cc):Play()
	TweenService:Create(bloom, info, mood.bloom):Play()
end

dayNumber.Value = 1
Lighting.ClockTime = 9.0
setMood("Day", true)

while true do
	phase.Value = "Day"
	setMood("Day", false)
	-- Keep Sun high above the tall 360-deg perimeter mountains during Day!
	moveClock(9.0, 16.2, DAY_SECONDS)

	phase.Value = "Dusk"
	setMood("Dusk", false)
	moveClock(16.2, 18.4, DUSK_SECONDS)

	nightNumber.Value += 1
	phase.Value = "Night"
	setMood("Night", false)
	moveClock(18.4, 5.8, NIGHT_SECONDS)

	dayNumber.Value += 1
end
