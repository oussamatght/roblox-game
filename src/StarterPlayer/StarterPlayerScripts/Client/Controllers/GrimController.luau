--!strict
-- H6: indoors by lamplight the infected looked like clean, glowing dolls: their textures are made for daylight and cannot
-- be tinted. In a chapter and in the horror places a dark film (a filled Highlight without outline) lies over the
-- closest ones. Only this machine's picture.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Grim = {}
Grim.Deps = {}

local pool: { Highlight } = {}

local function film(i: number, folder: Instance): Highlight
	local h = pool[i]
	if not h then
		local cfg = Config.get("Horror").grim
		h = Instance.new("Highlight")
		h.Name = "Grim"
		h.FillColor = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
		h.FillTransparency, h.OutlineTransparency = cfg.clear, 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = folder
		pool[i] = h
	end
	return h
end

local function update(folder: Instance)
	local me = Players.LocalPlayer
	local cam = Workspace.CurrentCamera
	local cfg = Config.get("Horror").grim
	local near: { { any } } = {}
	local zombies = Workspace:FindFirstChild("Zombies")
	if
		cam
		and zombies
		and (me:GetAttribute("Chapter") or me:GetAttribute("HorrorSite") or me:GetAttribute("MenuScene"))
	then
		local at = cam.CFrame.Position
		for _, z in zombies:GetChildren() do
			if z:IsA("Model") then
				local d = (z:GetPivot().Position - at).Magnitude
				if d < cfg.range then
					table.insert(near, { z, d })
				end
			end
		end
		table.sort(near, function(a, b)
			return a[2] < b[2]
		end)
	end
	for i = 1, math.max(#pool, math.min(#near, cfg.most)) do
		local e = if i <= cfg.most then near[i] else nil
		local h = film(i, folder)
		local model = if e then e[1] else nil
		if h.Adornee ~= model then
			h.Adornee, h.Enabled = model, model ~= nil
		end
	end
end

function Grim:Start()
	local folder = Instance.new("Folder")
	folder.Name = "Grim"
	folder.Parent = Workspace -- PlayerGui is emptied at every respawn
	task.spawn(function()
		while true do
			update(folder)
			task.wait(Config.get("Horror").grim.every)
		end
	end)
end

return Grim
