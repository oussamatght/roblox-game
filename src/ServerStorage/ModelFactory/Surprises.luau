--!strict
-- Phase E63: builds the surprise of a world (Config/Surprises). Models: SurprisesLow (worlds 1 to 9), SurprisesHigh.
local Low = require(script.Parent.SurprisesLow)
local High = require(script.Parent.SurprisesHigh)
local S = {}

function S.has(id: string): boolean
	return Low[id] ~= nil or High[id] ~= nil
end

-- stands at 0,0,0; moving pieces get their own pivot (attribute At)
function S.build(id: string): Model
	local m = Instance.new("Model")
	m.Name = id
	local foot = Instance.new("Part")
	foot.Name = "Foot"
	foot.Size, foot.CFrame = Vector3.new(1, 0.2, 1), CFrame.new(0, 0.1, 0)
	foot.Anchored, foot.Transparency = true, 1
	foot.CanCollide, foot.CanQuery, foot.CanTouch = false, false, false
	foot.Parent = m
	m.PrimaryPart = foot;
	(Low[id] or High[id])(m)
	for _, d in m:GetDescendants() do
		if d:IsA("Model") then
			local at = d:GetAttribute("At")
			local cf = if typeof(at) == "CFrame"
				then at
				elseif typeof(at) == "Vector3" then CFrame.new(at)
				else nil
			if cf then
				if d.PrimaryPart then
					d.PrimaryPart.PivotOffset = d.PrimaryPart.CFrame:ToObjectSpace(cf)
				else
					d.WorldPivot = cf
				end
				d:SetAttribute("At", nil)
			end
		end
	end
	return m
end

return S
