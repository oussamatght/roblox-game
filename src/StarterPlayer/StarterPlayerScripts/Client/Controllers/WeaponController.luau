--!strict
-- Client weapon logic: turns input into server "Fire/Reload/Equip" intents and plays predicted cosmetics.
-- The server decides hits and damage; nothing here is trusted.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Stats = require(Shared.Logic.Stats)
local AttachmentModels = require(Shared.Models.AttachmentModels)
local Recoil = require(Shared.Logic.Recoil)
local CombatLogic = require(Shared.Logic.Combat)
local Perks = require(Shared.Logic.Perks)
local Ammo = require(ReplicatedStorage.Shared.Logic.Ammo)
local ReloadGate = require(Shared.Logic.ReloadGate)
local Net = require(Shared.Net.Client)
local Signal = require(Shared.Util.Signal)

local W = {}
W.Deps = { "InputController", "CameraController", "ViewmodelController", "VFXController", "AudioController" }
W.Changed = Signal.new() -- HUD refresh
W.NoFlare = Signal.new() -- E56: pressed Flare without one
W.HitConfirmed = Signal.new() -- (damage, head, kill)
W.Damaged = Signal.new() -- (worldDirection, damage)

local input, camera, vm, vfx, audio: any
local state = {
	slots = { primary = "HORNET", secondary = "P9", melee = "KNIFE", slot4 = "", slot5 = "", slot6 = "" } :: { [string]: string },
	equipped = "primary",
	attachments = {} :: { [string]: { [string]: string } },
	items = {} :: { [string]: number },
	mag = 0,
	reserve = 0,
}
W.state = state
local lastShot, shotIndex, heat = 0, 0, 0
local reloadGate: ReloadGate.Gate? = nil -- E47: closed until the server confirms the new magazine
local aimAmount = 0
local burstLeft = 0

function W:Init(all)
	input, camera, vm, vfx, audio =
		all.InputController,
		all.CameraController,
		all.ViewmodelController,
		all.VFXController,
		all.AudioController
end

function W.weaponId(): string
	return state.slots[state.equipped]
end

function W.cfg(): any
	local id = W.weaponId()
	return Stats.effective(Config.get("Weapons")[id], state.attachments[id], Config.get("Attachments"))
end

local function rayParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if Players.LocalPlayer.Character then
		table.insert(ignore, Players.LocalPlayer.Character)
	end
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(ignore, cam)
	end
	for _, n in { "VFX", "Projectiles", "AudioPool" } do
		local f = Workspace:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	p.FilterDescendantsInstances = ignore
	p.CollisionGroup = "Shot" -- E58: bullets pass wire fences (CombatService)
	return p
end

-- E30: the attachments in use on the held gun as one string (redraw the gun when it changes)
local function fittedKey(): string
	local id = W.weaponId()
	local w = id and Config.get("Weapons")[id]
	if not w then
		return ""
	end
	local parts = {}
	for slot, att in Stats.fitted(w, state.attachments[id]) do
		table.insert(parts, slot .. "=" .. att)
	end
	table.sort(parts)
	return id .. ":" .. table.concat(parts, ",")
end
local shownKey = ""

local function equipVisual()
	local prefab =
		ReplicatedStorage:WaitForChild("Prefabs"):WaitForChild("Weapons"):FindFirstChild(W.weaponId())
	-- E30: draw the fitted attachments (and a sniper's built-in scope) on a copy of the gun
	local w = Config.get("Weapons")[W.weaponId()]
	if prefab and w and w.kind ~= "melee" then
		local copy = (prefab :: Model):Clone()
		AttachmentModels.fit(
			copy,
			Stats.fitted(w, state.attachments[W.weaponId()]),
			Config.get("Attachments")
		)
		prefab = copy
	end
	shownKey = fittedKey()
	vm.setWeapon(prefab :: Model?, W.cfg().rpm)
	audio.weapon(W.weaponId(), "equip")
	W.Changed:Fire()
end

local function recoilPattern(cfg: any): { { number } }
	-- data-driven from recoilPitch/recoilYaw; zig-zag yaw gives a learnable pattern
	local out = {}
	for i = 1, 8 do
		table.insert(out, { cfg.recoilPitch * (1 + 0.15 * math.sin(i)), cfg.recoilYaw * math.sin(i * 1.7) })
	end
	return out
end

local function fireOnce()
	local cfg = W.cfg()
	local now = os.clock()
	local me = Players.LocalPlayer
	local role = me:GetAttribute("VehicleRole")
	if (role and role ~= "Passenger") or me:GetAttribute("UIOpen") or me:GetAttribute("Carrying") then
		return false -- E41: carrying a supply crate
	end
	if ReloadGate.closed(reloadGate, now) or now - lastShot < CombatLogic.interval(cfg.rpm) * 0.98 then
		return false
	end
	local cam = Workspace.CurrentCamera
	if not cam or Players.LocalPlayer:GetAttribute("Downed") and state.equipped ~= "secondary" then
		return false
	end
	local isMelee = cfg.kind == "melee"
	if not isMelee and state.mag <= 0 then
		audio.weapon(W.weaponId(), "empty")
		if state.reserve > 0 then
			input.set("Reload", true)
			input.set("Reload", false)
		end
		lastShot = now
		return false
	end
	local dt = now - lastShot
	lastShot = now
	shotIndex = dt > 0.6 and 1 or shotIndex + 1
	heat = Recoil.heat(heat, dt, 1.4, true, 0.35)
	local look = cam.CFrame.LookVector
	Net.fire("Fire", look, Workspace:GetServerTimeNow(), aimAmount > 0.6)
	if not isMelee then
		state.mag -= 1
		W.Changed:Fire()
		local scale = 1 - aimAmount * 0.3
		local p, y = Recoil.kick(recoilPattern(cfg), shotIndex, scale)
		camera.kick(p, y)
		vm.kick(cfg.recoilPitch)
		-- cosmetics
		-- E30: through a scope the gun is off screen; tracers and impacts start just under the camera
		local mzReal = vm.muzzleCFrame()
		local mz: CFrame? = mzReal or cam.CFrame * CFrame.new(0, -0.25, -1)
		if mz then
			if mzReal then
				vfx.muzzleFlash(mzReal, cfg.flash)
			end
			local hit = Workspace:Raycast(cam.CFrame.Position, look * cfg.range, rayParams())
			local endPos = hit and hit.Position or cam.CFrame.Position + look * cfg.range
			vfx.tracer(mz.Position, endPos)
			if hit then
				-- E16 realism: blood on the infected, dust + a bullet hole on everything else
				local zf = Workspace:FindFirstChild("Zombies")
				if zf and hit.Instance:IsDescendantOf(zf) then
					vfx.blood(hit.Position, look)
				else
					vfx.impact(hit.Position, hit.Material.Name)
					vfx.hole(hit.Position, hit.Normal, hit.Instance)
				end
			end
			-- spent case out of the right side of the gun
			vfx.shell(mz * CFrame.new(0.15, 0.05, 1.6))
		end
		audio.weapon(W.weaponId(), cfg.suppressed and "fireSuppressed" or "fire")
		camera.addShake(0.05 * cfg.recoilPitch)
	else
		vm.kick(1)
		vm.swing(CombatLogic.interval(cfg.rpm)) -- E19: slash, slash, stab
	end
	return true
end

local function startReload()
	local cfg = W.cfg()
	if
		cfg.kind == "melee"
		or state.reserve <= 0
		or state.mag >= cfg.mag
		or ReloadGate.closed(reloadGate, os.clock())
	then
		return
	end
	local role = Players.LocalPlayer:GetAttribute("VehicleRole")
	if role and role ~= "Passenger" then
		return -- E47: in a crew seat, R belongs to the vehicle; the gun in the bag does not reload as well
	end
	-- same perk multiplier as the server, so the animation ends when the magazine is really in
	local dur, shells = Ammo.reloadTime(cfg, state.mag, state.reserve)
	dur *= Perks.mult(Players.LocalPlayer, "ReloadMult")
	reloadGate =
		ReloadGate.start(W.weaponId(), state.mag, dur, Config.get("Balance").reloadConfirmGrace, os.clock())
	vm.playReload(dur, state.mag == 0, shells)
	audio.weapon(W.weaponId(), "reload")
	Net.fire("Reload")
end

local THROW_ORDER = { "FRAG", "FLASH", "SMOKE", "DECOY", "FLARE" }

function W:Start()
	local Players_ = Players.LocalPlayer
	Net.on("LoadoutUpdate", function(l)
		local changed = l.slots[l.equipped] ~= W.weaponId()
		state.slots, state.equipped, state.attachments, state.items =
			l.slots, l.equipped, l.attachments, l.items
		if changed then
			reloadGate = nil -- the server drops a running reload when the weapon changes
		end
		if changed or not vm.hasWeapon() or fittedKey() ~= shownKey then
			equipVisual()
		end
		W.Changed:Fire()
	end)
	Net.on("AmmoUpdate", function(weaponId, mag, reserve)
		if ReloadGate.confirms(reloadGate, weaponId, mag) then
			reloadGate = nil
		end
		if weaponId == W.weaponId() then
			state.mag, state.reserve = mag, reserve
			W.Changed:Fire()
		end
	end)
	Net.on("HitConfirm", function(dmg, head, kill)
		W.HitConfirmed:Fire(dmg, head, kill)
		audio.ui(kill and "kill" or (head and "headshot" or "hit"))
	end)
	Net.on("DamageIndicator", function(dir, dmg)
		W.Damaged:Fire(dir, dmg)
		camera.addShake(math.clamp(dmg / 30, 0.1, 1))
	end)
	Net.on("ShotFx", function(userId, weaponId, origin, ends, material, suppressed)
		if userId == Players_.UserId then
			return
		end
		local cf = CFrame.new(origin)
		vfx.muzzleFlash(cf, suppressed and 0.2 or 1)
		for _, e in ends do
			vfx.tracer(origin, e)
			if material ~= "" then
				vfx.impact(e, material)
			end
		end
		audio.weapon(weaponId, suppressed and "fireSuppressed" or "fire", origin)
	end)

	input.ActionBegan:Connect(function(a)
		local cfg = W.cfg()
		if
			a == "Fire"
			and (cfg.mode == "semi" or cfg.mode == "bolt" or cfg.mode == "pump" or cfg.mode == "swing")
		then
			fireOnce()
		elseif a == "Fire" and cfg.mode == "burst" then
			burstLeft = cfg.burst
		elseif a == "Reload" then
			if not Players.LocalPlayer:GetAttribute("Carrying") then -- E41: R loads the carried crate instead
				startReload()
			end
		elseif a == "Slot1" then
			Net.fire("EquipSlot", "primary")
		elseif a == "Slot2" then
			Net.fire("EquipSlot", "secondary")
		elseif a == "Slot3" then
			Net.fire("EquipSlot", "melee")
		elseif a == "Slot4" then
			Net.fire("EquipSlot", "slot4")
		elseif a == "Slot5" then
			Net.fire("EquipSlot", "slot5")
		elseif a == "Slot6" then
			Net.fire("EquipSlot", "slot6")
		elseif a == "NextWeapon" or a == "PrevWeapon" then
			local order = { "primary", "secondary", "melee", "slot4", "slot5", "slot6" }
			local i = table.find(order, state.equipped) or 1
			for _ = 1, 6 do
				i = (i + (a == "NextWeapon" and 1 or -1) - 1) % 6 + 1
				-- E37 fix: empty slots hold "" (truthy), so the wheel used to stop on an empty slot and stay stuck there
				local id = state.slots[order[i]]
				if id and id ~= "" then
					Net.fire("EquipSlot", order[i])
					break
				end
			end
		elseif a == "Throw" then
			for _, id in THROW_ORDER do
				if (state.items[id] or 0) > 0 then
					Net.fire(
						"Throw",
						id,
						(Workspace.CurrentCamera :: Camera).CFrame.LookVector,
						Workspace:GetServerTimeNow()
					)
					break
				end
			end
		elseif a == "Flare" then
			if (state.items.FLARE or 0) > 0 then
				local look = (Workspace.CurrentCamera :: Camera).CFrame.LookVector
				Net.fire("Throw", "FLARE", look, Workspace:GetServerTimeNow())
			else
				W.NoFlare:Fire()
			end
		elseif a == "Medkit" then
			Net.fire("UseItem", "MEDKIT")
		elseif a == "Inspect" then
			vm.inspect()
		elseif a == "DropWeapon" then
			-- E30: drop the held weapon (the server checks and places it on the ground)
			-- E41: while a supply crate is in the hands, X puts the crate away instead (SupplyController)
			if Players.LocalPlayer:GetAttribute("Carrying") then
				return
			end
			if state.slots[state.equipped] and state.slots[state.equipped] ~= "" then
				Net.fire("DropWeapon", state.equipped)
			end
		end
	end)

	local burstNext = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Weapon", function(dt)
		local cfg = W.cfg()
		heat = Recoil.heat(heat, dt, 1.4, false, 0)
		-- ADS blend
		local wantAim = input.isDown("Aim") and cfg.kind ~= "melee" and not input.isDown("Sprint")
		local rate = 1 / math.max(cfg.adsTime, 0.05)
		aimAmount = math.clamp(aimAmount + (wantAim and rate or -rate * 1.4) * dt, 0, 1)
		camera.setAim(aimAmount, camera.baseFov() * (cfg.adsFov or 1) * 0.78)
		vm.setAim(aimAmount)
		vm.setSprinting(input.isDown("Sprint") and aimAmount < 0.1)
		Players_:SetAttribute("Aiming", aimAmount > 0.6)
		if input.isDown("Fire") and cfg.mode == "auto" then
			fireOnce()
		end
		if burstLeft > 0 and os.clock() >= burstNext then
			if fireOnce() then
				burstLeft -= 1
				burstNext = os.clock() + CombatLogic.interval(cfg.rpm)
			else
				burstLeft = 0
			end
		end
	end))
	input.ActionBegan:Connect(function(a)
		if a == "Sprint" then
			Net.fire("Sprint", true)
		end
	end)
	input.ActionEnded:Connect(function(a)
		if a == "Sprint" then
			Net.fire("Sprint", false)
		end
	end)
end

return W
