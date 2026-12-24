--!strict
-- Damageable entity registry (zombies, range targets, bosses) with position history for lag compensation,
-- plus server-side ray/area queries. All damage to entities flows through Combat.damage.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local History = require(Shared.Logic.History)
local HitScan = require(Shared.Logic.HitScan)
local Signal = require(Shared.Util.Signal)

local Combat = {}
Combat.Deps = { "ZoneService" }
Combat.Killed = Signal.new() -- (entity, info)
Combat.Damaged = Signal.new() -- (entity, amount, info)

export type Entity = {
	id: number,
	model: Model,
	root: BasePart,
	kind: string,
	radius: number,
	height: number,
	headY: number,
	armor: number,
	history: any,
	alive: () -> boolean,
	takeDamage: (amount: number, info: any) -> boolean,
	immuneInSafe: boolean?,
	rewards: { xp: number, credits: number }?,
	stun: ((seconds: number) -> ())?,
}

local entities: { [number]: Entity } = {}
local nextId = 0
local zones: any

function Combat:Init(all)
	zones = all.ZoneService
end

-- Registers an entity; returns it. `def` must provide model/root/kind/alive/takeDamage.
function Combat.register(def: any): Entity
	nextId += 1
	local window = Config.get("Balance").lagCompWindow
	local e: Entity = {
		id = nextId,
		model = def.model,
		root = def.root,
		kind = def.kind,
		radius = def.radius or 1.4,
		height = def.height or 5.5,
		headY = def.headY or 2.2,
		armor = def.armor or 0,
		history = History.new(window),
		alive = def.alive,
		takeDamage = def.takeDamage,
		immuneInSafe = def.immuneInSafe ~= false and def.kind ~= "target",
		rewards = def.rewards,
		stun = def.stun,
	}
	e.history:push(Workspace:GetServerTimeNow(), def.root.Position)
	entities[e.id] = e
	def.model:SetAttribute("EntityId", e.id)
	return e
end

function Combat.unregister(e: Entity)
	entities[e.id] = nil
end

function Combat.get(id: number): Entity?
	return entities[id]
end

function Combat.all(): { [number]: Entity }
	return entities
end

function Combat.nearby(pos: Vector3, radius: number): { Entity }
	local out = {}
	local r2 = radius * radius
	for _, e in entities do
		if e.alive() then
			local d = e.root.Position - pos
			if d.X * d.X + d.Y * d.Y + d.Z * d.Z <= r2 then
				table.insert(out, e)
			end
		end
	end
	return out
end

-- Applies damage. Returns dealt, killed.
function Combat.damage(e: Entity, amount: number, info: any): (number, boolean)
	if not e.alive() or amount <= 0 then
		return 0, false
	end
	if e.immuneInSafe and zones.isSafe(e.root.Position) then
		return 0, false
	end
	local killed = e.takeDamage(amount, info)
	Combat.Damaged:Fire(e, amount, info)
	if killed then
		Combat.Killed:Fire(e, info)
	end
	return amount, killed
end

-- Radial damage with linear falloff to 40% at the edge. Needs line of sight unless info.ignoreLos.
function Combat.area(origin: Vector3, radius: number, damage: number, info: any): number
	local hit = 0
	for _, e in Combat.nearby(origin, radius) do
		local d = (e.root.Position - origin).Magnitude
		local dmg = damage * (1 - 0.6 * math.clamp(d / radius, 0, 1))
		Combat.damage(e, dmg, info)
		hit += 1
	end
	return hit
end

function Combat.rayParams(ignore: { Instance }?): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local list = {}
	for _, e in entities do
		table.insert(list, e.model)
	end
	for _, pl in game:GetService("Players"):GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	for _, i in ignore or {} do
		table.insert(list, i)
	end
	for _, name in { "Debris", "Projectiles", "Allies" } do -- E51: nobody shoots a friend
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	p.FilterDescendantsInstances = list
	p.IgnoreWater = true
	return p
end

-- Rewound entity ray test. Returns entity, distance, headshot  (nearest within maxDist).
function Combat.rayEntities(
	origin: Vector3,
	dir: Vector3,
	maxDist: number,
	rewindTime: number,
	skip: { [number]: boolean }?,
	pad: number? -- E22: extra radius (vehicle guns are forgiving at long range)
): (Entity?, number, boolean)
	local best: Entity? = nil
	local bestT, bestHead = maxDist, false
	for id, e in entities do
		if (not skip or not skip[id]) and e.alive() then
			-- E22: rewindTime <= 0 means "now" (vehicle guns); History:positionAt(0) would give the oldest sample,
			-- i.e. where the infected stood a second ago, and moving targets were never hit
			local pos = if rewindTime > 0
				then e.history:positionAt(rewindTime) or e.root.Position
				else e.root.Position
			local to = pos - origin
			if to.Magnitude <= maxDist + 8 then
				local feet = pos - Vector3.new(0, e.height / 2 - e.radius, 0)
				local top = pos + Vector3.new(0, e.height / 2 - e.radius * 2.2, 0)
				local bodyT = HitScan.rayCapsule(origin, dir, feet, top, e.radius + (pad or 0))
				local headT =
					HitScan.raySphere(origin, dir, pos + Vector3.new(0, e.headY, 0), e.radius * 0.62)
				local t = bodyT
				local isHead = false
				if headT and (not bodyT or headT <= bodyT + 0.25) then
					t, isHead = headT, true
				end
				if t and t < bestT then
					best, bestT, bestHead = e, t, isHead
				end
			end
		end
	end
	return best, bestT, bestHead
end

function Combat:Start()
	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("S/Combat", function(dt)
		acc += dt
		if acc < 0.05 then
			return
		end
		acc = 0
		local now = Workspace:GetServerTimeNow()
		for id, e in entities do
			if e.root.Parent then
				e.history:push(now, e.root.Position)
			else
				entities[id] = nil
			end
		end
	end))
end

return Combat
