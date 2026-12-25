--!strict
-- Decides when/where/what to spawn. Echo Director pacing (BuildUp/Peak/Relief), per-player proximity activation,
-- zone threat + night rules, frame-time-aware caps and cleanup of far-away idle zombies.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Director = require(Shared.Logic.Director)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Director")
local Spawner = {}
Spawner.Deps = {
	"ZombieService",
	"CombatService",
	"DayNightService",
	"ZoneService",
	"AmmoService",
	"InventoryService",
	"WorldService",
}

local zs, combat, daynight, zones, ammo, inv: any
local state = Director.new()
local lastCombat = 0
local frameEma = 1 / 60
local missionStage = 0
local enabled = true
local rng = Random.new()

function Spawner:Init(all)
	zs, combat, daynight, zones, ammo, inv =
		all.ZombieService,
		all.CombatService,
		all.DayNightService,
		all.ZoneService,
		all.AmmoService,
		all.InventoryService
end

function Spawner.setEnabled(on: boolean)
	enabled = on
end

function Spawner.setMissionStage(n: number)
	missionStage = n
end

function Spawner.state(): any
	return state
end

local function teamAmmoFraction(): number
	local sum, n = 0, 0
	for _, p in Players:GetPlayers() do
		local st = inv.get(p)
		if st then
			local id = st.slots[st.equipped]
			local w = Config.get("Weapons")[id]
			if w.kind ~= "melee" then
				local a = ammo.get(p)
				sum += math.clamp(((a.reserve[w.ammoType] or 0) + (a.mags[id] or 0)) / (w.mag * 4), 0, 1)
				n += 1
			end
		end
	end
	return n > 0 and sum / n or 1
end

-- E20: each world only spawns its own ecosystem (world = nil: base archetypes)
local function pickType(zoneThreat: number, night: boolean, pressure: number, world: number?): string
	local roster = Config.get("Zombies")
	local pool, total = {}, 0
	for id, c in roster do
		local ok = c.weight > 0
			and c.world == world
			and zoneThreat >= c.minThreat
			and (not c.nightOnly or night)
		if ok then
			local w = c.weight
			if c.tier ~= "normal" then
				w *= pressure -- specials are likelier during peaks
			end
			table.insert(pool, { id = id, w = w })
			total += w
		end
	end
	local r = rng:NextNumber() * total
	for _, e in pool do
		r -= e.w
		if r <= 0 then
			return e.id
		end
	end
	return if pool[1] then pool[1].id else "Walker"
end

-- Spawn markers in a ring around a player, not safe, preferably out of the player's view.
local function candidateMarkers(root: BasePart): { BasePart }
	local out = {}
	local look = root.CFrame.LookVector
	for _, m in CollectionService:GetTagged("ZombieSpawn") do
		if m:IsA("BasePart") then
			local to = m.Position - root.Position
			local d = to.Magnitude
			if d > 55 and d < 170 and not zones.isSafe(m.Position) then
				local behind = look:Dot(to.Unit) < 0.35
				if behind or d > 110 then
					table.insert(out, m)
				end
			end
		end
	end
	return out
end

local function nearbyCount(pos: Vector3, r: number): number
	local n = 0
	for _, z in zs.all() do
		if z.state ~= "Dead" and (z.root.Position - pos).Magnitude < r then
			n += 1
		end
	end
	return n
end

function Spawner:Start()
	RunService.Heartbeat:Connect(Profile.wrap("S/SpawnDirector", function(dt)
		frameEma += (dt - frameEma) * 0.05
	end))
	combat.Damaged:Connect(function()
		lastCombat = os.clock()
	end)
	task.spawn(function()
		local acc = 0
		while true do
			task.wait(1)
			acc += 1
			local plist = Players:GetPlayers()
			local anyOutside = false
			for _, p in plist do
				if not p:GetAttribute("InSafeZone") then
					anyOutside = true
				end
			end
			local inputs = {
				sinceCombat = os.clock() - lastCombat,
				ammoFraction = teamAmmoFraction(),
				missionStage = missionStage,
				playerCount = #plist,
				inSafe = not anyOutside,
			}
			Director.step(state, 1, inputs)
			local pressure = Director.pressure(state, inputs)
			-- E55: was a message to every client each second that nothing listened to
			workspace:SetAttribute("DirectorPhase", state.phase)
			if enabled and pressure > 0 then
				local balance = Config.get("Balance")
				local cap = Director.activeCap(balance.maxActiveZombies, #plist, frameEma)
				local active = zs.activeCount()
				-- spawn wave: pressure scales how many per second (1..3)
				-- E59: more gather under a red moon
				local crowd = if workspace:GetAttribute("BloodMoon") then Config.get("BloodMoon").crowd else 1
				local budget = math.floor(pressure * 2 * crowd + rng:NextNumber())
				for _, p in plist do
					if budget <= 0 or active >= cap then
						break
					end
					local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local zoneId = zones.zoneAt(root and root.Position or Vector3.zero)
					-- E16: open countryside inside the quarantine wall has its own (low) threat
					local threat = 0
					if zoneId then
						threat = Config.get("Zones")[zoneId].threat
					elseif root then
						local b = Config.get("Outskirts").border
						local pos = root.Position
						if pos.X > b.minX and pos.X < b.maxX and pos.Z > b.minZ and pos.Z < b.maxZ then
							threat = Config.get("Outskirts").threat
						end
					end
					if root and not zones.playerInSafeZone(p) then
						if threat > 0 and nearbyCount(root.Position, 90) < (6 + threat * 3) * crowd then
							local markers = candidateMarkers(root)
							if #markers > 0 then
								local m = markers[rng:NextInteger(1, #markers)]
								local typeId =
									pickType(threat, daynight.isNight(), pressure, zs.worldAt(m.Position))
								local z = zs.spawn(typeId, m.Position)
								if z then
									active += 1
									budget -= 1
									-- packs: Walkers/Runners come in small groups
									if
										(
											(z.cfg.kin or typeId) == "Walker"
											or (z.cfg.kin or typeId) == "Runner"
										) and rng:NextNumber() < 0.4 * pressure
									then
										for _ = 1, rng:NextInteger(1, 2) do
											if active < cap then
												zs.spawn(
													typeId,
													m.Position
														+ Vector3.new(
															rng:NextNumber(-4, 4),
															0,
															rng:NextNumber(-4, 4)
														)
												)
												active += 1
											end
										end
									end
								end
							end
						end
					end
				end
			end
			-- cleanup: idle zombies far from every player are removed (they respawn near players later)
			if acc % 5 == 0 then
				local cull = Config.get("Balance").cull
				for _, z in zs.all() do
					-- Gate Assault attackers (extra.siegeGoal) are owned by FortDefenseService and never culled
					-- the fleeing golden zombie (extra.flee) belongs to MayhemService, which ends that event itself
					if
						not z.extra.siegeGoal
						and not z.extra.nemesis -- E59: NemesisService takes it away itself
						and not z.extra.trial
						and not z.extra.chapter -- H2: belongs to a story (ChapterService)
						and not z.extra.flee
						and cull.tiers[z.cfg.tier]
					then
						local calm = z.state == "Idle" or z.state == "Wander"
						local limit = if calm then cull.idle else cull.any
						local far = true
						for _, p in plist do
							local root = p.Character
								and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if root and (root.Position - z.root.Position).Magnitude < limit then
								far = false
								break
							end
						end
						if far then
							zs.despawn(z)
						end
					end
				end
			end
		end
	end)
	log:info("director online")
end

return Spawner
