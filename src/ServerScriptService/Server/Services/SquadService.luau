--!strict
-- Squads: the squad API over PartyService parties (E33), map pings, quick chat, emotes. Squad id = party id.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Squad = {}
-- E33: membership comes from PartyService (Duo / Squad / Elite parties); this module keeps the squad API the other
-- services use (members, sameSquad, idOf, Changed) plus pings, quick chat and emotes.
Squad.Deps = { "PartyService" }
Squad.Changed = Signal.new() -- (squadId)

local party: any

function Squad:Init(all)
	party = all.PartyService
end

function Squad.idOf(player: Player): number
	local p = party and party.of(player)
	return if p then p.id else -player.UserId -- solo players form a squad of one with a negative id
end

function Squad.members(player: Player): { Player }
	return if party then party.onlinePlayers(player) else { player }
end

function Squad.sameSquad(a: Player, b: Player): boolean
	if a == b then
		return true
	end
	local pa = party and party.of(a)
	return pa ~= nil and pa == party.of(b)
end

function Squad:Start()
	local balance = Config.get("Balance")
	party.Changed:Connect(function(id: number, ids: { number })
		-- the squad HUD (SquadController) keeps its { leader, members } message
		local p = nil
		for _, uid in ids do
			local pl = Players:GetPlayerByUserId(uid)
			p = p or (pl and party.of(pl))
		end
		for _, uid in ids do
			local pl = Players:GetPlayerByUserId(uid)
			if pl then
				Net.fire(pl, "SquadState", if p then { leader = p.leader, members = ids } else nil)
			end
		end
		Squad.Changed:Fire(id)
	end)
	-- the older squad invite (Inventory > Squad) goes through the party rules
	Net.on("SquadInvite", function(player, userId: number)
		party.invite(player, userId)
	end)
	Net.on("SquadRespond", function(player, fromId: number, accept: boolean)
		party.respondFrom(player, fromId, accept)
	end)
	Net.on("SquadLeave", function(player)
		party.leave(player)
	end)
	Net.on("PingMark", function(player, pos: Vector3, kind: string)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - pos).Magnitude > 600 then
			return
		end
		for _, p in Squad.members(player) do
			Net.fire(p, "PingShow", player.UserId, pos, kind, balance.pingLifetime)
		end
	end)
	Net.on("QuickChat", function(player, id: string)
		for _, p in Squad.members(player) do
			Net.fire(p, "QuickChatShow", player.DisplayName, "qc." .. id)
		end
	end)
	Net.on("Emote", function(player, id: string)
		player:SetAttribute("Emote", id)
		player:SetAttribute("EmoteT", os.clock())
		for _, p in Squad.members(player) do
			Net.fire(p, "QuickChatShow", player.DisplayName, "emote." .. id)
		end
	end)
end

return Squad
