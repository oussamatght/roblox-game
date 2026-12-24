--!strict
-- Phase E10: developer overlay (Studio only, F7). Lists every PLACEHOLDER asset slot (empty sound ids in
-- Config/Audio, by category) and live immersion stats (wind, interior lights, wildlife parts). Not localized: it is
-- a developer tool that never appears in a published game.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Mix = require(ReplicatedStorage.Shared.Audio.Mix)
local Profile = require(ReplicatedStorage.Shared.Util.Profile)

local D = {}
D.Deps = { "InteriorLightController", "WindController", "LimbController" }
local lights, wind, limbs: any

function D:Init(all)
	lights, wind, limbs = all.InteriorLightController, all.WindController, all.LimbController
end

-- Empty ids / total ids under a (nested) table of sound ids.
function D.countEmpty(t: any): (number, number)
	local empty, total = 0, 0
	for _, v in t do
		if type(v) == "table" then
			local e, n = D.countEmpty(v)
			empty += e
			total += n
		elseif type(v) == "string" then
			total += 1
			if v == "" then
				empty += 1
			end
		end
	end
	return empty, total
end

-- Phase E56: what each client system costs, in ms per second (Profile.wrap), dearest first
local COSTS = 10
local since = os.clock()
local function costs(lines: { string })
	local now = os.clock()
	local span = math.max(now - since, 0.05)
	since = now
	local rows = {}
	local sum = 0
	for name, sec in Profile.take() do
		local ms = sec * 1000 / span
		sum += ms
		table.insert(rows, { name = name, ms = ms })
	end
	table.sort(rows, function(a, b)
		return a.ms > b.ms
	end)
	table.insert(lines, string.format("Client systems %.0f ms/s:", sum))
	for i = 1, math.min(COSTS, #rows) do
		table.insert(lines, string.format("  %s %.1f", rows[i].name, rows[i].ms))
	end
end

local function text(): string
	local lines = { "DEBUG (F7, Studio only)", "PLACEHOLDER audio slots (empty id = silent):" }
	local audio = Config.get("Audio")
	local cats = {}
	for cat in audio do
		if cat ~= "mix" and cat ~= "mixer" then -- volumes and mixer settings, not sound ids
			table.insert(cats, cat)
		end
	end
	table.sort(cats)
	for _, cat in cats do
		local e, n = D.countEmpty(audio[cat])
		table.insert(lines, string.format("  %s: %d/%d PLACEHOLDER", cat, e, n))
	end
	-- Phase E17: Audio API mixer voices in use
	local ms = Mix.stats()
	table.insert(lines, string.format("Audio mixer: %d/%d voices busy", ms.busy, ms.voices))
	local c = lights.counts()
	table.insert(
		lines,
		string.format(
			"Interior lights: on %d, flicker %d, emergency %d, dead %d",
			c.on,
			c.flicker,
			c.emergency,
			c.dead
		)
	)
	table.insert(
		lines,
		string.format(
			"Wind %.1f  GridPower %s",
			wind.strength(),
			tostring(Workspace:GetAttribute("GridPower") == true)
		)
	)
	-- Phase E57: limb meshes that got knees and elbows on this machine
	local ls = limbs.stats
	table.insert(
		lines,
		string.format("Limbs %d ready, %d waiting, %d stiff %s", ls.ready, ls.waiting, ls.failed, ls.note)
	)
	costs(lines)
	local wl = Workspace:FindFirstChild("Wildlife")
	local fp = Workspace:FindFirstChild("Footprints")
	table.insert(
		lines,
		string.format(
			"Wildlife parts %d  Footprints %d",
			wl and #wl:GetChildren() or 0,
			fp and #fp:GetChildren() or 0
		)
	)
	return table.concat(lines, "\n")
end

function D:Start()
	if not RunService:IsStudio() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "DebugOverlay", false, 50, false
	local l = Instance.new("TextLabel")
	l.AnchorPoint, l.Position, l.Size =
		Vector2.new(1, 0), UDim2.new(1, -12, 0, 60), UDim2.fromOffset(380, 480)
	l.BackgroundColor3, l.BackgroundTransparency, l.BorderSizePixel = Color3.new(0, 0, 0), 0.35, 0
	l.Font, l.TextSize, l.TextColor3 = Enum.Font.Code, 13, Color3.fromRGB(235, 200, 90)
	l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top -- rtl-ok: Studio-only English overlay
	l.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ContextActionService:BindAction("EchoDebugOverlay", function(_, state)
		if state == Enum.UserInputState.Begin then
			gui.Enabled = not gui.Enabled
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F7)
	task.spawn(function()
		while true do
			if gui.Enabled then
				l.Text = text()
			end
			task.wait(1)
		end
	end)
end

return D
