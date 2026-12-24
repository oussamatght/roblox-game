--!strict
-- Phase E41: vehicle fuel and ammunition crates (Config/Supplies). Bought at the Garage counter into your saved stock
-- (profile.supplies), carried in the hand, and loaded into a vehicle with its Refuel / Reload prompt. The server checks
-- the crate, the vehicle's kind, who may load it (a bought vehicle of the owner or their party), the distance, and fills
-- only what is missing: the rest stays in the crate.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local SupplyLogic = require(Shared.Logic.Supplies)
local ItemModels = require(Shared.Models.ItemModels)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Supply")
local Supply = {}
Supply.Deps = { "DataService", "EconomyService", "VehicleService", "SquadService" }
Supply.Loaded = Signal.new() -- (player, vehicle, kind, amount)

local data, economy, vehicles, squad: any
local held: { [Player]: Model } = {}
local connections: { RBXScriptConnection } = {}

function Supply:Init(all)
	data, economy, vehicles, squad = all.DataService, all.EconomyService, all.VehicleService, all.SquadService
end

local function cfg(): any
	return Config.get("Supplies")
end

local function stock(player: Player): any?
	local prof = data.get(player)
	return prof and prof.supplies
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- what is left in the crate in hand of this type (a full one when none is open)
local function leftIn(s: any, id: string): number
	return s.left[id] or cfg().crates[id].amount
end

function Supply.state(player: Player): any
	local s = stock(player)
	if not s then
		return nil
	end
	local left = {}
	for id, n in s.have do
		if n > 0 and cfg().crates[id] then
			left[id] = leftIn(s, id)
		end
	end
	return { have = s.have, left = left, carrying = player:GetAttribute("Carrying") }
end

local function push(player: Player)
	Net.fire(player, "SupplyChanged", Supply.state(player))
end

function Supply.refresh(player: Player)
	push(player)
end

local function dropModel(player: Player)
	if held[player] then
		held[player]:Destroy()
		held[player] = nil
	end
end

local function setCarry(player: Player, id: string?)
	dropModel(player)
	player:SetAttribute("Carrying", id)
	player:SetAttribute("CarryLeft", nil)
	if not id then
		return
	end
	local s = stock(player)
	player:SetAttribute("CarryLeft", s and leftIn(s, id) or nil)
	-- the crate is seen in the hand by everyone (procedural model, no asset ids)
	local char = player.Character
	local hand = char
		and (
			char:FindFirstChild("RightHand")
			or char:FindFirstChild("Right Arm")
			or char:FindFirstChild("HumanoidRootPart")
		) :: BasePart?
	local m = ItemModels.forItem("supply", id)
	if m and hand and char then
		m.Name = "CarriedSupply"
		local root = m.PrimaryPart :: BasePart
		m:PivotTo(hand.CFrame * CFrame.new(0, -0.9, -0.5))
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = hand, root
		w.Parent = root
		m.Parent = char
		held[player] = m
	end
end

-- keep the hand in step with the stock (the last crate of a type used up, or bought / loaded)
local function refreshCarry(player: Player)
	local id = player:GetAttribute("Carrying")
	local s = stock(player)
	if type(id) ~= "string" or not s then
		return
	end
	if (s.have[id] or 0) <= 0 then
		setCarry(player, nil)
	else
		player:SetAttribute("CarryLeft", leftIn(s, id))
	end
end

local function nearGarage(player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == "Garage"
			and (part.Position - root.Position).Magnitude <= cfg().carry.shopRange
		then
			return true
		end
	end
	return false
end

function Supply.buy(player: Player, id: string, want: number): (boolean, string?, number?)
	local crate = cfg().crates[id]
	local s = stock(player)
	local prof = data.get(player)
	if not crate or not s or not prof then
		return false, "unknown", nil
	end
	if not nearGarage(player) then
		return false, "range", nil
	end
	local have = s.have[id] or 0
	if have >= crate.stack then
		return false, "full", nil
	end
	local n = SupplyLogic.canBuy(crate, have, want, cfg().carry.buyMax, prof.credits or 0)
	if n <= 0 then
		return false, "funds", nil
	end
	if not economy.spend(player, "credits", n * crate.price, "supply:" .. id) then
		return false, "funds", nil
	end
	s.have[id] = have + n
	data.saveSoon(player)
	refreshCarry(player)
	push(player)
	return true, nil, n
end

function Supply.carry(player: Player, id: string?): (boolean, string?)
	if id == nil then
		setCarry(player, nil)
		push(player)
		return true, nil
	end
	local s = stock(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not s or not cfg().crates[id] or (s.have[id] or 0) <= 0 then
		return false, "none"
	end
	if not hum or hum.Health <= 0 or player:GetAttribute("Downed") then
		return false, "dead"
	end
	if hum.SeatPart then
		return false, "seated"
	end
	setCarry(player, id)
	push(player)
	return true, nil
end

-- the vehicle's Refuel / Reload prompt
local function load(player: Player, v: any)
	local id = player:GetAttribute("Carrying")
	local s = stock(player)
	if type(id) ~= "string" or not s or (s.have[id] or 0) <= 0 then
		Net.fire(player, "Notify", "supply.needCrate")
		return
	end
	local crate = cfg().crates[id]
	local root = rootOf(player)
	local reach = cfg().carry.promptRange + math.max(v.cfg.size[1], v.cfg.size[3]) / 2 + 2
	if not root or (root.Position - v.chassis.Position).Magnitude > reach then
		return
	end
	-- E42 (owner: "no carrying without buying the ammo AND the vehicle"): only a vehicle that the player or a squad
	-- mate bought; test drives and vehicles nobody owns are refused
	local owner = v.owner
	if not owner or not owner.Parent or v.model:GetAttribute("TestDrive") then
		Net.fire(player, "Notify", "supply.notBought")
		return
	end
	if owner ~= player and not squad.sameSquad(player, owner) then
		Net.fire(player, "Notify", "supply.notYours")
		return
	end
	local gunnery = Config.get("Vehicles").gunnery
	if not SupplyLogic.accepts(v.cfg, gunnery, crate.kind) then
		Net.fire(player, "Notify", "supply.wrongKind", {
			crate = crate.nameKey,
			vehicle = v.cfg.nameKey,
		})
		return
	end
	local missing = vehicles.supplyMissing(v, crate.kind)
	if missing <= 0 then
		Net.fire(player, "Notify", "supply.full", { vehicle = v.cfg.nameKey })
		return
	end
	local moved, rest = SupplyLogic.transfer(leftIn(s, id), missing)
	vehicles.supplyFill(v, crate.kind, moved)
	if rest <= 0 then
		s.have[id] -= 1
		s.left[id] = nil
		if s.have[id] <= 0 then
			s.have[id] = nil
		end
	else
		s.left[id] = rest -- the unused part stays in the crate
	end
	Net.fire(player, "Notify", "supply.loaded", {
		n = moved,
		unit = cfg().kinds[crate.kind].unitKey,
		vehicle = v.cfg.nameKey,
		left = rest,
	})
	Supply.Loaded:Fire(player, v, crate.kind, moved)
	log:info("loaded", player.Name, id, moved, v.id)
	data.saveSoon(player)
	refreshCarry(player)
	push(player)
end

-- Studio test hook (AdminService `supplyload`): the same as using the prompt of the nearest vehicle
function Supply.testLoad(player: Player): string
	local root = rootOf(player)
	if not root then
		return "no character"
	end
	local best, bestD = nil, 30
	for _, v in vehicles.all() do
		if not v.dead then
			local d = (v.chassis.Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = v, d
			end
		end
	end
	if not best then
		return "no vehicle within 30 studs"
	end
	load(player, best)
	return "used the supply prompt of " .. best.id
end

function Supply:Start()
	table.insert(connections, vehicles.SupplyPrompt:Connect(load))
	local function hook(p: Player)
		table.insert(
			connections,
			p.CharacterAdded:Connect(function(char)
				setCarry(p, nil) -- respawned with empty hands; the crate stays in your stock
				local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
				if hum then
					hum.Seated:Connect(function(on)
						if on and p:GetAttribute("Carrying") then
							setCarry(p, nil) -- crates are not carried inside a vehicle
							push(p)
						end
					end)
					hum.Died:Connect(function()
						setCarry(p, nil)
					end)
				end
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
			dropModel(p)
		end)
	)
	Net.on("SupplyState", function(player: Player)
		return Supply.state(player)
	end)
	Net.on("SupplyBuy", function(player: Player, id: string, n: number)
		local ok, why, bought = Supply.buy(player, id, n)
		return { ok = ok, why = why, n = bought }
	end)
	Net.on("SupplyCarry", function(player: Player, id: string?)
		local ok, why = Supply.carry(player, id)
		if not ok then
			Net.fire(player, "Notify", "supply.carry." .. tostring(why))
		end
		return { ok = ok, why = why }
	end)
end

function Supply:Destroy()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for p in held do
		dropModel(p)
	end
end

return Supply
