--!strict
-- Pure marketplace rules (Phase E3): sell-back price, warehouse deposit/withdraw checks, confirmation threshold and
-- trader line picking. `market` is Config.Market.
local M = {}

-- credits paid for selling n of an item (0 = the trader won't buy it)
function M.sellPrice(market: any, item: any, n: number): number
	if not item or (item.price or 0) <= 0 or n < 1 then
		return 0
	end
	return math.max(1, math.floor(item.price * market.sellRatio)) * n
end

-- can the player sell n of this item? have = count carried
function M.canSell(market: any, item: any, have: number, n: number): (boolean, string?)
	if n < 1 or have < n then
		return false, "none"
	end
	if M.sellPrice(market, item, 1) <= 0 then
		return false, "worthless"
	end
	return true, nil
end

local function countKeys(t: { [string]: number }): number
	local c = 0
	for _, v in t do
		if v > 0 then
			c += 1
		end
	end
	return c
end

function M.storageCap(market: any, item: any): number
	return item.stack * market.storage.stackMult
end

-- deposit n from the backpack (have = carried) into storage
function M.canDeposit(
	market: any,
	storage: { [string]: number },
	itemId: string,
	item: any,
	have: number,
	n: number
): (boolean, string?)
	if not item or n < 1 or have < n then
		return false, "none"
	end
	local cur = storage[itemId] or 0
	if cur == 0 and countKeys(storage) >= market.storage.slots then
		return false, "slots"
	end
	if cur + n > M.storageCap(market, item) then
		return false, "full"
	end
	return true, nil
end

-- withdraw n from storage into the backpack (have = carried)
function M.canWithdraw(
	storage: { [string]: number },
	itemId: string,
	item: any,
	have: number,
	n: number
): (boolean, string?)
	if not item or n < 1 or (storage[itemId] or 0) < n then
		return false, "none"
	end
	if have + n > item.stack then
		return false, "full"
	end
	return true, nil
end

function M.needsConfirm(market: any, price: number, selling: boolean): boolean
	return selling or price >= market.confirmAbove
end

-- deterministic-with-seed line pick so UI can vary greetings; returns nil if the trader has no such lines
function M.line(market: any, traderId: string, kind: string, seed: number): string?
	local t = market.traders[traderId]
	local lines = t and t.lines[kind]
	if not lines or #lines == 0 then
		return nil
	end
	return lines[(math.abs(math.floor(seed)) % #lines) + 1]
end

return M
