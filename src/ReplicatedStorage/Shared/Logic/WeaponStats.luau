--!strict
-- Phase E30: a weapon's strengths as bars (0..1) for the shop and the Gunsmith. Owner: "add a bar when I buy a weapon
-- to see all its advantages" and "I see the result if I fit a stabilizer". Each bar reads the SAME effective numbers
-- the server uses for every shot (Logic/Stats + Logic/Combat), so what the bar shows is what happens to the infected.
-- Pure: no instances.
local W = {}

export type Bar = { key: string, value: number, text: string }

-- higher is better for every bar; `get` returns the raw number, `lo`/`hi` the range mapped to 0..1
local BARS: { { key: string, get: (any) -> number, lo: number, hi: number, invert: boolean?, fmt: (any) -> string } } =
	{
		{
			key = "damage",
			get = function(w)
				return w.damage * (w.pellets or 1)
			end,
			lo = 0,
			hi = 260,
			fmt = function(w)
				return if (w.pellets or 1) > 1
					then string.format("%d x%d", math.floor(w.damage + 0.5), w.pellets)
					else tostring(math.floor(w.damage + 0.5))
			end,
		},
		{
			key = "firerate",
			get = function(w)
				return w.rpm
			end,
			lo = 0,
			hi = 1100,
			fmt = function(w)
				return string.format("%d RPM", w.rpm)
			end,
		},
		{
			key = "range",
			get = function(w)
				return w.range
			end,
			lo = 0,
			hi = 1000,
			fmt = function(w)
				return string.format("%d m", math.floor(w.range + 0.5))
			end,
		},
		{
			key = "accuracy",
			get = function(w)
				return w.adsSpread
			end,
			lo = 0,
			hi = 3,
			invert = true,
			fmt = function(w)
				return string.format("%.2f°", w.adsSpread)
			end,
		},
		{
			key = "control",
			get = function(w)
				return w.recoilPitch + w.recoilYaw * 0.5
			end,
			lo = 0,
			hi = 4,
			invert = true,
			fmt = function(w)
				return string.format("%.2f", w.recoilPitch + w.recoilYaw * 0.5)
			end,
		},
		{
			key = "handling",
			get = function(w)
				return w.adsTime
			end,
			lo = 0.08,
			hi = 0.55,
			invert = true,
			fmt = function(w)
				return string.format("%.2f s", w.adsTime)
			end,
		},
		{
			key = "mobility",
			get = function(w)
				return w.moveSpeed
			end,
			lo = 0.75,
			hi = 1.1,
			fmt = function(w)
				return string.format("%d%%", math.floor(w.moveSpeed * 100 + 0.5))
			end,
		},
		{
			key = "magazine",
			get = function(w)
				return w.mag
			end,
			lo = 0,
			hi = 120,
			fmt = function(w)
				return tostring(w.mag)
			end,
		},
		{
			key = "zoom",
			get = function(w)
				return 1 / math.max(w.adsFov or 1, 0.05)
			end,
			lo = 1,
			hi = 5,
			fmt = function(w)
				return string.format("%.1fx", 1 / math.max(w.adsFov or 1, 0.05))
			end,
		},
	}

local function rate(b: any, w: any): number
	local v = math.clamp((b.get(w) - b.lo) / (b.hi - b.lo), 0, 1)
	return if b.invert then 1 - v else v
end

-- bars of an effective weapon (Logic/Stats.effective output). Melee shows damage and mobility only.
function W.bars(w: any): { Bar }
	local out: { Bar } = {}
	for _, b in BARS do
		if w.kind == "melee" and b.key ~= "damage" and b.key ~= "mobility" then
			continue
		end
		table.insert(out, { key = b.key, value = rate(b, w), text = b.fmt(w) })
	end
	return out
end

-- bars of `base` with the change `after` makes: { key, value (base), after, text (after) }
function W.compare(base: any, after: any): { { key: string, value: number, after: number, text: string } }
	local a = W.bars(after)
	local out = {}
	for i, b in W.bars(base) do
		-- "old → new" when the number changes, so the player reads exactly what the attachment does
		local text = if a[i].text ~= b.text then b.text .. " → " .. a[i].text else a[i].text
		table.insert(out, { key = b.key, value = b.value, after = a[i].value, text = text })
	end
	return out
end

-- E31 (owner: "tell every weapon what it uses as ammo"): the loc key of a weapon's ammo, nil for melee / "none"
function W.ammoKey(w: any, ammo: any): string?
	local a = w and w.ammoType and ammo[w.ammoType]
	return if a then a.nameKey else nil
end

W.KEYS = {}
for _, b in BARS do
	table.insert(W.KEYS, b.key)
end

return W
