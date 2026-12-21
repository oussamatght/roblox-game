# World Design

> Seeded from the extended design bible (propmnt.md). Where this conflicts with docs/ORIGINAL_DESIGN.md, this file wins.

Scale target: MVP map ≈ 1.5 × 1.5 km (in studs adapted to Roblox scale), expand to full region later. Use Instance Streaming and zone chunks.

- **Zone A — Fort Sentinel (safe zone):** command center, armory, vehicle garage, medical center, barracks (lobby, cosmetics), mess hall (buffs), firing range (weapon testing, aim practice, leaderboard), helipad, motor pool, workshop (crafting), radio tower (restore comms → unlocks map markers), perimeter walls with upgradeable defenses (turrets, floodlights, mines — all fictional), training course (tutorial), memorial wall (names of the fallen, ties to Colonel Voss).
- **Zone B — Greywood City:** Downtown (apartments, rooftops), St. Aurelia Hospital (generator mission), Greywood Mall (big loot, horde event), Police Station (armory cache), Metro Station + tunnels (dark, Screamer nests), Underground Parking (vehicle recovery), School (survivor camp), Harbor Warehouses (supply drops), Radio Station (story location for SIGNAL).
- **Zone C — Ironworks:** Steel Mill (verticality, molten-glow VFX, Brute nest), Fuel Depot (fuel for vehicles, explosive barrels), Rail Yard (convoy mission), Container Port (maze, elite loot), Power Substation (restore power gate), Scrapyard (wreck-restoration vehicles including Old Margaret).
- **Zone D — Blackpine Forest:** Ranger Station, Hunting Cabins, Lake Camp, Cold-War Bunker (secret, old weapons), Cave System (night terror), Lookout Towers (sniper nests), Plane Wreck (loot + lore). Fog and night encounters; Toxic infected nests.
- **Zone E — Raven Airfield:** Control Tower, Hangars 1–3, Runway (vehicle/heli landing), Radar Station, Fuel Farm, Cargo Depot, Barracks Ruins. Helicopter unlock and air missions hub.
- **Zone F — AEGIS Facility:** Surface campus, Security Gate, Lab Wing, Sublevels 1–5 (Cryo Storage, Containment Cells, Data Core, Fabrication Hall, The Choir Chamber). Puzzle-lite objectives (keycards, power routing, hacking mini-game), elite infected, Black Ledger turrets, Prototype boss arena.
- **Zone G (post-game) — Lakeside Dam:** flooded tunnels, water hazards, large-scale defense raid.

Each zone has: a threat level (1–5), music theme, ambient sound set, loot table set, spawn rules, 3+ landmarks, 1+ secret, 1+ unique mission, and a "safe room" checkpoint.

World rules: real travel (walk/drive/fly), no teleport menus except Fort Sentinel fast-travel to unlocked "Forward Outposts" (outposts must be captured and defended first). Dynamic threat: areas players clear become "Secured" for a time and then slowly reinfest.

---

## Phase 3 (E43, 2026-12-21): underground layout, pilot on worlds 1–2

The surface of Greywood is already full, so the "bigger world" goes down. Each pilot map gets one underground
region, described only by data in `src/ReplicatedStorage/Shared/Config/Underworld.luau`:

- `depth`: how far below the surface (240; keep it below the zombie spawner's 170-stud ring).
- `rooms`: id, `kind` (hub, villas, ruins, ravine, jungle, bunker, camp, cave, mine), `pos` (x, z offset from the
  zone centre), `size` (x, z), `h` height, optional `zombies`, `lootTable`, `villas`, `drop` (ravine).
- `tunnels`: pairs of room ids; the builder cuts doors in the facing walls and lays a timbered tunnel between.
- `entrances`: id, surface `poi` + `offset`, target `room`, `secret` true/false. Open ones are drawn on the map (▼);
  secret ones are hidden and rewarded once (`passageReward`).

Each room kind has its own dressing and lighting (`DRESS` / `LOOK` in `WorldChunks/Underworld`). Rooms become POIs
(missions and the guide can use them). The spec `Underworld43.spec` checks: rooms inside the zone and not
overlapping, every room reachable, valid entrances (at least one open and one secret per region), loc keys.

Pilot regions:
- **Below Greywood** (world 1): Landing (hub) · Infected Villas · Ruins · Ravine · Jungle · Bunker · Survivor Camp.
- **The Deep Mines** (world 2): Shaft (hub) · Gallery · Chasm · Grotto · Vault · Crystal Caves · Miners' Camp.

Rolling out to another map = add one region entry (and its loc keys); no code change. Waiting for the playtest.
