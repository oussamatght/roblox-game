--!strict
-- Code-built UI component library: Panel, Label, Button, List, Tabs, Modal, Progress, Tooltip. RTL- and accessibility-aware.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Theme = require(script.Parent.Theme)
local Loc = require(script.Parent.Parent.Localization)
local Rtl = require(script.Parent.Rtl)

local C = {}

-- Phase E12: tag text so a later language switch can re-align it and swap its font (see UI/Rtl).
local function markText(t: TextLabel | TextButton, p: { [string]: any }?)
	if not (p and p.TextXAlignment) and t.TextXAlignment == Loc.alignStart() then
		Rtl.mark(t, "start")
	end
	if t.Font == Theme.font(true) then
		Rtl.markFont(t, true)
	elseif t.Font == Theme.font(false) then
		Rtl.markFont(t, false)
	end
end

local function props(i: Instance, p: { [string]: any }?)
	for k, v in p or {} do
		(i :: any)[k] = v
	end
end

-- Order helper so horizontal rows read right-to-left in Arabic.
function C.order(i: number): number
	return Loc.isRtl() and -i or i
end

function C.frame(parent: Instance, p: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.BorderSizePixel = 1, 0
	props(f, p)
	f.Parent = parent
	return f
end

function C.panel(parent: Instance, p: { [string]: any }?): Frame
	local f = C.frame(
		parent,
		{ BackgroundTransparency = Theme.HighContrast and 0 or 0.12, BackgroundColor3 = Theme.Color.Panel }
	)
	props(f, p)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Radius
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency = Theme.Color.Steel, 1, 0.5
	stroke.Parent = f
	return f
end

-- text can be a literal (already localized) string. Pass key + args to localize.
function C.label(parent: Instance, text: string, p: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = Theme.text()
	l.Font = Theme.font(false)
	l.TextSize = Theme.size(18)
	l.TextXAlignment = Loc.alignStart()
	l.TextWrapped = true
	l.Text = text
	props(l, p)
	markText(l, p)
	l.Parent = parent
	return l
end

function C.heading(parent: Instance, text: string, p: { [string]: any }?): TextLabel
	local l = C.label(parent, text, {
		Font = Theme.font(true),
		TextSize = Theme.size(24),
		TextColor3 = Theme.Color.Amber,
		Size = UDim2.new(1, 0, 0, Theme.size(34)),
		TextWrapped = false,
	})
	props(l, p)
	markText(l, p)
	return l
end

-- E15b: UI sound sink, set by the client AudioController ("click" / "hover"); nil on the server and in tests
C.onSound = nil :: ((which: string) -> ())?

function C.button(parent: Instance, text: string, onClick: () -> (), p: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Color.PanelLight
	b.TextColor3 = Theme.text()
	b.Font = Theme.font(false)
	b.TextSize = Theme.size(18)
	b.Text = text
	b.Size = UDim2.fromOffset(150, 40)
	b.Selectable = true
	props(b, p)
	markText(b, p)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Radius
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency = Theme.Color.Amber, 1, 1
	stroke.Parent = b
	local function hover(on: boolean)
		TweenService:Create(stroke, Theme.Tween, { Transparency = on and 0 or 1 }):Play()
		TweenService
			:Create(b, Theme.Tween, { BackgroundColor3 = on and Theme.Color.Steel or Theme.Color.PanelLight })
			:Play()
	end
	b.MouseEnter:Connect(function()
		hover(true)
		if C.onSound then
			C.onSound("hover")
		end
	end)
	b.MouseLeave:Connect(function()
		hover(false)
	end)
	b.SelectionGained:Connect(function()
		hover(true)
	end)
	b.SelectionLost:Connect(function()
		hover(false)
	end)
	b.Activated:Connect(function()
		if C.onSound then
			C.onSound("click")
		end
		onClick()
	end)
	b.Parent = parent
	return b
end

function C.list(parent: Instance, p: { [string]: any }?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency, s.BorderSizePixel = 1, 0
	s.ScrollBarThickness = 6
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	props(s, p)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = s
	s.Parent = parent
	return s
end

-- A horizontal row (RTL aware). Children should set LayoutOrder = C.order(i).
function C.row(parent: Instance, height: number, p: { [string]: any }?): Frame
	local f = C.panel(parent, { Size = UDim2.new(1, -8, 0, height) })
	props(f, p)
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
	Rtl.mark(l, "row")
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 10)
	l.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = f
	return f
end

function C.progress(parent: Instance, fraction: number, color: Color3?, p: { [string]: any }?): Frame
	local back = C.frame(
		parent,
		{ BackgroundTransparency = 0.4, BackgroundColor3 = Theme.Color.Black, Size = UDim2.new(1, 0, 0, 12) }
	)
	props(back, p)
	local fill = C.frame(back, {
		BackgroundTransparency = 0,
		BackgroundColor3 = color or Theme.Color.Amber,
		Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
		Name = "Fill",
	})
	Rtl.mark(fill, "fill")
	Rtl.applyOne(fill, Loc.isRtl(), nil)
	return back
end

-- Tabs: tabs = { {label = "...", build = function(content: Frame) end} }
function C.tabs(
	parent: Instance,
	tabs: { { label: string, build: (Frame) -> () } },
	p: { [string]: any }?
): Frame
	local root = C.frame(parent, { Size = UDim2.fromScale(1, 1) })
	props(root, p)
	-- E64: more than eight tabs do not fit in one line on a phone: two rows
	local rows = if #tabs > 8 then 2 else 1
	local perRow = math.ceil(#tabs / rows)
	local bar = C.frame(root, { Size = UDim2.new(1, 0, 0, 44 * rows) })
	local l = Instance.new("UIListLayout")
	l.Wraps = rows > 1
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
	Rtl.mark(l, "row")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 6)
	l.Parent = bar
	local barH = 44 * rows + 8
	local content = C.frame(root, { Position = UDim2.fromOffset(0, barH), Size = UDim2.new(1, 0, 1, -barH) })
	local buttons: { TextButton } = {}
	local function selectTab(i: number)
		content:ClearAllChildren()
		for j, b in buttons do
			b.TextColor3 = j == i and Theme.Color.Amber or Theme.text()
		end
		tabs[i].build(content)
	end
	for i, t in tabs do
		-- two rows, right to left: mirrored inside each row, the first row stays on top
		local col = (i - 1) % perRow
		local place = if rows > 1 and Loc.isRtl()
			then i - col + math.min(perRow, #tabs - i + col + 1) - col
			else i
		-- share the bar evenly (minus list padding) so every tab fits on small screens; cap at the old fixed width
		local b = C.button(
			bar,
			t.label,
			function()
				selectTab(i)
			end,
			{ Size = UDim2.new(1 / perRow, -7, 0, 40), LayoutOrder = if rows > 1 then place else C.order(i) }
		)
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = Vector2.new(if rows > 1 then 1000 else Theme.size(140), 40)
		cap.Parent = b
		buttons[i] = b
	end
	selectTab(1)
	return root
end

function C.modal(
	gui: Instance,
	title: string,
	body: string,
	buttons: { { text: string, onClick: () -> () } }
): Frame
	local shade = C.frame(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.45,
		BackgroundColor3 = Theme.Color.Black,
		ZIndex = 50,
	})
	local box = C.panel(shade, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 220),
		ZIndex = 51,
	})
	Theme.applyScale(box) -- Phase E12: pixel-sized dialog follows the UI scale
	C.label(box, title, {
		Size = UDim2.new(1, -24, 0, 36),
		Position = UDim2.fromOffset(12, 10),
		Font = Theme.font(true),
		TextColor3 = Theme.Color.Amber,
		ZIndex = 52,
	})
	C.label(
		box,
		body,
		{ Size = UDim2.new(1, -24, 1, -110), Position = UDim2.fromOffset(12, 50), ZIndex = 52 }
	)
	local bar =
		C.frame(box, { Position = UDim2.new(0, 12, 1, -52), Size = UDim2.new(1, -24, 0, 40), ZIndex = 52 })
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Right
	Rtl.mark(l, "end")
	l.Padding = UDim.new(0, 8)
	l.Parent = bar
	for _, b in buttons do
		C.button(bar, b.text, function()
			shade:Destroy()
			b.onClick()
		end, { ZIndex = 53 })
	end
	return shade
end

-- 3D preview (Phase E3): a model on a lit "studio" backdrop. The model is centred, the camera framed to its bounds.
-- opts: spin (rad/s, 0 = still), yaw/pitch (static view angle), zoom (>1 = further), focus (Vector3 to look at
-- instead of the bounds centre, e.g. a face for portraits), camOffset (CFrame from focus for portraits).
function C.viewport(parent: Instance, model: Model?, opts: { [string]: any }?): Frame
	local o = opts or {}
	local holder = C.frame(
		parent,
		{ BackgroundTransparency = 0, BackgroundColor3 = Theme.Color.PanelLight, ClipsDescendants = true }
	)
	props(holder, o.props)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Radius
	corner.Parent = holder
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Theme.Color.PanelLight, Theme.Color.Bg)
	grad.Parent = holder
	local vp = Instance.new("ViewportFrame")
	vp.Size, vp.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	vp.Ambient = Color3.fromRGB(150, 150, 145)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.8)
	vp.ZIndex = holder.ZIndex
	vp.Parent = holder
	if not model then
		return holder
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = o.fov or 32
	cam.Parent = vp
	vp.CurrentCamera = cam
	model.Parent = vp
	local bcf, size = model:GetBoundingBox()
	if o.camOffset and o.focus then
		cam.CFrame = CFrame.lookAt((CFrame.new(o.focus) * o.camOffset).Position, o.focus)
		return holder
	end
	-- centre the bounds on the origin, then frame the bounding sphere
	model:PivotTo(CFrame.new(-bcf.Position) * model:GetPivot())
	local base = model:GetPivot()
	local radius = size.Magnitude / 2
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * (o.zoom or 1.05)
	local yaw, pitch = o.yaw or math.rad(35), o.pitch or math.rad(18)
	cam.CFrame = CFrame.lookAt(
		(CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0) * CFrame.new(0, 0, dist)).Position,
		Vector3.zero
	)
	local spin = o.spin or 0
	if spin ~= 0 then
		local t = 0
		local conn: RBXScriptConnection
		conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
			if not holder.Parent then
				conn:Disconnect()
				return
			end
			t += dt * spin
			model:PivotTo(CFrame.Angles(0, t, 0) * base)
		end)
	end
	return holder
end

-- small rounded pill: wallet amounts, levels, tags
function C.chip(parent: Instance, text: string, color: Color3?, p: { [string]: any }?): TextLabel
	local l = C.label(parent, text, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Theme.size(26)),
		BackgroundTransparency = 0.15,
		BackgroundColor3 = Theme.Color.Bg,
		TextColor3 = color or Theme.text(),
		Font = Theme.font(false),
		TextSize = Theme.size(16),
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	props(l, p)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = l
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = l
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Transparency, stroke.ApplyStrokeMode =
		color or Theme.Color.Steel, 0.4, Enum.ApplyStrokeMode.Border
	stroke.Parent = l
	return l
end

-- yes/no confirmation over the whole ScreenGui (gamepad focus moves to "confirm")
function C.confirm(anchor: Instance, title: string, body: string, onYes: () -> ())
	local gui = anchor:IsA("ScreenGui") and anchor or anchor:FindFirstAncestorOfClass("ScreenGui")
	if not gui then
		onYes()
		return
	end
	local shade = C.modal(gui, title, body, {
		{ text = Loc.t("common.cancel"), onClick = function() end },
		{ text = Loc.t("common.confirm"), onClick = onYes },
	})
	task.defer(function()
		local buttons = {}
		for _, d in shade:GetDescendants() do
			if d:IsA("TextButton") then
				table.insert(buttons, d)
			end
		end
		if #buttons > 0 and C.padUser() then
			GuiService.SelectedObject = buttons[#buttons]
		end
	end)
end

function C.tooltip(target: GuiObject, text: () -> string)
	local tip: TextLabel? = nil
	target.MouseEnter:Connect(function()
		tip = C.label(target:FindFirstAncestorOfClass("ScreenGui") :: Instance, text(), {
			BackgroundTransparency = 0.1,
			BackgroundColor3 = Theme.Color.Black,
			AutomaticSize = Enum.AutomaticSize.XY,
			ZIndex = 100,
			Size = UDim2.fromOffset(0, 0),
		})
	end)
	target.MouseMoved:Connect(function(x, y)
		if tip then
			tip.Position = UDim2.fromOffset(x + 14, y + 14)
		end
	end)
	target.MouseLeave:Connect(function()
		if tip then
			tip:Destroy()
			tip = nil
		end
	end)
end

-- E22: gamepad focus only for gamepad players. A selected button makes Roblox mark key presses as handled by the UI,
-- so a keyboard player whose selection stayed on a button after a screen closed lost every game key (map, reload...)
function C.padUser(): boolean
	return string.find(game:GetService("UserInputService"):GetLastInputType().Name, "Gamepad") ~= nil
end

function C.focusFirst(root: Instance)
	if not C.padUser() then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and d.Selectable then
			GuiService.SelectedObject = d
			return
		end
	end
end

return C
