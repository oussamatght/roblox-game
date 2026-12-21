--!strict
-- Phase E33 party rules, pure (no Roblox services): used by PartyService and the specs.
-- A party has a mode (its capacity), a leader, members in join order with ready / online state. A member who drops
-- keeps the slot for `grace` seconds (reconnect); if that was the leader, leadership passes at once to the longest-
-- serving online member, so the session never stalls. Progress policy: a launch goes to a world EVERY member has
-- unlocked (no one skips worlds by joining a stronger party); each player keeps their own save and rewards.
local P = {}

export type Member = { id: number, ready: boolean, online: boolean, offlineUntil: number?, joined: number }
export type Party = {
	id: number,
	mode: string,
	size: number,
	leader: number,
	members: { Member },
	queued: boolean,
	queuedAt: number?,
	countdownAt: number?,
	seq: number,
}

local function find(party: Party, userId: number): (Member?, number?)
	for i, m in party.members do
		if m.id == userId then
			return m, i
		end
	end
	return nil, nil
end
P.find = find

function P.new(id: number, leaderId: number, mode: string, modes: any): Party?
	local m = modes[mode]
	if not m then
		return nil
	end
	return {
		id = id,
		mode = mode,
		size = m.size,
		leader = leaderId,
		members = { { id = leaderId, ready = false, online = true, joined = 1 } },
		queued = false,
		seq = 1,
	}
end

function P.count(party: Party): number
	return #party.members
end

function P.online(party: Party): { number }
	local out = {}
	for _, m in party.members do
		if m.online then
			table.insert(out, m.id)
		end
	end
	return out
end

function P.isFull(party: Party): boolean
	return #party.members >= party.size
end

-- joining never exceeds the mode's capacity and never duplicates a member
function P.add(party: Party, userId: number): (boolean, string?)
	if find(party, userId) then
		return false, "already"
	end
	if P.isFull(party) then
		return false, "full"
	end
	party.seq += 1
	table.insert(party.members, { id = userId, ready = false, online = true, joined = party.seq })
	party.countdownAt = nil
	return true, nil
end

-- the longest-serving ONLINE member leads; nil when nobody is online
local function nextLeader(party: Party, except: number?): number?
	local best: Member? = nil
	for _, m in party.members do
		if m.online and m.id ~= except and (best == nil or m.joined < best.joined) then
			best = m
		end
	end
	return best and best.id
end

-- a member leaves for good (or is kicked). Returns false when the party is now empty (dissolve it).
function P.remove(party: Party, userId: number): boolean
	local _, i = find(party, userId)
	if not i then
		return #party.members > 0
	end
	table.remove(party.members, i)
	party.countdownAt = nil
	if party.leader == userId then
		local nl = nextLeader(party)
		if nl then
			party.leader = nl
		elseif party.members[1] then
			party.leader = party.members[1].id
		end
	end
	return #party.members > 0
end

function P.kick(party: Party, by: number, target: number): (boolean, string?)
	if by ~= party.leader then
		return false, "leader"
	end
	if target == by or not find(party, target) then
		return false, "member"
	end
	P.remove(party, target)
	return true, nil
end

-- the leader can change mode before launch, only to one that still fits everyone
function P.setMode(party: Party, by: number, mode: string, modes: any): (boolean, string?)
	if by ~= party.leader then
		return false, "leader"
	end
	local m = modes[mode]
	if not m then
		return false, "mode"
	end
	if #party.members > m.size then
		return false, "toomany"
	end
	party.mode, party.size = mode, m.size
	party.countdownAt = nil
	for _, mem in party.members do
		mem.ready = false
	end
	return true, nil
end

function P.setReady(party: Party, userId: number, ready: boolean): boolean
	local m = find(party, userId)
	if not m or not m.online then
		return false
	end
	m.ready = ready
	if not ready then
		party.countdownAt = nil
	end
	return true
end

function P.allReady(party: Party): boolean
	local any = false
	for _, m in party.members do
		if m.online then
			any = true
			if not m.ready then
				return false
			end
		end
	end
	return any
end

-- the leader starts when every online member is ready; a smaller team than the mode's size may start (the leader
-- chooses not to wait), difficulty follows the real team size
function P.canStart(party: Party, by: number): (boolean, string?)
	if by ~= party.leader then
		return false, "leader"
	end
	if not P.allReady(party) then
		return false, "notready"
	end
	return true, nil
end

-- a member dropped: keep the slot until now + grace, hand leadership on at once
function P.disconnect(party: Party, userId: number, now: number, grace: number)
	local m = find(party, userId)
	if not m then
		return
	end
	m.online, m.ready, m.offlineUntil = false, false, now + grace
	party.countdownAt = nil
	if party.leader == userId then
		local nl = nextLeader(party, userId)
		if nl then
			party.leader = nl
		end
	end
end

-- a dropped member came back in time: same slot, not ready (they confirm again)
function P.reconnect(party: Party, userId: number, now: number): boolean
	local m = find(party, userId)
	if not m or m.online then
		return false
	end
	if m.offlineUntil and now > m.offlineUntil then
		return false
	end
	m.online, m.offlineUntil = true, nil
	if not nextLeader(party, userId) and party.leader ~= userId then
		party.leader = userId -- everyone else is gone too
	end
	return true
end

-- slots of members whose grace ran out are freed; returns the ids removed
function P.expire(party: Party, now: number): { number }
	local gone = {}
	for _, m in table.clone(party.members) do
		if not m.online and m.offlineUntil and now > m.offlineUntil then
			table.insert(gone, m.id)
			P.remove(party, m.id)
		end
	end
	return gone
end

-- two queued parties of one mode merge when they fit; members of `b` join `a` (a's leader leads)
function P.canMerge(a: Party, b: Party): boolean
	return a.mode == b.mode and a.id ~= b.id and #a.members + #b.members <= a.size
end

function P.merge(a: Party, b: Party): boolean
	if not P.canMerge(a, b) then
		return false
	end
	for _, m in b.members do
		P.add(a, m.id)
		local nm = find(a, m.id)
		if nm then
			nm.online = m.online
			nm.offlineUntil = m.offlineUntil
		end
	end
	return true
end

-- the highest world every member has unlocked (unlocked[i] = { [world] = true } per member); 1 at least
function P.commonWorld(unlocked: { { [number]: boolean } }, final: number): number
	local best = 1
	for w = 1, final do
		local all = true
		for _, set in unlocked do
			if not set[w] then
				all = false
				break
			end
		end
		if all then
			best = w
		end
	end
	return best
end

function P.worldAllowed(unlocked: { { [number]: boolean } }, world: number): boolean
	for _, set in unlocked do
		if not set[world] then
			return false
		end
	end
	return true
end

-- difficulty for a team of n: listed sizes exact, sizes in between interpolated, above the top size capped
function P.scale(scaling: any, n: number): { [string]: number }
	local sizes = {}
	for k in scaling do
		table.insert(sizes, k)
	end
	table.sort(sizes)
	n = math.max(1, math.floor(n))
	if scaling[n] then
		return scaling[n]
	end
	local lo, hi = sizes[1], sizes[#sizes]
	if n >= hi then
		return scaling[hi]
	end
	for _, s in sizes do
		if s <= n then
			lo = s
		end
		if s >= n then
			hi = s
			break
		end
	end
	local t = (n - lo) / (hi - lo)
	local out = {}
	for k, v in scaling[lo] do
		out[k] = v + (scaling[hi][k] - v) * t
	end
	return out
end

-- what clients see
function P.view(party: Party, names: { [number]: string }, now: number?): any
	local list = {}
	for _, m in party.members do
		table.insert(list, {
			id = m.id,
			name = names[m.id] or tostring(m.id),
			ready = m.ready,
			online = m.online,
			leader = m.id == party.leader,
		})
	end
	return {
		id = party.id,
		mode = party.mode,
		size = party.size,
		leader = party.leader,
		members = list,
		queued = party.queued,
		countdownAt = party.countdownAt,
		-- seconds left, so the client needs no shared clock
		countdownLeft = if party.countdownAt and now
			then math.max(0, math.ceil(party.countdownAt - now))
			else nil,
	}
end

return P
