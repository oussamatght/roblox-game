--!strict
-- Phase E48: what a player sees and hears inside a horror place (the server marks who is inside with the attribute
-- "HorrorSite"; Config/Horror, Config/Audio.horror). Presentation only:
--   * music: dread while exploring, chase while the place hunts, ritual while its boss lives (attribute HorrorMusic,
--     read by MusicController), plus the place's own sound loop
--   * a heartbeat that quickens near the boss, whispers from behind, a shadow at the edge of sight that is gone when
--     you look at it, lamps dying after a seal breaks, a red pulse and shaking while the place collapses
-- The Settings > flashes slider (FlashIntensity) scales every darkening / red pulse; 0 turns them off.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Horror = require(Shared.Logic.Horror)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Mix = require(Shared.Audio.Mix)
local Theme = require(Shared.UI.Theme)

local HC = {}
HC.Deps = { "CameraController", "HUDController" }

local me = Players.LocalPlayer
local rng = Random.new()
local camera, hud: any
local site: any = nil
local loop: AudioPlayer? = nil
local heart: AudioPlayer? = nil
local fearCC: ColorCorrectionEffect? = nil
local chasing = false
local shakingUntil = 0
local nextScare, lastSting = 0, 0

function HC:Init(all)
	camera, hud = all.CameraController, all.HUDController
end

local function sounds(): any
	return Config.get("Audio").horror
end

local function flash(): number
	local v = me:GetAttribute("FlashIntensity")
	return if type(v) == "number" then v else 1
end

local function rootOf(): BasePart?
	local c = me.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function cc(): ColorCorrectionEffect
	local e = fearCC
	if not e then
		e = Instance.new("ColorCorrectionEffect")
		e.Name = "Fear"
		e.Parent = Lighting
		fearCC = e
	end
	return e :: ColorCorrectionEffect
end

local function pulse(to: { [string]: any }, inTime: number, hold: number, outTime: number)
	local e = cc()
	TweenService:Create(e, TweenInfo.new(inTime), to):Play()
	task.delay(inTime + hold, function()
		TweenService:Create(
			e,
			TweenInfo.new(outTime),
			{ Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
		):Play()
	end)
end

local function sting(volume: number)
	if os.clock() - lastSting >= Config.get("Horror").scare.stinger then
		lastSting = os.clock()
		Mix.play(sounds().stinger, nil, volume)
	end
end

-- big title when you go in, and orders while fleeing
local function title(text: string, color: Color3, seconds: number)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "HorrorTitle", false, 12, true
	local t = Instance.new("TextLabel")
	t.AnchorPoint, t.Position, t.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.34), UDim2.fromScale(0.8, 0.1)
	t.BackgroundTransparency, t.Text, t.TextColor3 = 1, text, color
	t.Font, t.TextScaled, t.TextTransparency, t.TextStrokeTransparency = Theme.font(true), true, 1, 1
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 58
	cap.Parent = t
	t.Parent = gui
	gui.Parent = me:WaitForChild("PlayerGui")
	TweenService:Create(t, TweenInfo.new(0.9), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	task.delay(seconds, function()
		TweenService:Create(t, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
		task.wait(1.3)
		gui:Destroy()
	end)
end

-- a dark figure far away in your view: it fades the moment you turn to it or after a second
local function shadow()
	local root, cam = rootOf(), Workspace.CurrentCamera
	if not root or not cam then
		return
	end
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local dir = (cam.CFrame * CFrame.Angles(0, math.rad(side * rng:NextNumber(24, 38)), 0)).LookVector
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { me.Character :: Instance }
	local hit = Workspace:Raycast(root.Position, dir * 60, params)
	local d = if hit then hit.Distance - 3 else 55
	if d < 18 then
		return
	end
	local floor = Workspace:Raycast(root.Position + dir * d, Vector3.new(0, -14, 0), params)
	if not floor then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Shadow"
	local base =
		CFrame.lookAt(floor.Position, Vector3.new(root.Position.X, floor.Position.Y, root.Position.Z))
	local function part(size: Vector3, at: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame, p.Color, p.Material = size, base * CFrame.new(at), color, mat
		if shape then
			p.Shape = shape
		end
		p.Parent = m
	end
	local black = Color3.new(0, 0, 0)
	part(Vector3.new(1.9, 5.4, 1), Vector3.new(0, 3.4, 0), black, Enum.Material.SmoothPlastic)
	part(
		Vector3.new(1.3, 1.5, 1.3),
		Vector3.new(0, 6.8, 0),
		black,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	for _, x in { -0.28, 0.28 } do
		part(
			Vector3.new(0.18, 0.18, 0.18),
			Vector3.new(x, 6.9, -0.62),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end
	m.Parent = Workspace
	local born = os.clock()
	while os.clock() - born < 1.3 do
		local to = (base.Position + Vector3.new(0, 4, 0) - cam.CFrame.Position).Unit
		if os.clock() - born > 0.25 and cam.CFrame.LookVector:Dot(to) > 0.985 then
			break
		end
		task.wait()
	end
	m:Destroy()
	Mix.play(sounds().whispers[1], base.Position, 0.5, 1, "world")
end

local function whisper()
	local root = rootOf()
	if root then
		local list = sounds().whispers
		-- just behind an ear
		local at = root.CFrame * CFrame.new(rng:NextNumber(-3, 3), 1.5, 5)
		Mix.play(list[rng:NextInteger(1, #list)], at.Position, 0.55, rng:NextNumber(0.85, 1.05), "world")
	end
end

local function leave()
	site, chasing = nil, false
	me:SetAttribute("HorrorMusic", nil)
	for _, p in { loop, heart } do
		if p then
			p:Destroy()
		end
	end
	loop, heart = nil, nil
	pulse({ Brightness = 0 }, 0.1, 0, 0.5)
end

local function enter(id: string)
	for _, s in Config.get("Horror").sites do
		if Horror.siteId(s.world) == id then
			site = s
		end
	end
	if not site then
		return
	end
	chasing = false
	nextScare = os.clock() + 9
	local l = Mix.player(sounds().ambient[site.ambient], { bus = "ambience", looping = true })
	if l then
		l.Volume = 0.6
		l:Play()
	end
	loop = l
	local h = Mix.player(sounds().heartbeat, { bus = "ambience", looping = true })
	if h then
		h.Volume = 0
		h:Play()
	end
	heart = h
end

-- how close the place's boss (or any fiend that hunts) is: 0 far .. 1 on top of you
local function danger(): (number, boolean)
	local root, folder = rootOf(), Workspace:FindFirstChild("Zombies")
	local best, boss = 0, false
	if root and folder and site then
		for _, m in folder:GetChildren() do
			local pp = m:IsA("Model") and m.PrimaryPart
			if pp then
				local kind = m:GetAttribute("ZombieType")
				local isBoss = kind == site.boss
				local d = (pp.Position - root.Position).Magnitude
				if isBoss and m:GetAttribute("State") ~= "Dead" then
					boss = true
					best = math.max(best, 1 - d / 110)
				elseif m:GetAttribute("State") == "Chase" then
					best = math.max(best, (1 - d / 60) * 0.7)
				end
			end
		end
	end
	return math.clamp(best, 0, 1), boss
end

function HC:Start()
	Net.on("HorrorFx", function(kind: string, a: any, b: any)
		local s = sounds()
		if kind == "enter" then
			title(Loc.t("hr." .. tostring(a)), Color3.fromRGB(230, 60, 50), 3)
			sting(0.8)
		elseif kind == "relic" then
			Mix.play(s.hit, nil, 0.5)
			whisper()
		elseif kind == "seal" then
			Mix.play(s.seal, a, 1, 0.8, "world")
			camera.addShake(0.5)
		elseif kind == "dark" then
			local f = flash()
			if f > 0 then
				pulse({ Brightness = -0.35 * f, Contrast = 0.2 * f }, 0.15, (a or 3) * 0.7, 1.2)
			end
			Mix.play(s.groan, nil, 0.7)
		elseif kind == "boss" then
			Mix.play(s.roar, b, 1, 0.75, "explosion")
			camera.addShake(1)
			local f = flash()
			pulse(
				{ TintColor = Color3.new(1, 1 - 0.45 * f, 1 - 0.45 * f), Contrast = 0.25 * f },
				0.2,
				0.5,
				1.6
			)
		elseif kind == "slain" then
			Mix.play(s.scream, a, 1, 0.7, "explosion")
			camera.addShake(0.9)
		elseif kind == "escape" then
			chasing = true
			shakingUntil = os.clock() + 6
			Mix.play(s.collapse, nil, 0.9)
			title(Loc.t("hr.run"), Color3.fromRGB(255, 70, 40), 3.5)
			hud.toast(Loc.t("hr.runHint", { s = b or 60 }), Theme.Color.Red)
		elseif kind == "collapse" then
			shakingUntil = os.clock() + 600
			Mix.play(s.rocks, nil, 1)
			title(Loc.t("hr.collapse"), Color3.fromRGB(255, 70, 40), 3)
		elseif kind == "out" then
			shakingUntil = 0
			chasing = false
		end
	end)
	me:GetAttributeChangedSignal("HorrorSite"):Connect(function()
		local id = me:GetAttribute("HorrorSite")
		leave()
		if type(id) == "string" then
			enter(id)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local s = site
			if not s then
				continue
			end
			local near, boss = danger()
			local want = Horror.music(s, boss, chasing)
			if me:GetAttribute("HorrorMusic") ~= want then
				me:SetAttribute("HorrorMusic", want)
			end
			local h = heart
			if h then
				h.Volume += (near * 0.9 - h.Volume) * 0.3
				h.PlaybackSpeed = 0.85 + near * 0.55
			end
			local now = os.clock()
			if now < shakingUntil then
				camera.addShake(0.18)
				if shakingUntil - now > 60 and flash() > 0 and rng:NextNumber() < 0.2 then
					pulse({ TintColor = Color3.new(1, 1 - 0.4 * flash(), 1 - 0.4 * flash()) }, 0.2, 0.1, 0.5)
				end
			end
			if now >= nextScare and not boss and not chasing then
				local sc = Config.get("Horror").scare
				nextScare = now + rng:NextNumber(sc.min, sc.max)
				local roll = rng:NextNumber()
				if roll < 0.45 then
					whisper()
				elseif roll < 0.75 then
					task.spawn(shadow)
				elseif roll < 0.9 then
					Mix.play(sounds().groan, nil, 0.45, rng:NextNumber(0.8, 1))
				else
					Mix.play(sounds().growl, nil, 0.35, 0.7)
				end
			end
		end
	end)
end

return HC
