--!strict
-- Pure currency math. Never lets balances go negative or non-finite; audit entries are plain tables.
local Ledger = {}

export type Entry = { t: number, currency: string, delta: number, balance: number, reason: string }

local CURRENCIES = { credits = true, tokens = true, scrap = true }
local MAX_BALANCE = 2e9

function Ledger.valid(currency: string): boolean
	return CURRENCIES[currency] == true
end

-- Applies delta to profile[currency]. Returns ok, errOrEntry.
function Ledger.apply(
	profile: { [string]: any },
	currency: string,
	delta: number,
	reason: string,
	now: number
): (boolean, any)
	if not CURRENCIES[currency] then
		return false, "bad currency"
	end
	if type(delta) ~= "number" or delta ~= delta or math.abs(delta) == math.huge then
		return false, "bad amount"
	end
	delta = math.floor(delta)
	local bal: number = profile[currency] or 0
	local new = bal + delta
	if new < 0 then
		return false, "insufficient"
	end
	new = math.min(new, MAX_BALANCE)
	profile[currency] = new
	return true, { t = now, currency = currency, delta = new - bal, balance = new, reason = reason } :: Entry
end

function Ledger.canAfford(profile: { [string]: any }, currency: string, amount: number): boolean
	return CURRENCIES[currency] == true and (profile[currency] or 0) >= amount
end

return Ledger
