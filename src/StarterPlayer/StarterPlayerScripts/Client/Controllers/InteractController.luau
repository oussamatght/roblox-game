--!strict
-- Localizes ProximityPrompts and ZoneLabel signs. Text comes from the LocKey attribute set by the server.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Loc = require(ReplicatedStorage.Shared.Localization)

local I = {}
I.Deps = {}
local watched: { [Instance]: boolean } = {}

local function localize(part: Instance)
	local key = part:GetAttribute("LocKey")
	if not key then
		return
	end
	local pp = part:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.ObjectText = Loc.t(key)
		pp.ActionText = Loc.t("interact.use")
	end
end

local function label(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local key = part:GetAttribute("LocKey")
	if not key or part:FindFirstChild("Label") then
		return
	end
	local gui: LayerCollector
	if part:GetAttribute("Surface") then
		-- painted sign (shop boards): text on the board's front face, not a floating billboard
		local sg = Instance.new("SurfaceGui")
		local face = part:GetAttribute("SurfaceFace")
		sg.Face = (typeof(face) == "string" and (Enum.NormalId :: any)[face]) or Enum.NormalId.Front
		sg.SizingMode, sg.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
		sg.LightInfluence, sg.MaxDistance = 0.6, 160
		gui = sg
	else
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(240, 36)
		bb.StudsOffset = Vector3.new(0, 6, 0)
		bb.MaxDistance = 140
		bb.AlwaysOnTop = false
		gui = bb
	end
	gui.Name = "Label"
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Michroma
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(235, 160, 30)
	t.TextStrokeTransparency = 0.4
	t.Text = Loc.t(key)
	t.Parent = gui
	gui.Parent = part
end

function I:Start()
	-- any prompt whose parent carries LocKey (revive prompts, mission pickups, NPCs) is localized when shown
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if not prompt:GetAttribute("OwnKey") then
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		end
		local parent = prompt.Parent
		local char = Players.LocalPlayer.Character
		if prompt.Name == "RevivePrompt" and char and prompt:IsDescendantOf(char) then
			prompt.Enabled = false -- you cannot revive yourself
			return
		end
		local key = parent and parent:GetAttribute("LocKey")
		if key then
			prompt.ObjectText = Loc.t(key)
			prompt.ActionText = Loc.t(
				prompt.Name == "RevivePrompt" and "revive.prompt"
					or (parent:GetAttribute("ActionKey") or "interact.use")
			)
			-- doors flip open/close while the prompt is on screen (Phase E6a)
			if parent and not watched[parent] and parent:GetAttribute("ActionKey") then
				watched[parent] = true
				parent:GetAttributeChangedSignal("ActionKey"):Connect(function()
					prompt.ActionText = Loc.t(parent:GetAttribute("ActionKey") or "interact.use")
				end)
			end
		end
	end)
	for _, p in CollectionService:GetTagged("Interactable") do
		localize(p)
	end
	CollectionService:GetInstanceAddedSignal("Interactable"):Connect(localize)
	for _, p in CollectionService:GetTagged("ZoneLabel") do
		label(p)
	end
	CollectionService:GetInstanceAddedSignal("ZoneLabel"):Connect(label)
	Loc.Changed:Connect(function()
		for _, p in CollectionService:GetTagged("Interactable") do
			localize(p)
		end
		for _, p in CollectionService:GetTagged("ZoneLabel") do
			local g = p:FindFirstChild("Label")
			if g then
				g:Destroy()
			end
			label(p)
		end
	end)
end

return I
