--!strict
-- Visual identity: dark olive, steel gray, warning amber, signal red. Short snappy tweens. Language-aware fonts.
local Loc = require(script.Parent.Parent.Localization)
local Signal = require(script.Parent.Parent.Util.Signal)
local Interface = require(script.Parent.Parent.Logic.Interface)
local T = {}

T.Color = {
	Bg = Color3.fromRGB(24, 28, 20),
	Panel = Color3.fromRGB(38, 44, 30),
	PanelLight = Color3.fromRGB(56, 64, 44),
	Steel = Color3.fromRGB(96, 104, 110),
	Amber = Color3.fromRGB(235, 160, 30),
	Red = Color3.fromRGB(190, 38, 38),
	Green = Color3.fromRGB(90, 160, 70),
	Text = Color3.fromRGB(230, 230, 220),
	TextDim = Color3.fromRGB(160, 165, 150),
	Black = Color3.fromRGB(10, 10, 10),
	Glow = Color3.fromRGB(90, 200, 220),
}
T.Tween = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
T.Radius = UDim.new(0, 4)

-- Accessibility knobs (set by AccessibilityController)
T.TextScale = 1
T.HighContrast = false
T.Dyslexia = false

function T.font(heading: boolean): Enum.Font
	if Loc.getLanguage() == "ar" then
		return heading and Enum.Font.SourceSansBold or Enum.Font.SourceSans
	end
	if T.Dyslexia then
		return Enum.Font.Arial -- no bundled dyslexia font; plain sans with wide spacing is the closest built-in
	end
	return heading and Enum.Font.Michroma or Enum.Font.SourceSansSemibold
end

function T.size(base: number): number
	return math.floor(base * T.TextScale + 0.5)
end

function T.text(): Color3
	return T.HighContrast and Color3.new(1, 1, 1) or T.Color.Text
end

-- Phase E12: UI scale (automatic by viewport x the player's multiplier), set by UIScaleController.
T.Scale = 1
T.ScaleChanged = Signal.new()

function T.setScale(s: number)
	if math.abs(s - T.Scale) < 0.001 then
		return
	end
	T.Scale = s
	T.ScaleChanged:Fire(s)
end

-- Give a GuiObject an "AutoScale" UIScale that follows T.Scale (UIScaleController keeps it updated).
function T.applyScale(g: Instance): UIScale
	local u = g:FindFirstChild("AutoScale") :: UIScale?
	if not u then
		local n = Instance.new("UIScale")
		n.Name = "AutoScale"
		n:AddTag("AutoScale")
		n.Parent = g
		u = n
	end
	local scale = u :: UIScale
	scale.Scale = T.Scale
	return scale
end

-- A frame sized by screen fraction that should scale its content: laid out at size / Scale under an AutoScale, so
-- it keeps its on-screen size. UIScaleController re-sizes every "VirtualRoot" when the scale changes.
function T.virtualRoot(g: GuiObject, size: UDim2)
	g:SetAttribute("BaseSize", size)
	g:AddTag("VirtualRoot")
	g.Size = Interface.virtualSize(size, T.Scale)
	T.applyScale(g)
end

-- Colour-blind remapping for the few semantic colours (health/danger/ok).
local palettes: { [string]: { Red: Color3, Green: Color3, Amber: Color3 } } = {
	none = { Red = T.Color.Red, Green = T.Color.Green, Amber = T.Color.Amber },
	protan = {
		Red = Color3.fromRGB(200, 120, 0),
		Green = Color3.fromRGB(80, 140, 230),
		Amber = Color3.fromRGB(240, 230, 90),
	},
	deutan = {
		Red = Color3.fromRGB(210, 110, 20),
		Green = Color3.fromRGB(70, 130, 240),
		Amber = Color3.fromRGB(240, 230, 90),
	},
	tritan = {
		Red = Color3.fromRGB(220, 40, 90),
		Green = Color3.fromRGB(60, 190, 160),
		Amber = Color3.fromRGB(255, 120, 120),
	},
}
function T.setColorblind(mode: string)
	local p = palettes[mode] or palettes.none
	T.Color.Red, T.Color.Green, T.Color.Amber = p.Red, p.Green, p.Amber
end

return T
