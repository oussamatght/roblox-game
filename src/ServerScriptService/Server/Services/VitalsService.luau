--!strict
-- Health (Humanoid), Armor and Stamina (player attributes, auto-replicated), sprint speed, encumbrance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local PartyLogic = require(Shared.Logic.Party)
local Dodge = require(Shared.Logic.Dodge)
local Perks = require(Shared.Logic.Perks)
local Signal = require(Shared.Util.Signal)

local Vitals = {}
Vitals.Deps = { "InventoryService", "NoiseService", "ZoneService" }
Vitals.Damaged = Signal.new() -- (player, amount, sourcePos?, cause)
Vitals.DeathInterceptor = nil :: ((Player, string) -> boolean)? -- return true to stop the death (downed state)
Vitals.DamageRedirect = nil :: ((Player, number, string) -> boolean)? -- return true when something else (a vehicle hull) absorbed the hit

local BASE_SPEED, SPRINT_MULT, MAX_STAMINA = 14, 1.5, 100
local inv, noise, zones: any
local sprinting: { [Player]: boolean } = {}
local lastDrain: { [Player]: number } = {}

local function humanoid(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

function Vitals:Init(all)
	inv, noise, zones = all.InventoryService, all.NoiseService, all.ZoneService
end

function Vitals.recalc(player: Player)
	local hum = humanoid(player)
	if not hum then
		return
	end
	local speed = BASE_SPEED
		* inv.speedFactor(player)
		* Perks.mult(player, "SpeedMult")
		* (player:GetAttribute("MealSpeed") or 1)
	local held = inv.equippedId(player)
	if held then
		speed *= Config.get("Weapons")[held].moveSpeed
	end
	speed *= player:GetAttribute("AbilitySpeed") or 1 -- Assault "rush"
	local crouched = player:GetAttribute("Crouched") == true
	if crouched then
		speed *= Config.get("Controls").crouchSpeedMult
	end
	if
		sprinting[player]
		and not crouched
		and (player:GetAttribute("Stamina") or 0) > 1
		and not player:GetAttribute("Downed")
	then
		speed *= SPRINT_MULT
	end
	-- E71: on an animal its legs count, not the rider's bag and gun
	local mount = player:GetAttribute("MountSpeed")
	if type(mount) == "number" then
		speed = mount * (if sprinting[player] then Config.get("Animals").ride.gallop else 1)
	end
	speed *= player:GetAttribute("StatusSlow") or 1 -- Phase E20: creature statuses (Lib/EcoAbilities)
	speed *= player:GetAttribute("HazardSpeed") or 1 -- Phase E7: freezing / toxic water (EnvironmentService)
	if player:GetAttribute("Chilled") then
		speed *= 0.6 -- Frozen Beast freeze zones / blizzard
	end
	if player:GetAttribute("Downed") then
		speed = 4
	end
	hum.WalkSpeed = speed
end

function Vitals.damage(player: Player, amount: number, sourcePos: Vector3?, cause: string): number
	local hum = humanoid(player)
	if not hum or hum.Health <= 0 or amount <= 0 or zones.playerInSafeZone(player) then
		return 0
	end
	if player:GetAttribute("Invulnerable") then
		return 0
	end
	-- E16: nobody gets hurt while a story scene has taken over their camera (CinematicService)
	local cine = player:GetAttribute("CinematicUntil")
	if typeof(cine) == "number" and cine > Workspace:GetServerTimeNow() then
		return 0
	end
	if Vitals.DamageRedirect and Vitals.DamageRedirect(player, amount, cause) then
		return 0
	end
	-- H9: stepped aside in time
	amount *= Dodge.share(
		Config.get("Dodge"),
		cause,
		player:GetAttribute("DodgeUntil"),
		Workspace:GetServerTimeNow()
	)
	if amount <= 0 then
		return 0
	end
	-- E33: a bigger party takes a little harder hits (Config/Party.scaling by the victim's online party size)
	local size: number = player:GetAttribute("PartySize") or 1
	if size > 1 then
		local s = PartyLogic.scale(Config.get("Party").scaling, size)
		if cause == "zombie" then
			amount *= s.zombieDamage
		elseif cause == "boss" or cause == "hazard" then
			amount *= s.bossDamage
		end
	end
	amount *= Config.get("Balance").ease.damage[cause] or 1 -- E66
	-- H3: the difficulty of the save, or of the story you are a guest in
	local hard =
		Config.get("SaveSlots").difficulties[player:GetAttribute("StoryDifficulty") or player:GetAttribute(
			"Difficulty"
		) or "Normal"]
	amount *= hard and hard.damage or 1
	local armor: number = player:GetAttribute("Armor") or 0
	local absorbed = math.min(armor, amount * 0.6)
	if absorbed > 0 then
		player:SetAttribute("Armor", armor - absorbed)
	end
	local dmg = amount - absorbed
	if hum.Health - dmg <= 0 and Vitals.DeathInterceptor and Vitals.DeathInterceptor(player, cause) then
		hum.Health = 1
	else
		hum.Health = math.max(0, hum.Health - dmg)
	end
	Vitals.Damaged:Fire(player, dmg, sourcePos, cause)
	if sourcePos then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Net.fire(player, "DamageIndicator", (sourcePos - root.Position) * Vector3.new(1, 0, 1), dmg)
		end
	end
	return dmg
end

function Vitals.heal(player: Player, amount: number)
	local hum = humanoid(player)
	if hum and hum.Health > 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + amount)
	end
end

function Vitals.addArmor(player: Player, amount: number)
	player:SetAttribute(
		"Armor",
		math.min(100 + Perks.add(player, "ArmorBonus"), (player:GetAttribute("Armor") or 0) + amount)
	)
end

local function setup(player: Player)
	player:SetAttribute("Stamina", MAX_STAMINA)
	player:SetAttribute("Armor", 0)
	player:SetAttribute("Downed", false)
	sprinting[player] = false
	local hum = player.Character and player.Character:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.MaxHealth, hum.Health = 100, 100
		Vitals.recalc(player)
	end
end

function Vitals:Start()
	local function hook(p: Player)
		p.CharacterAdded:Connect(function()
			task.defer(setup, p)
		end)
		if p.Character then
			task.defer(setup, p)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	inv.Changed:Connect(Vitals.recalc)
	Net.on("Sprint", function(player, on)
		sprinting[player] = on == true
		Vitals.recalc(player)
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local hum = humanoid(p)
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and root and hum.Health > 0 then
					local st: number = p:GetAttribute("Stamina") or MAX_STAMINA
					local moving = hum.MoveDirection.Magnitude > 0.1
					if sprinting[p] and moving and st > 0 and not p:GetAttribute("Crouched") then
						if Config.get("Balance").staminaEnabled then
							st = math.max(0, st - 1.8)
						end
						lastDrain[p] = now
						if st <= 0 then
							Vitals.recalc(p)
						end
						if now - (p:GetAttribute("LastStepNoise") or 0) > 0.5 then
							p:SetAttribute("LastStepNoise", now)
							noise.emit(root.Position, 28, p.Character)
						end
					elseif now - (lastDrain[p] or 0) > 1 then
						local before = st
						st = math.min(MAX_STAMINA, st + 1.2 * (p:GetAttribute("StaminaRegenMult") or 1)) -- WATER buff
						if before <= 1 and st > 1 then
							Vitals.recalc(p)
						end
					end
					p:SetAttribute("Stamina", st)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		sprinting[p], lastDrain[p] = nil, nil
	end)
end

return Vitals
