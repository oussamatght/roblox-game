--!strict
-- Phase E8: NPC conversations. StoryService's "Talk" prompt calls Dialogue.open; the client shows the Dialogue screen
-- and sends the index of the chosen answer. The server owns the tree, the current node and the range check.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)

local Dialogue = {}
Dialogue.Deps = { "MissionService", "DataService" }

type Session = { npc: string, node: string, part: BasePart }
local missions, data: any
local sessions: { [Player]: Session } = {}

function Dialogue:Init(all)
	missions, data = all.MissionService, all.DataService
end

local function cfg(): any
	return Config.get("Dialogue")
end

-- Best mission to suggest: the first startable main mission, else the startable side mission closest to the level.
function Dialogue.suggest(player: Player): string?
	local prof = data.get(player)
	if not prof then
		return nil
	end
	local best, bestScore = nil, math.huge
	for id, m in Config.get("Missions") do
		if missions.availability(player, id) then
			local score = (m.main and 0 or 1000) + math.abs(prof.level - m.level)
			if score < bestScore or (score == bestScore and best and id < best) then
				best, bestScore = id, score
			end
		end
	end
	return best
end

local function payload(player: Player, s: Session): any
	local npc = Config.get("Story").npcs[s.npc]
	local node = cfg().npcs[s.npc][s.node]
	local out: any = {
		npc = s.npc,
		nameKey = npc and npc.nameKey or s.npc,
		line = node.line,
		args = nil,
		choices = {},
		mission = nil,
	}
	if node.action == "work" then
		local id = Dialogue.suggest(player)
		if id then
			out.line, out.args, out.mission =
				"dlg.work.has", { name = Config.get("Missions")[id].nameKey }, id
		else
			out.line = "dlg.work.none"
		end
	end
	for _, c in node.choices or {} do
		table.insert(out.choices, c.key)
	end
	return out
end

local function inRange(player: Player, part: BasePart): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and part.Parent ~= nil and (root.Position - part.Position).Magnitude <= cfg().range
end

-- Start talking to an NPC. Returns false if it has no conversation (the caller falls back to a bark).
function Dialogue.open(player: Player, npc: string, part: BasePart): boolean
	if not cfg().npcs[npc] or not inRange(player, part) then
		return false
	end
	local s = { npc = npc, node = "root", part = part }
	sessions[player] = s
	Net.fire(player, "OpenScreen", "Dialogue", payload(player, s))
	return true
end

-- Pick answer i of the current node. Returns the next node, or nil when the conversation ends.
function Dialogue.choose(player: Player, i: number): any
	local s = sessions[player]
	if not s or not inRange(player, s.part) then
		sessions[player] = nil
		return nil
	end
	local node = cfg().npcs[s.npc][s.node]
	local c = node and node.choices and node.choices[i]
	if not c or not c.go then
		sessions[player] = nil
		return nil
	end
	s.node = c.go
	return payload(player, s)
end

function Dialogue:Start()
	Net.on("DialogueChoose", function(player, i: number)
		return Dialogue.choose(player, i)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		sessions[p] = nil
	end)
end

return Dialogue
