--!strict
-- Custom first-person / over-the-shoulder camera (CameraType Scriptable): mouse/gamepad/touch look, ADS FOV + sensitivity scaling,
-- recoil that pushes real aim up and partially recovers, camera shake, aim-assist nudge.
local Profile = require(game:GetService("ReplicatedStorage").Shared.Util.Profile)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local Cam = {}
Cam.Deps = { "InputController" }
local inputCtl: any = nil
local gameSettings = UserSettings():GetService("UserGameSettings")

function Cam:Init(all)
	inputCtl = all.InputController
end

-- Phase E15b: rebindable walk keys (QWERTY W A S D, AZERTY Z Q S D, or any custom keys); arrows always work too
local DIRS = { f = "MoveForward", b = "MoveBack", l = "MoveLeft", r = "MoveRight" }
local ARROWS = { f = Enum.KeyCode.Up, b = Enum.KeyCode.Down, l = Enum.KeyCode.Left, r = Enum.KeyCode.Right }
local DEFAULT_KEYS = { f = Enum.KeyCode.W, b = Enum.KeyCode.S, l = Enum.KeyCode.A, r = Enum.KeyCode.D }
local function moveKey(dir: string): Enum.KeyCode
	local name = inputCtl and inputCtl.keyFor(DIRS[dir])
	if type(name) == "string" then
		local ok, kc = pcall(function()
			return (Enum.KeyCode :: any)[name]
		end)
		if ok and kc then
			return kc
		end
	end
	return DEFAULT_KEYS[dir]
end
local function held(dir: string): boolean
	return UserInputService:IsKeyDown(moveKey(dir)) or UserInputService:IsKeyDown(ARROWS[dir])
end
Cam.moveKey = moveKey

local BASE_FOV = 75 -- overridden by the FOV setting (Cam.setBaseFov)
local yaw, pitch = 0, 0
local recoilPending = 0
local lastKick = 0
local visualKick = 0
local aimAmount, aimFov = 0, 55
local shake, shakeScale = 0, 1
local sensitivity = 1
local padSensitivity = 1
local invertY = false
local crouchTarget, crouchDrop = 0, 0 -- studs the eye drops while crouched (smoothed)
local uiOpen = false
local touchId: InputObject? = nil
local override = false
local provider: ((yaw: number, pitch: number, dt: number) -> (CFrame, number?))? = nil
local gamepadMove = Vector3.zero
local gamepadLook = Vector3.zero
-- H6: over-the-shoulder view (Config/ThirdPerson). The eyes stay the eyes: shots, aiming and range start there.
local TP = Config.get("ThirdPerson").camera
local wantThird, third = false, false
local eye = CFrame.identity -- the first-person view of this frame
local behind = CFrame.identity -- the view from the shoulder of this frame
local reach = 0 -- how far back the camera is now, 0-1
local probe = RaycastParams.new()
probe.FilterType = Enum.RaycastFilterType.Exclude
probe.RespectCanCollide = true

function Cam.setThird(on: boolean)
	wantThird = on
end

-- true while the picture is really taken from behind the body
function Cam.isThird(): boolean
	return third
end

function Cam.aimAmount(): number
	return aimAmount
end

function Cam.lastShot(): number
	return lastKick
end

function Cam.kick(pitchDeg: number, yawDeg: number)
	pitch += math.rad(pitchDeg)
	yaw += math.rad(yawDeg)
	recoilPending += math.rad(pitchDeg) * 0.55
	visualKick += math.rad(pitchDeg) * 0.5
	lastKick = os.clock()
end

-- H2: turns the view to a direction in the world (a chapter puts the player somewhere)
function Cam.face(dir: Vector3)
	if dir.Magnitude > 0.01 then
		local d = dir.Unit
		yaw, pitch = math.atan2(-d.X, -d.Z), math.asin(math.clamp(d.Y, -1, 1))
	end
end

function Cam.nudge(yawDelta: number, pitchDelta: number)
	yaw += yawDelta
	pitch += pitchDelta
end

function Cam.setAim(amount: number, fov: number)
	aimAmount, aimFov = amount, fov
end

function Cam.addShake(amount: number)
	shake = math.min(1.5, shake + amount * shakeScale)
end

function Cam.setShakeScale(s: number)
	shakeScale = s
end

function Cam.setSensitivity(s: number)
	sensitivity = math.clamp(s, 0.2, 3)
end

function Cam.setGamepadSensitivity(s: number)
	padSensitivity = math.clamp(s, 0.2, 3)
end

function Cam.setInvertY(on: boolean)
	invertY = on
end

function Cam.setBaseFov(fov: number)
	BASE_FOV = fov
end

function Cam.baseFov(): number
	return BASE_FOV
end

-- E53: a small tilt of the head while the hands work on the gun (never moves the point of aim)
local headRoll = 0
function Cam.setRoll(roll: number)
	headRoll = roll
end

-- eye height offset for crouching (predicted locally; the server owns the real Crouched state)
function Cam.setCrouch(drop: number)
	crouchTarget = drop
end

-- E31 (owner: "the cursor hides when I open any page"): several things free the mouse (screens, the main menu,
-- films, the hack pad, the ending vote). Each holds its own reason, so one of them closing no longer hides the
-- cursor while another is still open; the cursor shows while any reason is held.
local openReasons: { [string]: boolean } = {}
function Cam.setUiOpen(open: boolean, reason: string?)
	openReasons[reason or "screen"] = if open then true else nil
	uiOpen = next(openReasons) ~= nil
	Players.LocalPlayer:SetAttribute("UIOpen", uiOpen)
	UserInputService.MouseBehavior = if uiOpen
		then Enum.MouseBehavior.Default
		else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = uiOpen
end

function Cam.uiOpen(): boolean
	return uiOpen
end

-- Vehicles supply their own camera placement; mouse/stick look still drives yaw/pitch (world space).
function Cam.setProvider(fn: ((yaw: number, pitch: number, dt: number) -> (CFrame, number?))?)
	provider = fn
end

function Cam.pitch(): number
	return pitch
end

-- Cutscenes take the camera; first-person control resumes when released.
function Cam.setOverride(on: boolean)
	override = on
end

-- Phase E14: raw movement intent in ControlModule convention (X = right, Z = -forward), for vehicles.
-- The gamepad left stick is sunk by EchoGamepadMove (so the default ControlModule never sees it), which is why
-- vehicles must read it here. Keyboard: WASD / arrows. Returns zero while a UI screen is open.
function Cam.moveIntent(): Vector3
	if uiOpen then
		return Vector3.zero
	end
	if gamepadMove.Magnitude > 0.15 then
		local s = gamepadMove.Magnitude > 1 and gamepadMove.Unit or gamepadMove
		return Vector3.new(s.X, 0, -s.Y)
	end
	local f = (held("f") and 1 or 0) - (held("b") and 1 or 0)
	local r = (held("r") and 1 or 0) - (held("l") and 1 or 0)
	return Vector3.new(r, 0, -f)
end

-- Phase E14: true while a menu or cutscene owns the camera (the viewmodel hides)
function Cam.isOverridden(): boolean
	return override
end

function Cam.yaw(): number
	return yaw
end

-- E47: point the view (used when taking a crew seat: helicopters and planes turn toward the camera, so a camera that
-- still faced where the player walked from made them swing round by themselves)
function Cam.setLook(newYaw: number, newPitch: number)
	yaw, pitch = newYaw, newPitch
end

-- E47: the player sits inside a closed vehicle: their body is not drawn through the roof (outside camera)
local bodyHidden = false
function Cam.setBodyHidden(on: boolean)
	bodyHidden = on
end

-- the shoulder camera: first out to the side, then back, a ball against the walls
local function sweep(from: Vector3, to: Vector3): (Vector3, number)
	local way = to - from
	if way.Magnitude < 0.01 then
		return to, 1
	end
	local hit = Workspace:Spherecast(from, TP.radius, way, probe)
	if not hit then
		return to, 1
	end
	local share = math.clamp((hit.Distance - TP.keep) / way.Magnitude, 0, 1)
	return from + way * share, share
end

local function shoulder(char: Model, dt: number): CFrame
	local ignore: { Instance } = { char }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _, name in { "Zombies", "Humans", "VFX", "Projectiles" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	probe.FilterDescendantsInstances = ignore
	local a = aimAmount
	local side, up = TP.side + (TP.aimSide - TP.side) * a, TP.up + (TP.aimUp - TP.up) * a
	local back = TP.back + (TP.aimBack - TP.back) * a
	local beside = sweep(eye.Position, eye * Vector3.new(side, up, 0))
	local _, share = sweep(beside, beside - eye.LookVector * back)
	reach = if share < reach then share else reach + (share - reach) * math.min(1, TP.out * dt)
	return eye.Rotation + (beside - eye.LookVector * back * reach)
end

-- where a shot starts and the way it goes. In third person it goes from the eyes to the point under the crosshair.
function Cam.aim(): (Vector3, Vector3)
	local cam = Workspace.CurrentCamera
	if not third or not cam then
		local cf = if cam then cam.CFrame else eye
		return cf.Position, cf.LookVector
	end
	local look = behind.LookVector
	-- start level with the eyes: things between the camera and the body are not targets
	local start = behind.Position + look * math.max(0, (eye.Position - behind.Position):Dot(look))
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { cam }
	if Players.LocalPlayer.Character then
		table.insert(ignore, Players.LocalPlayer.Character)
	end
	p.FilterDescendantsInstances = ignore
	p.CollisionGroup = "Shot"
	local hit = Workspace:Raycast(start, look * TP.aimRange, p)
	local at = if hit then hit.Position else start + look * TP.aimRange
	local way = at - eye.Position
	if way.Magnitude < TP.aimMin or way.Unit:Dot(look) < 0.5 then
		return eye.Position, look
	end
	return eye.Position, way.Unit
end

function Cam:Start()
	local player = Players.LocalPlayer
	if RunService:IsStudio() then -- play tests look at things through this
		player:GetAttributeChangedSignal("TestLook"):Connect(function()
			local v = player:GetAttribute("TestLook")
			if typeof(v) == "Vector3" then
				Cam.face(v)
			end
		end)
	end
	local characterTransparency: { [BasePart]: number } = {}
	local firstPersonHidden = false
	local hiddenCharacter: Model? = nil
	local hideDirty = true
	local hideWatch: RBXScriptConnection? = nil
	local function restoreCharacterTransparency()
		for part, transparency in characterTransparency do
			if part.Parent then
				part.LocalTransparencyModifier = transparency
			end
		end
		table.clear(characterTransparency)
		firstPersonHidden = false
		hiddenCharacter = nil
		if hideWatch then
			hideWatch:Disconnect()
			hideWatch = nil
		end
	end
	local function setCharacterFirstPersonVisible(character: Model?, hide: boolean)
		if not hide then
			restoreCharacterTransparency()
			return
		end
		if not character then
			restoreCharacterTransparency()
			return
		end
		if firstPersonHidden and hiddenCharacter ~= character then
			restoreCharacterTransparency()
		end
		if not firstPersonHidden then
			characterTransparency = {}
			firstPersonHidden = true
			hiddenCharacter = character
			hideDirty = true
			-- Phase E12 perf: rescan only when the character gains parts (accessories, tools), not every frame
			hideWatch = character.DescendantAdded:Connect(function()
				hideDirty = true
			end)
		end
		if not hideDirty then
			return
		end
		hideDirty = false
		for _, descendant in character:GetDescendants() do
			-- OwnView (E69): things hung on the body that its own player should see, like the parachute overhead
			if
				descendant:IsA("BasePart")
				and characterTransparency[descendant] == nil
				and not descendant:GetAttribute("OwnView")
			then
				characterTransparency[descendant] = descendant.LocalTransparencyModifier
				descendant.LocalTransparencyModifier = 1
			end
		end
	end
	local function claim()
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
		end
	end
	claim()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(claim)
	player.CharacterAdded:Connect(function(char)
		task.defer(claim)
		local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if root then
			local _, y = root.CFrame:ToEulerAnglesYXZ()
			yaw = y
			pitch = 0
		end
	end)
	-- touch look: a touch that starts outside GUI and on the right part of the screen
	-- E45 (owner: "when I walk I also turn my head"): the side was never checked, so the thumbstick finger also
	-- turned the camera; touches starting left of Config/Interface.touch.lookStartX (share of the width) are the
	-- thumbstick's and never look
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.Touch and not processed and not touchId then
			local cam = Workspace.CurrentCamera
			local startX = Config.get("Interface").touch.lookStartX
			if cam and input.Position.X >= cam.ViewportSize.X * startX then
				touchId = input
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and input == touchId and not uiOpen then
			yaw -= input.Delta.X * 0.0045 * sensitivity
			pitch -= input.Delta.Y * 0.0045 * sensitivity * (invertY and -1 or 1)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == touchId then
			touchId = nil
		end
	end)

	local function bindGamepadStick(actionName: string, keyCode: Enum.KeyCode, stick: "move" | "look")
		ContextActionService:BindActionAtPriority(actionName, function(_, state, input)
			local position = if state == Enum.UserInputState.End
					or state == Enum.UserInputState.Cancel
				then Vector3.zero -- E47: a cancelled stick (menu opened, pad unplugged) kept its last push
				else input.Position
			if stick == "move" then
				gamepadMove = position
			else
				gamepadLook = position
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, keyCode)
	end
	bindGamepadStick("EchoGamepadMove", Enum.KeyCode.Thumbstick1, "move")
	bindGamepadStick("EchoGamepadLook", Enum.KeyCode.Thumbstick2, "look")

	RunService:BindToRenderStep(
		"EchoCamera",
		Enum.RenderPriority.Camera.Value + 1,
		Profile.wrap("C/Camera", function(dt)
			local cam = Workspace.CurrentCamera
			local char = player.Character
			local head = char and char:FindFirstChild("Head") :: BasePart?
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not cam or not head or not root or not hum or override then
				return
			end
			cam.CameraType = Enum.CameraType.Scriptable
			third = wantThird and provider == nil and player:GetAttribute("Scoped") ~= true
			if player:GetAttribute("ThirdView") ~= (third or nil) then
				player:SetAttribute("ThirdView", third or nil)
			end
			local close = third and (cam.CFrame.Position - head.Position).Magnitude < TP.hideAt
			setCharacterFirstPersonVisible(char, (provider == nil and not third) or bodyHidden or close)
			local fovScale = math.min(cam.FieldOfView / BASE_FOV, 1) -- E52: a wider view at speed is not a faster mouse
			if uiOpen then
				-- keep the cursor free and visible every frame while a page is open (Roblox's own scripts can
				-- re-lock it, e.g. after the Escape menu)
				if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
					UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				end
				UserInputService.MouseIconEnabled = true
			end
			if not uiOpen and hum.Health > 0 then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				-- E45: on touch the look comes only from the right-side look touch (a drag on the thumbstick could
				-- also report a mouse delta and turn the head while walking)
				local d = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
					then Vector2.zero
					else UserInputService:GetMouseDelta()
				local k = 0.0022 * sensitivity * fovScale
				local inv = invertY and -1 or 1
				yaw -= d.X * k
				pitch -= d.Y * k * inv
				if gamepadLook.Magnitude > 0.15 then
					yaw -= gamepadLook.X * 2.6 * dt * padSensitivity * fovScale
					pitch += gamepadLook.Y * 1.8 * dt * padSensitivity * fovScale * inv
				end
			end
			if provider == nil then
				local move = Vector3.zero
				local forwardKey = (held("f") and 1 or 0) - (held("b") and 1 or 0)
				local rightKey = (held("r") and 1 or 0) - (held("l") and 1 or 0)
				if gamepadMove.Magnitude > 0.15 then
					local stick = gamepadMove.Magnitude > 1 and gamepadMove.Unit or gamepadMove
					local forward = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
					if forward.Magnitude > 0.001 then
						forward = forward.Unit
						local right = cam.CFrame.RightVector
						right = Vector3.new(right.X, 0, right.Z).Unit
						move = right * stick.X + forward * stick.Y
						if move.Magnitude > 1 then
							move = move.Unit
						end
					end
				elseif forwardKey ~= 0 or rightKey ~= 0 then
					local forward = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
					local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
					if forward.Magnitude > 0.001 and right.Magnitude > 0.001 then
						move = (forward.Unit * forwardKey + right.Unit * rightKey)
						if move.Magnitude > 1 then
							move = move.Unit
						end
					end
				end
				if uiOpen or hum.Health <= 0 then
					move = Vector3.zero
				end
				-- E45 (owner: "on the phone I can't walk"): this Move every frame with no keys pressed erased the
				-- Roblox thumbstick's own Move. On touch, with no key / stick intent and nothing open, leave the
				-- humanoid to the thumbstick (ControlModule, camera-relative to this first-person camera).
				local thumbstick = UserInputService.PreferredInput == Enum.PreferredInput.Touch
					and move == Vector3.zero
					and not uiOpen
					and hum.Health > 0
				if not thumbstick then
					hum:Move(move, false)
				end
			end
			-- recoil recovery
			if os.clock() - lastKick > 0.12 and recoilPending > 0 then
				local rec = math.min(recoilPending, math.max(recoilPending * 6 * dt, 0.03 * dt))
				pitch -= rec
				recoilPending -= rec
			end
			visualKick -= visualKick * math.min(1, 12 * dt)
			pitch = math.clamp(pitch, math.rad(-85), math.rad(85))
			shake = math.max(0, shake - dt * 2.5)
			local sx = math.noise(os.clock() * 25, 0) * shake * 0.02
			local sy = math.noise(0, os.clock() * 25) * shake * 0.02
			if provider then
				gameSettings.RotationType = Enum.RotationType.MovementRelative
				local view, wider = provider(yaw, pitch + visualKick * 0.4 + sx, dt)
				cam.CFrame = view
				cam.FieldOfView = BASE_FOV + (aimFov - BASE_FOV) * aimAmount + (wider or 0)
				return
			end
			hum.AutoRotate = true
			-- H6: the body turns with the eyes, so friends see where you aim (and it is right in third person)
			gameSettings.RotationType = Enum.RotationType.CameraRelative
			crouchDrop += (crouchTarget - crouchDrop) * math.min(1, dt * 10)
			local pos = head.Position + Vector3.new(0, 0.15 - crouchDrop, 0)
			eye = CFrame.new(pos)
				* CFrame.Angles(0, yaw, 0)
				* CFrame.Angles(pitch + visualKick * 0.4 + sx, sy, 0)
			if third then
				behind = shoulder(char :: Model, dt)
				cam.CFrame = behind
				cam.FieldOfView = BASE_FOV * (1 + (TP.fovAim - 1) * aimAmount)
				return
			end
			reach = 0
			cam.CFrame = eye * CFrame.Angles(0, 0, headRoll)
			cam.FieldOfView = BASE_FOV + (aimFov - BASE_FOV) * aimAmount
		end)
	)
end

return Cam
