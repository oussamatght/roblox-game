--!strict
-- Phase E25 easter eggs (Config/Secrets): small procedural curiosities hidden beside points of interest. A player who
-- finds one (prompt, server-checked range) gets the reward once; the client is told the spot (purple sky beam). Finding
-- all of them pays the collector's reward. Nothing appears on the map before discovery.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Pois = require(Shared.Logic.Pois)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Secret")
local Secret = {}
Secret.Deps = { "DataService", "EconomyService", "ProgressionService", "CinematicService" }

local data, economy, progression, cine: any
local spots: { [string]: Vector3 } = {}

function Secret:Init(all)
	data, economy, progression = all.DataService, all.EconomyService, all.ProgressionService
	cine = all.CinematicService
end

local function cfg(): any
	return Config.get("Secrets")
end

local function folder(): Folder
	local f = Workspace:FindFirstChild("Secrets") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "Secrets"
		f.Parent = Workspace
	end
	return f :: Folder
end

-- the floor under a spot: start just above the point's own height so a secret beside a building lands on the ground
-- or a ground floor, not on the roof
local function ground(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder() }
	local zf = Workspace:FindFirstChild("Zombies")
	if zf then
		table.insert(skip, zf)
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(pos + Vector3.new(0, cfg().castHeight, 0), Vector3.new(0, -60, 0), params)
	if hit and not hit.Instance.CanCollide then
		log:warn(
			"secret near %s sits on %s, which cannot be stood on",
			tostring(pos),
			hit.Instance:GetFullName()
		)
	end
	return if hit then hit.Position else pos
end

-- procedural shapes, ~2-6 parts, about knee height
local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, true
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function build(s: any, base: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Secret_" .. s.id
	local c = Color3.fromRGB(s.color[1], s.color[2], s.color[3])
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.45)
	local ball = Enum.PartType.Ball
	local main: Part
	if s.shape == "duck" then
		main = part(m, Vector3.new(1.4, 1.1, 1.8), base * CFrame.new(0, 0.55, 0), c, ball)
		part(m, Vector3.one * 0.9, base * CFrame.new(0, 1.3, -0.6), c, ball)
		part(m, Vector3.new(0.5, 0.15, 0.4), base * CFrame.new(0, 1.25, -1.1), Color3.fromRGB(255, 140, 30))
	elseif s.shape == "gnome" then
		main = part(m, Vector3.new(1, 1.2, 1), base * CFrame.new(0, 0.6, 0), dark)
		part(m, Vector3.one * 0.8, base * CFrame.new(0, 1.55, 0), Color3.fromRGB(235, 190, 160), ball)
		part(
			m,
			Vector3.new(0.9, 1.1, 0.9),
			base * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, math.rad(45), 0),
			c
		)
	elseif s.shape == "statue" then
		main = part(m, Vector3.new(1, 1.4, 1), base * CFrame.new(0, 0.7, 0), c)
		part(m, Vector3.one * 0.9, base * CFrame.new(0, 1.8, 0), c, ball)
		part(m, Vector3.new(1.4, 0.3, 1.4), base * CFrame.new(0, 0.15, 0), dark)
	elseif s.shape == "bottle" then
		main = part(m, Vector3.new(0.7, 1.4, 0.7), base * CFrame.new(0, 0.7, 0), c, Enum.PartType.Cylinder)
		main.CFrame = base * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90))
		main.Transparency = 0.3
		part(
			m,
			Vector3.new(0.6, 0.25, 0.25),
			base * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			dark,
			Enum.PartType.Cylinder
		)
	elseif s.shape == "card" then
		main = part(
			m,
			Vector3.new(1.1, 0.12, 1.5),
			base * CFrame.new(0, 0.6, 0) * CFrame.Angles(math.rad(-20), 0, 0),
			c
		)
		part(m, Vector3.new(1.4, 0.5, 1.4), base * CFrame.new(0, 0.25, 0), dark)
	elseif s.shape == "crown" then
		main = part(m, Vector3.new(1.4, 0.5, 1.4), base * CFrame.new(0, 0.5, 0), c)
		for i = 0, 3 do
			local a = i * math.pi / 2
			part(
				m,
				Vector3.new(0.3, 0.5, 0.3),
				base * CFrame.new(math.cos(a) * 0.55, 0.95, math.sin(a) * 0.55),
				c
			)
		end
	elseif s.shape == "plane" then
		main = part(m, Vector3.new(0.3, 0.2, 1.8), base * CFrame.new(0, 0.8, 0), c)
		part(m, Vector3.new(1.8, 0.05, 0.9), base * CFrame.new(0, 0.85, 0.1), c)
	elseif s.shape == "skull" then
		main = part(m, Vector3.one * 1.1, base * CFrame.new(0, 0.6, 0), c, ball)
		part(m, Vector3.new(0.9, 0.4, 0.8), base * CFrame.new(0, 0.2, -0.2), c)
		part(m, Vector3.new(0.6, 0.3, 0.1), base * CFrame.new(0, 0.7, -0.55), dark)
	elseif s.shape == "wheel" then
		main = part(m, Vector3.new(0.3, 1.8, 1.8), base * CFrame.new(0, 1, 0), c, Enum.PartType.Cylinder)
		part(m, Vector3.new(1.2, 0.2, 1.2), base * CFrame.new(0, 0.1, 0), dark)
	else
		main = part(m, Vector3.one * 1.1, base * CFrame.new(0, 0.55, 0), c)
	end
	m.PrimaryPart = main
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = c, cfg().glow, 1
	light.Parent = main
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = c
	sparkle.Parent = main
	m.Parent = folder()
	return m
end

local function profileSecrets(p: Player): { [string]: boolean }?
	local prof = data.get(p)
	if not prof then
		return nil
	end
	prof.story.secrets = prof.story.secrets or {}
	return prof.story.secrets
end

-- what this player has found, with the spots (client beams)
function Secret.found(p: Player): { [string]: Vector3 }
	local out = {}
	local mine = profileSecrets(p) or {}
	for id in mine do
		if spots[id] then
			out[id] = spots[id]
		end
	end
	return out
end

function Secret.collect(p: Player, id: string): boolean
	local s
	for _, x in cfg().list do
		if x.id == id then
			s = x
		end
	end
	local mine = profileSecrets(p)
	if not s or not mine or mine[id] then
		return false
	end
	mine[id] = true
	local r = cfg().reward
	economy.add(p, "credits", r.credits, "secret")
	progression.addXp(p, r.xp, "secret")
	local n, total = 0, #cfg().list
	for _ in mine do
		n += 1
	end
	Net.fire(p, "Notify", "secret.found", { name = "secret." .. id, n = n, total = total })
	Net.fire(p, "Notify", "secret." .. id .. ".d")
	Net.fire(p, "SecretFound", id, spots[id])
	Net.fireAll("EcoFx", "burst", spots[id], 4)
	-- E30a: every egg plays its own short film; the last egg (the crown) plays the finale (Config/Story.eggFilms)
	local films = Config.get("Story").eggFilms
	local film = if id == films.final then films.finale else "egg_" .. id
	if spots[id] and Config.get("Story").cutscenes[film] then
		cine.play(p, film, spots[id], nil, 1, {})
	end
	if n >= total then
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			cine.play(p, films.all, root.Position, nil, 1, {}) -- queued after the egg's film
		end
		local bonus = cfg().allReward
		economy.add(p, "tokens", bonus.tokens, "secrets")
		economy.add(p, "credits", bonus.credits, "secrets")
		Net.fire(p, "Notify", "secret.all")
	end
	log:info("%s found %s (%d/%d)", p.Name, id, n, total)
	return true
end

-- E43: secret ways into the underground (Config/Underworld entrances with secret = true). The first use is a find:
-- saved (profile.story.passages), a small reward and a notice. Returns true the first time.
function Secret.passage(p: Player, id: string): boolean
	local prof = data.get(p)
	if not prof then
		return false
	end
	prof.story.passages = prof.story.passages or {}
	if prof.story.passages[id] then
		return false
	end
	prof.story.passages[id] = true
	local r = Config.get("Underworld").passageReward
	economy.add(p, "credits", r.credits, "passage")
	progression.addXp(p, r.xp, "secret")
	local n = 0
	for _ in prof.story.passages do
		n += 1
	end
	local total = 0
	for _, region in Config.get("Underworld").regions do
		for _, e in region.entrances do
			if e.secret then
				total += 1
			end
		end
	end
	Net.fire(p, "Notify", "uw.secretFound", { n = n, total = total })
	log:info("%s found passage %s", p.Name, id)
	return true
end

function Secret:Start()
	for _, s in cfg().list do
		local at = Pois.get(s.poi)
		if at then
			local pos = ground(at + Vector3.new(s.offset[1], s.offset[2], s.offset[3]))
			local m = build(s, CFrame.new(pos) * CFrame.Angles(0, math.rad((#s.id * 37) % 360), 0))
			spots[s.id] = pos
			local main = m.PrimaryPart :: BasePart
			main:SetAttribute("LocKey", "secret.prompt")
			main:SetAttribute("ActionKey", "secret.inspect")
			local pp = Instance.new("ProximityPrompt")
			pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.4, cfg().promptRange, false
			pp.Parent = main
			pp.Triggered:Connect(function(p: Player)
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - pos).Magnitude <= cfg().promptRange + 4 then
					Secret.collect(p, s.id)
				end
			end)
		else
			log:warn("secret %s: no point of interest %s", s.id, s.poi)
		end
	end
	Net.on("SecretList", function(p: Player)
		return Secret.found(p)
	end)
end

return Secret
