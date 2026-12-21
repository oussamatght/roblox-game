--!strict
-- Magazine + reserve state per player. Pure arithmetic lives in Logic/Ammo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local AmmoLogic = require(Shared.Logic.Ammo)
local Net = require(Shared.Net.Server)

local Ammo = {}
Ammo.Deps = {}

type State = { mags: { [string]: number }, reserve: { [string]: number } }
local states: { [Player]: State } = {}

function Ammo.get(player: Player): State
	local s = states[player]
	if not s then
		s = { mags = {}, reserve = {} }
		states[player] = s
	end
	return s
end

function Ammo.reset(player: Player)
	states[player] = { mags = {}, reserve = {} }
end

-- Gives a weapon a full mag and a starting reserve (3 mags) if it has not been seen yet.
function Ammo.initWeapon(player: Player, weaponId: string, magSize: number)
	local s = Ammo.get(player)
	local cfg = Config.get("Weapons")[weaponId]
	if cfg.kind == "melee" or s.mags[weaponId] ~= nil then
		return
	end
	s.mags[weaponId] = magSize
	local cap = Config.get("Ammo")[cfg.ammoType].maxReserve
	s.reserve[cfg.ammoType] = math.max(s.reserve[cfg.ammoType] or 0, math.min(cap, cfg.mag * 3))
end

function Ammo.add(player: Player, ammoType: string, amount: number): number
	local s = Ammo.get(player)
	local cap = math.floor(Config.get("Ammo")[ammoType].maxReserve * Perks.mult(player, "AmmoCapMult"))
	local before = s.reserve[ammoType] or 0
	s.reserve[ammoType] = math.min(cap, before + amount)
	return s.reserve[ammoType] - before
end

function Ammo.consume(player: Player, weaponId: string, n: number): boolean
	local s = Ammo.get(player)
	if (s.mags[weaponId] or 0) < n then
		return false
	end
	s.mags[weaponId] -= n
	return true
end

function Ammo.finishReload(player: Player, weaponId: string, magSize: number)
	local s = Ammo.get(player)
	local cfg = Config.get("Weapons")[weaponId]
	local m, r = AmmoLogic.reload(
		s.mags[weaponId] or 0,
		s.reserve[cfg.ammoType] or 0,
		magSize,
		cfg.kind == "hitscan" and cfg.category ~= "shotgun"
	)
	s.mags[weaponId], s.reserve[cfg.ammoType] = m, r
end

function Ammo.push(player: Player, weaponId: string)
	local s = Ammo.get(player)
	local cfg = Config.get("Weapons")[weaponId]
	Net.fire(player, "AmmoUpdate", weaponId, s.mags[weaponId] or 0, s.reserve[cfg.ammoType] or 0)
end

function Ammo:Start()
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
	-- E36: a copy of the reserves (read-only for the client)
	Net.on("AmmoReserves", function(p)
		return table.clone(Ammo.get(p).reserve)
	end)
end

return Ammo
