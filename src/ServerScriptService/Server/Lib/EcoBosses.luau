--!strict
-- Phase E20: attacks of the twelve new world bosses (worlds 8-10 and 12-20, Config/Ecosystems.bosses). Each has its own
-- signature with a counter: safe rings, half-arena scythe, cocoon brood, shadow dive, electric strips, chains,
-- maelstrom, light rings, jumpable beam. BossService owns the phases and the rotation and calls these by name; numbers
-- are in Config/Ecosystems.bossAbilities (damage = x the boss's own damage). Clients draw the EcoFx cues.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Eco = require(script.Parent.EcoAbilities)
local Specials = require(script.Parent.ZombieSpecials)

local L = {}
local FLAT = Vector3.new(1, 0, 1)
local SAFE = Color3.fromRGB(70, 230, 110)
local rng = Random.new()

local function dead(b: any): boolean
	return b.z.state == "Dead" or b.z.model.Parent == nil
end

-- svc: { vitals, zombies, combat, noise }. Adds the abilities to `abilities` and the bosses' plans to `plans`.
function L.install(abilities: { [string]: (any) -> () }, plans: { [string]: any }, svc: any)
	local eco = Config.get("Ecosystems")
	local N = eco.bossAbilities

	local function hit(b: any, player: Player, mult: number, pos: Vector3, status: string?)
		local dealt = svc.vitals.damage(player, b.z.cfg.damage * mult, pos, "boss")
		if dealt > 0 and status and not Eco.vehicleOf(player) then
			Eco.status(player, status)
		end
	end
	local function blast(b: any, pos: Vector3, radius: number, mult: number, status: string?)
		for _, t in Eco.targets(pos, radius) do
			hit(b, t.player, mult, pos, status)
		end
	end
	local function near(b: any, r: number): { Eco.Target }
		return Eco.targets(b.z.root.Position, r)
	end
	-- a warned circle that goes off after `delaySec`
	local function strikeAt(
		b: any,
		pos: Vector3,
		r: number,
		delaySec: number,
		mult: number,
		fx: string,
		status: string?
	)
		Eco.warn(pos, r, delaySec)
		task.delay(delaySec, function()
			if not dead(b) then
				Net.fireAll("EcoFx", fx, pos, r, Eco.glow(b.z))
				blast(b, pos, r, mult, status)
			end
		end)
	end
	local function minions(b: any, count: number, tier: string, ring: number): { any }
		local pool = Ecosystem.ofTier(eco, b.z.cfg.world, tier)
		local out = {}
		for i = 1, count do
			local a = i / count * math.pi * 2
			local pos = Eco.ground(b.z.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * ring)
			Net.fireAll("EcoFx", "dig", pos, Eco.glow(b.z))
			local opts = { exact = true, trial = b.z.extra.trial }
			local kid = svc.zombies.spawn(pool[rng:NextInteger(1, #pool)], pos, opts)
			if kid then
				kid.noisePos, kid.noiseT = b.z.root.Position, os.clock()
				table.insert(out, kid)
			end
		end
		return out
	end

	-- W8: a stick of shells walks across every player
	function abilities.airstrike(b)
		local n = N.airstrike
		Eco.telegraph(b.z, "summon", 1)
		for _, t in near(b, 120) do
			local a = rng:NextNumber(0, math.pi * 2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			for k = 1, n.shells do
				local pos = Eco.ground(t.root.Position + dir * (k - (n.shells + 1) / 2) * n.gap)
				task.delay(k * 0.15, strikeAt, b, pos, n.radius, n.warn, n.damage, "burst")
			end
		end
	end

	function abilities.troops(b)
		Eco.telegraph(b.z, "summon", 1.2)
		svc.noise.emit(b.z.root.Position, 250, b.z.model)
		minions(b, N.troops.normal + b.phase, "normal", 18)
		minions(b, N.troops.special, "special", 24)
	end

	-- W9: the whole arena is hit, except inside the green rings
	function abilities.meltdown(b)
		local n = N.meltdown
		local z = b.z
		Eco.telegraph(z, "pulse", n.warn)
		local origin = Eco.ground(z.root.Position)
		local safe = {}
		local turn = rng:NextNumber(0, math.pi * 2)
		for i = 1, n.rings do
			local a = turn + i / n.rings * math.pi * 2
			local pos = Eco.ground(origin + Vector3.new(math.cos(a), 0, math.sin(a)) * n.distance)
			table.insert(safe, pos)
			Eco.warn(pos, n.safe, n.warn, SAFE)
		end
		Net.fireAll("EcoFx", "charge", origin, n.warn, Eco.glow(z))
		task.delay(n.warn, function()
			if dead(b) then
				return
			end
			Net.fireAll("EcoFx", "burst", origin, n.range, Eco.glow(z))
			for _, t in Eco.targets(origin, n.range) do
				local ok = false
				for _, s in safe do
					ok = ok or ((t.root.Position - s) * FLAT).Magnitude <= n.safe
				end
				if not ok then
					hit(b, t.player, n.damage, origin, "irradiate")
				end
			end
		end)
	end

	function abilities.fallout(b)
		local n = N.fallout
		for _, t in near(b, 110) do
			for _ = 1, n.pools do
				local off = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * n.spread
				local pos = Eco.ground(t.root.Position + off)
				Eco.warn(pos, n.radius, n.warn)
				task.delay(n.warn, Specials.hazard, pos, n.radius, n.dps, n.seconds, Eco.glow(b.z))
			end
		end
	end

	-- W10: dives into the floor and erupts under three players in a row
	function abilities.tunnel(b)
		local n = N.tunnel
		local z = b.z
		z.busyUntil = os.clock() + n.dive + n.times * (n.warn + 0.5)
		z.hum:MoveTo(z.root.Position)
		z.model:SetAttribute("Burrowed", true)
		Net.fireAll("EcoFx", "dig", Eco.ground(z.root.Position), Eco.glow(z))
		task.delay(n.dive, function()
			for _ = 1, n.times do
				local list = near(b, 160)
				if dead(b) or #list == 0 then
					break
				end
				local pos = Eco.ground(list[rng:NextInteger(1, #list)].root.Position)
				Eco.warn(pos, n.radius, n.warn)
				task.wait(n.warn)
				if dead(b) then
					break
				end
				z.root.CFrame = CFrame.new(pos + Vector3.new(0, 3 * z.cfg.scale, 0)) * z.root.CFrame.Rotation
				z.model:SetAttribute("Burrowed", nil)
				Net.fireAll("EcoFx", "dig", pos, Eco.glow(z))
				blast(b, pos, n.radius, n.damage)
				task.wait(0.5)
				if not dead(b) then
					z.model:SetAttribute("Burrowed", true)
				end
			end
			z.model:SetAttribute("Burrowed", nil)
		end)
	end

	-- pulls everyone in `range` toward the boss, then hits whoever is still close
	local function pull(b: any, n: any, seconds: number, status: string?)
		local z = b.z
		Eco.telegraph(z, "pulse", seconds + 0.3)
		local origin = Eco.ground(z.root.Position)
		Net.fireAll("EcoFx", "pull", origin, n.range, seconds, Eco.glow(z))
		Eco.warn(origin, n.bite, seconds)
		task.spawn(function()
			local t = 0
			while t < seconds and not dead(b) do
				for _, q in near(b, n.range) do
					if not q.vehicle then
						local dir = Eco.flatDir(q.root.Position, origin, Vector3.zAxis)
						local v = q.root.AssemblyLinearVelocity
						Eco.push(q.root, v * 0.6 + dir * n.force)
					end
				end
				t += task.wait(0.2)
			end
			if not dead(b) then
				Net.fireAll("EcoFx", "burst", origin, n.bite, Eco.glow(z))
				blast(b, origin, n.bite, n.damage, status)
			end
		end)
	end

	function abilities.swallow(b)
		pull(b, N.swallow, N.swallow.seconds)
	end

	-- W17: longer, wider pull: sprint outwards
	function abilities.maelstrom(b)
		pull(b, N.maelstrom, N.maelstrom.seconds, "soak")
	end

	-- W12: one half of the field (left or right of where the boss looks)
	function abilities.scythe(b)
		local n = N.scythe
		local z = b.z
		Eco.telegraph(z, "cleave", n.warn + 0.4)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local cf = CFrame.new(Eco.ground(z.root.Position)) * z.root.CFrame.Rotation
		Net.fireAll("EcoFx", "half", cf, n.radius, side, n.warn)
		task.delay(n.warn, function()
			if dead(b) then
				return
			end
			z.model:SetAttribute("Attacking", os.clock())
			Net.fireAll("EcoFx", "slash", cf * CFrame.new(side * 8, 4, 0), n.radius * 0.6, Eco.glow(z))
			for _, t in Eco.targets(cf.Position, n.radius) do
				if cf:PointToObjectSpace(t.root.Position).X * side > 0 then
					hit(b, t.player, n.damage, cf.Position, "bleed")
				end
			end
		end)
	end

	-- follows each player: keep moving
	function abilities.crows(b)
		local n = N.crows
		for _, t in near(b, 120) do
			task.spawn(function()
				for _ = 1, n.times do
					if dead(b) or not t.root.Parent then
						return
					end
					strikeAt(b, Eco.ground(t.root.Position), n.radius, n.warn, n.damage, "smoke")
					task.wait(n.every)
				end
			end)
		end
	end

	-- W13
	function abilities.acidburst(b)
		local n = N.acidburst
		local z = b.z
		Eco.telegraph(z, "spit", 0.9)
		local from = z.root.Position + Vector3.new(0, 2 * z.cfg.scale, 0)
		for i = 1, n.globs do
			local a = i / n.globs * math.pi * 2 + rng:NextNumber(0, 0.4)
			local d = rng:NextNumber(n.min, n.max)
			local pos = Eco.ground(z.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * d)
			Net.fireAll("EcoFx", "lob", from, pos, n.warn, Eco.glow(z))
			strikeAt(b, pos, n.radius, n.warn, n.damage, "burst", "poison")
			task.delay(n.warn, Specials.hazard, pos, n.radius, n.dps, n.seconds, Eco.glow(z))
		end
	end

	-- seals itself and heals until its brood is dead
	function abilities.cocoon(b)
		local n = N.cocoon
		local z = b.z
		if z.model:GetAttribute("Cocoon") then
			return
		end
		z.model:SetAttribute("Cocoon", true)
		z.busyUntil = os.clock() + n.seconds
		z.hum:MoveTo(z.root.Position)
		local brood = minions(b, n.brood + b.phase, "normal", 20)
		task.spawn(function()
			local t = 0
			while t < n.seconds and not dead(b) do
				local left = 0
				for _, k in brood do
					if k.state ~= "Dead" then
						left += 1
					end
				end
				if left == 0 then
					break
				end
				z.hp = math.min(z.maxHp, z.hp + z.maxHp * n.heal * 0.25)
				z.hum:MoveTo(z.root.Position)
				t += task.wait(0.25)
			end
			z.model:SetAttribute("Cocoon", nil)
			z.busyUntil = os.clock() + 0.5
			b.expose(n.exposed)
		end)
	end

	-- W14: climbs out of reach, its shadow follows a player, then it lands
	function abilities.dive(b)
		local n = N.dive
		local z = b.z
		local list = near(b, 150)
		if #list == 0 then
			return
		end
		local prey = list[rng:NextInteger(1, #list)]
		z.busyUntil = os.clock() + n.climb + n.warn + 0.6
		z.hum:MoveTo(z.root.Position)
		z.model:SetAttribute("Airborne", true)
		task.delay(n.climb, function()
			if dead(b) or not prey.root.Parent then
				z.model:SetAttribute("Airborne", nil)
				return
			end
			local pos = Eco.ground(prey.root.Position)
			Eco.warn(pos, n.radius, n.warn)
			task.wait(n.warn)
			if dead(b) then
				return
			end
			z.root.CFrame = CFrame.new(pos + Vector3.new(0, 3 * z.cfg.scale, 0)) * z.root.CFrame.Rotation
			z.model:SetAttribute("Airborne", nil)
			Net.fireAll("EcoFx", "wave", pos, n.radius, Eco.glow(z))
			blast(b, pos, n.radius, n.damage)
		end)
	end

	function abilities.gust(b)
		local n = N.gust
		local z = b.z
		Eco.telegraph(z, "pulse", n.warn)
		local origin = Eco.ground(z.root.Position)
		Eco.warn(origin, n.radius, n.warn, Eco.glow(z))
		task.delay(n.warn, function()
			if dead(b) then
				return
			end
			Net.fireAll("EcoFx", "wave", origin, n.radius, Eco.glow(z))
			for _, t in Eco.targets(origin, n.radius) do
				hit(b, t.player, n.damage, origin)
				local dir = Eco.flatDir(origin, t.root.Position, Vector3.zAxis)
				Eco.push(t.root, dir * n.force + Vector3.new(0, 25, 0))
			end
		end)
	end

	function abilities.lightning(b)
		local n = N.lightning
		for _, t in near(b, 130) do
			for k = 1, n.bolts do
				local lead = t.root.AssemblyLinearVelocity * FLAT * 0.5 * (k - 1)
				local pos = Eco.ground(t.root.Position + lead)
				task.delay((k - 1) * 0.4, strikeAt, b, pos, n.radius, n.warn, n.damage, "lightning", "shock")
			end
		end
	end

	-- W15: strips of live floor; stand between them
	function abilities.arcgrid(b)
		local n = N.arcgrid
		local z = b.z
		Eco.telegraph(z, "slam", n.warn)
		local turn = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local cf = CFrame.new(Eco.ground(z.root.Position)) * turn * CFrame.new(rng:NextNumber(0, n.gap), 0, 0)
		Net.fireAll("EcoFx", "strips", cf, n.strips, n.width, n.gap, n.length, n.warn, Eco.glow(z))
		task.delay(n.warn, function()
			if dead(b) then
				return
			end
			local pitch = n.width + n.gap
			local half = (n.strips - 1) / 2
			for _, t in Eco.targets(cf.Position, n.length) do
				local x = cf:PointToObjectSpace(t.root.Position).X
				local k = math.clamp(math.round(x / pitch), -half, half)
				if math.abs(x - k * pitch) <= n.width / 2 then
					hit(b, t.player, n.damage, t.root.Position, "shock")
				end
			end
		end)
	end

	function abilities.empblast(b)
		local n = N.empblast
		local z = b.z
		Eco.telegraph(z, "emp", n.warn)
		local origin = z.root.Position
		Eco.warn(Eco.ground(origin), n.radius, n.warn, Eco.glow(z))
		task.delay(n.warn, function()
			if dead(b) then
				return
			end
			Net.fireAll("EcoFx", "burst", origin, n.radius, Eco.glow(z))
			for _, t in Eco.targets(origin, n.radius) do
				hit(b, t.player, n.damage, origin, "shock")
				if t.vehicle then
					svc.vehicles.hinder(t.vehicle, n.hinder, n.hinderSeconds)
				end
			end
		end)
	end

	-- W16: chains everyone in, then slams
	function abilities.chains(b)
		local n = N.chains
		local z = b.z
		Eco.telegraph(z, "drag", n.warn)
		for _, t in near(b, n.range) do
			Net.fireAll("EcoFx", "chain", z.root, t.root, n.warn + 0.3, Eco.glow(z))
			task.delay(n.warn, function()
				if dead(b) or not t.root.Parent then
					return
				end
				local params = svc.combat.rayParams()
				local to = z.root.Position - t.root.Position
				if not t.vehicle and not Workspace:Raycast(t.root.Position, to, params) then
					hit(b, t.player, n.damage, z.root.Position)
					local dir = Eco.flatDir(t.root.Position, z.root.Position, Vector3.zAxis)
					Eco.push(t.root, dir * math.min(to.Magnitude * 1.6, n.pull) + Vector3.new(0, 22, 0))
				end
			end)
		end
		task.delay(n.warn + 0.9, function()
			if not dead(b) then
				abilities.slam(b)
			end
		end)
	end

	function abilities.cages(b)
		local n = N.cages
		for _, t in near(b, 120) do
			strikeAt(b, Eco.ground(t.root.Position), n.radius, n.warn, n.damage, "cage", "caged")
		end
	end

	-- W18: appears behind each player in turn
	function abilities.shadowstep(b)
		local n = N.shadowstep
		local z = b.z
		local list = near(b, 150)
		z.busyUntil = os.clock() + math.min(#list, n.players) * (n.warn + 0.5) + 0.3
		task.spawn(function()
			for i = 1, math.min(#list, n.players) do
				local t = list[i]
				if dead(b) then
					return
				end
				if t.root.Parent and not t.vehicle then
					Net.fireAll("EcoFx", "smoke", z.root.Position, 10, Eco.glow(z))
					Eco.behind(z, t.root, 8)
					Net.fireAll("EcoFx", "smoke", z.root.Position, 10, Eco.glow(z))
					z.model:SetAttribute("Telegraph", "cleave")
					task.wait(n.warn)
					z.model:SetAttribute("Telegraph", nil)
					if dead(b) then
						return
					end
					z.model:SetAttribute("Attacking", os.clock())
					blast(b, z.root.Position, n.radius, n.damage, "blind")
					task.wait(0.5)
				end
			end
		end)
	end

	-- darkness with a few rings of light: everyone outside them is drained
	function abilities.eclipse(b)
		local n = N.eclipse
		local z = b.z
		Eco.telegraph(z, "pulse", 1.2)
		local origin = Eco.ground(z.root.Position)
		local safe = {}
		local turn = rng:NextNumber(0, math.pi * 2)
		for i = 1, n.rings do
			local a = turn + i / n.rings * math.pi * 2
			local pos = Eco.ground(origin + Vector3.new(math.cos(a), 0, math.sin(a)) * n.distance)
			table.insert(safe, pos)
			Eco.warn(pos, n.safe, n.seconds + n.warn, Color3.fromRGB(255, 240, 190))
		end
		Net.fireAll("EcoFx", "dark", n.warn, n.seconds)
		task.spawn(function()
			task.wait(n.warn)
			local t = 0
			while t < n.seconds and not dead(b) do
				for _, q in Eco.targets(origin, n.range) do
					local ok = false
					for _, s in safe do
						ok = ok or ((q.root.Position - s) * FLAT).Magnitude <= n.safe
					end
					if not ok then
						hit(b, q.player, n.damage, origin)
					end
				end
				t += task.wait(1)
			end
		end)
	end

	-- W19: a beam sweeps around at knee height: jump it
	function abilities.laser(b)
		local n = N.laser
		local z = b.z
		z.busyUntil = os.clock() + n.warn + n.seconds + 0.3
		z.hum:MoveTo(z.root.Position)
		z.model:SetAttribute("Telegraph", "pulse")
		local origin = Eco.ground(z.root.Position) + Vector3.new(0, n.height, 0)
		local start = rng:NextNumber(0, math.pi * 2)
		local spin = (if rng:NextNumber() < 0.5 then -1 else 1) * n.turns * math.pi * 2 / n.seconds
		Net.fireAll("EcoFx", "laser", origin, start, spin, n.warn, n.seconds, n.length, Eco.glow(z))
		task.delay(n.warn, function()
			local t0 = os.clock()
			local last: { [Player]: number } = {}
			while os.clock() - t0 < n.seconds and not dead(b) do
				local a = start + spin * (os.clock() - t0)
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				for _, q in Eco.targets(origin, n.length) do
					local to = (q.root.Position - origin) * FLAT
					local along = to:Dot(dir)
					local off = (to - dir * along).Magnitude
					local low = q.vehicle ~= nil or q.root.Position.Y - 3 < origin.Y + 0.6
					if along > 0 and off < n.width and low and os.clock() - (last[q.player] or 0) > 0.8 then
						last[q.player] = os.clock()
						hit(b, q.player, n.damage, origin, "burn")
					end
				end
				task.wait()
			end
			z.model:SetAttribute("Telegraph", nil)
		end)
	end

	-- W20: the Origin's last phase: safe rings, then lightning while everyone runs
	function abilities.cataclysm(b)
		abilities.meltdown(b)
		task.delay(N.meltdown.warn + 0.6, function()
			if not dead(b) then
				abilities.lightning(b)
			end
		end)
	end

	for id, boss in eco.bosses do
		plans[id] = { plan = boss.plan, hazard = abilities[boss.hazard] or plans.Abomination.hazard }
	end
end

return L
