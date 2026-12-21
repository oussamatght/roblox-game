--!strict
-- Phase E6b landmark gameplay (Config.Landmarks):
-- Ironworks substation: hold the breaker panel to restore power for the server session. Every GridLight in the
-- landmarks lights up, the panel lamp turns green, the noise draws nearby infected, and whoever pulled the breaker
-- is paid (once per session, since power then stays on).
-- Survivor camp (Greywood school yard): survivors answer with a random line; first talk per session hands over a
-- small gift (food or water).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Landmarks")
local Landmarks = {}
Landmarks.Deps = {
	"WorldService",
	"InteractService",
	"NoiseService",
	"ProgressionService",
	"EconomyService",
	"InventoryService",
	"ZombieService",
}

local interact, noise, prog, econ, inv, zs: any
local radarReady = 0
local powered = false
local gifted: { [Player]: boolean } = {}
local rng = Random.new()

function Landmarks:Init(all)
	interact, noise, prog, econ, inv =
		all.InteractService,
		all.NoiseService,
		all.ProgressionService,
		all.EconomyService,
		all.InventoryService
	zs = all.ZombieService
end

-- Phase E7 Raven radar: server-wide cooldown; reports infected, specials and bosses within range to everyone in Raven.
function Landmarks.radarScan(player: Player?, at: Vector3): (boolean, string?)
	local cfg = Config.get("Landmarks").radar
	local now = os.clock()
	if now < radarReady then
		if player then
			Net.fire(player, "Notify", "radar.cooldown", { s = math.ceil(radarReady - now) })
		end
		return false, "cooldown"
	end
	radarReady = now + cfg.cooldown
	local n, special, boss = 0, 0, 0
	for _, z in zs.all() do
		if z.hp > 0 and z.root and (z.root.Position - at).Magnitude <= cfg.range then
			n += 1
			local tier = z.cfg.tier
			if tier == "boss" or tier == "miniboss" then
				boss += 1
			elseif tier ~= "normal" then
				special += 1
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p == player or p:GetAttribute("Zone") == "E" then
			Net.fire(
				p,
				"Notify",
				if boss > 0 then "radar.reportBoss" else "radar.report",
				{ n = n, s = special, b = boss }
			)
		end
	end
	return true, nil
end

function Landmarks.isPowered(): boolean
	return powered
end

-- Restores Ironworks power. Returns false when already on.
function Landmarks.restorePower(player: Player?, at: Vector3?): boolean
	if powered then
		if player then
			Net.fire(player, "Notify", "power.already")
		end
		return false
	end
	powered = true
	workspace:SetAttribute("GridPower", true) -- Phase E10: interiors in the grid zones light up on every client
	for _, lamp in CollectionService:GetTagged("GridLight") do
		if lamp:IsA("BasePart") then
			lamp.Material = Enum.Material.Neon
			lamp.Color = Color3.fromRGB(255, 236, 200)
			for _, l in lamp:GetChildren() do
				if l:IsA("Light") then
					l.Enabled = true
				end
			end
		end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("PowerLamp") then
			d.Color = Color3.fromRGB(60, 200, 90)
		end
	end
	local cfg = Config.get("Landmarks").power
	if at then
		noise.emit(at, cfg.noiseRadius)
	end
	if player then
		prog.addXp(player, cfg.xp, "substation")
		econ.add(player, "credits", cfg.credits, "substation")
	end
	for _, p in Players:GetPlayers() do
		Net.fire(p, "Notify", "power.restored")
	end
	log:info("Ironworks power restored by %s", player and player.Name or "admin")
	return true
end

local function talk(player: Player)
	local camp = Config.get("Landmarks").camp
	Net.fire(player, "Notify", "camp.bark." .. rng:NextInteger(1, camp.barks))
	if not gifted[player] then
		gifted[player] = true
		local g = if rng:NextNumber() < 0.5 then camp.gift else camp.giftWater
		if inv.addItem(player, g.item, g.n) then
			Net.fire(player, "Notify", "camp.gift", { item = Config.get("Items")[g.item].nameKey })
		end
	end
end

function Landmarks:Start()
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		if id == "SubstationPower" then
			Landmarks.restorePower(player, part.Position)
		elseif id == "RadarScan" then
			Landmarks.radarScan(player, part.Position)
		elseif id == "CampSurvivor" then
			talk(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		gifted[p] = nil
	end)
end

return Landmarks
