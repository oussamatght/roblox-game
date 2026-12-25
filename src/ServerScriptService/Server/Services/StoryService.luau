--!strict
-- Narrative layer: intro cutscene, radio briefings around missions, Fort NPCs with barks, collectibles (documents,
-- audio logs, dog tags) that unlock Codex entries, story-only interactables and the tutorial flag.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Npc = require(ServerStorage.ModelFactory.Npc)
local Palette = require(ServerStorage.ModelFactory.Palette)

local log = Logger.new("Story")
local Story = {}
Story.Deps = {
	"DataService",
	"PlayerService",
	"MissionService",
	"EconomyService",
	"WorldService",
	"DialogueService",
	"ZombieService",
	"MangaService", -- its first film plays before the intro
}

local data, playerSvc, missions, economy, dialogue, zombies: any
local TUTORIAL_REWARD = 150
local DOGTAG_REWARD = 50
local TUTORIAL_STEPS = {
	look = true,
	move = true,
	range = true,
	reload = true,
	armory = true,
	mission = true,
	done = true,
	skip = true,
}

function Story:Init(all)
	data, playerSvc, missions, economy =
		all.DataService, all.PlayerService, all.MissionService, all.EconomyService
	dialogue = all.DialogueService
	zombies = all.ZombieService
end

local function radio(players: { Player }, line: { string }?)
	if not line then
		return
	end
	for _, p in players do
		Net.fire(p, "Radio", "radio." .. line[1], line[2])
	end
end

local function folder(): Folder
	local f = Workspace:FindFirstChild("Story") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "Story"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function prompt(part: BasePart, key: string, actionKey: string?, hold: number?)
	part:SetAttribute("LocKey", key)
	if actionKey then
		part:SetAttribute("ActionKey", actionKey)
	end
	local pp = Instance.new("ProximityPrompt")
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = hold or 0, 9, false
	pp.Parent = part
	return pp
end

local function ground(pos: Vector3): Vector3
	local hit = Workspace:Raycast(pos + Vector3.new(0, 120, 0), Vector3.new(0, -260, 0))
	return hit and hit.Position or pos
end

-- beside the door, in front of the building (E54: a fixed 18 studs put two of them on the roofs)
local function doorSpot(facility: string, at: Vector3): Vector3
	local art = Config.get("Story").npcArt
	local depth = 0
	for _, f in Config.get("Fort").facilities do
		if f.id == facility then
			depth = f.d
		end
	end
	return at + Vector3.new(art.besideDoor, 0, depth / 2 + art.beforeDoor)
end

local function spawnNpcs()
	local story = Config.get("Story")
	for id, n in story.npcs do
		local at = Pois.get(n.facility)
		if at then
			local pos = ground(doorSpot(n.facility, at))
			local model = Npc.build(
				folder(),
				CFrame.new(pos) * CFrame.Angles(0, math.rad(180), 0),
				id,
				Palette.Color[n.color] or Palette.Color.Olive
			)
			local root = model.PrimaryPart :: BasePart
			local pp = prompt(root, n.nameKey, "npc.talk")
			pp.Triggered:Connect(function(p)
				-- Phase E8: a conversation when the NPC has one, otherwise a radio bark
				if not dialogue.open(p, id, root) then
					Net.fire(p, "Radio", n.radioKey, n.barks[math.random(1, #n.barks)])
				end
			end)
		end
	end
end

-- grant a collectible to a player (prompt or Studio admin); false when unknown or already collected
function Story.collect(pl: Player, id: string): boolean
	local story = Config.get("Story")
	local c
	for _, x in story.collectibles do
		if x.id == id then
			c = x
		end
	end
	if not c then
		return false
	end
	local prof = data.get(pl)
	if not prof or prof.story.collected[c.id] then
		return false
	end
	prof.story.collected[c.id] = true
	if c.kind == "dogtag" then
		economy.add(pl, "credits", DOGTAG_REWARD, "dogtag")
	elseif c.kind == "beacon" then
		-- Phase E11: all ECHO Beacons unlock the Beacon operator set (award cosmetics)
		local total, have = 0, 0
		for _, b in story.collectibles do
			if b.kind == "beacon" then
				total += 1
				if prof.story.collected[b.id] then
					have += 1
				end
			end
		end
		Net.fire(pl, "Notify", "beacon.progress", { n = have, total = total })
		if have >= total then
			for _, gear in story.beaconSet do
				prof.owned.cosmetics[gear] = true
			end
			Net.fire(pl, "Notify", "beacon.complete")
		end
	end
	Net.fire(pl, "Collected", c.id, c.kind, c.titleKey, c.textKey)
	if c.kind ~= "beacon" and c.kind ~= "part" then -- same filter as Config/Codex
		Net.fire(pl, "Notify", "codex.new", { name = c.titleKey })
	end
	return true
end

local function spawnCollectibles()
	local story = Config.get("Story")
	for _, c in story.collectibles do
		local at = Pois.get(c.poi)
		if at then
			-- spread collectibles around their building so several can share a POI
			local a = (c.slot * 2.399) % (math.pi * 2)
			local pos = ground(at + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22)) + Vector3.new(0, 1, 0)
			local p = Instance.new("Part")
			p.Name = "Collectible_" .. c.id
			p.Anchored, p.CanCollide = true, false
			local look = ({
				dogtag = { Vector3.new(0.6, 0.1, 1), Palette.Color.Steel },
				audiolog = { Vector3.new(1, 0.6, 1.4), Palette.Color.Black },
				part = { Vector3.new(2.4, 1.4, 1.8), Palette.Color.Rust }, -- Old Margaret restoration part
				beacon = { Vector3.new(0.8, 2.2, 0.8), Palette.Color.Amber }, -- Phase E11 ECHO Beacon
			} :: any)[c.kind] or { Vector3.new(1.2, 0.1, 1.6), Palette.Color.White }
			p.Size, p.Color = look[1], look[2]
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(pos) * CFrame.Angles(0, a, 0)
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = Palette.Color.Amber, 6, 0.6
			glow.Parent = p
			p:SetAttribute("CollectibleId", c.id)
			p.Parent = folder()
			local pp = prompt(p, c.titleKey, "collect.prompt", 0.3)
			pp.Triggered:Connect(function(pl)
				Story.collect(pl, c.id)
			end)
		end
	end
end

local function spawnInteractables()
	local story = Config.get("Story")
	for _, s in story.interactables do
		local at = Pois.get(s.poi)
		if at then
			local p = Instance.new("Part")
			p.Name = "Story_" .. s.id
			p.Anchored, p.CanCollide, p.Transparency = true, false, 1
			p.Size = Vector3.new(3, 3, 3)
			p.CFrame = CFrame.new(ground(at + Vector3.new(-14, 0, 0)) + Vector3.new(0, 2, 0))
			p:SetAttribute("InteractId", s.id)
			p.Parent = folder()
			prompt(p, s.locKey, nil, 1)
			p:AddTag("Interactable")
		end
	end
end

function Story:Start()
	-- Codex: the first kill of an infected type unlocks its entry
	zombies.Died:Connect(function(z: any, info: any)
		local pl = info and info.player
		local prof = typeof(pl) == "Instance" and data.get(pl)
		local key = "inf_" .. z.type
		if prof and not prof.story.collected[key] then
			prof.story.collected[key] = true
			if z.cfg.world or z.cfg.tier ~= "normal" then
				Net.fire(pl, "Notify", "codex.new", { name = z.cfg.nameKey })
			end
		end
	end)
	spawnNpcs()
	spawnCollectibles()
	spawnInteractables()
	local story = Config.get("Story")
	playerSvc.Ready:Connect(function(p: Player, prof: any)
		prof.story.seen = prof.story.seen or {}
		if not prof.slot.created then
			return -- H3: an empty slot; the story starts when the player begins one (SaveService)
		end
		if not prof.story.seen.intro then
			prof.story.seen.intro = true
			Net.fire(p, "Cutscene", "intro")
		end
		if not Config.get("Balance").tutorialEnabled then
			prof.story.tutorialDone = true -- tutorial disabled: never shown, counts as done (no reward)
		elseif not prof.story.tutorialDone then
			Net.fire(p, "TutorialState", prof.story.tutorial or "look")
		end
	end)
	Net.on("TutorialStep", function(p: Player, step: string)
		local prof = data.get(p)
		if not prof or prof.story.tutorialDone or not TUTORIAL_STEPS[step] then
			return
		end
		prof.story.tutorial = step
		if step == "done" or step == "skip" then
			prof.story.tutorialDone = true
			if step == "done" then
				economy.add(p, "credits", TUTORIAL_REWARD, "tutorial")
			end
		end
	end)
	missions.Started:Connect(function(id: string, players: { Player })
		radio(players, (story.radio[id] or story.radio.generic).start)
	end)
	missions.Completed:Connect(function(id: string, players: { Player })
		radio(players, (story.radio[id] or story.radio.generic).done)
		local cs = story.missionCutscenes[id]
		if cs then
			for _, p in players do
				Net.fire(p, "Cutscene", cs)
			end
		end
	end)
	log:info("story world ready")
end

return Story
