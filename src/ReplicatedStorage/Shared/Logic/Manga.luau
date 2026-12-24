--!strict
-- Phase E54: pure layout and timing of the manga pages (Config/Manga). No instances: tested by Manga54.spec.
local Manga = {}

export type Rect = { x: number, y: number, w: number, h: number }

-- where a panel (or a text of width w) stands on the page; Arabic pages read from right to left
function Manga.place(rect: { number }, rtl: boolean): Rect
	local x, w = rect[1], rect[3]
	return { x = if rtl then 1 - x - w else x, y = rect[2], w = w, h = rect[4] or 0 }
end

-- how long a panel is alone on stage: its own time, its spoken line, or the time to read it
function Manga.duration(look: any, panel: any, spoken: number?, chars: number?): number
	local talk = if spoken then spoken + look.gap else (chars or 0) / look.charsPerSecond
	return math.max(panel.t, look.bubbleDelay + talk)
end

-- shortest length of a page or film in seconds (the server protects the player for at least this long)
function Manga.pageLength(look: any, page: any): number
	local t = look.hold + look.turnTime
	for _, p in page.panels do
		t += p.t
	end
	return t
end

function Manga.filmLength(cfg: any, film: string): number
	local t = 0
	for _, id in cfg.films[film].pages do
		t += Manga.pageLength(cfg.look, cfg.pages[id])
	end
	return t
end

-- slow camera over a drawing: eased zoom, a = 0..1 (stays at the end value after 1). Never below 1: no empty border.
function Manga.zoom(panel: any, a: number): number
	local k = math.clamp(a, 0, 1)
	k = 1 - (1 - k) * (1 - k)
	return math.max(1, panel.zoom[1] + (panel.zoom[2] - panel.zoom[1]) * k)
end

-- size and centre of the drawing (fractions of its panel): it always covers the panel (frame = panel width / height),
-- and the point { x, y } of the drawing is as close to the middle as that allows
function Manga.cover(
	look: any,
	frame: number,
	zoom: number,
	x: number,
	y: number
): (number, number, number, number)
	local wide = frame / look.pictureAspect
	local w = zoom * math.max(1, 1 / wide)
	local h = zoom * math.max(1, wide)
	local reachX, reachY = (w - 1) / 2, (h - 1) / 2
	return w,
		h,
		0.5 + math.clamp((0.5 - x) * w, -reachX, reachX),
		0.5 + math.clamp((0.5 - y) * h, -reachY, reachY)
end

-- where the camera looks, a = 0..1
function Manga.focus(panel: any, a: number): (number, number)
	local k = math.clamp(a, 0, 1)
	k = k * k * (3 - 2 * k)
	local f = panel.focus
	return f[1] + (f[3] - f[1]) * k, f[2] + (f[4] - f[2]) * k
end

-- offset (fractions of the page) and scale of a panel that arrives, k = 0..1
function Manga.enter(look: any, how: string, k: number, rtl: boolean): (number, number, number)
	local e = 1 - (1 - math.clamp(k, 0, 1)) ^ 3
	local d = look.enterDistance * (1 - e)
	if how == "left" or how == "right" then
		local side = if (how == "left") ~= rtl then -1 else 1
		return side * d, 0, 1
	elseif how == "up" then
		return 0, d, 1
	end
	return 0, 0, 1 + 0.25 * (1 - e) -- pop: slams down from closer
end

-- page shake after an impact, t seconds ago: dies out
function Manga.shake(look: any, strength: number, t: number): (number, number)
	if strength <= 0 or t < 0 or t >= look.shakeTime then
		return 0, 0
	end
	local fall = (1 - t / look.shakeTime) ^ 2 * strength * look.shakeSize
	return math.sin(t * 91) * fall, math.cos(t * 73) * fall
end

-- "vehicles.cannon" -> the value inside a nested table (Config/Audio), nil when there is none
function Manga.find(root: any, path: string): any
	local at: any = root
	for part in string.gmatch(path, "[^.]+") do
		if type(at) ~= "table" then
			return nil
		end
		at = at[part]
	end
	return at
end

return Manga
