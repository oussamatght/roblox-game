--!strict
-- Phase E71: animals on this screen: legs, head, tail and body of every wild and ridden animal move with its speed
-- (Logic/Animals.gait; the server only moves the Root), wild ones are smoothed between the server's steps, hooves are
-- heard. The Animal key calls the last animal or gets off; so does crouching in the saddle.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Animals)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)

local AC = {}
AC.Deps = { "InputController", "AudioController" }

type Joint = { weld: Weld, rest: CFrame }
type Beast = {
	root: BasePart,
	kind: string,
	joints: { [string]: Joint },
	shown: CFrame, -- where a wild one is drawn
	last: Vector3,
	speed: number,
	phase: number,
	graze: number,
	beat: number,
}
local input, audio: any
local beasts: { [Model]: Beast } = {}
local conns: { RBXScriptConnection } = {}
local SEE = 260 -- studs
local FLAT = Vector3.new(1, 0, 1)

function AC:Init(all)
	input, audio = all.InputController, all.AudioController
end

local function add(m: Instance)
	if not m:IsA("Model") or beasts[m] then
		return
	end
	task.spawn(function()
		local root = m:WaitForChild("Root", 10) :: BasePart?
		local body = m:WaitForChild("Body", 10)
		if not root or not body then
			return
		end
		local b: Beast = {
			root = root,
			kind = m:GetAttribute("Kind") :: string,
			joints = {},
			shown = root.CFrame,
			last = root.Position,
			speed = 0,
			phase = math.random(),
			graze = 0,
			beat = 0,
		}
		for _, p in m:GetChildren() do
			local w = p:FindFirstChild("Joint")
			local rest = w and w:GetAttribute("Rest")
			if w and w:IsA("Weld") and typeof(rest) == "CFrame" then
				b.joints[p.Name] = { weld = w, rest = rest }
			end
		end
		if m.Parent then
			beasts[m] = b
		end
	end)
end

local function draw(b: Beast, dt: number, g: any, hear: boolean)
	local cf = b.root.CFrame
	local wild = b.root.Anchored
	if wild then
		-- the server moves it five times a second: glide after it
		b.shown = if (b.shown.Position - cf.Position).Magnitude > 30
			then cf
			else b.shown:Lerp(cf, 1 - math.exp(-6 * dt))
		cf = b.shown
	end
	local v = ((cf.Position - b.last) * FLAT).Magnitude / math.max(dt, 1 / 240)
	b.last = cf.Position
	b.speed += ((if v > 150 then 0 else v) - b.speed) * math.min(1, 10 * dt)
	local swing, stride, bounce, nod, k = Logic.gait(g, b.speed)
	local length = Config.get("Animals").kinds[b.kind].length
	b.phase = (b.phase + b.speed * stride * dt * 4 / length) % 1
	b.graze += ((if b.root:GetAttribute("Graze") then 1 else 0) - b.graze) * math.min(1, 3 * dt)
	local now = os.clock()
	local wave = math.sin(b.phase * math.pi * 4)
	-- the whole animal: smoothing, bounce, a gallop rocks it back and forth, breathing at rest
	local lift = CFrame.new(0, math.abs(wave) * bounce + math.sin(now * 1.7) * 0.03, 0)
		* CFrame.Angles(math.rad(math.sin(b.phase * math.pi * 2) * 4 * k), 0, 0)
	local base = if wild then b.root.CFrame:ToObjectSpace(cf) * lift else lift
	for name, j in b.joints do
		local turn = CFrame.identity
		if name == "Head" then
			turn = CFrame.Angles(
				math.rad(wave * nod - b.graze * g.graze + math.sin(now * 0.9) * 1.5),
				math.rad(math.sin(now * 0.37 + length) * 7 * (1 - k)),
				0
			)
		elseif name == "Tail" then
			turn = CFrame.Angles(math.rad(k * 25), math.rad(math.sin(now * 2.1 + length) * g.tail), 0)
		elseif name ~= "Body" then
			turn = CFrame.Angles(math.rad(Logic.leg(name, b.phase, k) * swing), 0, 0)
		end
		j.weld.C0 = base * j.rest * turn
	end
	-- two beats per step
	local beat = math.floor(b.phase * 4)
	if hear and b.speed > 3 and beat ~= b.beat then
		b.beat = beat
		audio.play(
			Config.get("Audio").footsteps.dirt,
			cf.Position,
			0.35 + 0.35 * k,
			0.75 + (beat % 2) * 0.12,
			"world"
		)
	end
end

function AC:Start()
	local me = Players.LocalPlayer
	for _, m in CollectionService:GetTagged("Animal") do
		add(m)
	end
	table.insert(conns, CollectionService:GetInstanceAddedSignal("Animal"):Connect(add))
	table.insert(
		conns,
		CollectionService:GetInstanceRemovedSignal("Animal"):Connect(function(m)
			beasts[m :: Model] = nil
		end)
	)
	table.insert(
		conns,
		input.ActionBegan:Connect(function(action: string)
			local on = me:GetAttribute("Mount") ~= nil
			if action == "Animal" then
				if on then
					Net.fire("Mount", false)
				else
					Net.fire("Mount", "")
				end
			elseif action == "Crouch" and on then
				Net.fire("Mount", false)
			end
		end)
	)
	table.insert(
		conns,
		RunService.PreRender:Connect(Profile.wrap("C/Animals", function(dt: number)
			local cam = Workspace.CurrentCamera
			local g = Config.get("Animals").gait
			for _, b in beasts do
				local d = cam and (cam.CFrame.Position - b.root.Position).Magnitude or 0
				if d < SEE then
					draw(b, dt, g, d < 90)
				end
			end
		end))
	)
end

function AC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(beasts)
end

return AC
