# Vehicles and Air

> Seeded from the bible.

- **Ground:** "Wolfhound" armored 4×4 (fast scout), "Bastion" APC (squad transport, roof turret slot), "Cobra" IFV (support, medium cannon), "Titan" MBT (heavy, 3–4 crew), "Mule" supply truck (cargo, convoy missions), "Scout" motorbike (solo, fast, fragile), "Old Margaret" (legendary restorable tank, unique skin, story-linked).
- **Crew roles:** Driver, Gunner, Commander (spotter: marks enemies on everyone's HUD, boosts reload speed), Loader (optional, speeds reload), Passengers (can fire from ports on APC).
- **Systems:** component damage (tracks → mobility, engine → speed/fire, turret ring → rotation, ammo rack → explosion risk, fuel tank → leak), repair with kits at the Garage or in-field (Wrench's repair minigame), fuel, ammo types (Standard, Heavy Impact, Smoke), turret rotation with smoothing, gun elevation limits, stabilizer upgrade, suspension with raycast or spring constraints, track/wheel animation, engine audio layers by RPM, dust/exhaust/track VFX, hit-reaction, crush damage to infected (with cooldown), headlight and searchlight, horn, seat swap, vehicle HUD (speed, fuel, ammo, health, compass).
- **Networking:** network ownership to the driver; server validates speed, position deltas, damage events and seat occupancy; gunner input replicated and validated server-side; turret aim replicated via compressed angles at low rate with client interpolation.
- **Upgrades:** armor plating, engine, fuel tank, ammo capacity, camo/cosmetics, storage; each with trade-offs (weight → speed).
- **Acquisition:** Garage purchase + level license, mission rewards, and exploration/restoration (find wrecks, bring parts, repair).
- **Balance rule:** infantry must always matter: vehicles cannot clear interiors, ammo is limited, repairs are costly, infected types (Armored, Brute, Toxic) pressure vehicles in different ways.

## 2.5 Air bible

- **Helicopters:** "Kestrel" scout (2 seats), "Albatross" transport (8 seats, winch for rescues), "Hornet" support (door gunner + pilot, limited fictional ammo), "Guardian" heavy lift (later: carries vehicles to outposts).
- **Flight model:** arcade-sim hybrid (forgiving; stable hover assist toggle), collective/tilt/yaw, engine spool, rotor audio, rotor wash VFX/dust and grass bending, fuel, damage (tail rotor loss → spin), crash behavior, landing zones with autoland assist for mobile, winch rescue mechanic, fast-rope drop for squads, searchlight, minimap/compass, airfield refuel/repair.
- **Controls:** PC (WASD/Space/Ctrl/mouse, remappable), gamepad, mobile (dual virtual sticks + altitude slider). Flight assist levels: Beginner/Normal/Expert.
- **Air missions:** rooftop rescues, ammo airdrop, recon horde tracking, VIP extraction, convoy overwatch, boss-arena insertion.
- **Rule:** no instant kill-from-the-sky; air support has limited ammo and a cooldown so ground play stays valuable.

## 3D bodies (E47)
- `ServerStorage/ArtLibrary/Vehicles/<ID>.rbxmx`, fitted by `ModelFactory/VehicleArt`. Piece names decide the job: Body,
  Track (fixed), Wheel (spins; front ones steer), Turret, Gun (aims), Hub (rotor). Positions are relative to the chassis.
- `openSeats` in Config/Vehicles lists the seats whose riders are visible; `drive` holds the ground handling values.
