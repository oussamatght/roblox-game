--!strict
-- AEGIS Facility: elevators between the surface and the five sublevels, and the three server-authoritative puzzles.
--   keycard (Sub1): one of N cryo lockers (random per run) holds the card; wrong lockers wake infected; the reader
--                   accepts it.
--   power (Sub2):   N breakers must match a target pattern shown on the clue panel; every toggle reports the state.
--   hack (Sub3):    memory sequence. The server picks it and shows it for hackShowSeconds; the answer is accepted
--                   only inside the time window; failures release an alarm wave.
-- Solved puzzles feed the squad's mission as {kind="puzzle"}. Descending feeds {kind="interact", id="Descend<k>"}.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Facility")
local Facility = {}
Facility.Deps =
	{ "DataService", "MissionService", "InteractService", "ZombieService", "SquadService", "NoiseService" }
local data, missions, interact, zs, squad, noise: any
local DIRS = { "U", "D", "L", "R" }

type Puzzle = {
	card: number?,
	hasCard: boolean,
	target: { boolean }?,
	switches: { boolean },
	hack: { seq: string, at: number }?,
	hackFails: number,
}
local puzzles: { [any]: Puzzle } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

function Facility:Init(all)
	data, missions, interact, zs, squad, noise =
		all.DataService,
		all.MissionService,
		all.InteractService,
		all.ZombieService,
		all.SquadService,
		all.NoiseService
end

local function stateOf(run: any): Puzzle
	local p = puzzles[run]
	if not p then
		p = { hasCard = false, switches = {}, hackFails = 0 }
		puzzles[run] = p
	end
	return p :: Puzzle
end

-- E39: read-only view for the Studio mission test bot (ServerStorage/DevTools/MissionBot)
function Facility.puzzleOf(run: any): any
	return stateOf(run)
end

local function currentObjective(player: Player): any?
	local run = missions.runOf(player)
	return run and run.state.objectives[run.state.index], run
end

local function solved(player: Player, id: string)
	local o = currentObjective(player)
	if o and o.kind == "puzzle" and o.id == id then
		missions.event(player, { kind = "puzzle", id = id })
		Net.fire(player, "Notify", "puzzle.solved")
	end
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function floorPos(level: number): Vector3
	-- level 0 = surface (Lab Wing), 1..5 = sublevel halls
	local fac = Config.get("Facility")
	if level == 0 then
		local p = Pois.get("LabWing") :: Vector3
		local hit = Workspace:Raycast(p + Vector3.new(0, 200, 60), Vector3.new(0, -400, 0))
		return (hit and hit.Position or p) + Vector3.new(0, 4, 0)
	end
	local sl = Pois.get(fac.sublevels[level].id) :: Vector3
	return sl + Vector3.new(-40, 4, 40)
end

-- May this player take the elevator down from `level` (0 = surface)?
local function mayDescend(player: Player, level: number): boolean
	local fac = Config.get("Facility")
	local prof = data.get(player)
	local gateMission = level == 0 and fac.surfaceMission or fac.sublevels[level].mission
	if prof and prof.story.missions[gateMission] then
		return true
	end
	local o = currentObjective(player)
	return o ~= nil and o.kind == "interact" and o.id == "Descend" .. level
end

local function ride(player: Player, from: Vector3, to: Vector3)
	local fac = Config.get("Facility")
	for _, m in squad.members(player) do
		local r = rootOf(m)
		if r and (r.Position - from).Magnitude <= fac.elevatorRadius and not m:GetAttribute("VehicleId") then
			r.CFrame = CFrame.new(to + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4)))
		end
	end
end

local function pattern(bits: { boolean }): string
	local out = {}
	for i, b in bits do
		out[i] = b and "▮" or "▯"
	end
	return table.concat(out, " ")
end

local boxes: { BasePart }? = nil
local function paintBreakers(switches: { boolean })
	if not boxes then
		local list = {}
		local hall = Workspace:FindFirstChild("Sub2", true)
		for _, d in (hall and hall:GetChildren() or {}) do
			if d:IsA("BasePart") and d:GetAttribute("Breaker") then
				table.insert(list, d)
			end
		end
		boxes = list
	end
	for _, box in boxes :: { BasePart } do
		box.Color = switches[box:GetAttribute("Breaker") :: number] and Color3.fromRGB(90, 160, 70)
			or Color3.fromRGB(190, 38, 38)
	end
end

local function alarm(at: Vector3, n: number)
	noise.emit(at, 200, nil)
	for i = 1, n do
		local a = i / n * math.pi * 2
		zs.spawn(i % 3 == 0 and "Runner" or "Walker", at + Vector3.new(math.cos(a) * 25, 3, math.sin(a) * 25))
	end
end

function Facility:Start()
	local fac = Config.get("Facility")
	local breakerBoxes = false
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		-- elevators
		local down = string.match(id, "^Elevator(%d)$")
		if down then
			local level = tonumber(down) :: number
			if not mayDescend(player, level) then
				Net.fire(player, "Notify", "puzzle.elevatorLocked")
				return
			end
			ride(player, part.Position, floorPos(level + 1))
			missions.event(player, { kind = "interact", id = "Descend" .. level })
			return
		elseif id == "ElevatorUp" then
			ride(player, part.Position, floorPos(0))
			return
		end
		local o, run = currentObjective(player)
		if not run or not o or o.kind ~= "puzzle" then
			if
				id == "CryoLocker"
				or id == "CryoReader"
				or id == "Breaker"
				or id == "PowerClue"
				or id == "HackTerminal"
			then
				Net.fire(player, "Notify", "puzzle.noMission")
			end
			return
		end
		local st = stateOf(run)
		if id == "CryoLocker" and o.id == "keycard" then
			st.card = st.card or rng:NextInteger(1, fac.lockers)
			if part:GetAttribute("Index") == st.card then
				st.hasCard = true
				Net.fire(player, "Notify", "puzzle.cardFound")
			else
				Net.fire(player, "Notify", "puzzle.lockerEmpty")
				alarm(part.Position, fac.lockerNoise)
			end
		elseif id == "CryoReader" and o.id == "keycard" then
			if st.hasCard then
				solved(player, "keycard")
			else
				Net.fire(player, "Notify", "puzzle.needCard")
			end
		elseif (id == "Breaker" or id == "PowerClue") and o.id == "power" then
			if not st.target then
				local t = {}
				for i = 1, fac.breakers do
					t[i] = rng:NextNumber() < 0.5
					st.switches[i] = false
				end
				t[rng:NextInteger(1, fac.breakers)] = true -- never all-off (already the start state)
				st.target = t
			end
			if id == "PowerClue" then
				Net.fire(
					player,
					"Notify",
					"puzzle.cluePattern",
					{ pattern = pattern(st.target :: { boolean }) }
				)
				return
			end
			local i = part:GetAttribute("Index") :: number
			st.switches[i] = not st.switches[i]
			paintBreakers(st.switches)
			breakerBoxes = true
			Net.fire(player, "Notify", "puzzle.breakerState", { pattern = pattern(st.switches) })
			local match = true
			for k = 1, fac.breakers do
				if st.switches[k] ~= (st.target :: { boolean })[k] then
					match = false
				end
			end
			if match then
				solved(player, "power")
			end
		elseif id == "HackTerminal" and o.id == "hack" then
			local seq = {}
			for i = 1, fac.hackLength do
				seq[i] = DIRS[rng:NextInteger(1, #DIRS)]
			end
			st.hack = { seq = table.concat(seq), at = os.clock() }
			Net.fire(player, "HackStart", seq, fac.hackShowSeconds)
		end
	end)
	local function submitHack(player: Player, answer: string): boolean
		local o, run = currentObjective(player)
		if not run or not o or o.kind ~= "puzzle" or o.id ~= "hack" then
			return false
		end
		local st = stateOf(run)
		local h = st.hack
		if not h then
			return false
		end
		local age = os.clock() - h.at
		st.hack = nil
		if age >= fac.hackShowSeconds and age <= fac.hackMaxSeconds and answer == h.seq then
			solved(player, "hack")
			return true
		end
		st.hackFails += 1
		Net.fire(player, "Notify", "puzzle.hackFailed")
		local root = rootOf(player)
		if root and st.hackFails >= fac.hackFailLimit then
			st.hackFails = 0
			alarm(root.Position, fac.alarmWave)
		end
		return false
	end
	Net.on("HackSubmit", submitHack)
	Facility.submitHack = submitHack -- E39: the Studio mission test bot answers through the same path
	missions.Completed:Connect(function()
		if breakerBoxes then
			paintBreakers({})
			breakerBoxes = false
		end
	end)
	log:info("facility puzzles ready")
end

return Facility
