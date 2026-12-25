# CHANGELOG
## 2026-12-17
- M0: UTF-8/LF repair, tools/check_utf8.py, validate.ps1, .editorconfig, .gitattributes, CI file.
- Fixed roleAction ordering, DayNight Technology crash, mission spec gaps, Mission.luau branches.
- First real Studio playtest: 43 services / 27 controllers / 67 specs OK.
- Weapons: 8 distinct silhouette builders replace the generic box-stack (docs/WEAPON_REFERENCE.md).
- Aircraft: new "plane" class (ATLAS, SPARROW): config, model factory, client flight model (stall, takeoff, gear), server hooks, runway spawn, loc keys, spec.
- Tutorial disabled (`Balance.tutorialEnabled = false`); TutorialController code kept, training course marker hidden.
- Realistic weapons: 9 AI-generated meshes (Roblox Studio generate_mesh) for AR/AK/SMG/Pistol/Pump/AutoShotgun/Sniper/DMR/LMG in `src/ServerStorage/ArtLibrary/Weapons/*.rbxmx`; ModelFactory/Weapons fits them inside the procedural silhouette (procedural parts stay invisible for attachments/ADS).
- New region Frostbite (zone H, -900/-150): research station, radar dome, ski lodge, weather station, frozen lake, buried convoy, ice cave lair, snow ridges, winter pines, burning-barrel heat sources; snowfall + cold colour grade on the client; Outpost H.
- Per-region colour grading (Zones.tint/saturation) cross-faded by LightingController.
- New bosses: The Stalker (Blackpine cave), The Screamer (Raven Hangar 1), The Frozen Beast (Frostbite ice cave), Leviathan (Deadwater boathouse) with unique mechanics; Abomination renamed "The Mutated Warlord" (id unchanged); Prototype now has 4 phases (overload). 6 new missions, 4 achievements, codex/loc en/ar/fr.
- BossFXController: client cues for all boss telegraphs (sonic cone, shards, freeze zones, blizzard, tentacles, surge, reveal) + Screamer disorientation blur/sway.
- Fix: InteractService no longer fires Interacted(nil) for loot pickups (FacilityService errored on every pickup).
- Studio playtest: 43 services / 28 controllers / 68 specs pass; zone H builds; all 4 new bosses spawn and cast without errors.
- E0: expansion audit (docs/AUDIT_EXPANSION.md) + roadmap (docs/ROADMAP_EXPANSION.md).
- E1 controls: Config/Controls (single binding table), Logic/Controls (resolve/conflicts/check/swap) + Controls.spec (6 tests); InputController rewrite (hold/toggle, mouse wheel, slots 4-5, device-aware labels, capture mode, conflict-swapping rebind, reset); new crouch (StanceService: slower, no sprint, smaller zombie sight range, camera drop) and **helmet flashlight** (replicated SpotLight; finally sets FlashlightOn, which zombie AI and the Stalker boss already read); Q class abilities for all 6 classes (AbilityService + HUD cooldown widget); Pause screen with live controls reference; Settings: controller sensitivity, invert-Y, FOV, sprint/crouch modes, rebinding UI; prompts follow the Interact binding; conflict-free Xbox layout (Squad ping/quick chat moved off the D-pad slots); J now opens Missions (Codex moved to K).
- UI fix: tab bars now fit any number of tabs (Settings' 5th tab was off-screen); gamepad focus starts on screen content.
- E2 survival: new items Bandage, Canned Food, Water, Battery and crafting materials (Cloth, Chemicals, Spare Parts) in Config/Items, sold in the Medical/consumables list and found in base loot. SurvivalService: **bleeding** (infected/boss hits can cause up to 3 stacks, ticks damage, stopped by bandage or medkit), **food** regen over time, **water** boosts stamina regen, **flashlight battery** (drains while lit, light goes out at 0 and can't be relit, Battery item refills). **Trading**: GiveItem remote hands one item to a squadmate within 10 studs (range, stock, receiver stack checked server-side; taken from the giver first). Crafting recipes can now require materials (Workshop: bandages, battery, field medkit, field repair kit), checked and consumed server-side and shown in the shop row. Inventory screen gains an **Items** tab (count/stack/weight, Use, Give to nearest player). HUD survival status line (bleeding, regen, hydrated, battery). Logic/Survival + Survival.spec (6 tests). Material items can't be "used" (were consumed with no effect).
- Fixes found during E2: Notify toasts now translate loc-key arguments (item names showed as raw keys); shop purchase failures now show the reason; the admin `item` command takes an optional count; new admin `scrap` command (Studio/admin only).
- E3 marketplace: **Market Row** in Fort Sentinel (3 striped-canopy stalls with painted signs, lamps and real 3D goods on the counters): **General Trader** (supplies + materials, **sell-back** at 40% of price), **Outfitter** (10 cosmetic helmets/plate carriers, credits or tokens, worn on the character and visible to the squad, no stats), **Warehouse** (saved storage: 16 item slots, 4x stack each; backpack <-> warehouse moves). A named **trader NPC** now stands at every shop (Armory, Medical, Garage, Workshop, Mess Hall + the 3 stalls) with greeting / purchase / can't-afford / sale lines in en/ar/fr. **Redesigned trader screen**: live 3D portrait of the trader, typed-out dialogue bubble, wallet chips (credits/scrap/tokens), category filters, card grid with **3D previews** (real weapon prefabs, procedural item models, gear on a mannequin), spinning detail preview with stats/description, **purchase confirmation** (price >= 400 and every sale), per-currency "not enough" messages, responsive grid. New: Config/Market, Logic/Market (+ Market.spec, 6 tests), Shared/Models/ItemModels (procedural item + gear models, no asset ids), StorageService, OutfitService, ModelFactory/Market, Warehouse screen, UI components viewport/chip/confirm, painted (SurfaceGui) signs. NPCs gained simple procedural faces. 120 loc keys.
- E4 Fort Sentinel: **Gate Assault** (FortDefenseService): night-time assaults on the main gate (first after 8 min, then at most every 25 min, needs a player in the fort) with a steel barricade, 3 waves, a warning countdown (longer with each Radio tier), gate integrity, rewards per repelled wave for every defender inside, and a breach outcome; siege zombies march to the barricade and attack it unless a player is close. **Sentry turrets** from the Defenses upgrade (T1 2 at the gate, T2 +2 on the wall, T3 heavier + sweeping searchlights at night), shared at the best tier among present players, with line-of-sight checks. **Training area**: obstacle course (start arch, 6 flagged checkpoints, vault wall, steps, tire run, climb wall, laser bars you must crouch under) run by TrainingService: server-checked checkpoint order, laser penalties, timeout, best time, XP under par (10-minute cooldown). **Range drills** (RangeService): 45 s timed drill at Range T1, elite drill at T2 (faster targets, headshots x4), score/best/reward. New Range terminal screen. **Comms room** (CommsService + Comms screen): zone activity and the current event at Radio T1, live boss tracking at T2, supply-beacon request at T3 (20-min cooldown), plus fast travel. **Visible upgrade tiers**: each facility gets procedural dressing per tier (flag, sandbags, flood-light mast, crates, camo net, barrier, roof antenna/dish) and a star plaque, built on the client from your own tiers (Shared/Models/FortDecor, FortDecorController). **Fort HUD**: siege banner with countdown and barricade bar, course and drill timers. New: Config/FortDefense, Logic/Fort (+ Fort.spec, 5 tests), ModelFactory/Fort, admin `siege`, `base <id> <n>`, `course`. 60 loc keys; Radio/Defenses/Range descriptions now list what each tier does.
- Fixes found during E4: SpawnDirector's idle cleanup despawned siege attackers (a wave "cleared" with no fight) and now skips them; a wave that cannot spawn pays nothing; the HUD objective line showed Roblox's default "Label" text when no mission was active; the FiringRange terminal opened a screen that did not exist (new Range screen).
- E5 vehicles & transport: two **civilian vehicles**, the Marlow Sedan (4 seats under a glass roof, 6-slot trunk) and the Holt Pickup (2-seat cab + 2 bed riders, 12-slot trunk), each with its own procedural body (doors, glass, arches, grille, plate), sold at the Garage (levels 1 and 2). They rest on their wheels when parked (invisible zero-friction skids). **Lights**: every ground vehicle now has rear lamps that glow with the headlights and turn bright red with a small light while braking (server-side brake state from driver input vs. direction of travel). **Paint jobs**: Garage > Paint tab, 8 solid colours + factory, bought once per vehicle type (credits or a token), free to switch between owned paints, purchase confirmation, applied to the deployed vehicle immediately and on every deploy. **Trunk storage**: rear prompt on Sedan, Pickup, Wolfhound and Mule (owner only, vehicle stopped, within reach), saved per vehicle type in the profile, same two-column screen as the warehouse. **Roads**: a highway network between all 8 regions (southern and northern highways, two link roads, spurs to each region edge) with edge lines broken at junctions, centre dashes, street lamps and region signs; **8 roadside parking lots** with numbered bays and a terminal where you can call your Sedan, Pickup or Scout bike; vehicles left on a bay are never recycled as abandoned. New: Config/Roads, Logic/Roads, WorldChunks/Highways, Parking screen, Roads.spec (6 tests). 36 loc keys.
- Fixes found during E5: four of the planned parking lots were past the ends of the highways (caught by the new spec); road signs drew as huge floating labels (now painted on the boards); purchase toasts showed the raw offer id ("Purchased PICKUP.") instead of the item's name.
- **Test fleet** (Studio): Garage > Test drive tab and admin `testdrive <id>` spawn a free Marlow Sedan (car), Cobra (tank), Kestrel (helicopter) or Sparrow (jet, on the Raven runway) in front of you and seat you as driver. Config `Vehicles.testFleet` (enabled, studioOnly, list); server refuses ids not on the list and refuses everything outside Studio unless `studioOnly = false`. Spec added (Roads.spec, 7 tests).
- E6a shelter systems: **doors** on every building in Greywood, Ironworks and Blackpine (and the safe houses): hinged, swing inward, any player opens/closes them; zombies pressed against a closed door bash it open (8 hp, 1/s per zombie) and a smashed door can't be closed for 45 s. **Furnished interiors**: 10 furniture sets (residential, office, clinic, store, industrial, storage, police, school, station, cabin) placed on a grid that keeps the door lane, the stairwell and loot/spawn spots clear (~1,100 parts across 25 buildings). **Safe houses** (one per region): secure one by holding the door-side prompt with no infected within 45 studs (XP + credits once per player); once secured for the server the status lamp turns green and the house gives a **bed** (full heal + stops bleeding, 5-min cooldown), a **stash** (your warehouse), its own **supply cache**, zombie AI ignores players inside (InShelter) and **fast travel** works from there. **Supply caches**: 10 placed caches (civil: food/water/bandages; military: ammo/plates/grenades), amber-striped, per-player cooldown with a "restocked in N min" message. The player `Indoors` attribute is now actually set (weather events already read it). New: Config/Shelter, Logic/Shelter (+ Shelter.spec, 7 tests), ModelFactory/Interiors, WorldChunks/Shelters, ShelterService; admin `goto <zone|safe house>`, `shelter <id>`, `door`. 22 loc keys.
- E6b landmarks (the design POIs that were missing): **Greywood Metro Tunnel** (cut-and-cover tunnel, platform, derailed car, flickering/dead lights, infected nest), **School Survivor Camp** (barricades, tents, campfire, two survivors who talk and share food or water once), **Greywood Harbor** (river quay, piers, moored boats, dock crane, containers); **Container Port** (seeded maze of stacked containers with a guaranteed lane, gantry crane, rich loot), **Power Substation** (fenced yard, transformers, pylons, control hut; the breaker panel restores Ironworks power: floodlights come on for the session, the noise draws infected, the player is paid), **Scrapyard** (stacked wrecks, scrap heaps, crusher, magnet crane, office; scrap/parts loot table); **three Lookout Towers** in Blackpine (rich loot up top) and the **Plane Wreck** (broken fuselage, torn wing, tail, fire, debris). Six new lore pickups (3 documents, 2 audio logs, 1 dog tag) at the new places. All are POIs (map/missions/collectibles). New: Config/Landmarks, WorldChunks/Landmarks, LandmarkService, Landmarks.spec (4 tests); admin `power`. 31 loc keys.
- E7 Raven / Frostbite / Deadwater: **Frostbite cold**: a Warmth meter (HUD) drains outdoors (faster at night and in rain/fog/storms) and refills near burning barrels, indoors, in a secured safe house or in a vehicle; at 0 you freeze (damage over time, 75% walk speed). New **Hand Warmer** item (+60 warmth; sold with the consumables, found in Frostbite and civil caches). **Deadwater toxic water**: the new Spillway Tunnel (flooded culvert with a dry ledge, rusted grate, sunk cart) and Deadwater Marsh (toxic pools, raised boardwalks, dead trees, reeds, half-sunk boat) have water that slows you to 60% and burns health ("Toxic water" on the HUD). **Raven**: Radar Station (lattice tower with a spinning dish, dome, operator hut, console that runs a radar sweep reporting infected/specials/massive contacts around the airfield to everyone in Raven, 90 s server cooldown) and the Cargo Depot (freight shed, pallets, containers, forklift, rich loot). Doors and furniture now also in Raven, the Dam/Deadwater and Frostbite (Screamer hangar and Leviathan boat house keep empty floors for their fights), three more safe houses (Raven, Lakeside, Frostbite) and 8 more supply caches. Four new lore pickups. New: Config/Environment, Logic/Environment (+ Environment.spec, 4 tests), EnvironmentService, AmbientController (client-only spinning props); admin `warmth <n>`, `radar`, and `goto` now accepts any POI name. 23 loc keys.
- E8 Missions: **Uniform rules** for every mission (new Config/MissionRules + Logic/MissionRules): a time limit per mission type (overridable per mission), failure when the whole squad is dead or downed for 4 s, when an escorted person dies or the convoy truck is destroyed; if the run's owner leaves, a squadmate takes over instead of the run failing. **Briefing**: the mission board (J) now opens a briefing for each mission with the story radio line, numbered objectives, rewards, time limit and failure conditions before Deploy. **Result banner**: MISSION COMPLETE / FAILED with the reason, rewards and time; failed runs get a Retry row on the board (5 s regroup delay). **Replay**: main missions are played once; side missions can be replayed after 10 minutes for half credits/XP and no tokens/reputation (stored in the profile). **Escort NPCs**: a survivor walks with the squad (follows the nearest teammate, catches up if left behind or stuck, rides along hidden when you take a vehicle), draws nearby infected, loses health to zombies next to them and talks on the radio (start / hurt / ride / arrival). Find Kessler, School Rescue and Find Tanaka now end with an escort; new side mission **Field Medic** (camp medic from the Survivor Camp to the Hospital). **Dialogue**: Fort NPCs (Voss, Anvil, Wrench, Okafor, Tanaka) have conversations instead of a single bark: ask for work (suggests the best mission and opens its briefing), about themselves, and one topic each. New: DialogueService, Config/Dialogue, Screens/Dialogue, MissionRules.spec (6 tests), admin `mission <id>`, `skip`, `talk <npc>`. 87 loc keys.
- E9 Co-op: **Squad panel** (left, under the map): each teammate's name, health bar, status (OK / in vehicle / DOWNED with bleed-out seconds / dead) and distance. **World markers**: teammates show name, status, distance and health through walls up to 1500 studs; downed teammates are shown at any range with a ✚. **Death rules** (Config/Coop): Casual (no losses, 4 s respawn), Standard (default: lose 5% credits up to 500, Weakened = 75% max health for 90 s, 6 s respawn), Hardcore (lose 10% up to 2000, carried consumables dropped in a "Your gear" cache only you can recover for 10 min, Weakened 3 min, 10 s respawn). Standard and Casual respawn you in the nearest **secured safe house**, otherwise Fort Sentinel. The death screen shows what you lost, the respawn countdown and where you will respawn; a Weakened timer shows on the HUD. The rules are a server setting in Settings > Gameplay (changeable in Studio or by the private server owner). Player deaths are now counted in stats. **Fix**: the anti-exploit check dragged respawned players back to where they died (it treated the respawn as a teleport); respawns now go to the Fort/safe house. New: DeathService, SquadHUDController, Config/Coop, Logic/Coop (+ Coop.spec, 4 tests); admin `deathmode <mode>`, `die`. 24 loc keys.
- E10 Immersion: **Footsteps** for you and nearby players, by surface (hard, metal, wood, dirt, grass, sand, snow, water) with cadence from distance walked and stance (crouch quieter/shorter, sprint louder/longer); **footprints** in snow, sand and mud that fade after 30 s; **splashes** in water and the Deadwater/Spillway toxic pools. **Doors** play open/close/break sounds. **Wind**: GlobalWind follows weather and region (storms and Frostbite are windiest, none underground) with gusts; dust/leaves (snow in Frostbite) blow past outdoors; wind loop volume follows strength. **Wildlife**: crow flocks circle over the open regions and burst away when someone comes close or fires nearby; rats scurry in Greywood and Iron Valley at night and flee from you. **Interior lights**: Fort Sentinel is always lit; other buildings stay dark, flicker or glow red on emergency power, and Greywood/Iron Valley interiors light up when the Substation is restored. **Debug overlay** (Studio only, F7) lists every PLACEHOLDER audio slot by category plus live light/wind/wildlife stats. New: Config/Immersion, Logic/Immersion (+ Immersion.spec, 4 tests), FootstepController, WindController, WildlifeController, InteriorLightController, DebugOverlayController; Config/Audio gains `footsteps` and `world` slots (all empty).
- E11 AEGIS + endgame: **Black Ledger** automated security: 2 pole turrets on the Security Gate roof (facing the road in) and ceiling turrets plus patrol drones on AEGIS sublevels 2-4 (14 units). They sleep until a player is within 160 studs, telegraph with a red laser for ~0.8 s, fire short bursts (hit chance falls with range and movement), rest between bursts, ignore downed players, and can be shot down (explosives deal 2x) for XP/credits; wrecks clear and units re-arm after 10 min when nobody is around. **12 ECHO Beacons** hidden across the map: progress toast per beacon, and all 12 unlock the Beacon helmet + vest. **Ending rewards**: each ending now also unlocks wearable gear (Lifebringer helmet / Warden vest / Scorched Earth helmet) with a toast; the ending title shows next to your name in teammates' squad panel and markers, and is restored when you rejoin. Award gear is never sold (Outfitter lists it only once owned). **More collectibles**: dog tags 9 -> 25, documents 30 -> 38, audio logs 24 -> 30 (all localized en/ar/fr). New: Config/Facility.blackLedger, ModelFactory/Ledger, BlackLedgerService, Aegis.spec (3 tests), StoryService.collect; admin `ledger <dmg> [x]`, `collect <id|beacons>`, and `goto` now reaches underground POIs. **Fix**: grenades and launcher rounds are now flagged as explosive, so they deal full damage to mission nests (they were doing small-arms damage) and 2x to Black Ledger units.
- E12 Front end, RTL, scaling, perf: **Main menu** on join (camera orbits Fort Sentinel, HUDs hidden; Deploy / Operator / Missions / Settings / Codex; language switch with each language named in its own script); the intro cutscene waits until you Deploy; **Pause** gains Operator and "Main menu". **Operator screen** (key O, Pause, menu): your operator in 3D, ending title, class + level + XP, Records (kills, headshots, deaths, revives, missions, bosses, operations, credits earned, distance driven/flown, best Dawn wave, K/D), Progress (audio logs, documents, dog tags, ECHO Beacons, achievements, endings, worn gear), Reputation. **UI scaling**: automatic from screen size (0.72-1.25) times a new Settings > Graphics "Interface size" slider; pixel HUD widgets scale about their corner, screens lay out on a virtual root; mobile touch buttons and Roblox GUIs are never shrunk. **Arabic RTL pass**: text, rows, progress fills, the squad panel and fonts re-lay live on a language switch (HUD built at boot included, plus re-translation of boot-time labels); the static check now fails on hardcoded Left/Right alignment; Settings shows language names instead of codes. **Perf pass** (measured with the MicroProfiler/LibMP in Studio): per-frame callbacks are labelled `Echo/C/*` and `Echo/S/*`; zombie limb posing has distance LOD; the HUD writes only changed values; first-person hiding and held-weapon hiding no longer walk descendants every frame; crows move in one BulkMoveTo; firing-range targets only move while a player is near. New: Config/Interface, Logic/Interface, UI/Rtl, Util/Profile, MainMenuController, UIScaleController, Screens/Operator, Interface.spec (6 tests); Config/Perf gains animLod and rangeActiveRadius; ProfileState also returns achievements and worn gear.
- E13 Release hardening: **saves** are cleaned before every write (NaN/inf numbers become 0; Instances, Vector3s, functions, bad keys and reference cycles are dropped and logged) and size-checked (warning above 3 MB, refused above 3.9 MB; a refused or unencodable save keeps the previous good save and still releases the session lock). Players now see a red **"Progress is NOT being saved"** badge (en/ar/fr) whenever their session cannot save: DataStore unavailable, profile locked by another server, lock taken over by another server (that session then stops writing), too large or unencodable. **Remotes**: new `V.userId` and `V.time` validators; SquadInvite/SquadRespond, Fire/Throw clientTime and numeric settings now have upper bounds (found by the new poison test). New `tools/release_check.py` (advisory step in validate.ps1) lists release BLOCKERs and NOTEs from the Config sources; today it flags the test fleet. New Hardening.spec (4 tests): every remote check rejects NaN, infinities, 1e300, 10 000-character strings, nested tables and NaN vectors in every argument position (45/50 checks with a valid baseline); sanitize; sanitized save; size/encode guard. Studio: 140/140 tests pass; 24 argument-free remotes fired with junk arguments produced no handler errors. **Perf re-measured** (zone B, 32 awake zombies chasing, 3 x LibMP captures, solo Studio playtest): ZombieAI 0.22 ms/frame (3.1 before E12), ZombieAnim 0.30 (2.16), Wildlife 0.18, all Echo scopes 1.15 ms/frame; frames at the 60 fps cap (p95 18 ms). Firing-range targets are idle away from the range.
- E14 Vehicles + map + money feedback + first-person hold (owner brief, part 1). **Vehicles drive on keyboard and controller**: driving now reads WASD/arrows and the left stick the same way walking does (the game had captured the controller stick, so the default control module never saw it: controllers could not drive at all). Verified in Studio with the Sedan (0 to 71 studs/s in 2 s, turns, reverses) and the Cobra tank (134 studs in 4 s, 70° turn). **Vehicle Testing Yard** at Fort Sentinel (west side, next to the Armory): asphalt lot with a sign arch, a free car pad (Marlow Sedan) and a free tank pad (Cobra) with floating names and prompts, and a return pad; free for every player on live servers by design (one yard vehicle per player, 15 s cooldown, removed when you leave); admin `yard SEDAN|COBRA|return`. **Round minimap** top-left (north-up, roads clipped to the circle, places, teammates, vehicles, helipads, mission/event targets and the yard pinned to the rim, safe-zone tint, rotating "you" arrow; Settings > Graphics "Show minimap"; tap it on mobile, M on PC). **Full map rewrite**: zoom (wheel, pinch, + / −), drag to pan, "Centre", legend with 13 icon kinds, live markers. Map, minimap and compass now share one orientation: north = +Z, east = −X (the old map was mirrored east-west and the compass called −Z north). **Money pop-ups** under the wallet for every credit/token/scrap change with its reason ("+$18 · Zombie kill ×3", "−$400 · Purchase"), 24 reasons in en/ar/fr. **First-person hold** rebuilt (Config/Viewmodel): the gun sits low-right with its muzzle angled to the crosshair, the left hand on the handguard and the right on the grip; round olive sleeves, cuffs and dark gloves with fingers come in from the bottom corners; generated gun meshes are tinted gunmetal; the viewmodel hides behind the main menu, in cutscenes and while seated (it used to show over the menu). Roblox's own health bar (drawn over the wallet) is disabled. New: Config/Viewmodel, Logic/MapData, MinimapController, Vehicles14.spec (5 tests); Studio: 145/145 tests.
- E14b Owner feedback "the gun is not good" + free aircraft. **First-person hold rebuilt**: guns were drawn at world size (an SMG was 2.8 studs long, 2.2 tall, 1.8 studs from the eye) and covered half the screen; each class now has a first-person length and the pose is solved per gun so the barrel line runs from the lower-right corner to just under/right of the crosshair (Config/Viewmodel `classes`: bore + muzzle screen points, grip depth); the right glove shows at the bottom right, the support arm crosses in from the lower left to the handguard (pistols: two-hand grip); coyote-tan gloves (black ones vanished on the dark gun); gun meshes drawn in dark gunmetal in first person (Roblox ignores Color on textured meshes; `gunFinish = "texture"` restores the texture); aiming down sights centres the gun with the sight under the eye; the pose is re-solved when the FOV setting or window shape changes (it used to depend on the menu camera's FOV). **Weapon art bug fixed** (since the art pass): the VG7/T9/ARX rifles, H14, B12, STORMLINE and HAILSTORM were built with their art at 13% size and turned sideways (fitted in the first part's frame, a turned barrel cylinder), in first AND third person. **Realistic combat knife** (grip ridges, guard, pommel, fuller, honed edge, drop point) held low-right in a gloved fist. **Free helicopter and plane**: two new kiosks in the Vehicle Testing Yard, Kestrel (spawns on the Fort helipad) and Sparrow (spawns on the Raven Airfield runway), seated automatically; aircraft can be handed back at the Return pad once parked. **Raven Airfield runway cleared**: its three decorative wrecks stood on the runway and every plane crashed into one on its take-off roll. Admin `weapon <id>` (Studio testing). Tests: 147.
- E15 Arsenal + test tools + mission guide + World 8 (owner brief). **40-weapon collection**:
  - 27 new fictional weapons, so there are now 10 pistols, 10 snipers, 10 shotguns and 10 assault rifles (52 weapons in all).
  - Each has its own price, level, rarity and handling; new families: AK-style, auto shotgun, heavy sniper.
  - Colour finishes (tan / olive / grey / arctic) are shown in hand and in the world.
  - The shop has a scrolling chip bar with per-class sub-chips (Pistols, Snipers, Shotguns, Assault rifles, ...).
- **Test tools** (Studio / admins):
  - **TEST (F8)** button under the minimap and the F8 key open the Test panel. Tabs:
    - Vehicles: all 14 vehicles, free, spawned next to you and seated;
    - Weapons: own all, or any gun in hand;
    - Player: money, XP, scrap, heal, god mode, medkits;
    - World: teleport to each world, day/night, weather, spawn/clear zombies, hurt the nearest enemy;
    - Missions: start any mission, skip objective;
    - Help.
  - **Chat commands** (`/test /car /tank /heli /plane /vehicle <id> /weapon <id> /allweapons /money /xp /heal /god /goto /mission /skip /day /night /zombies /clear /boss /hurt /help`). They work with both the new and the legacy chat system (shared Logic/TestCommands; the server reads Player.Chatted on legacy-chat places).
  - Every command answers with a toast.
  - New admin commands `vehicle`, `allweapons`, `money`, `god`, `hurt`.
- **Mission guide**: a light beam rises from the current objective; a guide line under the compass says which world, the place, the distance and the compass direction ("◆ World 8 · Ashfall Quarry · 1540 m · north-west"); an arrow on the screen edge points at the objective when it is off screen. Every zone now has a World number (Fort = hub, Greywood 1 ... Ashfall Quarry 8).
- **World 8: Ashfall Quarry** (zone I, north-east beyond Ironworks):
  - a terraced open pit, Crusher House, conveyor and hoppers, Blast Store, Conveyor Hall, Worker Camp and Outpost Ashfall (resupply);
  - floodlights, rocks, wrecks and containers;
  - its own loot table and dust colour grade;
  - a road spur from the north highway with a parking lot.
- **New boss, the Quarry Colossus**, in the Crusher Pit: charge, slam, telegraphed **rockfall** on every player in range (boulders fall into red circles), and Brutes in phase 3. Stone plates; weak to explosives.
- 3-mission chain: Ashfall Foothold → Breaking Ground → Crusher Pit. New achievements: zone H, zone I, Quarry Colossus. Codex entries.
- docs/PLAYTEST.md: an end-to-end test guide (what to click, every command).
- Studio playtest: **154 unit tests passed, 0 failed**. Checked in Studio:
  - the Test panel (vehicles, weapons, world and missions tabs);
  - the vehicle buttons (Bastion APC by click; Cobra tank by chat alias);
  - the mission guide line, beam and edge arrow;
  - World 8 built (720 parts) and achievement on entry;
  - the Quarry Colossus spawns, reaches phase 2 and casts rockfall, and dies;
  - the Kodiak and Frostline in hand (arctic finish visible).

## 2026-12-18 (Phase E15b: full map, keyboard layouts, original sounds, playability checks)
- Map (M): near full-screen, opens on the whole world; coloured worlds with "World N · name", threat and boss; roads,
  building footprints (names when zoomed in), boss lairs, outposts, parking, caches, safe houses; grid, north arrow,
  scale bar; click a world for its info panel; wheel zooms toward the cursor; "Whole map" / "Me" buttons; legend.
- Keyboard layout: Settings → Controls → QWERTY / AZERTY. Walk keys (forward/back/left/right) are now rebindable
  actions; arrow keys always walk too.
- Sound: 62 ORIGINAL synthesized sound files (tools/sfx/gen_sfx.py → assets/audio) cover every audio slot. Weapons and
  zombies share sounds by category, so pasting ~62 uploaded ids fills all slots. Button click/hover, toast, level-up
  sounds and vehicle engine/rotor loops are now wired (silent until ids are pasted).
- Test tools: `ammo` command / "Full ammo" button; `goto` accepts interact markers (`/goto Armory`, Garage, Medical...).
- Fix: `Signal:Wait` was missing, so a cutscene that arrived while the main menu was open (the intro) errored and
  never played.
- Verified in Studio: zombie kill pays (+$6 pop-up, wallet updates), all 48 ranged weapons equip and fire, a weapon
  purchase works and level gates refuse locked weapons. Unit tests: 158.

## 2026-12-18 (E15b, second pass: owner feedback)
- Map key on AZERTY fixed: Roblox key codes are QWERTY positions, so the key printed M on AZERTY sent ";" and the
  map never opened. AZERTY is now detected (GetStringForKeyCode) and the map moves to that key; key names everywhere
  use the player's own labels. The first E15b AZERTY preset (which moved the walk keys to Z/Q codes) was wrong and is
  repaired automatically for anyone who chose it.
- Ground: Fort Sentinel's pad is green grass (was brown). Overlapping flat parts at the same height flickered between
  two colours (z-fighting, the "double colour"); the world build now lifts the smaller one (8 surfaces).
- Map: zoom with the wheel now stays on the cursor (it used a mouse position offset by the top-bar inset and drifted
  off the world). New detail from the real world: lakes and rivers, every tree, people to talk to, base stations and
  intel pickups (documents, logs, tags, beacons). Repeated building names removed.
- Intro film (first play, replay from Pause → "Watch the intro"): story card, aerial tour of 6 worlds with captions,
  the AEGIS specimen hall with 13 kinds of infected (name + how to counter), 5 how-to-play cards with the player's own
  keys, then the Fort. Hold any key 1 s to skip. The HUD is hidden while it plays.
- Unit tests: 159.

## 2026-12-18 (E15b, third pass: armed vehicles, driving camera, realistic ground)
- **Vehicles shoot when you drive alone.** A tank/APC driver with nobody in the gunner seat aims the turret with the
  mouse and fires with left click; the turret points at whatever the crosshair is on (camera ray), not just the camera
  angle. Tanks (COBRA, TITAN, MARGARET) gain a coaxial **hull machine gun** on right click that can aim steeply down,
  for zombies inside the cannon's dead zone (the cannon only dips 8°, so it cannot hit anything closer than ~35 studs).
- **Pilot weapons:** KESTREL gets a nose gun; HORNET gunship a nose gun + rocket pods; SPARROW a cannon + rockets.
  Left click = gun, right click = rockets. New remote `VehiclePilotFire(kind, aimPoint)`: the server checks the role,
  rate, magazine and reload, aims from its own muzzle at the client's crosshair point and clamps to a forward cone.
  Ammo shows on the vehicle panel ("Nose gun 110 · Rockets 5"), with a help line explaining the buttons.
- **Kills with vehicle weapons now pay** (credits, XP, kill count), like rifle kills. They never did before, not even
  from the gunner seat; running zombies over (`crush`) pays too.
- **Driving camera:** sits higher and further back and looks down the road (Config/Vehicles.chaseCam), so the hull no
  longer fills the screen. The on-foot ammo counter and the Q ability widget hide while you drive, fly or work a turret.
- **Character in the vehicle:** checked in Studio: the driver is visible in the tank hatch and the pilot in the
  helicopter cockpit (no change needed).
- **More realistic world:** lighting uses reflections and bounce light, soft shadows, a warm sun, the default sky,
  clouds and sun rays (Config/Environment.look). New WorldChunks/Dressing scatters ~4,100 seeded pieces over the 8
  outer regions, only where a downward ray finds open ground or a street-level pavement with nothing solid around it:
  grass clumps, rocks, irregular mud/leaf/snow/sand patches, puddles, litter and tyres, oil stains, cracks and rubble on
  roads, abandoned car wrecks (some on their side), barrels, crates, dumpsters, barriers and sandbags. Region styles:
  default, industrial (Ironworks), snow (Frostbite, ice puddles), quarry. ~9,700 parts; the world builds in ~1.5 s.
- Tests: 161 (new: E15b vehicles, E15b realism).

## 2026-12-18 (E15b, fourth pass: voices)
- **Spoken voices** for 170 lines in English and French: all story radio transmissions, escort lines, Fort NPC
  dialogue and barks, trader greetings and purchase lines, the 30 found recordings, and the intro/ending narration.
  Made with the Windows text-to-speech voices by `tools/voice/gen_voices.py`, then given character: male characters
  pitched down, radio and recordings through a band-pass radio filter with static, SIGNAL with a wavering echo. Packed
  into 3 voice sheets per language (Sound.PlaybackRegion plays one slice), so the whole cast is 6 uploads.
- New `Shared/UI/Voice` player (one voice at a time) used by the radio (subtitles stay up as long as the voice), the
  NPC dialogue screen, the trader screens and the cutscene player (a shot lasts at least as long as its narration).
  Arabic players hear the English voice with Arabic subtitles (no Arabic Windows voice is installed).
- New `tools/audio/apply_ids.py`: writes uploaded ids from `assets/audio/ids.json` into Config/Audio and
  Config/Voices (tested on copies: all 61 sound slots + 6 sheets filled).
- Not uploaded yet: the upload is blocked until the audio folder is shared with the Studio Assistant (see
  docs/MANUAL_STEPS.md). Until then voices and sounds stay silent and the game plays subtitles only.
- Tests: 162 (new: E15b voices).
- **Audio uploaded by the owner (Asset Manager bulk import) and wired in:** all 61 sound slots in Config/Audio and the
  6 voice sheets in Config/Voices now have real ids (assets/audio/ids.json → tools/audio/apply_ids.py). Checked in
  Studio: 64 of 67 assets load; the intro narration speaks (en_1 slice played and stopped at its end), the Fort music
  and wind loop play, weapon equip and SMG fire sounds play. en_2, en_3 and fr_2 are still in Roblox moderation.

## 2026-12-18 (E16: end-to-end test, more fun, more realism, more scenes, complete map)
- **End-to-end test in Studio** (boot, deploy, intro, a full mission with real mouse fire, rewards, travel, map):
  everything ran with no script errors. Fixed what it found:
  - **Lost shots / false cheat flag:** the server dropped automatic-fire shots that arrived bunched together by the
    network and logged "suspicious firerate". The fire-rate check now runs against a schedule
    (Config/Balance.fireJitterSlack): early packets are accepted, the average fire rate is still capped.
  - **No ground past the centre:** the 6000-stud ground plate was silently clamped to Roblox's 2048-stud part limit,
    so the land around the map ended in empty sky. The ground is now a model of tiles (Config/Outskirts.ground).
  - Explosive barrels were decoration only (nothing could set them off); the shell-ejection effect was never used.
- **Complete map** (Config/Outskirts, WorldChunks/Outskirts, ~4,600 parts, procedural):
  - Between the worlds: Miller Farm (barn, enterable farmhouse, silo, fenced crop fields, tractor, hay), Pinecrest
    Campground (ranger cabin, tents, campfires with fire and light, pond, wrecks), Route 9 Gas Station (fuel canopy,
    pumps, enterable store, wrecks, fuel barrels), Checkpoint Bravo (watchtower, sandbags, road barriers, tents,
    military crates), Hollow Pines Cemetery (iron fence, ~65 graves, crypt with loot, dead trees, green lantern), a
    power line from the dam, 10 forests. Every site has loot containers and infected spawn points.
  - Around the map: the QZ-7 quarantine wall (concrete, hazard stripe, razor wire, ~30 watchtowers, warning signs, the
    sealed South Gate), a tree belt inside it and a ring of 130 mountains outside it (snow on the northern peaks).
  - Open countryside now has infected (threat 1, SpawnDirector). The full map (M) frames the whole country and draws
    the new buildings, the wall and the forests; places are listed as map places.
  - The z-fighting pass is now sorted (it was comparing every pair of flat parts; the world still builds in ~1.8 s).
- **More fun** (Config/Mayhem, MayhemService, MayhemController; original names):
  - Red fuel barrels explode when shot (about a third of the world's barrels, seeded), hurt infected and nearby players,
    set each other off in chain reactions, leave scorch marks, and come back after 90 s.
  - Kill streaks (Hot Streak 5, Clean Sweep 10, Horde Breaker 20, Walking Apocalypse 35, One-Person Army 50, Echo
    Legend 75) and multi-kills (Double Tap, Triple Threat, Quad Squad, Massacre) with bonus credits and callouts.
  - Power-ups from infected (3.5%, bosses always): Ammo Cache, Bounty Surge (kill money x2 for 30 s, timer on screen),
    Airstrike Flare (7 friendly bombs), Field Medic (heals you and anyone close, stops bleeding).
  - The Golden Runner: every few minutes a gold, sparkling runner appears near a player, is outlined through walls,
    RUNS AWAY, and escapes after 45 s. Catch it for $350, 200 XP and a power-up.
  - Some infected wear a traffic cone, bucket, party hat or chef hat; headshots and explosions knock it off.
  - Explosions throw bodies through the air.
- **More realism:** blood spray on infected hits and blood splats on the ground, bullet holes on walls (recycled),
  spent cases ejected from every gun, scorch marks, bodies stay 8 s (was 4).
- **More scenes and story** (CinematicService, Config.Story.cutscenes / cinematics):
  - A short arrival film the first time you reach each of the 8 worlds (world name title + two narrated lines),
    played once you are on foot with no infected close.
  - A boss reveal for every boss (name title, "BOSS ENCOUNTER", a warning line), anchored on the boss and scaled to its
    size; the boss holds still while it plays. Players cannot be hurt while a scene is on screen.
  - Voices for the 26 new lines (en + fr) in new sheets `en_4.wav` / `fr_4.wav` (`gen_voices.py --append` keeps every
    uploaded sheet and offset as it is). Not uploaded yet: subtitles only until then.
- Test commands: `/golden`, `/drop [ammo|bounty|airstrike|medic]`, `/killnear <n> [x|h]`, `/cs <scene>`,
  `/cs boss_reveal <BossId>`.
- Tests: 168 (new: E16 map sites, map bounds, ground tiles, countryside build (no mountain inside the wall, no tree on a
  road), Mayhem config, story scenes).

## 2026-12-18 (E17: audio on the Audio API)
- **New mixer** (`Shared/Audio/Mix`, `MixController`, settings in `Config/Audio.mixer`) on Roblox's Audio API
  (AudioPlayer / AudioEmitter / AudioListener / Wire). Legacy `Sound` objects are no longer used by the game.
  - Buses: music, ambience, voice, UI and world → master → limiter → speakers. The limiter stops stacked explosions
    from clipping.
  - Our own listener in the camera. Every 3D sound has a distance curve for its kind: gunfire carries ~900 studs,
    explosions ~1,400, footsteps ~80, infected ~160, engines ~320. Distant sounds also lose treble, so a far-off
    firefight sounds dull and far away.
  - 32 pooled one-shot voices (the oldest is reused if all are busy).
- **Settings:** the Effects slider now works (it did nothing before). New **Voices** slider (en/ar/fr).
- **Ducking:** music and ambience drop under spoken lines (to 45%) and story scenes (to 30%), then come back.
- **Shell shock:** an explosion within 45 studs muffles the world for up to 3 s.
- **Low health:** the world sounds duller below 30% health, and much duller when downed.
- **Rooms:** a short room reverb inside buildings, a faint open-air tail outside.
- Music, wind, vehicle engine and rotor loops, and the voice sheets moved to Audio API players; the voice sheets
  still play slices (AudioPlayer.PlaybackRegion).
- The F7 debug overlay shows how many mixer voices are busy.
- Tests: 171 (new: E17 distance curves, gains / ducking / muffle, mixer config).

## 2026-12-18 (E18: the living Fort)
- **19 residents with daily routines** in Fort Sentinel (Config/FortLife, FortLifeController, Shared/Models/Resident):
  - two gate guards and an armory guard;
  - two wall patrols that walk the perimeter, with torches at night;
  - two mechanics welding a car on jack stands (sparks and a flickering blue light);
  - a medic kneeling by two patients on cots (also on night shift);
  - a cook stirring a steaming pot over a small fire;
  - two runners carrying crates between the garage and the armory;
  - six refugees who wander, talk, sit, and stand in a talking pair.
- **Day / night / siege.**
  - At night most civilians go into the barracks and four refugees sit around a new campfire (fire and light, lit
    only at night).
  - When a Fort siege is announced, civilians run inside, every guard and patrol runs to the gate, and a guard near
    you shouts a warning.
  - When the siege ends, everyone comes back out.
- **Reactions.**
  - Residents turn to look at you, sometimes greet you with a speech bubble (24 new lines in en/ar/fr), and refugees
    wave.
  - Guards and patrols salute when you pass close.
  - Walkers stop and say "Excuse me." when you stand in their way.
- **Routes:** the client scans the real Fort into a 3-stud walk grid once at start, then uses A* with smoothed
  straight legs (new Logic/GridPath), so residents go around buildings, stalls, base-upgrade dressing and the new
  props.
- **Performance:**
  - client-only, about 320 resident parts + 55 prop parts, one BulkMoveTo per resident;
  - animation every frame within 50 studs, then every 2nd / 4th frame, beyond 220 studs about twice a second;
  - nothing runs when you are more than 420 studs from the Fort.
- Tests: 174 (new: E18 pathfinding, routines and poses, resident config and lines).

## 2026-12-20 — E20 creature expansion (20 worlds)
- **20 infected ecosystems** (Config/Ecosystems): every world has 4 regular infected, 2 specials, 2 mini-bosses and
  its own final boss: 160 creatures plus 12 new bosses (General Ironclad, Meltdown, Tunnel Maw, Hollow Reaper,
  Patient Genesis, Storm Tyrant, The Dynamo, Warden Zero, Abyssal King, Eclipse, The Overseer, The Origin). Each
  has its own health, speed, damage, cooldown, sight, weakness / resistance, on-hit status, loot chance, XP and
  abilities (charge, shockwave, cleave, summon, burrow, phase, drag, EMP, jam, fuse, bolts, lob, regen, enrage,
  morph, ambush, trail, flight, shield, split, adapt).
- **Only the world's own infected spawn there:** the director picks from the local world's roster, and old
  archetypes are swapped for the local version.
- **Vehicle damage** (Config/VehicleThreat): the owner's {tank, helicopter} table on a 1000 HP baseline, scaled by
  hull size, class, armour and co-op size, capped per second. Infected on the ground can't reach a helicopter more
  than 14 studs up; only fliers, ranged attackers and bosses can. Boss attacks hit hulls through `bossStrike`; the
  Dynamo and Overseer pulses stall engines.
- **Boss fights**: 21 new boss attacks, each with a warning and a counter (safe rings, half-field scythe, cocoon
  brood, shadow dive, electric strips, chains, maelstrom, light rings, a beam to jump). After each full rotation
  every boss is **exposed** for 3 s (glowing core, extra damage). Bosses call minions from their own world.
- **Proving Ground trials** (TrialService, Config/Trials, ModelFactory/TrialArena): an arena built in each world's
  look. Three waves, then both mini-bosses, then the boss; beating the boss completes the world. Open from the
  Worlds screen or the Test panel.
- **Worlds**: 20-world catalog with progression fixed (world 2 had no boss, so progression stopped after world 1);
  localised Worlds screen with signature infected and a trial button.
- **Creature bodies**: 43 textured AI-generated bodies (docs/ASSET_MANIFEST.md), new gaits (shamble, sprint, hulk,
  crawl, beast, drift, flyer) and death styles (Logic/CreaturePose).
- Client EcoFxController: warning circles, lines, waves, bolts, lobs, chains, strips, lightning, cages, darkness,
  the laser, the status label and the exposed-core pulse.
- Codex: infected entries now unlock on the first kill (before, nothing ever unlocked them).
- Test words: `/eco <world>`, `/trial <world|skip|leave>`, `/worlds`, `/boss <Id>`; Test panel "Infected" tab.
- Tests: 190 (new: Eco20.spec, 11 tests).

## 2026-12-20 — E21 regions for worlds 8–10
- **Fourth map row:** Iron Bastion (zone J, World 8 Military Bunker), Ashen Reach (zone K, World 9 Nuclear
  Wasteland) and Underline (zone L, World 10 Underground Metro), each 700×700, north of the Dam, AEGIS and the Quarry.
  The border wall moved north (maxZ 3090) and the ground reaches further for the mountains.
- **Roads:** a west link (x −400) to a new far-north highway, with a spur and a parking lot into each region.
- **Region builders** (`WorldChunks/ZoneJ/K/L`): walled base with gate, towers, tank traps, bunker mound, radar dish,
  helipad and firing range; cooling towers, crater, irradiated pools (HazardWater), radiation signs, dead trees;
  covered metro tunnels with rails, lamps, derailed cars, flooded stretches, a viaduct and stairwells.
- **Content:** 17 buildings with loot and infected, 3 outposts, 9 missions (chapter 6, levels 33–41), boss arenas
  for General Ironclad, Meltdown and the Tunnel Maw, arrival cutscenes, loot tables, map colours, codex places and
  three "visit" achievements. All text in en / ar / fr (58 keys).
- Tests: 193 (new: Regions21.spec, 3 tests).

## 2026-12-20 — E22 vehicle combat and controls fix
- **Vehicle guns hit:** the hit test for tank, APC, helicopter and plane guns looked up where each infected stood a
  second earlier (history at time 0), so moving infected were almost never hit. It now uses their current position.
- **Shots follow the crosshair:** the client sends the crosshair point; the server aims from its own muzzle inside a
  10° cone of the barrel. Gunners aim from the mantlet too (no camera parallax). The coaxial MG's cone follows the
  turret, not the hull. Small extra hit radius for vehicle guns (Config/Vehicles.gunnery).
- **Feedback:** hit markers, kill sounds and blood for vehicle hits, like hand-held weapons.
- **Finite ammo:** pilot and hull guns have a reserve (4 magazines) and stop when it is empty (HUD `mag / reserve`,
  EMPTY). Rearm for credits with **R** in the seat or Garage → Service → Buy ammunition, at the Garage, a bay, a pad
  or an outpost. The full Garage service now also charges for ammo. "Resupply" loads from your own ammo.
- **Planes fly:** the flight rig is now built even when the seat message arrives before the plane has streamed in
  (before, the plane never moved); airspeed is capped at the airframe limit (the server used to snap fast planes
  back); new default **mouse flight** (fly where you look, W/S throttle), classic modes still in Settings.
- **Keyboard:** a closed screen no longer leaves a button selected for gamepad navigation (which made Roblox treat
  key presses as UI input); selection is only used by gamepad players and is cleared on keyboard / mouse input.
- Tests: 196 (new: Gunnery22.spec, 3 tests).

## 2026-12-21 — E23 campaign core (20-world access rule)
- **One access rule:** world 1 is open from the start. World n+1 opens when every required mission of world n (the
  last one is its final boss) is done. Worlds 12–20 have no region yet and open when the previous world's boss
  falls. The server checks every player's position twice a second: inside a locked world, on foot or in any vehicle,
  you are moved back to your last legal spot (with your vehicle) and told which world to finish first.
- **Travel:** walk, drive, fly or teleport between unlocked worlds. Teleport (Worlds screen → Travel) works at the
  Fort and at captured outposts; once 10 worlds are unlocked it works from anywhere. 20 s cooldown. Worlds without a
  region (12–20) open their Proving Ground trial.
- **Campaign order:** missions were re-ordered into world order (Config/Campaign + Config/Missions); each world's
  first mission needs the previous world's boss mission; missions and boss doors of a locked world are refused.
  Old saves are brought up to date on join (worlds whose missions are all done count as completed).
- **Per-world gear:** every weapon and attachment belongs to a world (2–3 new weapons per world, attachments spread
  over worlds 1–9). The Armory sells them once that world is unlocked ("Unlocked by a later world").
- **Preparation warnings:** entering a world below its recommended level, or with fewer than 2 spare magazines,
  shows a warning (no hard block).
- **Sky beams:** red over boss lairs of open worlds, blue over available side missions, green over captured
  outposts (yellow main-mission beam already existed). Settings → Interface → Sky beams.
- **Worlds screen:** level, mission progress, infected, unlocked weapons/attachments, status, Travel and Trial
  buttons, "Teleport to the Fort".
- Fixes found while testing: world travel was undone by the anti-cheat movement check (now exempted for server
  moves); world completion notices never fired (the save was settled before the completion was announced); the
  admin `worlds` command did not refresh the screen/attribute; a missing `key.Slot6` label made the Controls test fail.
- Tests: 200 (new: Campaign23.spec, 4 tests).

## 2026-12-21 — E24 story films, boss scenes, campaign guide
- **Films (in-engine, not video files):** every one of the 20 worlds has a chapter film the first time you reach it
  (title card "CHAPTER n — name", the world's own arrival shots, then a threat shot where a horde of *that world's*
  infected walks out of fire / smoke / lightning at the camera) and a victory film when it is completed (soldiers,
  green flare, "WORLD n SECURED", then "WORLD n+1 UNLOCKED"). Worlds 12–20 play their chapter film when their trial
  starts. Films now have black fades between shots, a film colour grade with depth of field, camera shake, explosions,
  fire, smoke, sparks, flares, flashes and lightning, and their own music cue.
- **Bosses:** the boss entrance scene now has a red flash, shake and boss music; new **boss death scene** for every
  boss ("TARGET NEUTRALIZED", explosion and smoke) for the players near it. Scenes that arrive together play one after
  the other (death scene, then the world's victory film).
- **Story menu (Pause → Story):** the prologue and, per world, chapter / boss / boss down / victory; seen films replay
  in the Fort (boss films use a stand-in figure at the boss's size).
- **Guide for every step:** when no mission runs, the guide line, yellow beam, edge arrow and map marker point at the
  campaign's next step ("NEXT: Iron Foothold (start it from Missions) · World 2 · 1154 m · north-west"), or the next
  boss, or "enter its trial from the Worlds screen" for worlds 12–20. Active missions (main or side) keep their own
  guide as before.
- Tests: 203 (new: Films24.spec, 3 tests).

## 2026-12-21 — E25 bosses and secrets
- **Every boss is different to beat:** all 21 bosses have their own glowing weak points (Config/BossKit.luau), each
  with its own effect when broken: *stagger* (stunned), *silence* (no abilities for a while), *expose* (takes extra
  damage), *strip* (armour halved) or *slow*. A hit on a weak point does double damage. A "how to beat it" hint
  appears a moment after the boss entrance scene; every break is announced ("weak point destroyed — armour cracked (0 left)").
- **Final boss — The Origin (world 20):** three cores (crown, heart, spine). While any core stands, the rest of its
  body takes only 35% damage. It taunts on each of its 5 phases, has its own entrance film and its own death film,
  which ends on an end-credits card.
- **20 easter eggs, one per world** (a rubber duck in the mall, a garden gnome, a snowman, a glowing cat, a crown...):
  small hidden objects at real places. Hold the interact key on one: 250 credits + 150 XP, a note about what it is,
  and from then on a purple sky beam marks it. Finding all 20 gives 10 tokens and 5000 credits.
- **Boss fall guard:** a boss that drops below the world (or is thrown far above it) is put back on its last ground
  spot, so a fight can't be left with an unkillable boss that has no body.
- Fixes found while testing: shots at a core inside the body or above it (the Origin's heart and crown) never
  counted (the hit test used the point where the bullet touched the body's outline; it now follows the bullet's
  line); the rubber duck landed on top of a clothes rack, out of reach, and the seashell floated on harbour water you
  can't stand on (secrets now look for the floor from lower down; the seashell moved to the end of a pier).
- Tests: 207 (new: Bosses25.spec, 4 tests).

## 2026-12-21 — E26 open regions for worlds 12–14
- **Hollow Creek (zone M, world 12)**, an abandoned village north-west: village hall, chapel with a steeple, great barn,
  farmstead, mill house, creek inn, schoolhouse, windmill, wheat fields with scarecrows, pumpkins, well, haystacks,
  fences, outpost.
- **Genesis Biolabs (zone N, world 13)**, a biohazard lab north-east: Genesis core, isolation ward, decon block, cryo
  block, staff dorms, lab garage, a fence with a south gate, containment tanks, toxic pools (hurt like Deadwater
  water), quarantine tents, helipad, pipes, outpost.
- **Stormcrest Isle (zone O, world 14), a world in the sky**: a floating island at 520 studs east of the wall, with a
  rock underside, hanging rocks, waterfalls, small floating islets, wind turbines, lightning rods, arches, storm spire,
  observatory, wind station, sky hangar, keeper lodge, outpost. Get there by the **sky lift** (ground station inside
  the east wall, refused until world 14 is open) or by teleport travel; flying vehicles can reach it (their ceiling now
  counts from the island). **Falling off** puts you back on the landing pad; infected that fall are removed.
- New roads to M and N (north link and the far-north road), two roadside parking lots.
- 9 new main missions (chapter 7, levels 45–53), three per world, with the worlds' bosses (Hollow Reaper, Patient
  Genesis, Storm Tyrant) fought in their own arenas (Reaper barn, Genesis vault, Tyrant's perch). Worlds 12–14 now
  need these missions; their Proving Ground trials stay as extras.
- Arrival films for M, N and O; achievements for reaching each region; loot tables; codex entries; map colours.
- Secrets of worlds 12–14 moved into their regions (hat → farmstead, flask → cryo block, paper plane → observatory).
- Admin `worlds <n>` opens worlds 1..n (without a number: all).
- **Fix: bosses that lost their body** (the E25 "unkillable Origin"). When an attacking zombie stood exactly on the
  player's spot (after a dive) its turn-to-face gave an invalid rotation, and Roblox threw the whole body away while
  the boss stayed "alive". The turn is now skipped in that case, and a boss without a body is cleared and its fight
  reset instead of hanging.
- Tests: 211 (new: Regions26.spec, 4 tests).

## 2026-12-21 — E27 loot drops and more realistic weapons
- **Kill drops:** infected killed by a player can leave a small pickup on the ground (30% of normal infected, 65% of
  specials, always for mini-bosses and bosses, which leave 2 and 4): an **ammo** can, a bundle of **cash**, **scrap**
  or a **supply** (bandage, canned food, water, battery, armour plate, medkit). Walk over it to take it. Ammo is for the
  gun you hold (else your other gun); cash grows with the world. A pickup you can't use (ammo full, stack full) stays
  for a squadmate, with a "You can't carry more of that" message. Pickups spin, blink before vanishing after 45 s.
  The E16 power-ups still drop on top. New: Config/KillDrops, Logic/KillDrops, KillDropService, PickupController.
- **Pickup feed:** what you pick up or find in a crate is listed above the ammo counter ("+22 Light ammo",
  "+1 Bandage"). Crate results were sent to the client before but never shown.
- **Crate ammo fits your gun:** ammo of a type none of your guns fire becomes ammo for your gun (same number of
  packs). Fix: the HUD reserve did not update after taking ammo from a crate.
- **More realistic weapons:** 9 new generated meshes (Roblox Studio mesh generator) give 13 weapons their own look:
  revolver (Bulldog, Rampart), machine pistol (Stinger), coach gun (Sawback), riot shotgun (Riot-8, Wardog), bullpup
  (Citadel), battle rifle (Grizzly), carbine (T9, Saber), suppressed sniper (Spectre), anti-materiel rifle (Kodiak).
- Tests: 215 (new: Drops27.spec, 4 tests).

## 2026-12-21 — E28 open regions for worlds 15–17
- **Ironvale Power Plant (zone P, world 15)**, the middle of the fifth row: turbine hall, plant control, cooling
  pumps, switchgear hall, worker canteen, coal store; two cooling towers with steam, red-and-white chimneys with
  warning lights, a transformer yard with live electric arcs and sparks, lattice pylons with power lines, a raised
  coal conveyor, outpost.
- **Blackgate Penitentiary (zone Q, world 16)**, a new sixth row (west): a high outer wall with razor wire, a gate
  facing the road and seven guard towers; two cell blocks, the solitary block, prison mess, infirmary, warden's
  office; a caged exercise yard with isolation cages, searchlights, a burnt-out prison bus.
- **Saltmere, the Sunken City (zone R, world 17)**, sixth row (east): knee-deep flood water over every street,
  houses sunk to their windows and leaning, broken walls, wrecked boats, coral and glowing anemones, a lighthouse
  whose lamp turns, a bridge broken in the middle; drowned cathedral, pump station, tide tower, harbour master,
  fish market, outpost.
- The north wall moved to z 4940 (ground to 5650); the west link road continues to a sixth highway with spurs to Q
  and R; a spur to P; three roadside parking lots. The middle of the sixth row (0, 4450) is kept for world 18.
- 9 new main missions (chapter 8, levels 54–62), three per world, ending with the world's boss in its own arena
  (The Dynamo in the turbine hall, Warden Zero behind the solitary gate, the Abyssal King under the drowned
  cathedral). Worlds 15–17 now need these missions; their Proving Ground trials stay as extras.
- Arrival films, achievements, loot tables, codex entries and map colours for P, Q, R; secrets of worlds 15–17 moved
  into their regions (battery → plant control, spoon → prison mess, seashell → harbour master).
- Tests: 218 (new: Regions28.spec, 3 tests).
- E29 the final world: **the campaign ends at world 18** (`Campaign.finalWorld = 18`, `Campaign.finalBoss = "TheOrigin"`).
  Worlds 19–20 are switched off (their ecosystem / trial data is kept, not deleted); the world list, the Worlds screen,
  the story films, `/worlds` and travel all stop at 18.
- New region **The Umbra Site** (zone S, x 0 / z 4450, world 18, level 63+): the black Origin Spire with a beam into the
  sky, the impact crater north of it (the final arena), Shadow Lab, Research Archive, Containment Ring, Umbra Medbay,
  Umbra Command, glowing obelisks and ground cracks, floating shards, dead trees, Outpost S. Road and entrance from the
  north highway.
- Chapter 9: `final_foothold` (take the outpost, clear the site), `final_eclipse` (Shadow Lab, then Eclipse at the
  Eclipse Chamber), `final_origin` (Origin Spire, then **The Origin** at the Origin Gate, which spawns it in the crater).
- **Last easter eggs**: the mirror (Research Archive), the keycard (Umbra Command) and the **crown, the final egg**,
  inside the Origin Spire.
- Tests: 221 (new: Final29.spec, 3 tests; World/Campaign23/Regions28 specs follow `finalWorld`).
- E30a boss identity and egg films: the 19 bosses already had their own meshes and textures, but the textures
  loaded late, so every boss first appeared as a white statue (that is why they looked the same). Now: boss art is
  preloaded when you join (ArtPreloadController), every boss wears its own coloured outline and glow
  (Config/BossLook: aura colour, film style, effects), the boss health bar takes that colour, and every boss gets
  its own entrance film (a "boss tag" card, a camera move in its own style, a close-up). The last victory card says
  "the end" at world 18. **Easter egg films**: each of the 20 eggs plays a short film when found (relic, rings,
  sparks, a beam of light); the crown (the last egg) plays the 6-shot **secret ending** inside the Origin Spire, and
  finding all eggs plays a collector film. Film cameras no longer get stuck behind walls. Fix: finding a secret
  threw a colour error. Admin `secret <id>`. 35 loc keys. Tests: BossLook30.spec (3).
- E30 weapons:
  - **Attachments you can see and feel**: every attachment is now drawn on the gun (first and third person):
    red dot, holo, 4x and 8x scopes, thermal, suppressor, compensator, muzzle brake, grip, **stabilizer**, laser,
    flashlight, extended and fast mags. New: Stabilizer (much less recoil and spread, slower aim), Muzzle Brake,
    8x Scope, Fast Mag. The numbers change the server's real shot math on zombies (damage, range, fire rate,
    spread, recoil, reload, magazine, aim time, move speed).
  - **Gunsmith** (Inventory → Attachments): pick a gun, tap an attachment to preview it: 9 stat bars show the
    change (green better, red worse, "old → new"), then Fit / Remove. Locked ones say at which level the Armory
    sells them.
  - **Stat bars in the shop**: every weapon shows its bars; an attachment shows what it does to the gun you hold.
  - **Real scopes**: every sniper has a built-in scope (bolt guns 8x, others 4x). Aiming looks through it: a round
    view with a reticle and mil marks, black around it, the HUD hidden. A red dot replaces it if you fit one.
  - **8 new guns** (fictional): Wasp, Mamba (3-round burst), Ravager, Warhammer (120-round LMG), Cobalt, Nomad,
    Lancer, Dragoon.
  - **6 weapon slots and drop**: X (keyboard; gamepad and phone buttons come in E32) drops the gun in your hands; it lies on the ground for
    3 minutes and anyone can pick it up (hold E) into a free slot.
  - Fixes: ammo boxes in the shop said "0 rounds"; the weapon preview in the shop is smaller so the bars fit.
  - 40 loc keys. Tests: 229 (new: Weapons30.spec, 5 tests).
## 2026-12-21 (E31–E35)
- E31:
  - **Travel** only to worlds you unlocked. The map has a **Travel** button that opens the Worlds list
    (`Campaign.travel.expandedAt = 1`: travel from anywhere, locked worlds refused by the server).
  - **No stamina**: `Balance.staminaEnabled = false`; sprint never tires, the bar is hidden, melee costs nothing.
  - **Cursor** is shown on every open page (menu, map, settings, shop, cutscene, hack): `CameraController.setUiOpen(open, reason)`
    keeps a set of reasons, so closing one page no longer hides the cursor under another.
  - **Ammo type** per weapon: the HUD shows "Gun · Ammo name"; the shop and Inventory say which ammo each gun uses.
  - **Vehicles need ammo and fuel**: reserve magazines per turret / pilot gun; when the tank is empty the crew is told once;
    Rearm at a service point buys ammo and fuel (`Vehicles.gunnery.fuelPrice`); away from one it uses your carried
    supplies. Admin `vfuel <0..1>`. Tests: Supply31.spec (4).
- E32: Phone buttons for slots 4–6, Drop (⇣) and Missions (!); Inventory Weapons tab lists the 6 carried slots first,
  each with a **Drop** button (works with mouse, touch and gamepad). Tests: Controls32.spec (every action has a key, every
  screen reachable with a gamepad, phone buttons, guide text in 3 languages).
- E33: **Parties** (Config/Party, Logic/Party, PartyService, PartyController, Party screen):
  - Duo (2), Squad (4), Elite Squad (6); create, invite players in the server or Roblox friends (game invite with the
    party code), accept / decline, kick, change mode, leave.
  - Ready check, then the leader starts: 5 s countdown, then the party launches into the highest world every member has
    unlocked (a private reserved server in a live game; the same server in Studio).
  - Matchmaking: joins open parties in the server, then (live only) across servers through MemoryStore.
  - Leader leaves or drops → the next member becomes leader, the session goes on. A dropped player has 3 minutes to come
    back to the same slot; across servers the game offers "Rejoin your squad".
  - Difficulty by party size near the fight: zombie health and damage, boss health / damage / attack speed and extra
    zombies with the boss (1 / 2 / 4 / 6 players, Config/Party.scaling).
  - SquadService now uses the party (pings, quick chat, emotes kept). Main menu: "Squad up". Tests: Party33.spec (8,
    including the server boot order).
  - Fix: a dependency cycle (PartyService → WorldProgressionService → MissionService → SquadService → PartyService)
    stopped the server from booting; PartyService now takes the campaign at run time (`LazyDeps`), and static_check
    accepts `LazyDeps`.
- E34: ProfileStore session lock 360 s with 8 retries (`Balance.sessionLock`); the test vehicle fleet is Studio-only
  (`Vehicles.testFleet.studioOnly = true`), which clears the release blocker. Audit notes in docs/PRODUCTION_READINESS.md.
- E35: In-game **Guide** (main menu and pause): movement, weapons, ammo, missions, worlds, squad; a one-time hint after
  the first deploy. docs/BRANDING.md (5 names, description, icon and thumbnail plans), docs/PRODUCTION_READINESS.md.
  Tests: 245.
## 2026-12-21 (E36)
- Name: the game shows **18 WORLDS: ZOMBIE SIEGE** (main menu, loading, intro card, credits, friend invite). "Task Force
  Echo" stays as the name of your squad in the story. The ending and credits now say eighteen worlds (they said twenty).
- **Menu bar** on the HUD under the money (Config/Interface.hudBar): Menu [P], Bag & ammo [Tab], My profile [O], Map [M],
  Missions [J], Squad, Settings, How to play. Keys follow the device and your own bindings; phones show no keys.
  On PC, **Left Alt** (new action FreeCursor) frees the mouse to click the bar; press again to aim.
- Inventory **Ammo** tab: every ammo type with what you carry / the limit, which of your guns use it, fuel for
  vehicles, and where to buy. New remote AmmoReserves (no arguments, rate-limited, read-only).
- Inventory Service Record tab is translated (it had English text written in the code).
- Main menu: the title stays on one line; buttons a little shorter so all fit.
## 2026-12-21 (E37)
- Fix: the mouse wheel stopped on an empty slot (empty slots hold "", which counts as true) and stayed stuck there, so
  you could not scroll back to slots 1–3. It now skips empty slots and wraps 6 → 1.
- Buying a gun puts it in the first empty slot (1–6), checked on the live slots so a gun picked up off the ground is
  never overwritten. With all 6 full the gun is bought into your collection and you get "drop a gun (X) and equip
  it from Inventory > Weapons"; the old "choose a weapon to replace" box is gone.
- Equip (Inventory and Armory) never replaces a gun: already carried → it switches to it; else first empty slot;
  all full → "All 6 weapon slots are full. Drop a weapon first (X)." Any gun can go in any slot (as with pick-ups).
- Inventory > Weapons shows "Slot n" or "Not carried" for each owned gun. Guide text explains dropping on every device.
## 2026-12-21 (E38, production pass)
- Fix: R (refill) only worked in armed vehicles, so cars, the pickup, bike, Mule, Kestrel, Albatross, Guardian and
  the Atlas could never be refuelled. R now works in every vehicle.
- Vehicle panel: new line "[R] Refill ammo + fuel (service point or your supplies)" (red when fuel < 25 %); the
  exit line is translated (it was English in the code); the HUD menu bar hides while you are in a seat (it sat
  under the vehicle panel).
- Free Vehicle Testing Yard is Studio-only (`testYard.studioOnly = true`, Logic/TestYard): on live servers the
  yard, its map marker and its free vehicles are gone. Set false to open it to everyone again.
- Guide: new Vehicles tab (buy, upgrades, flying licence, deploy, ammo, refill).
- Perf: `Profile.wrap` sums time per system; admin `perfsys [s]` prints ms per second per system. Item projectiles
  no longer rebuild raycast filters every frame with nothing in flight (~9 ms/s idle saved).
- Tests: 248 (new Release38.spec: yard open/closed rule, every vehicle refillable, hints in 3 languages).

## 2026-12-21 (E39, missions + saving)
- Missions start by walking into the gold beam (WorldProgressionService auto-start, Config/Campaign.autoStart); the
  guide line and the Guide's mission page say so. A refused start says why (level, previous mission...).
- Studio-only mission test bot (ServerStorage/DevTools/MissionBot, admin `missionbot campaign|side|status|stop`):
  plays every objective kind through the real services and reports PASS / FAIL / warnings.
- Fixed with the bot: collect pickups were placed inside walls, a workbench, a dumpster or the hills (Logging Camp,
  Signal Source); they now go to the nearest free floor spot. The level cap was 60 while worlds 17–18 ask for
  61–65: the campaign could not be finished. Cap 70, XP curve x1.09 (was x1.12): the main missions alone now reach
  each world's level. Far zombies that fell asleep mid-chase were never removed, filling the zombie cap so kill
  missions could not spawn (Balance.cull). Pooled zombie bodies that lost parts are no longer reused.
- Saving: a finished mission or a purchase is saved within 20 s (`Data.saveSoon`, Balance.saveSoonGap) instead of
  waiting for the 90 s autosave.
- Tests: Release39.spec (auto-start settings, every main mission has a start place, every mission level is
  reachable and earned by the main missions, save timing, texts).

## 2026-12-21 (E40, revive rework)
- No bleed-out: a downed player never dies from waiting, and hits while downed change nothing
  (`downedBleedSeconds` / `downedHitPenalty` removed; the squad HUD has no countdown).
- Revive hold is 5 s (Balance.reviveSeconds); Medic class and perks still shorten it; revive XP is Balance.reviveXp.
- Downed screen: "Wait for revive" or "Give up, return to base" (asks for a second press). Big buttons, the mouse
  is freed, a gamepad starts on "Wait".
- After giving up you respawn as usual (base / safe house) and get "Rejoin teammate" for 10 min (HUD button and the
  Pause menu). The server picks a teammate in a boss fight first, then one on a mission, then the nearest; it checks
  the teammate is alive, not downed, not in a trial or film, and in a world you have unlocked; 15 s cooldown; the
  remote is rate-limited. Teammates = your party, or everyone on the server when you have no party.
- Alone, or when nobody is left standing, a downed player dies normally (as before).
- Auto-start no longer starts a mission for a downed or dead player lying in the beam (it failed again and again).
- Studio admin `downme` / `downme off` checks the downed flow solo. Tests: Revive40.spec (4).

## 2026-12-21 (E41, ammo and fuel as carried crates; missions survive a wipe)
- Garage → new **Ammo & Fuel** tab: Fuel can, Fuel drum, Machine-gun belts, Shell crate, Rocket pod, each with a 3D
  preview, what it holds, which vehicles take it, the price, how many you have, Buy and Carry. Config/Supplies.
- Buying does not fill a vehicle any more: the crate goes into your saved stock (profile.supplies). Carry it (Garage
  or Bag & ammo → Ammo → Vehicle supply crates): it is held in your hands (procedural model, guns put away), X puts
  it back. At a vehicle, hold the **Refuel / Reload** prompt (R / ButtonX). The server checks the crate, that the
  vehicle takes this kind (wrong one → a clear message), the distance, who may load it, and fills only what is
  missing; the rest stays in the crate. Cars, tanks and aircraft.
- R at a garage pad now only repairs; R in the field no longer refills from the reserve (flags
  `Supplies.carry.serviceRearm` / `fieldFromReserve` bring the old way back).
- Missions do not fail when you or the whole squad die: the run waits at the same objective (the clock stops, +3 min
  to walk back) and goes on when someone is back. A run that still ends (time, leaving) restarts at the objective
  reached (profile.story.resume, saved).
- Tests: Supplies41.spec (9).

## 2026-12-21 (E42, checkpoints, short nights, fixed missions)
- **World checkpoints**: a gold flag in each of the 18 worlds (Config/Checkpoints, procedural, 5 parts). Hold "Save
  here": your place is saved at once; next time you join you start at that flag (if the world is still open to you);
  dying in that world brings you back at the flag. After each mission the guide beam, arrow and map point to the
  world's flag until you use it, then to the next mission.
- **Defend missions fixed** (World 1 "First Horde" and every defend / restore): the waves spawned inside the Fort
  hangar and stood still: the Fort is a safe zone, where zombies could not be hurt and ignored players. Wave zombies
  now spawn on open ground, march on the point and hit it, and can be shot inside the Fort. While they are at the
  point the timer stops ("Zombies are on the point"); no new wave comes while the point is held.
- **"Use" objectives guided**: the beam and marker now point at the switch itself (before: no marker, the guide kept
  pointing at the building; World 1 "The Abomination" switch is outside the Mall door). Boss objectives point at the
  boss (followed while it moves) or at its lair door. The objective line says "Go to the gold marker and hold Use".
- **Nights**: 3 minutes in a 30-minute cycle (was 10) and lighter (Config/Balance, Config/Environment.look).
- Crates only go into a vehicle you or your squad bought (not a test drive, not a free vehicle).
- Studio admin: `cpguide <n>`, `cpuse <n>`, `cpgo <n>`, `cpsaved`, `supplyload`. Tests: Checkpoints42.spec (5).
## 2026-12-21 (E43, Phase 3 pilot: underground worlds below Greywood and Ironworks)
- **Below Greywood** (World 1) and **The Deep Mines** (World 2): a large underground region under each map, 240 studs
  down, 7 caverns joined by tunnels. Greywood: metro landing, 3 infected villas, collapsed ruins, a lit ravine with a
  bridge, an overgrown jungle cavern, a sealed bunker (military cache) and a survivor camp (no zombies). Ironworks:
  the mine shaft, a mine gallery with rails, a chasm, a crystal-cave grotto, a vault bunker, crystal caves and a
  miners' camp. Every cavern has zombie spawns and loot points; caverns are lit.
- **Entrances**: per map two open stairwells (marked ▼ on the map: Metro / Harbor in Greywood, Foundry lift / Workers'
  Housing in Ironworks) and two **secret** grates (Hospital, Police Station; Steel Mill drain, Fuel Depot hatch). The
  first time you go through a secret one it is recorded in your profile and pays 150 credits and 120 XP. Every cavern
  has a green "Way up" stair back to the nearest open entrance.
- **Missions**: new side missions "Below Greywood" (World 1, level 3) and "The Deep Mines" (World 2, level 10). When a
  target is underground and you are on the surface, the guide points to the entrance first.
- Data-driven: Config/Underworld (rooms, tunnels, entrances per world), Logic/Underworld, WorldChunks/Underworld
  (builder), UnderworldService; shared ground finder Lib/OpenGround (checkpoints use it too).
- Studio admin: `uwgo <entrance|room>`, `uwuse`. Tests: Underworld43.spec (7).
## 2026-12-21 (E44, Phase 4: objective beam, boss order, mini-boss lairs)
- **Objective beam**: the gold beam over the current objective turns **red** with "☠ BOSS · 431m" as soon as the next
  step is a world's boss fight (the boss mission as next step, or the boss objective inside it), and the guide line
  and screen-edge arrow turn red too. It widens with distance so it stays readable far away. New setting:
  Settings → Interface → **Objective beam** (on by default; the guide line and arrow stay when it is off). Numbers
  moved to Config/Campaign.beams.guide.
- **Mission order** checked by a new test: in every one of the 18 worlds the missions unlock one after the other
  (1 → 2 → 3 …), the first one after the previous world's last, and the last one is the world's boss fight.
- **Mini-boss lairs** (Config/MiniBosses, MiniBossService): 38 lairs, two in each world with that world's own two
  mini-bosses at places no mission uses, plus a cave lair in the Greywood jungle cavern and the Deep Mines grotto.
  A lair wakes when you come within 110 studs (mini-boss + 3 of the world's ordinary infected), pays everyone near
  200 credits / 150 XP (first clear of each lair: +300 / +250, saved in the profile), rests 10 minutes, and goes back
  to sleep if nobody stays near. Surface lairs are on the map (✖).
- Underground air: the outdoor haze and weather fog no longer fill the E43 caverns (Config/Underworld.air).
- Studio admin: `mbgo <lair>`, `mb <lair> [reset | kill]`. Tests: Guidance44.spec (5).
## 2026-12-22 (E45, phone layout)
- Phones (owner photo: buttons on top of each other): a touch layout driven by UserInputService.PreferredInput
  (Config/Interface.touch). The right thumb cluster (FIRE, AIM, RELOAD, GRENADE, SKILL, HEAL, LIGHT, DROP) sits
  around Roblox's jump button; the top-right menu column becomes one row (MENU, MAP, BAG, TASKS) under the wallet;
  the touch slot buttons 1–6 are gone (the HUD weapon bar is tappable) and the bar is narrower and moved left; ammo
  moves under the row; money pop-ups go left of the wallet. Buttons show localized words (the symbols ⌖ and ⇣
  were empty boxes in phone fonts).
- Guide line: half the screen width (max 760), long text ends in "…". Weapon slot names shrink to fit.
- Main menu on short screens: stays under Roblox's top bar, buttons after Deploy two per row, the hint/tagline hide
  when it still does not fit (the title was cut off).
- Phones: walking works. The first-person camera called Humanoid:Move every frame with the keyboard/gamepad intent (zero on a phone), which erased the Roblox thumbstick; on touch it now leaves the humanoid to the thumbstick when no key/stick is pressed.

## 2026-12-23 (E46, TEST button for everyone)
- Every player gets the TEST button (under the minimap, F8 on PC) on live servers too: the Vehicles tab spawns any of
  the 15 vehicles next to you (MARGARET added to the list) and seats you; the Weapons tab puts any weapon in your hands
  (not saved to your weapons) plus a Full ammo button. New Config/PublicTest: open commands weapon / vehicle / ammo
  with per-player cooldowns (1 s / 8 s / 15 s), checked on the server.
- Admins / Studio keep the full panel (money, XP, god, worlds, missions, own-all, chat commands).
- Phones: the camera no longer turns while you walk with the thumbstick (touches on the left 40% of the screen are
  not used for looking: Config/Interface.touch.lookStartX; the mouse delta is ignored on touch).
- Server boot fix: on a slow server the boot ran past Roblox's script timeout and 23 of 71 services never started
  (zombie AI, shop, weapons, loot...). Lifecycle now pauses one frame after every 0.5 s of boot work.

## 2026-12-24 (E47, real 3D models, vehicles that stay put, one reload, living worlds, better zombie walk)
- **Vehicles are real 3D models**: all 15 (cars, bike, trucks, tanks, helicopters, planes) have textured meshes with
  turning wheels, steering front wheels, and turrets and barrels that aim. 5-21 parts each. Garage paint tints the
  texture, a destroyed vehicle turns to scorched metal, riders inside closed cabins are not drawn.
- **Weapons**: new meshes for launcher, flare gun, projector, arc coil, knife, axe, machete and baton, and a new dark
  pistol. Guns keep their texture in first person, tinted gunmetal or by their finish (it was one flat colour).
- **Vehicles no longer move by themselves.** Main cause: forces are set once per frame, so after a slow frame the
  springs over-pushed and the car bounced, tipped and slid (25 studs/s measured with no key pressed). Springs and
  brakes are now stable at any frame rate. Also: tilt push cancelled without throttle, landed helicopters do not turn
  toward the camera, empty vehicles get a parking brake.
- **One reload, not two**: with Fire held, the gun started a second reload before the server's ammo arrived. The same
  race in the tank cannon is fixed.
- **Zombies**: feet match the ground speed, walkers limp and drag a leg, heads follow the nearest player, bodies lean
  into turns, flinch when hit, fall in different ways, and actions blend instead of snapping. On the server each one
  has its own pace (+-12%, same average), weaves a little and speeds up from a standstill.
- **Worlds**: 54 large set pieces (buses, tankers, army tents, sandbag posts, barricades), about 160 trees, 3D wrecks
  and dumpsters everywhere, some wrecks smoking or burning. About 49,000 world parts (warning level 60,000).

## 2026-12-24: E48 horror places, voices, endless ammo
- **A horror place under every world** (18): its own gate, look, sound, monsters, mission and boss. Themes: sealed
  hospital, furnace, dead forest, fallen ship, ice crypt, drowned chapel, nursery, trench, glow pit, ghost train, bone
  quarry, buried harvest, mirror ward, fallen choir, black substation, block zero, wreck, red gate. Config/Horror,
  Logic/Horror, HorrorService, WorldChunks/Horror, HorrorController.
- **The mission** (`horror_1`..`horror_18`): go down, find 3 relics, kill 8, break 3 seals, kill the boss, run out while
  the place collapses (bonus for getting out), hold the gate. It starts by itself when you go in.
- **Rules that change the fight**: Night Shades burn in your lamp light, Still Ones move only when nobody looks,
  hazard floors warn before they strike. Breaking a seal kills the lamps for a moment. Fiends come back.
- **22 new bodies** (18 bosses, imp, shade, raider, mercenary, ally); the last three are not used yet.
- **Horror sound**: 14 licensed music tracks (dread, chase, ritual), place loops, heartbeat, whispers behind you.
- **Voices fixed**: 280 of 392 recordings were silent (never uploaded, or not approved by Roblox). Those lines, and every
  line that never had a recording, are now spoken by the engine's speech, one voice per character, in English, French
  and Arabic (Config/Speech). Working recordings are still used first.
- **Endless** vehicle ammo (magazines still reload) and flashlight battery.
- TEST panel: Horror tab (gate / inside / lair / mission of each world), "Skip all story films". Admin: `horror`,
  `nofilms`.
- Language files split in two: `ar.luau` was over Studio's 200,000 character limit, so live sync could not update it.

## 2026-12-24: E49 tanks and armoured giants
- **Five new tanks** with their own 3D bodies: Tiger H1, Tiger II, Panther, TAM, Leopard (20 vehicles in all). Cannon,
  hull gun, endless shells. The Tiger II's long gun hits harder; the TAM is the fast one.
- **Armoured giants** (Slag Titan, Frost Colossus, Iron Colossus), one in every world except the sky islands: 20 studs
  tall, bullets bounce off (3% damage, with a message), shells and helicopter rockets do full damage.
- A free tank waits next to each giant and comes back when lost, so the fight never depends on owning one.
- Side mission "Tank Hunt" per world (reach the tank, climb in, kill the giant, clean up), marked on the map.
- TEST panel: Giants tab. Admin: `siege <world> [Tank | Field]`.
- Fix: the objective text was hidden behind the minimap on every screen; it now sits below it on a dark plate.

## 2026-12-24: E50 wrecked places, real terrain, hand lamp
- **90 wrecked places**, five in every world (Config/Ruins): hamlets, chapels, crash sites, bombed streets, works, dig
  sites, stone circles, windmills, listening posts, stranded boats, craters, raider camps and survivor havens. Houses
  can be entered, have furniture, loot and upper floors, and a corner blown away. 23 new 3D props.
- **Real ground**: hills, dunes and snow drifts with 3D grass over the old flat tiles (Config/Relief). Roads, houses and
  mission places stay flat; trees and rocks moved up onto the new surface.
- **Lamp**: held in the hand in first and third person, endless battery, lights itself in horror places.
- The first visit of a place pays and is saved. The places are on the map (M) with their own icons.
- The guide line names the place you are sent to when it is in the same world.
- The world is built in steps with short rests: without them the server hit Studio's script time limit.

## 2026-12-24: E51 armed people
- **Enemies with guns** (Config/Humans, HumanService): raiders, mercenaries, rogue scientists and alien soldiers, each
  gang with a leader. They patrol, notice you by sight and sound, take cover, fire in bursts, reload, call each other,
  and fight the infected as well.
- **Survivors on your side**: ask at the fire of a haven and two come with you for ten minutes. They follow, catch up
  over any distance, shoot, and go on one knee instead of dying.
- **Nests**: 12 to 16 infected rise in waves when somebody enters a wrecked village; they come back after ten minutes.
- **Mission "No One Left Behind"** in 17 worlds: reach the haven, get help, clear a nest, wipe out the gang, return.
- Infected now also attack armed people; vehicles can run gangs over.
- TEST panel: Places tab. Admin: `ruin <world> [nest | raiders | haven]`; `killnear` also counts armed enemies.

## 2026-12-24: E52 driving, flying and camera
- **Cars, tanks and bikes** (Logic/Handling, Config/Vehicles `handling`): throttle and steering ease in and out, steering
  gets calmer with speed, the body leans in bends, motorbikes balance and lean, long vehicles have middle suspension so
  tanks no longer scrape, and hills no longer eat the engine's force.
- **Helicopter**: the stick eases, it banks into turns, and the sink rate is limited near the ground.
  A helicopter no longer spawns with a damaged hull.
- **Camera**: follows behind by itself after you stop moving the mouse, widens with speed, and stays out of walls.

## 2026-12-24: E53 how guns are held
- **3D gloved arms** in first person for every weapon and for the lamp; the left hand follows its grip while reloading.
- **Motion**: breathing, steps, strafe drag, landing dip and a curved raise to the sights; all calm down while aiming.
- **Reload**: magazines fall to the ground. Tube shotguns load one shell at a time and only the missing ones; the server
  uses the same time (Logic/Ammo.reloadTime).

## 2026-12-24: E54 manga story films
- **11 manga films** (Config/Manga, MangaPage): the story is told on inked pages with panels, speech bubbles and sound
  words. 25 drawings made from photos of our own characters, bosses and places (`tools/manga`).
- They play for a new player before the intro, after six story missions, before each ending and after world 18. Hold the
  skip key to skip. You are protected while one plays. Each one plays by itself once; all can be watched again under Story.
- Lines in English, French and Arabic. In Arabic the pages read from right to left.
- **3D people**: Voss, Kessler, Tanaka, Okafor, Anvil, Wrench and the ECHO operator have real bodies in the Fort, on
  missions and as traders. They stand at their doors; Voss and Wrench used to stand on the roofs.
- **Fix**: the first player on a new server was ready before the world was built, and 11 services never heard of it: no intro
  film, and level, credits, skills, base upgrades, leaderboard stats and the earned ending were not applied on joining.
  Services that start late now hear of players who are already there (Util/ReplaySignal).
- TEST panel: Manga tab. Admin: `cs manga_<film>`.

## 2026-12-24: E55 boss animation
- **Every boss moves in its own way** (Config/BossMotion, Logic/BossMotion): 42 bosses in 10 styles (titan, brute,
  predator, soldier, machine, queen, reaper, serpent, wraith, winged), each with its own stance, walk, habits and versions
  of the attacks. Mini bosses move by the kind they come from.
- **Attacks have a wind-up and a real strike**: overhead smash, fist, stomp, body slam, sweep, scythe, throw, charge, leap,
  scream and more. Close blows alternate hands; a chain of blows swings from side to side.
- **Big moments**: a boss rises and roars when it appears, rages when it changes phase, goes down on one knee when it is
  exhausted, and falls heavily when it dies.
- Bosses bend at the waist with their feet on the ground. Heavy bosses are felt: a thud, dust and a small shake per step.
- People you escort walk with their legs instead of gliding.
- **Fixes**: infected that heard a shot while asleep stayed frozen for good; a boss could fall asleep in its own fight;
  big bosses stopped moving beyond 90 studs; a message nobody read was sent to every player each second.

## 2026-12-24: E56 night vision and flares
- **Night vision goggles** (N, or NV on the phone): endless, green, with a dark rim. The infected notice your lamp but not
  the goggles. A flare close by dazzles you. Lighting the lamp takes them off.
- **Flares** (B, or FLARE on the phone): burn red for 45 seconds where they land and draw infected. Sold with the
  throwables (15 credits), found in world 2 and in military crates.
- Developer overlay (F7, Studio): shows what each client system costs.
## 2026-12-24 (E57) Knees, elbows and real steps
- Infected, bosses, armed people and escorts have knees, ankles, elbows and wrists. `LimbController` adds two bones to
  each limb mesh in memory on the player's machine; `Logic/Limbs` + `Config/Limbs` do the maths. No new parts, no uploads.
- Feet: a standing foot stays where it is while the body passes over it, then lifts and swings through. Leg length is
  measured from each mesh, people side-step sideways, feet find slopes and steps close to the camera.
- Soldiers hold the gun at the shoulder with both hands and go down on one knee; the dead fall limp.
- Held guns hang on a joint ("Grip") instead of a weld, so they follow the elbow.
- Terrain grass is ankle-high (GrassLength 0.25) instead of waist-high. Ordinary corpses are not posed once they lie still.
- F7 lists prepared limbs. New spec Limbs57 (8 tests).
- E58 Shot limbs, bodies that pretend:
  - Legs: enough damage to the legs makes an infected limp, more makes it fall and crawl (a third of its speed, still
    bites). An explosion that does not kill can take the legs too. Bosses, mini bosses and creatures without legs do not.
  - Arms: a shot arm hangs. The infected hits weaker and slower, and only reaches with the other arm.
  - Arms can be hit now. The hit shape was narrower than the body you see, so a shot at an arm went through.
  - Bodies lie around the wrecked places. Hold the prompt to search one. Some only pretend: they get up when you stand
    close, sooner if you run, later if you crouch, and grab whoever searches them. Watch for a twitching hand, or shoot.
  - Bullets pass wire fences and iron bars. The infected still cannot see or strike through them.
  - TEST panel, Ruins tab: "bodies". Test command `killnear` now stops at 220 studs.
  - Shorter grass, so what lies in it can be seen.
- E59 The one that killed you, Blood Moon:
  - The infected that kills you gets a name (12 names) and is saved in your profile. One to two minutes later it comes
    for you: bigger, tougher, outlined in red, with its name over its head. Each time it wins it gains a rank (5 at most).
  - It learns. The kind of damage that hurt it most (head, body, legs, explosions, blades, cars) hurts it less next
    time. Its name tag says what it learned, and every other way still hurts in full.
  - Killing it pays 400 to 1,400 credits, XP and three drops. Friends who stand near get a share.
  - Blood Moon: from the second night on, one night in three (at the latest every fourth) is red. More infected, a bit
    faster, 1.5 times the pay. What dies gets up again once, unless you hit the head, blow it up or run it over.
    Nearly every body on the ground pretends. Stay outside for most of the night and live: 500 credits and 400 XP.
  - Normal nights have moonlight now: outlines can be read without the lamp.
  - TEST panel, Ruins tab: "my enemy comes back", "Blood Moon on / off".
- E60 Faster crowds:
  - Only the 14 closest bodies are animated every frame; the others every second or third. What is out of the picture
    keeps its rhythm at a tenth of the cost and catches up the moment you turn round.
  - The knee and elbow maths is twice as fast (same result), and far bodies are not looked at every frame.
  - Only the 16 closest bodies cast a shadow. The infected remember for a third of a second whether the way is free.
  - Measured with 55 to 65 infected around the player in Studio: animation 7.4-8.3 ms per frame before, 3.5 ms after.
- E61 Build, rebuild and develop your base:
  - Twelve building plots: six inside Fort Sentinel, six in front of its gate. Stand at a plot's board, choose from cards
    with a turning 3D model, pay, and hold the prompt to hammer. Every blow raises more of the building.
  - Twelve structures with three levels each (36 models). Inside: power house, engineers' hut, greenhouse, scrap
    shredder, ammo foundry, dog kennel, hall of trophies with statues of the bosses you beat. Outside: spike wall, guard
    tower with soldiers, flame line, Tesla coil (needs the power house), mortar pit.
  - They do something: food, scrap and ammo grow (also while you are away), engineers build and mend, dogs give a longer
    warning, defences shoot, burn, shock and shell the infected.
  - Gate assaults: half of each wave attacks your field structures. What falls becomes a wreck. If the gate breaks, the
    yard is smashed. Repair with the hammer for a little scrap; rebuild a wreck for 40% of what it cost.
  - The stronger the base in front of the gate, the bigger the waves and the pay.
  - A new player finds two old wrecks (power house, guard tower) that cost credits only to rebuild.
  - The Fort has worn gravel streets from the gate to every door.
  - Grass no longer grows through roads, car parks and floors, in every world.
  - TEST panel: new "Base" tab. Test command `basebuild all 1-3 | hurt | wreck | clear | go <plot>`.
  - New spec FortBuild61 (10 tests).
- E62: missions that explain themselves.
  - Mission card beside the minimap: every step ticked off, now or to come, with counter, distance, direction and world.
  - Under it one tip on how to do this step, with the key of your device. It changes with the moment: far away, driving,
    on the spot, or no progress for 75 seconds.
  - With no mission running the card shows the next one and how to start it.
  - Gold arrows on the ground lead around walls to the goal (Settings > Interface > Arrows on the ground).
  - The last four or fewer enemies of a kill step are outlined, also through walls.
  - A large line when a step begins. The old single objective line is gone: the card replaces it.
  - Fix (E61): shots of the base's gunners and lightning coil raised an error on the client (missing sound table).
  - New spec MissionGuide62 (5 tests).
- E63: a surprise in every world.
  - 18 new places, one per world, each with its own 3D model, moving parts, sounds and rule: midnight carousel, drop hammer,
    tree of eyes, lost rocket, mammoth in the ice, thing on the hook, sleeping walker, railway gun, sand worm, last train,
    singing geode, wishing well, hungry plant, storm organ, lightning tower, warden's vault, arms in the pool, mirrors.
  - A "?" on the map, a line of text when you come near, a panel with the task, progress and time while it runs.
  - First win pays 450 credits, 350 XP and 60 scrap (+40 credits and XP per world), later wins about a third. All 18: 6000 credits, 12 tokens.
  - They rest for 7 minutes after a win. Leave for 20 seconds and they stop.
  - TEST panel: new "Surprises" tab. Test command `surprise <world> [go | start | win | reset]`.
  - New spec Surprises63 (9 tests).

## 2026-12-24 (E64, E65)
- E64: Panzer III, Panzer IV, StuG III, Leopard 1, Gepard, Jagdpanther, Jagdtiger and Maus with their own meshes. Casemate tanks swing only the gun.
- E64: TEST button > Free shop: everything buyable, by category, free for every player. Test mode saves only the untouched real progress; loaned items cannot be given to a player outside test mode.
- E65: four checkpoint flags per world. Found by coming near; the prompt saves, heals (once a minute) and opens the travel list. Dying brings you back at the closest found flag of the world of your saved checkpoint.
- E65: a manga page after each of worlds 1-17, 34 new drawings (tools/manga/panels.py).
- E65: a landmark plaza in every world and 90 flowering groves (Config/Wonders).
- UI: more than eight tabs use two rows, also right to left.

## 2026-12-25 (E66, E67, E68)
- E66: softer game (Balance.ease): infected hit for 40%, bosses 45%, normal infected have 60% of their health, bosses 70%. Wounds close by themselves after 7 s each; health comes back up to 60% when nothing hurt you for 6 s.
- E66: every world is open from the start (Campaign.openWorlds): travel, missions and levels. Missions still follow each other inside a world.
- E67: a second land of 700 x 700 studs for each of the 18 worlds (Config/Frontiers): a giant sight, two infested villages, a gang camp, a lake with a pier, hills, woods, a fifth checkpoint flag (90 in all) and a beacon to defend. The outer wall and the mountains moved outwards; the sky island moved east.
- E68: things to do there (Config/Adventures): balloon rides with sky lanterns to shoot, treasure maps with cold / warm / hot, fishing with 8 kinds of fish (one lives only in its world).
- TEST > New lands: go to the flag, beacon, balloon, map board, pier, village or treasure of every world.

## 2026-12-25 (E69, E70)
- E69: parachute (opens by itself when you fall from high up, jump lets go) with a painted landing target; watchtower with a zip line; a race through ten gates with medals and saved best times. All in every one of the 18 new lands (Config/Thrills).
- E70: Explorer's Book (menu column, Pause): eight stamps per world, a reward for each stamp, each full page and the whole book. Old progress counts.
- E70: 3D grass grows in patches (Config/Relief.blades) and never under roads: 40-60% fewer triangles in the new lands.
- TEST > New lands: zip line, race, parachute.
- Settings: the values Hold / Toggle and the colour vision names are translated.

## 2026-12-25 (E71, E72)
- E71: a wild animal in the second land of every world (18 kinds, own meshes with separate legs). Approach it calmly, feed it three times and it is yours for good. Ride it in every world: key Y / phone button RIDE / menu > Animals; crouch or Y to get off. Each has its own speed, jump and charge; galloping runs the infected down. A race on an animal counts as a race on wheels.
- E72: a survivor in the second land of every world with their own body, words and story: find a keepsake, make the land safer, carry a letter to a friend seven worlds further. Friends give supplies. A line under the compass shows the next step, the way and the distance.
- E72: camps are built with the land, so hills keep clear of them; trees, rocks and barriers stay out of the race gates (five gates had one). The speech card grows with its text and the tracker line stands under the mission card.
- World 11: the road to the sky lift goes around the parachute target now.
- TEST (F8) > New lands: Animal and Survivor per world, every animal for free. Admin commands: `animal <kind>|all|off`, `folk <world> <step>`, `frontier <world> animal|folk|item`.

## 2026-12-25 (H0-H8, branch horror-transformation, not published)
- H1: Blender pipeline (tools/blender) and the Greywood police station: real 3D level files, baked shadows, in-memory meshes.
- H2: chapter 1 "The Last Call": nine goals, eight papers, the Warden, Ines, a choice, an escape on time, two endings.
- H3: five save slots, New Game never overwrites, two confirmations to delete, difficulties Assisted / Normal / Hardcore.
- H4: cinematic main menu. H5: join a friend's story; the host's save alone moves on.
- H6: third-person camera (U), bodies hold their guns, graphics Low to Ultra, darker infected indoors, new muzzle flash and blood.
- H8: chapter 2 "The Night Ward": St. Halden Hospital, the Matron and Tomas modelled in Blender; follows chapter 1 by itself.
- Fix: the infected could not pass the station's east lobby door. Fix: radio lines of a story went on after leaving it.
- Specs: Chapter80, Saves81, View82, Hospital83.
- H9 Chapter 3 "The Transmitter": a radio station on a snowy mountain, built in Blender (18 rooms, bunker, yard, mast, cable railway;
  two new kits). Three wheels in the hall of valves must be set to the numbers in the papers. The Cantor sings through one of three
  horns and is almost untouchable until the right one is silenced; a wrong horn gives a shock. Jonas Reke, the sixth member of Echo,
  two endings. Falling snow. Follows chapter 2 by itself.
- H9: the code lock takes number keys and Backspace as well as clicks. Film subtitles have an outline.
- H9: a dodge; the story's people breathe and turn to you; the weapon bar makes room for the ammunition in small windows.
