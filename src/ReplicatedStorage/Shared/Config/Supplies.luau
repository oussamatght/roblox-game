--!strict
-- Phase E41: vehicle fuel and ammunition as crates you buy, carry and load by hand (owner: "buying must not add it to
-- the vehicle; I carry it to the vehicle and refuel / reload it"). Sold in the Garage (Ammo & Fuel tab). Every crate
-- fills ONE kind; which vehicles take a kind comes from Config/Vehicles (Logic/Supplies.accepts). Numbers are
-- fictional. Crates are saved in the profile (profile.supplies).
return {
	schema = { crates = "table", order = "table", carry = "table", kinds = "table" },
	data = {
		-- what each kind is called and what it fills on a vehicle
		kinds = {
			fuel = { nameKey = "supply.kind.fuel", unitKey = "supply.unit.fuel" }, -- the fuel tank (every vehicle)
			heavy = { nameKey = "supply.kind.heavy", unitKey = "supply.unit.rounds" }, -- vehicle machine guns
			shell = { nameKey = "supply.kind.shell", unitKey = "supply.unit.shells" }, -- tank cannons
			rocket = { nameKey = "supply.kind.rocket", unitKey = "supply.unit.rockets" }, -- aircraft rocket pods
		},
		order = { "FUEL_CAN", "FUEL_DRUM", "MG_BELTS", "SHELL_CRATE", "ROCKET_POD" },
		-- amount = what one crate holds; a crate partly used keeps the rest (profile.supplies.left)
		crates = {
			FUEL_CAN = {
				nameKey = "supply.FUEL_CAN",
				descKey = "supply.FUEL_CAN.d",
				kind = "fuel",
				amount = 40,
				price = 45,
				stack = 6,
			},
			FUEL_DRUM = {
				nameKey = "supply.FUEL_DRUM",
				descKey = "supply.FUEL_DRUM.d",
				kind = "fuel",
				amount = 160,
				price = 160,
				stack = 2,
			},
			MG_BELTS = {
				nameKey = "supply.MG_BELTS",
				descKey = "supply.MG_BELTS.d",
				kind = "heavy",
				amount = 120,
				price = 110,
				stack = 4,
			},
			SHELL_CRATE = {
				nameKey = "supply.SHELL_CRATE",
				descKey = "supply.SHELL_CRATE.d",
				kind = "shell",
				amount = 10,
				price = 130,
				stack = 3,
			},
			ROCKET_POD = {
				nameKey = "supply.ROCKET_POD",
				descKey = "supply.ROCKET_POD.d",
				kind = "rocket",
				amount = 4,
				price = 220,
				stack = 3,
			},
		},
		carry = {
			shopRange = 40, -- studs from the Garage counter to buy
			promptRange = 9, -- the Refuel / Reload prompt on a vehicle
			promptHold = 1.2, -- seconds to hold it
			buyMax = 6, -- most crates bought in one press
			-- E41: credits-for-refill at service points and pouring your own gun ammo into a vehicle are off: a vehicle
			-- is only filled from crates. Set true to bring the old R refill back.
			serviceRearm = false,
			fieldFromReserve = false,
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for _, id in d.order do
			local c = d.crates[id]
			if not c then
				table.insert(errs, "order: unknown crate " .. id)
			elseif not d.kinds[c.kind] then
				table.insert(errs, id .. ": unknown kind " .. tostring(c.kind))
			elseif c.amount <= 0 or c.price <= 0 or c.stack < 1 then
				table.insert(errs, id .. ": amount, price and stack must be positive")
			end
		end
		return errs
	end,
}
