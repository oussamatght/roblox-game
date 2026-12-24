--!strict
-- Phase E48 horror places. HorrorFx(kind, ...): enter(siteId) relic(pos) seal(pos, left) boss(siteId, pos) slain(pos)
-- escape(siteId, seconds) collapse() out(siteId) dark(seconds) scare()
return {
	HorrorFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
