--!strict
-- Pure survival rules (no Instances), shared by SurvivalService and specs: bleeding chance/stacks/damage, battery
-- drain, food regen, and hand-over (trading) validation. `cfg` is Config.Balance.survival.
local Survival = {}

-- chance that a hit of `damage` from the infected starts (or deepens) bleeding
function Survival.bleedChance(cfg: any, damage: number): number
	return math.clamp(cfg.bleedBase + cfg.bleedPerDamage * math.max(damage, 0), 0, 0.9)
end

function Survival.addBleed(cfg: any, stacks: number): number
	return math.min(cfg.bleedMaxStacks, stacks + 1)
end

-- E66: stacks left when the last wound is `since` seconds old; one closes every `closes` seconds
function Survival.woundsLeft(closes: number, stacks: number, since: number): number
	return math.max(0, stacks - math.floor(math.max(since, 0) / closes))
end

-- E66: health that comes back by itself in `dt` seconds (rules: Balance.ease.recover)
function Survival.recover(rules: any, health: number, max: number, since: number, dt: number): number
	if since < rules.delay then
		return 0
	end
	return math.clamp(max * rules.upTo - health, 0, rules.perSecond * dt)
end

function Survival.bleedDamage(cfg: any, stacks: number, dt: number): number
	return cfg.bleedDps * math.max(stacks, 0) * dt
end

-- battery % after dt seconds; only drains while the light is on
function Survival.batteryAfter(cfg: any, charge: number, dt: number, on: boolean): number
	if not on then
		return charge
	end
	return math.max(0, charge - cfg.batteryDrain * dt)
end

-- health restored this tick by an active food buff; returns heal, remaining seconds
function Survival.regenTick(rate: number, remaining: number, dt: number): (number, number)
	local t = math.min(remaining, dt)
	return rate * t, math.max(0, remaining - dt)
end

-- can `n` of an item be handed over? giverHas / receiverHas are current counts, stack the item's cap.
-- Returns ok, reason ("range" | "none" | "full" | "self").
function Survival.canGive(
	cfg: any,
	giverHas: number,
	receiverHas: number,
	stack: number,
	n: number,
	dist: number,
	same: boolean
): (boolean, string?)
	if same then
		return false, "self"
	end
	if dist > cfg.giveRange then
		return false, "range"
	end
	if n < 1 or giverHas < n then
		return false, "none"
	end
	if receiverHas + n > stack then
		return false, "full"
	end
	return true, nil
end

-- do the inventory counts cover a recipe's materials? Returns ok, first missing material id.
function Survival.hasMaterials(
	items: { [string]: number },
	materials: { [string]: number }?
): (boolean, string?)
	for id, n in materials or {} do
		if (items[id] or 0) < n then
			return false, id
		end
	end
	return true, nil
end

return Survival
