--!strict
-- Downed state: lethal damage downs a player instead (if someone else is up to help). Crawl speed, hold-to-revive
-- ProximityPrompt on the downed player (Medic class / perks revive faster), reward + stats.
-- E40: no bleed-out. A downed player waits as long as they like (extra hits do nothing) or gives up: they die and
-- respawn at base, and may then rejoin a living teammate once (Config/Coop.downed). If nobody is left standing to
-- revive, every downed player dies as before (normal death / respawn).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Coop = require(Shared.Logic.Coop)
local Perks = require(Shared.Logic.Perks)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Revive")
local Revive = {}
Revive.Deps = { "VitalsService", "SquadService", "DataService", "ProgressionService", "AntiExploitService" }
-- used at run time only (rejoin target rules); declared lazily so the boot order has no cycle
Revive.LazyDeps = { "MissionService", "WorldProgressionService", "ZombieService" }
Revive.Revived = Signal.new() -- (downed, reviver)
Revive.GaveUp = Signal.new() -- (player)
Revive.Rejoined = Signal.new() -- (player, teammate)

local vitals, squad, data, progression, anti: any
local services: any
local prompts: { [Player]: ProximityPrompt } = {}
local lastRejoin: { [Player]: number } = {}
local connections: { RBXScriptConnection } = {}
-- Studio only (admin `downme`): treat a solo tester as if a teammate could revive them, to check the downed flow
local soloTest: { [Player]: boolean } = {}

function Revive:Init(all)
	vitals, squad, data, progression, anti =
		all.VitalsService, all.SquadService, all.DataService, all.ProgressionService, all.AntiExploitService
	services = all
end

local function humOf(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function up(p: Player): boolean
	local hum = humOf(p)
	return hum ~= nil and hum.Health > 0 and not p:GetAttribute("Downed")
end

-- downed only matters if someone else is alive and up to revive you
local function others(player: Player): boolean
	if soloTest[player] then
		return true
	end
	for _, p in Players:GetPlayers() do
		-- H2: only somebody in the same story (or outside like you) can come and help
		local near = p:GetAttribute("ChapterHost") == player:GetAttribute("ChapterHost")
		if p ~= player and near and up(p) then
			return true
		end
	end
	return false
end

local function clear(player: Player)
	player:SetAttribute("Downed", nil)
	player:SetAttribute("DownedChoice", nil)
	player:SetAttribute("BleedUntil", nil) -- pre-E40 attribute; nothing sets it now
	if prompts[player] then
		prompts[player]:Destroy()
		prompts[player] = nil
	end
	vitals.recalc(player)
end

-- the downed player dies for real (gave up, or nobody is left to revive)
local function finish(player: Player)
	clear(player)
	local hum = humOf(player)
	if hum then
		hum.Health = 0 -- set directly: VitalsService's death interceptor is not asked again
	end
end

local function down(player: Player)
	local balance = Config.get("Balance")
	player:SetAttribute("Downed", true)
	player:SetAttribute("DownedChoice", nil)
	vitals.recalc(player)
	local root = rootOf(player)
	if not root then
		return
	end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "RevivePrompt"
	pp.ActionText = "" -- localized on the client (InteractController reads LocKey on the parent)
	pp.HoldDuration = balance.reviveSeconds
	pp.MaxActivationDistance = 8
	pp.RequiresLineOfSight = false
	pp.Parent = root
	root:SetAttribute("LocKey", "revive.prompt")
	prompts[player] = pp
	pp.PromptButtonHoldBegan:Connect(function(reviver)
		-- medics revive faster: shorten the hold for this attempt
		local prof = data.get(reviver)
		local medic = (prof and prof.skills.class == "Medic") and balance.medicReviveMult or 1
		pp.HoldDuration = balance.reviveSeconds * medic * Perks.mult(reviver, "ReviveMult")
	end)
	pp.Triggered:Connect(function(reviver)
		if reviver == player or not up(reviver) or not player:GetAttribute("Downed") then
			return
		end
		local hum = humOf(player)
		if not hum then
			return
		end
		clear(player)
		hum.Health = hum.MaxHealth * balance.reviveHealthFraction
		local prof = data.get(reviver)
		if prof then
			prof.stats.revives += 1
		end
		progression.addXp(reviver, balance.reviveXp, "revive")
		for _, p in squad.members(player) do
			Net.fire(p, "Notify", "revive.done", { name = player.DisplayName })
		end
		Revive.Revived:Fire(player, reviver)
	end)
	for _, p in squad.members(player) do
		if p ~= player then
			Net.fire(p, "Notify", "revive.needed", { name = player.DisplayName })
		end
	end
end

local function giveUp(player: Player): (boolean, string?)
	if not player:GetAttribute("Downed") then
		return false, "notDowned"
	end
	local cfg = Config.get("Coop").downed
	player:SetAttribute("RejoinUntil", Workspace:GetServerTimeNow() + cfg.rejoinWindow)
	for _, p in squad.members(player) do
		if p ~= player then
			Net.fire(p, "Notify", "revive.gaveUp", { name = player.DisplayName })
		end
	end
	Revive.GaveUp:Fire(player)
	finish(player)
	return true, nil
end

-- teammates: your party if you have one, otherwise everyone on this co-op server
local function teammates(player: Player): { Player }
	local list = squad.members(player)
	if #list <= 1 then
		list = Players:GetPlayers()
	end
	local out = {}
	for _, p in list do
		if p ~= player then
			table.insert(out, p)
		end
	end
	return out
end

local function inBossFight(pos: Vector3, radius: number): boolean
	local zs = services.ZombieService
	for _, z in zs.all() do
		if z.cfg.tier == "boss" and z.root and (z.root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	return false
end

-- may `player` be put next to `mate` right now?
local function reachable(player: Player, mate: Player): boolean
	local root = rootOf(mate)
	if not root or not up(mate) or mate:GetAttribute("Trial") ~= nil then
		return false
	end
	if (mate:GetAttribute("CinematicUntil") or 0) > Workspace:GetServerTimeNow() then
		return false
	end
	local world = services.ZombieService.worldAt(root.Position)
	return world == nil or services.WorldProgressionService.unlocked(player, world)
end

local function landingSpot(mate: Player, offset: number): CFrame
	local root = rootOf(mate) :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if vehicles then
		table.insert(ignore, vehicles)
	end
	params.FilterDescendantsInstances = ignore
	local back = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local dir = if back.Magnitude > 0.01 then back.Unit else Vector3.new(0, 0, 1)
	local spot = root.Position - dir * offset
	local hit = Workspace:Raycast(spot + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), params)
	local at = if hit then hit.Position + Vector3.new(0, 3, 0) else root.Position + Vector3.new(0, 3, 0)
	return CFrame.lookAt(at, Vector3.new(root.Position.X, at.Y, root.Position.Z))
end

local function rejoin(player: Player): (boolean, string?)
	local cfg = Config.get("Coop").downed
	local now = Workspace:GetServerTimeNow()
	if (player:GetAttribute("RejoinUntil") or 0) <= now then
		return false, "expired"
	end
	if os.clock() - (lastRejoin[player] or -math.huge) < cfg.rejoinCooldown then
		return false, "cooldown"
	end
	lastRejoin[player] = os.clock()
	local hum, root = humOf(player), rootOf(player)
	if not hum or not root or not up(player) then
		return false, "dead"
	end
	if hum.SeatPart then
		return false, "seated"
	end
	if player:GetAttribute("Trial") ~= nil then
		return false, "trial"
	end
	local cands: { Coop.RejoinCandidate } = {}
	for _, mate in teammates(player) do
		local mRoot = rootOf(mate)
		if mRoot then
			table.insert(cands, {
				key = mate,
				ok = reachable(player, mate),
				boss = inBossFight(mRoot.Position, cfg.bossRadius),
				mission = services.MissionService.runOf(mate) ~= nil,
				dist = (mRoot.Position - root.Position).Magnitude,
			})
		end
	end
	local mate = Coop.pickRejoin(cands) :: Player?
	if not mate then
		return false, "none"
	end
	anti.exempt(player, 4)
	player.Character:PivotTo(landingSpot(mate, cfg.landOffset))
	player:SetAttribute("RejoinUntil", nil)
	Net.fire(mate, "Notify", "rejoin.arrived", { name = player.DisplayName })
	Revive.Rejoined:Fire(player, mate)
	log:info("rejoin", player.Name, "->", mate.Name)
	return true, mate.DisplayName
end

-- Studio test hook (AdminService `downme`): down this player now, as if a teammate were present
function Revive.testDown(player: Player, on: boolean)
	soloTest[player] = if on then true else nil
	if on and not player:GetAttribute("Downed") then
		down(player)
	end
end

function Revive:Start()
	vitals.DeathInterceptor = function(player: Player, _cause: string): boolean
		if player:GetAttribute("Downed") then
			return true -- E40: hits while downed change nothing; only giving up or "nobody left" ends it
		end
		if not others(player) then
			return false
		end
		down(player)
		return true
	end
	-- fallback: when nobody is left standing (all down, the rest left), the downed players die normally
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Downed") and not others(p) then
					log:info("nobody left to revive", p.Name)
					finish(p)
				end
			end
		end
	end)
	local function hook(p: Player)
		table.insert(
			connections,
			p.CharacterAdded:Connect(function()
				clear(p)
			end)
		)
	end
	table.insert(connections, Players.PlayerAdded:Connect(hook))
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(p)
			prompts[p] = nil
			lastRejoin[p] = nil
			soloTest[p] = nil
		end)
	)
	Net.on("DownedChoice", function(player: Player, choice: string)
		if choice == "giveup" then
			local ok, why = giveUp(player)
			return { ok = ok, why = why }
		end
		if not player:GetAttribute("Downed") then
			return { ok = false, why = "notDowned" }
		end
		player:SetAttribute("DownedChoice", "wait")
		return { ok = true }
	end)
	Net.on("RejoinTeammate", function(player: Player)
		local ok, why = rejoin(player)
		if not ok then
			Net.fire(player, "Notify", "rejoin.refused", { why = "rejoin.why." .. tostring(why) })
		end
		return { ok = ok, why = if ok then nil else why, name = if ok then why else nil }
	end)
end

function Revive:Destroy()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
end

return Revive
