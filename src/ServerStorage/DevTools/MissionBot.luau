--!strict
-- E39 (owner: "check all missions if I can do them"): Studio-only mission test bot. It plays the campaign the way a
-- player does, in order, from the server's own "next step" (the gold guide), through the real game paths:
--   reach      -> teleports onto the ground at the objective place
--   collect    -> walks to each pickup the mission spawned and uses its prompt (same signal as pressing E)
--   interact   -> finds the real prompt in the world (fails if there is none or it is disabled) and uses it
--   kill       -> spawns the required infected near the player and kills them with player-credited damage
--   defend / restore -> stands in the area, kills the waves; timers run faster (MissionService.testTimeScale)
--   escort     -> walks the survivor to the destination in hops (the survivor follows like in play)
--   convoy     -> stays beside the truck and clears infected in its way
--   destroy    -> damages each nest with explosive-type damage
--   rescue     -> winches each rooftop survivor (simulated winch: SIMULATED in the report)
--   deliver    -> returns to the Fort
--   boss       -> uses the lair prompt, then damages the boss until it falls
-- It also checks what a player would trip on: no prompt, a pickup buried under the ground, a mission that cannot be
-- started when the guide asks for it. Lives in ServerStorage: never sent to clients, only reachable through the
-- Studio admin console (AdminService "missionbot").
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)

local Bot = {}

type Report =
	{ lines: { string }, pass: number, fail: number, warn: number, running: boolean, current: string }
local report: Report = { lines = {}, pass = 0, fail = 0, warn = 0, running = false, current = "" }
local stopFlag = false

local function say(line: string)
	table.insert(report.lines, line)
	print("[Bot] " .. line)
end

function Bot.status(): Report
	return report
end

function Bot.stop()
	stopFlag = true
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function groundAt(svc: any, pos: Vector3): Vector3
	local params = svc.CombatService.rayParams({
		Workspace:FindFirstChild("Zombies") :: Instance,
		Workspace:FindFirstChild("Vehicles") :: Instance,
	})
	local from = pos + Vector3.new(0, if pos.Y < -1 then 6 else 120, 0)
	local hit = Workspace:Raycast(from, Vector3.new(0, -260, 0), params)
	return if hit then hit.Position else pos
end

local function tp(svc: any, p: Player, pos: Vector3)
	local ch = p.Character
	if not ch then
		return
	end
	svc.AntiExploitService.exempt(p, 6)
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
		task.wait(0.2)
	end
	ch:PivotTo(CFrame.new(groundAt(svc, pos) + Vector3.new(0, 3.5, 0)))
end

-- kills infected near a point with damage credited to the player (as if they shot them)
local function clearAround(svc: any, p: Player, pos: Vector3, radius: number)
	for _, z in svc.ZombieService.all() do
		if z.entity and z.root and z.root.Parent and (z.root.Position - pos).Magnitude <= radius then
			if not svc.BossService.activeOf(z.type) then
				svc.CombatService.damage(z.entity, 1e6, { player = p, weapon = "BOT", pos = pos })
			end
		end
	end
end

local function findInteract(id: string, near: Vector3?): BasePart?
	local best, bd = nil, math.huge
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == id
			and part:IsDescendantOf(Workspace)
		then
			local d = if near then (part.Position - near).Magnitude else 0
			if d < bd then
				best, bd = part, d
			end
		end
	end
	return best
end

local function usePrompt(svc: any, p: Player, part: BasePart, id: string): string?
	local pp = part:FindFirstChildOfClass("ProximityPrompt")
	if not pp then
		return "no prompt on " .. id
	end
	if not pp.Enabled then
		return "prompt disabled on " .. id
	end
	tp(svc, p, part.Position + Vector3.new(0, 0, 4))
	task.wait(0.3)
	svc.InteractService.Interacted:Fire(p, id, part)
	return nil
end

local function current(run: any): any?
	return run and run.state.objectives[run.state.index]
end

-- one action for the current objective; returns a problem string when it cannot be done
local function act(svc: any, p: Player, run: any, o: any): string?
	local kind = o.kind
	local poi = o.poi and Pois.get(o.poi)
	if o.poi and not poi then
		return "unknown place " .. tostring(o.poi)
	end
	if kind == "reach" then
		tp(svc, p, poi :: Vector3)
	elseif kind == "collect" then
		local any = false
		for _, item in table.clone(run.items) do
			if
				typeof(item) == "Instance"
				and item:IsA("BasePart")
				and item:GetAttribute("InteractId") == "MissionItem"
			then
				any = true
				-- a player must be able to stand next to it: not inside a wall, a rock or the terrain
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Exclude
				op.FilterDescendantsInstances = { item }
				local solid = 0
				for _, hit in Workspace:GetPartBoundsInBox(item.CFrame, item.Size * 0.6, op) do
					if hit.CanCollide and hit.Transparency < 1 then
						solid += 1
					end
				end
				-- terrain: the surface straight above must not be higher than the pickup
				local terrainOnly = RaycastParams.new()
				terrainOnly.FilterType = Enum.RaycastFilterType.Include
				terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
				local top = Workspace:Raycast(
					item.Position + Vector3.new(0, 40, 0),
					Vector3.new(0, -40, 0),
					terrainOnly
				)
				if top and top.Position.Y > item.Position.Y + 0.3 then
					solid += 1
				end
				if solid > 0 then
					say(
						string.format(
							"  WARN %s: a pickup is inside a wall, rock or the ground",
							run.state.id
						)
					)
					report.warn += 1
				end
				local why = usePrompt(svc, p, item, "MissionItem")
				if why then
					return why
				end
				task.wait(0.2)
			end
		end
		if not any then
			return "no pickups spawned"
		end
	elseif kind == "interact" then
		-- facility: "Descend<k>" is reached by the lift prompt "Elevator<k>"
		local lift = string.match(o.id, "^Descend(%d)$")
		local promptId = if lift then "Elevator" .. lift else o.id
		local part = findInteract(promptId, poi)
		if not part then
			return "no prompt in the world for " .. tostring(promptId)
		end
		return usePrompt(svc, p, part, promptId)
	elseif kind == "kill" then
		local at = poi
		if not at and o.zone then
			local z = Config.get("Zones")[o.zone]
			at = z and Vector3.new(z.center[1], 0, z.center[2])
		end
		if at then
			tp(svc, p, at)
			task.wait(0.3)
		end
		local root = rootOf(p)
		if not root then
			return "no character"
		end
		local need = (o.n or 1) - run.state.count
		for i = 1, math.max(1, need) do
			-- the bot kills far faster than a player; when the active-zombie cap is full, wait for bodies to clear
			local z
			for _ = 1, 40 do
				z = svc.ZombieService.spawn(
					o.zombie or "Walker",
					root.Position + Vector3.new(10 + i * 2, 0, 6),
					{ exact = true }
				)
				if z then
					break
				end
				task.wait(0.5)
			end
			if not z then
				return "could not spawn " .. tostring(o.zombie or "Walker")
			end
			task.wait(0.05)
			svc.CombatService.damage(z.entity, 1e6, { player = p, weapon = "BOT", pos = root.Position })
		end
	elseif kind == "defend" or kind == "restore" then
		tp(svc, p, poi :: Vector3)
		clearAround(svc, p, poi :: Vector3, 120)
	elseif kind == "escort" then
		local e = run.escort
		if not e then
			return "no escort spawned"
		end
		local root = rootOf(p)
		if root then
			local to = e.to :: Vector3
			local flat = Vector3.new(to.X - root.Position.X, 0, to.Z - root.Position.Z)
			local step = if flat.Magnitude > 40 then flat.Unit * 40 else flat
			tp(svc, p, root.Position + step)
			clearAround(svc, p, e.root.Position, 60)
		end
	elseif kind == "convoy" then
		local c = run.convoy
		if not c then
			return "no convoy truck"
		end
		local pos = c.v.chassis.Position
		tp(svc, p, pos + Vector3.new(14, 0, 0))
		clearAround(svc, p, pos, 80)
	elseif kind == "destroy" then
		if #run.nests == 0 then
			return "no nests spawned"
		end
		for _, nest in table.clone(run.nests) do
			tp(svc, p, nest.root.Position + Vector3.new(10, 0, 0))
			svc.CombatService.damage(nest, 1e6, { player = p, weapon = "BOT", explosive = true })
		end
	elseif kind == "rescue" then
		local any = false
		for _, m in table.clone(run.items) do
			if typeof(m) == "Instance" and m:HasTag("WinchTarget") then
				any = true
				svc.VehicleService.Winched:Fire(p, m)
			end
		end
		if not any then
			return "no survivors spawned"
		end
		say(
			"  SIMULATED " .. run.state.id .. ": rooftop winch (needs a helicopter with a winch in real play)"
		)
	elseif kind == "deliver" then
		tp(svc, p, Pois.get("command") :: Vector3)
	elseif kind == "boss" then
		return Bot.fightBoss(svc, p, o.boss)
	elseif kind == "puzzle" then
		return Bot.puzzle(svc, p, run, o.id)
	else
		return "unknown objective kind " .. tostring(kind)
	end
	return nil
end

-- facility puzzles, solved the way a player does (try lockers, read the clue, repeat the code)
function Bot.puzzle(svc: any, p: Player, run: any, id: string): string?
	local fac = svc.FacilityService
	local st = fac.puzzleOf(run)
	local function all(promptId: string): { BasePart }
		local out = {}
		for _, part in CollectionService:GetTagged("Interactable") do
			if
				part:IsA("BasePart")
				and part:GetAttribute("InteractId") == promptId
				and part:IsDescendantOf(Workspace)
			then
				table.insert(out, part)
			end
		end
		return out
	end
	if id == "keycard" then
		local lockers = all("CryoLocker")
		if #lockers == 0 then
			return "no cryo lockers"
		end
		for _, l in lockers do
			if st.hasCard then
				break
			end
			local why = usePrompt(svc, p, l, "CryoLocker")
			if why then
				return why
			end
			task.wait(0.3)
		end
		local reader = all("CryoReader")[1]
		if not reader then
			return "no card reader"
		end
		return usePrompt(svc, p, reader, "CryoReader")
	elseif id == "power" then
		local clue = all("PowerClue")[1]
		if not clue then
			return "no clue panel"
		end
		local why = usePrompt(svc, p, clue, "PowerClue")
		if why or not st.target then
			return why or "no breaker pattern"
		end
		for _, b in all("Breaker") do
			local i = b:GetAttribute("Index")
			if typeof(i) == "number" and st.switches[i] ~= st.target[i] then
				why = usePrompt(svc, p, b, "Breaker")
				if why then
					return why
				end
				task.wait(0.2)
			end
		end
		return nil
	elseif id == "hack" then
		local term = all("HackTerminal")[1]
		if not term then
			return "no hack terminal"
		end
		local why = usePrompt(svc, p, term, "HackTerminal")
		if why or not st.hack then
			return why or "the terminal gave no code"
		end
		local seq = st.hack.seq
		task.wait(Config.get("Facility").hackShowSeconds + 0.3)
		if not fac.submitHack(p, seq) then
			return "the right code was refused"
		end
		return nil
	end
	return "unknown puzzle " .. id
end

function Bot.fightBoss(svc: any, p: Player, bossId: string): string?
	local b = svc.BossService.activeOf(bossId)
	if not b then
		local arenaId
		for id, a in svc.BossService.ARENAS do
			if a.boss == bossId then
				arenaId = id
			end
		end
		if not arenaId then
			return "no lair prompt for boss " .. bossId
		end
		local part = findInteract(arenaId, nil)
		if not part then
			return "lair prompt " .. arenaId .. " is not in the world"
		end
		local why = usePrompt(svc, p, part, arenaId)
		if why then
			return why
		end
		task.wait(2)
		b = svc.BossService.activeOf(bossId)
		if not b then
			return "the lair prompt did not start " .. bossId .. " (gate refused?)"
		end
	end
	local t0 = os.clock()
	while b and b.z and b.z.entity and b.z.entity.alive() and os.clock() - t0 < 60 do
		svc.CombatService.damage(
			b.z.entity,
			2500,
			{ player = p, weapon = "BOT", explosive = true, pos = b.z.root.Position, headshot = true }
		)
		task.wait(0.25)
		b = svc.BossService.activeOf(bossId)
	end
	if b and b.z and b.z.entity and b.z.entity.alive() then
		return "boss " .. bossId .. " still alive after 60 s of damage"
	end
	return nil
end

-- plays one mission; returns true when the profile marks it done
function Bot.play(svc: any, p: Player, id: string, timeout: number?): boolean
	local missions, data = svc.MissionService, svc.DataService
	report.current = id
	local already = missions.runOf(p)
	local ok, why = true, nil
	if not (already and already.state.id == id) then
		ok, why = missions.start(p, id)
	end
	if not ok then
		say(string.format("  WARN %s: a player could not start it (%s); forced", id, tostring(why)))
		report.warn += 1
		ok, why = missions.start(p, id, true)
		if not ok then
			say(string.format("FAIL %s: does not start (%s)", id, tostring(why)))
			report.fail += 1
			return false
		end
	end
	local t0 = os.clock()
	local lastIndex, since = 0, os.clock()
	local problem: string? = nil
	while not stopFlag do
		local run = missions.runOf(p)
		if not run then
			break
		end
		local o = current(run)
		if not o then
			task.wait(0.3)
			continue
		end
		if run.state.index ~= lastIndex then
			lastIndex, since, problem = run.state.index, os.clock(), nil
		end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health < hum.MaxHealth * 0.5 then
			hum.Health = hum.MaxHealth
		end
		problem = act(svc, p, run, o)
		if problem and os.clock() - since > 8 then
			break
		end
		if os.clock() - since > (timeout or 150) then
			problem = string.format(
				"objective %d (%s) did not finish in %d s",
				run.state.index,
				o.kind,
				timeout or 150
			)
			break
		end
		task.wait(if o.kind == "escort" then 0.35 else 0.8)
	end
	local prof = data.get(p)
	local done = prof and prof.story.missions[id] ~= nil
	if done then
		report.pass += 1
		say(string.format("PASS %s (%.0f s)", id, os.clock() - t0))
	else
		report.fail += 1
		local run = missions.runOf(p)
		local o = current(run)
		say(
			string.format(
				"FAIL %s at objective %s (%s): %s",
				id,
				run and tostring(run.state.index) or "?",
				o and o.kind or "?",
				tostring(problem or (run and run.state.reason) or "failed")
			)
		)
		if run then
			missions.abandon(p)
		end
	end
	return done
end

-- plays the campaign from the player's current progress, in order, as the guide asks
function Bot.campaign(svc: any, p: Player, maxSteps: number?)
	report = { lines = {}, pass = 0, fail = 0, warn = 0, running = true, current = "" }
	stopFlag = false
	svc.MissionService.testTimeScale = 8
	local camp = svc.WorldProgressionService
	local tried: { [string]: number } = {}
	for _ = 1, maxSteps or 200 do
		if stopFlag then
			break
		end
		local step = camp.nextStep(p)
		if not step then
			say("campaign: no next step (finished or waiting)")
			break
		end
		local key = step.kind .. ":" .. tostring(step.id or step.boss or step.world)
		tried[key] = (tried[key] or 0) + 1
		if tried[key] > 2 then
			say("STOP: stuck on " .. key .. " (world " .. tostring(step.world) .. ")")
			break
		end
		if step.kind == "mission" then
			say(string.format("world %d · mission %s", step.world, step.id))
			Bot.play(svc, p, step.id)
		elseif step.kind == "boss" then
			say(string.format("world %d · final boss %s", step.world, tostring(step.boss)))
			local why = Bot.fightBoss(svc, p, step.boss)
			if why then
				report.fail += 1
				say("FAIL boss " .. tostring(step.boss) .. ": " .. why)
			end
			task.wait(3)
		elseif step.kind == "checkpoint" then
			-- E42: after a mission the guide sends the player to the world's flag: stand there and use it
			say(string.format("world %d · checkpoint", step.world))
			local at = svc.CheckpointService.spotOf(step.world)
			if at then
				tp(svc, p, at + Vector3.new(4, 0, 0))
				task.wait(1)
			end
			if at and svc.CheckpointService.use(p, step.world) then
				report.pass += 1
				say("PASS checkpoint " .. step.world)
			else
				report.fail += 1
				say("FAIL checkpoint " .. step.world .. ": could not be used")
			end
		else
			say("STOP: step kind " .. step.kind .. " (world " .. tostring(step.world) .. ") not automated")
			break
		end
		task.wait(1)
	end
	svc.MissionService.testTimeScale = 1
	report.running = false
	say(string.format("DONE pass %d · fail %d · warnings %d", report.pass, report.fail, report.warn))
end

-- side missions (not on the campaign path), each started directly
function Bot.side(svc: any, p: Player, ids: { string })
	report = { lines = {}, pass = 0, fail = 0, warn = 0, running = true, current = "" }
	stopFlag = false
	svc.MissionService.testTimeScale = 8
	for _, id in ids do
		if stopFlag then
			break
		end
		say("side · " .. id)
		Bot.play(svc, p, id)
		task.wait(1)
	end
	svc.MissionService.testTimeScale = 1
	report.running = false
	say(string.format("DONE pass %d · fail %d · warnings %d", report.pass, report.fail, report.warn))
end

return Bot
