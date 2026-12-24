--!strict
-- Phase E57: gives the 3D bodies of infected and people knees, ankles, elbows and wrists. The limbs of a body are plain
-- meshes; each one is read once on this machine, two bones are added in memory and the mesh goes back into the same
-- part (nothing is uploaded, the server knows nothing of it). When a mesh cannot be read (a published place needs
-- "Allow Mesh / Image APIs" in its settings, or the memory for editable meshes is full) that limb simply stays stiff.
-- Logic/Limbs has the maths, ZombieAnimController asks for the angles.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local A = {}
A.Deps = {}

-- selene: allow(undefined_variable)
local Content = Content -- newer than selene's list of globals
local log = Logger.new("Limbs")
local CFG = Config.get("Limbs")

type Template = { part: MeshPart?, fit: Limbs.Fit?, size: Vector3, state: string }
type Limb = {
	part: MeshPart,
	joint: Motor6D,
	arm: boolean,
	lower: Bone,
	tip: Bone,
	axis: Vector3,
	fit: Limbs.Fit,
	k: number, -- part size / mesh size
}
export type Body = {
	model: Model,
	scale: number,
	wants: { [string]: { part: MeshPart, joint: Motor6D, key: string } },
	limbs: { [string]: Limb },
	missing: number,
	ready: boolean,
	off: boolean,
	right: Limbs.Leg?,
	left: Limbs.Leg?,
	straight: boolean,
	stiffArms: boolean,
	groundR: number,
	groundL: number,
	grip: Motor6D?,
}

local LIMBS = {
	["right arm"] = "Right Shoulder",
	["left arm"] = "Left Shoulder",
	["right leg"] = "Right Hip",
	["left leg"] = "Left Hip",
}

local templates: { [string]: Template } = {}
local queue: { { id: string, size: Vector3, pivot: Vector3, arm: boolean, tries: number } } = {}
local working = 0
local kept = 0
local keep: { any } = {} -- the meshes behind the parts: a part goes blank when its mesh is collected
A.stats = { ready = 0, failed = 0, waiting = 0, seconds = 0, note = "" }

local function prepare(id: string, size: Vector3, pivot: Vector3, arm: boolean): (boolean, any)
	local mesh = (AssetService :: any):CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = false })
	if not mesh then
		return false, "no memory left"
	end
	local t0 = os.clock()
	local ids = mesh:GetVertices()
	local points = table.create(#ids)
	for i, v in ids do
		points[i] = mesh:GetPosition(v)
	end
	local shape = if arm then CFG.fit.arm else CFG.fit.leg
	local fit = Limbs.fit(points, pivot, shape, CFG.fit)
	if not fit then
		mesh:Destroy()
		log:info("no joint found in " .. id)
		return true, nil
	end
	local upper = mesh:AddBone({ Name = "Upper", CFrame = CFrame.new(fit.pivot), Virtual = false })
	local lower =
		mesh:AddBone({ Name = "Lower", ParentId = upper, CFrame = CFrame.new(fit.mid), Virtual = false })
	local tip =
		mesh:AddBone({ Name = "Tip", ParentId = lower, CFrame = CFrame.new(fit.tip), Virtual = false })
	local bones = { upper, lower, tip }
	for i, v in ids do
		local a, b, c = Limbs.weights(points[i], fit, CFG.fit)
		mesh:SetVertexBones(v, bones)
		mesh:SetVertexBoneWeights(v, { a, b, c })
	end
	A.stats.seconds += os.clock() - t0
	-- A mesh that may grow books a lot of the small budget for editable meshes, so it only lives for a moment: its
	-- content moves into the data model (no limit met with 140 limbs); a fixed-size copy (room for ~125) is plan B.
	local asset = AssetService :: any
	local moved, _, content = pcall(asset.CreateDataModelContentAsync, asset, Content.fromObject(mesh))
	if not moved or not content then
		local copy = asset:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
		if not copy then
			mesh:Destroy()
			return false, "no memory left"
		end
		table.insert(keep, copy)
		content = Content.fromObject(copy)
	end
	mesh:Destroy()
	local part = asset:CreateMeshPartAsync(content)
	return true, { part = part, fit = fit }
end

-- most of the time goes into fetching a mesh, so a few are on their way at once
local function work()
	if working >= CFG.load.workers or #queue == 0 then
		return
	end
	working += 1
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1) :: any
			local tpl = templates[job.id]
			if kept >= CFG.load.max then
				tpl.state = "failed"
				continue
			end
			A.stats.waiting = #queue + 1
			local ok, done, result = pcall(prepare, job.id, job.size, job.pivot, job.arm)
			if ok and done and result then
				tpl.part, tpl.fit, tpl.state = result.part, result.fit, "ready"
				kept += 1
				A.stats.ready += 1
			elseif ok and done then
				tpl.state = "failed"
				A.stats.failed += 1
			else
				-- usually the others that are open at this moment fill the memory: wait for them and try again
				job.tries += 1
				A.stats.note = tostring(if ok then result else done)
				if job.tries < CFG.load.tries then
					table.insert(queue, job)
					task.wait(CFG.load.again)
				else
					tpl.state = "failed"
					A.stats.failed += 1
					if A.stats.failed == 1 then
						log:warn("limbs stay stiff: " .. A.stats.note)
					end
				end
			end
			task.wait(CFG.load.gap)
		end
		working -= 1
		A.stats.waiting = #queue
	end)
	work()
end

-- the rest pose of the limb part in torso space
local function rest(joint: Motor6D, part: MeshPart): CFrame
	local host = joint.C0 * joint.C1:Inverse()
	local weld = part:FindFirstChildOfClass("Weld")
	return if joint.Part1 == part or not weld then host else host * weld.C0
end

-- Finds the limbs of a creature body (Art_...) or of an NPC body (Body folder); nil when it has none.
function A.attach(model: Model, torso: BasePart, scale: number): Body?
	if not CFG.enabled then
		return nil
	end
	local source = model:GetAttribute("ArtSource")
	local stiff = type(source) == "string" and CFG.stiff[source]
	if stiff == "all" then
		return nil
	end
	local body = model:FindFirstChild("Body")
	local wants: { [string]: any } = {}
	local n = 0
	for name, jointName in LIMBS do
		local part = model:FindFirstChild("Art_" .. name) or (body and body:FindFirstChild(name))
		local joint = torso:FindFirstChild(jointName)
		if part and part:IsA("MeshPart") and joint and joint:IsA("Motor6D") and part.MeshId ~= "" then
			wants[name] = { part = part, joint = joint }
			n += 1
		end
	end
	if n < 4 then
		return nil
	end
	local b: Body = {
		model = model,
		scale = scale,
		wants = wants,
		limbs = {},
		missing = n,
		ready = false,
		off = false,
		straight = true,
		stiffArms = stiff == "arms",
		groundR = 0,
		groundL = 0,
	}
	for name, w in wants do
		local part = w.part :: MeshPart
		local at = rest(w.joint, part)
		local tpl = templates[part.MeshId]
		if not tpl then
			tpl = { size = part.MeshSize, state = "waiting" }
			templates[part.MeshId] = tpl
			local k = part.MeshSize / part.Size
			table.insert(queue, {
				id = part.MeshId,
				size = part.MeshSize,
				pivot = at:PointToObjectSpace(w.joint.C0.Position) * k,
				arm = string.find(name, "arm") ~= nil,
				tries = 0,
			})
		end
		w.key = part.MeshId
	end
	work()
	return b
end

local function bone(name: string, at: Vector3, parent: Instance): Bone
	local b = Instance.new("Bone")
	b.Name = name
	b.CFrame = CFrame.new(at)
	b.Parent = parent
	return b
end

local function leg(b: Body, l: Limb): Limbs.Leg
	local at = rest(l.joint, l.part)
	local s = b.scale
	local hip = (at * (l.fit.pivot * l.k)) / s
	local knee = (at * (l.fit.mid * l.k)) / s
	local ankle = (at * (l.fit.tip * l.k)) / s
	local up, low = knee - hip, ankle - knee
	local sole = (at * CFrame.new(0, -l.part.Size.Y / 2, 0)).Position.Y / s
	return {
		hip = hip,
		upper = up.Magnitude,
		lower = low.Magnitude,
		thigh = math.atan2(-up.Z, -up.Y),
		shin = math.atan2(-low.Z, -low.Y),
		ankle = math.max(ankle.Y - sole, 0.05),
	}
end

-- puts the prepared meshes into the parts of this body as soon as they are there
function A.update(b: Body): boolean
	if b.ready or b.off then
		return b.ready
	end
	for name, w in b.wants do
		if b.limbs[name] then
			continue
		end
		local tpl = templates[w.key]
		if tpl.state == "failed" then
			b.off = true -- one stiff limb: the whole body stays as it was
			return false
		elseif tpl.state ~= "ready" then
			return false
		end
	end
	for name, w in b.wants do
		local part, joint = w.part, w.joint
		local tpl = templates[w.key]
		local fit = tpl.fit :: Limbs.Fit
		local texture, size = part.TextureID, part.Size
		local ok = pcall(part.ApplyMesh, part, tpl.part :: MeshPart)
		if not ok then
			b.off = true
			return false
		end
		part.TextureID, part.Size = texture, size
		local k = size.X / math.max(tpl.size.X, 1e-3)
		local at = rest(joint, part)
		local arm = string.find(name, "arm") ~= nil
		-- a knee turns about the axis across the body, an elbow brings the hand forward
		local across = Vector3.xAxis
		if arm then
			local d = at:VectorToWorldSpace(fit.dir)
			local c = d:Cross(-Vector3.zAxis)
			across = if c.Magnitude > 0.1 then c.Unit else across
		end
		local upper = bone("Upper", fit.pivot * k, part)
		local lower = bone("Lower", (fit.mid - fit.pivot) * k, upper)
		b.limbs[name] = {
			part = part,
			joint = joint,
			arm = arm,
			lower = lower,
			tip = bone("Tip", (fit.tip - fit.mid) * k, lower),
			axis = at:VectorToObjectSpace(across),
			fit = fit,
			k = k,
		}
	end
	b.right, b.left = leg(b, b.limbs["right leg"]), leg(b, b.limbs["left leg"])
	b.ready = true
	return true
end

local function set(l: Limb, bend: number, tip: number)
	l.lower.Transform = CFrame.fromAxisAngle(l.axis, bend)
	l.tip.Transform = CFrame.fromAxisAngle(l.axis, tip)
end

function A.pose(b: Body, p: Limbs.Bent)
	b.straight = false
	set(b.limbs["right leg"], -p.rk, p.rf)
	set(b.limbs["left leg"], -p.lk, p.lf)
	set(b.limbs["right arm"], p.re, -p.rw)
	set(b.limbs["left arm"], p.le, -p.lw)
	local grip = b.grip
	if grip then
		-- the gun in the right hand follows the forearm
		local l = b.limbs["right arm"]
		local host = grip.Part0
		if host then
			local weld = l.part:FindFirstChildOfClass("Weld")
			local elbow = (if weld then weld.C0 else CFrame.identity) * (l.fit.mid * l.k)
			local axis = (if weld then weld.C0.Rotation else CFrame.identity) * l.axis
			local move = CFrame.new(elbow) * CFrame.fromAxisAngle(axis, p.re) * CFrame.new(-elbow)
			grip.Transform = grip.C0:Inverse() * move * grip.C0
		end
	end
end

-- far away: back to stiff limbs, once
function A.rest(b: Body)
	if b.straight or not b.ready then
		return
	end
	b.straight = true
	for _, l in b.limbs do
		l.lower.Transform, l.tip.Transform = CFrame.identity, CFrame.identity
	end
	if b.grip then
		b.grip.Transform = CFrame.identity
	end
end

local rays = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

function A.frame()
	rays = 0
end

-- Height of the ground under both feet compared with the body's own floor (scale 1), eased. Only for a few close
-- bodies per frame; the others keep their last value.
function A.feel(b: Body, root: BasePart, dt: number, distance: number, skip: { Instance })
	local g = CFG.ground
	if distance > g.range then
		b.groundR, b.groundL = 0, 0
		return
	end
	if rays >= g.perFrame then
		return
	end
	rays += 1
	rayParams.FilterDescendantsInstances = skip
	local s = b.scale
	local cf = root.CFrame
	local k = 1 - math.exp(-dt * g.ease)
	local function under(l: Limbs.Leg?): number
		local x = if l then l.hip.X else 0
		local from = cf * Vector3.new(x * s, (g.step - 3) * s, 0)
		local hit = Workspace:Raycast(from, Vector3.new(0, -2 * g.step * s, 0), rayParams)
		if not hit then
			return 0
		end
		return math.clamp((hit.Position.Y - (cf.Position.Y - 3 * s)) / s, -g.step, g.step)
	end
	b.groundR += (under(b.right) - b.groundR) * k
	b.groundL += (under(b.left) - b.groundL) * k
end

return A
