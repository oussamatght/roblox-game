--!strict
-- Client-side look: ambient/atmosphere from clock + weather + zone fog; per-region colour grade (Zones.tint /
-- saturation, cross-faded); snowfall around the camera in snow regions; night lights; flickering lights near camera.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local C = {}
C.Deps = {}

local atmosphere: Atmosphere, cc: ColorCorrectionEffect, bloom: BloomEffect
local nightFactor = 0
local flickerTick = 0
local tint = Color3.new(1, 1, 1)
local satShift = 0
local redNight = 0 -- E59: 0..1, how far the red night has come up
local snowEmitter: ParticleEmitter? = nil

-- snowfall: one emitter on an invisible part that follows the camera (no per-flake instances)
local function snowPart(): ParticleEmitter
	if snowEmitter then
		return snowEmitter
	end
	local p = Instance.new("Part")
	p.Name = "SnowVolume"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.new(90, 1, 90)
	p.Parent = Workspace.CurrentCamera
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- engine built-in texture, not an uploaded asset
	e.Color = ColorSequence.new(Color3.fromRGB(240, 245, 255))
	e.LightEmission, e.LightInfluence = 0.2, 1
	e.Size = NumberSequence.new(0.18)
	e.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(5, 7)
	e.Speed = NumberRange.new(6, 9)
	e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Acceleration = Vector3.new(2, 0, 1)
	e.Rate = 0
	e.Parent = p
	snowEmitter = e
	return e
end

local function nightAmount(clock: number): number
	-- 0 at midday, 1 deep night, smooth dawn/dusk
	local d = math.abs(clock - 12)
	return math.clamp((d - 4.5) / 2.5, 0, 1)
end

local function setLight(inst: Instance, on: boolean)
	if inst:IsA("BasePart") then
		for _, l in inst:GetChildren() do
			if l:IsA("Light") then
				l.Enabled = on
			end
		end
	end
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- E48: the light colour of a horror place ("H7" -> Config/Horror.sites[7].mist)
local function glowOf(id: string): Color3
	local s = Config.get("Horror").sites[tonumber(string.sub(id, 2)) or 1]
	return rgb(s.mist)
end

-- H2: the look of the chapter this player is in, or of the picture behind the main menu
local function storyLook(): any
	local p = Players.LocalPlayer
	return Config.get("Chapters").look[p:GetAttribute("Chapter") or (if p:GetAttribute("MenuScene")
		then "Station"
		else "")]
end

function C:Init()
	-- E15b realism (Config/Environment.look): reflections + bounce light, soft shadows, warm sun, sky, clouds, sun rays
	local look = Config.get("Environment").look
	Lighting.EnvironmentDiffuseScale = look.environmentDiffuse
	Lighting.EnvironmentSpecularScale = look.environmentSpecular
	Lighting.ShadowSoftness = look.shadowSoftness
	Lighting.ColorShift_Top = rgb(look.sunColor)
	Lighting.ColorShift_Bottom = rgb(look.bounceColor)
	if not Lighting:FindFirstChildOfClass("Sky") then
		local sky = Instance.new("Sky") -- engine default sky textures (no uploaded asset)
		sky.Parent = Lighting
	end
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Offset = look.atmosphereOffset
	atmosphere.Glare = look.atmosphereGlare
	atmosphere.Decay = rgb(look.atmosphereDecay)
	atmosphere.Parent = Lighting
	cc = Instance.new("ColorCorrectionEffect")
	cc.Parent = Lighting
	bloom = Instance.new("BloomEffect")
	bloom.Intensity, bloom.Size, bloom.Threshold = look.bloom.intensity, look.bloom.size, look.bloom.threshold
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity, rays.Spread = look.sunRays.intensity, look.sunRays.spread
	rays.Parent = Lighting
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Color =
			look.clouds.cover, look.clouds.density, rgb(look.clouds.color)
		clouds.Parent = terrain
	end
end

function C:Start()
	local isNightLit = false
	local player = Players.LocalPlayer
	local function applyNightLights(on: boolean)
		for _, p in CollectionService:GetTagged("NightLight") do
			setLight(p, on)
		end
	end
	CollectionService:GetInstanceAddedSignal("NightLight"):Connect(function(p)
		setLight(p, isNightLit)
	end)
	-- the server writes the clock every second; a chapter keeps its own night over it
	local function keepNight()
		local story = storyLook()
		if story and math.abs(Lighting.ClockTime - story.clock) > 0.01 then
			Lighting.ClockTime = story.clock
		end
	end
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(keepNight)
	for _, name in { "Chapter", "MenuScene" } do
		player:GetAttributeChangedSignal(name):Connect(keepNight)
	end
	task.spawn(function()
		while true do
			local clock = Lighting.ClockTime
			local target = nightAmount(clock)
			nightFactor += (target - nightFactor) * 0.35
			local weather = Config.get("Weather").states[Workspace:GetAttribute("Weather") or "Clear"]
			local zoneId = player:GetAttribute("Zone")
			local zoneFog = zoneId and zoneId ~= "" and Config.get("Zones")[zoneId].fog or 0.15
			local fog = math.clamp(math.max(weather.fog, zoneFog * 0.8), 0, 1)
			atmosphere.Density = 0.15 + fog * 0.45 + nightFactor * 0.1
			atmosphere.Haze = fog * 2.5
			-- E44: under the ground (E43 caverns) the sky's haze and weather fog do not reach: thin air, no haze
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local under = Config.get("Underworld").air
			if root and root.Position.Y < under.belowY then
				atmosphere.Density = under.density
				atmosphere.Haze = under.haze
			end
			atmosphere.Color = Color3.fromRGB(180, 190, 200):Lerp(Color3.fromRGB(30, 40, 60), nightFactor)
			local look = Config.get("Environment").look
			Lighting.Brightness = look.brightnessDay
				- nightFactor * look.brightnessNightDrop
				- weather.rain * 0.2
			Lighting.Ambient = rgb(look.ambientDay):Lerp(rgb(look.ambientNight), nightFactor)
			Lighting.OutdoorAmbient = rgb(look.outdoorDay):Lerp(rgb(look.outdoorNight), nightFactor)
			-- E59: a red night: red air and red shadows (a horror place below keeps its own dark)
			local moon = Config.get("BloodMoon").sky
			local red = Workspace:GetAttribute("BloodMoon") == true and nightFactor > 0.2
			redNight = math.clamp(redNight + (if red then moon.fade else -moon.fade), 0, 1)
			if redNight > 0 then
				atmosphere.Color = atmosphere.Color:Lerp(rgb(moon.air), redNight)
				atmosphere.Density += (moon.density - atmosphere.Density) * redNight
				atmosphere.Haze += (moon.haze - atmosphere.Haze) * redNight
				Lighting.Brightness += moon.light * redNight
				Lighting.Ambient = Lighting.Ambient:Lerp(rgb(moon.ambient), redNight)
				Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(rgb(moon.ambient), redNight)
			end
			-- E48: a horror place is nearly black, thick with mist, tinted by its own light; your lamp matters
			local horrorId = player:GetAttribute("HorrorSite")
			-- no sky light down there
			Lighting.EnvironmentDiffuseScale = if horrorId then 0 else look.environmentDiffuse
			Lighting.EnvironmentSpecularScale = if horrorId then 0 else look.environmentSpecular
			if type(horrorId) == "string" then
				local h = Config.get("Horror")
				local light = glowOf(horrorId)
				atmosphere.Density, atmosphere.Haze = h.air.density, h.air.haze
				atmosphere.Color = Color3.new(0, 0, 0):Lerp(light, h.air.mist)
				Lighting.Brightness = h.air.brightness
				Lighting.Ambient = Color3.new(0, 0, 0):Lerp(
					light,
					-- pale places (ice, mirrors) would glow: the brighter the light colour, the less of it
					h.air.ambient * math.min(1, h.air.even / ((light.R + light.G + light.B) / 3))
				)
				Lighting.OutdoorAmbient = Lighting.Ambient
			end
			-- H2: a chapter's level has its own air and night (Config/Chapters.look)
			local story = storyLook()
			if story then
				Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale =
					story.diffuse, story.specular
				atmosphere.Density, atmosphere.Haze, atmosphere.Color =
					story.density, story.haze, rgb(story.fog)
				Lighting.Brightness = story.brightness
				Lighting.Ambient, Lighting.OutdoorAmbient = rgb(story.ambient), rgb(story.outdoor)
			end
			Lighting.EnvironmentSpecularScale *= player:GetAttribute("Reflections") or 1 -- H6 graphics preset
			-- region grade: cross-fade towards the zone's tint/saturation so borders don't pop
			local zcfg = zoneId and zoneId ~= "" and Config.get("Zones")[zoneId] or nil
			local zt = zcfg and zcfg.tint
			local goal = zt and Color3.fromRGB(zt[1], zt[2], zt[3]) or Color3.new(1, 1, 1)
			tint = tint:Lerp(goal, 0.15)
			satShift += ((zcfg and zcfg.saturation or 0) - satShift) * 0.15
			cc.TintColor = if horrorId then tint else tint:Lerp(rgb(moon.tint), redNight)
			cc.Saturation = -0.1 - weather.rain * 0.08 + satShift
			local snowing = zcfg ~= nil and zcfg.lighting == "snow"
			if snowing or snowEmitter then
				local e = snowPart()
				local cam = Workspace.CurrentCamera
				local vol = e.Parent :: BasePart
				if cam then
					vol.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 28, 0))
				end
				e.Rate = snowing and (Workspace:GetAttribute("Blizzard") and 900 or 260) or 0
			end
			cc.Contrast = 0.08 + nightFactor * 0.08
			if story then
				cc.TintColor, cc.Saturation, cc.Contrast = rgb(story.tint), story.saturation, story.contrast
			end
			local nowNight = nightFactor > 0.5
			if nowNight ~= isNightLit then
				isNightLit = nowNight
				applyNightLights(nowNight)
			end
			-- flicker: only tagged lights near the camera, at ~4 Hz
			flickerTick += 1
			local cam = Workspace.CurrentCamera
			if cam then
				for _, p in CollectionService:GetTagged("FlickerLight") do
					if p:IsA("BasePart") and (p.Position - cam.CFrame.Position).Magnitude < 90 then
						local l = p:FindFirstChildOfClass("PointLight")
						if l then
							l.Enabled = math.random() > 0.18
						end
					end
				end
			end
			task.wait(0.25)
		end
	end)
end

return C
