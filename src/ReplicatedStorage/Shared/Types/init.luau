--!strict
-- Shared public types.
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type Profile = {
	version: number,
	level: number,
	xp: number,
	credits: number,
	tokens: number,
	scrap: number,
	unlocks: { [string]: boolean },
	owned: {
		weapons: { [string]: boolean },
		vehicles: { [string]: boolean },
		cosmetics: { [string]: boolean },
	},
	loadout: { primary: string, secondary: string, melee: string },
	stats: { [string]: number },
	settings: { [string]: any },
	story: {
		chapter: number,
		missions: { [string]: string },
		collected: { [string]: boolean },
		ending: string?,
	},
	skills: { class: string, points: number, unlocked: { [string]: number } },
	reputation: { [string]: number },
	mastery: { [string]: number },
}

export type Result<T> = { ok: true, value: T } | { ok: false, err: string }

return {}
