# Expansion audit (2026-12-17)

Scope: inspection of the full project before the "Complete Game Development Expansion" request. Status words:
**Done** = code + integration + verified in a Studio playtest; **Code** = implemented, not exercised end-to-end in Studio;
**Partial** = some of the requested behaviour exists; **Missing** = nothing yet.

## Inputs inspected
- Project: Rojo 7.7.1 (`default.project.json`), 43 server services, 28 client controllers, 14 UI screens, 32 Config modules,
  1 079 localization keys (en/ar/fr), 68 unit specs (all passing in Studio).
- Docs: ROADMAP, GAME_DESIGN, WORLD_DESIGN, STORY, ASSET_MANIFEST, KNOWN_ISSUES, CONTROLS, VEHICLES, WEAPONS, ZOMBIES, etc.
- **`docs/ORIGINAL_DESIGN.md` does not exist** (and `propmnt.md`, the bible the docs were seeded from, is no longer in
  the repo). The seeded docs (GAME_DESIGN, WORLD_DESIGN, STORY) are therefore treated as the authoritative design.
  Logged in DECISIONS.md.

## Findings by requested area

| # | Area | State | What exists | Gaps |
|---|---|---|---|---|
| 2 | Controls | Partial | InputController (10 actions, keyboard rebinding, gamepad map, touch buttons); hotkeys Tab/M/J/P in UIController; ping/quick-chat in SquadController; vehicle binds | **No crouch. No flashlight at all** (zombie AI and the Stalker boss read `FlashlightOn`, which nothing sets). No Q ability, C screen, slots 4-5, mouse-wheel switching, hold/toggle options, conflict detection. Hotkeys are scattered and mostly not rebindable. |
| 3 | Open world | Partial | Zones A-H built from code (Fort, Greywood, Ironworks, Blackpine, Raven, AEGIS, Dam, Frostbite), per-zone fog/tint, POIs, loot/spawn markers, outposts, fast travel | Several design POIs missing (e.g. Greywood Metro/School/Harbor, Ironworks Container Port/Substation/Scrapyard, Blackpine Lookouts/Plane Wreck, Raven Radar/Cargo). No roads between regions, no safe houses, no doors. Building interiors are mostly empty shells. Deadwater is folded into zone G. |
| 4 | Vehicles | Partial | 13 vehicles (jeeps, truck, APC, tanks incl. Old Margaret, 2 helis, 2 planes), seats/crew, fuel, health, repair, garage deploy | No civilian car or pickup; no customization; no lights; no vehicle storage; no roads/parking. Sounds need real audio ids (none in repo). |
| 5 | Survival | Partial | Health/armor/stamina, weight, medkit/armor plate/adrenaline/self-revive/repair kit, loot containers | No bandages, food, water, batteries, crafting materials as items. No bleeding, trading or durability. |
| 6 | Marketplace | Partial | ShopService: Armory/Medical/Garage/Workshop/MessHall shops, crafting, salvage, upgrades, server validation | No sell-back, no general/cosmetic trader, no storage warehouse, no purchase confirmation, no trader dialogue. |
| 7 | Missions | Partial | 37 missions in 6 chapters + boss hunts, chains, squad-shared progress, radio, events, cutscenes | Failure conditions and replay rules are not uniform; no rescue/escort NPCs walking with the squad. |
| 8 | Co-op | Partial | Downed/revive with bleed-out, respawn at Fort, squads, invites, pings, quick chat | No teammate health HUD or world markers; death consequences not configurable. |
| 9 | Base | Partial | Fort Sentinel facilities, upgrade tree (ShopService) | Upgrades are not visible on buildings. |
| 10 | Immersion | Partial | Day/night, weather (clear/rain/fog/storm), snow in Frostbite, region tint, flicker lights | No surface footsteps, doors, wildlife or wind. **Audio has no asset ids** (all sounds silent). |
| 11 | UI / a11y | Partial | 14 screens, settings, a11y options (text scale, colour-blind, reduced motion), subtitles, gamepad focus | No main menu, no pause menu, no character screen. Arabic RTL is minimal (LocalizationController is 12 lines). |

## Constraints that limit "realism" (honest)
- **Audio:** the project rule forbids inventing asset ids. Every sound slot is empty, so the game is silent until real
  ids are added in `Config/Audio.luau`. Ambient, vehicle and footstep *systems* can be built; *sounds* need ids from the
  owner.
- **Meshes:** guns use 9 generated meshes; everything else (buildings, vehicles, zombies, arms) is procedural parts.
- **Roblox reserves Escape** for its own menu. A pause menu can open on P / gamepad Start; Escape closes our screens.

## Duplication / cleanup notes
- `Armory`, `Medical`, `MessHall`, `Workshop` screens are 2-line aliases of `ShopScreen` (fine, intentional).
- Key handling lives in 5 controllers. Phase 1 centralises keyboard binds in `Config/Controls` + InputController.
- `ServerStorage.ArtLibrary_StudioBackup` (Studio session only) duplicates the repo art.

## Updated phased roadmap
See `docs/ROADMAP_EXPANSION.md`.
