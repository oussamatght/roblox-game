--!strict
-- Phase E19: characters in vehicle seats hold a pose that fits the seat: hands on the wheel (drivers), cyclic and
-- collective (pilots), up on the gun (gunners, commanders, loaders, winch), on the knees (passengers).
-- Done on every client for every seated R15 character by offsetting joint transforms in PreSimulation (works for
-- Motor6D and AnimationConstraint joints; nothing is uploaded or replicated). Poses: Config/SeatPoses.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Profile = require(Shared.Util.Profile)
local SeatPose = require(Shared.Logic.SeatPose)

local SP = {}
SP.Deps = {}

type Rider = { joints: { [string]: Instance }, pose: string?, weight: number, animator: Instance? }
local riders: { [Model]: Rider } = {}

local function jointsOf(char: Model, names: { string }): { [string]: Instance }
	local out = {}
	for _, n in names do
		local j = char:FindFirstChild(n, true)
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			out[n] = j
		end
	end
	return out
end

local function vehicleClass(seat: Instance): string?
	local m = seat:FindFirstAncestorWhichIsA("Model")
	while m and not m:GetAttribute("VehicleType") do
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	local id = m and m:GetAttribute("VehicleType")
	local v = type(id) == "string" and Config.get("Vehicles").vehicles[id] -- E47: was read from the wrong table
	return v and v.class or nil
end

-- the joint names any pose uses
local function allJoints(cfg: any): { string }
	local seen, out = {}, {}
	for _, pose in cfg.poses do
		for name in pose do
			if not seen[name] then
				seen[name] = true
				table.insert(out, name)
			end
		end
	end
	for name in cfg.riding do
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	return out
end

function SP:Start()
	local cfg = Config.get("SeatPoses")
	local names = allJoints(cfg)
	RunService.PreSimulation:Connect(Profile.wrap("C/SeatPose", function(dt)
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and hum then
				local seat = hum.SeatPart
				local role = seat and seat:GetAttribute("Role")
				local want = if seat and type(role) == "string"
					then SeatPose.pick(cfg, role, vehicleClass(seat))
					elseif p:GetAttribute("Mount") then "riding" -- E71
					else nil
				local r = riders[char]
				if want and not r and hum.RigType == Enum.HumanoidRigType.R15 then
					r = {
						joints = jointsOf(char, names),
						pose = want,
						weight = 0,
						animator = hum:FindFirstChildOfClass("Animator"),
					}
					riders[char] = r
					char.Destroying:Connect(function()
						riders[char] = nil
					end)
				end
				if r then
					if want then
						r.pose = want
					end
					r.weight += ((if want then 1 else 0) - r.weight) * math.min(1, cfg.blend * dt)
					if not want and r.weight < 0.01 then
						riders[char] = nil
					else
						local throttled = false
						if r.animator then
							local ok, v = pcall(function()
								return (r.animator :: any).EvaluationThrottled
							end)
							throttled = ok and v == true
						end
						if r.pose == "riding" and not throttled then
							for name, angles in cfg.riding do
								local j = r.joints[name] :: any
								if j then
									j.Transform = j.Transform:Lerp(SeatPose.offset(angles, 1), r.weight)
								end
							end
						end
						local pose = r.pose and cfg.poses[r.pose]
						if pose and not throttled then
							for name, angles in pose do
								local j = r.joints[name] :: any
								if j then
									j.Transform = SeatPose.offset(angles, r.weight) * j.Transform
								end
							end
						end
					end
				end
			end
		end
	end))
end

return SP
