# Expansion roadmap (2026-12-17)

Builds on docs/ROADMAP.md (phases 0-11 of the original build). Each phase ends with: rojo build, selene, stylua
(advisory), UTF-8 check, unit specs in a Studio playtest, docs + KNOWN_ISSUES update, and a phase report.

| Phase | Scope | Status |
|---|---|---|
| E0 | Project audit + this roadmap (docs/AUDIT_EXPANSION.md) | Done |
| E1 | Controls: central bind table (Config/Controls), crouch (hold/toggle), sprint hold/toggle, flashlight, Q ability hook, Tab/M/J/C screens, slots 1-5 + mouse wheel, conflict detection, gamepad + touch parity, prompts | Done (see report; key presses only partly testable in Studio) |
| E2 | Survival: bandages, food, water, batteries, crafting materials, bleeding, stacking, durability where it fits, trading between squad members | Done (durability deferred, see report) |
| E3 | Marketplace: sell-back, general + cosmetic traders, storage warehouse, purchase confirmation, trader dialogue | Done (see report) |
| E4 | Fort Sentinel: visible upgrade tiers, training area, communications room, base defenses | Done (see report) |
| E5 | Vehicles: civilian car + pickup, lights, customization (paint), storage, roads + parking between regions | Done (see report) |
| E6 | Greywood / Ironworks / Blackpine: missing design POIs, safe houses, doors, interiors, supply caches | Done (E6a systems + E6b landmarks, see report) |
| E7 | Raven / Frostbite / Deadwater improvements | Done (see report) |
| E8 | Missions: uniform briefing/failure/replay, rescue + escort NPCs, dialogue | Done (see report) |
| E9 | Co-op: squad HUD with teammate health, world markers, configurable death consequences | Done (see report) |
| E10 | Immersion: surface footsteps, doors, wind, wildlife, interior lights (sounds need real ids) | Done (see report; sounds are PLACEHOLDER slots) |
| E11 | AEGIS + endgame gaps vs design | Done (Black Ledger, ECHO Beacons, ending gear/titles, collectibles 108; docs/logs still below the design target, see KNOWN_ISSUES) |
| E12 | Main + pause menu, character screen, Arabic RTL pass, UI scaling, perf pass | Done (zone B perf re-measured in E13; phone pass still to do) |
| E13 | Release hardening: save sanitize + size guard, "not saving" badge, remote poison test + bounds, release check | Done (see report; real DataStore round trip needs a published place) |
| E14 | Owner brief part 1: drivable vehicles (keyboard + controller), Vehicle Testing Yard (free car + tank), round minimap + full map, money pop-ups, first-person hold | Done |
| E14b | Owner feedback: first-person hold rebuilt (solved per gun), weapon art scale bug, realistic knife, free helicopter + plane, runway cleared | Done |
| E15 | Weapon collection (10 pistols / snipers / shotguns / assault, fictional) + shop class chips, Test panel + chat commands, mission guide (beam, world/distance/direction line, edge arrow), World 8 Ashfall Quarry + Quarry Colossus + 3 missions, docs/PLAYTEST.md | Done |
| E15b | Full-screen world map with live-world detail (water, trees, people, stations, intel), AZERTY auto-detect (map key), intro film (story, world tour, specimen hall, how to play), green Fort ground + z-fighting fix, rebindable walk keys, original synthesized sounds for every slot (upload pending), ammo/goto test tools, kill-money / weapons / purchase verified in Studio; armed vehicles (solo tank turret + hull MG, heli/jet pilot guns and rockets, vehicle kills pay), driving camera, realistic lighting + ground dressing | Done (3 voice sheets awaiting Roblox moderation) |
| E16 | Owner brief: end-to-end test + fixes (fire-rate jitter, 2048-stud ground clamp), complete map (countryside sites, forests, power line, QZ-7 quarantine wall, mountains), fun (fuel barrels + chain reactions, kill streaks / multi-kills, power-ups, golden runner, hats, ragdoll-lite fling), realism (blood, bullet holes, shell cases, scorch marks), story scenes (8 world arrivals, boss reveals, new voice sheets) | Done (en_4 / fr_4 voice sheets to upload) |
| E17 | Audio on the Audio API: mixer with buses + limiter, distance curves per sound kind, air absorption, ducking, shell shock, low-health muffle, room reverb, working Effects slider + new Voices slider. Creator Store sounds dropped (see DECISIONS) | Done |
| E18 | Living Fort: 19 residents with day / night / siege routines (guards, patrols, mechanics, medic + patients, cook, runners, refugees), campfire at night, reactions (look, greet, wave, salute, wait), A* routes on a scanned walk grid | Done |
| E19 | First-person animation pass (equip/reload/sprint per weapon class), knife, vehicle seat poses | Code + tests done; visual check in Studio pending |
| E20 | Creature expansion: 20 world ecosystems, vehicle damage table, 12 new bosses, Proving Ground trials, 43 creature bodies | Done (visual check pending, see PLAYTEST) |
| E21 | Open regions for worlds 8–10: Iron Bastion (J, Military Bunker), Ashen Reach (K, Nuclear Wasteland), Underline (L, Underground Metro): a fourth map row with roads, outposts, 9 missions, 3 boss arenas, cutscenes, loot, achievements | Done (visual check pending, see PLAYTEST) |
| E22 | Vehicle combat and controls fix: vehicle guns hit moving infected (hit test used stale positions), shots follow the crosshair, blood + hit markers, finite vehicle ammo with paid rearm (R in the seat, Garage tab), planes fly (rig built after streaming, speed clamp, mouse flight), keyboard selection bug | Done (play-feel check pending) |
| E23 | Campaign core: one server-checked access rule for all 20 worlds (on foot, vehicles, aircraft, teleport), world order for all missions, teleport travel (Fort / outposts, anywhere after 10 worlds), per-world weapons and attachments in the shop, mission and boss-door gates, preparation warnings, sky beams, Worlds screen | Done (Worlds screen not seen in Studio) |
| E24 | Story films for all 20 worlds (chapter + victory), boss entrance / death scenes, film look (fades, grade, shake, effects, actors, music), Story menu with replays, next-step guide when no mission runs | Done (picture not seen: Studio viewport dark) |
| E25 | Bosses and secrets: weak points with their own effect and a hint for all 21 bosses, final boss The Origin (3 cores, shield, 5 taunts, own entrance and death films, credits), 20 easter eggs with purple beams and a reward for all 20, boss fall guard | Done (picture not seen: Studio viewport dark) |
| E26 | Open regions for worlds 12–14: Hollow Creek (M), Genesis Biolabs (N), Stormcrest Isle (O, a floating island with a sky lift), 9 missions, boss arenas, bodiless-boss fix | Done |
| E27 | Loot and weapons: ammo / cash / scrap / supplies dropped by killed infected, crate ammo that fits your gun, pickup feed, 9 new generated weapon meshes for 13 weapons | Done (picture not seen: Studio viewport dark) |
| E28 | Open regions for worlds 15–17: Ironvale Power Plant (P), Blackgate Penitentiary (Q), Saltmere the Sunken City (R), 9 missions, boss arenas | Done (picture not seen: Studio viewport dark) |
| E29 | The final world: the campaign ends at world 18 (worlds 19–20 switched off), The Umbra Site (S) with Eclipse, the final boss The Origin and the last easter eggs | Done (arena, travel, eggs checked by data) |
| E30 | Weapons: attachments drawn on the gun with real stat changes (stabilizer, ...), Gunsmith with stat bars, bars in the shop, real sniper scopes, 8 new guns, 6 slots + drop / pick up. Also E30a: a colour, glow and entrance film per boss, art preload, easter-egg films and the secret ending | Done (checked in Studio) |
| E31 | Travel only to unlocked worlds (from the map too), no stamina bar, cursor on every page, each weapon shows its ammo type, vehicles need ammo and fuel (bought at service points or in the field) | Done (checked in Studio) |
| E32 | Input: phone buttons for slots 4–6, drop and missions; Inventory drop buttons (any input); every screen reachable on a gamepad | Done (phone layout not seen in the device simulator) |
| E33 | Parties: Duo 2 / Squad 4 / Elite 6, lobby, invites, friend invites, ready + countdown, matchmaking, reserved-server launch, leader handoff, reconnect, difficulty by party size | Done in code; solo lobby checked in Studio; multi-player parts BLOCKED (see PRODUCTION_READINESS.md) |
| E34 | Security / data / performance audit, session lock, test vehicles Studio-only | Done (perf FAIL with 30+ zombies in Studio, see PRODUCTION_READINESS.md) |
| E36 | Name "18 Worlds: Zombie Siege" in game; HUD menu bar (Menu, Bag & ammo, Profile, Map, Missions, Squad, Settings, How to play) with keys, Left Alt frees the mouse; Inventory Ammo tab | Done (bar and Ammo tab clicked in Studio; Alt key not pressable by the test tool) |
| E37 | Weapon slots: mouse wheel no longer sticks on an empty slot; buying or equipping a gun fills the first empty slot and never replaces one; full slots → bought into the collection with a "drop one (X)" message | Done (checked in Studio) |
| E38 | Production pass: R refuels every vehicle (unarmed ones could never refuel), refill hint on the vehicle panel, free yard vehicles Studio-only, Vehicles tab in the guide, per-system timing (`perfsys`), idle projectile cost removed, perf re-measured | Done (checked in Studio) |
| E39 | Missions start in the gold beam; Studio mission bot; fixed buried pickups, impossible levels 61–65 (cap 70, curve x1.09), zombie cap filled by far sleepers; progress saved within 20 s after a mission or purchase | Done (bot: 54/54 main missions, 10/11 side) |
| E40 | Revive rework: no bleed-out, 5 s revive, wait / give up, rejoin a teammate after giving up | Done (solo checks in Studio; 2-player revive and rejoin not tested) |
| E41 | Ammo and fuel as crates: Garage Ammo & Fuel tab, carry by hand, Refuel / Reload prompt with server checks; missions survive a wipe and restart at the objective reached | Done (server path checked in Studio; prompt not held by the test tool) |
| E42 | Checkpoint per world (save your place, start there), guide to it after missions; defend waves fixed (Fort safe zone); "use" and boss objectives guided; 3-minute nights | Done (checked in Studio; rejoin start needs a real save) |
| E43 | Phase 3 pilot: underground regions under worlds 1–2 (villas, ruins, ravine, jungle, bunker, camp, mines, caves), open and secret entrances, two expedition side missions | Done for worlds 1–2 (Studio, admin hooks); waiting for playtest before worlds 3–18 |
| E44 | Phase 4: objective beam red at the boss stage, wider far away, own setting; mission order tested in all 18 worlds; 38 mini-boss lairs across the worlds; underground haze fix | Done (Studio, admin hooks; real mini-boss fights not played) |
| E35 | Release: in-game Guide, first-deploy hint, branding proposals (docs/BRANDING.md), docs/PRODUCTION_READINESS.md | Done (nothing uploaded or published) |

Large phases are split into sub-phases (E6a, E6b, ...) and reported separately.
