--!strict
-- Phase E26: the sky world (Config.SkyIsland, Zone O = World 14 Stormcrest Isle).
--   * Sky lift: the "SkyLiftUp" console at the ground station (inside the east wall) carries a player whose World 14
--     is open to the island's landing pad; "SkyLiftDown" on the pad brings them back. Server-checked: range to the
--     console, world access, a per-player cooldown; the move is exempted from the anti-cheat speed check.
--   * Fall catch: a player falling fast below the island (in its airspace) is put back on the landing pad; infected
--     that fall off are removed (bosses have their own fall guard in BossService).
-- Helicopters and planes reach the island by air (MapData.airBase lifts their ceiling near it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local MapData = require(Shared.Logic.MapData)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("SkyIsland")
local Sky = {}
Sky.Deps = { "InteractService", "WorldProgressionService", "AntiExploitService", "ZombieService" }

local interact, campaign, guard, zs: any
local nextRide: { [Player]: number } = {}

function Sky:Init(all)
	interact, campaign, guard, zs =
		all.InteractService, all.WorldProgressionService, all.AntiExploitService, all.ZombieService
end

local function cfg(): any
	return Config.get("SkyIsland")
end

local function zone(): any
	return Config.get("Zones")[cfg().zone]
end

local function worldId(): number
	return zone().world
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- where a ride (or a catch) puts a player: on the pad, facing into the island / away from the wall
local function landingCF(): CFrame
	local c, z = cfg(), zone()
	local at =
		Vector3.new(c.landing[1], z.altitude + Config.get("Campaign").travel.arrivalHeight, c.landing[2])
	return CFrame.lookAt(at, Vector3.new(z.center[1], at.Y, z.center[2]))
end

local function groundCF(): CFrame
	local g = cfg().ground
	local at = Vector3.new(g[1], Config.get("Campaign").travel.arrivalHeight, g[2])
	return CFrame.lookAt(at, at - Vector3.new(1, 0, 0))
end

local function move(player: Player, root: BasePart, to: CFrame)
	guard.exempt(player, 4) -- the server's own jump, not a speed hack
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = to
	Net.fireAll("EcoFx", "burst", to.Position, 6)
end

-- the lift consoles (InteractService already checked the prompt's range; check it again against the part)
function Sky.ride(player: Player, up: boolean, part: BasePart?): (boolean, string?)
	local root = rootOf(player)
	if not root or player:GetAttribute("Downed") or player:GetAttribute("VehicleRole") then
		return false, "busy"
	end
	if part and (part.Position - root.Position).Magnitude > cfg().liftRange + 6 then
		return false, "range"
	end
	local now = os.clock()
	if (nextRide[player] or 0) > now then
		return false, "cooldown"
	end
	if up and not campaign.unlocked(player, worldId()) then
		Net.fire(player, "Notify", "world.locked", { world = worldId(), prev = worldId() - 1 })
		return false, "locked"
	end
	nextRide[player] = now + cfg().cooldown
	Net.fireAll("EcoFx", "burst", root.Position, 5)
	move(player, root, if up then landingCF() else groundCF())
	Net.fire(player, "Notify", if up then "lift.arrived" else "lift.down.done")
	return true, nil
end

-- true while a body at `pos` falling at `vy` has dropped off the island (inside its airspace, under its ground)
function Sky.falling(pos: Vector3, vy: number): boolean
	local base = MapData.airBase(pos.X, pos.Z)
	if base <= 0 then
		return false
	end
	local below = cfg().fallBelow
	return vy < -25 and pos.Y < base - below and pos.Y > base - below - 300
end

function Sky:Start()
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		if id == "SkyLiftUp" then
			Sky.ride(player, true, part)
		elseif id == "SkyLiftDown" then
			Sky.ride(player, false, part)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		nextRide[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(cfg().checkEvery)
			for _, p in Players:GetPlayers() do
				local root = rootOf(p)
				if
					root
					and not p:GetAttribute("VehicleRole")
					and Sky.falling(root.Position, root.AssemblyLinearVelocity.Y)
				then
					move(p, root, landingCF())
					Net.fire(p, "Notify", "sky.caught")
					log:info("%s caught falling off the island", p.Name)
				end
			end
			for _, z in zs.all() do
				local r = z.root
				if
					r
					and r.Parent
					and z.state ~= "Dead"
					and not z.model:GetAttribute("Boss")
					and Sky.falling(r.Position, r.AssemblyLinearVelocity.Y)
				then
					zs.despawn(z)
				end
			end
		end
	end)
end

return Sky
