--!strict
-- Phase E12: right-to-left refresh. UI built once at boot (HUD, squad panel, prompts) keeps its reading direction
-- and fonts in step with the language: builders mark instances, and apply() re-lays every marked descendant.
-- Marks (attribute "Rtl"):
--   "start"  text aligned to the reading start (Left in LTR, Right in RTL)
--   "row"    horizontal UIListLayout that starts at the reading start
--   "end"    horizontal UIListLayout that starts at the reading end (dialog button bars)
--   "fill"   progress fill that grows from the reading start
--   "mirror" a GuiObject whose LTR X placement (recorded by mirror()) is flipped to the other side in RTL
-- Attribute "ThemeFont" = "h" (heading) / "b" (body) swaps the font with the language.
-- Attribute "TextKey" = a localization key: the text is re-translated (apply's translate argument).
local R = {}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local H_LEFT, H_RIGHT = Enum.HorizontalAlignment.Left, Enum.HorizontalAlignment.Right

function R.mark(i: Instance, kind: string)
	i:SetAttribute("Rtl", kind)
end

function R.markFont(i: Instance, heading: boolean)
	i:SetAttribute("ThemeFont", heading and "h" or "b")
end

-- Record a GuiObject's left-to-right placement, then lay it out for the current direction.
function R.mirror(g: GuiObject, rtl: boolean)
	g:SetAttribute("LtrAnchorX", g.AnchorPoint.X)
	g:SetAttribute("LtrScaleX", g.Position.X.Scale)
	g:SetAttribute("LtrOffsetX", g.Position.X.Offset)
	R.mark(g, "mirror")
	R.applyOne(g, rtl, nil)
end

local function isText(i: Instance): boolean
	return i:IsA("TextLabel") or i:IsA("TextButton") or i:IsA("TextBox")
end

function R.applyOne(d: Instance, rtl: boolean, fontFor: ((boolean) -> Enum.Font)?)
	local k = d:GetAttribute("Rtl")
	if k == "start" and isText(d) then
		(d :: any).TextXAlignment = rtl and RIGHT or LEFT
	elseif k == "row" and d:IsA("UIListLayout") then
		d.HorizontalAlignment = rtl and H_RIGHT or H_LEFT
	elseif k == "end" and d:IsA("UIListLayout") then
		d.HorizontalAlignment = rtl and H_LEFT or H_RIGHT
	elseif k == "fill" and d:IsA("GuiObject") then
		d.AnchorPoint = Vector2.new(rtl and 1 or 0, d.AnchorPoint.Y)
		d.Position = UDim2.new(rtl and 1 or 0, 0, d.Position.Y.Scale, d.Position.Y.Offset)
	elseif k == "mirror" and d:IsA("GuiObject") then
		local ax = d:GetAttribute("LtrAnchorX") :: number?
		local sx = d:GetAttribute("LtrScaleX") :: number?
		local ox = d:GetAttribute("LtrOffsetX") :: number?
		if ax and sx and ox then
			d.AnchorPoint = Vector2.new(rtl and 1 - ax or ax, d.AnchorPoint.Y)
			d.Position =
				UDim2.new(rtl and 1 - sx or sx, rtl and -ox or ox, d.Position.Y.Scale, d.Position.Y.Offset)
		end
	end
	local f = d:GetAttribute("ThemeFont")
	if f and fontFor and isText(d) then
		(d :: any).Font = fontFor(f == "h")
	end
end

-- Re-lay every marked descendant of root (and root itself). Returns how many instances were touched.
function R.apply(
	root: Instance,
	rtl: boolean,
	fontFor: ((boolean) -> Enum.Font)?,
	translate: ((string) -> string)?
): number
	local n = 0
	local function one(d: Instance)
		local key = d:GetAttribute("TextKey")
		if d:GetAttribute("Rtl") ~= nil or d:GetAttribute("ThemeFont") ~= nil or key ~= nil then
			R.applyOne(d, rtl, fontFor)
			if type(key) == "string" and translate and isText(d) then
				(d :: any).Text = translate(key)
			end
			n += 1
		end
	end
	one(root)
	for _, d in root:GetDescendants() do
		one(d)
	end
	return n
end

return R
