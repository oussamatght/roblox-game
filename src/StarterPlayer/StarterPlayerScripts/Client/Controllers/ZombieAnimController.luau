--!strict
-- Procedural infected animation (Motor6D.Transform) on the client, only for zombies near the camera.
-- Server only moves the rig; this keeps server cost flat. Also draws Mimic "survivor" cries as map pings.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Loc = require(ReplicatedStorage.Shared.Localization)
local Config = require(ReplicatedStorage.Shared.Config)

local Pose = require(ReplicatedStorage.Shared.Logic.CreaturePose)

local A = {}
A.Deps = { "AudioController" }
local audio: any

type Rig = {
	model: Model,
	root: BasePart,
	rootJoint: Motor6D,
	neck: Motor6D,
	rs: Motor6D,
	ls: Motor6D,
	rh: Motor6D,
	lh: Motor6D,
	phase: number,
	veins: BasePart?,
	scale: number,
	lastAttack: number,
	lodDt: number, -- Phase E12: time since this rig was last posed
	lodSlot: number, -- spreads skipped frames across rigs
	gait: string, -- Phase E20: Logic/CreaturePose style of this kind
	wingL: Motor6D?,
	wingR: Motor6D?,
	deathStyle: string?,
	deadT: number,
	lift: number, -- smoothed body offset (burrowed / airborne)
}
local rigs: { [Model]: Rig } = {}
local LOD = Config.get("Perf").animLod -- Phase E12: replaces the fixed 90-stud ANIM_RANGE
local frame = 0

local function register(m: Instance)
	if not m:IsA("Model") or rigs[m] then
		return
	end
	local torso = m:WaitForChild("Torso", 5) :: BasePart?
	local root = m.PrimaryPart or m:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not torso or not root then
		return
	end
	local function j(name: string, part: Instance): Motor6D
		return part:WaitForChild(name, 5) :: Motor6D
	end
	local cfg = Config.get("Zombies")[m.Name]
	local ok, rig = pcall(function(): Rig
		return {
			model = m,
			root = root,
			rootJoint = j("RootJoint", root),
			neck = j("Neck", torso),
			rs = j("Right Shoulder", torso),
			ls = j("Left Shoulder", torso),
			rh = j("Right Hip", torso),
			lh = j("Left Hip", torso),
			phase = math.random() * 6,
			veins = torso:FindFirstChild("Veins") :: BasePart?,
			scale = m:GetAttribute("Scale") or 1,
			lastAttack = 0,
			lodDt = 0,
			lodSlot = math.random(0, 5),
			gait = Pose.gait(cfg, m.Name),
			wingL = torso:FindFirstChild("WingL") :: Motor6D?,
			wingR = torso:FindFirstChild("WingR") :: Motor6D?,
			deathStyle = cfg and cfg.deathStyle,
			deadT = 0,
			lift = 0,
		}
	end)
	if ok then
		rigs[m] = rig
	end
end

local function pose(r: Rig, dt: number, t: number)
	local m = r.model
	local state = m:GetAttribute("State")
	local tele = m:GetAttribute("Telegraph")
	local v = r.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = v.Magnitude
	r.phase += dt * (2 + speed * 0.55)
	local moving = speed > 1
	local swing = moving and math.min(speed / 10, 1) or 0
	local armRaise = (state == "Chase" or state == "Attack" or state == "Alert") and 1.5 or 0.85
	local lunge = (os.clock() - r.lastAttack) < 0.4 and 1 or 0
	if state == "Dead" then
		r.deadT += dt
	else
		r.deadT = 0
	end
	local p = Pose.sample({
		gait = r.gait,
		state = state,
		telegraph = tele,
		t = t,
		phase = r.phase,
		swing = swing,
		armRaise = armRaise,
		lunge = lunge,
		dead = r.deadT,
		deathStyle = r.deathStyle,
		enraged = m:GetAttribute("Enraged") == true,
	})
	r.rs.Transform, r.ls.Transform = p.rs, p.ls
	r.rh.Transform, r.lh.Transform = p.rh, p.lh
	r.neck.Transform = p.neck
	if r.wingL and r.wingR then
		r.wingL.Transform = CFrame.Angles(0, 0, p.wing)
		r.wingR.Transform = CFrame.Angles(0, 0, -p.wing)
	end
	-- dug in: sink below the floor; airborne boss: climb out of sight
	local goal = if m:GetAttribute("Burrowed") then -7 elseif m:GetAttribute("Airborne") then 45 else 0
	r.lift += (goal - r.lift) * math.min(dt * (if goal == 0 then 14 else 5), 1)
	local body = CFrame.new(0, 0, (p.lift + r.lift) * r.scale) * p.body
	r.rootJoint.Transform = body
	if r.veins then
		local boost = m:GetAttribute("Coordinated") and 0.35 or 0
		r.veins.Transparency = math.clamp(0.8 - boost - 0.1 * math.sin(t * 3 + r.phase), 0.2, 1)
	end
end

function A:Init(all)
	audio = all.AudioController
end

function A:Start()
	for _, m in CollectionService:GetTagged("Zombie") do
		task.spawn(register, m)
	end
	CollectionService:GetInstanceAddedSignal("Zombie"):Connect(function(m)
		task.spawn(register, m)
	end)
	CollectionService:GetInstanceRemovedSignal("Zombie"):Connect(function(m)
		rigs[m :: Model] = nil
	end)
	RunService.RenderStepped:Connect(Profile.wrap("C/ZombieAnim", function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		local camPos = cam.CFrame.Position
		frame += 1
		for model, r in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			-- Phase E12 LOD: farther zombies are posed less often with the accumulated dt (same motion speed)
			r.lodDt += dt
			local d = (r.root.Position - camPos).Magnitude
			local every = d < LOD.near and 1
				or d < LOD.mid and LOD.midEvery
				or d < LOD.far and LOD.farEvery
				or 0
			if every > 0 and (frame + r.lodSlot) % every == 0 and not model:GetAttribute("Asleep") then
				pose(r, r.lodDt, t)
				r.lodDt = 0
			elseif every == 0 then
				r.lodDt = 0
			end
		end
	end))
	-- attack lunge: remember when the server stamped an attack
	local function watch(m: Instance)
		m:GetAttributeChangedSignal("Attacking"):Connect(function()
			local r = rigs[m :: Model]
			if r then
				r.lastAttack = os.clock()
				local typeId = m:GetAttribute("ZombieType")
				local set = type(typeId) == "string" and Config.get("Audio").zombies[typeId]
				if set then
					audio.play(set.attack, r.root.Position, 0.75, nil, "zombie")
				end
			end
		end)
		m:GetAttributeChangedSignal("State"):Connect(function()
			local state = m:GetAttribute("State")
			local r = rigs[m :: Model]
			if not r then
				return
			end
			local typeId = m:GetAttribute("ZombieType")
			local set = type(typeId) == "string" and Config.get("Audio").zombies[typeId]
			if set and (state == "Alert" or state == "Chase" or state == "Dead") then
				local key = state == "Dead" and "death" or (state == "Alert" and "alert" or "idle")
				audio.play(set[key], r.root.Position, 0.7, nil, "zombie")
			end
		end)
	end
	for _, m in CollectionService:GetTagged("Zombie") do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal("Zombie"):Connect(watch)

	Net.on("MimicCry", function(pos: Vector3)
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.Transparency, part.Size =
			true, false, false, 1, Vector3.one
		part.Position = pos + Vector3.new(0, 4, 0)
		part.Parent = Workspace
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.AlwaysOnTop, gui.MaxDistance = UDim2.fromOffset(180, 30), true, 120
		local l = Instance.new("TextLabel")
		l.Size, l.BackgroundTransparency, l.TextColor3, l.TextScaled =
			UDim2.fromScale(1, 1), 1, Color3.fromRGB(120, 220, 120), true
		l.Font, l.Text = Enum.Font.SourceSansBold, "🆘 " .. Loc.t("mimic.cry")
		l.Parent = gui
		gui.Parent = part
		task.delay(8, function()
			part:Destroy()
		end)
	end)
end

return A
