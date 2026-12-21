--!strict
-- Phase E13: release hardening. Remote argument poisoning, profile sanitizing and the save size guard.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Defs = require(Shared.Net.Defs)
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Table = require(Shared.Util.Table)

-- Values a real client sends. Used to find one tuple each check accepts before poisoning one argument at a time.
local SAMPLES: { any } = {
	"abc",
	"in",
	"out",
	"helmet",
	"vest",
	"seal",
	"cure",
	"burn",
	1,
	0.5,
	0,
	true,
	false,
	Vector3.new(1, 0, 0),
	Vector3.new(5, 1, 2),
	workspace,
}
-- Values an exploiting client can send that no check may accept.
local POISON: { [string]: any } = {
	nan = 0 / 0,
	inf = math.huge,
	ninf = -math.huge,
	huge = 1e300,
	longString = string.rep("x", 10000),
	nestedTable = { { { {} } } },
	nanVector = Vector3.new(0 / 0, 0, 0),
}

local function accepts(check: (...any) -> boolean, args: { any }, n: number): boolean
	local ok, res = pcall(check, table.unpack(args, 1, n))
	return ok and res == true
end

-- Finds an argument tuple the check accepts (exhaustive for small arities, sampled otherwise). Deterministic.
local function findValid(check: (...any) -> boolean, n: number): { any }?
	local choices = #SAMPLES + 1 -- the extra choice is nil
	local total = choices ^ n
	local rng = Random.new(1300 + n)
	local tries = math.min(total, 6000)
	for i = 0, tries - 1 do
		local args = {}
		local code = total <= 6000 and i or rng:NextInteger(0, total - 1)
		for p = 1, n do
			local pick = code % choices
			code = code // choices
			args[p] = pick == 0 and nil or SAMPLES[pick]
		end
		if accepts(check, args, n) then
			return args
		end
	end
	return nil
end

local function fakeStore()
	local s = { data = {} }
	function s.UpdateAsync(self, key, fn)
		local new = fn(Table.deepClone(self.data[key]))
		if new ~= nil then
			self.data[key] = Table.deepClone(new)
		end
		return self.data[key]
	end
	return s
end

return function(t)
	t.test("every remote check rejects poisoned arguments in every position", function()
		local covered, total = 0, 0
		local failures: { string } = {}
		for name, d in Defs do
			if d.serverToClient or not d.check then
				continue
			end
			total += 1
			local check = d.check :: (...any) -> boolean
			local n = debug.info(check, "a")
			-- all-poison never passes
			for kind, bad in POISON do
				if accepts(check, table.create(n, bad), n) then
					table.insert(failures, name .. " accepted all-" .. kind)
				end
			end
			local base = findValid(check, n)
			if base then
				covered += 1
				for p = 1, n do
					for kind, bad in POISON do
						local args = table.clone(base)
						args[p] = bad
						if accepts(check, args, n) then
							table.insert(failures, ("%s accepted %s at arg %d"):format(name, kind, p))
						end
					end
				end
			end
		end
		t.ok(#failures == 0, table.concat(failures, "; "))
		-- most checks must be exercised position by position, not only with all-poison tuples
		t.ok(
			covered >= math.floor(total * 0.75),
			("valid baselines found for %d/%d checks"):format(covered, total)
		)
		print(("[Hardening] remote poison test: %d checks, %d with a valid baseline"):format(total, covered))
	end)

	t.test("sanitize repairs values a DataStore cannot hold", function()
		local p = ProfileSchema.default()
		t.eq(#ProfileSchema.sanitize(p), 0, "default profile is clean")
		p.credits = 0 / 0
		p.xp = math.huge
		p.stats.kills = -math.huge
		p.junk = workspace
		p.vec = Vector3.new(1, 2, 3)
		p.fn = function() end
		local loop = { a = 1 }
		loop.self = loop
		p.loop = loop
		p.mixed = { 1, 2, x = 3 }
		local issues = ProfileSchema.sanitize(p)
		t.eq(p.credits, 0)
		t.eq(p.xp, 0)
		t.eq(p.stats.kills, 0)
		t.eq(p.junk, nil)
		t.eq(p.vec, nil)
		t.eq(p.fn, nil)
		t.eq(p.loop.self, nil, "cycle broken")
		t.eq(p.loop.a, 1)
		t.ok(#issues == 8, "issues " .. #issues .. ": " .. table.concat(issues, "; "))
		t.ok(table.concat(issues, ";"):find("mixed") ~= nil, "mixed keys reported")
	end)

	t.test("save writes the sanitized profile", function()
		local store = fakeStore()
		local ps = ProfileStore.new(store, { jobId = "A", wait = function() end })
		local p = ProfileSchema.default()
		p.credits = 0 / 0
		local ok, why, info = ps:save("k", p, true)
		t.ok(ok, tostring(why))
		t.eq(store.data.k.data.credits, 0)
		t.eq(#info.issues, 1)
		t.ok(info.size > 0, "size measured")
	end)

	t.test("an oversized or unencodable profile never replaces the last good save", function()
		local store = fakeStore()
		local limit = 0
		local ps = ProfileStore.new(store, {
			jobId = "A",
			wait = function() end,
			hardBytes = 1000,
			encode = function(v: any): string
				if v.poisonEncode then
					error("cannot encode")
				end
				return string.rep("x", limit)
			end,
		})
		local p = ProfileSchema.default()
		p.credits = 500
		limit = 100
		t.ok(ps:save("k", p, false))
		-- too large: old data kept, lock still released
		local big = Table.deepClone(p)
		big.credits = 999
		limit = 5000
		local ok, why = ps:save("k", big, true)
		t.ok(not ok and why == "too-large", tostring(why))
		t.eq(store.data.k.data.credits, 500)
		t.eq(store.data.k.lock, nil, "lock released")
		-- encode failure: same guarantee
		limit = 100
		local bad = Table.deepClone(p)
		bad.credits = 7
		bad.poisonEncode = true
		ok, why = ps:save("k", bad, false)
		t.ok(not ok and why == "encode", tostring(why))
		t.eq(store.data.k.data.credits, 500)
		-- a refused first save writes nothing
		limit = 5000
		ok, why = ps:save("fresh", p, true)
		t.ok(not ok and why == "too-large", tostring(why))
		t.eq(store.data.fresh, nil)
	end)
end
