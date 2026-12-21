--!strict
-- Applies attachment multipliers to a weapon config. Returns a NEW table (configs are frozen).
local S = {}

local MULTIPLIED = {
	"damage",
	"recoilPitch",
	"recoilYaw",
	"spread",
	"adsSpread",
	"adsTime",
	"reload",
	"reloadEmpty",
	"noise",
	"range",
	"mag",
	"moveSpeed",
}

-- equipped: { [slot] = attachmentId }
function S.effective(weapon: any, equipped: { [string]: string }?, attachments: any): any
	local out = table.clone(weapon)
	out.adsFov = 1
	out.thermal = 0
	out.light = 0
	out.flash = 1
	for _, attId in equipped or {} do
		local att = attachments[attId]
		if att then
			for k, v in att.mods do
				if table.find(MULTIPLIED, k) then
					out[k] = out[k] * v
				elseif k == "adsFov" then
					out.adsFov *= v
				elseif k == "flash" then
					out.flash *= v
				elseif k == "thermal" or k == "light" then
					out[k] = v
				end
			end
			if att.mods.spread then
				out.adsSpread *= att.mods.spread
			end
		end
	end
	out.mag = math.max(1, math.floor(out.mag + 0.5))
	out.suppressed = out.noise <= weapon.noise * 0.3 or weapon.noise <= 30
	return out
end

-- Total carried weight (guns + reserve ammo + items). Used for encumbrance speed penalty.
function S.speedFactor(weight: number, softCap: number, hardCap: number): number
	if weight <= softCap then
		return 1
	end
	return math.clamp(1 - 0.35 * (weight - softCap) / math.max(hardCap - softCap, 1), 0.65, 1)
end

return S
