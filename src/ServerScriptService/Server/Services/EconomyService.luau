--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Ledger = require(Shared.Logic.Ledger)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Signal = require(Shared.Util.Signal)

local log = Logger.new("Economy")
local Economy = {}
Economy.Deps = { "DataService" }
Economy.Changed = Signal.new() -- (player, currency, amount, reason, balance)

local audit: { any } = {}
local AUDIT_MAX = 500
local data: any

function Economy:Init(all)
	data = all.DataService
end

local function push(player: Player, entry: any)
	entry.user = player.UserId
	table.insert(audit, entry)
	if #audit > AUDIT_MAX then
		table.remove(audit, 1)
	end
end

local function sync(player: Player, p: any)
	player:SetAttribute("Credits", p.credits)
	Net.fire(player, "ProfileUpdate", { credits = p.credits, tokens = p.tokens, scrap = p.scrap })
end

function Economy.add(player: Player, currency: string, amount: number, reason: string): boolean
	local p = data.get(player)
	if not p then
		return false
	end
	-- E16 bounty power-up (MayhemService): kill money is multiplied while it lasts
	if reason == "kill" and currency == "credits" and amount > 0 then
		local untilT = player:GetAttribute("BountyUntil")
		if typeof(untilT) == "number" and untilT > Workspace:GetServerTimeNow() then
			amount = math.floor(amount * Config.get("Mayhem").drops.kinds.bounty.mult + 0.5)
		end
	end
	local ok, res = Ledger.apply(p, currency, amount, reason, os.time())
	if ok then
		push(player, res)
		sync(player, p)
		-- Phase E14: "+$6 · Zombie kill" pop-ups. Only the category before ":" is sent (shop ids stay on the server).
		local category = string.match(reason, "^([%a_]+)") or "other"
		Net.fire(player, "MoneyDelta", amount, category, currency)
		Economy.Changed:Fire(player, currency, amount, reason, p[currency])
	else
		log:warn("%s add %s failed: %s", player.Name, currency, tostring(res))
	end
	return ok
end

-- Atomic spend: returns false (and changes nothing) if the player cannot afford it.
function Economy.spend(player: Player, currency: string, amount: number, reason: string): boolean
	if amount < 0 then
		return false
	end
	return Economy.add(player, currency, -amount, reason)
end

function Economy.canAfford(player: Player, currency: string, amount: number): boolean
	local p = data.get(player)
	return p ~= nil and Ledger.canAfford(p, currency, amount)
end

function Economy.recentAudit(): { any }
	return audit
end

function Economy.Start() end

return Economy
