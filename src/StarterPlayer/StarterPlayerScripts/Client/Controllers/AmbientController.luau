--!strict
-- Phase E7: purely cosmetic local motion for world props tagged "Spin" (radar dishes). Each part turns about its
-- "SpinPivot" CFrame attribute at "SpinRPM". Client-only: the server never sees the rotation (no replication cost).
local Profile = require(game:GetService("ReplicatedStorage").Shared.Util.Profile)
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local A = {}
A.Deps = {}

type Spinner = { part: BasePart, pivot: CFrame, offset: CFrame, rpm: number }
local spinners: { [BasePart]: Spinner } = {}

local function add(inst: Instance)
	if not inst:IsA("BasePart") or spinners[inst] then
		return
	end
	local pivot = inst:GetAttribute("SpinPivot")
	if typeof(pivot) ~= "CFrame" then
		return
	end
	spinners[inst] = {
		part = inst,
		pivot = pivot,
		offset = pivot:ToObjectSpace(inst.CFrame),
		rpm = inst:GetAttribute("SpinRPM") or 6,
	}
end

function A:Start()
	for _, p in CollectionService:GetTagged("Spin") do
		add(p)
	end
	CollectionService:GetInstanceAddedSignal("Spin"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Spin"):Connect(function(p)
		spinners[p :: BasePart] = nil
	end)
	local angle = 0
	RunService.RenderStepped:Connect(Profile.wrap("C/Ambient", function(dt)
		angle += dt
		for part, s in spinners do
			if part.Parent then
				part.CFrame = s.pivot * CFrame.Angles(0, angle * s.rpm * math.pi / 30, 0) * s.offset
			end
		end
	end))
end

return A
