--!strict
-- Phase E18: the living Fort. Ambient residents (Config/FortLife) with day / night / siege routines: gate guards,
-- wall patrols with torches at night, mechanics welding a car on stands, a medic tending two patients on cots, a cook
-- stirring a pot, crate runners between the garage and the armory, refugees who wander, talk and sit, and gather at
-- a campfire after dark. During a siege refugees run inside and every guard holds the gate.
-- They look at you, greet you (speech bubble), guards salute, and walkers wait when you stand in their way.
--
-- Presentation only: built and animated on this client (no network, no gameplay effect). Routes come from A*
-- (Logic/GridPath) on a walk grid scanned from the real Fort geometry once at start. Animation is LOD'd by camera
-- distance and written with one Workspace:BulkMoveTo per resident.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local Profile = require(Shared.Util.Profile)
local GridPath = require(Shared.Logic.GridPath)
local Life = require(Shared.Logic.FortLife)
local Resident = require(Shared.Models.Resident)

local FL = {}
FL.Deps = {}

type Step = { spot: string, act: string, dur: number, carry: boolean?, run: boolean? }
type Res = {
	def: any,
	role: string,
	rig: Resident.Rig,
	slot: number,
	pos: Vector3,
	yaw: number,
	steps: any,
	stepI: number,
	wanderN: number,
	step: Step?,
	path: { Vector3 },
	pathI: number,
	state: string, -- "walk" | "act" | "hidden"
	actUntil: number,
	phase: number,
	pauseUntil: number,
	lastGreet: number,
	lastSalute: number,
	overlay: string?,
	overlayUntil: number,
	faceYaw: number?,
	bubble: BillboardGui?,
}

local me = Players.LocalPlayer
local cfg: any
local grid: GridPath.Grid
local heights: { [number]: number } = {}
local residents: { Res } = {}
local folder: Folder -- residents (left out of the walk-grid scan)
local propFolder: Folder -- props (scanned, so routes go around them)
local mode = ""
local frame = 0
local started = false
local nextReact = 0
local fireParts: { Fire | PointLight } = {}
local pathCache: { [string]: { Vector3 } } = {}

------------------------------------------------------------------ grid helpers

local function toCell(x: number, z: number): (number, number)
	local g = cfg.grid
	return math.floor((x + g.half) / g.cell) + 1, math.floor((z + g.half) / g.cell) + 1
end

local function cellCentre(cx: number, cy: number): (number, number)
	local g = cfg.grid
	return (cx - 0.5) * g.cell - g.half, (cy - 0.5) * g.cell - g.half
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundY(x: number, z: number): number
	local cx, cy = toCell(x, z)
	local key = (cy - 1) * 100000 + cx
	local h = heights[key]
	if not h then
		-- cast from just above head height: a canopy or roof above a lane must not become the "ground"
		local top = cfg.grid.scanHeight[2] + 0.5
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 20), 0), rayParams)
		h = if hit then hit.Position.Y else 0
		heights[key] = h
	end
	return h :: number
end

local function spotPos(name: string): (Vector3, number?)
	local s = cfg.spots[name]
	return Vector3.new(s.x, groundY(s.x, s.z), s.z), s.face
end

local function yawTo(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end

-- things that are neither walls nor ground: characters, infected, vehicles, the residents themselves
local function movers(): { Instance }
	local ex: { Instance } = { folder, Workspace.Terrain }
	for _, name in { "Zombies", "Vehicles" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ex, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	return ex
end

local function scan()
	local g = cfg.grid
	local n = math.ceil(g.half * 2 / g.cell)
	grid = GridPath.new(n, n)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = movers()
	local h0, h1 = g.scanHeight[1], g.scanHeight[2]
	local size = Vector3.new(g.cell * 0.9, h1 - h0, g.cell * 0.9)
	local done = 0
	for cy = 1, n do
		for cx = 1, n do
			local x, z = cellCentre(cx, cy)
			local plot = false -- E61: nobody walks where players may build, built or not
			for _, p in Config.get("FortBuild").plots do
				plot = plot or math.abs(x - p.x) < 9.5 and math.abs(z - p.z) < 9.5
			end
			if plot or #Workspace:GetPartBoundsInBox(CFrame.new(x, (h0 + h1) / 2, z), size, params) > 0 then
				grid.blocked[GridPath.index(grid, cx, cy)] = true
			end
			done += 1
			if done % g.perFrame == 0 then
				task.wait()
			end
		end
	end
	-- prefer the middle of lanes: extra cost next to anything solid
	for cy = 1, n do
		for cx = 1, n do
			if GridPath.free(grid, cx, cy) then
				for dy = -1, 1 do
					for dx = -1, 1 do
						if not GridPath.free(grid, cx + dx, cy + dy) then
							grid.cost[GridPath.index(grid, cx, cy)] = g.nearWallCost
						end
					end
				end
			end
		end
	end
end

-- world waypoints from `from` to spot `name` (last point = the spot itself); straight line if no route
local function route(from: Vector3, name: string): { Vector3 }
	local target = spotPos(name)
	local sx, sy = toCell(from.X, from.Z)
	local tx, ty = toCell(target.X, target.Z)
	local r = cfg.grid.snapRadius
	local fx, fy = GridPath.nearestFree(grid, sx, sy, r)
	local gx, gy = GridPath.nearestFree(grid, tx, ty, r)
	if not (fx and fy and gx and gy) then
		return { target }
	end
	local key = fx .. ":" .. fy .. ">" .. gx .. ":" .. gy
	local cached = pathCache[key]
	if not cached then
		local cells = GridPath.find(grid, fx, fy, gx, gy)
		local pts = {}
		if cells then
			for _, c in GridPath.smooth(grid, cells) do
				local x, z = cellCentre(c[1], c[2])
				table.insert(pts, Vector3.new(x, groundY(x, z), z))
			end
		end
		pathCache[key] = pts
		cached = pts
	end
	local out = table.clone(cached :: { Vector3 })
	table.insert(out, target)
	return out
end

------------------------------------------------------------------ props

local function prop(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.CanCollide = size.Y > 0.6
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function buildProps()
	local pc = cfg.props
	local WOOD, STONE, STEEL, RUST, CANVAS =
		Color3.fromRGB(105, 74, 48),
		Color3.fromRGB(110, 108, 100),
		Color3.fromRGB(80, 86, 92),
		Color3.fromRGB(122, 68, 40),
		Color3.fromRGB(120, 116, 90)
	local m = Instance.new("Model")
	m.Name = "Props"
	-- campfire: stone ring, crossed logs, fire + light (night only)
	local c = spotPos("campfire")
	local base = CFrame.new(c)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		prop(
			m,
			Vector3.new(0.9, 0.5, 0.9),
			base * CFrame.new(math.cos(a) * 1.8, 0.25, math.sin(a) * 1.8),
			STONE,
			Enum.Material.Slate
		)
	end
	for i = 1, 3 do
		prop(
			m,
			Vector3.new(3, 0.4, 0.4),
			base * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0.35, 0),
			WOOD,
			Enum.Material.Wood
		)
	end
	local core = prop(m, Vector3.new(0.6, 0.3, 0.6), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(40, 30, 25))
	core.Transparency = 1
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = pc.fire.size, pc.fire.heat
	fire.Parent = core
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness =
		Color3.fromRGB(255, 160, 80), pc.fire.light, pc.fire.brightness
	light.Parent = core
	table.insert(fireParts, fire)
	table.insert(fireParts, light)
	-- cots by the medical block
	for _, name in { "cot1", "cot2" } do
		local cp = spotPos(name)
		local cf = CFrame.new(cp)
		prop(
			m,
			Vector3.new(2.6, 0.3, 6),
			cf * CFrame.new(0, pc.cotHeight - 0.15, 0),
			CANVAS,
			Enum.Material.Fabric
		)
		for _, x in { -1.1, 1.1 } do
			for _, z in { -2.7, 2.7 } do
				prop(
					m,
					Vector3.new(0.2, pc.cotHeight - 0.3, 0.2),
					cf * CFrame.new(x, (pc.cotHeight - 0.3) / 2, z),
					STEEL,
					Enum.Material.Metal
				)
			end
		end
		prop(
			m,
			Vector3.new(2.3, 0.25, 3.2),
			cf * CFrame.new(0, pc.cotHeight + 0.6, -0.2),
			Color3.fromRGB(70, 90, 120),
			Enum.Material.Fabric
		)
		prop(
			m,
			Vector3.new(1.6, 0.3, 0.9),
			cf * CFrame.new(0, pc.cotHeight + 0.2, 2.4),
			Color3.fromRGB(220, 220, 210),
			Enum.Material.Fabric
		)
	end
	-- cook's pot on a tripod over a small fire, with steam
	local pot = CFrame.new((spotPos("pot")))
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		prop(
			m,
			Vector3.new(0.2, 3.4, 0.2),
			pot
				* CFrame.new(math.cos(a) * 1, 1.6, math.sin(a) * 1)
				* CFrame.Angles(math.sin(a) * 0.3, 0, -math.cos(a) * 0.3),
			STEEL,
			Enum.Material.Metal
		)
	end
	local kettle = prop(
		m,
		Vector3.new(1.3, 1.8, 1.8),
		pot * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(45, 45, 48),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds" -- built-in engine texture, not an asset id
	steam.Rate, steam.Lifetime, steam.Speed = 3, NumberRange.new(2, 3), NumberRange.new(1, 2)
	steam.Size = NumberSequence.new(0.6, 2.2)
	steam.Transparency = NumberSequence.new(0.6, 1)
	steam.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	steam.Parent = kettle
	local potCore = prop(m, Vector3.new(0.4, 0.2, 0.4), pot * CFrame.new(0, 0.2, 0), WOOD)
	potCore.Transparency = 1
	local potFire = Instance.new("Fire")
	potFire.Size, potFire.Heat = pc.potFire.size, pc.potFire.heat
	potFire.Parent = potCore
	-- car on jack stands, bonnet up, wheels off
	local car = CFrame.new((spotPos("car")))
	prop(m, Vector3.new(5.6, 1.9, 10.5), car * CFrame.new(0, 2.6, 0), RUST, Enum.Material.Metal)
	prop(m, Vector3.new(5.2, 1.7, 4.6), car * CFrame.new(0, 4.4, 1), RUST, Enum.Material.Metal)
	prop(
		m,
		Vector3.new(5, 0.2, 3.4),
		car * CFrame.new(0, 4.6, -4.4) * CFrame.Angles(math.rad(-55), 0, 0),
		RUST,
		Enum.Material.Metal
	)
	prop(
		m,
		Vector3.new(3.4, 1.2, 2.6),
		car * CFrame.new(0, 3.7, -3.6),
		Color3.fromRGB(50, 50, 52),
		Enum.Material.DiamondPlate
	)
	for _, x in { -2.2, 2.2 } do
		for _, z in { -3.4, 3.4 } do
			prop(
				m,
				Vector3.new(0.8, 1.7, 0.8),
				car * CFrame.new(x, 0.85, z),
				Color3.fromRGB(200, 60, 30),
				Enum.Material.Metal
			)
		end
	end
	for i = 0, 2 do
		prop(
			m,
			Vector3.new(0.9, 2.6, 2.6),
			car * CFrame.new(5, 0.45 + i * 0.9, 2) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(25, 25, 25),
			Enum.Material.Rubber,
			Enum.PartType.Cylinder
		)
	end
	-- runner crate piles (in front of the pick-up / drop-off spots)
	for _, name in { "garageCrates", "armoryCrates" } do
		local cf = CFrame.new((spotPos(name))) * CFrame.new(0, 0, -3)
		for i = 1, pc.crates do
			local row, col = (i - 1) // 2, (i - 1) % 2
			prop(
				m,
				Vector3.new(1.8, 1.3, 1.3),
				cf * CFrame.new(col * 1.9 - 0.95, 0.65 + row * 1.3, 0),
				Color3.fromRGB(96, 104, 60),
				Enum.Material.Wood
			)
		end
	end
	m.Parent = propFolder
end

------------------------------------------------------------------ residents

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function makeRig(def: any, i: number): Resident.Rig
	local look = cfg.looks[def.role]
	local r = Random.new(cfg.seed + i * 31)
	local uniform = rgb(look.uniform)
	local vest = rgb(look.vest)
	local hat = look.hat
	if look.varied then
		uniform = rgb(cfg.civilian[r:NextInteger(1, #cfg.civilian)])
		vest = rgb(cfg.civilian[r:NextInteger(1, #cfg.civilian)]):Lerp(Color3.new(0, 0, 0), 0.3)
		hat = if r:NextNumber() < 0.5 then "hood" else "none"
	end
	local usesCrate, welds = false, false
	for _, list in { def.day, def.night } do
		if type(list) == "table" then
			for _, s in list do
				usesCrate = usesCrate or s.carry == true
				welds = welds or s.act == "weld"
			end
		end
	end
	return Resident.build(folder, def.id, {
		uniform = uniform,
		vest = vest,
		skin = rgb(cfg.skins[r:NextInteger(1, #cfg.skins)]),
		hat = hat,
		rifle = look.rifle,
		armband = def.role == "medic",
		crate = usesCrate,
		torch = def.role == "guard" or def.role == "patrol",
		sparks = welds,
		gloves = look.rifle == true or def.role == "mechanic",
	})
end

local function bubble(r: Res, key: string)
	local now = os.clock()
	if r.bubble then
		r.bubble:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Bubble"
	gui.Size = UDim2.fromOffset(230, 46)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = cfg.react.greetRadius * 6
	gui.AlwaysOnTop = false
	gui.Adornee = r.rig.head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Theme.Color.Bg
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Theme.Color.Text
	label.Font = Theme.font(false)
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = Loc.t(key)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = r.rig.model
	r.bubble = gui
	r.lastGreet = now
	task.delay(cfg.react.bubbleSeconds, function()
		if r.bubble == gui then
			gui:Destroy()
			r.bubble = nil
		end
	end)
end

-- state on the rig for Studio inspection (set only when it changes): "walk:spot:act", "act:...", "hidden:..."
local function mark(r: Res, extra: string?)
	local st = r.step
	r.rig.model:SetAttribute(
		"Life",
		r.state .. ":" .. (st and st.spot or "") .. ":" .. (st and st.act or "") .. (extra or "")
	)
end

local function show(r: Res, visible: boolean)
	r.rig.model.Parent = if visible then folder else nil
end

local function startStep(r: Res)
	local step: Step
	if r.steps == "wander" then
		r.wanderN += 1
		local w = cfg.wander
		local rnd = Random.new(cfg.seed + r.slot * 977 + r.wanderN * 13)
		step = {
			spot = Life.pick(w.spots, cfg.seed + r.slot, r.wanderN),
			act = Life.pick(w.acts, cfg.seed + r.slot * 3, r.wanderN),
			dur = rnd:NextNumber(w.dur[1], w.dur[2]),
		}
	else
		local steps = r.steps :: { Step }
		r.stepI = r.stepI % #steps + 1
		step = steps[r.stepI]
	end
	r.step = step
	if r.state == "hidden" then
		-- come back out of the building the resident went into
		r.pos = spotPos("barracks")
		show(r, true)
	end
	local target = spotPos(step.spot)
	r.path = if (target - r.pos).Magnitude < 1 then {} else route(r.pos, step.spot)
	r.pathI = 1
	r.state = "walk"
	mark(r, ":" .. #r.path)
	if r.rig.crate then
		r.rig.crate.Transparency = if step.carry then 0 else 1
	end
end

local function setMode(newMode: string)
	mode = newMode
	for _, r in residents do
		r.steps = Life.routine(r.def, newMode)
		r.stepI = 0
		startStep(r)
		if r.rig.torch then
			r.rig.torch.Enabled = newMode ~= "day"
		end
	end
	local lit = newMode ~= "day"
	for _, f in fireParts do
		f.Enabled = lit
	end
	-- a guard near you shouts when a siege starts
	if newMode == "siege" then
		local cam = Workspace.CurrentCamera
		for _, r in residents do
			if
				(r.role == "guard" or r.role == "patrol")
				and cam
				and (r.pos - cam.CFrame.Position).Magnitude < 60
			then
				bubble(r, Life.pick(cfg.barks.siege, cfg.seed, r.slot))
				break
			end
		end
	end
end

local function spawnAll()
	for i, def in cfg.residents do
		local steps = Life.routine(def, "day")
		local first = if steps == "wander"
			then cfg.wander.spots[(i % #cfg.wander.spots) + 1]
			else steps[1].spot
		local p, face = spotPos(first)
		local r: Res = {
			def = def,
			role = def.role,
			rig = makeRig(def, i),
			slot = i,
			pos = p,
			yaw = math.rad(face or 0),
			steps = steps,
			stepI = 0,
			wanderN = 0,
			step = nil,
			path = {},
			pathI = 1,
			state = "act",
			actUntil = 0,
			phase = 0,
			pauseUntil = 0,
			lastGreet = -math.huge,
			lastSalute = -math.huge,
			overlay = nil,
			overlayUntil = 0,
			faceYaw = nil,
			bubble = nil,
		}
		table.insert(residents, r)
	end
end

------------------------------------------------------------------ per-frame

local function playerRoots(): { BasePart }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			table.insert(out, root)
		end
	end
	return out
end

local function blocked(r: Res, dir: Vector3, roots: { BasePart }): boolean
	for _, root in roots do
		local d = root.Position - r.pos
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude < cfg.react.blockRadius and flat.Magnitude > 0.01 and flat.Unit:Dot(dir) > 0.3 then
			return true
		end
	end
	return false
end

local function tick(r: Res, dt: number, now: number, roots: { BasePart })
	if r.state == "hidden" then
		return
	end
	local step = r.step
	if not step then
		return
	end
	if r.state == "walk" then
		local target = r.path[r.pathI]
		if not target then
			-- arrived
			r.state = "act"
			r.actUntil = now + step.dur
			r.faceYaw = nil
			if step.act == "vanish" then
				r.state = "hidden"
				mark(r)
				show(r, false)
				return
			end
			mark(r)
			if r.rig.crate and step.carry then
				r.rig.crate.Transparency = 1 -- delivered
			end
			return
		end
		local d = Vector3.new(target.X - r.pos.X, 0, target.Z - r.pos.Z)
		local dist = d.Magnitude
		if dist < 0.35 then
			r.pos = Vector3.new(target.X, target.Y, target.Z)
			r.pathI += 1
			return
		end
		local dir = d / dist
		if now < r.pauseUntil then
			return
		end
		if blocked(r, dir, roots) then
			r.pauseUntil = now + cfg.react.blockWait
			mark(r, ":blocked")
			if now - r.lastGreet > cfg.react.greetCooldown then
				bubble(r, cfg.barks.excuse[1])
			end
			return
		end
		local speed = if step.run or mode == "siege" then cfg.speed.run else cfg.speed.walk
		local move = math.min(dist, speed * dt)
		local nextPos = r.pos + dir * move
		r.pos = Vector3.new(nextPos.X, r.pos.Y + (target.Y - r.pos.Y) * math.min(1, move / dist), nextPos.Z)
		r.phase += move * cfg.stride
		local want = yawTo(dir)
		local diff = (want - r.yaw + math.pi) % (math.pi * 2) - math.pi
		r.yaw += diff * math.min(1, cfg.speed.turn * dt)
	else
		if now >= r.actUntil then
			startStep(r)
			return
		end
		local _, face = spotPos(step.spot)
		local want = r.faceYaw or (if face then math.rad(face) else r.yaw)
		local diff = (want - r.yaw + math.pi) % (math.pi * 2) - math.pi
		r.yaw += diff * math.min(1, cfg.speed.turn * 0.5 * dt)
	end
end

-- look at / greet / salute the local player (throttled)
local function react(now: number)
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local rc = cfg.react
	for _, r in residents do
		local step = r.step
		if r.state == "act" and step and step.act ~= "lie" and step.act ~= "vanish" then
			local d = root.Position - r.pos
			local dist = Vector3.new(d.X, 0, d.Z).Magnitude
			r.faceYaw = if dist < rc.faceRadius
					and step.act ~= "weld"
					and step.act ~= "kneel"
					and step.act ~= "stir"
				then yawTo(Vector3.new(d.X, 0, d.Z))
				else nil
			if
				(r.role == "guard" or r.role == "patrol")
				and dist < rc.saluteRadius
				and now - r.lastSalute > rc.saluteCooldown
			then
				r.lastSalute = now
				r.overlay, r.overlayUntil = "salute", now + 1.6
			end
			if
				dist < rc.greetRadius
				and now - r.lastGreet > rc.greetCooldown
				and math.random() < rc.greetChance
			then
				local list = if mode == "night" and step.act == "sit"
					then cfg.barks.night
					else cfg.barks[r.role]
				bubble(r, list[math.random(1, #list)])
				if r.role == "refugee" and (step.act == "idle" or step.act == "talk") then
					r.overlay, r.overlayUntil = "wave", now + 1.8
				end
			end
		end
	end
end

local function animate(r: Res, t: number)
	local step = r.step
	local act = if r.state == "walk"
		then (if (step and step.run) or mode == "siege" then "run" else "walk")
		else (step and step.act or "idle")
	local moving = r.state == "walk" and t >= r.pauseUntil
	if r.state == "walk" and not moving then
		act = "idle"
	end
	local carry = r.rig.crate ~= nil and r.rig.crate.Transparency < 1
	local p = Life.pose(act, t + r.slot * 1.3, r.phase, carry)
	if r.overlay and t < r.overlayUntil then
		local o = Life.pose(r.overlay, t, 0)
		p.armR, p.armRz = o.armR, o.armRz
	elseif r.overlay then
		r.overlay = nil
	end
	if r.rig.sparks then
		local welding = r.state == "act" and act == "weld"
		r.rig.sparks.Rate = if welding then 40 else 0
		if r.rig.sparkLight then
			r.rig.sparkLight.Brightness = if welding then 1.5 + math.random() * 2.5 else 0
		end
	end
	local rootCF
	if p.pitch ~= 0 then
		rootCF = CFrame.new(r.pos.X, r.pos.Y + cfg.props.cotHeight + 0.55, r.pos.Z - 2.6)
			* CFrame.Angles(math.rad(p.pitch), 0, 0)
	else
		local bob = if moving then math.abs(math.sin(r.phase)) * cfg.bob else 0
		rootCF = CFrame.new(r.pos.X, r.pos.Y - p.drop + bob, r.pos.Z) * CFrame.Angles(0, r.yaw, 0)
	end
	local rad = math.rad
	local cframes = Resident.solve(r.rig, rootCF, {
		head = CFrame.Angles(rad(-p.head), 0, 0),
		armL = CFrame.Angles(rad(p.armL), 0, rad(-p.armLz)),
		armR = CFrame.Angles(rad(p.armR), 0, rad(p.armRz)),
		legL = CFrame.Angles(rad(p.legL), 0, 0),
		legR = CFrame.Angles(rad(p.legR), 0, 0),
	})
	Workspace:BulkMoveTo(r.rig.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function update(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	if Vector3.new(camPos.X, 0, camPos.Z).Magnitude > cfg.activeRadius then
		return
	end
	local now = os.clock()
	local m = Life.mode(Lighting.ClockTime, Workspace:GetAttribute("SiegeState"), cfg.day)
	if m ~= mode then
		setMode(m)
	end
	local roots = playerRoots()
	for _, r in residents do
		tick(r, dt, now, roots)
	end
	if now >= nextReact then
		nextReact = now + cfg.react.checkEvery
		react(now)
	end
	frame += 1
	local lod = cfg.lod
	for _, r in residents do
		if r.state ~= "hidden" then
			local d = (r.pos - camPos).Magnitude
			local every = if d < lod.full
				then 1
				elseif d < lod.half then 2
				elseif d < lod.far then 4
				else lod.farEvery
			if every > 0 and (frame + r.slot) % every == 0 then
				animate(r, now)
			end
		end
	end
end

------------------------------------------------------------------ lifecycle

-- for the debug overlay and tests in Studio
function FL.stats(): { residents: number, hidden: number, walking: number, mode: string, ready: boolean }
	local hidden, walking = 0, 0
	for _, r in residents do
		if r.state == "hidden" then
			hidden += 1
		elseif r.state == "walk" then
			walking += 1
		end
	end
	return { residents = #residents, hidden = hidden, walking = walking, mode = mode, ready = started }
end

function FL:Start()
	cfg = Config.get("FortLife")
	task.spawn(function()
		local world = Workspace:WaitForChild("World", 120)
		local zone = world and world:WaitForChild("ZoneA", 120)
		if not zone then
			return
		end
		folder = Instance.new("Folder")
		folder.Name = "FortLife"
		folder.Parent = Workspace
		propFolder = Instance.new("Folder")
		propFolder.Name = "FortLifeProps"
		propFolder.Parent = Workspace
		local ex = movers()
		table.insert(ex, propFolder) -- ground heights ignore our own props
		rayParams.FilterDescendantsInstances = ex
		buildProps()
		scan()
		spawnAll()
		for _, r in residents do
			animate(r, os.clock())
		end
		started = true
		RunService.Heartbeat:Connect(Profile.wrap("C/FortLife", update))
	end)
end

return FL
