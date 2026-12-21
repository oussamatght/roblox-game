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
| E30 (planned) | Weapons: attachments whose stat changes you can see (stabilizer, grip, ...), stat bars in the shop, stats checked against zombies, more realistic weapons with real scopes, 6 weapon slots + drop | Planned |
| E31 (planned) | Vehicles: tanks / helicopters / planes need ammo and fuel, bought when they run out | Planned |
| E32 (planned) | Input: phone touch controls, console gamepad, keyboard/mouse, accessibility | Planned |

Large phases are split into sub-phases (E6a, E6b, ...) and reported separately.
