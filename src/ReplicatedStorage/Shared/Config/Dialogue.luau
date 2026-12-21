--!strict
-- Phase E8: conversations with the Fort Sentinel NPCs (Config/Story.npcs). Each NPC has a small tree of nodes:
-- a line (localization key) and choices that go to another node or end the talk. action "work" asks MissionService
-- for the best mission to take next and offers its briefing.
local function tree(id: string): any
	local back = { { key = "dlg.back", go = "root" }, { key = "dlg.bye" } }
	return {
		root = {
			line = "dlg." .. id .. ".root",
			choices = {
				{ key = "dlg.ask.work", go = "work" },
				{ key = "dlg.ask.about", go = "about" },
				{ key = "dlg.ask." .. id, go = "extra" },
				{ key = "dlg.bye" },
			},
		},
		work = { action = "work", choices = back },
		about = { line = "dlg." .. id .. ".about", choices = back },
		extra = { line = "dlg." .. id .. ".extra", choices = back },
	}
end

return {
	schema = { range = "number", npcs = "table" },
	data = {
		range = 14, -- studs: talking needs the player near the NPC
		npcs = {
			voss = tree("voss"),
			anvil = tree("anvil"),
			wrench = tree("wrench"),
			okafor = tree("okafor"),
			tanaka = tree("tanaka"),
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for id, nodes in d.npcs do
			if not nodes.root then
				table.insert(errs, id .. ": no root node")
			end
			for name, n in nodes do
				for _, c in n.choices or {} do
					if c.go and not nodes[c.go] then
						table.insert(errs, id .. "." .. name .. ": unknown node " .. c.go)
					end
				end
			end
		end
		return errs
	end,
}
