--!strict
-- Phase E9: death consequences by server mode (Config/Coop.death): credit loss, dropped-gear cache (hardcore),
-- Weakened max health after respawning, respawn delay and respawn at the nearest secured safe house.
-- The mode is a workspace attribute ("DeathMode") so every client can show it; only Studio or the private server
-- owner can change it (Logic/Coop.canSetRules).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Coop = require(Shared.Logic.Coop)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Death")
local Death = {}
Death.Deps = {
	"DataService",
	"EconomyService",
	"InventoryService",
	"ShelterService",
	"AntiExploitService",
	"VitalsService",
}
-- E42: respawn at the world checkpoint; H2: inside the story chapter
Death.LazyDeps = { "CheckpointService", "ChapterService" }
Death.Died = Signal.new() -- (player, report)

local data, economy, inv, shelter, anti, vitals: any
local services: any
local pending: { [Player]: { at: Vector3?, weakened: number } } = {}

function Death:Init(all)
	data, economy, inv, shelter =
		all.DataService, all.EconomyService, all.InventoryService, all.ShelterService
	anti, vitals = all.AntiExploitService, all.VitalsService
	services = all
end

local function cfg(): any
	return Config.get("Coop").death
end

function Death.mode(): (string, any)
	local id = Workspace:GetAttribute("DeathMode")
	local c = cfg()
	if type(id) ~= "string" or not c.modes[id] then
		id = c.default
	end
	return id :: string, c.modes[id :: string]
end

function Death.setMode(player: Player?, id: string): (boolean, string?)
	if not cfg().modes[id] then
		return false, "unknown"
	end
	if player and not Coop.canSetRules(RunService:IsStudio(), player.UserId, game.PrivateServerOwnerId) then
		return false, "owner"
	end
	Workspace:SetAttribute("DeathMode", id)
	Players.RespawnTime = cfg().modes[id].respawnDelay
	for _, p in Players:GetPlayers() do
		Net.fire(p, "Notify", "coop.modeSet", { mode = "coop.mode." .. id })
	end
	log:info("death mode", id)
	return true, nil
end

-- Hardcore: carried consumables go into a cache at the death spot that only their owner can open.
local function dropCache(player: Player, pos: Vector3): number
	local s = inv.get(player)
	if not s then
		return 0
	end
	local items: { [string]: number } = {}
	local n = 0
	for id, count in s.items do
		items[id] = count
		n += count
	end
	if n == 0 then
		return 0
	end
	for id, count in items do
		inv.take(player, id, count)
	end
	local c = cfg()
	local p = Instance.new("Part")
	p.Name = "GearCache"
	p.Size = Vector3.new(2.4, 1.2, 1.6)
	p.Anchored, p.CanCollide = true, false
	p.Color, p.Material = Color3.fromRGB(70, 80, 60), Enum.Material.Fabric
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0))
	p.CFrame = CFrame.new((hit and hit.Position or pos) + Vector3.new(0, 0.6, 0))
	p:SetAttribute("Owner", player.UserId)
	p:SetAttribute("LocKey", "coop.cache")
	p:SetAttribute("ActionKey", "coop.cacheTake")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(235, 160, 30), 10, 1
	light.Parent = p
	local pp = Instance.new("ProximityPrompt")
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 1, c.cacheRange, false
	pp.Parent = p
	pp.Triggered:Connect(function(who: Player)
		if who ~= player or not p.Parent then
			return
		end
		for id, count in items do
			inv.addItem(who, id, count)
		end
		p:Destroy()
		Net.fire(who, "Notify", "coop.cacheBack")
	end)
	p.Parent = Workspace
	task.delay(c.cacheLife, function()
		if p.Parent then
			p:Destroy()
		end
	end)
	return n
end

local function onDied(player: Player, pos: Vector3?)
	local id, mode = Death.mode()
	local prof = data.get(player)
	local lost = 0
	if prof then
		prof.stats.deaths = (prof.stats.deaths or 0) + 1
		lost = Coop.creditLoss(mode, prof.credits or 0)
		if lost > 0 then
			economy.spend(player, "credits", lost, "death")
		end
	end
	local dropped = (mode.dropItems and pos) and dropCache(player, pos :: Vector3) or 0
	local story = services.ChapterService
	local at = (story and story.respawnAt(player)) or Coop.respawnPoint(mode, pos, shelter.securedSpots())
	local cps = services.CheckpointService
	if not at and cps then
		at = cps.respawnAt(player, pos) -- E42: died in the world of your checkpoint: back at the flag
	end
	pending[player] = { at = at, weakened = mode.weakened }
	local report = {
		mode = id,
		lost = lost,
		dropped = dropped,
		cache = dropped > 0 and pos or nil,
		respawnIn = mode.respawnDelay,
		safehouse = at ~= nil,
		weakened = mode.weakened,
	}
	Net.fire(player, "DeathReport", report)
	Death.Died:Fire(player, report)
end

local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not hum then
		return
	end
	hum.Died:Connect(function()
		onDied(player, root and root.Position)
		-- fallback: the engine's auto-respawn was seen not to fire in a Studio test; respawn if still dead
		local _, mode = Death.mode()
		task.delay(mode.respawnDelay + 2, function()
			if player.Parent and player.Character == char then
				log:warn("auto-respawn did not happen; respawning", player.Name)
				player:LoadCharacter()
			end
		end)
	end)
	local p = pending[player]
	pending[player] = nil
	if not p then
		return
	end
	-- wait for VitalsService to reset health first, then apply the respawn point and Weakened
	task.delay(0.5, function()
		if player.Character ~= char then
			return
		end
		if p.at then
			anti.exempt(player, 3)
			char:PivotTo(CFrame.new(p.at))
		end
		if p.weakened > 0 then
			local full = hum.MaxHealth
			hum.MaxHealth = full * cfg().weakenedHealth
			hum.Health = math.min(hum.Health, hum.MaxHealth)
			player:SetAttribute("WeakenedUntil", Workspace:GetServerTimeNow() + p.weakened)
			task.delay(p.weakened, function()
				if player.Character == char and hum.Health > 0 then
					hum.MaxHealth = full
					player:SetAttribute("WeakenedUntil", nil)
					vitals.recalc(player)
				end
			end)
		end
	end)
end

function Death:Start()
	Death.setMode(nil, Death.mode())
	local function hook(p: Player)
		p.CharacterAdded:Connect(function(c)
			onCharacter(p, c)
		end)
		if p.Character then
			task.spawn(onCharacter, p, p.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		pending[p] = nil
	end)
	Net.on("CoopRules", function(player, id: string?)
		if id then
			local ok, why = Death.setMode(player, id)
			return { ok = ok, why = why }
		end
		local cur = Death.mode()
		return {
			mode = cur,
			order = cfg().order,
			modes = cfg().modes,
			canSet = Coop.canSetRules(RunService:IsStudio(), player.UserId, game.PrivateServerOwnerId),
		}
	end)
end

return Death
