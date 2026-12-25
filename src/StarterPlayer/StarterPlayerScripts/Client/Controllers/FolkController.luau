--!strict
-- Phase E72: the survivors of the second lands on this screen: they wave when you come, look at you and breathe; what
-- they say appears on a card; a line under it tells the next step with the way and the distance. Presentation only,
-- the story itself lives in FolkService.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Logic = require(Shared.Logic.Folk)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local FC = {}
FC.Deps = { "AudioController" }
local audio: any
local conns: { RBXScriptConnection } = {}
local ARROWS = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }

type Person = {
	root: BasePart,
	joints: { [string]: { weld: Weld, rest: CFrame } },
	waveAt: number,
	look: number,
}
local people: { [Instance]: Person } = {}

function FC:Init(all)
	audio = all.AudioController
end

local function add(m: Instance)
	task.spawn(function()
		local root = m:WaitForChild("Root", 10) :: BasePart?
		if not root then
			return
		end
		local p: Person = { root = root, joints = {}, waveAt = -1e6, look = 0 }
		for _, d in m:GetChildren() do
			local w = d:FindFirstChild("Joint")
			local rest = w and w:GetAttribute("Rest")
			if w and w:IsA("Weld") and typeof(rest) == "CFrame" then
				p.joints[d.Name] = { weld = w, rest = rest }
			end
		end
		people[m] = p
	end)
end

local function animate(p: Person, eye: Vector3, dt: number)
	local cfg, now = Config.get("Folk"), os.clock()
	local to = p.root.CFrame:PointToObjectSpace(eye)
	local d = to.Magnitude
	if d > 160 then
		if d > 200 then
			p.waveAt = -1e6 -- wave again next time
		end
		return
	end
	if d < cfg.wave.near and p.waveAt < 0 then
		p.waveAt = now
	end
	local yaw = if d < 30 then math.clamp(math.atan2(-to.X, -to.Z), -1, 1) else 0
	p.look += (yaw - p.look) * math.min(1, 5 * dt)
	local breath = math.sin(now * 1.8)
	local t = now - p.waveAt
	local up = if t < cfg.wave.seconds
		then math.sin(math.clamp(t / cfg.wave.seconds, 0, 1) * math.pi) ^ 0.4
		else 0
	for name, j in p.joints do
		local turn = CFrame.identity
		if name == "Head" then
			turn = CFrame.Angles(math.rad(breath * 1.2), p.look, 0)
		elseif name == "RightArm" then
			turn = CFrame.Angles(0, 0, math.rad(up * (140 + math.sin(now * 11) * 16) + breath))
		elseif name == "LeftArm" then
			turn = CFrame.Angles(math.rad(breath * 1.5), 0, 0)
		elseif name == "Body" then
			turn = CFrame.new(0, breath * 0.015, 0)
		end
		j.weld.C0 = j.rest * turn
	end
end

function FC:Start()
	local me = Players.LocalPlayer
	local cfg = Config.get("Folk")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "FolkHUD", false, 9
	gui.Parent = me:WaitForChild("PlayerGui")
	local card = C.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -96), -- over the ability bar, under the crosshair
		Size = UDim2.new(0.5, 0, 0, Theme.size(78)),
		AutomaticSize = Enum.AutomaticSize.Y, -- long words on small screens need a third or fourth line
		Visible = false,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize, limit.MinSize = Vector2.new(620, 200), Vector2.new(300, 0)
	limit.Parent = card
	local name = C.label(card, "", {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -28, 0, Theme.size(22)),
		Font = Theme.font(true),
		TextColor3 = Theme.Color.Amber,
	})
	local text = C.label(card, "", {
		Position = UDim2.fromOffset(14, Theme.size(28)),
		Size = UDim2.new(1, -28, 0, Theme.size(44)),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = card
	local track = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 92), -- under the compass and the mission card
		Size = UDim2.new(0.6, 0, 0, Theme.size(26)),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font(true),
		TextStrokeTransparency = 0.4,
		Visible = false,
	})
	local said = 0
	table.insert(
		conns,
		Net.on("FolkSay", function(world: number, key: string, args: any?)
			local who = cfg.people[world]
			if not who then
				return
			end
			local a = table.clone(args or {})
			if type(a.name) == "string" then
				a.name = Loc.t(a.name)
			end
			name.Text, text.Text = Loc.t("folk." .. who.id), Loc.t(key, a)
			card.Visible = true
			audio.ui("click")
			said += 1
			local mine = said
			task.delay(cfg.card, function()
				if said == mine then
					card.Visible = false
				end
			end)
		end) :: any
	)
	local story: any, spots: any = { folk = {} }, {}
	table.insert(
		conns,
		Net.on("FolkState", function(steps: any, at: any)
			story, spots = { folk = steps }, at
		end) :: any
	)
	-- what is next here, or the letter in the bag
	local function goal(pos: Vector3): (string?, any, Vector3?)
		local fr = Config.get("Frontiers")
		local site = Frontiers.siteAt(fr, pos.X, pos.Z)
		local function camp(w: number): Vector3
			local x, z = Frontiers.toWorld(Frontiers.ofWorld(fr, w), cfg.spot[1], cfg.spot[2])
			return Vector3.new(x, 0, z)
		end
		if site then
			local w = site.world
			local id = cfg.people[w].id
			local from = Logic.from(cfg, w)
			if Logic.step(story, from) == "letter" then
				return "folk.t.letter", { name = Loc.t("folk." .. id), world = w }, camp(w)
			end
			local s = Logic.step(story, w)
			local a = {
				name = Loc.t("folk." .. id),
				item = Loc.t("folk." .. id .. ".item"),
				n = (story.folk[Logic.key(w)] or {}).h or 0,
				total = Logic.hunt(cfg, w),
			}
			if s == "lost" then
				return "folk.t.lost", a, spots[Logic.key(w)]
			elseif s == "found" or s == "hunted" then
				return "folk.t." .. s, a, camp(w)
			elseif s == "hunt" then
				return "folk.t.hunt", a, nil
			end
		end
		for w = 1, #cfg.people do
			if Logic.step(story, w) == "letter" then
				local to = Logic.to(cfg, w)
				return "folk.t.letter", { name = Loc.t("folk." .. cfg.people[to].id), world = to }, nil
			end
		end
		return nil, nil, nil
	end
	task.spawn(function()
		while gui.Parent do
			task.wait(0.25)
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = Workspace.CurrentCamera
			local key, args, at
			if root and cam then
				key, args, at = goal(root.Position)
			end
			track.Visible = key ~= nil
			if key and root and cam then
				local way = ""
				if at then
					local to = (at - root.Position) * Vector3.new(1, 0, 1)
					local flat = cam.CFrame:VectorToObjectSpace(to)
					local i = math.floor((math.deg(math.atan2(flat.X, -flat.Z)) % 360 + 22.5) / 45) % 8 + 1
					way = string.format("   %s %d m", ARROWS[i], math.floor(to.Magnitude * 0.28 + 0.5))
				end
				track.Text = Loc.t(key, args) .. way
			end
		end
	end)
	for _, m in CollectionService:GetTagged("Folk") do
		add(m)
	end
	table.insert(conns, CollectionService:GetInstanceAddedSignal("Folk"):Connect(add))
	table.insert(
		conns,
		CollectionService:GetInstanceRemovedSignal("Folk"):Connect(function(m)
			people[m] = nil
		end)
	)
	table.insert(
		conns,
		RunService.PreRender:Connect(Profile.wrap("C/Folk", function(dt: number)
			local cam = Workspace.CurrentCamera
			if cam then
				for _, p in people do
					animate(p, cam.CFrame.Position, dt)
				end
			end
		end))
	)
end

function FC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(people)
end

return FC
