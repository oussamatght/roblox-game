--!strict
-- Phase E25 easter eggs: 20 hidden curiosities, one themed to each world (worlds 12-20 have no region yet, so theirs
-- hide in the countryside and the Fort). Small glowing objects tucked beside a point of interest (poi + offset);
-- nothing marks them until found. Once found: a reward, a line about it, and a purple sky beam over the spot so the
-- squad can see it (Config/Campaign.beams.colors.secret). Finding all 20 pays the collector's reward.
--   shape: duck | gnome | statue | bottle | card | crown | plane | cube | skull | wheel (procedural, SecretService)
local secrets = {
	{
		id = "duck",
		world = 1,
		poi = "Mall",
		offset = { 19, 0, -7 },
		shape = "duck",
		color = { 255, 214, 40 },
	},
	{
		id = "gnome",
		world = 2,
		poi = "Foundry",
		offset = { -16, 0, 14 },
		shape = "gnome",
		color = { 200, 60, 50 },
	},
	{
		id = "footprint",
		world = 3,
		poi = "CaveMouth",
		offset = { 12, 0, -10 },
		shape = "cube",
		color = { 120, 90, 60 },
	},
	{
		id = "teddy",
		world = 4,
		poi = "Hangar2",
		offset = { -18, 0, -12 },
		shape = "statue",
		color = { 170, 110, 60 },
	},
	{
		id = "snowman",
		world = 5,
		poi = "SkiLodge",
		offset = { 15, 0, 15 },
		shape = "gnome",
		color = { 240, 245, 255 },
	},
	{
		id = "bottle",
		world = 6,
		poi = "BoatHouse",
		offset = { -14, 0, 18 },
		shape = "bottle",
		color = { 90, 200, 120 },
	},
	{
		id = "hamster",
		world = 7,
		poi = "LabWing",
		offset = { 17, 0, -15 },
		shape = "wheel",
		color = { 200, 200, 210 },
	},
	{
		id = "medal",
		world = 8,
		poi = "CommandBunker",
		offset = { -15, 0, -16 },
		shape = "card",
		color = { 230, 190, 60 },
	},
	{
		id = "glowcat",
		world = 9,
		poi = "ReactorHall",
		offset = { 18, 0, 12 },
		shape = "statue",
		color = { 140, 255, 110 },
	},
	{
		id = "cartridge",
		world = 10,
		poi = "Arcade",
		offset = { -12, 0, 14 },
		shape = "card",
		color = { 255, 80, 200 },
	},
	{
		id = "dino",
		world = 11,
		poi = "QuarryOffice",
		offset = { 16, 0, -14 },
		shape = "skull",
		color = { 230, 220, 190 },
	},
	{
		id = "hat",
		world = 12,
		poi = "Farmstead", -- E26: moved into its own world's region (Hollow Creek)
		offset = { -15, 0, 14 },
		shape = "gnome",
		color = { 190, 150, 70 },
	},
	{
		id = "flask",
		world = 13,
		poi = "CryoBlock", -- E26: Genesis Biolabs
		offset = { -19, 0, -17 },
		shape = "bottle",
		color = { 120, 255, 80 },
	},
	{
		id = "paperplane",
		world = 14,
		poi = "Observatory", -- E26: on the sky island
		offset = { 20, 0, -20 },
		shape = "plane",
		color = { 245, 245, 240 },
	},
	{
		id = "battery",
		world = 15,
		poi = "PlantControl", -- E28: in the power plant
		offset = { 12, 0, -8 },
		shape = "cube",
		color = { 255, 200, 40 },
	},
	{
		id = "spoon",
		world = 16,
		poi = "PrisonMess", -- E28: in the prison
		offset = { -14, 0, 6 },
		shape = "card",
		color = { 200, 205, 215 },
	},
	{
		id = "seashell",
		world = 17,
		poi = "HarbourMaster", -- E28: in the sunken city
		offset = { 10, 0, -6 },
		shape = "statue",
		color = { 255, 190, 200 },
	},
	{
		id = "mirror",
		world = 18,
		poi = "ResearchArchive", -- E29: in the final world
		offset = { -10, 0, 6 },
		shape = "card",
		color = { 150, 90, 255 },
	},
	{
		id = "keycard",
		world = 19, -- E29: world 19 is off; its egg waits in the final world
		poi = "UmbraCommand",
		offset = { 8, 0, -5 },
		shape = "card",
		color = { 255, 60, 60 },
	},
	{
		id = "crown",
		world = 20, -- E29: the last easter egg, inside the Origin Spire (world 20 is off)
		poi = "OriginSpire",
		offset = { -16, 0, -14 },
		shape = "crown",
		color = { 255, 215, 0 },
	},
}

local function validate(d: any): { string }
	local errs = {}
	local seen: { [string]: boolean } = {}
	local worlds: { [number]: boolean } = {}
	for _, s in d.list do
		if seen[s.id] then
			table.insert(errs, "Secrets: duplicate " .. s.id)
		end
		seen[s.id] = true
		worlds[s.world] = true
	end
	for n = 1, 20 do
		if not worlds[n] then
			table.insert(errs, "Secrets: no secret for world " .. n)
		end
	end
	return errs
end

return {
	schema = {
		list = "table",
		reward = "table",
		allReward = "table",
		promptRange = "number",
		castHeight = "number",
		glow = "number",
	},
	validate = validate,
	data = {
		list = secrets,
		reward = { credits = 250, xp = 150 }, -- each secret
		allReward = { tokens = 10, credits = 5000 }, -- all 20
		promptRange = 9, -- reach (studs), enough for a spot on a low shelf
		castHeight = 4, -- the ground search starts this high above the spot: under racks and counters, never on a roof
		glow = 5, -- light range of a hidden object (studs): visible up close, not across the map
	},
}
