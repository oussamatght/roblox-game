--!strict
-- Phase E12: pure front-end helpers (no Instances): UI scale from the viewport, Operator screen records and
-- collectible progress. Tested by ServerStorage/Tests/Interface.spec.
local I = {}

-- Automatic scale for a viewport, times the player's multiplier. Short screens (phones) shrink, tall ones grow,
-- narrow ones (portrait) follow width.
function I.scale(viewport: Vector2, user: number, cfg: any): number
	if viewport.X <= 0 or viewport.Y <= 0 then
		return 1
	end
	local auto = math.min(viewport.Y / cfg.refHeight, viewport.X / cfg.refWidth)
	auto = math.clamp(auto, cfg.min, cfg.max)
	local u = math.clamp(user, cfg.userMin, cfg.userMax)
	return math.floor(auto * u * 100 + 0.5) / 100
end

-- A frame sized by screen fraction keeps its on-screen size under UIScale s when its scale parts are divided by s.
function I.virtualSize(size: UDim2, s: number): UDim2
	if s <= 0 then
		return size
	end
	return UDim2.new(size.X.Scale / s, size.X.Offset, size.Y.Scale / s, size.Y.Offset)
end

-- true when a GuiObject's size is pure pixels (safe to scale about its anchor without leaving the screen)
function I.isOffsetSized(size: UDim2): boolean
	return size.X.Scale == 0 and size.Y.Scale == 0
end

function I.kd(kills: number, deaths: number): string
	return string.format("%.2f", kills / math.max(1, deaths))
end

-- Display value for one profile.stats key ("distanceDriven" in km, the rest as whole numbers).
function I.statValue(key: string, stats: { [string]: any }, cfg: any): string
	local v = tonumber(stats[key]) or 0
	if key == "distanceDriven" or key == "distanceFlown" then
		return string.format("%.1f", v / cfg.distanceUnit)
	end
	return tostring(math.floor(v))
end

-- { [kind] = { have, total } } for the given kinds
function I.collectibles(
	collected: { [string]: boolean }?,
	list: { any },
	kinds: { string }
): { [string]: { have: number, total: number } }
	local out = {}
	for _, k in kinds do
		out[k] = { have = 0, total = 0 }
	end
	for _, c in list do
		local row = out[c.kind]
		if row then
			row.total += 1
			if collected and collected[c.id] then
				row.have += 1
			end
		end
	end
	return out
end

-- count of truthy entries (achievements, endings seen)
function I.count(t: { [any]: any }?): number
	local n = 0
	for _, v in t or {} do
		if v then
			n += 1
		end
	end
	return n
end

return I
