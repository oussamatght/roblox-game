--!strict
-- Phase E33: party rules (Logic/Party) as PartyService runs them: capacity per mode, no duplicates, leader-only
-- actions, ready check, leader handoff on disconnect, reconnect within the grace window, merge for matchmaking,
-- progression policy (launch only into a world every member unlocked) and difficulty by team size.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local P = require(Shared.Logic.Party)

return function(t)
	local cfg = Config.get("Party")
	local modes = cfg.modes

	t.test("modes are 2 / 4 / 6 and a party never goes over its size or holds a player twice", function()
		t.eq(modes.duo.size, 2)
		t.eq(modes.squad.size, 4)
		t.eq(modes.elite.size, 6)
		for mode, m in modes do
			local party = P.new(1, 100, mode, modes) :: P.Party
			for i = 2, m.size do
				t.ok((P.add(party, 100 + i)), mode .. " adds member " .. i)
			end
			local ok, why = P.add(party, 999)
			t.ok(not ok and why == "full", mode .. " refuses the extra player")
			local ok2, why2 = P.add(party, 100)
			t.ok(not ok2 and (why2 == "already" or why2 == "full"), mode .. " no duplicate")
			t.eq(P.count(party), m.size)
		end
		t.ok(P.new(1, 1, "trio", modes) == nil, "unknown mode refused")
	end)

	t.test("only the leader kicks, changes mode and starts; start needs everyone ready", function()
		local party = P.new(1, 10, "squad", modes) :: P.Party
		P.add(party, 11)
		P.add(party, 12)
		t.ok(not (P.kick(party, 11, 12)), "member can't kick")
		t.ok(not (P.setMode(party, 11, "elite", modes)), "member can't change mode")
		t.ok(not (P.setMode(party, 10, "duo", modes)), "can't shrink below the members")
		t.ok((P.setMode(party, 10, "elite", modes)), "leader grows the party")
		t.eq(party.size, 6)
		t.ok(not (P.canStart(party, 10)), "nobody ready yet")
		for _, id in { 10, 11, 12 } do
			P.setReady(party, id, true)
		end
		t.ok(not (P.canStart(party, 11)), "member can't start")
		t.ok(
			(P.canStart(party, 10)),
			"leader starts with everyone ready (team smaller than the mode is fine)"
		)
		t.ok((P.kick(party, 10, 12)), "leader kicks")
		t.eq(P.count(party), 2)
	end)

	t.test("leader drops: leadership passes at once, the slot waits, a rejoin in time restores it", function()
		local party = P.new(1, 10, "elite", modes) :: P.Party
		P.add(party, 11)
		P.add(party, 12)
		P.disconnect(party, 10, 100, cfg.disconnectGrace)
		t.eq(party.leader, 11)
		t.eq(#P.online(party), 2)
		t.eq(P.count(party), 3, "slot kept")
		t.ok(P.reconnect(party, 10, 100 + cfg.disconnectGrace - 1), "rejoin in time")
		t.eq(party.leader, 11, "the new leader stays")
		P.disconnect(party, 12, 200, cfg.disconnectGrace)
		t.ok(not P.reconnect(party, 12, 200 + cfg.disconnectGrace + 1), "too late")
		t.eq(#P.expire(party, 200 + cfg.disconnectGrace + 1), 1, "slot freed after the grace")
		t.eq(P.count(party), 2)
		-- the last online member leaving leaves an empty party
		t.ok(P.remove(party, 10), "one left")
		t.ok(not P.remove(party, 11), "empty")
	end)

	t.test("matchmaking merges same-mode parties that fit, never past capacity or across modes", function()
		local a = P.new(1, 1, "squad", modes) :: P.Party
		P.add(a, 2)
		local b = P.new(2, 3, "squad", modes) :: P.Party
		P.add(b, 4)
		local c = P.new(3, 5, "duo", modes) :: P.Party
		t.ok(not P.canMerge(a, c), "different modes")
		t.ok(P.merge(a, b), "2 + 2 = 4 fits")
		t.eq(P.count(a), 4)
		local d = P.new(4, 6, "squad", modes) :: P.Party
		t.ok(not P.merge(a, d), "full party takes nobody")
	end)

	t.test("progression: launch only into a world every member has unlocked", function()
		local veteran = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
		local newcomer = { [1] = true }
		t.eq(P.commonWorld({ veteran, newcomer }, 18), 1)
		t.eq(P.commonWorld({ veteran }, 18), 5)
		t.ok(not P.worldAllowed({ veteran, newcomer }, 5), "no skipping worlds by joining a stronger party")
		t.ok(P.worldAllowed({ veteran, newcomer }, 1), "the shared world is fine")
	end)

	t.test("difficulty grows with the team, a 6-player boss is not a solo boss, and not linear", function()
		local s1, s2, s4, s6 =
			P.scale(cfg.scaling, 1), P.scale(cfg.scaling, 2), P.scale(cfg.scaling, 4), P.scale(cfg.scaling, 6)
		t.ok(s1.bossHp < s2.bossHp and s2.bossHp < s4.bossHp and s4.bossHp < s6.bossHp, "boss health grows")
		t.ok(s6.bossHp < 6, "not a straight x6")
		t.ok(
			s6.bossCooldown < s1.bossCooldown and s6.bossAdds > s1.bossAdds,
			"big teams face faster bosses with escorts"
		)
		local s3 = P.scale(cfg.scaling, 3)
		t.ok(s3.bossHp > s2.bossHp and s3.bossHp < s4.bossHp, "3 players between 2 and 4")
		t.eq(P.scale(cfg.scaling, 9).bossHp, s6.bossHp, "capped at the top size")
	end)

	-- the E33 boot failure (Party -> WorldProgression -> Missions -> Squad -> Party) must never come back: the real
	-- server services, ordered exactly as the bootstrap orders them
	t.test("the server's services boot in order (no dependency cycle, no missing dependency)", function()
		local Lifecycle = require(Shared.Util.Lifecycle)
		local folder = game:GetService("ServerScriptService"):FindFirstChild("Server")
		local services = folder and folder:FindFirstChild("Services")
		t.ok(services ~= nil, "services folder")
		if not services then
			return
		end
		local mods = {}
		for _, m in services:GetChildren() do
			if m:IsA("ModuleScript") then
				local ok, mod = pcall(require, m)
				if ok and type(mod) == "table" then
					mods[m.Name] = { Deps = (mod :: any).Deps or {} }
				end
			end
		end
		local order, err = Lifecycle.order(mods)
		t.ok(order ~= nil, "boot order: " .. tostring(err))
	end)

	t.test("party texts exist", function()
		for _, k in
			{
				"party.mode.duo",
				"party.mode.squad",
				"party.mode.elite",
				"party.rejoin.offer",
				"party.dropped",
				"party.err.worldlocked",
				"pause.open.Party",
			}
		do
			t.ok(Loc.has(k), k)
		end
	end)
end
