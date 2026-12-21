--!strict
-- Routes ProximityPrompt triggers (Roblox validates distance server-side) for tagged Interactables.
local CollectionService = game:GetService("CollectionService")
local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)
local Interact = {}
Interact.Deps = { "WorldService" }
Interact.Interacted = Signal.new() -- (player, interactId, part)

local function hook(part: Instance)
	local pp = part:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.Triggered:Connect(function(player)
			-- loot pickups are tagged Interactable too but handle their own prompt and carry no InteractId
			local id = part:GetAttribute("InteractId")
			if typeof(id) ~= "string" then
				return
			end
			Interact.Interacted:Fire(player, id, part)
		end)
	end
end

function Interact:Start()
	for _, p in CollectionService:GetTagged("Interactable") do
		hook(p)
	end
	CollectionService:GetInstanceAddedSignal("Interactable"):Connect(hook)
end

return Interact
