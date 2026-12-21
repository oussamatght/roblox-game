--!strict
-- All UI text goes through Localization.t(key). Languages: en, ar (RTL), fr.
local Signal = require(script.Parent.Util.Signal)

local Loc = {}
Loc.Changed = Signal.new()

local langs: { [string]: { [string]: string } } = {
	en = require(script.en),
	ar = require(script.ar),
	fr = require(script.fr),
}
local rtl: { [string]: boolean } = { ar = true }
local current = "en"

function Loc.languages(): { string }
	return { "en", "ar", "fr" }
end

function Loc.setLanguage(code: string): boolean
	if not langs[code] then
		return false
	end
	current = code
	Loc.Changed:Fire(code)
	return true
end

function Loc.getLanguage(): string
	return current
end

function Loc.isRtl(): boolean
	return rtl[current] == true
end

-- Text alignment helper: "start" aligns to the reading start side.
function Loc.alignStart(): Enum.TextXAlignment
	return Loc.isRtl() and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
end

-- Mirror an X anchor/position fraction in RTL (0 = start, 1 = end).
function Loc.mirrorX(x: number): number
	return Loc.isRtl() and (1 - x) or x
end

-- t("key", {name = "Bob"}) replaces {name}. Falls back to English, then the key itself.
-- An argument that is itself a localization key (e.g. a mission nameKey sent by the server) is translated too.
function Loc.t(key: string, args: { [string]: any }?): string
	local s = langs[current][key] or langs.en[key] or key
	if args then
		s = string.gsub(s, "{(%w+)}", function(k)
			local v = args[k]
			if type(v) == "string" and langs.en[v] then
				return langs[current][v] or langs.en[v]
			end
			return v ~= nil and tostring(v) or "{" .. k .. "}"
		end)
	end
	return s
end

function Loc.has(key: string): boolean
	return langs.en[key] ~= nil
end

-- Used by tests/CI to guarantee all languages cover all English keys.
function Loc.missingKeys(): { [string]: { string } }
	local out = {}
	for code, tbl in langs do
		out[code] = {}
		for k in langs.en do
			if tbl[k] == nil then
				table.insert(out[code], k)
			end
		end
	end
	return out
end

return Loc
