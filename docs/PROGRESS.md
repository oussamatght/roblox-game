# PROGRESS — 20-world campaign

What exists, what was tested in Studio, and what is still missing. Updated after each phase.
Last update: 2026-12-21 (E35).

## Status by feature
| Feature | Status | Tested in Studio |
| --- | --- | --- |
| World 1 open at start, world n+1 after world n's missions + final boss | Done | Yes (world 1 → 2 by playing its 5 missions with `/mission` + `/skip`) |
| Server access check (on foot, car, tank, heli, plane, teleport) | Done | Yes: on foot and in a tank (pushed back, still seated); aircraft use the same check, not flown |
| Teleport travel (Fort / outposts; anywhere after 10 worlds) | Done | Yes (point refused in the field, locked refused, Fort → world 2, field → world 10 after `/worlds`) |
| Progress saved (DataStore profile `story.worlds`) | Done | No: Studio uses a temporary profile |
| Missions and boss doors of locked worlds refused | Done | Missions yes; boss door by code + unit test only |
| Per-world weapons / attachments in the shop | Done | Yes (world-3 weapon refused with "world") |
| Weapon unlock screen | Partly: the Worlds screen lists each world's new gear | No (screen not opened) |
| Recommended level + preparation warnings | Done | Yes (level warning on entering worlds 2 and 10) |
| Mission guidance: waypoint, distance, compass, map icons | Done (E14–E15) | Yes (earlier phases) |
| Guide to the next campaign step when no mission runs | Done (E24) | Yes (follows world 1's missions into world 2) |
| Sky beams yellow / blue / red / green + setting | Done | Yes (blue + red seen over the Fort) |
| 20 easter eggs (one per world) + purple beams + reward for all 20 | Done (E25) | Yes: all 20 placed, duck picked up (+credits, listed, purple beam seen as a part) |
| Story films per world (chapter, boss entrance, boss death, victory) | Done (E24) | Yes by script (cards, actors, effects, music); picture not seen |
| Story menu with replays | Done (E24) | Yes (replay + stand-in boss; screen built, not opened by hand) |
| ≥5 main + ≥5 side missions per world | World 1 only | — |
| Puzzles with hints, ≥2 mini-bosses per world as mission targets | Missing → E24+ | — |
| Final boss per world with phases | Worlds 1–11 bosses + 12 eco bosses (E20) | Earlier phases |
| Unique weak points + break effect + hint for every boss | Done (E25) | Yes: FrozenBeast ice heart (strip), Origin 3 cores (expose / stagger / strip) by real shots |
| Final boss The Origin: cores, shield, 5 taunts, own films, credits | Done (E25) | Yes: full fight to the death film; credits card not seen (dark viewport) |
| Regions on the map | Worlds 1–17 (zones B–R) | Earlier phases; M, N, O in E26; P, Q, R in E28 |
| Regions for worlds 12–14: village M, lab N, sky island O | Done (E26) | Partly: built, entered, lift up, fall catch, travel, first island mission; lift down / boss arenas not tested |
| A world in the sky (Sky Island, world 14) + sky lift | Done (E26) | Yes: lift up, refused while locked, fall catch |
| Regions for worlds 15–17: power plant P, prison Q, sunken city R | Done (E28) | Partly: built, entered, travel, The Dynamo from its arena, secrets placed; pictures not seen |
| Final world 18: The Umbra Site (S), The Origin, last easter eggs; campaign of 18 worlds | Done (E29) | Yes: built, chain of 3 missions, The Origin spawned at its gate, travel 18, eggs placed |
| A colour, glow and entrance film per boss; art preload; easter-egg films and the secret ending | Done (E30a) | Yes: The Dynamo's film, egg_duck and the crown's secret ending seen |
| Weapons: attachments drawn and applied, Gunsmith with bars, shop bars, sniper scopes, 8 new guns, 6 slots, drop / pick up | Done (E30) | Yes: Gunsmith preview, stabilizer on the gun, 8x scope view, drop and pick up, shop bars |
| Travel only to unlocked worlds, from the map; no stamina; cursor on every page; ammo type per gun | Done (E31) | Yes: Map → Travel list (world 2 LOCKED), locked travel refused, cursor with the map open, HUD "Hornet · Light ammo" |
| Vehicle ammo and fuel, rearm / refuel | Done (E31) | Yes: COBRA out of fuel message, Fort rearm charged 180, field rearm from supplies |
| Phone / gamepad parity (slots 4–6, drop, missions, all screens) | Done (E32) | Partly: Inventory Drop clicked; phone layout not seen in the simulator |
| Parties Duo / Squad / Elite, invites, ready, countdown, launch | Done in code (E33) | Partly: solo lobby, Ready, Start, countdown and launch seen; 2+ players BLOCKED |
| Difficulty by party size | Done (E33) | Partly: unit tests; boss TeamScale 1 when solo |
| Reconnect / leader handoff / matchmaking / reserved servers | Done in code (E33) | No (BLOCKED in Studio; unit tests for handoff and reconnect) |
| Session lock, test vehicles Studio-only | Done (E34) | Unit tests + validate release check |
| In-game Guide + first-deploy hint | Done (E35) | Boot + unit test of its text; screen to look at in Studio |
| Ammo / cash / scrap / supplies from killed infected + pickup feed | Done (E27) | Yes: dropped, picked up by walking over, ammo-full case; picture not seen |
| Realistic weapon meshes | Every gun has a generated mesh (its family's or, for 13 guns since E27, its own); launchers, flamethrower, arc coil and melee stay procedural | Built in Studio by script; picture not seen |

## World list
| # | World | Region | Level | Required missions |
| --- | --- | --- | --- | --- |
| 1 | Greywood City | B | 1 | 5 |
| 2–11 | see Config/Campaign.luau | C, D, E, H, G, F, J, K, L, I | 9–42 | 1–6 each |
| 12 | Hollow Creek | M | 45 | 3 |
| 13 | Genesis Biolabs | N | 48 | 3 |
| 14 | Stormcrest Isle (sky) | O | 51 | 3 |
| 15 | Ironvale Power Plant | P | 54 | 3 |
| 16 | Blackgate Penitentiary | Q | 57 | 3 |
| 17 | Saltmere (Sunken City) | R | 60 | 3 |
| 18 | The Umbra Site (final) | S | 63 | 3 (ends with The Origin) |

## How to test
See docs/PLAYTEST.md "E23 checks", "E24 checks", "E25 checks", "E26 checks", "E27 checks", "E28 checks", "E29 checks" and "E30 checks".
