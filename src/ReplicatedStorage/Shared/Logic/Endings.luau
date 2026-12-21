--!strict
-- Ending vote rules (pure). votes: voter -> "cure" | "seal" | "burn". Majority wins; a tie goes to the leader's vote,
-- or "seal" when the leader abstained.
local E = {}
E.CHOICES = { "cure", "seal", "burn" }

function E.tally(votes: { [any]: string }, leader: any): ({ [string]: number }, string)
	local t = { cure = 0, seal = 0, burn = 0 }
	for _, c in votes do
		if t[c] then
			t[c] += 1
		end
	end
	local best, bestN, tie = "seal", -1, false
	for _, c in E.CHOICES do
		if t[c] > bestN then
			best, bestN, tie = c, t[c], false
		elseif t[c] == bestN then
			tie = true
		end
	end
	if tie then
		best = votes[leader] or "seal"
	end
	return t, best
end

return E
