--!strict
-- Phase E12: front-end tuning. Main menu (shown on join, camera orbit over Fort Sentinel), automatic UI scaling by
-- viewport (plus the player's own multiplier from Settings) and the Operator (character) screen layout.
return {
	schema = {
		mainMenu = "table",
		uiScale = "table",
		operator = "table",
		map = "table",
		hudBar = "table",
		touch = "table",
	},
	data = {
		-- E45 (owner: "on the phone it does not work", photo: buttons on top of each other): the layout used while
		-- UserInputService.PreferredInput is Touch. Touch buttons are in points from the screen's bottom-right corner
		-- (x, y = offset of the button's bottom-right corner, size = diameter); they keep clear of Roblox's own jump
		-- button (bottom-right ~95 x 90 on phones). The top-right menu column is replaced by one row of buttons under
		-- the wallet; the HUD weapon bar (tappable) replaces the touch slot buttons; ammo sits under the row.
		touch = {
			buttons = {
				{ action = "Fire", label = "touch.fire", x = 20, y = 100, size = 80 },
				{ action = "Aim", label = "touch.aim", x = 105, y = 22, size = 58 },
				{ action = "Reload", label = "touch.reload", x = 110, y = 112, size = 48 },
				{ action = "Throw", label = "touch.throw", x = 110, y = 168, size = 44 },
				{ action = "Ability", label = "touch.ability", x = 164, y = 150, size = 44 },
				{ action = "Medkit", label = "touch.medkit", x = 170, y = 96, size = 44 },
				{ action = "Flashlight", label = "touch.light", x = 220, y = 150, size = 42 },
				{ action = "NightVision", label = "touch.nv", x = 268, y = 150, size = 42 },
				{ action = "Flare", label = "touch.flare", x = 220, y = 102, size = 42 },
				{ action = "Animal", label = "touch.animal", x = 268, y = 102, size = 42 }, -- E71
				{ action = "DropWeapon", label = "touch.drop", x = 172, y = 26, size = 44 },
			},
			-- left thumb: from the bottom-LEFT corner (x = right edge of the button from the left)
			left = {
				{ action = "Sprint", label = "touch.run", x = 190, y = 150, size = 60 },
				{ action = "Crouch", label = "touch.crouch", x = 260, y = 110, size = 52 },
				{ action = "Dodge", label = "touch.dodge", x = 260, y = 170, size = 48 }, -- H9
			},
			-- one row under the wallet, right to left
			row = {
				top = 46,
				size = 40,
				gap = 6,
				right = 16,
				items = {
					{ action = "Pause", label = "touch.menu" },
					{ action = "Map", label = "touch.map" },
					{ action = "Inventory", label = "touch.bag" },
					{ action = "Missions", label = "touch.missions" },
				},
			},
			ammoTop = 92, -- ammo block (top-right) under the row
			deltasRight = 160, -- money pop-ups go left of the wallet instead of under it
			slotWidth = 66, -- HUD weapon bar slots (102 on PC)
			barSides = 240, -- PC: kept free left and right of the weapon bar in a narrow window (H9)
			barShift = -60, -- weapon bar moved left of centre, clear of the right thumb cluster
			textSize = 13,
			-- a touch must start right of this share of the screen width to turn the camera (the left side is the
			-- movement thumbstick's)
			lookStartX = 0.4,
		},
		-- E36 (owner: "I don't have a bar to go to my pages"): always-visible menu bar under the wallet, top right.
		-- action = the Controls action whose key is shown next to the label (nil: no key)
		hudBar = {
			enabled = true,
			top = 58, -- pixels from the top (the wallet is 16..50)
			width = 180,
			rowHeight = 30,
			gap = 4,
			items = {
				{ screen = "Pause", action = "Pause", key = "hud.bar.menu" },
				{ screen = "Inventory", action = "Inventory", key = "hud.bar.inventory" },
				{ screen = "Operator", action = "Operator", key = "hud.bar.profile" },
				{ screen = "Map", action = "Map", key = "hud.bar.map" },
				{ screen = "Explorer", key = "hud.bar.explorer" }, -- E70
				{ screen = "Animals", action = "Animal", key = "hud.bar.animals" }, -- E71
				{ screen = "Missions", action = "Missions", key = "hud.bar.missions" },
				{ screen = "Party", key = "hud.bar.squad" },
				{ screen = "Settings", key = "hud.bar.settings" },
				{ screen = "Guide", key = "hud.bar.guide" },
			},
		},
		mainMenu = {
			showOnJoin = true,
			zone = "A", -- the orbit centres on this zone (Fort Sentinel)
			orbitRadius = 120,
			orbitHeight = 55,
			orbitSpeed = 0.05, -- radians per second
			lookHeight = 8,
			-- buttons, top to bottom; "deploy" closes the menu, the rest open a screen over it
			-- H4: deploy = Continue; the other old buttons live in Extras
			buttons = { "deploy", "NewGame", "LoadGame", "JoinFriend", "Party", "Settings", "Extras" }, -- E33: Party = lobby
			-- the picture behind the menu, studs from the middle of the police station (x east, y up, z south)
			scene = {
				enabled = true,
				seconds = 46,
				lightning = 13, -- seconds between two far flashes
				from = { -30, 4, 88 },
				to = { -6, 5, 76 },
				look = { -4, 10, 40 },
				look2 = { -14, 8, 40 },
				fov = 62,
			},
			languages = { "en", "ar", "fr" },
			-- E45: a viewport shorter than this (phones in landscape) keeps the menu under Roblox's top bar and puts
			-- the buttons after Deploy two per row
			shortHeight = 450,
		},
		uiScale = {
			-- HUD and screens are laid out for a 640-pixel-tall viewport; scale = height / refHeight, clamped.
			refHeight = 640,
			refWidth = 1100, -- narrow screens (portrait tablets) scale by width instead
			min = 0.72,
			max = 1.25,
			-- the Settings slider multiplies the automatic value
			userMin = 0.8,
			userMax = 1.3,
			userStep = 0.05,
			-- Roblox-owned ScreenGuis in PlayerGui that must never be rescaled (mobile sticks, chat, freecam)
			-- plus our own touch buttons, which must keep a finger-sized hit area on small phones
			skip = { "TouchGui", "Freecam", "BubbleChat", "Chat", "RbxCameraUI", "TouchControls" },
		},
		operator = {
			-- Records rows (profile.stats keys) in display order
			stats = {
				"kills",
				"headshots",
				"deaths",
				"revives",
				"missions",
				"bossKills",
				"opsClaimed",
				"creditsEarned",
				"distanceDriven",
				"distanceFlown",
				"dawnBest",
			},
			distanceUnit = 1000, -- studs per displayed kilometre (fictional scale)
			collectibleKinds = { "audiolog", "document", "dogtag", "beacon" },
			spin = 0.35, -- operator preview spin, rad/s
		},
		-- Phase E14: round minimap (top-left) and the full-screen map. North (+Z) is up on both.
		map = {
			minimapSize = 156, -- diameter in pixels (before UI scale)
			minimapRange = 200, -- studs from the centre to the rim
			dynamicHz = 6, -- teammates / vehicles / objective refresh rate
			vehicleRange = 500, -- vehicles further than this are not drawn on the minimap
			rimKinds = { "mission", "event", "team", "yard" }, -- out of range: pinned to the rim instead of hidden
			zoomMin = 1,
			zoomMax = 14,
			zoomStep = 1.3,
			roadColor = { 120, 120, 112 },
			-- marker kinds in legend order: glyph, colour
			kinds = {
				{ id = "you", glyph = "▲", color = { 235, 70, 55 } },
				{ id = "team", glyph = "●", color = { 90, 200, 220 } },
				{ id = "mission", glyph = "◆", color = { 235, 160, 30 } },
				{ id = "event", glyph = "!", color = { 230, 60, 60 } },
				{ id = "yard", glyph = "Y", color = { 255, 200, 60 } },
				{ id = "garage", glyph = "G", color = { 225, 225, 220 } },
				{ id = "helipad", glyph = "H", color = { 225, 225, 220 } },
				{ id = "vehicle", glyph = "■", color = { 170, 200, 120 } },
				{ id = "shop", glyph = "$", color = { 240, 205, 90 } },
				{ id = "medic", glyph = "+", color = { 120, 220, 120 } },
				{ id = "command", glyph = "★", color = { 235, 160, 30 } },
				{ id = "safe", glyph = "⌂", color = { 110, 190, 90 } },
				{ id = "boss", glyph = "☠", color = { 235, 70, 70 } }, -- E15b boss lairs
				{ id = "outpost", glyph = "⚑", color = { 120, 210, 140 } },
				{ id = "parking", glyph = "P", color = { 110, 160, 235 } },
				{ id = "cache", glyph = "▣", color = { 200, 170, 110 } },
				{ id = "cave", glyph = "▼", color = { 230, 150, 70 } }, -- E43 ways into the underground
				{ id = "siege", glyph = "◆", color = { 255, 120, 30 } }, -- E49 armoured giant
				{ id = "horror", glyph = "☠", color = { 215, 40, 40 } }, -- E48 the horror place of each world
				{ id = "ruin", glyph = "⌂", color = { 190, 170, 140 } }, -- E51 wrecked places
				{ id = "camp", glyph = "⚔", color = { 240, 90, 60 } }, -- E51 armed gangs
				{ id = "haven", glyph = "♥", color = { 110, 220, 150 } }, -- E51 survivors who come along
				{ id = "surprise", glyph = "?", color = { 200, 130, 255 } }, -- E63 something strange
				{ id = "wonder", glyph = "✿", color = { 255, 170, 205 } }, -- E65 landmark plazas
				{ id = "frontier", glyph = "★", color = { 120, 225, 255 } }, -- E67 the giants of the frontiers
				{ id = "miniboss", glyph = "✖", color = { 255, 140, 60 } }, -- E44 mini-boss lairs
				{ id = "npc", glyph = "☺", color = { 140, 200, 255 } }, -- E15b people you can talk to
				{ id = "station", glyph = "◘", color = { 240, 205, 90 } }, -- Fort / market stations
				{ id = "intel", glyph = "✉", color = { 190, 160, 230 } }, -- documents, logs, tags, beacons
				{ id = "poi", glyph = "•", color = { 205, 185, 145 } },
			},
			-- Phase E15b full map: panel size (fraction of the screen), detail thresholds (zoom levels), grid, colours
			panel = { 0.97, 0.95 },
			buildingNamesZoom = 2.2, -- building names appear at this zoom
			poiNamesZoom = 1.6, -- place names (markers) appear at this zoom
			gridStep = 250, -- studs between grid lines
			-- E15b live-world detail (MapService.detail): water, trees, NPCs, stations, intel pickups
			detail = {
				waterNames = { "Lake", "FrozenLake", "Water", "River", "Pond" },
				waterMinArea = 100,
				waterColor = { 52, 92, 140 },
				stationPrefixes = { fort = true, market = true, yard = true, course = true },
				maxTrees = 1800, -- E16: forests and the tree belt around the countryside
				treeColor = { 40, 78, 40 },
				treeSize = 6, -- pixels at zoom 1 (grows with zoom)
				intelZoom = 2.5, -- intel pickups appear at this zoom
				stationZoom = 2.0, -- Fort stations appear at this zoom (they crowd the Fort at the whole-map zoom)
			},
			scaleBar = { 50, 100, 250, 500, 1000 }, -- candidate lengths (studs = metres on screen)
			groundColor = { 46, 52, 40 },
			buildingColor = { 34, 34, 34 },
			-- fill colour per zone (map only)
			zoneColors = {
				A = { 80, 110, 70 },
				B = { 92, 96, 104 },
				C = { 110, 80, 60 },
				D = { 50, 84, 52 },
				E = { 104, 104, 92 },
				F = { 70, 82, 100 },
				G = { 60, 90, 104 },
				H = { 190, 205, 220 },
				I = { 140, 124, 100 },
				J = { 96, 100, 84 }, -- Phase E21
				K = { 104, 112, 70 },
				L = { 84, 80, 76 },
				M = { 112, 100, 66 }, -- Phase E26
				N = { 150, 120, 150 },
				O = { 150, 170, 210 },
				P = { 96, 110, 140 }, -- Phase E28
				Q = { 110, 100, 92 },
				R = { 70, 120, 130 },
				S = { 90, 70, 120 }, -- Phase E29
			},
			-- Fort facility id -> marker kind (Config.Fort.facilities)
			facilityKinds = {
				command = "command",
				armory = "shop",
				garage = "garage",
				medical = "medic",
				barracks = "safe",
				mess = "shop",
				workshop = "shop",
				radio = "poi",
			},
		},
	},
}
