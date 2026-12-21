# AUDIT (M1) — 2026-12-17

## Method
Static gates (`tools/validate.ps1`) plus a real Studio playtest through the Studio MCP (studio `ZombieApocalypse.rbxlx`, Edit + Play).

## Findings
| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | Rojo error "not valid UTF-8" in `Logic/Pois.luau` (cp1252 `±`) | blocker | FIXED; `tools/check_utf8.py` guards it |
| 2 | CRLF line endings in ~93 files, UTF-16 tail in README.md | medium | FIXED (normalized to LF) |
| 3 | `VehicleController.roleAction` used before definition (selene `undefined_variable`) — R/E crew action would error at runtime | high | FIXED |
| 4 | `DayNightService:Init` wrote `Lighting.Technology` (needs RobloxScript capability) — service failed to init in Studio | high | FIXED; value moved to `default.project.json` |
| 5 | `Missions.spec` did not know Facility `Descend0..4`, `ChoirChamber`, outpost terminals, Airfield/ZoneLayouts interacts | test gap | FIXED (collects from all layout configs) |
| 6 | `Logic/Mission.luau` duplicated branches (selene if_same_then_else) | low | FIXED (instant/counted tables) |
| 7 | `ContentId rbxassetid://203785492 failed: Asset type does not match` x6 | low | OPEN — not in repo; engine/default content. Investigate with a clean place. |
| 8 | `[Perf] server frame 71 ms` at boot | info | Boot-time only (world build); zombies 0. Re-measure in steady state — see KNOWN_ISSUES |
| 9 | Rojo live-sync not connected; Studio had a stale build | process | Run `rojo serve` + Studio Rojo plugin (MANUAL_STEPS) |

## Verified in Studio (2026-12-17)
- 43 services start, 27 client controllers start, no Lua errors.
- 67/67 unit specs pass in-Studio.
- World builds (zones A–G) in ~0.3–0.7 s.
- Player leaves safe zone -> SpawnDirector spawns 26 zombies (Walker/Runner/Toxic/Crawler), AI states Wander/Investigate/Attack observed, ~58 fps.
- AntiExploit correctly snaps back unannounced teleports.

## NOT verified
Combat feel, vehicles driving, helicopters flying, missions end-to-end, boss fights, gamepad, mobile, DataStore (place is unpublished -> temp profiles).
