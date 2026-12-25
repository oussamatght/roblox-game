--!strict
-- Default on-foot controls. One table for keyboard/mouse, gamepad (Xbox) and touch so InputController, the Settings
-- rebinding UI, HUD prompts and tests read the same source. Keyboard entries are Enum.KeyCode or Enum.UserInputType
-- names. `mode` = "hold" | "toggle" | "press"; actions with `modeSetting` let the player pick hold or toggle.
-- `rebind = false` keeps engine-owned keys (movement, jump, mouse look) fixed. Vehicle controls are context-specific and
-- live in VehicleController (they only apply while seated, so they never conflict with these).
return {
	schema = {
		actions = "table",
		order = "table",
		layouts = "table",
		layoutVersion = "number",
		wheelCooldown = "number",
		crouchSpeedMult = "number",
		crouchNoiseMult = "number",
		crouchCameraDrop = "number",
		fovMin = "number",
		fovMax = "number",
		fovDefault = "number",
		gamepadSensDefault = "number",
		crouchSightMult = "number",
	},
	data = {
		actions = {
			-- movement: Phase E15b the four walk keys are rebindable (CameraController moves the character from them;
			-- the left stick always works). Presets for QWERTY / AZERTY keyboards in `layouts` below.
			MoveForward = { key = "W", pad = "Thumbstick1", mode = "hold", category = "move" },
			MoveBack = { key = "S", mode = "hold", category = "move" },
			MoveLeft = { key = "A", mode = "hold", category = "move" },
			MoveRight = { key = "D", mode = "hold", category = "move" },
			Jump = { key = "Space", pad = "ButtonA", mode = "press", rebind = false, category = "move" },
			Sprint = {
				key = "LeftShift",
				pad = "ButtonL3",
				mode = "hold",
				modeSetting = "sprintMode",
				category = "move",
			},
			Crouch = {
				key = "LeftControl",
				pad = "ButtonB",
				mode = "toggle",
				modeSetting = "crouchMode",
				category = "move",
				touch = true,
			},
			Dodge = { key = "L", mode = "press", category = "move", touch = true }, -- H9; everywhere: crouch while running
			-- combat
			Fire = {
				key = "MouseButton1",
				pad = "ButtonR2",
				mode = "hold",
				category = "combat",
				touch = true,
			},
			Aim = { key = "MouseButton2", pad = "ButtonL2", mode = "hold", category = "combat", touch = true },
			Reload = { key = "R", pad = "ButtonX", mode = "press", category = "combat", touch = true },
			Throw = { key = "G", pad = "ButtonR1", mode = "press", category = "combat", touch = true },
			Flare = { key = "B", mode = "press", category = "combat", touch = true }, -- E56: throws a flare at once
			Ability = { key = "Q", pad = "ButtonL1", mode = "press", category = "combat", touch = true },
			Inspect = { key = "T", mode = "press", category = "combat" },
			DropWeapon = { key = "X", mode = "press", category = "combat", touch = true }, -- E30; phone button E32; gamepad: Inventory > Weapons > Drop
			Slot1 = { key = "One", mode = "press", category = "combat", touch = true },
			Slot2 = { key = "Two", mode = "press", category = "combat", touch = true },
			Slot3 = { key = "Three", mode = "press", category = "combat", touch = true },
			Slot4 = { key = "Four", mode = "press", category = "combat", touch = true },
			Slot5 = { key = "Five", mode = "press", category = "combat", touch = true },
			Slot6 = { key = "Six", mode = "press", category = "combat", touch = true },
			NextWeapon = {
				key = "MouseWheelDown",
				pad = "DPadRight",
				mode = "press",
				rebind = false,
				category = "combat",
			}, -- gamepad cycles slots 1-3
			PrevWeapon = { key = "MouseWheelUp", mode = "press", rebind = false, category = "combat" },
			-- world
			Interact = { key = "E", pad = "ButtonY", mode = "press", category = "world", prompt = true }, -- drives ProximityPrompt keys
			Flashlight = { key = "F", pad = "DPadLeft", mode = "press", category = "world", touch = true },
			NightVision = { key = "N", mode = "press", category = "world", touch = true }, -- E56
			View = { key = "U", mode = "press", category = "world" }, -- H6: first / third person
			Medkit = { key = "H", pad = "DPadDown", mode = "press", category = "world", touch = true },
			Animal = { key = "Y", mode = "press", category = "world", touch = true }, -- E71: call your animal / get off
			Ping = { key = "Z", pad = "DPadUp", mode = "press", category = "world" },
			QuickChat = { key = "F1", pad = "ButtonR3", mode = "press", rebind = false, category = "world" }, -- F1-F6 send directly; R3 cycles + auto-sends
			-- screens
			Inventory = {
				key = "Tab",
				pad = "ButtonSelect",
				mode = "press",
				category = "ui",
				screen = "Inventory",
			},
			Map = { key = "M", mode = "press", category = "ui", screen = "Map" },
			Missions = { key = "J", mode = "press", category = "ui", screen = "Missions", touch = true },
			Character = { key = "C", mode = "press", category = "ui", screen = "Barracks" },
			Codex = { key = "K", mode = "press", category = "ui", screen = "Codex" },
			Operator = { key = "O", mode = "press", category = "ui", screen = "Operator" }, -- Phase E12 character screen
			Pause = { key = "P", pad = "ButtonStart", mode = "press", category = "ui", screen = "Pause" },
			-- E36: frees the mouse so the HUD menu bar can be clicked (press again to aim with the mouse again)
			FreeCursor = { key = "LeftAlt", mode = "press", category = "ui" },
		},
		-- Phase E15b keyboard layout presets (Settings > Controls; AZERTY is picked automatically on first play).
		-- Roblox key codes are QWERTY POSITIONS: on an AZERTY keyboard the keys printed Z Q S D send W A S D, so the
		-- walk keys never change. Only keys chosen for their letter move: the key printed "M" on AZERTY sends
		-- Semicolon, so the map follows it. Key names on screen use the player's own labels (InputController.pretty).
		layoutVersion = 2, -- bump to re-run the automatic layout pick for every player
		layouts = {
			qwerty = {
				MoveForward = "W",
				MoveBack = "S",
				MoveLeft = "A",
				MoveRight = "D",
				Ability = "Q",
				Ping = "Z",
				Map = "M",
			},
			azerty = {
				MoveForward = "W",
				MoveBack = "S",
				MoveLeft = "A",
				MoveRight = "D",
				Ability = "Q",
				Ping = "Z",
				Map = "Semicolon",
			},
		},
		-- display / rebinding order in Settings
		order = {
			"MoveForward",
			"MoveBack",
			"MoveLeft",
			"MoveRight",
			"Jump",
			"Sprint",
			"Crouch",
			"Dodge",
			"Fire",
			"Aim",
			"Reload",
			"Throw",
			"Flare",
			"Ability",
			"Inspect",
			"DropWeapon",
			"Slot1",
			"Slot2",
			"Slot3",
			"Slot4",
			"Slot5",
			"Slot6",
			"NextWeapon",
			"PrevWeapon",
			"Interact",
			"Flashlight",
			"View",
			"NightVision",
			"Medkit",
			"Animal",
			"Ping",
			"QuickChat",
			"Inventory",
			"Map",
			"Missions",
			"Character",
			"Operator",
			"Codex",
			"Pause",
			"FreeCursor",
		},
		wheelCooldown = 0.12, -- seconds between mouse-wheel weapon switches
		crouchSpeedMult = 0.5,
		crouchNoiseMult = 0.4, -- footstep noise while crouched
		crouchCameraDrop = 1.6, -- studs
		fovMin = 65,
		fovMax = 95,
		fovDefault = 75,
		gamepadSensDefault = 1,
		crouchSightMult = 0.65, -- zombie sight range against a crouched player
	},
}
