--!strict
-- Phase E54: decides when the manga films of Config/Manga play. The first one opens the game, the others follow the
-- main missions and the ending; the one after the last world is played by CinematicService.victory. Each plays once per
-- player (saved with the other films) and can be watched again in Pause > Story.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)

local MangaService = {}
MangaService.Deps = { "PlayerService", "MissionService", "CinematicService", "EndingService" }

local playerSvc, missions, cine, ending: any

function MangaService:Init(all)
	playerSvc, missions, cine, ending =
		all.PlayerService, all.MissionService, all.CinematicService, all.EndingService
end

local function show(players: { Player }, film: string?)
	if not film then
		return
	end
	for _, p in players do
		if p.Parent then
			cine.manga(p, film)
		end
	end
end

function MangaService:Start()
	local cfg = Config.get("Manga")
	playerSvc.Ready:Connect(function(p: Player, prof: any)
		if not prof.slot.created then
			return -- H3: an empty slot
		end
		show({ p }, cfg.first)
	end)
	missions.Completed:Connect(function(id: string, players: { Player })
		show(players, cfg.missions[id])
	end)
	ending.Chosen:Connect(function(choice: string, players: { Player })
		show(players, cfg.endings[choice])
	end)
end

return MangaService
