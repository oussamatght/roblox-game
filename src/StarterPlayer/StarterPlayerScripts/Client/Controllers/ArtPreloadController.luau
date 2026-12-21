--!strict
-- Phase E30a: loads every boss / creature body texture in the background after join (list published by BossService
-- as the ReplicatedStorage attribute "ArtPreload"). Without it the textured bodies showed as plain white statues for
-- the first seconds, so every boss looked the same (owner report: "I see the same boss in every world").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)

local A = {}
A.Deps = {}

local done = false

local function preload(list: string)
	if done or list == "" then
		return
	end
	done = true
	local ids = string.split(list, ",")
	task.spawn(function()
		-- small batches so the first frames after join stay smooth
		for i = 1, #ids, 12 do
			local batch = {}
			for j = i, math.min(i + 11, #ids) do
				table.insert(batch, ids[j])
			end
			pcall(ContentProvider.PreloadAsync, ContentProvider, batch)
			task.wait(0.1)
		end
	end)
end

function A:Start()
	if not Config.get("BossLook").preload then
		return
	end
	local function check()
		local v = ReplicatedStorage:GetAttribute("ArtPreload")
		if typeof(v) == "string" then
			preload(v)
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("ArtPreload"):Connect(check)
	check()
end

return A
