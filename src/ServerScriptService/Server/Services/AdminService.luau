--!strict
-- Debug/admin console. Only in Studio or for UserIds listed in Balance.adminIds. Commands arrive via the Admin remote.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TextChatService = game:GetService("TextChatService")
local TestCommands = require(Shared.Logic.TestCommands)
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local Frontiers = require(Shared.Logic.Frontiers)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Admin")
local Admin = {}
Admin.Deps = {
	"ChapterService",
	"SiegeService",
	"RuinService",
	"HumanService",
	"FallenService",
	"NemesisService",
	"BloodMoonService",
	"CinematicService",
	"HorrorService",
	"ZombieService",
	"EconomyService",
	"ProgressionService",
	"DayNightService",
	"WeatherService",
	"InventoryService",
	"BossService",
	"PerfService",
	"DataService",
	"FortDefenseService",
	"FortBuildService",
	"SurpriseService",
	"FrontierService",
	"TreasureService",
	"FishingService",
	"TrainingService",
	"VehicleService",
	"WorldProgressionService",
	"ShelterService",
	"AntiExploitService",
	"LandmarkService",
	"EnvironmentService",
	"MissionService",
	"DialogueService",
	"DeathService",
	"CombatService",
	"StoryService",
	"AmmoService",
	"MayhemService",
	"SecretService",
	"ReviveService",
	"SupplyService",
	"MountService",
	"FolkService",
	"CheckpointService",
	"UnderworldService",
	"MiniBossService",
}
local svc: any
local commands: { [string]: (Player, string?, string?) -> string } = {}

function Admin:Init(all)
	svc = all
end

local function allowed(p: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	-- E64: the owner of the published game has every test tool there too
	if
		Config.get("PublicTest").ownerIsAdmin
		and game.CreatorType == Enum.CreatorType.User
		and game.CreatorId == p.UserId
	then
		return true
	end
	for _, id in Config.get("Balance").adminIds or {} do
		if id == p.UserId then
			return true
		end
	end
	return false
end

local function front(p: Player, d: number): Vector3
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart
	return root.Position + root.CFrame.LookVector * d
end

commands.spawn = function(p, id, n)
	local count = tonumber(n) or 1
	for i = 1, count do
		svc.ZombieService.spawn(id :: string, front(p, 25) + Vector3.new(i * 2, 0, 0), { exact = true })
	end
	return "spawned " .. count .. " " .. tostring(id)
end
commands.credits = function(p, n)
	svc.EconomyService.add(p, "credits", tonumber(n) or 1000, "admin")
	return "ok"
end
commands.scrap = function(p, n)
	svc.EconomyService.add(p, "scrap", tonumber(n) or 50, "admin")
	return "ok"
end
commands.course = function(p)
	return tostring(svc.TrainingService.start(p))
end
commands.shelter = function(p, id)
	local ok, why = svc.ShelterService.secure(p, string.upper(id or "SH_B"), true)
	return tostring(ok) .. " " .. tostring(why)
end
-- goto <zone letter | safe house id>: Studio/admin teleport for testing (anti-exploit exempted for the jump)
-- Phase E11: hurt the nearest Black Ledger unit (amount, "x" = as an explosive) to test kills and rewards
commands["ledger"] = function(p, amount, kind)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "?"
	end
	local best, bestD = nil, math.huge
	for _, e in svc.CombatService.all() do
		local d = (e.root.Position - root.Position).Magnitude
		if e.kind == "ledger" and d < bestD then
			best, bestD = e, d
		end
	end
	if not best then
		return "no unit"
	end
	local before = best.model:GetAttribute("Health")
	local _, killed = svc.CombatService.damage(
		best,
		tonumber(amount) or 100,
		{ player = p, weapon = "admin", explosive = kind == "x" }
	)
	if killed then
		-- same payout as WeaponService.onKill
		svc.ProgressionService.addXp(p, best.rewards.xp, "kill")
		svc.EconomyService.add(p, "credits", best.rewards.credits, "kill")
	end
	return ("%s %.2f -> %.2f killed %s"):format(
		best.model.Name,
		before,
		best.model:GetAttribute("Health"),
		tostring(killed)
	)
end

-- Phase E15: hurt <amount>: damage the nearest boss (400 studs) or else the nearest zombie (200 studs)
commands.hurt = function(p, amount)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "?"
	end
	local best, bestD = nil, 200
	for _, e in svc.CombatService.all() do
		local d = (e.root.Position - root.Position).Magnitude
		-- bosses first (a boss within 400 studs beats any nearer zombie), then the nearest zombie
		local isBoss = e.model:GetAttribute("Boss") ~= nil
		local score = if isBoss then d - 1000 else d
		if e.kind == "zombie" and d < (if isBoss then 400 else 200) and score < bestD then
			best, bestD = e, score
		end
	end
	if not best then
		return "nothing near"
	end
	local _, killed =
		svc.CombatService.damage(best, tonumber(amount) or 1000, { player = p, weapon = "admin" })
	return ("%s %d%%%s"):format(
		best.model.Name,
		math.floor((best.model:GetAttribute("Health") or 0) * 100),
		killed and " killed" or ""
	)
end

-- Phase E11: collect a collectible by id, or "beacons" for every ECHO Beacon (prompts can't be driven by test tools)
commands["collect"] = function(p, id)
	if id == "beacons" then
		local n = 0
		for _, c in Config.get("Story").collectibles do
			if c.kind == "beacon" and svc.StoryService.collect(p, c.id) then
				n += 1
			end
		end
		return "beacons " .. n
	end
	return tostring(svc.StoryService.collect(p, id or ""))
end

commands["goto"] = function(p, where)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local key = string.upper(where or "A") -- zone letters / safe-house ids; POI names fall through below
	local zones, target = Config.get("Zones"), nil
	if zones[key] then
		target = Vector3.new(zones[key].center[1], 6, zones[key].center[2])
	else
		for _, sh in Config.get("Shelter").safehouses do
			if sh.id == key then
				local c = zones[sh.zone].center
				target = Vector3.new(c[1] + sh.pos[1], 6, c[2] + sh.pos[2] + sh.d / 2 + 10)
			end
		end
	end
	if not target then
		-- any POI name (landmarks, buildings), case as written in config
		local poi = require(Shared.Logic.Pois).get(where or "")
		if poi then
			-- underground POIs (AEGIS sublevels) keep their floor height
			target = if poi.Y < -5 then poi + Vector3.new(0, 3, 0) else Vector3.new(poi.X, 6, poi.Z + 12)
		end
	end
	if not target and where then
		-- interact markers by id: Armory, Garage, Medical, Workshop, Trader, Range, ...
		local world = Workspace:FindFirstChild("World")
		for _, d in if world then world:GetDescendants() else {} do
			if
				d:IsA("BasePart")
				and string.lower(tostring(d:GetAttribute("InteractId"))) == string.lower(where)
			then
				target = d.Position + Vector3.new(0, 3, 6)
				break
			end
		end
	end
	if not root or not target then
		return "?"
	end
	svc.AntiExploitService.exempt(p, 5)
	root.CFrame = CFrame.new(target)
	return "ok"
end
-- door: toggles the nearest door within 12 studs (same path as the prompt; for scripted tests)
commands.door = function(p)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, bestD = nil, 12
	for _, d in game:GetService("CollectionService"):GetTagged("Door") do
		if root and d:IsA("BasePart") and (d.Position - root.Position).Magnitude < bestD then
			best, bestD = d, (d.Position - root.Position).Magnitude
		end
	end
	if not best then
		return "none"
	end
	local ok, why = svc.ShelterService.toggleDoor(p, best)
	return tostring(ok) .. " " .. tostring(why)
end
commands.power = function(p)
	return tostring(svc.LandmarkService.restorePower(p, nil))
end
-- warmth <n>: set Frostbite warmth (testing the cold); radar: run the Raven radar sweep from anywhere
commands.warmth = function(p, n)
	svc.EnvironmentService.addWarmth(p, -1000)
	svc.EnvironmentService.addWarmth(p, tonumber(n) or 0)
	return "ok"
end
commands.radar = function(p)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ok, why = svc.LandmarkService.radarScan(p, root and root.Position or Vector3.zero)
	return tostring(ok) .. " " .. tostring(why)
end
-- mission <id>: start ignoring level/lock/replay rules; skip: complete the current objective (Phase E8 testing)
commands.mission = function(p, id)
	local ok, why = svc.MissionService.start(p, id or "", true)
	return if ok then "started " .. tostring(id) else "failed " .. tostring(why)
end
-- talk <npc>: open the conversation with a Fort NPC (the same path as its Talk prompt), teleporting next to it
commands.talk = function(p, npc)
	local m = workspace:FindFirstChild("Story") and workspace.Story:FindFirstChild("Npc_" .. tostring(npc))
	local root = m and (m :: Model).PrimaryPart
	if not root or not p.Character then
		return "no npc"
	end
	svc.AntiExploitService.exempt(p, 5)
	p.Character:PivotTo(root.CFrame * CFrame.new(0, 0, -5))
	task.wait(0.3)
	return tostring(svc.DialogueService.open(p, npc, root))
end
-- deathmode <casual|standard|hardcore>: set the server death rules; die: kill yourself (skips the downed state)
commands.deathmode = function(p, m)
	local ok, why = svc.DeathService.setMode(nil, m or "")
	return tostring(ok) .. " " .. tostring(why)
end
commands.die = function(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = 0
	end
	return "ok"
end
commands.skip = function(p)
	return tostring(svc.MissionService.skip(p))
end
-- vfuel <0..1>: fuel of the vehicle you sit in (E31 tests: empty tank, refuel)
commands.vfuel = function(p, n)
	return if svc.VehicleService.adminFuel(p, tonumber(n) or 0) then "ok" else "not in a vehicle"
end
commands.testdrive = function(p, id)
	local ok, why = svc.VehicleService.testDrive(p, string.upper(id or "SEDAN"))
	return tostring(ok) .. " " .. tostring(why)
end
-- Phase E14: same path as the Vehicle Testing Yard prompts: `yard SEDAN`, `yard COBRA`, `yard return`
commands.yard = function(p, id)
	local v = svc.VehicleService
	local ok, why
	if string.lower(id or "") == "return" then
		ok, why = v.yardReturn(p)
	else
		ok, why = v.yardDrive(p, string.upper(id or "SEDAN"))
	end
	return tostring(ok) .. " " .. tostring(why)
end
commands.base = function(p, id, n)
	local prof = svc.DataService.get(p)
	if not prof or not id then
		return "?"
	end
	prof.base[id] = math.clamp(tonumber(n) or 1, 0, 4)
	p:SetAttribute("Base_" .. id, prof.base[id])
	return "ok"
end
commands.xp = function(p, n)
	svc.ProgressionService.addXp(p, tonumber(n) or 500, "admin")
	return "ok"
end
commands.time = function(p, h)
	svc.DayNightService.skipTo(tonumber(h) or 12)
	return "ok"
end
commands.weather = function(p, s)
	svc.WeatherService.set(s or "Clear")
	return "ok"
end
commands.boss = function(p, id)
	svc.BossService.spawn(id or "Abomination", front(p, 50))
	return "boss"
end
-- E30a: secret <id>: finds that easter egg as if its prompt was used (reward, film; the crown plays the finale)
commands.secret = function(p, id)
	return if svc.SecretService.collect(p, id or "")
		then "found " .. tostring(id)
		else tostring(id) .. ": unknown or already found"
end
commands.weapon = function(p, id)
	local key = string.upper(id or "")
	local ok = svc.InventoryService.adminHold(p, key)
	return if ok then key .. " in hand" else key .. " unknown weapon id"
end
-- Phase E15 test commands (also on the Test panel and as chat commands, see docs/PLAYTEST.md)
-- vehicle <id>: any vehicle, spawned in front of you with you in the driver seat (planes: on the runway)
-- car / tank / heli / plane / ...: short names for the same
local VEHICLE_ALIAS: { [string]: string } = {
	car = "SEDAN",
	pickup = "PICKUP",
	bike = "SCOUT",
	jeep = "WOLFHOUND",
	truck = "MULE",
	apc = "BASTION",
	tank = "COBRA",
	heavytank = "TITAN",
	heli = "KESTREL",
	transport = "ALBATROSS",
	gunship = "HORNET_H",
	medevac = "GUARDIAN",
	plane = "SPARROW",
	cargo = "ATLAS",
}
commands.vehicle = function(p, id)
	local key = VEHICLE_ALIAS[string.lower(id or "")] or string.upper(id or "SEDAN")
	local ok, why = svc.VehicleService.testDrive(p, key, true)
	return if ok then key .. " ready" else key .. " failed " .. tostring(why)
end
for alias in VEHICLE_ALIAS do
	commands[alias] = function(p)
		return commands.vehicle(p, alias)
	end
end
-- allweapons: own every weapon (saved like a purchase while the profile saves; Studio profiles are temporary)
commands.allweapons = function(p)
	local prof = svc.DataService.get(p)
	if not prof then
		return "?"
	end
	local n = 0
	for id, w in Config.get("Weapons") do
		if type(w) == "table" and w.category and not prof.owned.weapons[id] then
			prof.owned.weapons[id] = true
			n += 1
		end
	end
	-- E30: and every attachment, to try them in the Gunsmith
	local a = 0
	for id in Config.get("Attachments") do
		if not prof.unlocks["att_" .. id] then
			prof.unlocks["att_" .. id] = true
			a += 1
		end
	end
	svc.InventoryService.refresh(p)
	return "owned +" .. n .. ", attachments +" .. a
end
commands.money = function(p, n)
	return commands.credits(p, n or "10000")
end
-- god: toggle a huge health pool for testing (not saved)
local godSaved: { [Player]: number } = {}
commands.god = function(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return "?"
	end
	if godSaved[p] then
		hum.MaxHealth = godSaved[p]
		hum.Health = hum.MaxHealth
		godSaved[p] = nil
		p:SetAttribute("TestGod", false)
		return "god off"
	end
	godSaved[p] = hum.MaxHealth
	hum.MaxHealth, hum.Health = 1e6, 1e6
	p:SetAttribute("TestGod", true)
	return "god on"
end
-- ammo: full reserve of every ammo type and a full mag in every weapon seen so far (test only)
commands.ammo = function(p)
	local st = svc.AmmoService.get(p)
	for ammoType in Config.get("Ammo") do
		svc.AmmoService.add(p, ammoType, 1e6)
	end
	local weapons = Config.get("Weapons")
	for id in st.mags do
		local w = weapons[id]
		if w then
			st.mags[id] = w.mag
		end
	end
	local held = svc.InventoryService.equippedId(p)
	if held and weapons[held] and weapons[held].kind ~= "melee" then
		st.mags[held] = weapons[held].mag
		svc.AmmoService.push(p, held)
	end
	return "ammo full"
end
commands.item = function(p, id, n)
	return tostring(svc.InventoryService.addItem(p, id or "MEDKIT", math.clamp(tonumber(n) or 1, 1, 50)))
end
commands.perf = function()
	local r = svc.PerfService.report()
	return string.format(
		"frame %.1fms · zombies %d · world parts %d · max vehicle parts %d",
		r.frameMs,
		r.zombies,
		r.worldParts,
		r.maxVehicleParts
	)
end
-- E39: missionbot campaign [steps] | side | status | stop: Studio-only mission test bot (ServerStorage/DevTools)
-- E41: use the nearest vehicle's Refuel / Reload prompt (the test tool cannot press prompt keys)
commands.supplyload = function(p)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	return svc.SupplyService.testLoad(p)
end
-- E42 cpguide <world|off>: point the guide at a world checkpoint; cpgo <world>: stand at it
commands.cpguide = function(p, n)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	svc.CheckpointService.testGuide(p, tonumber(n))
	return "ok"
end
-- E43 uwgo <entranceId | roomId>: stand at an underground entrance (surface) or a room's way up
commands.uwgo = function(p, id)
	local at = svc.UnderworldService.spotOf(tostring(id))
	local c = p.Character
	if not at or not c then
		return "unknown"
	end
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(at + Vector3.new(4, 3.5, 0)))
	return "ok"
end
-- siege: start the Gate Assault at the Fort. E49 siege <world> [Tank | Field]: stand at that world's armoured giant or
-- its tank
commands.siege = function(p, n, part)
	if n == nil then
		return tostring(svc.FortDefenseService.startSiege(true))
	end
	local world = tonumber(n)
	local at = world and svc.SiegeService.spot(world, if part == "Field" then "Field" else "Tank")
	local c = p.Character
	if not world or not at or not c then
		return "unknown"
	end
	commands.worlds(p)
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(at + Vector3.new(14, 5, 0)))
	return "ok"
end
-- E51 ruin <world> [nest | raiders | haven]: stand at one of that world's wrecked places
commands.ruin = function(p, n, part)
	local world = tonumber(n)
	local at = world and svc.RuinService.spot(world, part)
	local c = p.Character
	if not world or not at or not c then
		return "unknown"
	end
	commands.worlds(p)
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(OpenGround.near(at + Vector3.new(0, 0, 44), 10) + Vector3.new(0, 4, 0)))
	return "ok"
end
-- E59 bloodmoon: a red night now (again = back to day); nemesis [head|body|legs|blast|melee|crush]: your enemy comes
commands.bloodmoon = function()
	return if svc.BloodMoonService.toggle() then "red" else "day"
end
commands.nemesis = function(p, trait)
	return svc.NemesisService.summon(p, trait)
end
-- E63 surprise <world> [go | start | win | reset]: the big surprise of a world; go = stand in front of it
commands.surprise = function(p, n, what)
	local world = tonumber(n)
	if not world then
		return "world 1-18"
	end
	if what and what ~= "go" then
		return svc.SurpriseService.test(p, what, world)
	end
	local cf, c = svc.SurpriseService.front(world), p.Character
	if not cf or not c then
		return "no surprise"
	end
	commands.worlds(p)
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(cf.Position, 4)
	end)
	c:PivotTo(cf)
	return "ok"
end
-- E67 / E68 frontier <world> flag|beacon|balloon|board|pier|village|dig|light|zip|race|chute|animal|folk|item: stand at a place of the land behind the
-- old wall (dig = at the hidden treasure, light = light its beacon)
commands.frontier = function(p, n, what)
	local fr, adv, thrills = Config.get("Frontiers"), Config.get("Adventures"), Config.get("Thrills")
	local site, c = Frontiers.ofWorld(fr, tonumber(n) or 1), p.Character
	if not site or not c then
		return "world 1-18"
	end
	if what == "light" then
		return tostring(svc.FrontierService.light(p, site.id))
	end
	local spots: { [string]: { number } } = {
		flag = { fr.spots.flag[1], fr.spots.flag[2] - 5 },
		beacon = { fr.spots.beacon[1], fr.spots.beacon[2] - 7 },
		balloon = { adv.balloon.spot[1] - 9.5, adv.balloon.spot[2] },
		board = { adv.treasure.board[1], adv.treasure.board[2] - 5 },
		village = { fr.spots.villages[1][1] + 30, fr.spots.villages[1][2] + 30 },
		-- E69
		zip = { thrills.zip.tower[1] + 4.4, thrills.zip.tower[2] - 12 },
		race = { thrills.rally.board[1], thrills.rally.board[2] - 5 },
		chute = { thrills.target.spot[1] + 40, thrills.target.spot[2] },
		folk = { Config.get("Folk").spot[1] - 6, Config.get("Folk").spot[2] - 5 }, -- E72
		animal = { Config.get("Animals").meadow.spot[1] - 34, Config.get("Animals").meadow.spot[2] }, -- E71
	}
	local q = spots[what or "flag"] or spots.flag
	local x, z = Frontiers.toWorld(site, q[1], q[2])
	if what == "dig" then
		local h = svc.TreasureService.hunt(site.id)
		if not h or not h.at then
			return "read the map first"
		end
		x, z = h.at.X + 3, h.at.Z
	elseif what == "item" then
		local at = svc.FolkService.keepsake(site.world)
		if not at then
			return "talk to the survivor first"
		end
		x, z = at.X + 4, at.Z
	elseif what == "pier" then
		for _, s in svc.FishingService.spots() do
			if s.world == site.world then
				local at = s.call.CFrame:PointToWorldSpace(Vector3.new(0, 0, 1.6))
				x, z = at.X, at.Z
				break
			end
		end
	end
	commands.worlds(p)
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(Vector3.new(x, 0, z), 4)
	end)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { c }
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -70, 0), params)
	-- chute = 150 studs up in the air beside the painted target
	c:PivotTo(CFrame.new(x, (hit and hit.Position.Y or 0) + (if what == "chute" then 150 else 3.2), z))
	return "ok"
end
-- E72 folk <world> <step>: jump to a step of a survivor's story (new, lost, found, hunt, hunted, letter, friend)
commands.folk = function(p, n, step)
	return tostring(svc.FolkService.test(p, tonumber(n) or 1, step or "new"))
end
-- E71 animal <kind> | all | off: tame and ride one, tame all eighteen, get off
commands.animal = function(p, kind)
	local prof, cfg = svc.DataService.get(p), Config.get("Animals")
	if not prof then
		return "no profile"
	end
	if kind == "off" then
		svc.MountService.off(p)
		return "ok"
	end
	prof.story.animals = prof.story.animals or {}
	for _, id in cfg.order do
		if kind == "all" or kind == id then
			prof.story.animals[id] = true
		end
	end
	return if kind == "all" then "ok" else tostring(svc.MountService.call(p, kind or ""))
end
-- E61 basebuild all [1-3] | hurt | wreck | clear | go <plot>: the base you can build (go = stand at a plot's board)
commands.basebuild = function(p, what, arg)
	if what ~= "go" then
		return svc.FortBuildService.test(p, what, arg)
	end
	local at, c = svc.FortBuildService.place(arg), p.Character
	if not at or not c then
		return "no such plot"
	end
	svc.AntiExploitService.exempt(p, 4)
	c:PivotTo(
		at
			* CFrame.new(0, 1, if string.sub(arg or "yard1", 1, 4) == "yard" then -4 else 4)
			* CFrame.Angles(0, if string.sub(arg or "yard1", 1, 4) == "yard" then math.pi else 0, 0)
	)
	return "ok"
end
-- E58 fallen [go]: four bodies in front of you, two of them only pretend; go [dead] = stand next to the closest pretender
-- (or real corpse)
commands.fallen = function(p, where, dead)
	if where == "go" then
		local at = svc.FallenService.closest(p, dead ~= "dead")
		local c = p.Character
		if not at or not c then
			return "none"
		end
		svc.AntiExploitService.exempt(p, 4)
		c:PivotTo(CFrame.lookAt(at + Vector3.new(0, 3, 4.5), at + Vector3.new(0, 3, 0)))
		return "ok"
	end
	return "bodies " .. svc.FallenService.test(p)
end
-- E48 nofilms: mark every story film as seen (test travel without films; Pause > Story still replays them)
commands.nofilms = function(p)
	svc.CinematicService.markAll(p)
	return "films skipped"
end
-- E48 horror <world> [Gate | Entry | Hall | Side | Vault | Den]: unlock the worlds and stand at that horror place
commands.horror = function(p, n, part)
	local world = tonumber(n)
	local where = if type(part) == "string" then part else "Gate"
	local at = world and svc.HorrorService.spot(world, where)
	local c = p.Character
	if not world or not at or not c then
		return "unknown"
	end
	commands.worlds(p)
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(at + Vector3.new(0, 3.5, 0)))
	return "ok"
end
-- E44 mbgo <lairId>: stand 30 studs from a mini-boss lair (it wakes); mb <lairId> [reset | kill]: its state
commands.mbgo = function(p, id)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local at = svc.MiniBossService.spotOf(tostring(id))
	local c = p.Character
	if not at or not c then
		return "unknown"
	end
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(at + Vector3.new(30, 4, 0)))
	return "ok"
end
commands.mb = function(p, id, what)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local lair = tostring(id)
	if what == "reset" then
		svc.MiniBossService.reset(lair)
	elseif what == "kill" then
		local z = svc.MiniBossService.mobOf(lair)
		if not z then
			return "not awake"
		end
		svc.CombatService.damage(z.entity, 1e6, { player = p, weapon = "admin", pos = z.root.Position })
	end
	local z = svc.MiniBossService.mobOf(lair)
	return string.format(
		"%s %s%s",
		lair,
		svc.MiniBossService.state(lair),
		if z then " " .. tostring(z.model:GetAttribute("ZombieType")) else ""
	)
end
-- uwuse: what holding the nearest entrance / way-up prompt does (the test tool cannot hold prompts)
commands.uwuse = function(p)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "no character"
	end
	local best, bestD = nil, 14
	for _, d in workspace:GetDescendants() do
		if
			d:IsA("ProximityPrompt")
			and d.Name == "UnderworldPrompt"
			and d.Parent
			and d.Parent:IsA("BasePart")
		then
			local dist = ((d.Parent :: BasePart).Position - root.Position).Magnitude
			if dist < bestD then
				best, bestD = d, dist
			end
		end
	end
	if not best then
		return "no entrance within 14 studs"
	end
	return tostring(svc.UnderworldService.testUse(p, (best :: ProximityPrompt).Parent :: BasePart))
end
-- cpuse <world>: what holding the flag's prompt does (the test tool cannot hold prompts)
commands.cpuse = function(p, n, kind)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	return tostring(svc.CheckpointService.use(p, tonumber(n) or 1, kind))
end
-- cpsaved: the saved checkpoint in the profile
-- E64: what this player plays with now, and what would be written to the save
commands.testmode = function(p)
	local live, saved = svc.DataService.get(p), svc.DataService.saved(p)
	local function line(x: any): string
		local guns = 0
		for _ in x.owned.weapons do
			guns += 1
		end
		return string.format("level %d, %d credits, %d weapons", x.level, x.credits, guns)
	end
	return string.format(
		"test=%s | now: %s | saved: %s",
		tostring(svc.DataService.inTest(p)),
		line(live),
		line(saved)
	)
end
commands.cpsaved = function(p)
	local prof = svc.DataService.get(p)
	local c = prof and prof.checkpoint
	return c and string.format("world %s at %.0f %.0f %.0f", tostring(c.world), c.x, c.y, c.z) or "none"
end
commands.cpgo = function(p, n, kind)
	commands.worlds(p)
	local at = svc.CheckpointService.spotOf(tonumber(n) or 1, kind)
	local c = p.Character
	if not at or not c then
		return "no checkpoint"
	end
	svc.AntiExploitService.exempt(p, 5)
	pcall(function()
		p:RequestStreamAroundAsync(at, 4)
	end)
	c:PivotTo(CFrame.new(at + Vector3.new(5, 3, 0)))
	return "ok"
end

-- E40: check the downed flow alone in Studio (normally a downed state needs a second player)
commands.downme = function(p, what)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local on = what ~= "off"
	svc.ReviveService.testDown(p, on)
	return if on then "downed (solo test on; 'downme off' ends it)" else "solo test off"
end

commands.missionbot = function(p, what, arg)
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local Bot = require(game:GetService("ServerStorage").DevTools.MissionBot) :: any
	if what == "status" then
		local r = Bot.status()
		return string.format(
			"%s · %s · pass %d fail %d warn %d",
			r.running and "running" or "idle",
			r.current,
			r.pass,
			r.fail,
			r.warn
		)
	elseif what == "stop" then
		Bot.stop()
		return "stopping"
	elseif what == "side" then
		local ids = {}
		local inCampaign: { [string]: boolean } = {}
		for _, w in Config.get("Campaign").worlds do
			for _, id in w.required do
				inCampaign[id] = true
			end
		end
		for id in Config.get("Missions") do
			if not inCampaign[id] then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		task.spawn(Bot.side, svc, p, ids)
		return "side missions: " .. #ids
	end
	task.spawn(Bot.campaign, svc, p, tonumber(arg))
	return "campaign bot started"
end
-- E38: perfsys [seconds]: ms per second spent in each profiled server system over the next few seconds
commands.perfsys = function(_p, secs)
	local Profile = require(ReplicatedStorage.Shared.Util.Profile)
	local n = math.clamp(tonumber(secs) or 5, 1, 30)
	Profile.take()
	task.wait(n)
	local t = Profile.take()
	local rows = {}
	for name, sec in t do
		table.insert(rows, { name, sec * 1000 / n })
	end
	table.sort(rows, function(a, b)
		return a[2] > b[2]
	end)
	local parts = {}
	for i = 1, math.min(10, #rows) do
		table.insert(parts, string.format("%s %.1f", rows[i][1], rows[i][2]))
	end
	local line = "perfsys ms/s: " .. table.concat(parts, " · ")
	print(line)
	return line
end
commands.dawn = function(p)
	local prof = svc.DataService.get(p)
	if prof then
		prof.story.ending = prof.story.ending ~= "" and prof.story.ending or "seal"
		prof.story.endings[prof.story.ending] = true
	end
	return "dawn unlocked"
end
commands.clear = function()
	for _, z in svc.ZombieService.all() do
		svc.ZombieService.despawn(z)
	end
	return "cleared"
end
-- Phase E16 fun: golden runner near you, a power-up in front of you (ammo|bounty|airstrike|medic), any cutscene
commands.golden = function(p)
	return if svc.MayhemService.spawnGolden(p)
		then "golden runner spawned"
		else "no spot: stand outside the Fort, in a region or the countryside"
end
commands.drop = function(p, kind)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "no character"
	end
	local k = if kind and Config.get("Mayhem").drops.kinds[kind] then kind else nil
	local part = svc.MayhemService.drop(k, root.Position + root.CFrame.LookVector * 10)
	return if part then "dropped " .. tostring(part:GetAttribute("Drop")) else "too many drops"
end
-- Phase E20. eco <world> [tier]: one of every creature of that world in a row in front of you (they attack!)
commands.eco = function(p, n, tier)
	local w = Config.get("Ecosystems").worlds[tonumber(n) or 0]
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not w or not root then
		return "eco <1-20> [normal | special | miniboss]"
	end
	local k = 0
	for _, c in w.creatures do
		if not tier or c.tier == tier then
			k += 1
			local at = root.CFrame * CFrame.new((k - 4.5) * 8, 0, -38)
			svc.ZombieService.spawn(c.id, at.Position, { exact = true })
		end
	end
	return k .. " creatures of world " .. w.id
end
-- trial <world> | trial leave | trial skip
commands.trial = function(p, what)
	if what == "leave" then
		return tostring(svc.TrialService.leave(p))
	elseif what == "skip" then
		return svc.TrialService.skip()
	end
	local ok, why = svc.TrialService.enter(p, tonumber(what) or 0, true)
	return tostring(ok) .. " " .. tostring(why or "")
end
-- worlds: unlock every world for this save (testing)
-- worlds [n]: open worlds 1..n (default all 20); worlds already open stay open (E26: test a locked world n+1)
commands.worlds = function(p, upTo)
	local prof = svc.DataService.get(p)
	if not prof then
		return "no profile"
	end
	local save = prof.story.worlds or {}
	save.unlocked, save.completed = save.unlocked or {}, save.completed or {}
	local last = Config.get("Campaign").finalWorld -- E29: the game ends at world 18
	local n = math.clamp(math.floor(tonumber(upTo) or last), 1, last)
	for i = 1, n do
		save.unlocked[i] = true
	end
	prof.story.worlds = save
	svc.WorldProgressionService.refresh(p)
	return if n == last then "all worlds unlocked" else "worlds 1-" .. n .. " unlocked"
end
-- killnear <n> [x]: kill the n nearest enemies (infected and armed people) as you (streak / multi-kill test); x = as an explosion (body fling)
commands.killnear = function(p, n, kind)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "no character"
	end
	local list = {}
	local function near(e: any): boolean -- E58: "near" used to mean the whole map
		return (e.root.Position - root.Position).Magnitude < 220
	end
	for _, z in svc.ZombieService.all() do
		if z.state ~= "Dead" and near(z) then
			table.insert(list, z)
		end
	end
	for _, u in svc.HumanService.units() do -- E51: armed enemies too
		if u.entity and u.state ~= "Dead" and near(u) then
			table.insert(list, u)
		end
	end
	table.sort(list, function(a, b)
		return (a.root.Position - root.Position).Magnitude < (b.root.Position - root.Position).Magnitude
	end)
	local count = math.clamp(tonumber(n) or 1, 1, 25)
	local killed = 0
	for i = 1, math.min(count, #list) do
		local z = list[i]
		local _, dead = svc.CombatService.damage(z.entity, 1e6, {
			player = p,
			weapon = "admin",
			explosive = kind == "x",
			headshot = kind == "h",
			pos = if kind == "x" then z.root.Position + Vector3.new(0, -2, 3) else root.Position,
		})
		if dead then
			killed += 1
		end
		task.wait(0.15)
	end
	return "killed " .. killed
end
-- cs <id> plays a scene; cs boss_reveal <BossId> stages a reveal 30 studs in front of you
commands.cs = function(p, id, subject)
	if not id or not Config.get("Story").cutscenes[id] then
		return "unknown cutscene"
	end
	if id == "boss_reveal" then
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local zc = Config.get("Zombies")[subject or ""]
		if not root or not zc then
			return "cs boss_reveal <BossId>"
		end
		Net.fire(p, "Cutscene", id, root.Position + root.CFrame.LookVector * 30, subject, zc.scale)
	else
		Net.fire(p, "Cutscene", id)
	end
	return "playing " .. id
end
-- H2: chapter state | start | new | leave | next (sets the flag of the next goal) | go <mark> | flag <flag>
commands.chapter = function(p, what, arg)
	local ch = svc.ChapterService
	if what == "leave" then
		return tostring(ch.leave(p))
	elseif what == "go" then
		return tostring(ch.go(p, arg or "Start"))
	elseif what == "flag" then
		return tostring(ch.setFlag(p, arg or ""))
	elseif what == "state" then
		local s = ch.sessionOf(p)
		if not s then
			return "no story"
		end
		local list, docs, loot = {}, 0, 0
		for k in s.state.flags do
			table.insert(list, k)
		end
		for _ in s.state.docs do
			docs += 1
		end
		for _ in s.state.loot do
			loot += 1
		end
		table.sort(list)
		return string.format(
			"%s | docs %d loot %d safe %s",
			table.concat(list, " "),
			docs,
			loot,
			tostring(s.state.safe)
		)
	elseif what == "next" then
		local s = ch.sessionOf(p)
		local goal = s and require(Shared.Logic.Chapter).goal(s.def, s.state)
		if not goal then
			return "?"
		end
		ch.go(p, goal.mark)
		return goal.id .. " " .. tostring(ch.setFlag(p, goal.flag))
	end
	local ok, why = ch.start(p, arg or "Station", what == "new")
	return if ok then "ok" else tostring(why)
end
commands.heal = function(p)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h.Health = h.MaxHealth
	end
	return "ok"
end

-- E46: the commands every player may use (Config/PublicTest), with a per-player cooldown; vehicle aliases (car,
-- tank ...) count as "vehicle". Returns the cooldown key, or nil when the command is admin-only.
local publicLast: { [Player]: { [string]: number } } = {}
local function publicKey(cmd: any): string?
	local pt = Config.get("PublicTest")
	if not pt.enabled or type(cmd) ~= "string" then
		return nil
	end
	local key = if VEHICLE_ALIAS[cmd] then "vehicle" else cmd
	return if pt.commands[key] then key else nil
end

local function run(player: Player, cmd: any, a: any, b: any)
	if not allowed(player) then
		local key = publicKey(cmd)
		if not key then
			log:warn("%s tried admin command %s", player.Name, tostring(cmd))
			return
		end
		local last = publicLast[player] or {}
		publicLast[player] = last
		local now = os.clock()
		local wait = Config.get("PublicTest").commands[key :: string] - (now - (last[key :: string] or -1e9))
		if wait > 0 then
			Net.fire(player, "Notify", "test.cooldown", { s = math.ceil(wait) })
			return
		end
		last[key :: string] = now
	end
	local fn = commands[cmd]
	if fn then
		local result = fn(player, a, b)
		log:info("%s: %s %s %s -> %s", player.Name, cmd, tostring(a), tostring(b), result)
		-- Phase E15: echo the result to the tester (Test panel / chat commands)
		Net.fire(player, "Notify", "test.result", { cmd = cmd, result = tostring(result) })
	else
		Net.fire(player, "Notify", "test.unknown", { cmd = tostring(cmd) })
	end
end

function Admin:Start()
	-- Phase E15: testers (Studio, or Balance.adminIds) get the Test panel and the chat commands on their client
	local function mark(p: Player)
		p:SetAttribute("Tester", allowed(p))
		-- E46: everyone else gets the weapons / vehicles part of the Test panel (Config/PublicTest)
		p:SetAttribute("PublicTester", not allowed(p) and Config.get("PublicTest").enabled)
	end
	Players.PlayerAdded:Connect(mark)
	for _, p in Players:GetPlayers() do
		mark(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		godSaved[p] = nil
		publicLast[p] = nil
	end)
	Net.on("Admin", run)
	-- Phase E15: legacy-chat places have no TextChatCommands, so read tester chat lines here (Logic/TestCommands).
	-- On TextChatService places the client handles them (TestPanelController) and this stays off (no double runs).
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		local function hook(p: Player)
			p.Chatted:Connect(function(text: string)
				Admin.chat(p, text)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, p in Players:GetPlayers() do
			hook(p)
		end
	end
end

-- one tester chat line: "/tank", "/weapon KODIAK", "/test" ... (returns what it did, for the spec / logs)
function Admin.chat(player: Player, text: string): string?
	if not allowed(player) then
		return nil
	end
	local word = TestCommands.panelWord(text)
	if word then
		-- the client opens the Test panel when this attribute changes
		player:SetAttribute("TestPanelWord", word)
		player:SetAttribute("TestPanelOpen", ((player:GetAttribute("TestPanelOpen") :: number?) or 0) + 1)
		return "panel"
	end
	local cmd, x, y = TestCommands.parse(text)
	if cmd then
		run(player, cmd, x, y)
	end
	return cmd
end

return Admin
