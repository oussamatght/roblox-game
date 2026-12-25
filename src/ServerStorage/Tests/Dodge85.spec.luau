--!strict
-- H9: the dodge: direction, waiting time, which blows miss, and that it cannot be used as a shield or as speed.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Dodge)

return function(t)
	local cfg = Config.get("Dodge")

	t.test("a dodge goes where you walk, or back when you stand", function()
		local w = Logic.way(Vector3.new(0.4, 3, 0), Vector3.new(0, 0, -1))
		t.ok((w - Vector3.xAxis).Magnitude < 1e-4)
		w = Logic.way(Vector3.zero, Vector3.new(0, -0.5, -1))
		t.ok((w - Vector3.zAxis).Magnitude < 1e-4)
		t.ok(math.abs(Logic.way(Vector3.zero, Vector3.new(0, -1, 0)).Magnitude - 1) < 1e-4)
	end)

	t.test("blows of the infected miss only during the step", function()
		t.eq(Logic.share(cfg, "zombie", 10.4, 10.1), 0)
		t.eq(Logic.share(cfg, "zombie", 10.4, 10.5), 1)
		t.eq(Logic.share(cfg, "zombie", nil, 10), 1)
		t.ok(Logic.share(cfg, "boss", 10.4, 10.1) > 0)
		t.eq(Logic.share(cfg, "hazard", 10.4, 10.1), 1)
		t.eq(Logic.share(cfg, "explosion", 10.4, 10.1), 1)
	end)

	t.test("no endless dodging, and it stays inside the movement check", function()
		t.ok(not Logic.ready(cfg, 5, 5 + cfg.wait - 0.01))
		t.ok(Logic.ready(cfg, 5, 5 + cfg.wait))
		t.ok(Logic.ready(cfg, nil, 0))
		t.ok(cfg.safe / cfg.wait < 0.35, "open to blows most of the time")
		local walk = 14
		t.ok(cfg.speed * cfg.time + walk < walk * 1.6 + 8, "one second with a dodge is no speed hack")
	end)
end
