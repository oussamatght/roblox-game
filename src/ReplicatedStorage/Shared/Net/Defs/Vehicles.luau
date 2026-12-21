--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
local SERVICE = { repair = true, refuel = true, resupply = true, garage = true, rearm = true }
local TOGGLE = { lights = true, horn = true, gear = true }
return {
	VehicleSpawn = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(id: any)
			return V.id(id)
		end,
	},
	-- TEST FLEET: free test drives (server allows them only in Studio unless Config says otherwise)
	VehicleTestFleet = { kind = "func", rate = 1, burst = 3 },
	VehicleTestDrive = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(id: any)
			return V.id(id)
		end,
	},
	-- Phase E5: paint jobs + trunk storage
	VehiclePaint = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(id: any, paint: any)
			return V.id(id) and V.id(paint)
		end,
	},
	VehiclePaintState = { kind = "func", rate = 1, burst = 3 },
	VehicleTrunkState = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(uid: any)
			return V.integer(uid, 1, 1e9)
		end,
	},
	VehicleTrunkMove = {
		kind = "func",
		rate = 6,
		burst = 10,
		check = function(uid: any, dir: any, item: any, n: any)
			return V.integer(uid, 1, 1e9)
				and (dir == "in" or dir == "out")
				and V.id(item)
				and V.integer(n, 1, 50)
		end,
	},
	VehicleSeat = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(i: any)
			return V.integer(i, 1, 12)
		end,
	},
	VehicleExit = { kind = "event", rate = 2, burst = 4 },
	VehicleDrive = {
		-- driver telemetry for server-side validation of the client-owned physics (throttle/steer intent)
		kind = "event",
		rate = 12,
		burst = 20,
		check = function(throttle: any, steer: any)
			return V.number(throttle, -1, 1) and V.number(steer, -1, 1)
		end,
	},
	VehicleAim = {
		kind = "event",
		rate = 15,
		burst = 25,
		check = function(yaw: any, pitch: any)
			return V.number(yaw, -10, 10) and V.number(pitch, -2, 2)
		end,
	},
	-- E22: the world point under the crosshair (optional); the server aims from its own muzzle inside a cone
	VehicleFire = {
		kind = "event",
		rate = 20,
		burst = 30,
		check = function(target: any)
			return target == nil or V.vector3(target)
		end,
	},
	-- E15b pilot / hull weapons: kind "gun" | "rocket" and the world point under the crosshair; the server aims from
	-- its own muzzle (client and server turret poses differ slightly) and clamps to the weapon's cone
	VehiclePilotFire = {
		kind = "event",
		rate = 14,
		burst = 22,
		check = function(kind: any, dir: any)
			return (kind == "gun" or kind == "rocket") and V.vector3(dir)
		end,
	},
	VehicleShell = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(id: any)
			return V.id(id)
		end,
	},
	VehicleToggle = {
		kind = "event",
		rate = 3,
		burst = 5,
		check = function(what: any)
			return TOGGLE[what] == true
		end,
	},
	VehicleService = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(what: any)
			return SERVICE[what] == true
		end,
	},
	VehicleRestore = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(id: any)
			return V.id(id)
		end,
	},
	HeliWinch = { kind = "event", rate = 1, burst = 3 },
	HeliFastRope = { kind = "event", rate = 1, burst = 2 },
	HeliSling = { kind = "event", rate = 1, burst = 2 },
	-- server -> client
	VehicleState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	VehicleFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
