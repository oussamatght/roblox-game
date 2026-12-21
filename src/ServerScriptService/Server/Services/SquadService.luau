--!strict
-- Squads (up to Balance.squadMax): invites, membership, map pings, quick chat, emotes. Squad id is the leader's UserId.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Squad = {}
Squad.Deps = {}
Squad.Changed = Signal.new() -- (squadId)

local squadOf: { [Player]: number } = {}
local members: { [number]: { Player } } = {}
local invites: { [Player]: { [number]: number } } = {} -- invitee -> fromUserId -> expiry

function Squad.idOf(player: Player): number
	return squadOf[player] or -player.UserId -- solo players form a squad of one with a negative id
end

function Squad.members(player: Player): { Player }
	local id = squadOf[player]
	return id and members[id] or { player }
end

function Squad.sameSquad(a: Player, b: Player): boolean
	return a == b or (squadOf[a] ~= nil and squadOf[a] == squadOf[b])
end

local function broadcast(id: number)
	local list = members[id]
	if not list then
		return
	end
	local ids = {}
	for _, p in list do
		table.insert(ids, p.UserId)
	end
	for _, p in list do
		Net.fire(p, "SquadState", { leader = id, members = ids })
	end
	Squad.Changed:Fire(id)
end

local function leave(player: Player)
	local id = squadOf[player]
	if not id then
		return
	end
	squadOf[player] = nil
	local list = members[id]
	local i = table.find(list, player)
	if i then
		table.remove(list, i)
	end
	Net.fire(player, "SquadState", nil)
	if #list <= 1 then
		for _, p in list do
			squadOf[p] = nil
			Net.fire(p, "SquadState", nil)
		end
		members[id] = nil
		Squad.Changed:Fire(id)
	elseif id == player.UserId then
		-- leadership passes to the next member
		local newId = list[1].UserId
		members[id] = nil
		members[newId] = list
		for _, p in list do
			squadOf[p] = newId
		end
		broadcast(newId)
	else
		broadcast(id)
	end
end

function Squad:Start()
	local balance = Config.get("Balance")
	Net.on("SquadInvite", function(player, userId: number)
		local target = Players:GetPlayerByUserId(userId)
		if not target or target == player or Squad.sameSquad(player, target) then
			return
		end
		local list = Squad.members(player)
		if #list >= balance.squadMax then
			return
		end
		invites[target] = invites[target] or {}
		invites[target][player.UserId] = os.clock() + balance.inviteTimeout
		Net.fire(target, "SquadInvited", player.UserId, player.DisplayName)
	end)
	Net.on("SquadRespond", function(player, fromId: number, accept: boolean)
		local pending = invites[player]
		local expiry = pending and pending[fromId]
		if not expiry then
			return
		end
		pending[fromId] = nil
		local from = Players:GetPlayerByUserId(fromId)
		if not accept or expiry < os.clock() or not from then
			return
		end
		local id = squadOf[from] or from.UserId
		members[id] = members[id] or { from }
		squadOf[from] = id
		if #members[id] >= balance.squadMax then
			return
		end
		leave(player)
		table.insert(members[id], player)
		squadOf[player] = id
		broadcast(id)
	end)
	Net.on("SquadLeave", leave)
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
	Players.PlayerRemoving:Connect(function(p)
		leave(p)
		invites[p] = nil
	end)
end

return Squad
