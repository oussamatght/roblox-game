--!strict
-- Phase H2: what a story chapter looks and sounds like on this screen (ChapterService runs it).
--   * doors swing or roll (LevelDoor: attribute Open), lamps flicker, die and come back (LevelLamp: Group, Flicker,
--     Full), the red alarm turns, unpowered neon tubes are dark
--   * the phone rings, footsteps and groans answer from empty rooms, music follows the danger (attribute HorrorMusic)
--   * one quiet line with the goal and the way; papers, keypad and the choice open as screens
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Logic = require(Shared.Logic.Chapter)
local Mix = require(Shared.Audio.Mix)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local CC = {}
CC.Deps = { "CameraController", "HUDController", "UIController", "AudioController", "RadioController" }

local me = Players.LocalPlayer
local rng = Random.new()
local camera, hud, ui, audio, radio: any
local conns: { RBXScriptConnection } = {}
local ARROWS = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }

local DRIP = Color3.fromRGB(176, 230, 110) -- what runs through the hoses of the night ward

local state: any = nil -- the last ChapterState
local alarmUntil = 0
local endsAt: number? = nil
local shockUntil = 0
local loops: { AudioPlayer } = {}
local nextScare = 0

type Lamp = {
	part: BasePart,
	light: Light,
	group: string,
	flicker: number,
	full: number,
	tube: BasePart?,
	tubeColor: Color3,
	now: number,
	seed: number,
	yaw: number,
}
local lamps: { [Instance]: Lamp } = {}

function CC:Init(all)
	camera, hud, ui, audio = all.CameraController, all.HUDController, all.UIController, all.AudioController
	radio = all.RadioController
end

local function rootOf(): BasePart?
	local c = me.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function horror(): any
	return Config.get("Audio").horror
end

local function flash(): number
	local v = me:GetAttribute("FlashIntensity")
	return if type(v) == "number" then v else 1
end

function CC.state(): any
	return state
end

-- doors ---------------------------------------------------------------------------------------------------------------
local function moveDoor(m: Instance, now: boolean?)
	local open = m:GetAttribute("Open") == true
	for _, leaf in m:GetChildren() do
		if leaf.Name ~= "Leaf" or not leaf:IsA("Model") then
			continue
		end
		local rest = leaf:GetAttribute("Rest")
		if typeof(rest) ~= "CFrame" then
			continue
		end
		local side = leaf:GetAttribute("Side")
		local goal: CFrame = rest
		if open then
			if side == "up" then
				goal = rest * CFrame.new(0, 7.6, 0)
			else
				goal = rest * CFrame.Angles(0, math.rad(if side == "left" then 96 else -96), 0)
			end
		end
		if now then
			leaf:PivotTo(goal)
			continue
		end
		local v = Instance.new("CFrameValue")
		v.Value = leaf:GetPivot()
		local c = v.Changed:Connect(function(cf)
			leaf:PivotTo(cf)
		end)
		local info = if side == "up"
			then TweenInfo.new(1.7, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			else TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0)
		local t = TweenService:Create(v, info, { Value = goal })
		t.Completed:Connect(function()
			c:Disconnect()
			v:Destroy()
		end)
		t:Play()
	end
end

local function addDoor(m: Instance)
	task.spawn(function()
		local solid = m:WaitForChild("Solid", 20)
		if not solid or not solid:IsA("BasePart") then
			return
		end
		task.wait(0.2)
		moveDoor(m, true)
		m:GetAttributeChangedSignal("Open"):Connect(function()
			moveDoor(m)
			local gate = false
			for _, l in m:GetChildren() do
				gate = gate or l:GetAttribute("Side") == "up"
			end
			local world = Config.get("Audio").world
			local at = solid.Position
			if gate then
				Mix.play(horror().groan, at, 0.7, 1.3, "world")
				camera.addShake(0.12)
			else
				Mix.play(
					if m:GetAttribute("Open") then world.doorOpen else world.doorClose,
					at,
					0.9,
					rng:NextNumber(0.86, 1),
					"world"
				)
			end
		end)
	end)
end

-- lamps -----------------------------------------------------------------------------------------------------------------
local function addLamp(p: Instance)
	task.spawn(function()
		local light = p:WaitForChild("PointLight", 1) or p:FindFirstChildWhichIsA("Light")
		if not light or not p:IsA("BasePart") then
			return
		end
		-- H6: small lamps never throw shadows; of the others GraphicsController keeps the closest ones
		if light:IsA("Light") then
			light.Shadows = ((light :: any).Range :: number) >= 20
		end
		lamps[p] = {
			part = p,
			light = light :: any,
			group = p:GetAttribute("Group") :: string,
			flicker = (p:GetAttribute("Flicker") :: number?) or 0,
			full = p:GetAttribute("Full") :: number,
			tube = nil,
			tubeColor = Color3.new(1, 1, 1),
			now = 0,
			seed = rng:NextNumber(0, 1000),
			yaw = 0,
		}
	end)
end

-- the neon tube that belongs to a lamp: the closest one under the ceiling
local function findTube(l: Lamp)
	local params = OverlapParams.new()
	params.MaxParts = 60
	local best, bestD = nil, 7
	for _, p in Workspace:GetPartBoundsInRadius(l.part.Position, 7, params) do
		if p.Material == Enum.Material.Neon and p.Transparency < 1 then
			local d = (p.Position - l.part.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	l.tube = best
end

local function lampStep(dt: number)
	local power = state ~= nil and state.flags.power == true
	local alarm = os.clock() < alarmUntil
	local t = os.clock()
	local cam = Workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	for _, l in lamps do
		if not l.part.Parent then
			lamps[l.part] = nil
			continue
		end
		local far = (l.part.Position - eye).Magnitude
		if far > 150 then
			if l.light.Enabled then
				l.light.Enabled = false
			end
			continue
		end
		local on = if l.group == "red" then alarm elseif l.group == "grid" then power else true
		local want = if on then 1 else 0
		if on and l.group ~= "red" then
			if l.flicker == 1 then
				-- mostly steady, short drops
				if math.noise(t * 7, l.seed) > 0.33 then
					want = 0.25
				end
			elseif l.flicker == 2 then
				-- dying: long dark gaps
				local n = math.noise(t * 0.9, l.seed)
				want = if n > 0.1 then (if math.noise(t * 14, l.seed) > 0 then 0.9 else 0.1) else 0.55
			end
			if t < shockUntil then
				want = if math.noise(t * 22, l.seed) > 0 then 1.3 else 0
			end
		elseif on then
			want = 0.35 + 0.65 * math.max(0, math.sin(t * 4.2 + l.seed))
		end
		l.now += (want - l.now) * math.min(1, dt * 22)
		local b = l.full * l.now
		local show = b > 0.02
		if l.light.Enabled ~= show then
			l.light.Enabled = show
		end
		if show then
			l.light.Brightness = b
		end
		if far < 90 and not l.tube and l.group ~= "red" then
			findTube(l)
			if l.tube then
				l.tubeColor = (l.tube :: BasePart).Color
			end
		end
		local tube = l.tube
		if tube then
			local lit = l.now > 0.12
			local mat = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if tube.Material ~= mat then
				tube.Material = mat
				tube.Color = if lit then l.tubeColor else l.tubeColor:Lerp(Color3.new(0, 0, 0), 0.72)
			end
		end
	end
end

-- sound -----------------------------------------------------------------------------------------------------------------
local function stopLoops()
	for _, p in loops do
		p:Destroy()
	end
	table.clear(loops)
end

local function loop(id: string, volume: number, parent: Instance?): AudioPlayer?
	local p = Mix.player(id, { bus = "ambience", looping = true, parent = parent, kind = "world" })
	if p then
		p.Volume = volume
		p:Play()
		table.insert(loops, p)
	end
	return p
end

local function ring()
	-- the only phone in town that still works, until somebody picks it up
	while state do
		local at = state.at
		if state.goal == "phone" and typeof(at) == "Vector3" and not me:GetAttribute("FilmMusic") then
			for _ = 1, 2 do
				for i = 1, 9 do
					Mix.play(Config.get("Audio").ui.click, at, 0.9, 2.6 + (i % 2) * 0.35, "world")
					task.wait(0.045)
				end
				task.wait(0.22)
			end
		end
		task.wait(2.4)
	end
end

local function music(): string?
	if not state then
		return nil
	end
	if state.escape or endsAt then
		return "ChaseB"
	end
	local root, zombies = rootOf(), Workspace:FindFirstChild("Zombies")
	local near = false
	if root and zombies then
		for _, z in zombies:GetChildren() do
			local pp = z:IsA("Model") and z.PrimaryPart
			if pp and (pp.Position - root.Position).Magnitude < 90 then
				if z:GetAttribute("Boss") and z:GetAttribute("State") ~= "Dead" then
					return "Boss"
				end
				near = near or z:GetAttribute("State") == "Chase"
			end
		end
	end
	if near then
		return "Tension"
	end
	local def = Logic.byId(Config.get("Chapters"), state.id)
	return def and (if state.flags.power then def.music.later else def.music.calm)
end

-- something moves where nobody is
local function scare()
	local root = rootOf()
	if not root or os.clock() < nextScare or endsAt or me:GetAttribute("FilmMusic") then
		return
	end
	nextScare = os.clock() + rng:NextNumber(16, 38)
	local h = horror()
	local side = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		* Vector3.new(0, 0, -rng:NextNumber(24, 46))
	local at = root.Position + side + Vector3.new(0, rng:NextInteger(-1, 1) * 8, 0)
	local pick = rng:NextInteger(1, 5)
	if pick == 1 then
		Mix.play(h.groan, at, 0.5, rng:NextNumber(0.8, 1.2), "world")
	elseif pick == 2 then
		for i = 1, rng:NextInteger(3, 6) do
			task.delay(i * 0.42, function()
				Mix.play(Config.get("Audio").footsteps.hard, at, 0.9, 0.7, "world")
			end)
		end
	elseif pick == 3 then
		Mix.play(
			h.whispers[rng:NextInteger(1, #h.whispers)],
			(root.CFrame * CFrame.new(rng:NextNumber(-3, 3), 1, 6)).Position,
			0.4,
			0.9,
			"world"
		)
	elseif pick == 4 then
		Mix.play(Config.get("Audio").world.doorClose, at, 0.8, 0.75, "world")
	else
		Mix.play(Config.get("Audio").world.lightBuzz, root.Position + Vector3.new(0, 8, 0), 0.8, 1, "world")
		shockUntil = os.clock() + 0.5
	end
end

-- looks -----------------------------------------------------------------------------------------------------------------
local function sparks(at: Vector3, n: number, color: Color3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size, p.Position = Vector3.one * 0.2, at
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(0.25, 0.7), NumberRange.new(10, 26)
	e.SpreadAngle, e.Acceleration = Vector2.new(180, 180), Vector3.new(0, -50, 0)
	e.Size = NumberSequence.new(0.16, 0)
	e.Color, e.LightEmission = ColorSequence.new(color), 1
	e.Parent = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = color, 14, 2.4
	l.Parent = p
	p.Parent = Workspace
	e:Emit(n)
	TweenService:Create(l, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	task.delay(1, function()
		p:Destroy()
	end)
end

-- the horn somebody sings through; ends when `song` moves on
local song = 0
local function singing(at: Vector3, mine: number)
	local amber = Color3.fromRGB(255, 160, 80)
	local top = at + Vector3.new(0, 6.5, 0)
	local lamp = Instance.new("Part")
	lamp.Name, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch =
		"HornLight", true, false, false, false
	lamp.Shape, lamp.Size, lamp.Material, lamp.Color =
		Enum.PartType.Ball, Vector3.one * 1.1, Enum.Material.Neon, amber
	lamp.Position = top + Vector3.new(0, 1.8, 0)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = amber, 46, 3, false
	l.Parent = lamp
	lamp.Parent = Workspace
	local voices = horror().whispers
	local n = 0
	while song == mine and state do
		n += 1
		if n % 3 == 1 then
			Mix.play(voices[rng:NextInteger(1, #voices)], top, 1, 0.75, "explosion")
		end
		local wave = Instance.new("Part")
		wave.Anchored, wave.CanCollide, wave.CanQuery, wave.CanTouch, wave.CastShadow =
			true, false, false, false, false
		wave.Shape, wave.Material, wave.Color = Enum.PartType.Ball, Enum.Material.ForceField, amber
		wave.Size, wave.Position, wave.Transparency = Vector3.one * 2, top, 0.2
		wave.Parent = Workspace
		TweenService:Create(wave, TweenInfo.new(1.3), { Size = Vector3.one * 26, Transparency = 1 }):Play()
		task.delay(1.4, function()
			wave:Destroy()
		end)
		l.Brightness = 3.4
		TweenService:Create(l, TweenInfo.new(0.7), { Brightness = 1.6 }):Play()
		task.wait(0.8)
	end
	lamp:Destroy()
end

-- current runs over the wet floor
local function arcs(centre: Vector3, radius: number, seconds: number)
	local till = os.clock() + seconds
	local blue = Color3.fromRGB(160, 205, 255)
	while os.clock() < till do
		local a = rng:NextNumber(0, math.pi * 2)
		local from = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0, radius)
		for _ = 1, 4 do
			local to = from
				+ Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-0.1, 0.7), rng:NextNumber(-4, 4))
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material, p.Color = Enum.Material.Neon, blue
			p.Size = Vector3.new(0.12, 0.12, (to - from).Magnitude)
			p.CFrame = CFrame.lookAt((from + to) / 2, to)
			p.Parent = Workspace
			task.delay(0.09, function()
				p:Destroy()
			end)
			from = to
		end
		sparks(from, 5, blue)
		task.wait(0.07)
	end
end

local function title(text: string, small: string)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "ChapterTitle", false, 12, true
	for i, s in { text, small } do
		local t = C.label(gui, s, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.3 + (i - 1) * 0.085),
			Size = UDim2.fromScale(0.8, if i == 1 then 0.09 else 0.045),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextScaled = true,
			Font = Theme.font(i == 1),
			TextTransparency = 1,
			TextColor3 = if i == 1 then Color3.fromRGB(232, 226, 214) else Theme.Color.TextDim,
		})
		TweenService:Create(t, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		task.delay(4.5, function()
			TweenService:Create(t, TweenInfo.new(1.4), { TextTransparency = 1 }):Play()
		end)
	end
	gui.Parent = me:WaitForChild("PlayerGui")
	task.delay(6.2, function()
		gui:Destroy()
	end)
end

-- a black sheet while the level is being built and streamed in
-- H9: the people of the story breathe, shift their weight and turn a little towards you. Their bodies stand still on
-- the server; this moves only what is on this screen.
local person: { body: Model, rest: CFrame, turn: number }? = nil
local function idle(dt: number)
	local site = if state then state.folder :: Instance? else nil
	local things = site and site:FindFirstChild("Things")
	local body: Model? = nil
	for _, d in if things then things:GetChildren() else {} do
		if d.Name == "Ines" and d:IsA("Model") then
			body = d
		end
	end
	if not body then
		person = nil
		return
	end
	if not person or person.body ~= body then
		person = { body = body, rest = body:GetPivot(), turn = 0 }
	end
	local p = person :: { body: Model, rest: CFrame, turn: number }
	local cfg, root = Config.get("Chapters").idle, rootOf()
	local to = if root then p.rest:PointToObjectSpace(root.Position) else Vector3.zero
	if to.Magnitude > cfg.range then
		return
	end
	local want = if root and to.Magnitude > 0.5
		then math.clamp(math.atan2(-to.X, -to.Z), -math.rad(cfg.turn), math.rad(cfg.turn))
		else 0
	p.turn += (want - p.turn) * math.min(1, 1.5 * dt)
	local now = os.clock()
	p.body:PivotTo(
		p.rest
			* CFrame.Angles(
				math.rad(cfg.breath) * math.sin(now * 1.7),
				p.turn,
				math.rad(cfg.sway) * (math.sin(now * 0.63) + 0.4 * math.sin(now * 1.41))
			)
	)
end

local cover: ScreenGui? = nil
local function hideCover()
	local g = cover
	cover = nil
	if g then
		for _, d in g:GetDescendants() do
			if d:IsA("Frame") then
				TweenService:Create(d, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
			elseif d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			end
		end
		task.delay(1, function()
			g:Destroy()
		end)
	end
end

local function showCover(id: string)
	if cover then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.DisplayOrder, g.IgnoreGuiInset = "ChapterCover", false, 45, true
	local f = C.frame(
		g,
		{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(0, 0, 0) }
	)
	C.label(f, Loc.t("ch." .. id .. ".card"), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.new(0.8, 0, 0, Theme.size(50)),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(34),
		Font = Theme.font(true),
	})
	local loading = "ch." .. id .. ".loading"
	C.label(f, Loc.t(if Loc.has(loading) then loading else "ch.loading"), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.new(0.8, 0, 0, Theme.size(60)),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	g.Parent = me:WaitForChild("PlayerGui")
	cover = g
	task.delay(45, function()
		if cover == g then
			hideCover()
		end
	end)
end

-- the calm screen ------------------------------------------------------------------------------------------------------
-- puts the open world's HUD away while the player is in a chapter; other controllers may go on switching their parts,
-- the last wish of each is kept and given back at the end
local calm: { [GuiObject]: { want: boolean, c: RBXScriptConnection } } = {}
local function calmHud(on: boolean)
	if not on then
		for g, e in calm do
			e.c:Disconnect()
			if g.Parent then
				g.Visible = e.want
			end
		end
		table.clear(calm)
		return
	end
	local pg = me:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	local function put(g: Instance?)
		if not g or not g:IsA("GuiObject") or calm[g] then
			return
		end
		local e: any = { want = g.Visible }
		calm[g] = e
		g.Visible = false
		e.c = g:GetPropertyChangedSignal("Visible"):Connect(function()
			if g.Visible then
				e.want = true
				g.Visible = false
			end
		end)
	end
	for _, path in Config.get("Chapters").hud.hide do
		local part = string.split(path, "/")
		local gui = pg:FindFirstChild(part[1])
		if gui and part[2] == "*" then
			for _, c in gui:GetChildren() do
				put(c)
			end
		elseif gui then
			put(gui:FindFirstChild(part[2]))
		end
	end
end

-- the goal line -----------------------------------------------------------------------------------------------------------
local function goalLine(): TextLabel
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ChapterHUD", false, 9
	gui.Parent = me:WaitForChild("PlayerGui")
	return C.label(gui, "", {
		Name = "Goal",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.new(0.62, 0, 0, Theme.size(44)),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = Theme.size(17),
		TextStrokeTransparency = 0.5,
		TextColor3 = Color3.fromRGB(226, 220, 204),
		Visible = false,
	})
end

local function wayTo(at: Vector3): string
	local root, cam = rootOf(), Workspace.CurrentCamera
	if not root or not cam then
		return ""
	end
	local to = at - root.Position
	local flat = cam.CFrame:VectorToObjectSpace(to * Vector3.new(1, 0, 1))
	local i = math.floor((math.deg(math.atan2(flat.X, -flat.Z)) % 360 + 22.5) / 45) % 8 + 1
	local level = if to.Y < -8 then " ▼" elseif to.Y > 9 then " ▲" else ""
	return string.format("   %s%s %d m", ARROWS[i], level, math.floor(to.Magnitude * 0.28 + 0.5))
end

-- snow over the open parts of a level, drawn by this client only
local flakes: { Instance } = {}
local flakesOf: Instance? = nil
local function snowfall(folder: Instance?, id: string?)
	if folder == flakesOf then
		return
	end
	flakesOf = folder
	for _, p in flakes do
		p:Destroy()
	end
	table.clear(flakes)
	local def = id and Logic.byId(Config.get("Chapters"), id)
	local origin = folder and folder:GetAttribute("At")
	if not def or not def.snow or typeof(origin) ~= "CFrame" then
		return
	end
	for _, c in def.snow do
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency = "Snowfall", true, 1
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Size = Vector3.new(c.size[1], c.size[2], c.size[3])
		p.CFrame = origin * CFrame.new(c.at[1], c.at[2], c.at[3])
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Rate, e.Lifetime, e.Speed = c.rate, NumberRange.new(5, 6), NumberRange.new(4, 6)
		e.Size = NumberSequence.new(0.15)
		e.Transparency = NumberSequence.new(0.15)
		e.Color = ColorSequence.new(Color3.fromRGB(226, 234, 246))
		e.SpreadAngle, e.Acceleration = Vector2.new(14, 14), Vector3.new(0.7, 0, 0.3)
		e.LightInfluence, e.LightEmission = 0.75, 0.1
		e.Parent = p
		p.Parent = Workspace
		table.insert(flakes, p)
	end
end

function CC:Start()
	for tag, fn in { LevelDoor = addDoor, LevelLamp = addLamp } :: { [string]: (Instance) -> () } do
		for _, i in CollectionService:GetTagged(tag) do
			fn(i)
		end
		table.insert(conns, CollectionService:GetInstanceAddedSignal(tag):Connect(fn))
	end
	table.insert(
		conns,
		CollectionService:GetInstanceRemovedSignal("LevelLamp"):Connect(function(p)
			lamps[p] = nil
		end)
	)
	local goal = goalLine()
	table.insert(
		conns,
		RunService.Heartbeat:Connect(Profile.wrap("C/Chapter", function(dt: number)
			if state or me:GetAttribute("MenuScene") then
				lampStep(dt)
			end
			idle(dt)
		end))
	)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local s = state
			me:SetAttribute(
				"HorrorMusic",
				if s
					then music()
					elseif me:GetAttribute("Chapter") then nil
					else me:GetAttribute("HorrorMusic")
			)
			goal.Visible = s ~= nil and s.goal ~= nil
			calmHud(me:GetAttribute("Chapter") ~= nil)
			if s and s.goal then
				local text = Loc.t("ch." .. s.id .. ".goal." .. s.goal)
				local e = endsAt
				if e then
					text = string.format("%s   %d", text, math.max(0, math.ceil(e - os.clock())))
				end
				goal.Text = text .. (if typeof(s.at) == "Vector3" then wayTo(s.at) else "")
				goal.TextColor3 = if e then Color3.fromRGB(255, 120, 96) else Color3.fromRGB(226, 220, 204)
				scare()
			end
		end
	end)
	table.insert(
		conns,
		Net.on("ChapterState", function(new: any)
			local before = state
			state = new
			snowfall(new and new.folder, new and new.id)
			if new and not before then
				nextScare = os.clock() + 14
				loop(horror().ambient.ward, 0.35)
				loop(horror().ambient.wind, 0.16)
				task.spawn(ring)
			elseif not new then
				stopLoops()
				endsAt, alarmUntil = nil, 0
				me:SetAttribute("HorrorMusic", nil)
				hideCover()
			end
			if new and new.escape then
				endsAt = os.clock() + new.escape
				alarmUntil = os.clock() + 900
			end
		end)
	)
	local fx: { [string]: (...any) -> () } = {}
	fx.face = function(dir: Vector3)
		camera.face(dir)
	end
	fx.load = function(id: string)
		radio.clear()
		showCover(id)
	end
	fx.begin = function(id: string)
		task.delay(1.2, hideCover)
		if state and next(state.flags) then
			title(Loc.t("ch." .. id .. ".card"), Loc.t("ch.continued"))
		end
	end
	fx.flag = function(flag: string, nextGoal: string?)
		audio.ui("notify")
		-- "Key card and first fuse": every chapter may have its own words
		local own = "ch." .. (if state then state.id else "") .. ".taken." .. flag
		if Loc.has(own) then
			hud.toast(Loc.t(own), Theme.Color.Amber)
		elseif Loc.has("ch.taken." .. flag) then
			hud.toast(Loc.t("ch.taken." .. flag), Theme.Color.Amber)
		end
		if nextGoal then
			hud.toast(Loc.t("ch.newgoal"), Theme.Color.TextDim)
		end
	end
	fx.power = function()
		local h = horror()
		Mix.play(h.collapse, nil, 0.5, 1.4)
		camera.addShake(0.4)
		shockUntil = os.clock() + 1.6
		alarmUntil = os.clock() + 9
		task.delay(1.2, Mix.play, h.scream, nil, 0.45, 0.8)
	end
	fx.locked = function(at: Vector3)
		Mix.play(Config.get("Audio").footsteps.metal, at, 1, 1.4, "world")
	end
	fx.doc = function(id: string, doc: string)
		ui.open("Document", { chapter = id, doc = doc })
	end
	fx.keypad = function()
		ui.open("Keypad")
	end
	fx.choice = function()
		ui.open("ChapterChoice")
	end
	fx.saved = function()
		Mix.play(Config.get("Audio").radio.close, nil, 0.7, 0.8)
		hud.toast(Loc.t("ch.saved"), Theme.Color.Green)
	end
	fx.spark = function(at: Vector3, look: string?)
		if look == "drip" then -- the wound closes at once
			sparks(at, 6, DRIP)
			Mix.play(Config.get("Audio").footsteps.hard, at, 0.8, 0.7, "world")
			return
		end
		sparks(at, 9, Color3.fromRGB(255, 210, 140))
		Mix.play(Config.get("Audio").footsteps.metal, at, 1, 1.9, "world")
	end
	fx.panel = function(at: Vector3)
		Mix.play(horror().ambient.electric, at, 1, 1.6, "world")
	end
	fx.shock = function(at: Vector3, radius: number, look: string?)
		if look == "drip" then -- the pump bursts
			Mix.play(horror().collapse, at, 0.7, 1.7, "explosion")
			camera.addShake(0.2 * flash())
			for i = 0, 5 do
				task.delay(i * 0.12, sparks, at + Vector3.new(0, i * 0.3, 0), 16, DRIP)
			end
			return
		end
		shockUntil = os.clock() + 1.1
		Mix.play(Config.get("Audio").world.lightBuzz, at, 1, 0.6, "explosion")
		camera.addShake(0.25 * flash())
		task.spawn(arcs, at, radius, 0.9)
	end
	fx.stun = function(m: Instance?, seconds: number, look: string?)
		local root = m and m:IsA("Model") and m.PrimaryPart
		if not root then
			return
		end
		Mix.play(horror().growl, root.Position, 1, 0.8, "explosion")
		local till = os.clock() + seconds
		task.spawn(function()
			while os.clock() < till and root.Parent do
				sparks(
					root.Position + Vector3.new(0, rng:NextNumber(-2, 4), 0),
					6,
					if look == "drip" then DRIP else Color3.fromRGB(160, 205, 255)
				)
				task.wait(0.22)
			end
		end)
	end
	fx.dial = function(at: Vector3)
		Mix.play(Config.get("Audio").footsteps.metal, at, 0.7, 2.1, "world")
	end
	-- the boss sings through one horn: light, rings of sound and voices show which
	fx.speaks = function(at: Vector3?)
		song += 1
		if at then
			task.spawn(singing, at, song)
		end
	end
	fx.windup = function(at: Vector3)
		Mix.play(horror().growl, at, 1, 0.65, "explosion")
	end
	fx.slam = function(at: Vector3)
		Mix.play(horror().collapse, at, 1, 1.5, "explosion")
		camera.addShake(0.55)
		sparks(at + Vector3.new(0, 1, 0), 30, Color3.fromRGB(190, 180, 160))
	end
	fx.rage = function(at: Vector3)
		Mix.play(horror().roar, at, 1, 0.8, "explosion")
		camera.addShake(0.6)
		alarmUntil = os.clock() + 25
	end
	fx.slain = function(at: Vector3)
		Mix.play(horror().roar, at, 0.8, 0.55, "explosion")
		alarmUntil = 0
	end
	fx.alarm = function(seconds: number)
		endsAt = os.clock() + seconds
		alarmUntil = os.clock() + 900
		Mix.play(horror().seal, nil, 0.8, 1.2)
		camera.addShake(0.6)
	end
	fx.done = function(id: string, paid: any)
		endsAt, alarmUntil = nil, 0
		if type(paid) == "table" then
			hud.toast(
				Loc.t(
					"ch.done",
					{ name = Loc.t("ch." .. id .. ".card"), credits = paid.credits, xp = paid.xp }
				),
				Theme.Color.Green
			)
		end
	end
	fx.left = function(reason: string)
		radio.clear()
		hideCover()
		if Loc.has("ch.left." .. reason) then
			hud.toast(Loc.t("ch.left." .. reason), Theme.Color.Amber)
		end
	end
	table.insert(
		conns,
		Net.on("ChapterFx", function(kind: string, ...: any)
			local f = fx[kind]
			if f then
				f(...)
			end
		end)
	)
end

function CC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	stopLoops()
end

return CC
