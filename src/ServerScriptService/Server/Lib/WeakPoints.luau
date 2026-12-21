--!strict
-- Phase E25: boss weak points (Config/BossKit). Glowing nodes welded to the boss; a hitscan shot whose line
-- (info.ray, set by WeaponService) passes through a node does kit.mult damage and wears the node down; a broken node
-- triggers its effect. While the kit has a shield (the final boss), damage anywhere else is reduced until every node
-- is broken. Server only; the nodes are ordinary parts that replicate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local HitScan = require(ReplicatedStorage.Shared.Logic.HitScan)

local W = {}

export type Node = { name: string, part: BasePart, hp: number, radius: number, effect: string }
export type State = { kit: any, nodes: { Node }, scale: number }

-- living bosses with nodes (State -> the boss's zombie record), so a shot at a node outside the body capsule
-- (a crown above the head, wings to the side) still finds its boss
local live: { [State]: any } = {}

function W.track(st: State, z: any)
	live[st] = z
end

function W.release(st: State?)
	if st then
		live[st] = nil
	end
end

-- the nearest node a shot's line passes through before maxDist: (the boss's combat entity, distance) or nil
function W.rayHit(origin: Vector3, dir: Vector3, maxDist: number): (any, number)
	local pad = Config.get("BossKit").hitPad
	local best, bestT = nil, maxDist
	for st, z in live do
		local e = z.entity
		if not e or not e.alive() then
			live[st] = nil
		else
			for _, n in st.nodes do
				local t = HitScan.raySphere(origin, dir, n.part.Position, n.radius * pad)
				if t and t < bestT then
					best, bestT = e, t
				end
			end
		end
	end
	return best, bestT
end

-- builds the nodes on a freshly spawned boss; nil when the boss has no kit
function W.attach(z: any, bossId: string): State?
	local cfg = Config.get("BossKit")
	local kit = cfg.kits[bossId]
	if not kit then
		return nil
	end
	local scale = z.cfg.scale or 1
	local st: State = { kit = kit, nodes = {}, scale = scale }
	for _, w in kit.weak do
		local p = Instance.new("Part")
		p.Name = "Weak_" .. w.name
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(w.color[1], w.color[2], w.color[3])
		p.Transparency = 0.15
		p.Size = Vector3.one * (w.radius * scale * cfg.nodeSize)
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		p.CFrame = z.root.CFrame * CFrame.new(w.at[1] * scale, w.at[2] * scale, w.at[3] * scale)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = z.root, p
		weld.Parent = p
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = p.Color, 8 * scale, 1.5
		light.Parent = p
		p:SetAttribute("WeakPoint", w.name)
		p.Parent = z.model
		table.insert(st.nodes, {
			name = w.name,
			part = p,
			hp = w.share * z.maxHp,
			radius = w.radius * scale,
			effect = w.effect,
		})
	end
	z.model:SetAttribute("WeakLeft", #st.nodes)
	W.track(st, z)
	return st
end

function W.left(st: State): number
	return #st.nodes
end

-- Damage filter. Returns the damage to apply and the node broken by this hit (if any). Marks info.weak on a weak hit.
function W.filter(st: State, amount: number, info: any): (number, Node?)
	local cfg = Config.get("BossKit")
	-- the shot's line against each node sphere (a node inside the body still counts: the bullet's path is what
	-- matters, not where it first touched the body's capsule); the nearest node along the line takes the hit
	local ray = info and info.ray
	if type(ray) == "table" and typeof(ray.origin) == "Vector3" and typeof(ray.dir) == "Vector3" then
		local pick, bestT = nil, math.huge
		for i, n in st.nodes do
			local t = HitScan.raySphere(ray.origin, ray.dir, n.part.Position, n.radius * cfg.hitPad)
			if t and t < bestT then
				pick, bestT = i, t
			end
		end
		if pick then
			local i, n = pick, st.nodes[pick]
			local dealt = amount * st.kit.mult
			info.weak = true
			n.hp -= dealt
			if n.hp <= 0 then
				table.remove(st.nodes, i)
				n.part:Destroy()
				return dealt, n
			end
			-- the node flickers as it weakens
			n.part.Transparency = math.min(0.6, n.part.Transparency + 0.08)
			return dealt, nil
		end
	end
	if st.kit.shield and #st.nodes > 0 then
		return amount * st.kit.shield, nil
	end
	return amount, nil
end

return W
